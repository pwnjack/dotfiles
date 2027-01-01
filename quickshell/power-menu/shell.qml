pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "style"

// The power menu. Started by scripts/hyprland/power-menu.sh; the process exits
// on close, so nothing stays resident between visits.
ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    Theme { id: theme }
    readonly property color background: theme.background
    readonly property color surface: theme.surface
    readonly property color foreground: theme.foreground
    readonly property color accent: theme.accent
    readonly property color overAccent: theme.accentInk
    readonly property string uptime: Quickshell.env("POWER_UPTIME") || ""
    readonly property string ask: Quickshell.env("POWER_ASK") || ""
    property bool opened: true

    function close() { opened = false; Qt.quit(); }
    // Detached: it outlives this process, which is gone before the lock screen
    // takes its picture of the desktop.
    function run(act) {
        if (!opened) return;
        Quickshell.execDetached([configDir + "/scripts/hyprland/session.sh", act]);
        close();
    }

    IpcHandler {
        target: "power"
        function ping(): string { return "ready"; }
        function toggle(): void { root.close(); }
    }
    PanelWindow {
        visible: root.opened
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "power-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        PowerMenu { anchors.fill: parent; controller: root }
    }
}
