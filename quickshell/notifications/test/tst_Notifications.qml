import QtQuick
import QtTest
import ".."
import "../model.mjs" as Model

Item {
    id: host
    width: 900
    height: 700
    QtObject {
        id: fake
        property color background: "#191113"
        property color surface: "#191113"
        property color foreground: "#f0dee1"
        property color accent: "#ffb1c7"
        property color accentInk: "#4a1628"
        property color error: "#ffb4ab"
        property string mono: "monospace"
        property real uiScale: 1
        property var set: Model.settings("")
        property var entries: []
        property bool quiet: false
        property bool held: false
        property double now: 60000
        property var calls: []
        function say(what) { calls = calls.concat([what]); }
        function act(entry, id) { say("act " + entry.title + " " + id); }
        function press(entry) { say("press " + entry.title); }
        function dismiss(entry) { say("dismiss " + entry.title); entries = entries.filter(e => e !== entry); }
        function clear() { say("clear"); entries = []; }
        function clearApp(app) { say("clear " + app); entries = entries.filter(e => e.app !== app); }
        function setQuiet(on) { quiet = on; }
        function close() { say("close"); }
    }
    QtObject {
        id: asker
        property string message: "Authentication is needed to run `/usr/bin/id' as the super user"
        property string action: "org.freedesktop.policykit.exec"
        property string asks: "Password"
        property string person: "Sample"
        property int people: 1
        property string typed: ""
        property string problem: ""
        property bool busy: false
        property bool blocked: false
        property bool done: false
        property bool boot: false
        property bool capsOn: false
        property var hint: ({ text: "", bad: false })
        property color background: fake.background
        property color foreground: fake.foreground
        property color accent: fake.accent
        property color overAccent: fake.accentInk
        property color error: fake.error
        property string textFont: Qt.application.font.family
        property var calls: []
        signal refusedAgain()
        function type(text) { if (text === "" && typed === "") cancel(); else typed = text; }
        function submit() { calls = calls.concat(["submit " + typed]); }
        function cancel() { calls = calls.concat(["cancel"]); }
        function keyPressed(key) {}
        function nextPerson() { calls = calls.concat(["next"]); }
    }
    // An object, as in the shell: a plain one would reach each delegate as a copy.
    Component {
        id: one
        QtObject {
            property string app; property string title; property string body; property double at: 0
            property bool urgent: false; property bool opens: false; property real progress: -1; property var buttons: []
            property int glyph: 0; property string icon; property string picture; property bool wide: false
        }
    }
    Component { id: popups; Popups { anchors.fill: parent; controller: fake } }
    Component { id: list; List { controller: fake; most: 600 } }
    Component { id: prompt; Prompt { anchors.fill: parent; controller: fake; host: asker } }

    TestCase {
        name: "Notifications"
        when: windowShown
        function entry(app, title, more) {
            return one.createObject(host, Object.assign({ app, title }, more || {}));
        }
        function init() {
            fake.calls = []; fake.quiet = false; fake.uiScale = 1; fake.held = false; fake.set = Model.settings("");
            asker.calls = []; asker.typed = ""; asker.people = 1; asker.busy = false; asker.hint = { text: "", bad: false };
        }
        function find(item, test) {
            if (test(item)) return item;
            for (const child of item.children || []) { const hit = find(child, test); if (hit) return hit; }
            return null;
        }
        function named(item, name) { return find(item, i => i.visible && i.Accessible && i.Accessible.name === name); }

        function test_a_popup_shows_text_as_it_is_and_answers() {
            const first = entry("Chat", "Hello <img src='x'>", { body: "line", buttons: [{ id: "r", text: "Reply" }] });
            const view = createTemporaryObject(popups, host, { model: [first] });
            const title = findChild(view, "title");
            compare(title.textFormat, Text.PlainText);
            compare(title.text, first.title);
            mouseClick(named(view, "Reply"));
            mouseClick(named(view, "Close " + first.title));
            mouseClick(title);
            compare(fake.calls, ["act " + first.title + " r", "dismiss " + first.title, "press " + first.title]);
        }
        function test_popups_stay_while_pointed_at() {
            const view = createTemporaryObject(popups, host, { model: [entry("a", "b")] });
            mouseMove(view, 100, 20);
            tryVerify(() => fake.held);
            mouseMove(view, 800, 600);
            tryVerify(() => !fake.held);
        }
        function test_popups_stack_from_the_chosen_edge() {
            fake.set = Model.settings('{"positionY":"bottom"}');
            const view = createTemporaryObject(popups, host, { model: [entry("a", "b"), entry("a", "c")] });
            tryCompare(view.column, "y", view.height - view.column.height);
            verify(view.column.height > 100);
        }
        function test_progress_and_picture_take_room_only_when_there() {
            const view = createTemporaryObject(popups, host, { model: [entry("a", "b"), entry("a", "c", { progress: 0.5 })] });
            tryVerify(() => view.column.children[1].height > view.column.children[0].height);
        }
        function test_the_list_groups_and_opens() {
            fake.entries = [entry("Chat", "three"), entry("Mail", "two"), entry("Chat", "one")];
            const view = createTemporaryObject(list, host);
            compare(view.walk.length, 2);
            mouseClick(named(view, "1 more"));
            compare(view.open, "Chat");
            compare(view.walk.length, 3);
            mouseClick(named(view, "Clear Mail"));
            compare(fake.calls, ["clear Mail"]);
            tryVerify(() => view.height <= 600);
        }
        function test_the_list_by_keys() {
            fake.entries = [entry("Chat", "three"), entry("Mail", "two"), entry("Chat", "one")];
            const view = createTemporaryObject(list, host);
            view.forceActiveFocus();
            keyClick(Qt.Key_Down);
            compare(view.at.title, "three");
            keyClick(Qt.Key_Right);
            keyClick(Qt.Key_Down);
            compare(view.at.title, "one");
            keyClick(Qt.Key_Return);
            keyClick(Qt.Key_Delete);
            compare(view.at.title, "two", "the next one is chosen");
            keyClick(Qt.Key_D);
            verify(fake.quiet);
            keyClick(Qt.Key_Delete, Qt.ShiftModifier);
            keyClick(Qt.Key_Escape);
            compare(fake.calls, ["press one", "dismiss one", "clear", "close"]);
        }
        function test_an_empty_list_says_so() {
            fake.entries = [];
            const view = createTemporaryObject(list, host);
            verify(findChild(view, "none").visible);
            verify(!findChild(view, "clear").visible);
            mouseClick(findChild(view, "quiet"));
            verify(fake.quiet);
        }
        function test_a_long_list_scrolls_to_the_chosen() {
            fake.entries = Array.from({ length: 20 }, (_, i) => entry("App " + i, "title " + i));
            const view = createTemporaryObject(list, host);
            view.forceActiveFocus();
            compare(view.height, 600);
            keyClick(Qt.Key_Up);
            compare(view.at.title, "title 19");
            const row = named(view, "title 19");
            tryVerify(() => { const y = row.mapToItem(view, 0, 0).y; return y > 0 && y + row.height <= view.height; });
        }
        function test_the_prompt_takes_a_password() {
            const view = createTemporaryObject(prompt, host);
            verify(!findChild(view, "allow").enabled);
            keyClick(Qt.Key_A); keyClick(Qt.Key_B);
            compare(asker.typed, "ab");
            keyClick(Qt.Key_Return);
            mouseClick(findChild(view, "allow"));
            keyClick(Qt.Key_Escape);
            compare(asker.typed, "", "Escape empties the field first");
            compare(asker.calls, ["submit ab", "submit ab"]);
            keyClick(Qt.Key_Escape);
            compare(asker.calls[2], "cancel");
        }
        function test_the_prompt_ignores_a_click_outside() {
            const view = createTemporaryObject(prompt, host);
            mouseClick(view, 5, 5);
            compare(asker.calls, []);
            keyClick(Qt.Key_A);
            compare(asker.typed, "a", "and the field keeps the keys");
            mouseClick(findChild(view, "cancel"));
            compare(asker.calls, ["cancel"]);
        }
        function test_the_prompt_says_what_went_wrong() {
            const view = createTemporaryObject(prompt, host);
            asker.hint = { text: "Wrong password. Try again.", bad: true };
            compare(findChild(view, "hint").text, "Wrong password. Try again.");
            verify(Qt.colorEqual(findChild(view, "hint").color, fake.error));
            verify(!findChild(view, "details").visible);
            mouseClick(named(view, "Details"));
            verify(findChild(view, "details").visible);
        }
        function test_another_account() {
            const view = createTemporaryObject(prompt, host);
            mouseClick(findChild(view, "who"));
            compare(asker.calls, []);
            asker.people = 2;
            mouseClick(findChild(view, "who"));
            compare(asker.calls, ["next"]);
        }
        function test_it_fits_every_scale_data() { return [{ tag: "small", scale: 0.8 }, { tag: "4K", scale: 2 }]; }
        function test_it_fits_every_scale(data) {
            fake.uiScale = data.scale;
            const view = createTemporaryObject(prompt, host);
            const panel = findChild(view, "panel"), allow = findChild(view, "allow");
            tryVerify(() => { const p = allow.mapToItem(panel, 0, 0); return p.x > 0 && p.x + allow.width < panel.width && p.y + allow.height < panel.height; });
        }
    }
}
