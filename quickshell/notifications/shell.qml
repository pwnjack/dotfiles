pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Services.Polkit
import "greet"
import "greet/style"
import "model.mjs" as Model
import "style/style.mjs" as Style

// The notification daemon and the password prompt (polkit agent). Runs all day:
// scripts/hyprland/notifications.sh starts it, watches it, and falls back to
// SwayNC and mate-polkit. Nothing over IPC can answer a password prompt.
ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/notifications"
    readonly property string runDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/notifications"
    Theme { id: theme }
    readonly property color background: theme.background
    readonly property color surface: theme.surface
    readonly property color foreground: theme.foreground
    readonly property color accent: theme.accent
    readonly property color accentInk: theme.accentInk
    readonly property color error: theme.error
    readonly property string mono: theme.mono
    readonly property real uiScale: screen ? Math.max(0.8, Math.min(2.2, screen.height / 1080)) : 1
    property var screen: Quickshell.screens[0] || null
    property var set: Model.settings("")
    property var entries: []        // newest first
    property bool quiet: false
    property bool listed: false     // the list is open
    property bool held: false       // the pointer is on a popup
    property double now: Date.now()
    readonly property var popups: entries.filter(e => e.up).slice(0, Model.MOST)
    readonly property bool visiblePopups: popups.length > 0 && !listed

    function focusedScreen() { return Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0] || null; }
    function without(gone) { entries = entries.filter(e => !gone.includes(e)); for (const e of gone) e.destroy(1000); }
    function dismiss(entry) { if (entry?.note) entry.note.dismiss(); }
    function clear() { for (const e of entries.slice()) dismiss(e); }
    function clearApp(app) { for (const e of entries.filter(e => e.app === app)) dismiss(e); }
    function act(entry, id) {
        const action = entry?.note?.actions.find(a => a.identifier === id);
        if (!action) return;
        const stays = entry.note.resident;
        listed = false;
        action.invoke();
        if (stays && entry) entry.up = false;
    }
    // A click on the notification itself.
    function press(entry) {
        if (entry.opens) act(entry, "default");
        else if (!listed) putAway(entry);
    }
    // Off the screen, but kept in the list unless the app said it is of the moment.
    function putAway(entry) { entry.up = false; if (entry.passing) entry.note?.expire(); }
    function setQuiet(on) {
        quiet = on;
        stored.setText(on ? "on\n" : "off\n");
        if (on) for (const e of entries.slice()) if (e.up && !e.urgent) putAway(e);
    }
    function close() { listed = false; }
    function toggle() {
        if (!listed) { screen = focusedScreen(); now = Date.now(); for (const e of entries.slice()) if (e.up) putAway(e); }
        listed = !listed;
    }

    component Entry: QtObject {
        id: entry
        required property var note
        property double at: Date.now()
        property bool up: false
        readonly property string app: Model.plain(note?.appName) || DesktopEntries.byId(note?.desktopEntry || "")?.name || "Notification"
        readonly property string title: Model.plain(note?.summary)
        readonly property string body: Model.plain(note?.body)
        readonly property bool urgent: note?.urgency === NotificationUrgency.Critical
        readonly property bool passing: note?.transient ?? false
        readonly property real progress: Model.progress(note?.hints)
        readonly property var buttons: Model.buttons(note?.actions)
        readonly property bool opens: (note?.actions ?? []).some(a => a.identifier === "default")
        readonly property var looks: Model.looks(note?.image, note?.appIcon)
        readonly property string picture: looks.picture
        readonly property int glyph: Model.glyph(looks.icon)
        readonly property string icon: {
            for (const name of [looks.icon, DesktopEntries.byId(note?.desktopEntry || "")?.icon, DesktopEntries.heuristicLookup(note?.appName || "")?.icon]) {
                const path = name ? Quickshell.iconPath(name, true) : "";
                if (path) return path;
            }
            return "";
        }
        property bool wide: false
        property Image probe: Image {
            source: entry.picture
            asynchronous: true
            sourceSize.width: entry.picture.startsWith("image:") ? 0 : 800
            onStatusChanged: if (status === Image.Ready) { entry.wide = Model.wide(implicitWidth, implicitHeight); }
        }
        readonly property real stays: Model.staysFor(urgent ? "critical" : note?.urgency === NotificationUrgency.Low ? "low" : "normal", note?.expireTimeout ?? -1, root.set)
        property Timer leave: Timer {
            interval: Math.max(1, entry.stays * 1000)
            running: entry.up && entry.stays > 0 && !root.held
            onTriggered: root.putAway(entry)
        }
        function show() {
            at = root.now = Date.now();
            if (root.listed || (root.quiet && !urgent)) return;
            if (!root.visiblePopups) root.screen = root.focusedScreen();
            up = true;
            if (leave.running) leave.restart();
        }
        // The app changed it in place. Each step of a progress bar is not news.
        readonly property string words: title + "\n" + body
        property bool settled: false
        onWordsChanged: if (settled && note && (progress < 0 || up)) show()
        property Connections gone: Connections {
            target: entry.note
            function onClosed() { root.without([entry]); }
        }
    }
    Component { id: maker; Entry {} }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: note => {
            note.tracked = true;
            const entry = maker.createObject(root, { note });
            root.entries = [entry, ...root.entries];
            entry.settled = true;
            if (!note.lastGeneration) entry.show();
            // Do not disturb, or an open list: nothing to keep of a passing one.
            if (entry.passing && !entry.up) note.expire();
            for (const old of root.entries.slice(Model.KEPT)) root.dismiss(old);
        }
    }
    Timer { interval: 30000; repeat: true; running: root.listed || root.visiblePopups; onTriggered: root.now = Date.now() }

    FileView { path: root.configDir + "/swaync/config.json"; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: root.set = Model.settings(text()) }
    FileView { id: stored; path: root.stateDir + "/quiet"; blockLoading: true; printErrors: false; onLoaded: root.quiet = text().trim() === "on" }
    // Waybar's bell follows this file (notifications.sh bar).
    FileView { id: bell; path: root.runDir + "/bar.json"; printErrors: false }
    readonly property string barLine: Model.bar(entries.length, quiet)
    onBarLineChanged: bell.setText(barLine)
    Component.onCompleted: {
        bell.setText(barLine);
        // An update must not restart it, which would empty the list.
        Quickshell.watchFiles = false;
    }

    IpcHandler {
        target: "notifications"
        function ping(): string { return "ready"; }
        function toggle(): void { root.toggle(); }
        function quiet(on: bool): void { root.setQuiet(on); }
        function status(): string { return JSON.stringify({ count: root.entries.length, popups: root.popups.length, quiet: root.quiet, listed: root.listed, passwordPrompt: agent.isRegistered, asking: agent.isActive }); }
    }

    // ---- popups. The window keeps its size and lets clicks through beside them.
    PanelWindow {
        id: desk
        visible: root.visiblePopups
        screen: root.screen
        color: "transparent"
        anchors { top: true; bottom: true; left: root.set.x === "left"; right: root.set.x === "right" }
        margins { top: shown.px(10); bottom: shown.px(10); left: shown.px(10); right: shown.px(10) }
        implicitWidth: shown.px(root.set.width)
        exclusionMode: ExclusionMode.Normal
        mask: Region { item: shown.column }
        WlrLayershell.namespace: "notifications-popups"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        onVisibleChanged: if (!visible) root.held = false
        Popups { id: shown; anchors.fill: parent; controller: root; model: ScriptModel { values: root.popups } }
    }

    // ---- the list
    LazyLoader {
        active: root.listed
        PanelWindow {
            id: sheet
            screen: root.screen
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.namespace: "notifications-list"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            MouseArea { anchors.fill: parent; onClicked: root.close() } // a11y: not a control
            List {
                id: list
                controller: root
                most: sheet.height - 2 * px(10)
                x: root.set.x === "left" ? px(10) : root.set.x === "center" ? (sheet.width - width) / 2 : sheet.width - width - px(10)
                y: root.set.y === "bottom" ? sheet.height - height - px(10) : px(10)
                opacity: 0
                Component.onCompleted: { opacity = 1; forceActiveFocus(); }
                Behavior on opacity { NumberAnimation { duration: root.set.fade; easing.type: Easing.OutCubic } }
            }
        }
    }

    // ---- the password prompt
    PolkitAgent { id: agent; path: "/org/quickshell/DotfilesPolkit"; onAuthenticationRequestStarted: ask.begin() }
    QtObject {
        id: ask
        readonly property var flow: agent.flow
        readonly property string message: Model.plain(flow?.message)
        readonly property string action: flow?.actionId ?? ""
        readonly property string asks: Model.asks(flow?.inputPrompt)
        readonly property int people: flow?.identities?.length ?? 0
        readonly property string person: flow?.selectedIdentity?.displayName || flow?.selectedIdentity?.string || "Administrator"
        property string typed: ""
        property bool sent: false
        property bool refused: false
        property bool capsOn: false
        readonly property bool busy: sent && !(flow?.isResponseRequired ?? false)
        readonly property var hint: Model.hint({ busy, refused, capsOn, said: flow?.supplementaryMessage ?? "", saidBad: flow?.supplementaryIsError ?? false })
        // What greet/PasswordField.qml reads.
        readonly property string problem: hint.bad ? hint.text : ""
        readonly property bool blocked: false
        readonly property bool done: false
        readonly property bool boot: false
        readonly property color background: root.background
        readonly property color foreground: root.foreground
        readonly property color accent: root.accent
        readonly property color overAccent: root.accentInk
        readonly property color error: root.error
        readonly property string textFont: Qt.application.font.family
        signal refusedAgain()

        function begin() { typed = ""; sent = false; refused = false; root.screen = root.focusedScreen(); root.listed = false; keys.running = true; }
        // The field sends "" for Escape: on an empty field that means cancel.
        function type(text) { if (text === "" && typed === "") cancel(); else { typed = text; if (text !== "") refused = false; } }
        function submit() {
            if (typed === "" || busy || !flow?.isResponseRequired) return;
            const answer = typed;
            typed = "";
            refused = false;
            sent = true;
            flow.submit(answer);
        }
        function cancel() { typed = ""; flow?.cancelAuthenticationRequest(); }
        function keyPressed(key) { if (key === Qt.Key_CapsLock) soon.restart(); }
        function nextPerson() {
            if (!flow || people < 2 || busy) return;
            typed = "";
            refused = false;
            flow.selectedIdentity = flow.identities[(flow.identities.indexOf(flow.selectedIdentity) + 1) % people];
        }
        property Connections heard: Connections {
            target: ask.flow
            function onAuthenticationFailed() { ask.sent = false; ask.refused = true; ask.refusedAgain(); }
            function onIsResponseRequiredChanged() { if (ask.flow?.isResponseRequired) ask.sent = false; }
        }
        property Timer soon: Timer { interval: 80; onTriggered: keys.running = true }
    }
    Process {
        id: keys
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: try { ask.capsOn = JSON.parse(text).keyboards.some(k => k.capsLock); } catch (_) { ask.capsOn = false; }
        }
    }
    LazyLoader {
        active: agent.isActive
        PanelWindow {
            screen: root.screen
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "password-prompt"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            Prompt { anchors.fill: parent; controller: root; host: ask }
        }
    }
}
