pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "model.mjs" as Model
import "style"
import "style/style.mjs" as Style

// The workspace overview (hold Super+Tab). Part of quickshell/resident, which
// scripts/hyprland/resident.sh keeps running, so it opens at once; its
// surfaces and pictures exist only while it is on screen. This file reads
// Hyprland, takes the pictures and does what Overview.qml asks.
Scope {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || home + "/.cache"

    property var palette: ({})
    readonly property color background: palette.background || "#05090c"
    readonly property color foreground: palette.foreground || "#cfddde"
    readonly property color accent: palette.accent || "#6097a1"
    property string monoFont: "monospace"
    property bool livePreviews: true
    property bool calm: false
    property int rounding: Style.radius.panel
    property int border: 1
    property bool glass: true
    property var papers: ({})

    property bool shown: false      // the surfaces are up
    property bool drawn: false      // and have painted, so a movement would be seen
    property bool closing: false    // and on their way back to the desktop
    property bool restore: false
    property var scene: null
    readonly property var view: loader.item
    readonly property real uiScale: scene ? Math.max(0.8, Math.min(2.2, scene.monitor.h / 1080)) : 1
    readonly property real refresh: scene ? scene.refresh : 60
    // Where the bar's row of workspaces starts: the small desktops come out of
    // it. Without a bar on this monitor, out of the middle of the top edge.
    readonly property var bar: {
        if (!scene || scene.full || scene.h === scene.monitor.h) return { x: scene ? scene.w / 2 : 0, y: 0 };
        return { x: barMargin, y: scene.y > scene.monitor.y ? 0 : scene.h };
    }
    property int barMargin: 10
    readonly property string wallpaper: scene ? paper(scene.name) : ""
    function paper(screen) { return "file://" + (papers[screen] || cacheDir + "/current_wallpaper").split("/").map(encodeURIComponent).join("/"); }

    // How the last opening went, for `overview.sh status`.
    property double askedAt: 0
    property int readyMs: -1
    property int frames: 0
    property real slowest: 0
    property bool previewsStopped: Quickshell.env("OVERVIEW_STILLS") === "1"   // a renewed process remembers

    // ---- opening and closing

    function open(from) {
        if (shown) { if (!closing && view) { if (from === "toggle") view.shut(); else view.mark(from === "back" ? -1 : 1); } return; }
        askedAt = Date.now();
        readyMs = -1; frames = 0; slowest = 0;
        restore = from !== "toggle";
        reader.running = true;
    }
    function read(text) {
        let next = null;
        try {
            const [clients, monitors, animations, corners, edges, blur] = Model.parseBatch(text);
            const focused = monitors.find(m => m.focused);
            next = Model.scene(clients, monitors, shown && scene ? scene.name : focused ? focused.name : "");
            calm = Model.isOff(animations);
            rounding = corners?.int ?? Style.radius.panel;
            border = edges?.int ?? 1;
            glass = !Model.isOff(blur);
        } catch (error) { console.warn("overview: " + error); }
        if (!next) return;
        if (shown) { if (view && !closing) view.update(next); return; }
        const screen = Quickshell.screens.find(s => s.name === next.name);
        if (!screen) return;
        scene = next;
        surface.screen = strip.screen = screen;
        closing = false;
        shown = true;
        papersRun.running = true;
    }
    function begin() {
        if (!shown || closing || !view || view.places || !(surface.width > 0 && surface.height > 0)) return;
        view.start(scene, restore ? Model.focusBefore(scene.windows, scene.current) : "");
    }
    // Hyprland slides to another workspace for half a second. The copy stays
    // until that is over, or the slide would show its last pixels.
    function finished() { if (lateFocus !== "") linger.restart(); else gone(); }
    function gone() {
        shown = false;
        drawn = false;
        closing = false;
        lateFocus = "";
        scene = null;
    }
    Timer { id: linger; interval: Style.time.settle - Style.time.travel; onTriggered: root.gone() }

    // ---- what the view asks for

    property string lateFocus: ""
    // The focus moves once the overview has let go of the keyboard.
    function leave(expression) { closing = true; if (expression) { focusTimer.expression = expression; focusTimer.restart(); } }
    function focusWindow(id) { const w = view.byId[id]; if (w && w.ws !== view.current) lateFocus = id; leave('hl.dsp.focus({ window = "address:' + id + '" })'); }
    function focusWorkspace(ws) {
        if (ws !== view.current) lateFocus = String(ws);
        leave(ws !== view.current ? "hl.dsp.focus({ workspace = " + ws + " })" : "");
    }
    function released() { leave(""); }
    function closeWindow(id) { Hyprland.dispatch('hl.dsp.window.close({ window = "address:' + id + '" })'); refused.restart(); }
    function moveWindow(id, ws) { Hyprland.dispatch("hl.dsp.window.move({ workspace = " + ws + ', follow = false, window = "address:' + id + '" })'); changed.restart(); }
    function tooSlow() { previewsStopped = true; console.info("overview: live previews held the frames up, showing stills"); }
    Timer { id: focusTimer; property string expression; interval: 90; onTriggered: Hyprland.dispatch(expression) }
    // A program may ask before it closes: then its window comes back.
    Timer { id: refused; interval: 800; onTriggered: root.refreshScene() }

    function iconSource(name) { return name ? Quickshell.iconPath(name, true) || Quickshell.iconPath(DesktopEntries.heuristicLookup(name)?.icon || "", "application-x-executable") : ""; }
    function toplevel(id) { return ToplevelManager.toplevels.values.find(t => t.HyprlandToplevel && "0x" + t.HyprlandToplevel.address === id) || null; }

    // ---- Hyprland

    function refreshScene() { if (!shown || closing) return; if (reader.running) reader.more = true; else reader.running = true; }
    Process {
        id: reader
        command: ["hyprctl", "-j", "--batch", "clients ; monitors ; getoption animations:enabled ; getoption decoration:rounding ; getoption general:border_size ; getoption decoration:blur:enabled"]
        // Something may change while it reads: then it reads once more.
        property bool more: false
        onExited: if (more) { more = false; running = true; }
        stdout: StdioCollector { onStreamFinished: root.read(text) }
    }
    Timer { id: changed; interval: 40; onTriggered: root.refreshScene() }
    Connections {
        target: Hyprland
        enabled: root.shown && !root.closing
        function onRawEvent(event) {
            if (/^(openwindow|closewindow|movewindow|workspacev2|focusedmon|windowtitle|changefloatingmode|fullscreen|activewindowv2)$/.test(event.name)) changed.restart();
        }
    }

    // ---- what it reads

    Process {
        id: papersRun
        command: ["awww", "query"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.papers = Model.wallpapers(text) }
    }
    FileView {
        // The palette quickshell/apply_wal_colors.sh renders for what stays running.
        path: root.cacheDir + "/wal/search.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); papersRun.running = true; }
        onLoaded: { try { root.palette = JSON.parse(text()); } catch (error) { /* the built-in colours stay */ } }
    }
    FileView {
        path: root.configDir + "/options/font"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.monoFont = text().trim() || "monospace"
    }
    FileView {
        path: root.configDir + "/options/overview-live"
        watchChanges: true
        printErrors: false
        // Switching it on again also forgets that they were too slow.
        onFileChanged: { root.previewsStopped = false; reload(); }
        onLoaded: root.livePreviews = text().trim() === "enabled"
    }
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/waybar/bar.jsonc"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { const match = /"margin-left": *(\d+)/.exec(text()); root.barMargin = match ? Number(match[1]) : 10; }
    }

    IpcHandler {
        target: "overview"
        function ping(): string { return "ready"; }
        function open(from: string): void { root.open(from); }
        function close(): void { if (root.shown && !root.closing && root.view) root.view.shut(); }
        // How it went, in numbers: window titles stay out of it.
        function status(): string {
            return JSON.stringify({ shown: root.shown, closing: root.closing, workspace: root.view ? root.view.pick : 0, windows: root.view ? root.view.windows.length : 0,
                pictures: root.view ? Object.keys(root.view.pictures).length : 0, live: root.view ? root.view.live : false, finding: root.view ? root.view.finding : false,
                readyMs: root.readyMs, frames: root.frames, slowestMs: Math.round(root.slowest * 1000), previewsStopped: root.previewsStopped });
        }
    }

    // ---- pictures

    // Each monitor's wallpaper stays decoded between openings, in the two sizes
    // used below: reading a large picture takes longer than an opening may.
    readonly property size little: Qt.size(480, 0)
    function full(screen) { return Qt.size(Math.round(screen.width * screen.devicePixelRatio), 0); }
    Instantiator {
        model: Quickshell.screens
        delegate: Item {
            id: kept
            required property var modelData
            Image { asynchronous: true; fillMode: Image.PreserveAspectCrop; source: root.paper(kept.modelData.name); sourceSize: root.full(kept.modelData) }
            Image { asynchronous: true; fillMode: Image.PreserveAspectCrop; source: root.paper(kept.modelData.name); sourceSize: root.little }
        }
    }

    property Component picture: Component {
        ClippingRectangle {
            id: still
            property var card: null
            readonly property bool ready: shot.hasContent
            property int taken: 0   // the small desktop copies the picture again
            radius: card ? card.corner : 0
            // A resized window is drawn again a moment later: until its new
            // picture is there, the old one of another shape gets a plate.
            readonly property var win: card ? card.win : null
            readonly property string shape: win ? win.w + "x" + win.h : ""
            readonly property bool stale: ready && win !== null && shot.sourceSize.height > 0
                && Math.abs(shot.sourceSize.width / shot.sourceSize.height - win.w / win.h) > 0.02
            color: stale ? card.view.plate : "transparent"
            onShapeChanged: if (ready) { again.tries = 0; again.restart(); }
            Timer {
                id: again
                property int tries: 0
                interval: tries ? 400 : 120
                onTriggered: { if (!shot.live) shot.captureFrame(); if (tries++ < 2) restart(); }
            }
            // Hyprland blurs the wallpaper behind a see-through window, but its
            // picture brings only the window.
            ShaderEffectSource {
                anchors.fill: parent
                live: false
                onSourceRectChanged: scheduleUpdate()
                visible: root.glass && still.ready && !still.stale
                sourceItem: frosted
                sourceRect: still.win && root.scene ? Qt.rect(still.win.x + root.scene.x - root.scene.monitor.x, still.win.y + root.scene.y - root.scene.monitor.y, still.win.w, still.win.h) : Qt.rect(0, 0, 1, 1)
                textureSize: Qt.size(Math.ceil(width / 3), Math.ceil(height / 3))
            }
            ScreencopyView {
                id: shot
                anchors.fill: parent
                captureSource: still.card && still.card.wanted ? root.toplevel(still.card.wid) : null
                live: !!still.card && still.card.live
                onSourceSizeChanged: still.taken++
                onHasContentChanged: if (hasContent && still.card) still.card.view.pictured(still.card.wid, still)
            }
        }
    }
    // The wallpaper as the monitor shows it, cut to a desktop beside the bar.
    property Component desktop: Component {
        ClippingRectangle {
            id: paper
            property real corner: 0
            property bool small: false
            readonly property real ratio: root.scene ? width / root.scene.w : 1
            radius: corner
            color: root.background
            Image {
                x: root.scene ? (root.scene.monitor.x - root.scene.x) * paper.ratio : 0
                y: root.scene ? (root.scene.monitor.y - root.scene.y) * paper.ratio : 0
                width: root.scene ? root.scene.monitor.w * paper.ratio : 0
                height: root.scene ? root.scene.monitor.h * paper.ratio : 0
                source: root.wallpaper
                fillMode: Image.PreserveAspectCrop
                sourceSize: paper.small || !surface.screen ? root.little : root.full(surface.screen)
                asynchronous: paper.small
            }
        }
    }
    // Blurred once from a small copy and kept as one picture: no frame of a
    // movement pays for a blur.
    component Blurred: Item {
        id: blurred
        property int reach: 48
        property color wash: Qt.alpha(root.background, 0.45)
        property real atX: 0
        property real atY: 0
        Item {
            x: blurred.atX
            y: blurred.atY
            width: root.scene ? root.scene.monitor.w : 0
            height: root.scene ? root.scene.monitor.h : 0
            layer.enabled: true
            layer.smooth: true
            Image {
                id: small
                anchors.fill: parent
                source: root.wallpaper
                sourceSize: root.little
                fillMode: Image.PreserveAspectCrop
                visible: false
            }
            MultiEffect { anchors.fill: parent; source: small; autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: blurred.reach }
            Rectangle { anchors.fill: parent; color: blurred.wash }
        }
    }
    property Component backdrop: Component {
        Blurred {
            atX: root.scene ? root.scene.monitor.x - root.scene.x : 0
            atY: root.scene ? root.scene.monitor.y - root.scene.y : 0
        }
    }

    // Behind the bar, which stays as it is: the same backdrop over the
    // wallpaper's own layer.
    PanelWindow {
        id: strip
        visible: root.shown && !!root.scene && !root.scene.full
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "overview-backdrop"
        WlrLayershell.layer: WlrLayer.Background
        mask: Region {}
        Blurred { anchors.fill: parent; opacity: root.view ? root.view.openness : 0 }
    }
    PanelWindow {
        id: surface
        visible: root.shown
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        // Beside the bar; over everything when a full-screen window hides it.
        exclusionMode: root.scene && root.scene.full ? ExclusionMode.Ignore : ExclusionMode.Normal
        WlrLayershell.namespace: "overview"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.shown && !root.closing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        // On the way back, clicks already belong to the desktop.
        mask: root.closing ? nowhere : null
        Region { id: nowhere }
        Blurred {
            id: frosted
            visible: false
            width: root.scene ? root.scene.monitor.w : 0
            height: root.scene ? root.scene.monitor.h : 0
            reach: 16
            wash: Qt.rgba(0, 0, 0, 0.18)   // decoration:blur dims by its default brightness
        }
        onWidthChanged: root.begin()
        onHeightChanged: root.begin()
        Loader {
            id: loader
            anchors.fill: parent
            active: root.shown
            focus: true
            sourceComponent: Overview {
                controller: root
                onReadyChanged: if (ready) root.readyMs = Date.now() - root.askedAt
            }
            onLoaded: root.begin()
        }
        FrameAnimation {
            running: root.shown && !root.drawn && !!root.view && root.view.places !== null
            onTriggered: if (currentFrame >= 2) root.drawn = true
        }
        FrameAnimation {
            running: !!root.view && root.view.moving && !root.closing
            onTriggered: { if (root.frames++) root.slowest = Math.max(root.slowest, frameTime); }
        }
    }
}
