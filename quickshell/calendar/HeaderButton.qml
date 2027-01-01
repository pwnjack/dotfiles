import QtQuick
import "style/style.mjs" as Style

// The header's "Today" and "+" buttons. The square one is the card's main action.
Rectangle {
    id: button
    required property var card
    property string label: ""
    property bool square: false
    // A glyph-only button says what it does; a worded one says its label.
    property string name: label
    signal clicked()
    width: square ? card.px(32) : labelText.implicitWidth + card.px(20)
    height: card.px(32)
    radius: card.px(Style.radius.control)
    opacity: enabled ? 1 : 0.4
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: if (enabled) clicked()
    color: square ? (hover.containsMouse ? Qt.lighter(card.c.accent, 1.12) : card.c.accent)
        : Qt.rgba(card.c.foreground.r, card.c.foreground.g, card.c.foreground.b, hover.containsMouse ? Style.tone.hover : Style.tone.raised)
    Text { id: labelText; anchors.centerIn: parent; text: button.label; color: button.square ? button.card.c.accentInk : button.card.c.foreground
        font.pixelSize: button.card.px(button.square ? Style.icon.large : Style.text.body); font.weight: button.square ? Font.Normal : Font.Medium;
        font.family: button.square ? Style.iconFont : Qt.application.font.family; Accessible.ignored: true }
    MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; enabled: button.enabled
        cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: button.clicked() }
}
