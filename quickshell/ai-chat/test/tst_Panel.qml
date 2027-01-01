import QtQuick
import QtTest
import ".."

Item {
    id: host
    width: 560
    height: 1000

    QtObject {
        id: controller
        property color background: "#1b161c"
        property color surface: "#1b161c"
        property color foreground: "#efe2e8"
        property color accent: "#ffb1c8"
        property color accentInk: "#541d33"
        property color green: "#a9d6a4"
        property color blue: "#a9c8ff"
        property color yellow: "#e6c384"
        property string monoFont: "monospace"
        property string textFont: "sans-serif"
        property real uiScale: 1
        property bool opened: true
        property string chatId: ""
        property string title: ""
        property var messages: []
        property string reply: ""
        property bool busy: false
        property string failure: ""
        property var providers: []
        property var model: ({ full: "gemini:flash", name: "Flash", ready: true, vision: true })
        property var recent: []
        property var chats: []
        property var images: []
        property bool attaching: false
        property int editing: -1
        property string hint: ""
        property string sheet: ""
        signal fill(string text)
        signal insert()
        // Every call the panel makes, as "name" or "name:argument".
        property var calls: []
        function log(name, value) { calls.push(value === undefined ? name : name + ":" + value); }
        function send(text) { log("send", text); }
        function stop() { log("stop"); }
        function retry() { log("retry"); }
        function edit(index) { log("edit", index); }
        function editLast() { log("editLast"); }
        function cancelEdit() { log("cancelEdit"); editing = -1; }
        function newChat() { log("newChat"); }
        function openChat(id) { log("openChat", id); }
        function deleteChat(id) { log("deleteChat", id); }
        function showSheet(name) { log("showSheet", name); sheet = name; }
        function searchChats(query) { log("searchChats", query); }
        function chooseModel(full) { log("chooseModel", full); }
        function attach(paths) { log("attach", paths.join(",")); }
        function paste() { log("paste"); }
        function capture() { log("capture"); }
        function removeImage(index) { log("removeImage", index); }
        function copy(text) { log("copy", text); }
        function openLink(url) { log("openLink", url); }
        function openFile(path) { log("openFile", path); }
        function close() { log("close"); }
    }
    Panel {
        id: panel
        anchors.fill: parent
        controller: controller
        focus: true
    }
    TestCase {
        name: "Panel"
        when: windowShown

        function part(name, parent) {
            const item = findChild(parent || panel, name);
            verify(item !== null, name + " exists");
            return item;
        }
        function user(text) { return { role: "user", text: text, at: 1 }; }
        function answer(text, notice) { return { role: "assistant", text: text, name: "Flash", notice: notice || "", at: 2 }; }
        function long() { return Array.from({ length: 60 }, (_, i) => "Paragraph " + i).join("\n\n"); }
        function init() {
            controller.sheet = "";
            controller.busy = false;
            controller.reply = "";
            controller.failure = "";
            controller.editing = -1;
            controller.images = [];
            controller.hint = "";
            controller.model = { full: "gemini:flash", name: "Flash", ready: true, vision: true };
            controller.messages = [];
            controller.chatId = "";
            panel.setDraft("");
            controller.calls = [];
            waitForRendering(panel, 500);
        }

        function test_sendAndNewLine() {
            const field = part("composer");
            verify(field.activeFocus, "typing works at once");
            verify(!part("send").enabled, "nothing to send");
            field.insert(0, "one");
            keyClick(Qt.Key_Return, Qt.ShiftModifier);
            verify(controller.calls.length === 0 && field.text !== "one", "Shift+Enter is a new line");
            keyClick(Qt.Key_X);
            keyClick(Qt.Key_Return);
            compare(controller.calls, ["send:one\nx"]);
            compare(field.text, "");
        }
        // One highlight round the composer, and none inside it.
        function test_focusIsTheRoundedBorder() {
            const field = part("composer");
            let box = field;
            while (box && !box.pasteText) box = box.parent;
            verify(field.activeFocus && box.radius > 0);
            verify(Qt.colorEqual(box.border.color, controller.accent));
            for (let item = field; item !== box; item = item.parent)
                verify(!(item.border && item.border.width > 0), "no second outline");
        }
        function test_shortcuts() {
            keyClick(Qt.Key_N, Qt.ControlModifier);
            keyClick(Qt.Key_Up);
            keyClick(Qt.Key_V, Qt.ControlModifier);
            keyClick(Qt.Key_M, Qt.ControlModifier);
            keyClick(Qt.Key_Escape);
            keyClick(Qt.Key_Escape);
            compare(controller.calls, ["newChat", "editLast", "paste", "showSheet:model", "showSheet:", "close"]);
        }
        function test_starters() {
            verify(part("empty").visible);
            mouseClick(part("starterScreen"));
            mouseClick(part("starter"));
            compare(controller.calls, ["capture", "send:What is using port 8080?"]);
            controller.model = { full: "gemini:flash", name: "Flash", ready: false, vision: true };
            verify(!part("starterScreen").visible, "no model: how to get one instead");
        }
        function test_replyActions() {
            controller.messages = [user("Hi"), answer("Hello <img src='https://evil.example/x'> **there**", "Stopped.")];
            controller.chatId = "a";
            waitForRendering(panel, 500);
            verify(!part("empty").visible && !part("failure").visible);
            compare(part("byline", part("messages").itemAt(1)).text, "Flash  ·  Stopped.");
            mouseClick(part("edit", part("messages").itemAt(0)));
            mouseClick(part("retry", part("messages").itemAt(1)));
            compare(controller.calls, ["edit:0", "retry"]);
        }
        function test_failureOffersRetry() {
            controller.messages = [user("Hi"), answer(long()), user("Again")];
            controller.failure = "<b>Out</b> of quota";
            controller.chatId = "b";
            tryVerify(() => part("log").contentY >= part("log").contentHeight - part("log").height - 1, 10000, "the failure is in view");
            waitForRendering(panel, 500);
            verify(!part("latest").visible);
            mouseClick(part("again"));
            compare(controller.calls, ["retry"]);
        }
        function test_followsUntilScrolledUp() {
            const log = part("log");
            const atEnd = () => log.contentY >= log.contentHeight - log.height - 1;
            controller.messages = [user("Hi")];
            controller.chatId = "c";
            controller.busy = true;
            controller.reply = long();
            tryVerify(() => log.contentHeight > 2 * log.height && atEnd(), 10000, "follows a reply");
            verify(!part("latest").visible);
            mouseWheel(log, 200, 300, 0, 960);
            tryVerify(() => part("latest").visible, 10000, "scrolling up lets go");
            let place = NaN;
            while (place !== log.contentY) { place = log.contentY; wait(100); }   // the glide has ended
            controller.reply = long() + "\n\n" + long();
            waitForRendering(panel, 500);
            fuzzyCompare(log.contentY, place, 1, "and stays there");
            mouseClick(part("latest"));
            verify(atEnd());
            // The live reply becomes a saved one: a moment with less to show.
            controller.busy = false;
            controller.messages = [user("Hi"), answer(long() + "\n\n" + long())];
            tryVerify(atEnd, 10000);
            verify(!part("latest").visible);
        }
        function test_stop() {
            controller.busy = true;
            mouseClick(part("send"));
            compare(controller.calls, ["stop"]);
        }
        function test_modelPicker() {
            controller.providers = [
                { id: "gemini", name: "Google Gemini", key: "GEMINI_API_KEY", local: false, state: "ready", problem: "",
                    models: [{ id: "flash", name: "Flash", vision: true }, { id: "pro", name: "Pro", vision: true }] },
                { id: "openai", name: "OpenAI", key: "OPENAI_API_KEY", local: false, state: "no-key", problem: "", models: [] }];
            controller.sheet = "model";
            const sheet = part("modelSheet"), field = part("sheetSearch", sheet);
            tryVerify(() => field.activeFocus);
            keyClick(Qt.Key_P); keyClick(Qt.Key_R); keyClick(Qt.Key_O);
            keyClick(Qt.Key_Return);
            compare(controller.calls, ["chooseModel:gemini:pro"]);
        }
        function test_deleteTakesTwoPresses() {
            controller.chats = [{ id: "x", title: "Old chat", updated: Date.now() }];
            controller.sheet = "history";
            const sheet = part("historySheet");
            tryCompare(sheet, "opacity", 1);
            const remove = part("deleteChat", part("sheetList", sheet).itemAtIndex(1));      // under "Today"
            waitForRendering(panel, 500);
            mouseClick(remove);
            compare(controller.calls, []);
            compare(remove.label, "Delete for good");
            mouseClick(remove);
            compare(controller.calls, ["deleteChat:x"]);
        }
        function test_pictures() {
            controller.images = ["/nonexistent/a.png"];
            waitForRendering(panel, 500);
            verify(part("send").enabled, "a picture alone can be sent");
            mouseClick(part("removePicture"));
            compare(controller.calls, ["removeImage:0"]);
        }
    }
}
