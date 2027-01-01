import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import "style/style.mjs" as Style
import "model.mjs" as Model

// The volume display: a pill that shows a new volume, a mute and the microphone
// switch for a moment. Part of quickshell/resident. It follows PipeWire rather
// than the keys, so it costs a key press nothing and also answers the bar's
// scroll and a headset's own buttons.
Scope {
    id: root
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"
    property var palette: ({})
    readonly property color background: palette.background || "#05090c"
    readonly property color foreground: palette.foreground || "#cfddde"
    readonly property color accent: palette.accent || "#6097a1"
    readonly property real uiScale: screen ? Math.max(0.8, Math.min(2.2, screen.height / 1080)) : 1
    property var screen: Quickshell.screens[0] || null

    property bool shown: false
    // Not pill.visible: an item in a window that is not shown says it is not
    // visible, so the window would wait for the pill and the pill for the window.
    readonly property bool visible: shown || pill.opacity > 0
    property string what: ""
    property var before: ({ output: null, input: null })
    readonly property var now: Model.reading(Pipewire.defaultAudioSink, Pipewire.defaultAudioSource)
    property var face: Model.face("", before)
    // The sound popover shows the same thing while it is open.
    property bool popoverOpen: false

    onNowChanged: {
        const swapped = Model.swapped(before, now), change = Model.changed(before, now);
        before = now;
        if (swapped) settle.restart();
        if (!change || settle.running || popoverOpen) {
            if (shown) face = Model.face(what, now);
            return;
        }
        if (!visible) {
            const focused = Hyprland.focusedMonitor;
            screen = Quickshell.screens.find(s => focused && s.name === focused.name) || Quickshell.screens[0];
        }
        what = change;
        face = Model.face(what, now);
        shown = true;
        linger.restart();
    }
    Timer { id: settle; interval: Model.SETTLE }
    Timer { id: linger; interval: Model.LINGER; onTriggered: root.shown = false }

    // A node describes itself only while something tracks it.
    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(node => node) }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.data !== "sound-popover") return;
            if (event.name === "openlayer") { root.popoverOpen = true; root.shown = false; }
            else if (event.name === "closelayer") root.popoverOpen = false;
        }
    }
    FileView {
        path: root.cacheDir + "/wal/search.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.palette = JSON.parse(text()); } catch (error) { /* the built-in colours stay */ } }
    }
    IpcHandler {
        target: "volume"
        function status(): string { return JSON.stringify({ shown: root.shown, what: root.what, face: root.face, now: root.now, popoverOpen: root.popoverOpen }); }
    }

    PanelWindow {
        visible: root.visible
        screen: root.screen
        color: "transparent"
        anchors.bottom: true
        margins.bottom: pill.px(96)
        implicitWidth: pill.px(300)
        implicitHeight: pill.height
        exclusionMode: ExclusionMode.Ignore
        // Clicks go to what is underneath.
        mask: Region {}
        WlrLayershell.namespace: "volume-display"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Pill {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            controller: root
            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.time.fade; easing.type: Easing.OutCubic } }
        }
    }
}
