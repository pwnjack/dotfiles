import QtQuick
import "model.mjs" as Model
import "greet/style"
import "style/style.mjs" as Style

// One notification on the desktop. A click does what the app offers for it, or
// puts it away in the list; the cross removes it.
Rectangle {
    id: popup
    required property var view
    required property var entry
    readonly property var controller: view.controller
    property real shift: 1
    height: content.height + view.px(24)
    radius: view.px(Style.radius.panel)
    color: controller.surface
    border.width: 1
    border.color: entry.urgent ? Qt.alpha(controller.error, 0.7) : Qt.alpha(controller.foreground, Style.tone.outline)
    opacity: 1 - shift
    transform: Translate { x: (popup.controller.set.x === "left" ? -1 : 1) * popup.view.px(40) * popup.shift }
    Component.onCompleted: arrive.start()
    NumberAnimation { id: arrive; target: popup; property: "shift"; to: 0; duration: popup.controller.set.arrive; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curve.travel }

    Accessible.role: Accessible.Button
    Accessible.name: entry.app + ": " + entry.title + (entry.body ? ". " + entry.body : "")
    Accessible.onPressAction: if (enabled) controller.press(entry)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: event => event.button === Qt.MiddleButton ? popup.controller.dismiss(popup.entry) : popup.controller.press(popup.entry)
    }
    Column {
        id: content
        x: popup.view.px(12)
        y: x
        width: parent.width - 2 * x
        spacing: popup.view.px(12)
        Item {
            width: parent.width
            height: Math.max(mark.height, words.height)
            Mark { id: mark; view: popup.view; entry: popup.entry }
            Column {
                id: words
                anchors { left: mark.right; leftMargin: popup.view.px(10); right: cross.left; rightMargin: popup.view.px(6) }
                spacing: popup.view.px(1)
                Text {
                    width: parent.width
                    text: popup.entry.app + " · " + Model.age(popup.entry.at, popup.controller.now)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: popup.view.dim
                    font.pixelSize: popup.view.px(Style.text.small)
                }
                Text {
                    objectName: "title"
                    width: parent.width
                    visible: text !== ""
                    text: popup.entry.title
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: popup.controller.foreground
                    font.pixelSize: popup.view.px(Style.text.title)
                    font.weight: Font.DemiBold
                }
                Text {
                    objectName: "body"
                    width: parent.width
                    visible: text !== ""
                    text: popup.entry.body
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    color: popup.view.dim
                    font.pixelSize: popup.view.px(Style.text.body)
                }
            }
            CloseButton { id: cross; anchors.right: parent.right; view: popup.view; name: "Close " + popup.entry.title; onClicked: popup.controller.dismiss(popup.entry) }
        }
        Extras { width: parent.width; view: popup.view; entry: popup.entry }
    }
}
