import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "greet"
import "greet/model.mjs" as Greet
import "style/style.mjs" as Style

// The clock on the wallpaper. scripts/desktop-clock/desktop-clock.sh starts and
// stops it. The lock screen's clock lands exactly on it, so the glyphs, sizes
// and the place are shared: greet/Clock.qml and SPOT in greet/model.mjs.
ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"
    property var palette: ({})
    property string family: "Adwaita Sans"
    property bool twelve: false
    property string wanted: ""
    property bool hidden: false     // while the lock screen shows its own
    readonly property color ink: Greet.colour(palette.foreground, "#cfddde")

    PanelWindow {
        id: window
        // Without a main monitor, the first one Hyprland knows.
        screen: Quickshell.screens.find(s => s.name === root.wanted) || Quickshell.screens.find(s => Hyprland.monitorFor(s)?.id === 0) || Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "desktop-clock"
        exclusionMode: ExclusionMode.Normal
        anchors { right: true; bottom: true }
        implicitWidth: 680
        implicitHeight: 260
        color: "transparent"
        mask: Region {}             // clicks reach the wallpaper
        Item {
            anchors.fill: parent
            opacity: 0.8
            visible: !root.hidden
            Clock {
                now: time.date
                twelve: root.twelve
                family: root.family
                color: root.ink
                size: Style.text.desktop
                x: parent.width - Greet.SPOT.right - width
                y: parent.height - Greet.SPOT.time - height / 2
            }
            Text {
                text: time.date.toLocaleDateString(Qt.locale(), "dddd - dd/MM")
                color: root.ink
                font.family: root.family
                font.pixelSize: Style.text.desktop * 0.225
                x: parent.width - Greet.SPOT.right - width
                y: parent.height - Greet.SPOT.date - height / 2
            }
        }
    }
    SystemClock { id: time; precision: SystemClock.Minutes }

    component Option: FileView {
        property string file
        path: root.configDir + "/options/" + file
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        // A function: a property bound to text() is still the old one while onLoaded runs.
        function value() { return text().split("\n")[0].trim(); }
    }
    Option { file: "mainmonitor"; onLoaded: root.wanted = value() }
    Option { file: "desktop-clock-font"; onLoaded: root.family = value() || "Adwaita Sans" }
    Option { file: "clock"; onLoaded: root.twelve = value() === "12h" }
    FileView {
        // The palette quickshell/apply_wal_colors.sh renders for what stays running.
        path: root.cacheDir + "/wal/search.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.palette = JSON.parse(text()); } catch (error) { /* the built-in colour stays */ } }
    }
    IpcHandler {
        target: "clock"
        function ping(): string { return "ready"; }
        // Not `show`: qs takes that word for a command of its own.
        function cover(): void { root.hidden = true; }
        function uncover(): void { root.hidden = false; }
    }
}
