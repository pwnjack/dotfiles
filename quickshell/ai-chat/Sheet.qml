pragma ComponentBehavior: Bound
import QtQuick
import "style"
import "style/style.mjs" as Style

// The list that slides over the chat: models or saved chats. A search field
// that keeps the focus, and rows the arrow keys walk. The rows come from
// model.mjs: { kind: head | note | model | chat, key, text, detail }.
Rectangle {
    id: sheet
    required property var panel
    property string title
    property string placeholder
    property var rows: []
    property bool shown: false
    property string arming: ""      // the chat whose Delete was pressed once
    signal searched(string query)
    signal picked(var row)
    signal removed(var row)

    function appear() { field.text = ""; list.currentIndex = -1; arming = ""; field.forceActiveFocus(); step(1); list.positionViewAtBeginning(); }
    function pickable(row) { return !!row && (row.kind === "model" || row.kind === "chat"); }
    function step(by) {
        for (let i = list.currentIndex + by; i >= 0 && i < rows.length; i += by)
            if (pickable(rows[i])) { list.currentIndex = i; list.positionViewAtIndex(i, ListView.Contain); return; }
    }
    onShownChanged: if (shown) appear()
    onRowsChanged: { list.currentIndex = -1; step(1); }

    enabled: shown
    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { Fade {} }
    radius: panel.px(Style.radius.panel)
    color: panel.background
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true } // a11y: not a control

    Text {
        x: sheet.panel.px(18)
        height: sheet.panel.px(52)
        verticalAlignment: Text.AlignVCenter
        text: sheet.title
        color: sheet.panel.foreground
        font.family: sheet.panel.textFont
        font.pixelSize: sheet.panel.px(Style.text.title)
        font.weight: Font.DemiBold
    }
    Press {
        panel: sheet.panel
        anchors.right: parent.right
        anchors.rightMargin: sheet.panel.px(10)
        y: sheet.panel.px(10)
        glyph: 0xf0156
        name: "Back to the chat"
        onClicked: sheet.panel.controller.showSheet("")
    }
    Rectangle {
        id: box
        x: sheet.panel.px(14)
        y: sheet.panel.px(54)
        width: parent.width - 2 * x
        height: sheet.panel.px(40)
        radius: sheet.panel.px(Style.radius.group)
        color: sheet.panel.tone(0.06)
        border.width: 1
        border.color: field.activeFocus ? sheet.panel.accent : sheet.panel.tone(0.18)
        TextInput {
            id: field
            objectName: "sheetSearch"
            anchors.fill: parent
            anchors.margins: sheet.panel.px(12)
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            selectByMouse: true
            color: sheet.panel.foreground
            selectionColor: sheet.panel.accent
            selectedTextColor: sheet.panel.accentInk
            font.family: sheet.panel.textFont
            font.pixelSize: sheet.panel.px(Style.text.reading)
            Accessible.name: sheet.placeholder
            onTextEdited: sheet.searched(text)
            Keys.onDownPressed: sheet.step(1)
            Keys.onUpPressed: sheet.step(-1)
            Keys.onReturnPressed: choose()
            Keys.onEnterPressed: choose()
            function choose() { const row = sheet.rows[list.currentIndex]; if (sheet.pickable(row)) sheet.picked(row); }
            Text {
                visible: !field.text
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                text: sheet.placeholder
                color: sheet.panel.dim
                font: field.font
            }
        }
    }
    ListView {
        id: list
        objectName: "sheetList"
        anchors { left: parent.left; right: parent.right; top: box.bottom; bottom: parent.bottom; margins: sheet.panel.px(8) }
        clip: true
        model: sheet.rows
        currentIndex: -1
        highlightFollowsCurrentItem: false
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool pickable: sheet.pickable(modelData)
            readonly property bool chosen: modelData.selected === true || modelData.id === sheet.panel.controller.chatId
            width: ListView.view.width
            height: modelData.kind === "head" ? sheet.panel.px(32) : modelData.kind === "note" ? note.implicitHeight + sheet.panel.px(10)
                : sheet.panel.px(modelData.kind === "chat" && modelData.detail ? 54 : 38)
            radius: sheet.panel.px(Style.radius.control)
            color: !pickable ? "transparent" : chosen ? sheet.panel.accentTone(0.17) : ListView.isCurrentItem ? sheet.panel.tone(0.1) : "transparent"
            Accessible.role: Accessible.ListItem
            Accessible.name: modelData.text
            Accessible.ignored: !pickable
            Accessible.selected: chosen
            Accessible.onPressAction: if (enabled && pickable) sheet.picked(modelData)
            MouseArea {
                anchors.fill: parent
                enabled: row.pickable
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: list.currentIndex = row.index
                onClicked: sheet.picked(row.modelData)
            }
            Text {
                id: note
                visible: !row.pickable
                x: sheet.panel.px(10)
                width: parent.width - 2 * x
                anchors.bottom: row.modelData.kind === "head" ? parent.bottom : undefined
                anchors.bottomMargin: sheet.panel.px(4)
                text: row.pickable ? "" : row.modelData.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: row.modelData.kind === "head" ? sheet.panel.dim : sheet.panel.foreground
                opacity: row.modelData.kind === "head" ? 1 : 0.85
                font.family: sheet.panel.textFont
                font.pixelSize: sheet.panel.px(row.modelData.kind === "head" ? Style.text.small : Style.text.body)
                lineHeight: row.modelData.kind === "head" ? 1 : 1.35
            }
            Column {
                visible: row.pickable
                anchors.verticalCenter: parent.verticalCenter
                x: sheet.panel.px(10)
                width: (side.visible ? side.x : remove.visible ? remove.x : parent.width) - x - sheet.panel.px(8)
                spacing: sheet.panel.px(2)
                Text {
                    width: parent.width
                    text: row.modelData.text
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: sheet.panel.foreground
                    font.family: sheet.panel.textFont
                    font.pixelSize: sheet.panel.px(Style.text.reading)
                }
                Text {
                    visible: row.modelData.kind === "chat" && !!row.modelData.detail
                    width: parent.width
                    text: row.modelData.detail || ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: sheet.panel.dim
                    font.family: sheet.panel.textFont
                    font.pixelSize: sheet.panel.px(Style.text.small)
                }
            }
            Text {
                id: side
                visible: row.modelData.kind === "model" && !!row.modelData.detail
                anchors.right: parent.right
                anchors.rightMargin: sheet.panel.px(10)
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.detail || ""
                textFormat: Text.PlainText
                color: sheet.panel.dim
                font.family: sheet.panel.textFont
                font.pixelSize: sheet.panel.px(Style.text.small)
            }
            // Two presses: a chat is gone for good.
            Press {
                id: remove
                objectName: "deleteChat"
                readonly property bool armed: sheet.arming === row.modelData.key
                panel: sheet.panel
                visible: row.modelData.kind === "chat" && (row.ListView.isCurrentItem || armed)
                anchors.right: parent.right
                anchors.rightMargin: sheet.panel.px(3)
                anchors.verticalCenter: parent.verticalCenter
                glyph: 0xf09e7
                label: armed ? "Delete for good" : ""
                name: armed ? "Delete for good" : "Delete " + row.modelData.text
                onClicked: { if (armed) { sheet.arming = ""; sheet.removed(row.modelData); } else sheet.arming = row.modelData.key; }
            }
        }
    }
}
