import QtQuick
import "greet"
import "greet/style"
import "style/style.mjs" as Style

// The password prompt, over the whole screen. The field is the lock screen's.
// A click outside does nothing: an app's question should not vanish by accident.
Item {
    id: view
    required property var controller
    required property var host      // what PasswordField.qml asks of its host
    readonly property color dim: tone(Style.tone.dim)
    readonly property bool moves: true
    property bool details: false
    function px(size) { return Math.round(size * controller.uiScale); }
    function tone(share) { return Qt.tint(controller.background, Qt.alpha(controller.foreground, share)); }
    function take() { field.take(); }

    opacity: 0
    Component.onCompleted: { opacity = 1; take(); }
    Behavior on opacity { Fade {} }
    Rectangle { anchors.fill: parent; color: Qt.alpha(view.controller.background, 0.5) }
    MouseArea { anchors.fill: parent; onClicked: view.take() } // a11y: not a control

    Rectangle {
        objectName: "panel"
        anchors.centerIn: parent
        width: Math.min(parent.width - view.px(32), view.px(400))
        height: content.height + view.px(40)
        radius: view.px(Style.radius.panel)
        color: view.controller.surface
        border.width: 1
        border.color: view.tone(Style.tone.outline)
        Accessible.role: Accessible.Dialog
        Accessible.name: "Allow this change? " + view.host.message
        Column {
            id: content
            x: view.px(20)
            y: x
            width: parent.width - 2 * x
            spacing: view.px(12)
            Item {
                width: parent.width
                height: Math.max(tile.height, words.height)
                Rectangle {
                    id: tile
                    width: view.px(40)
                    height: width
                    radius: view.px(Style.radius.group)
                    color: Qt.alpha(view.controller.foreground, Style.tone.raised)
                    Icon { anchors.centerIn: parent; name: "lock"; size: view.px(22); color: view.controller.accent }
                }
                Column {
                    id: words
                    anchors { left: tile.right; leftMargin: view.px(10); right: parent.right }
                    spacing: view.px(1)
                    Text { text: "Allow this change?"; color: view.controller.foreground; font.pixelSize: view.px(Style.text.title); font.weight: Font.DemiBold }
                    Text {
                        objectName: "message"
                        width: parent.width
                        text: view.host.message
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 6
                        elide: Text.ElideRight
                        color: view.dim
                        font.pixelSize: view.px(Style.text.body)
                    }
                }
            }
            // Whose password. With several administrators, a click takes the next.
            Rectangle {
                id: who
                objectName: "who"
                readonly property bool several: view.host.people > 1
                width: parent.width
                height: view.px(36)
                radius: view.px(Style.radius.control)
                color: Qt.alpha(view.controller.foreground, several && whoArea.containsMouse ? Style.tone.raised : 0)
                Accessible.role: Accessible.Button
                Accessible.name: view.host.person + (several ? ", use another account" : "")
                Accessible.onPressAction: if (enabled && several) view.host.nextPerson()
                Rectangle {
                    id: face
                    width: view.px(32)
                    height: width
                    radius: height / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: view.controller.accent
                    Text { anchors.centerIn: parent; text: view.host.person.slice(0, 1).toUpperCase(); textFormat: Text.PlainText; color: view.controller.accentInk; font.pixelSize: view.px(Style.text.title); font.weight: Font.Bold }
                }
                Text {
                    anchors { left: face.right; leftMargin: view.px(10); verticalCenter: parent.verticalCenter }
                    text: view.host.person
                    textFormat: Text.PlainText
                    color: view.controller.foreground
                    font.pixelSize: view.px(Style.text.body)
                    font.weight: Font.DemiBold
                }
                Text { visible: who.several; anchors { right: parent.right; rightMargin: view.px(8); verticalCenter: parent.verticalCenter } text: "Change"; color: view.dim; font.pixelSize: view.px(Style.text.small) }
                MouseArea { id: whoArea; anchors.fill: parent; enabled: who.several; hoverEnabled: true; onClicked: { view.host.nextPerson(); view.take(); } }
            }
            // The lock screen's field at three quarters of its size.
            PasswordField {
                id: field
                width: parent.width
                height: view.px(45)
                arrow: false
                placeholder: view.host.asks
                view: QtObject {
                    readonly property var host: view.host
                    readonly property bool moves: true
                    readonly property color dim: view.dim
                    function px(size) { return Math.round(size * 0.75 * view.controller.uiScale); }
                    function tone(share) { return view.tone(share); }
                }
            }
            Text {
                objectName: "hint"
                width: parent.width
                height: Math.max(implicitHeight, view.px(16))
                text: view.host.hint.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: view.host.hint.bad ? view.controller.error : view.dim
                font.pixelSize: view.px(Style.text.small)
            }
            Rectangle {
                objectName: "details"
                visible: view.details
                width: parent.width
                height: action.height + view.px(20)
                radius: view.px(Style.radius.group)
                color: Qt.alpha(view.controller.foreground, Style.tone.raised)
                Text { id: action; x: view.px(12); y: view.px(10); width: parent.width - 2 * x; text: view.host.action; textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere; color: view.controller.foreground; font.family: view.controller.mono; font.pixelSize: view.px(Style.text.small) }
            }
            Item {
                width: parent.width
                height: view.px(34)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: view.details ? "Hide details" : "Details"
                    color: more.containsMouse ? view.controller.foreground : view.dim
                    font.pixelSize: view.px(Style.text.body)
                    Accessible.role: Accessible.Button
                    Accessible.name: text
                    Accessible.onPressAction: if (enabled) view.details = !view.details
                    MouseArea { id: more; anchors.fill: parent; anchors.margins: -view.px(6); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { view.details = !view.details; view.take(); } }
                }
                Row {
                    anchors.right: parent.right
                    spacing: view.px(8)
                    NoticeButton { objectName: "cancel"; view: view; text: "Cancel"; onClicked: view.host.cancel() }
                    NoticeButton { objectName: "allow"; view: view; text: "Allow"; strong: true; enabled: view.host.typed !== "" && !view.host.busy; opacity: enabled ? 1 : 0.5; onClicked: view.host.submit() }
                }
            }
        }
    }
}
