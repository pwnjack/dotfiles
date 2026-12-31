pragma ComponentBehavior: Bound
import QtQuick
import "style/style.mjs" as Style

// One message: a question on the right with its pictures, or a reply across
// the whole width with who wrote it.
Column {
    id: message
    required property var panel
    property var entry: ({ role: "assistant", text: "" })
    property int position: 0
    property bool last: false
    // A reply still arriving.
    property bool live: false
    readonly property bool mine: entry.role === "user"
    readonly property bool idle: !panel.controller.busy
    spacing: panel.px(6)

    Repeater {
        model: message.mine ? message.entry.images || [] : []
        Picture {
            required property string modelData
            anchors.right: parent.right
            panel: message.panel
            path: modelData
        }
    }
    Rectangle {
        visible: message.mine && !!message.entry.text
        anchors.right: parent.right
        width: Math.min(message.width * 0.88, question.implicitWidth + message.panel.px(28))
        height: question.implicitHeight + message.panel.px(18)
        radius: message.panel.px(Style.radius.group)
        bottomRightRadius: message.panel.px(4)
        color: message.panel.accentTone(0.17)
        TextEdit {
            id: question
            objectName: "question"
            anchors.centerIn: parent
            width: parent.width - message.panel.px(28)
            text: message.mine ? message.entry.text : ""
            textFormat: TextEdit.PlainText
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            color: message.panel.foreground
            selectionColor: message.panel.accent
            selectedTextColor: message.panel.accentInk
            font.family: message.panel.textFont
            font.pixelSize: message.panel.px(Style.text.reading)
            Keys.onPressed: event => {
                if (event.matches(StandardKey.Copy)) { message.panel.controller.copy(message.panel.plain(selectedText)); event.accepted = true; }
            }
        }
    }
    Loader {
        active: !message.mine
        visible: active
        width: parent.width
        sourceComponent: Blocks { panel: message.panel; source: message.entry.text }
    }
    Text {
        objectName: "waiting"
        visible: message.live
        text: message.entry.text ? "●" : "Thinking…"
        textFormat: Text.PlainText
        color: message.entry.text ? message.panel.accent : message.panel.dim
        font.family: message.panel.textFont
        font.pixelSize: message.panel.px(message.entry.text ? Style.text.small : Style.text.reading)
        SequentialAnimation on opacity {
            running: message.live
            loops: Animation.Infinite
            NumberAnimation { to: 0.3; duration: Style.time.pulse; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: Style.time.pulse; easing.type: Easing.InOutSine }
        }
    }
    Item {
        visible: !message.live
        width: parent.width
        height: message.panel.px(26)
        Text {
            objectName: "byline"
            visible: !message.mine
            anchors.left: parent.left
            anchors.right: actions.left
            anchors.rightMargin: message.panel.px(8)
            anchors.verticalCenter: parent.verticalCenter
            text: message.mine ? "" : (message.entry.name || "") + (message.entry.notice ? "  ·  " + message.entry.notice : "")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: message.panel.dim
            font.family: message.panel.textFont
            font.pixelSize: message.panel.px(Style.text.small)
        }
        Row {
            id: actions
            anchors.right: parent.right
            CopyButton { panel: message.panel; name: message.mine ? "Copy this message" : "Copy this reply"; what: message.entry.text || ""; visible: what !== "" }
            Press {
                objectName: "edit"
                panel: message.panel
                visible: message.mine
                enabled: message.idle
                size: message.panel.px(26)
                glyphSize: message.panel.px(13)
                glyph: 0xf03eb
                label: "Edit"
                name: "Edit this message"
                onClicked: message.panel.controller.edit(message.position)
            }
            Press {
                objectName: "retry"
                panel: message.panel
                visible: !message.mine && message.last
                enabled: message.idle
                size: message.panel.px(26)
                glyphSize: message.panel.px(13)
                glyph: 0xf0450
                label: "Retry"
                name: "Ask again"
                onClicked: message.panel.controller.retry()
            }
        }
    }
}
