import QtQuick
import Quickshell
import Quickshell.Io
import "style.mjs" as Style

// The wallpaper's colours, the fixed-width font and the background setting, for
// every panel. It follows the files, so an open panel changes with them. One
// per process: the search bar, the overview and the volume display share one.
Scope {
    id: theme
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"
    property var palette: ({})
    // A new palette arrived while this runs (not at the start).
    signal repainted()

    readonly property color background: palette.background || "#0e1416"
    readonly property color foreground: palette.foreground || "#dee3e5"
    readonly property color accent: palette.accent || "#82d3e1"
    readonly property color accentInk: palette.onAccent || "#00363d"
    readonly property color error: palette.error || "#ffb4ab"
    readonly property color green: palette.green || "#91d5ac"
    readonly property color yellow: palette.yellow || "#e0c56d"
    readonly property color blue: palette.blue || "#98ccf9"
    // What a panel is drawn on. Hyprland blurs what is behind either.
    property bool glass: false
    readonly property color surface: Qt.alpha(background, glass ? Style.surface.glass : Style.surface.solid)
    // For code and key names. Everything else uses the desktop's own font.
    property string mono: "monospace"

    FileView {
        // Rendered by quickshell/apply_wal_colors.sh.
        path: theme.cacheDir + "/wal/search.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); theme.repainted(); }
        onLoaded: { try { theme.palette = JSON.parse(text()); } catch (error) { /* the built-in colours stay */ } }
    }
    FileView {
        path: theme.configDir + "/options/panel-background"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: theme.glass = text().trim() === "glass"
    }
    FileView {
        path: theme.configDir + "/options/font"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: theme.mono = text().trim() || "monospace"
    }
}
