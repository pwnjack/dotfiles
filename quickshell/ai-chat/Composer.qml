pragma ComponentBehavior: Bound
import QtQuick
import "model.mjs" as Model
import "style/style.mjs" as Style

// Where a message is written: attached pictures, the text, and the row with
// attach, ask about the screen, the model and Send (Stop while a reply runs).
Rectangle {
    id: composer
    required property var panel
    readonly property var controller: panel.controller
    readonly property var send: Model.sendState(field.text, controller.images, controller.model, controller.busy, controller.attaching)
    property alias text: field.text
    signal pickFile()

    function take() { field.forceActiveFocus(); }
    function fill(text) { field.text = text; field.cursorPosition = text.length; take(); }
    function pasteText() { field.paste(); }
    function submit() {
        if (!send.can) return;
        const text = field.text.trim();
        field.text = "";
        controller.send(text);
    }

    height: content.implicitHeight + panel.px(12)
    radius: panel.px(Style.radius.group)
    color: panel.tone(0.06)
    border.width: 1
    border.color: field.activeFocus ? panel.accent : panel.tone(0.18)

    Column {
        id: content
        x: composer.panel.px(6)
        y: composer.panel.px(6)
        width: parent.width - 2 * x
        spacing: composer.panel.px(4)

        Item {
            visible: composer.controller.editing >= 0
            width: parent.width
            height: composer.panel.px(28)
            Text {
                x: composer.panel.px(8)
                anchors.verticalCenter: parent.verticalCenter
                text: "Editing: what came after it is replaced"
                color: composer.panel.dim
                font.family: composer.panel.textFont
                font.pixelSize: composer.panel.px(Style.text.small)
            }
            Press {
                objectName: "cancelEdit"
                panel: composer.panel
                anchors.right: parent.right
                size: composer.panel.px(26)
                label: "Cancel"
                onClicked: composer.controller.cancelEdit()
            }
        }
        Flow {
            visible: composer.controller.images.length > 0 || composer.controller.attaching
            width: parent.width
            padding: composer.panel.px(6)
            spacing: composer.panel.px(8)
            Repeater {
                objectName: "attached"
                model: composer.controller.images
                Picture {
                    id: thumb
                    required property string modelData
                    required property int index
                    panel: composer.panel
                    path: modelData
                    cover: true
                    maxWidth: composer.panel.px(84)
                    maxHeight: composer.panel.px(62)
                    Rectangle {
                        anchors { right: parent.right; top: parent.top; margins: -composer.panel.px(5) }
                        width: composer.panel.px(20)
                        height: width
                        radius: width / 2
                        color: composer.panel.background
                        Press {
                            objectName: "removePicture"
                            panel: composer.panel
                            size: parent.width
                            radius: width / 2
                            glyph: 0xf0156
                            glyphSize: composer.panel.px(12)
                            name: "Remove this picture"
                            onClicked: composer.controller.removeImage(thumb.index)
                        }
                    }
                }
            }
            Text {
                visible: composer.controller.attaching
                height: composer.panel.px(62)
                verticalAlignment: Text.AlignVCenter
                text: "Adding…"
                color: composer.panel.dim
                font.family: composer.panel.textFont
                font.pixelSize: composer.panel.px(Style.text.body)
            }
        }
        Text {
            objectName: "hint"
            visible: text !== ""
            x: composer.panel.px(8)
            width: parent.width - 2 * x
            text: composer.send.hint || composer.controller.hint
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: composer.panel.warn
            font.family: composer.panel.textFont
            font.pixelSize: composer.panel.px(Style.text.body)
        }
        Flickable {
            id: scroll
            width: parent.width
            height: Math.min(composer.panel.px(170), Math.max(composer.panel.px(36), field.implicitHeight))
            contentHeight: field.implicitHeight
            clip: true
            acceptedButtons: Qt.NoButton
            boundsBehavior: Flickable.StopAtBounds
            TextEdit {
                id: field
                objectName: "composer"
                width: scroll.width
                height: Math.max(implicitHeight, scroll.height)
                padding: composer.panel.px(8)
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                focus: true
                color: composer.panel.foreground
                selectionColor: composer.panel.accent
                selectedTextColor: composer.panel.accentInk
                font.family: composer.panel.textFont
                font.pixelSize: composer.panel.px(Style.text.reading)
                Accessible.name: "Message"
                onCursorRectangleChanged: {
                    if (cursorRectangle.y < scroll.contentY) scroll.contentY = cursorRectangle.y;
                    else if (cursorRectangle.y + cursorRectangle.height + padding > scroll.contentY + scroll.height)
                        scroll.contentY = cursorRectangle.y + cursorRectangle.height + padding - scroll.height;
                }
                onTextChanged: composer.controller.hint = ""
                Keys.onPressed: event => {
                    const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                    if (enter && !(event.modifiers & Qt.ShiftModifier)) composer.submit();
                    else if (event.matches(StandardKey.Paste)) composer.controller.paste();
                    else if (event.matches(StandardKey.Copy) && selectedText) composer.controller.copy(composer.panel.plain(selectedText));
                    else if (event.key === Qt.Key_Up && !text && !composer.controller.images.length) composer.controller.editLast();
                    else return;
                    event.accepted = true;
                }
                Text {
                    visible: !field.text && !field.preeditText
                    x: field.padding
                    y: field.padding
                    text: "Ask anything"
                    color: composer.panel.dim
                    font: field.font
                }
            }
        }
        Item {
            width: parent.width
            height: composer.panel.px(36)
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: composer.panel.px(2)
                Press {
                    objectName: "attach"
                    panel: composer.panel
                    glyph: 0xf02e9
                    name: "Attach a picture"
                    enabled: !composer.controller.attaching
                    onClicked: composer.pickFile()
                }
                Press {
                    objectName: "screen"
                    panel: composer.panel
                    glyph: 0xf0e51
                    name: "Ask about part of the screen"
                    enabled: !composer.controller.attaching
                    onClicked: composer.controller.capture()
                }
            }
            Press {
                id: chooser
                objectName: "model"
                panel: composer.panel
                anchors.right: action.left
                anchors.rightMargin: composer.panel.px(6)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, composer.panel.px(300))
                clip: true
                label: (composer.controller.model.name || "Choosing a model…") + "  ▾"
                name: "Model: " + composer.controller.model.name
                onClicked: composer.controller.showSheet("model")
            }
            Press {
                id: action
                objectName: "send"
                panel: composer.panel
                primary: true
                size: composer.panel.px(36)
                anchors.right: parent.right
                enabled: composer.controller.busy || composer.send.can
                glyph: composer.controller.busy ? 0xf04db : 0xf005d
                glyphSize: composer.panel.px(20)
                name: composer.controller.busy ? "Stop" : "Send"
                onClicked: { if (composer.controller.busy) composer.controller.stop(); else composer.submit(); }
            }
        }
    }
}
