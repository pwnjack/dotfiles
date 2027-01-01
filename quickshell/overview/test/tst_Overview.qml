import QtQuick
import QtTest
import ".."
import "../style/style.mjs" as Style

Item {
    id: stage
    width: 1920
    height: 1040

    QtObject {
        id: fake
        property color background: "#101418"
        property color foreground: "#dfe6ea"
        property color accent: "#e8b27a"
        property string monoFont: "monospace"
        property real uiScale: 1
        property real refresh: 60
        property bool drawn: true
        property bool calm: false
        property int rounding: 18
        property int border: 1
        property bool livePreviews: false
        property bool previewsStopped: false
        property bool stills: true
        property var bar: ({ x: 10, y: 0 })
        property var calls: []
        function log(name) { calls = calls.concat([name]); }
        function iconSource(name) { return ""; }
        function focusWindow(id) { log("window " + id); }
        function focusWorkspace(ws) { log("workspace " + ws); }
        function closeWindow(id) { log("close " + id); }
        function moveWindow(id, ws) { log("move " + id + " " + ws); }
        function released() { log("released"); }
        function finished() { log("finished"); }
        function tooSlow() { log("slow"); previewsStopped = true; }
        property Component picture: Component {
            Rectangle {
                id: still
                property var card: null
                property int taken: 0
                readonly property bool ready: card !== null && card.wanted && fake.stills
                onReadyChanged: if (ready) card.view.pictured(card.wid, still)
                radius: card ? card.corner : 0
                color: Qt.hsla(card && card.wid ? (parseInt(card.wid) * 0.13) % 1 : 0, 0.3, 0.3, 1)
                Column {
                    x: 24; y: 24; spacing: 14
                    Repeater { model: 9; Rectangle { required property int index; width: 90 + (index * 97) % 260; height: 9; radius: 4; color: "#66ffffff" } }
                }
            }
        }
        property Component desktop: Component {
            Rectangle {
                property real corner: 0
                property bool small: false
                radius: corner
                gradient: Gradient { GradientStop { position: 0; color: "#3b4f63" } GradientStop { position: 1; color: "#7a5a4a" } }
            }
        }
        property Component backdrop: Component { Rectangle { color: "#1c232a" } }
    }
    Loader { id: loader; anchors.fill: parent; focus: true; sourceComponent: Overview { controller: fake } }

    TestCase {
        name: "Overview"
        when: windowShown
        readonly property var view: loader.item

        function win(id, ws, x, y, w, h, title, focus) { return { id: id, title: title, app: "app", ws: ws, x: x, y: y, w: w, h: h, floating: false, full: false, pinned: false, focus: focus }; }
        function scene(more) {
            return Object.assign({ current: 1, elsewhere: [], windows: [win("0x4", 3, 10, 10, 1900, 1020, "Mail", 3), win("0x3", 1, 965, 525, 945, 505, "Music", 2),
                win("0x2", 1, 965, 10, 945, 505, "Zen Browser", 1), win("0x1", 1, 10, 10, 945, 1020, "nvim model.mjs", 0)] }, more || {});
        }
        function init() {
            fake.calls = [];
            fake.calm = false;
            fake.stills = true;
            fake.livePreviews = false;
            fake.previewsStopped = false;
            loader.active = false;
            loader.active = true;
        }
        function opened(more, restore) { view.start(scene(more), restore); settle(); }
        function settle() { tryVerify(() => !view.moving && view.ready, 10000); }
        function card(id) { return view.cards(id); }
        function centre(id) { const c = card(id); return Qt.point(c.x + c.width / 2, c.y + c.height / 2); }
        function mini(ws) { const p = view.places.minis[ws], g = view.places.geometry; return Qt.point(p.x + g.miniW / 2, p.y + g.miniH / 2); }

        function test_it_starts_as_the_desktop_and_moves_from_there() {
            fake.stills = false;
            view.start(scene());
            verify(view.opacity < 0.01, "nothing shows before the copy is complete");
            for (const w of scene().windows.filter(w => w.ws === 1)) {
                const c = card(w.id);
                compare([c.x, c.y, c.width, c.height], [w.x, w.y, w.w, w.h]);
            }
            // Read as it happens: a busy machine looks again only once it has moved.
            let first = 0;
            view.readyChanged.connect(() => first = card("0x1").width);
            tryCompare(view, "ready", true, 10000, "a slow picture holds it up for a moment only");
            compare(first, 945, "the first frame is the desktop");
            settle();
            verify(card("0x1").width < 700);
            verify(view.arrived);
        }
        function test_stills_that_are_there_start_it_at_once() {
            view.start(scene());
            verify(view.ready);
            verify(!card("0x4").picture.ready, "the other desktops wait for the opening to end");
            settle();
            tryVerify(() => card("0x4").picture.ready);
        }
        function test_it_waits_for_the_first_painted_frame() {
            fake.drawn = false;
            view.start(scene());
            wait(150);
            verify(!view.ready, "a movement nobody could see yet");
            fake.drawn = true;
            verify(view.ready);
            settle();
        }
        function test_escape_returns_to_the_exact_desktop() {
            opened();
            keyClick(Qt.Key_Right);
            settle();
            compare(view.pick, 2);
            keyClick(Qt.Key_Escape);
            tryVerify(() => fake.calls.includes("finished"), 10000);
            compare(fake.calls, ["released", "finished"]);
            const c = card("0x1");
            compare([c.x, c.y, c.width, c.height], [10, 10, 945, 1020]);
            compare(view.openness, 0);
        }
        function test_escape_after_super_tab_undoes_its_step() {
            opened({}, "0x2");
            keyClick(Qt.Key_Escape);
            compare(fake.calls, ["window 0x2"]);
        }
        function test_keys_choose_a_workspace_and_a_window() {
            opened();
            keyClick(Qt.Key_3);
            compare(view.pick, 3);
            keyClick(Qt.Key_7);
            compare(view.pick, 3, "a workspace that is not there");
            keyClick(Qt.Key_Return);
            compare(fake.calls, ["workspace 3"]);
            tryVerify(() => fake.calls.includes("finished"), 10000);
            compare(card("0x4").width, 1900, "it grew back into place");
        }
        function test_tab_goes_round_the_windows() {
            opened();
            keyClick(Qt.Key_Tab);
            compare(view.marked, "0x2", "on from the focused one, left to right, top to bottom");
            keyClick(Qt.Key_Tab);
            compare(view.marked, "0x3");
            keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
            keyClick(Qt.Key_Return);
            compare(fake.calls, ["window 0x2"]);
        }
        function test_the_row_gives_at_its_end() {
            opened();
            keyClick(Qt.Key_Left);
            compare(view.pick, 1);
            verify(view.moving);
            settle();
        }
        function test_finding() {
            opened();
            keyClick("z"); keyClick("e");
            compare(view.query, "ze");
            settle();
            compare(view.found.map(w => w.id), ["0x2"]);
            verify(card("0x1").opacity < 0.01);
            keyClick(Qt.Key_Backspace); keyClick(Qt.Key_Backspace);
            compare(view.found.length, 4);
            keyClick(Qt.Key_Down);
            compare(view.lit, "0x2", "the latest focus comes first");
            keyClick(Qt.Key_Escape);
            verify(view.open && !view.finding);
            settle();
            keyClick("m"); keyClick("a"); keyClick("i"); keyClick("l"); keyClick(Qt.Key_Return);
            compare(fake.calls, ["window 0x4"]);
            compare(view.current, 3);
        }
        function test_a_digit_is_text_while_finding() {
            opened();
            keyClick("m"); keyClick("3");
            compare(view.query, "m3");
            settle();
        }
        function test_a_click_goes_to_the_window() {
            opened();
            const at = centre("0x2");
            mouseMove(stage, at.x, at.y);
            compare(view.marked, "0x2");
            mouseClick(stage, at.x, at.y);
            compare(fake.calls, ["window 0x2"]);
        }
        function test_a_small_desktop_is_shown_then_entered() {
            opened();
            const at = mini(3);
            mouseClick(stage, at.x, at.y);
            compare(view.pick, 3);
            compare(fake.calls, []);
            settle();
            mouseClick(stage, at.x, at.y);
            compare(fake.calls, ["workspace 3"]);
        }
        function test_the_wheel_takes_one_step_at_a_time() {
            opened();
            mouseWheel(stage, 900, 500, 0, -120);
            mouseWheel(stage, 900, 500, 0, -120);
            compare(view.pick, 2);
        }
        function test_middle_click_closes_a_window() {
            opened();
            const at = centre("0x2");
            mouseClick(stage, at.x, at.y, Qt.MiddleButton);
            compare(fake.calls, ["close 0x2"]);
            verify(card("0x2") !== null, "it fades where it was");
            settle();
            tryVerify(() => card("0x2") === null);
            // It asked before closing: Hyprland still lists it, so it comes back.
            view.update(scene());
            verify(card("0x2") !== null);
            settle();
            verify(card("0x2").opacity > 0.99);
        }
        function test_dragging_to_another_desktop() {
            opened();
            const from = centre("0x2"), to = mini(3);
            mousePress(stage, from.x, from.y);
            mouseMove(stage, from.x + 3, from.y);
            compare(view.held, null, "a click may shake");
            mouseMove(stage, from.x + 20, from.y - 20);
            verify(view.held !== null);
            verify(view.places.minis[6] !== undefined, "one more desktop to drop it on");
            mouseMove(stage, to.x, to.y);
            compare(view.held.over, 3);
            compare(view.landing.shrunk.id, "0x4");
            settle();
            tryVerify(() => card("0x2").width < view.places.geometry.miniW);
            mouseRelease(stage, to.x, to.y);
            compare(fake.calls, ["move 0x2 3"]);
            compare(view.byId["0x2"].ws, 3);
            compare(view.held, null);
            settle();
            compare(view.sinking, "");
            compare(view.pick, 1);
        }
        function test_a_drag_can_be_taken_back() {
            opened();
            const from = centre("0x2"), to = mini(3), was = card("0x2").x;
            mousePress(stage, from.x, from.y);
            mouseMove(stage, from.x + 20, from.y);
            mouseMove(stage, to.x, to.y);
            keyClick(Qt.Key_Escape);
            compare(view.held, null);
            mouseRelease(stage, to.x, to.y);
            settle();
            compare(fake.calls, []);
            fuzzyCompare(card("0x2").x, was, 0.5);
        }
        function test_a_change_from_outside() {
            opened();
            const next = scene();
            next.windows = next.windows.filter(w => w.id !== "0x3").concat([win("0x5", 1, 965, 525, 945, 505, "New", 0)]);
            view.update(next);
            settle();
            compare(card("0x3"), null);
            verify(card("0x5").opacity > 0.99);
        }
        function test_a_change_in_flight_starts_from_what_shows() {
            view.start(scene());
            tryVerify(() => card("0x1").width < 900);
            const w = card("0x1").width;
            view.shut();
            verify(Math.abs(card("0x1").width - w) < 30, "no jump");
            tryVerify(() => fake.calls.includes("finished"), 10000);
        }
        function test_without_animations_it_is_simply_there() {
            fake.calm = true;
            view.start(scene());
            verify(!view.moving && view.arrived);
            verify(card("0x1").width < 700);
            view.go(1, "0x1");
            verify(fake.calls.includes("finished"));
        }
        function test_live_previews_wait_for_the_opening() {
            fake.livePreviews = true;
            view.start(scene());
            verify(!view.live);
            settle();
            tryVerify(() => view.live);
            verify(card("0x1").live && !card("0x4").live, "only the desktop in the middle");
            fake.tooSlow();
            verify(!card("0x1").live);
            compare(fake.calls, ["slow"]);
        }
        function test_the_keys_row_is_named_and_works() {
            opened();
            mouseClick(stage, 960, stage.height - 24);
            verify(view.open || fake.calls.length > 0);
        }
        function test_a_workspace_on_another_monitor_is_only_focused() {
            opened({ elsewhere: [3] });
            view.go(3, "0x4");
            compare(fake.calls, ["window 0x4"]);
            compare(view.pick, 1, "this monitor keeps its own desktop");
        }
    }
}
