pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "model.mjs" as Model

// The search bar (Super+Space). Started hidden at login by
// scripts/hyprland/search-bar.sh and kept running: the window exists only
// while it is open, and closing drops the query, the results and the
// clipboard text. It is the controller of SearchView.qml: this file asks the
// sources and runs the chosen row, model.mjs decides what is shown.
ShellRoot {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || home + "/.cache"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/search-bar"
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || cacheDir + "/search-bar"
    readonly property string helper: configDir + "/scripts/search/search.sh"

    property var palette: ({})
    readonly property color background: palette.background || "#05090c"
    readonly property color foreground: palette.foreground || "#cfddde"
    readonly property color accent: palette.accent || "#6097a1"
    readonly property color accentInk: palette.onAccent || "#05090c"
    property string monoFont: "monospace"

    property bool opened: false
    property string section: "all"
    property string query: ""
    property int selected: 0
    // Set once the user moves the selection: from then on it follows its row,
    // and until then it stays on the best match.
    property bool moved: false
    property string confirming: ""
    property string problem: ""
    property double openedAt: 0
    property double shownAt: 0

    // What each source last gave.
    property var apps: []
    property var windows: []
    property var actions: []
    property var files: []
    property var clips: []
    property var emoji: []
    property var sum: null
    property var usage: ({})
    property var sheet: null
    property var catalog: null

    property var rows: []
    readonly property var current: rows[selected] || null
    // Enter pressed before a program has answered: it applies to the answer.
    property bool queued: false
    readonly property bool filesBusy: filesTimer.running || filesRun.running
    readonly property bool sumBusy: sumTimer.running || sumRun.running
    property var preview: ({ key: "", text: "", image: "" })

    function rebuild() {
        const before = current ? current.key : "";
        rows = Model.build({ query: query, section: section, usage: usage, now: Date.now(), apps: apps, windows: windows,
            actions: actions, files: files, clips: clips, emoji: emoji, sum: sum });
        const at = moved ? rows.findIndex(row => row.key === before) : 0;
        selected = Math.max(0, at);
        if (moved && at < 0) moved = false;
    }
    function select(index) {
        if (index < 0 || index >= rows.length) return;
        selected = index;
        moved = true;
        confirming = "";
        queued = false;
    }
    function step(by) {
        if (!rows.length) return;
        // One step past an end wraps; a page stops there.
        const next = selected + by;
        if (Math.abs(by) > 1) select(Math.max(0, Math.min(rows.length - 1, next)));
        else select((next + rows.length) % rows.length);
    }
    function setSection(id) {
        section = Model.sectionId(id);
        files = [];
        changed();
    }
    function stepSection(by) { setSection(Model.stepSection(section, by)); }
    function setQuery(text) {
        if (text === query) return;
        query = text;
        changed();
    }
    function changed() {
        moved = false;
        queued = false;
        confirming = "";
        problem = "";
        askFiles();
        askSum();
        if ((section === "emoji" || section === "all") && !emoji.length && emojiFile.path === "") emojiFile.path = "/usr/share/rofi-emoji/all_emojis.txt";
        rebuild();
    }

    function open(id) {
        const focused = Hyprland.focusedMonitor;
        overlay.screen = Quickshell.screens.find(s => focused && s.name === focused.name) || Quickshell.screens[0];
        openedAt = Date.now();
        shownAt = 0;
        query = "";
        section = Model.sectionId(id);
        opened = true;
        windowsRun.running = true;
        clipsRun.running = true;
        changed();
    }
    function close() {
        opened = false;
        filesTimer.stop();
        sumTimer.stop();
        filesRun.running = false;
        sumRun.running = false;
        previewRun.running = false;
        query = "";
        rows = [];
        files = [];
        clips = [];
        windows = [];
        sum = null;
        queued = false;
        if (preview.image) Quickshell.execDetached(["rm", "-f", "--", previewRun.file]);
        preview = { key: "", text: "", image: "" };
    }
    function toggle(id) {
        const next = Model.sectionId(id);
        if (!opened) open(next);
        else if (next === section || next === "all") close();
        else setSection(next);
    }

    // ---- running a row

    function activate() {
        const row = current;
        const waiting = !moved && ((sumBusy && section === "all") || (filesBusy && Model.awaitsFiles(row)));
        if (waiting) { queued = true; return; }
        queued = false;
        if (!row) return;
        if (row.kind === "wipe" && confirming !== row.key) { confirming = row.key; return; }
        if (row.kind === "app" || row.kind === "action" || row.kind === "setting") {
            usage = Model.remember(usage, row.key, Date.now());
            usageFile.setText(JSON.stringify(usage));
        }
        const text = query.trim();
        close();
        switch (row.kind) {
        case "app": return launch(row);
        case "window": return dispatch('hl.dsp.focus({ window = "address:' + row.address + '" })');
        case "action": return dispatch(row.run);
        case "setting": return run([configDir + "/scripts/hyprland/settings-panel.sh", row.page]);
        case "file": return run([helper, "open", row.path]);
        case "web": return run([helper, "web", text]);
        case "clip": return feed("clip-copy", row.line, "Could not copy that entry");
        case "wipe": return feed("clip-wipe", "", "Could not clear the clipboard history");
        case "emoji": return feed("copy", row.emoji, "Could not copy the emoji");
        case "sum": return feed("copy", row.value, "Could not copy the result");
        }
    }
    function activateOther() {
        const row = current;
        if (!row || row.kind !== "file") return;
        close();
        run([helper, "reveal", "file://" + row.path.split("/").map(encodeURIComponent).join("/").replace(/'/g, "%27")]);
    }
    function remove() {
        const row = current;
        if (!row || row.kind !== "clip") return;
        feed("clip-delete", row.line, "Could not delete that entry");
        const at = selected;
        clips = clips.filter(clip => clip.key !== row.key);
        rebuild();
        select(Math.min(at, rows.length - 1));
    }
    function run(command) { Quickshell.execDetached({ command: command, workingDirectory: home }); }
    function launch(row) {
        const entry = row.parent || row.entry;
        let command = Array.from(row.entry.command);
        // Quickshell leaves Terminal=true to the caller.
        if (entry.runInTerminal) command = ["xdg-terminal-exec"].concat(command);
        Quickshell.execDetached({ command: command, workingDirectory: entry.workingDirectory || home });
    }
    // A bind often acts on the focused window, or photographs the screen: the
    // bar has to be gone and the focus back first.
    function dispatch(expression) {
        dispatchTimer.expression = expression;
        dispatchTimer.restart();
    }
    Timer {
        id: dispatchTimer
        property string expression
        interval: 90
        onTriggered: root.run(["hyprctl", "dispatch", expression])
    }
    function feed(command, text, failure) {
        feeder.createObject(root, { command: [helper, command], input: text, failure: failure }).running = true;
    }
    Component {
        id: feeder
        Process {
            id: job
            property string input
            property string failure
            stdinEnabled: true
            onStarted: { write(input); stdinEnabled = false; }
            onExited: code => {
                if (code !== 0) Quickshell.execDetached(["notify-send", "-a", "Search", "Search", failure]);
                job.destroy();
            }
        }
    }

    // ---- sources

    function readApps() { apps = Model.appRows(DesktopEntries.applications.values.filter(entry => !entry.noDisplay)); if (opened) rebuild(); }
    Connections { target: DesktopEntries; function onApplicationsChanged() { appsTimer.restart(); } }
    Timer { id: appsTimer; interval: 50; running: true; onTriggered: root.readApps() }

    Process {
        id: windowsRun
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector { onStreamFinished: if (root.opened) { root.windows = Model.windowRows(text); root.rebuild(); } }
    }
    Process {
        id: clipsRun
        command: ["cliphist", "list"]
        stdout: StdioCollector { onStreamFinished: if (root.opened) { root.clips = Model.clipRows(text); root.rebuild(); } }
    }
    function readActions() { actions = Model.actionRows(sheet, catalog); if (opened) rebuild(); }
    Process {
        id: sheetRun
        command: [root.configDir + "/scripts/keybinds/keybinds-sheet.sh", "--json"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { root.sheet = JSON.parse(text); } catch (error) { console.warn("keybinds sheet: " + error); } root.readActions(); } }
    }
    FileView {
        path: root.configDir + "/hypr/config/software/keybinds.lua"
        watchChanges: true
        printErrors: false
        onFileChanged: sheetRun.running = true
    }
    FileView {
        path: root.configDir + "/quickshell/settings-panel/catalog.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.catalog = JSON.parse(text()); } catch (error) { console.warn("settings catalog: " + error); } root.readActions(); }
    }
    FileView {
        id: emojiFile
        printErrors: false
        onLoaded: { root.emoji = Model.emojiRows(text()); if (root.opened) root.rebuild(); }
    }
    FileView {
        id: usageFile
        path: root.stateDir + "/usage.json"
        printErrors: false
        atomicWrites: true
        onLoaded: root.usage = Model.parseUsage(text())
    }
    FileView {
        path: root.cacheDir + "/wal/search.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.palette = JSON.parse(text()); } catch (error) { /* the built-in colours stay */ } }
    }
    FileView {
        path: root.configDir + "/options/font"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.monoFont = text().trim() || "monospace"
    }

    // Files: asked for once typing pauses, and only the last question counts.
    function askFiles() {
        const text = query.trim();
        const wanted = section === "files" || (section === "all" && text.length >= Model.FILE_MIN);
        filesRun.running = false;
        filesTimer.stop();
        if (!wanted || (text && text.length < Model.FILE_MIN)) { files = []; return; }
        filesTimer.restart();
    }
    Timer {
        id: filesTimer
        interval: 90
        onTriggered: {
            const text = root.query.trim();
            filesRun.asked = text;
            filesRun.command = text ? [root.helper, "files", text] : [root.helper, "recent"];
            filesRun.running = true;
        }
    }
    Process {
        id: filesRun
        property string asked
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.opened || filesRun.asked !== root.query.trim()) return;
                root.files = Model.fileRows(text, root.home);
                root.rebuild();
            }
        }
        onExited: code => {
            if (code === 127) root.problem = "Install fd to search files";
            root.answered();
        }
    }
    function askSum() {
        sumRun.running = false;
        sumTimer.stop();
        sum = null;
        if (section === "all" && Model.isSum(query)) sumTimer.restart();
    }
    Timer {
        id: sumTimer
        interval: 40
        onTriggered: {
            sumRun.asked = root.query;
            sumRun.command = [root.helper, "sum", Model.sumText(root.query, Qt.locale().decimalPoint)];
            sumRun.running = true;
        }
    }
    Process {
        id: sumRun
        property string asked
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.opened || sumRun.asked !== root.query) return;
                root.sum = Model.sumRow(root.query, text);
                root.rebuild();
            }
        }
        onExited: code => {
            if (code === 127) root.problem = "Install libqalculate for sums";
            root.answered();
        }
    }
    function answered() { if (queued) Qt.callLater(() => { if (root.queued) root.activate(); }); }

    // The chosen clipboard entry in full, beside the list.
    readonly property var previewRow: opened && section === "clipboard" && current && current.kind === "clip" ? current : null
    onPreviewRowChanged: {
        previewRun.running = false;
        if (previewRow) { if (previewRow.key !== preview.key) previewTimer.restart(); }
        else previewTimer.stop();
    }
    Timer {
        id: previewTimer
        interval: 60
        onTriggered: {
            const row = root.previewRow;
            if (!row) return;
            previewRun.row = row;
            previewRun.command = row.image ? [root.helper, "clip-image", previewRun.file] : [root.helper, "clip-preview"];
            previewRun.stdinEnabled = true;
            previewRun.running = true;
        }
    }
    Process {
        id: previewRun
        readonly property string file: root.runtimeDir + "/search-bar-preview"
        property var row: null
        property int serial: 0
        onStarted: { write(row.line + "\n"); stdinEnabled = false; }
        stdout: StdioCollector { id: previewText }
        onExited: code => {
            if (!row || !root.previewRow || root.previewRow.key !== row.key) return;
            serial += 1;
            root.preview = { key: row.key, text: row.image || code !== 0 ? "" : previewText.text,
                image: row.image && code === 0 ? "file://" + file + "?" + serial : "" };
        }
    }

    function iconSource(name) { return name ? Quickshell.iconPath(name, true) || Quickshell.iconPath(DesktopEntries.heuristicLookup(name)?.icon || "", true) : ""; }

    Component.onCompleted: { const id = Quickshell.env("SEARCH_SECTION"); if (id) open(id); }

    IpcHandler {
        target: "search"
        function ping(): string { return "ready"; }
        function toggle(section: string): void { root.toggle(section); }
        function close(): void { root.close(); }
        // Counts only: what is typed or copied stays out of it.
        function status(): string {
            return JSON.stringify({ opened: root.opened, section: root.section, rows: root.rows.length, selected: root.selected,
                kind: root.current ? root.current.kind : "", apps: root.apps.length, windows: root.windows.length, actions: root.actions.length,
                files: root.files.length, clips: root.clips.length, emoji: root.emoji.length, readyMs: root.shownAt ? root.shownAt - root.openedAt : -1 });
        }
    }

    PanelWindow {
        id: overlay
        visible: root.opened
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "search-bar"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Loader {
            anchors.fill: parent
            active: root.opened
            focus: true
            sourceComponent: SearchView {
                controller: root
                onFramePresented: if (!root.shownAt) root.shownAt = Date.now()
            }
        }
    }
}
