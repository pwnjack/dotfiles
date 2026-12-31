import QtQuick
import "style"
import "style/style.mjs" as Style

// Anything that is pressed: a plate that answers, with a glyph, a word or both.
Rectangle {
    id: press
    required property var view
    property string icon: ""
    property string label: ""
    property string name: label
    property string family: view.host.textFont
    property real glyph: 24
    property real textSize: Style.text.heading
    property bool strong: false     // on the accent
    property bool on: false         // held down, or open
    property real rest: 0           // how much of a plate it shows untouched
    signal pressed()

    implicitWidth: Math.max(height, content.implicitWidth + view.px(26))
    radius: view.px(Style.radius.group)
    color: strong || area.pressed ? view.host.accent
        : view.tone(on || area.containsMouse ? rest + 0.1 : rest)
    Behavior on color { Tint {} }
    readonly property color ink: strong || area.pressed ? view.host.overAccent : view.host.foreground
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: if (enabled) pressed()
    Row {
        id: content
        anchors.centerIn: parent
        spacing: press.view.px(10)
        Icon { visible: press.icon !== ""; name: press.icon; size: press.view.px(press.glyph); color: press.ink; anchors.verticalCenter: parent.verticalCenter }
        Text {
            visible: press.label !== ""
            text: press.label
            textFormat: Text.PlainText
            color: press.ink
            font.family: press.family
            font.pixelSize: press.view.px(press.textSize)
            font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
            Accessible.ignored: true
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: press.pressed() }
}
