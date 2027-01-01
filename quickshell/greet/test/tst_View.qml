import QtQuick
import QtTest
import ".."
import "../style/style.mjs" as Style

Item {
    id: stage
    width: 1920
    height: 1080
    Fake { id: fake }
    View {
        id: view
        anchors.fill: parent
        host: fake
        spot: ({ right: 1800, time: 885, date: 943 })
    }
    TestCase {
        name: "Greet"
        when: windowShown
        function find(name) { const item = findChild(view, name); verify(item, name); return item; }
        function named(name, item) {
            for (const child of (item || view).children) {
                if (child.visible && child.Accessible.name === name && child.Accessible.role === Accessible.Button) return child;
                const inside = named(name, child);
                if (inside) return inside;
            }
            return null;
        }
        function press(item) { verify(item); mouseClick(item, item.width / 2, item.height / 2); wait(30); }
        function clockItem() { return view.children[Array.from(view.children).findIndex(c => c.parts !== undefined)]; }
        function init() {
            fake.typed = ""; fake.busy = fake.done = fake.blocked = fake.capsOn = fake.boot = fake.twelve = false;
            fake.problem = ""; fake.calls = []; fake.layout = "us";
            view.primary = true;
            view.stage = "open";
            view.take();
            tryVerify(() => find("hint").parent.parent.opacity === 1);
            wait(Style.time.cross + 80);
        }
        function cleanup() { if (find("power").on) press(find("power")); if (find("keyboard").on) press(find("keyboard")); }

        function test_types_and_submits() {
            for (const c of "ab 1") keyClick(c);
            compare(fake.typed, "ab 1");
            keyClick(Qt.Key_Backspace);
            compare(fake.typed, "ab ");
            keyClick(Qt.Key_Return);
            compare(fake.calls, ["submit ab "]);
            fake.busy = true;
            keyClick("x");
            compare(fake.typed, "ab ", "nothing is typed while the password is checked");
            fake.busy = false;
            keyClick(Qt.Key_Escape);
            compare(fake.typed, "");
        }
        function test_arrow_needs_text() {
            const send = find("send");
            verify(!send.enabled);
            fake.typed = "x";
            tryCompare(send, "opacity", 1);
            press(send);
            compare(fake.calls, ["submit x"]);
        }
        function test_on_screen_keyboard() {
            press(find("keyboard"));
            tryVerify(() => named("q") !== null);
            wait(Style.time.travel + 80);
            verify(named("è") === null);
            press(named("Shift")); press(named("H")); press(named("i")); press(named("Space"));
            press(named("Symbols")); press(named("@")); press(named("Delete")); press(named("Enter"));
            compare(fake.calls, ["submit Hi "]);
            press(find("layout"));
            tryVerify(() => named("Symbols") !== null);
            press(named("Symbols"));
            tryVerify(() => named("è") !== null);
            // The keyboard leaves the field, the hint and the strip in view.
            const board = named("q").parent.parent.parent, hint = find("hint"), strip = find("power");
            const top = board.mapToItem(view, 0, 0).y, bottom = board.mapToItem(view, 0, board.height).y;
            verify(hint.mapToItem(view, 0, hint.height).y <= top + 1);
            verify(strip.mapToItem(view, 0, 0).y >= bottom);
            fake.blocked = true;
            fake.typed = "";
            press(named("w"));
            compare(fake.typed, "", "a blocked account takes no letters");
        }
        function test_power_asks_twice() {
            press(find("power"));
            const off = find("power-off");
            tryVerify(() => off.parent.parent.opacity === 1);
            wait(Style.time.travel + 50);
            press(off);
            compare(fake.calls, []);
            compare(off.label, "Shut down?");
            press(off);
            compare(fake.calls, ["power off"]);
        }
        // The crossing is over: nothing about the clock has changed for a while, however late frames come.
        function rest(clock) {
            wait(Style.time.cross + 100);
            const now = () => [clock.x, clock.y, clock.width, clock.scale, clock.opacity].join();
            let last, still = 0;
            while (still < 5) { last = now(); wait(50); still = now() === last ? still + 1 : 0; }
        }
        function test_clock_lands_on_the_desktop_clock() {
            const clock = clockItem();
            fuzzyCompare(clock.x + clock.width / 2, 960, 1);
            for (const twelve of [false, true]) {
                fake.twelve = twelve;
                view.stage = "clear";
                rest(clock);
                fuzzyCompare(clock.size * clock.scale, Style.text.desktop, 0.01);
                fuzzyCompare(clock.x + clock.width / 2 + clock.width * clock.scale / 2, 1800, 1);
                fuzzyCompare(clock.y + clock.height / 2, 885, 1);
                fuzzyCompare(clock.opacity, 0.8, 0.01);
                view.stage = "open";
                rest(clock);
            }
        }
        function test_no_desktop_clock() {
            const spot = view.spot;
            view.spot = null;
            view.stage = "clear";
            tryCompare(clockItem(), "opacity", 0);
            view.spot = spot;
        }
        function test_other_monitor_has_no_field() {
            view.primary = false;
            verify(!find("hint").visible);
            view.take();
            keyClick("a"); keyClick("B"); keyClick("c"); keyClick(Qt.Key_Backspace); keyClick(Qt.Key_Return);
            compare(fake.calls, ["submit aB"], "and still takes the keys");
            view.primary = true;
        }
        function test_wrong_password_shakes() {
            fake.problem = "Wrong password. Try again.";
            fake.refusedAgain();
            const box = find("send").parent;
            tryVerify(() => box.transform[0].x !== 0);
            tryVerify(() => box.transform[0].x === 0, 10000);
        }
    }
}
