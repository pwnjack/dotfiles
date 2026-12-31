import QtQuick

// A host with fixed answers, for the tests and for pictures.
QtObject {
    id: fake
    property color background: "#191113"
    property color foreground: "#f0dee1"
    property color accent: "#ffb1c7"
    property color overAccent: "#4a1628"
    property color error: "#ffb4ab"
    property string textFont: "Adwaita Sans"
    property string monoFont: "monospace"
    property string clockFont: "Adwaita Sans"
    property date now: new Date(2026, 11, 30, 17, 13)
    property bool twelve: false
    property string dateText: "Wednesday 30 December"
    property string deskDate: "Wednesday - 30/12"
    property url wallpaper: ""
    property string name: "Berlin"
    property url picture
    property bool boot: false
    property string typed: ""
    property bool busy: false
    property bool done: false
    property bool blocked: false
    property string problem: ""
    property bool capsOn: false
    property var hint: ({ text: "or touch the fingerprint reader", bad: false })
    property var layouts: ["us", "it"]
    property string layout: "us"
    property var users: []
    property var sessions: []
    property int session: 0
    property var track: ({ title: "Night drive", artist: "Sample artist", art: "", playing: true, canToggle: true, canNext: true })
    property var powers: [{ act: "sleep", icon: "sleep", word: "Sleep", ask: false }, { act: "restart", icon: "restart", word: "Restart", ask: true }, { act: "off", icon: "power", word: "Shut down", ask: true }]
    property var calls: []
    signal refusedAgain()
    function log(what) { calls = calls.concat([what]); }
    function type(text) { typed = text; }
    function submit() { log("submit " + typed); }
    function keyPressed(key) {}
    function nextLayout() { layout = layout === "us" ? "it" : "us"; }
    function nextSession() { log("session"); }
    function nextUser() { log("user"); }
    function togglePlaying() { log("play"); }
    function nextTrack() { log("next"); }
    function power(act) { log("power " + act); }
}
