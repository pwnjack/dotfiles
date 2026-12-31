import QtQuick
import "greet"
import "greet/model.mjs" as Greet
import "greet/style/style.mjs" as Style

// The login screen: an SDDM theme around the view it shares with the lock
// screen. `sddm`, `config`, `keyboard`, `userModel`, `sessionModel` and
// `primaryScreen` come from the greeter. Everything is imported directly and
// nothing through a Loader: when any of it does not load, SDDM falls back to
// its own built-in screen instead of showing half of this one.
Item {
    id: root
    width: 1920
    height: 1080
    readonly property bool primary: typeof primaryScreen === "undefined" || primaryScreen
    property string stage: "away"

    // The accounts and sessions as plain lists.
    property var people: []
    property var choices: []
    Repeater {
        model: userModel
        Item {
            required property var model
            Component.onCompleted: root.people = root.people.concat([{ login: model.name, name: model.realName || model.name, icon: String(model.icon || "") }])
        }
    }
    Repeater {
        model: sessionModel
        Item { required property var model; Component.onCompleted: root.choices = root.choices.concat([String(model.name)]) }
    }

    QtObject {
        id: host
        readonly property color background: Greet.colour(config.background, "#05090c")
        readonly property color foreground: Greet.colour(config.foreground, "#cfddde")
        readonly property color accent: Greet.colour(config.accent, "#6097a1")
        readonly property color overAccent: Greet.colour(config.onAccent, "#05090c")
        readonly property color error: Greet.colour(config.error, "#ffb4ab")
        readonly property string textFont: config.textFont || "Adwaita Sans"
        readonly property string monoFont: config.monoFont || "monospace"
        readonly property string clockFont: config.clockFont || "Adwaita Sans"
        property date now: new Date()
        readonly property bool twelve: config.clock === "12h"
        readonly property string dateText: now.toLocaleDateString(Qt.locale(), "dddd d MMMM")
        readonly property string deskDate: now.toLocaleDateString(Qt.locale(), "dddd - dd/MM")
        readonly property url wallpaper: Qt.resolvedUrl("Backgrounds/wallpaper.jpg")

        property int person: Math.max(0, root.people.findIndex(someone => someone.login === userModel.lastUser))
        readonly property var who: root.people[person] || { login: userModel.lastUser, name: userModel.lastUser, icon: "" }
        readonly property var users: root.people.map(someone => someone.name)
        readonly property string name: who.name
        // SDDM's stand-in for an account without a picture is not one.
        readonly property url picture: who.icon.endsWith("/.face.icon") ? "" : who.icon
        readonly property bool boot: true

        property string typed: ""
        property bool busy: false
        property bool done: false
        readonly property bool blocked: false
        property string problem: ""
        readonly property bool capsOn: keyboard.capsLock
        readonly property var hint: Greet.hint({ until: 0, now: 0, done, busy, problem, capsOn, finger: false })
        readonly property var layouts: keyboard.layouts.map(layout => layout.shortName)
        readonly property string layout: layouts[keyboard.currentLayout] || "us"
        readonly property var sessions: root.choices
        property int session: Math.max(0, sessionModel.lastIndex)
        readonly property var track: null
        readonly property var powers: [
            { act: "suspend", icon: "sleep", word: "Sleep", ask: false, can: sddm.canSuspend },
            { act: "reboot", icon: "restart", word: "Restart", ask: true, can: sddm.canReboot },
            { act: "powerOff", icon: "power", word: "Shut down", ask: true, can: sddm.canPowerOff }].filter(power => power.can)
        signal refusedAgain()

        function type(text) { if (busy || done) return; typed = text; if (text !== "") problem = ""; }
        function submit() {
            if (busy || done) return;
            busy = true;
            problem = "";
            root.said = "";
            sddm.login(who.login, typed, session);
        }
        function keyPressed(key) {}
        function nextLayout() { keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length; }
        function nextSession() { session = (session + 1) % root.choices.length; }
        function nextUser() { typed = ""; problem = ""; person = (person + 1) % root.people.length; }
        function togglePlaying() {}
        function nextTrack() {}
        function power(act) { sddm[act](); }
    }

    // What PAM says ("The account is locked due to 3 failed logins") comes
    // before the refusal and explains it better.
    property string said: ""
    Connections {
        target: sddm
        function onInformationMessage(message) { if (message === "Authentication failure") return; root.said = root.said === "" ? message : root.said + " " + message; if (!host.busy) host.problem = root.said; }
        // SDDM may say it twice.
        function onLoginFailed() {
            if (!host.busy) return;
            host.busy = false;
            host.typed = "";
            host.problem = root.said || "Wrong password. Try again.";
            root.said = "";
            host.refusedAgain();
        }
        function onLoginSucceeded() { host.busy = false; host.done = true; host.typed = ""; leave.start(); }
    }
    // An answer that never comes must not leave the field shut.
    Timer { running: host.busy; interval: 45000; onTriggered: { host.busy = false; host.problem = "No answer. Try again."; } }
    Timer { running: true; repeat: true; interval: 1000; onTriggered: host.now = new Date() }

    readonly property real deskScale: Number(config.scale) || 1
    View {
        id: view
        anchors.fill: parent
        host: host
        primary: root.primary
        stage: root.stage
        // Nothing to come from at boot; on the way out, the desktop clock.
        spot: {
            if (root.stage !== "clear" || !root.primary || config.deskClock !== "enabled") return null;
            const place = Greet.spot(width / root.deskScale, height / root.deskScale, [0, 0, Number(config.right) || 0, Number(config.bottom) || 0]);
            return { right: place.right * root.deskScale, time: place.time * root.deskScale, date: place.date * root.deskScale };
        }
        spotSize: Style.text.desktop * root.deskScale
        Component.onCompleted: take()
    }
    Timer { running: true; interval: Style.time.fade; onTriggered: { root.stage = "open"; view.take(); console.info("dotfiles-login: ready"); } }
    // The tick is seen before everything clears.
    Timer { id: leave; interval: Style.time.fade; onTriggered: root.stage = "clear" }
}
