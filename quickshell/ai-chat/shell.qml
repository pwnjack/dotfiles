pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "model.mjs" as Model

// The AI sidebar (Super+A), started by scripts/hyprland/ai-chat.sh. The
// process exits on close, except while a reply is arriving: then only the
// window goes, and the process follows once the reply is saved.
// Everything that touches the network, a key or a saved chat is
// scripts/ai-chat/chat.mjs (docs/internals/ai-chat.md).
ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/ai-chat"
    readonly property string script: configDir + "/scripts/ai-chat/chat.mjs"
    readonly property color background: Quickshell.env("AI_CHAT_BACKGROUND") || "#05090c"
    readonly property color foreground: Quickshell.env("AI_CHAT_FOREGROUND") || "#cfddde"
    readonly property color accent: Quickshell.env("AI_CHAT_ACCENT") || "#6097a1"
    readonly property color accentInk: Quickshell.env("AI_CHAT_ON_ACCENT") || "#05090c"
    readonly property color green: Quickshell.env("AI_CHAT_GREEN") || "#91d5ac"
    readonly property color blue: Quickshell.env("AI_CHAT_BLUE") || "#98ccf9"
    readonly property color yellow: Quickshell.env("AI_CHAT_YELLOW") || "#e0c56d"
    readonly property string monoFont: Quickshell.env("AI_CHAT_FONT") || "monospace"
    readonly property string textFont: Quickshell.env("AI_CHAT_TEXT_FONT") || "sans-serif"
    // The sidebar belongs beside the bar and keeps its pixel sizes.
    readonly property real uiScale: 1

    property bool opened: false
    property bool closing: false
    property bool capturing: false      // hidden while you drag over the screen
    property bool quitting: false

    property string chatId: ""
    property string title: ""
    property var messages: []
    property string reply: ""
    property string arrived: ""         // the reply so far; `reply` follows it a few times a second
    property bool busy: false
    property string failure: ""
    property int visit: 0
    property var providers: null
    property string wanted: ""
    readonly property var model: Model.current(providers, wanted)
    property var recent: []
    property var chats: null
    property var images: []
    readonly property bool attaching: attacher.running
    property var toAttach: []
    property int editing: -1
    property string hint: ""
    property string sheet: ""
    signal fill(string text)
    signal insert()

    // ---- The window ----
    function open() {
        if (!closing) {
            const focused = Hyprland.focusedMonitor;
            window.screen = Quickshell.screens.find(s => focused && s.name === focused.name) || Quickshell.screens[0];
        }
        // opened before closing, and closing before opened in close(): a
        // moment with both false would unmap the layer (a blink).
        opened = true;
        closing = false;
        leave.stop();
        enter.start();
        grab.restart();
        panel.takeFocus();
        lists.ask("models");
    }
    function close() {
        if (!opened) return;
        saveDraft();
        closing = true;
        opened = false;
        sheet = "";
        enter.stop();
        leave.start();
    }
    function gone() {
        closing = false;
        if (capturing) picking.restart();
        else quitWhenIdle();
    }
    function quitWhenIdle() {
        if (opened || closing || capturing || busy) return;
        quitting = true;
        Qt.quit();
    }
    function saveDraft() {
        const empty = editing >= 0 || (!/\S/.test(panel.draft) && !images.length);
        draftFile.setText(empty ? "{}" : JSON.stringify({ text: panel.draft, images: images }));
    }

    // ---- The chat ----
    function show(chat) {
        // The id last: the view scrolls to the end when it changes.
        title = chat ? chat.title : "";
        messages = chat ? chat.messages : [];
        chatId = chat ? chat.id : "";
    }
    function start(request) {
        failure = "";
        reply = "";
        arrived = "";
        busy = true;
        request.model = model.full;
        if (chatId) request.id = chatId;
        sender.ask("send", request);
    }
    function send(text) {
        const request = { text: text, images: images };
        if (editing >= 0) request.keep = editing;
        editing = -1;
        images = [];
        start(request);
    }
    function stop() { if (sender.running) sender.signal(15); }
    function retry() {
        if (busy || !messages.length || !model.ready) return;
        const answered = messages[messages.length - 1].role === "assistant";
        start({ keep: messages.length - (answered ? 1 : 0) });
    }
    function edit(index) {
        if (busy) return;
        editing = index;
        images = messages[index].images || [];
        fill(messages[index].text);
    }
    function editLast() {
        for (let i = messages.length - 1; i >= 0; i--) if (messages[i].role === "user") { edit(i); return; }
    }
    function cancelEdit() { editing = -1; images = []; fill(""); }
    function newChat() {
        if (busy) stop();
        leaveChat();
        show(null);
        store.ask("new");
        fill("");
    }
    function openChat(id) {
        sheet = "";
        if (id === chatId) return;
        if (busy) stop();
        leaveChat();
        store.ask("load", { id: id });
    }
    function leaveChat() { visit++; failure = ""; if (editing >= 0) cancelEdit(); sheet = ""; }
    function deleteChat(id) {
        if (id === chatId) { if (busy) stop(); leaveChat(); show(null); sheet = "history"; }
        chats = chats.filter(chat => chat.id !== id);
        remover.ask("delete", { id: id });
    }
    function showSheet(name) {
        if (name === "history") { chats = null; searcher.ask("list"); }
        if (name === "model") lists.ask("models");
        sheet = name;
    }
    function searchChats(query) { searcher.ask("list", { query: query }); }
    function chooseModel(full) { wanted = full; sheet = ""; chooser.ask("model", { model: full }); }

    // ---- Pictures ----
    function attach(paths) { toAttach = toAttach.concat(paths); attachNext(); }
    function attachNext() {
        if (attacher.running || !toAttach.length) return;
        const next = toAttach[0];
        toAttach = toAttach.slice(1);
        attacher.ask("attach", { path: next });
    }
    function paste() { if (attacher.running) insert(); else attacher.ask("paste"); }
    // The window goes first, so the sidebar is never in the picture.
    function capture() { if (attacher.running) return; hint = ""; capturing = true; close(); }
    function removeImage(index) { images = images.filter((image, i) => i !== index); }

    function copy(text) { copier.request = text; copier.running = true; }
    // Detached with stdio closed: the browser outlives this process.
    function launch(target) { Quickshell.execDetached(["setsid", "-f", "bash", "-c", "exec xdg-open \"$1\" </dev/null >/dev/null 2>&1", "bash", target]); }
    function openLink(url) { if (/^(https?:\/\/|mailto:)/i.test(url)) launch(url); }
    function openFile(path) { launch(path); }

    Component.onCompleted: { opener.ask("open"); open(); }

    Helper {
        id: opener
        script: root.script
        onReply: data => {
            root.wanted = data.model || "";
            root.recent = data.recent || [];
            if (data.chat && !root.busy && !root.visit) root.show(data.chat);
            const draft = Model.draftFrom(draftFile.text());
            if (draft.images.length) root.images = draft.images;
            if (draft.text) root.fill(draft.text);
        }
        onEnded: code => { if (code !== 0 && !root.wanted) root.hint = "The AI helper did not start. Is nodejs installed?"; }
    }
    Helper { id: lists; script: root.script; onReply: data => { if (data.providers) root.providers = data.providers; } }
    Helper { id: store; script: root.script; onReply: data => { if (data.chat) root.show(data.chat); else if (data.error) root.hint = data.error; } }
    Helper { id: searcher; script: root.script; onReply: data => { if (data.chats) root.chats = data.chats; } }
    Helper { id: remover; script: root.script }
    Helper { id: chooser; script: root.script }
    Helper {
        id: sender
        script: root.script
        // The visit this reply belongs to: you may have moved on to another chat.
        property int visit: -1
        property bool settled: false
        function current() { return visit === root.visit; }
        onStarted: { visit = root.visit; settled = false; }
        onReply: data => {
            settled = data.type === "done" || data.type === "error";
            if (!current()) return;
            if (data.type === "chat") {
                root.show(data.chat);
            } else if (data.type === "delta") {
                root.arrived += data.text;
            } else if (data.type === "done") {
                root.busy = false;
                root.show(data.chat);
            } else if (data.type === "error") {
                root.busy = false;
                root.failure = data.message;
                if (data.chat) root.show(data.chat);
            }
        }
        onEnded: {
            if (waiting) return;        // the next question is already asked
            root.busy = false;
            if (!settled && current()) root.failure = "The AI helper stopped before the reply was complete.";
            root.reply = "";
            root.arrived = "";
            root.recent = [root.model.full].concat(root.recent.filter(full => full !== root.model.full)).slice(0, 4);
            root.quitWhenIdle();
        }
    }
    Helper {
        id: attacher
        script: root.script
        onReply: data => {
            if (data.image) root.images = root.images.concat([data.image]);
            else if (data.error) root.hint = data.error;
            else if (data.none && task === "paste") root.insert();
        }
        onEnded: {
            if (root.capturing) { root.capturing = false; root.open(); }
            Qt.callLater(root.attachNext);
        }
    }
    // A reply can arrive in hundreds of pieces a second: drawing each would
    // lay the last block out as often.
    Timer { interval: 60; repeat: true; running: root.busy && root.opened; onTriggered: root.reply = root.arrived }

    Process {
        id: copier
        property string request: ""
        command: ["wl-copy"]
        stdinEnabled: true
        onStarted: { write(request); request = ""; stdinEnabled = false; }
        onExited: stdinEnabled = true
    }
    FileView {
        id: draftFile
        path: root.stateDir + "/draft.json"
        blockLoading: true
        blockWrites: true       // written as the process exits
        printErrors: false
        atomicWrites: true
    }
    Timer { id: picking; interval: 100; onTriggered: attacher.ask("capture") }

    IpcHandler {
        target: "ai-chat"
        function ping(): string { return "ready"; }
        function toggle(): void {
            if (root.capturing || root.quitting) return;
            if (root.opened) root.close();
            else root.open();
        }
        function close(): void { root.close(); }
        // Counts and states only: a chat's words stay out of scripts and logs.
        function status(): string {
            return JSON.stringify({ opened: root.opened, busy: root.busy, messages: root.messages.length, images: root.images.length,
                model: root.model.full, ready: root.model.ready, sheet: root.sheet, failure: root.failure !== "", hint: root.hint !== "" });
        }
    }

    PanelWindow {
        id: window
        visible: root.opened || root.closing
        color: "transparent"
        anchors { top: true; bottom: true; right: true }
        implicitWidth: Math.min(580, (screen ? screen.width : 580))
        exclusionMode: ExclusionMode.Normal     // clear of the bar, wherever it is
        exclusiveZone: 0
        WlrLayershell.namespace: "ai-chat"
        WlrLayershell.layer: WlrLayer.Overlay
        // A sidebar to work beside: it takes the keyboard when it opens, then
        // gives it to whatever you click.
        WlrLayershell.keyboardFocus: !root.opened ? WlrKeyboardFocus.None
            : grab.running ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
        Timer { id: grab; interval: 250 }

        Panel {
            id: panel
            controller: root
            focus: true
            enabled: root.opened
            property real shift: 1
            anchors { fill: parent; margins: 10; leftMargin: 10 + Math.round(40 * shift); rightMargin: 10 - Math.round(40 * shift) }
            opacity: 1 - shift
        }
        NumberAnimation { id: enter; target: panel; property: "shift"; to: 0; duration: 200; easing.type: Easing.OutCubic }
        NumberAnimation { id: leave; target: panel; property: "shift"; to: 1; duration: 140; easing.type: Easing.InCubic; onFinished: root.gone() }
    }
}
