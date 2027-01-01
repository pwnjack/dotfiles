import QtQuick
import "greet/style"
import "style/style.mjs" as Style

Rectangle {
    id: button
    required property var view
    property string name: "Close"
    signal clicked()
    width: view.px(28)
    height: width
    radius: view.px(Style.radius.control)
    color: Qt.alpha(view.controller.foreground, area.containsMouse ? Style.tone.hover : 0)
    Behavior on color { Tint {} }
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: if (enabled) clicked()
    Text {
        anchors.centerIn: parent
        text: String.fromCodePoint(0xf0156)
        color: button.view.controller.foreground
        font.family: Style.iconFont
        font.pixelSize: button.view.px(Style.icon.row)
        Accessible.ignored: true
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.clicked() }
}
