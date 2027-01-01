import QtQuick
import "style"
import "style/style.mjs" as Style

// A glyph button: the month and year arrows, Upcoming's chevron, the
// day's close. One size and one hover tint, so every icon on the card sits on
// the same 28 px target. `turn` rotates the glyph (the chevron folds by turning).
Rectangle {
    id: button
    required property var card
    property string glyph: ""
    property real turn: 0
    property real glyphSize: Style.icon.large
    property string name: ""
    signal clicked()
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.ignored: name === ""      // a bar that is itself the button names it
    Accessible.onPressAction: if (enabled) clicked()
    implicitWidth: card.px(28)
    implicitHeight: card.px(28)
    radius: card.px(Style.radius.control)
    color: Qt.rgba(card.c.foreground.r, card.c.foreground.g, card.c.foreground.b, hov.containsMouse ? Style.tone.raised : 0)
    Behavior on color { Tint {} }
    Text {
        anchors.centerIn: parent
        text: button.glyph
        Accessible.ignored: true
        rotation: button.turn
        Behavior on rotation { Glide {} }
        color: button.card.c.foreground
        font.family: Style.iconFont
        font.pixelSize: button.card.px(button.glyphSize)
    }
    MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.clicked() }
}
