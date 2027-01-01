import QtQuick
import "greet/style"
import "style/style.mjs" as Style

// A word on a raised plate, or on the accent.
Rectangle {
    id: button
    required property var view
    property string text: ""
    property bool strong: false
    signal clicked()
    implicitWidth: label.implicitWidth + view.px(32)
    implicitHeight: view.px(34)
    radius: view.px(Style.radius.control)
    color: strong ? (area.containsMouse ? Qt.lighter(view.controller.accent, 1.1) : view.controller.accent)
        : Qt.alpha(view.controller.foreground, area.containsMouse ? Style.tone.hover : Style.tone.raised)
    Behavior on color { Tint {} }
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: if (enabled) clicked()
    Text {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, button.width - button.view.px(12))
        text: button.text
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: button.strong ? button.view.controller.accentInk : button.view.controller.foreground
        font.pixelSize: button.view.px(Style.text.body)
        font.weight: Font.Medium
        Accessible.ignored: true
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.clicked() }
}
