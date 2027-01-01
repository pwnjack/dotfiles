import QtQuick
import QtTest
import ".."

Item {
    id: host
    width: 1280
    height: 720
    QtObject {
        id: fake
        property color background: "#05090c"
        property color surface: "#05090c"
        property color foreground: "#cfddde"
        property color accent: "#6097a1"
        property color overAccent: "#05090c"
        property string uptime: "up 3 hours, 12 minutes"
        property string ask: ""
        property var ran: []
        property int closes: 0
        function run(act) { ran = ran.concat([act]); }
        function close() { closes++; }
    }
    Loader { id: loader; anchors.fill: parent; focus: true }
    Component { id: menu; PowerMenu { controller: fake } }
    TestCase {
        name: "PowerMenu"
        when: windowShown
        readonly property var view: loader.item
        function tile(act) { return findChild(view, "tile-" + act); }
        function init() {
            fake.ran = [];
            fake.closes = 0;
            fake.ask = "";
            loader.sourceComponent = menu;
            view.forceActiveFocus();
        }
        function cleanup() { loader.sourceComponent = undefined; }

        function test_enter_locks() {
            keyClick(Qt.Key_Return);
            compare(fake.ran, ["lock"]);
        }
        function test_keys_reach_shut_down() {
            keyClick(Qt.Key_Left);
            keyClick(Qt.Key_Return);
            compare(findChild(view, "heading").text, "Shut down now?");
            keyClick(Qt.Key_Return);
            compare(fake.ran, []);
            verify(tile("poweroff").selected);
            keyClick(Qt.Key_Return);
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Space);
            compare(fake.ran, ["poweroff"]);
        }
        function test_it_can_open_on_the_question() {
            loader.sourceComponent = undefined;
            fake.ask = "logout";
            loader.sourceComponent = menu;
            view.forceActiveFocus();
            compare(findChild(view, "heading").text, "Log out now?");
            keyClick(Qt.Key_Right);
            keyClick(Qt.Key_Return);
            compare(fake.ran, ["logout"]);
        }
        function test_escape_goes_back_then_closes() {
            keyClick(Qt.Key_End);
            keyClick(Qt.Key_Return);
            keyClick(Qt.Key_Escape);
            compare(fake.closes, 0);
            keyClick(Qt.Key_Escape);
            compare(fake.closes, 1);
        }
        function test_a_double_click_does_not_answer() {
            const spot = tile("reboot").mapToItem(view, 60, 60);
            mouseClick(view, spot.x, spot.y);
            verify(tile("cancel"));
            mouseClick(view, spot.x, spot.y);
            compare(fake.ran, []);
            view.changedAt = 0;
            mouseClick(tile("reboot"));
            compare(fake.ran, ["reboot"]);
        }
        function test_outside_closes_and_inside_does_not() {
            mouseClick(findChild(view, "panel"), 4, 30);
            compare(fake.closes, 0);
            mouseClick(view, 10, 10);
            compare(fake.closes, 1);
        }
        function test_everything_fits_data() { return [{ tag: "720p", w: 1280, h: 720 }, { tag: "1440p", w: 2560, h: 1440 }, { tag: "narrow", w: 600, h: 900 }]; }
        function test_everything_fits(data) {
            host.width = data.w;
            host.height = data.h;
            for (const act of ["lock", "suspend", "logout", "reboot", "poweroff"])
                verify(tile(act).childrenRect.width <= tile(act).width, act);
            const heading = findChild(view, "heading"), note = findChild(view, "note");
            compare(note.text, "Up 3 hours, 12 minutes");
            verify(heading.x + heading.width < note.x);
            host.width = 1280;
            host.height = 720;
        }
    }
}
