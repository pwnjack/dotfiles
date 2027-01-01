import QtQuick
import Quickshell
import Quickshell.Io
import "search"
import "overview"
import "volume"

// What waits hidden between visits: the search bar, the workspace overview and
// the volume display, in one process because most of the memory of a hidden one is Quickshell
// itself. scripts/hyprland/resident.sh starts it.
ShellRoot {
    id: root
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property bool busy: search.opened || overview.shown

    SearchRoot { id: search; theme: overview.theme }
    OverviewRoot { id: overview }
    VolumeRoot { id: volume; theme: overview.theme }

    // Drawing a window costs memory Qt keeps afterwards: once both have been
    // closed for a while, a fresh process takes over.
    onBusyChanged: if (busy) renew.stop(); else renew.restart()
    Timer {
        id: renew
        interval: 20000
        // Not under a visible volume: it would vanish halfway.
        onTriggered: if (volume.shown) restart(); else Quickshell.execDetached([root.configDir + "/scripts/hyprland/resident.sh", "renew"])
    }

    IpcHandler {
        target: "resident"
        function ping(): string { return "ready"; }
        function state(): string { return (root.busy ? "busy" : "idle") + (overview.previewsStopped ? " stills" : ""); }
    }
}
