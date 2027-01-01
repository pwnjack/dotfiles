import QtQuick
import QtTest
import ".."
import "../model.mjs" as Model

Item {
    id: stage
    width: 1920
    height: 1080

    QtObject {
        id: fake
        property color background: "#101010"
        property color surface: "#101010"
        property color foreground: "#eeeeee"
        property color accent: "#ffb1c7"
        property color accentInk: "#5b1130"
        property string monoFont: "monospace"
        property string section: "all"
        property string query: ""
        property string confirming: ""
        property string problem: ""
        property bool filesBusy: false
        property int selected: 0
        property var rows: []
        readonly property var current: rows[selected] || null
        property var preview: ({ key: "", text: "", image: "" })
        property var calls: []
        function log(name) { calls = calls.concat([name]); }
        function setQuery(text) { query = text; }
        function setSection(id) { section = id; log("section " + id); }
        function stepSection(by) { log("tab " + by); }
        function step(by) { log("step " + by); }
        function select(index) { selected = index; }
        function activate() { log("activate " + selected); }
        function activateOther() { log("other"); }
        function remove() { log("remove"); }
        function close() { log("close"); }
        function iconSource(name) { return ""; }
    }
    // Loaded as shell.qml loads it: the field has to take the focus by itself.
    Loader { id: loader; anchors.fill: parent; focus: true; sourceComponent: SearchView { controller: fake } }

    TestCase {
        name: "Search"
        readonly property Item view: loader.item
        when: windowShown

        function row(kind, title, more) { return Object.assign({ key: kind + title, kind: kind, group: kind, title: title, detail: "", header: false }, more || {}); }
        function all(item, name, out) {
            out = out || [];
            for (const child of item.children) {
                if (child.objectName === name && child.visible) out.push(child);
                all(child, name, out);
            }
            return out;
        }
        function init() {
            fake.section = "all";
            fake.query = "";
            fake.selected = 0;
            fake.confirming = "";
            fake.problem = "";
            fake.rows = [row("app", "Zen", { header: true }), row("app", "Ghostty"), row("file", "cv.pdf", { header: true, detail: "~/Documents" })];
            fake.calls = [];
            loader.active = false;
            loader.active = true;
            waitForRendering(view);
        }

        function test_typing_and_keys() {
            keyClick("z"); keyClick("e");
            compare(fake.query, "ze");
            keyClick(Qt.Key_Down); keyClick(Qt.Key_Up); keyClick(Qt.Key_N, Qt.ControlModifier); keyClick(Qt.Key_PageDown);
            keyClick(Qt.Key_Tab); keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
            keyClick(Qt.Key_Return); keyClick(Qt.Key_Return, Qt.ControlModifier); keyClick(Qt.Key_Delete, Qt.ShiftModifier);
            keyClick(Qt.Key_Escape);
            compare(fake.calls, ["step 1", "step -1", "step 1", "step 8", "tab 1", "tab -1", "activate 0", "other", "remove", "close"]);
            compare(fake.query, "ze", "none of them types");
        }
        function test_backspace_leaves_a_section_only_when_empty() {
            fake.section = "files";
            keyClick("a"); keyClick(Qt.Key_Backspace);
            compare(fake.calls, []);
            keyClick(Qt.Key_Backspace);
            compare(fake.calls, ["section all"]);
        }
        function test_clicks() {
            const rows = all(view, "row");
            compare(rows.length, 3);
            mouseClick(rows[1]);
            compare(fake.calls, ["activate 1"]);
            mouseClick(all(view, "tab-emoji")[0]);
            compare(fake.section, "emoji");
            fake.calls = [];
            mouseClick(all(view, "card")[0], 300, 20);
            compare(fake.calls, [], "the card swallows clicks");
            mouseClick(view, 5, 5);
            compare(fake.calls, ["close"]);
        }
        function test_headings_and_sum() {
            compare(all(view, "heading").map(item => item.text), ["app", "file"]);
            fake.rows = [row("sum", "43.2", { header: true, detail: "18% of 240 =" })];
            waitForRendering(view);
            compare(all(view, "result")[0].text, "43.2");
        }
        function test_outside_text_is_plain() {
            fake.rows = [row("window", "<img src='http://x/y'>")];
            waitForRendering(view);
            const title = all(view, "title")[0];
            compare(title.textFormat, Text.PlainText);
        }
        function test_long_text_stays_inside() {
            fake.rows = [row("action", "word ".repeat(80), { keys: ["Super", "Shift", "R"], detail: "detail ".repeat(40) })];
            waitForRendering(view);
            const title = all(view, "title")[0], body = all(view, "row")[0];
            verify(title.truncated);
            verify(title.mapToItem(body, title.width, 0).x < body.width - 100);
        }
        function test_selection_stays_in_view() {
            fake.rows = Array.from({ length: 60 }, (_, index) => row("app", "App " + index));
            waitForRendering(view);
            fake.selected = 59;
            const list = all(view, "list")[0];
            tryVerify(() => list.contentY > 60 * 40 - list.height);
            fake.selected = 0;
            tryVerify(() => list.contentY <= 0);
        }
        function test_empty_and_hints() {
            fake.rows = [];
            compare(all(view, "empty")[0].text, "Nothing found");
            fake.problem = "Install fd to search files";
            compare(all(view, "empty")[0].text, fake.problem);
            fake.problem = "";
            fake.rows = [row("file", "a")];
            verify(all(view, "hints")[0].text.includes("Show in folder"));
        }
        // test/model.mjs runs in Node; the bar runs the model in QML's engine,
        // which lacks some of what Node has. Every source and rule once here.
        function test_model_in_the_qml_engine() {
            const usage = Model.remember(Model.remember({}, "app:zen", 5), "app:zen", 6);
            compare(usage["app:zen"].count, 2);
            compare(Model.parseUsage(JSON.stringify(usage))["app:zen"].last, 6);
            const entry = { id: "zen", name: "Zen Browser", genericName: "", comment: "", keywords: ["web"], icon: "zen", actions: [{ id: "p", name: "Private" }] };
            const state = {
                query: "zen", section: "all", usage: usage, now: 7, sum: Model.sumRow("2+2", "4"), apps: Model.appRows([entry]),
                windows: Model.windowRows('[{"address":"0xa1","title":"Zen","class":"zen","focusHistoryID":1,"mapped":true,"workspace":{"name":"2"}}]'),
                actions: Model.actionRows({ sections: [{ name: "x", rows: [{ keys: ["Super"], label: "Zen mode", run: "r" }] }] }, { categories: [{ id: "a", title: "Zen", icon: "f0" }], rows: [{ id: "b", title: "Zenith", category: "a" }] }),
                files: Model.fileRows("/h/zen.txt\0/h/zen/\0", "/h"), clips: Model.clipRows("1\tzen garden\n"), emoji: Model.emojiRows("Z\tg\ts\tzen symbol\tk | l\n")
            };
            const kinds = Model.build(state).map(row => row.kind);
            for (const kind of ["sum", "app", "window", "action", "setting", "file", "clip", "emoji", "web"]) verify(kinds.includes(kind), kind);
            for (const section of Model.SECTIONS) verify(Model.build(Object.assign({}, state, { section: section.id, query: "" })).length > 0, section.id);
            verify(Model.isSum("18% di 240"));
            compare(Model.sumText("1.000,5 to C", ","), "1000.5 to °C");
            compare(Model.score("perche", "Perché"), 100);
        }
        function test_preview_only_beside_a_clip() {
            fake.section = "clipboard";
            fake.rows = [row("clip", "hello"), Object.assign({ header: false }, Model.WIPE)];
            fake.preview = { key: "cliphello", text: "hello there", image: "" };
            waitForRendering(view);
            compare(all(view, "preview").length, 1);
            fake.selected = 1;
            compare(all(view, "preview").length, 0);
        }
    }
}
