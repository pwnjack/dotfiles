import QtQuick
import "style"
import "style/style.mjs" as Style

// A keycap and what it does. A click presses it.
Item {
    id: key
    required property var view
    required property string cap
    property string word: ""
    property string name: word
    signal pressed()

    implicitWidth: row.implicitWidth + view.px(18)
    implicitHeight: view.px(36)
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: if (enabled) pressed()

    Row {
        id: row
        anchors.centerIn: parent
        spacing: key.view.px(6)
        Rectangle {
            width: Math.max(height, label.implicitWidth + key.view.px(14))
            height: key.view.px(22)
            radius: key.view.px(Style.radius.mark)
            color: area.pressed || area.containsMouse ? key.view.raisedMore : key.view.raised
            Behavior on color { Tint {} }
            Text {
                id: label
                anchors.centerIn: parent
                text: key.cap
                color: key.view.foreground
                font.family: key.view.monoFont
                font.pixelSize: key.view.px(Style.text.small)
            }
        }
        Text {
            visible: key.word !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: key.word
            color: key.view.dim
            font.pixelSize: key.view.px(Style.text.small)
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: key.pressed() }
}
