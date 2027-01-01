pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.Pam
import "greet"
import "greet/model.mjs" as Greet
import "model.mjs" as Model
import "overview.mjs" as Overview
import "media.mjs" as Media
import "style/style.mjs" as Style

// The lock screen. Started, watched and, when anything goes wrong, replaced by
// hyprlock by scripts/hyprland/lock.sh, which reads the exit code: 10 is the
// only one that means "unlocked by the person". Nothing here can be told to
// unlock from outside: `status` is all the IPC there is.
ShellRoot {
    id: root
    settings.watchFiles: false      // an update of the dotfiles must not reload a lock
    readonly property int unlocked: 10
    readonly property int handOver: 11
    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string cacheDir: Quickshell.env("XDG_CACHE_HOME") || home + "/.cache"
    readonly property string user: Quickshell.env("USER")
    readonly property real grace: Number(Quickshell.env("LOCK_GRACE")) || 0
    readonly property double since: Date.now()
    // Hyprland draws the desktop behind the lock while it opens and leaves
    // (misc:session_lock_xray), so the movement is over the real thing.
    property bool through: Quickshell.env("LOCK_THROUGH") === "1"
    // Before sleep there is no time for a movement.
    readonly property bool atOnce: Quickshell.env("LOCK_AT_ONCE") === "1"
    property bool calm: false
    property bool ready: false      // the desktop has been read
    property string stage: atOnce ? "open" : "away"

    property var palette: ({})
    property var papers: ({})
    property var monitors: []
    property var clients: []
    property string wanted: ""
    property bool deskClock: false
    readonly property var fields: Model.fields(Quickshell.screens.map(screen => screen.name), wanted)

    // ---- the password

    property double until: 0
    property bool fingerReady: false
    property string sent: ""

    QtObject {
        id: host
        readonly property color background: Greet.colour(root.palette.background, "#05090c")
        readonly property color foreground: Greet.colour(root.palette.foreground, "#cfddde")
        readonly property color accent: Greet.colour(root.palette.accent, "#6097a1")
        readonly property color overAccent: Greet.colour(root.palette.onAccent, "#05090c")
        readonly property color error: Greet.colour(root.palette.error, "#ffb4ab")
        property string textFont: "Adwaita Sans"
        property string monoFont: "monospace"
        property string clockFont: "Adwaita Sans"
        readonly property date now: clock.date
        property bool twelve: false
        readonly property string dateText: now.toLocaleDateString(Qt.locale(), "dddd d MMMM")
        readonly property string deskDate: now.toLocaleDateString(Qt.locale(), "dddd - dd/MM")
        readonly property string name: Quickshell.env("LOCK_NAME") || root.user
        readonly property url picture: Quickshell.env("LOCK_PICTURE") || ""
        readonly property bool boot: false
        property string typed: ""
        property bool busy: false
        property bool done: false
        readonly property bool blocked: root.until > clock.date.getTime()
        property string problem: ""
        property bool capsOn: false
        readonly property var hint: Greet.hint({ until: root.until, now: clock.date.getTime(), done, busy, problem, capsOn, finger: root.fingerReady })
        property var layouts: ["us"]
        property string layout: "us"
        readonly property var users: []
        readonly property var sessions: []
        readonly property int session: 0
        readonly property var player: Media.named(Mpris.players.values, root.playing)
        readonly property var track: player ? Media.view({ player, position: 0 }) : null
        readonly property var powers: [
            { act: "suspend", icon: "sleep", word: "Sleep", ask: false },
            { act: "reboot", icon: "restart", word: "Restart", ask: true },
            { act: "poweroff", icon: "power", word: "Shut down", ask: true }]
        signal refusedAgain()

        function type(text) {
            if (busy || done || blocked) return;
            typed = text;
            if (text !== "") problem = "";
        }
        function submit() {
            if (typed === "" || busy || done || blocked) return;
            root.sent = typed;
            busy = true;
            problem = "";
            if (!password.start()) root.fail("the password check did not start");
        }
        function keyPressed(key) { devices.again(); root.wave(); }
        function nextLayout() { Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]); devices.again(); }
        function nextSession() {}
        function nextUser() {}
        function togglePlaying() { player?.togglePlaying(); }
        function nextTrack() { player?.next(); }
        function power(act) { Quickshell.execDetached(["systemctl", act]); }
    }
    function fail(why) { console.warn("lock: " + why + ", handing over to hyprlock"); Qt.exit(handOver); }
    function open() { if (host.done) return; host.done = true; host.busy = false; host.typed = ""; host.problem = ""; finger.abort(); tick.start(); }
    function wave() { if (Model.graced(grace, since, Date.now())) open(); }

    PamContext {
        id: password
        config: "hyprlock"
        user: root.user
        onPamMessage: if (responseRequired) { respond(root.sent); root.sent = ""; }
        onCompleted: result => {
            root.sent = "";
            if (host.done) return;
            if (result === PamResult.Success) { root.open(); return; }
            if (result === PamResult.Error) { root.fail("the password check failed to run"); return; }
            host.busy = false;
            host.typed = "";
            host.problem = "Wrong password. Try again.";
            host.refusedAgain();
            misses.running = true;
        }
    }
    PamContext {
        id: finger
        configDirectory: "pam"
        config: "fingerprint"
        user: root.user
        property double began: 0
        property int early: 0       // checks that ended at once: the reader is not there
        function listen() { if (host.done) return; began = Date.now(); if (!start()) root.fingerReady = false; }
        onCompleted: result => {
            if (host.done) return;
            if (result === PamResult.Success) { root.open(); return; }
            early = Date.now() - began < 1000 ? early + 1 : 0;
            if (early >= 5) root.fingerReady = false; else later.restart();
        }
    }
    Timer { id: later; interval: 1000; onTriggered: finger.listen() }
    Process {
        command: ["fprintd-list", root.user]
        running: true
        stdout: StdioCollector { onStreamFinished: if (Model.hasFinger(text)) { root.fingerReady = true; finger.listen(); } }
    }
    Process {
        id: misses
        command: ["sh", "-c", "faillock --user \"$1\" 2>/dev/null; printf '\\001'; cat /etc/security/faillock.conf 2>/dev/null", "sh", root.user]
        running: true
        stdout: StdioCollector { onStreamFinished: { const [listing, conf] = text.split("\x01"); root.until = Greet.blockedUntil(listing, conf); } }
    }
    SystemClock { id: clock; precision: root.until > 0 ? SystemClock.Seconds : SystemClock.Minutes }
    onUntilChanged: if (until > 0) free.restart()
    // Once a block has run out, count minutes again. It can also be lifted
    // early, with faillock --reset from another terminal.
    Timer {
        id: free
        property int ticks: 0
        interval: 1000; repeat: true
        onTriggered: { if (Date.now() > root.until) { root.until = 0; stop(); } else if (++ticks % 5 === 0) misses.running = true; }
    }

    // ---- opening and leaving

    WlSessionLock {
        id: lock
        locked: true
        // The compositor may refuse or take the lock away: then hyprlock tries.
        onLockedChanged: if (!locked && !host.done) root.fail("the lock was taken away")
        WlSessionLockSurface {
            id: surface
            readonly property string name: screen?.name || ""
            color: "transparent"
            View {
                id: view
                anchors.fill: parent
                host: host
                primary: root.fields.includes(surface.name)
                through: root.through
                moves: !root.calm && !root.atOnce || root.stage === "clear" && !root.calm
                wallpaper: root.paper(surface.name)
                stage: root.stage
                spot: Model.landing({ screen: surface.name, width: surface.width, height: surface.height, monitors: root.monitors, clients: root.clients, wanted: root.wanted, enabled: root.deskClock })
                onPrimaryChanged: take()
                Component.onCompleted: take()
                HoverHandler {
                    property var from: null
                    onPointChanged: {
                        if (!from) from = Qt.point(point.position.x, point.position.y);
                        else if (Model.moved(from, point.position)) root.wave();
                    }
                }
            }
            // Two frames handed to Hyprland: from here on a movement would be seen.
            Connections {
                target: root.covering ? null : view.Window.window
                property int seen: 0
                function onFrameSwapped() {
                    if (root.ready && ++seen >= 2) root.cover(); else view.Window.window.update();
                }
            }
        }
    }
    // Only now: a change on the desktop before the first frame of the lock would
    // be drawn as Hyprland's picture of a dead lock screen.
    property bool covering: false
    function cover() {
        if (covering) return;
        covering = true;
        Quickshell.execDetached(["bash", configDir + "/scripts/desktop-clock/desktop-clock.sh", "hide"]);
        begin();
    }
    function begin() { if (stage === "away") stage = "open"; }
    // A monitor that is off has no frames: three seconds are enough to wait.
    Timer { running: !root.covering && !host.done; interval: 3000; onTriggered: root.cover() }
    // The desktop is out of sight once the opening is over.
    Timer {
        running: root.covering && !host.done
        interval: Style.time.settle + Style.time.cross
        onTriggered: { root.through = false; solid.running = true; }
    }
    Process { id: solid; command: root.xray(false) }
    function xray(on) { return ["hyprctl", "eval", "hl.config({ misc = { session_lock_xray = " + on + " } })"]; }

    // The tick, then the desktop comes back and the clock goes to its place.
    Timer { id: tick; interval: root.calm ? 0 : Style.time.travel; onTriggered: reader.running = true }
    Process {
        id: clear
        command: root.xray(true)
        onExited: code => { root.through = code === 0; root.stage = "clear"; gone.start(); }
    }
    Timer { id: gone; interval: root.calm ? 0 : Style.time.cross + Style.time.fade; onTriggered: back.running = true }
    Process {
        id: back
        command: ["bash", root.configDir + "/scripts/desktop-clock/desktop-clock.sh", "show"]
        onExited: root.leave()
    }
    // Leaves once Hyprland says the session is open: closing the connection any
    // earlier reads as a lock screen that died.
    function leave() { lock.locked = false; asked.running = true; }
    Process {
        id: asked
        command: ["hyprctl", "-j", "locked"]
        stdout: StdioCollector { onStreamFinished: if (/"locked": *false/.test(text)) Qt.exit(root.unlocked); else asked.again.start(); }
        readonly property Timer again: Timer { interval: 30; onTriggered: asked.running = true }
    }
    // The right password was given: nothing above may keep the screen locked.
    Timer { running: host.done; interval: 5000; onTriggered: root.leave() }
    Timer { running: host.done; interval: 15000; onTriggered: root.fail("the session did not open") }

    // ---- what it reads

    Process {
        id: reader
        command: ["hyprctl", "-j", "--batch", "monitors ; clients ; getoption animations:enabled"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const [monitors, clients, animations] = Overview.parseBatch(text);
                    root.monitors = monitors;
                    root.clients = clients;
                    root.calm = Overview.isOff(animations);
                } catch (error) { console.warn("lock: " + error); }
                root.ready = true;
                if (host.done) clear.running = true;
            }
        }
    }
    Process {
        id: devices
        command: ["hyprctl", "-j", "devices"]
        running: true
        function again() { soon.restart(); }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const all = JSON.parse(text), known = Greet.layouts(Greet.mainKeyboard(all));
                    host.layouts = known.codes;
                    host.layout = known.current;
                    host.capsOn = all.keyboards.some(k => k.capsLock);
                } catch (error) { console.warn("lock: " + error); }
            }
        }
    }
    Timer { id: soon; interval: 80; onTriggered: devices.running = true }
    property string playing: ""
    Process {
        command: ["bash", "-c", '. "$1/scripts/hyprland/medialib.sh"; media_player', "bash", root.configDir]
        running: true
        stdout: StdioCollector { onStreamFinished: root.playing = text.trim() }
    }
    function paper(screen) { return "file://" + (papers[screen] || cacheDir + "/current_wallpaper").split("/").map(encodeURIComponent).join("/"); }
    Process {
        command: ["awww", "query"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.papers = Overview.wallpapers(text) }
    }
    // A function: a property bound to text() is still empty while onLoaded runs.
    component Option: FileView { blockLoading: true; printErrors: false; path: root.configDir + "/options/" + file; property string file; function value() { return text().split("\n")[0].trim(); } }
    Option { file: "mainmonitor"; onLoaded: root.wanted = value() }
    Option { file: "desktop-clock"; onLoaded: root.deskClock = value() === "enabled" }
    Option { file: "desktop-clock-font"; onLoaded: if (value()) host.clockFont = value() }
    Option { file: "clock"; onLoaded: host.twelve = value() === "12h" }
    Option { file: "font"; onLoaded: if (value()) host.monoFont = value() }
    FileView {
        path: root.cacheDir + "/wal/search.json"
        blockLoading: true
        printErrors: false
        onLoaded: { try { root.palette = JSON.parse(text()); } catch (error) { /* the built-in colours stay */ } }
    }

    IpcHandler {
        target: "lock"
        // "locked" once Hyprland has confirmed that every monitor is covered.
        function status(): string { return lock.secure ? "locked" : "starting"; }
    }
}
