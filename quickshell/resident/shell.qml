import QtQuick
import Quickshell
import Quickshell.Io
import "search"
import "overview"

// What waits hidden between visits: the search bar and the workspace overview,
// in one process because most of the memory of a hidden one is Quickshell
// itself. scripts/hyprland/resident.sh starts it.
ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property bool busy: search.opened || overview.shown

    SearchRoot { id: search }
    OverviewRoot { id: overview }

    // Drawing a window costs memory Qt keeps afterwards: once both have been
    // closed for a while, a fresh process takes over.
    onBusyChanged: if (busy) renew.stop(); else renew.restart()
    Timer {
        id: renew
        interval: 20000
        onTriggered: Quickshell.execDetached([root.configDir + "/scripts/hyprland/resident.sh", "renew"])
    }

    IpcHandler {
        target: "resident"
        function ping(): string { return "ready"; }
        function state(): string { return (root.busy ? "busy" : "idle") + (overview.previewsStopped ? " stills" : ""); }
    }
}
