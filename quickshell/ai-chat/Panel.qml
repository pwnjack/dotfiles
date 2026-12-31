pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import "model.mjs" as Model
import "style/style.mjs" as Style

// The AI sidebar: the chat, the composer under it, and the two lists that
// slide over both. It draws the controller's state and calls its functions:
//   background, foreground, accent, accentInk, green, blue, yellow; monoFont,
//   textFont; uiScale; opened
//   chatId, title, messages; reply (the text still arriving), busy, failure
//   providers (null until known), model (Model.current), recent, chats
//   images, attaching, editing (a message's index or -1), hint, sheet
//   send(text) stop() retry() edit(index) editLast() cancelEdit() newChat()
//   openChat(id) deleteChat(id) showSheet(name) searchChats(query)
//   chooseModel(full) attach(paths) paste() capture() removeImage(index)
//   copy(text) openLink(url) openFile(path) close()
//   signals: fill(text) puts text in the composer, insert() pastes text there
FocusScope {
    id: panel
    required property var controller
    readonly property color background: controller.background
    readonly property color foreground: controller.foreground
    readonly property color accent: controller.accent
    readonly property color accentInk: controller.accentInk
    readonly property color green: controller.green
    readonly property color blue: controller.blue
    readonly property color yellow: controller.yellow
    readonly property color warn: "#e3a857"
    readonly property color linkColor: accent
    readonly property color dim: tone(Style.tone.dim)
    readonly property color well: Qt.rgba(background.r * 0.6, background.g * 0.6, background.b * 0.6, 0.6)
    readonly property string monoFont: controller.monoFont
    readonly property string textFont: controller.textFont
    property string hoveredLink: ""
    readonly property string draft: composer.text

    function px(size) { return Math.round(size * controller.uiScale); }
    function tone(alpha) { return Qt.rgba(foreground.r, foreground.g, foreground.b, alpha); }
    function accentTone(alpha) { return Qt.rgba(accent.r, accent.g, accent.b, alpha); }
    // The foreground mixed into the background, opaque: rich text has no alpha.
    function mix(part) {
        return Qt.rgba(background.r + (foreground.r - background.r) * part, background.g + (foreground.g - background.g) * part,
            background.b + (foreground.b - background.b) * part, 1);
    }
    function hex(color) { return "#" + [color.r, color.g, color.b].map(c => Math.round(c * 255).toString(16).padStart(2, "0")).join(""); }
    // A selection as plain text: Qt marks line ends and padding with its own characters.
    function plain(text) { return text.replace(/[\u2028\u2029]/g, "\n").replace(/\u00a0/g, " "); }
    function setDraft(text) { composer.fill(text); }
    function takeFocus() { composer.take(); }

    Keys.onEscapePressed: {
        if (controller.sheet) controller.showSheet("");
        else if (controller.editing >= 0) controller.cancelEdit();
        else controller.close();
    }
    Keys.onPressed: event => {
        if (!(event.modifiers & Qt.ControlModifier)) return;
        if (event.key === Qt.Key_N) controller.newChat();
        else if (event.key === Qt.Key_H) controller.showSheet(controller.sheet === "history" ? "" : "history");
        else if (event.key === Qt.Key_M) controller.showSheet(controller.sheet === "model" ? "" : "model");
        else if (event.key === Qt.Key_R && !controller.busy) controller.retry();
        else return;
        event.accepted = true;
    }
    Connections {
        target: panel.controller
        function onFill(text) { composer.fill(text); }
        function onInsert() { panel.pasteText(); }
        function onSheetChanged() { if (!panel.controller.sheet) composer.take(); }
        function onChatIdChanged() { log.follow = true; log.toEnd(); }
        function onBusyChanged() { if (panel.controller.busy) { log.follow = true; log.toEnd(); } }
        function onMessagesChanged() { panel.syncMessages(); }
    }
    function pasteText() { composer.pasteText(); }

    // Keyed, so a finished reply is added without drawing the others again.
    function syncMessages() {
        const list = controller.messages;
        for (let i = 0; i < list.length; i++) {
            const key = controller.chatId + " " + Model.messageKey(list[i], i);
            const row = { key: key, json: JSON.stringify(list[i]) };
            if (i >= shown.count) shown.append(row);
            else if (shown.get(i).key !== key || shown.get(i).json !== row.json) shown.set(i, row);
        }
        if (shown.count > list.length) shown.remove(list.length, shown.count - list.length);
    }
    Component.onCompleted: syncMessages()
    ListModel { id: shown }

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: panel.px(Style.radius.panel)
        color: Qt.rgba(panel.background.r, panel.background.g, panel.background.b, 0.84)
        border.width: 1
        border.color: panel.tone(Style.tone.outline)
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: panel.takeFocus() } // a11y: not a control
    }

    Item {
        id: header
        width: parent.width
        height: panel.px(52)
        enabled: !panel.controller.sheet
        Text {
            objectName: "title"
            anchors { left: parent.left; right: buttons.left; verticalCenter: parent.verticalCenter; leftMargin: panel.px(18); rightMargin: panel.px(8) }
            text: panel.controller.title || "New chat"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: panel.foreground
            font.family: panel.textFont
            font.pixelSize: panel.px(Style.text.title)
            font.weight: Font.DemiBold
        }
        Row {
            id: buttons
            anchors { right: parent.right; rightMargin: panel.px(10); verticalCenter: parent.verticalCenter }
            spacing: panel.px(2)
            Press { objectName: "history"; panel: panel; glyph: 0xf02da; name: "Saved chats"; onClicked: panel.controller.showSheet("history") }
            Press { objectName: "newChat"; panel: panel; glyph: 0xf0415; name: "New chat"; onClicked: panel.controller.newChat() }
            Press { objectName: "close"; panel: panel; glyph: 0xf0156; name: "Close the sidebar"; onClicked: panel.controller.close() }
        }
        Rectangle { anchors.bottom: parent.bottom; x: 1; width: parent.width - 2; height: 1; color: panel.tone(0.12) }
    }

    Flickable {
        id: log
        objectName: "log"
        // Stays at the end while a reply arrives, until you scroll up.
        property bool follow: true
        function toEnd() { contentY = Math.max(0, contentHeight - height); }
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: composer.top; bottomMargin: panel.px(6) }
        enabled: !panel.controller.sheet
        contentHeight: column.implicitHeight + panel.px(32)
        clip: true
        acceptedButtons: Qt.NoButton
        boundsBehavior: Flickable.StopAtBounds
        onContentHeightChanged: if (follow) toEnd()
        onHeightChanged: if (follow) toEnd()
        // Only scrolling lets go of the end: contentY also moves when the content shrinks.
        onContentYChanged: {
            if (contentY >= contentHeight - height - panel.px(30)) follow = true;
            else if (movingVertically) follow = false;
        }

        Column {
            id: column
            x: panel.px(18)
            y: panel.px(16)
            width: log.width - 2 * x
            spacing: panel.px(14)
            Repeater {
                objectName: "messages"
                model: shown
                Message {
                    required property string json
                    required property int index
                    width: column.width
                    panel: panel
                    entry: JSON.parse(json)
                    position: index
                    last: index === shown.count - 1
                }
            }
            Loader {
                active: panel.controller.busy
                visible: active
                width: parent.width
                sourceComponent: Message { panel: panel; live: true; entry: ({ role: "assistant", text: panel.controller.reply }) }
            }
            // The question has no reply: say why, and offer to ask again.
            Rectangle {
                objectName: "failure"
                visible: !panel.controller.busy && (panel.controller.failure !== "" || (shown.count > 0 && panel.controller.messages[shown.count - 1]?.role === "user"))
                width: parent.width
                height: Math.max(why.implicitHeight, again.height) + panel.px(16)
                radius: panel.px(Style.radius.group)
                color: Qt.rgba(panel.warn.r, panel.warn.g, panel.warn.b, 0.13)
                Text {
                    id: why
                    anchors { left: parent.left; right: again.left; margins: panel.px(12); verticalCenter: parent.verticalCenter }
                    text: panel.controller.failure || "This question has no reply yet."
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: panel.foreground
                    font.family: panel.textFont
                    font.pixelSize: panel.px(Style.text.body)
                    lineHeight: 1.2
                }
                Press {
                    id: again
                    objectName: "again"
                    panel: panel
                    anchors { right: parent.right; rightMargin: panel.px(8); verticalCenter: parent.verticalCenter }
                    glyph: 0xf0450
                    label: "Retry"
                    onClicked: panel.controller.retry()
                }
            }
        }
    }

    // An empty chat: what to do first, or how to get a model.
    Column {
        objectName: "empty"
        readonly property bool stuck: panel.controller.providers !== null && !panel.controller.model.ready
        visible: shown.count === 0 && !panel.controller.busy
        anchors.centerIn: log
        width: log.width - panel.px(72)
        spacing: panel.px(10)
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: parent.stuck ? "No AI model yet" : "What do you need?"
            color: panel.foreground
            font.family: panel.textFont
            font.pixelSize: panel.px(Style.text.heading)
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: parent.stuck ? "Add an API key to ~/.config/.env, for example GEMINI_API_KEY, or start Ollama. Then open the sidebar again."
                : "Type a question, or paste or drop a picture."
            color: panel.dim
            font.family: panel.textFont
            font.pixelSize: panel.px(Style.text.body)
            lineHeight: 1.3
        }
        Item { width: 1; height: panel.px(4); visible: !parent.stuck }
        Repeater {
            model: ["What is using port 8080?", "Write a script that renames photos by date"]
            Press {
                required property string modelData
                objectName: "starter"
                panel: panel
                wide: true
                size: panel.px(40)
                width: parent.width
                visible: !parent.stuck
                enabled: panel.controller.model.ready
                label: modelData
                onClicked: { panel.takeFocus(); panel.controller.send(modelData); }
            }
        }
        Press {
            objectName: "starterScreen"
            panel: panel
            wide: true
            size: panel.px(40)
            width: parent.width
            visible: !parent.stuck
            label: "Ask about part of the screen"
            onClicked: panel.controller.capture()
        }
    }

    Press {
        objectName: "latest"
        panel: panel
        visible: !log.follow && !panel.controller.sheet
        primary: true
        size: panel.px(30)
        anchors { horizontalCenter: log.horizontalCenter; bottom: log.bottom; bottomMargin: panel.px(6) }
        glyph: 0xf0045
        label: "Latest"
        name: "Go to the latest message"
        onClicked: { log.follow = true; log.toEnd(); }
    }
    // Where a link leads, before it is clicked.
    Rectangle {
        visible: panel.hoveredLink !== ""
        anchors { left: log.left; bottom: log.bottom; leftMargin: panel.px(12) }
        width: Math.min(log.width - panel.px(24), address.implicitWidth + panel.px(18))
        height: address.implicitHeight + panel.px(8)
        radius: panel.px(Style.radius.control)
        color: panel.mix(0.14)
        Text {
            id: address
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - panel.px(18))
            text: panel.hoveredLink
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            color: panel.foreground
            font.family: panel.monoFont
            font.pixelSize: panel.px(Style.text.small)
        }
    }

    Composer {
        id: composer
        panel: panel
        focus: true
        enabled: !panel.controller.sheet
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: panel.px(12) }
        onPickFile: picker.open()
    }

    DropArea {
        id: drop
        anchors.fill: parent
        enabled: !panel.controller.sheet
        onDropped: event => {
            const files = event.hasUrls ? Model.localFiles(event.urls) : [];
            if (files.length) { panel.controller.attach(files); event.accept(Qt.CopyAction); }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: drop.containsDrag
        radius: frame.radius
        color: Qt.rgba(panel.background.r, panel.background.g, panel.background.b, 0.85)
        border.width: 2
        border.color: panel.accent
        Text {
            anchors.centerIn: parent
            text: "Drop a picture to attach it"
            color: panel.foreground
            font.family: panel.textFont
            font.pixelSize: panel.px(Style.text.title)
        }
    }

    Sheet {
        anchors.fill: frame
        anchors.margins: 1
        objectName: "modelSheet"
        panel: panel
        shown: panel.controller.sheet === "model"
        title: "Model"
        placeholder: "Search models"
        property string query: ""
        onShownChanged: query = ""
        onSearched: text => query = text
        rows: Model.pickerRows(panel.controller.providers, panel.controller.recent, query, panel.controller.model.full)
        onPicked: row => panel.controller.chooseModel(row.full)
    }
    Sheet {
        anchors.fill: frame
        anchors.margins: 1
        objectName: "historySheet"
        panel: panel
        shown: panel.controller.sheet === "history"
        title: "Saved chats"
        placeholder: "Search in every chat"
        property string query: ""
        onShownChanged: query = ""
        onSearched: text => { query = text; panel.controller.searchChats(text); }
        rows: Model.historyRows(panel.controller.chats, Date.now(), query)
        onPicked: row => panel.controller.openChat(row.id)
        onRemoved: row => panel.controller.deleteChat(row.id)
    }
    FileDialog {
        id: picker
        title: "Attach a picture"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp *.gif *.avif *.heic *.bmp)"]
        onAccepted: panel.controller.attach(Model.localFiles(selectedFiles))
    }
}
