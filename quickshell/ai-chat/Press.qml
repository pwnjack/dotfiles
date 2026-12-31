import QtQuick
import "style/style.mjs" as Style

// Every button of the sidebar: a glyph, a word, or both.
Rectangle {
    id: press
    required property var panel
    property int glyph: 0
    property string label: ""
    property string name: label
    property bool primary: false
    property bool wide: false           // a filled row with its words on the left
    property int size: panel.px(32)
    property int glyphSize: panel.px(Style.icon.row)
    readonly property color ink: primary ? panel.accentInk : wide || area.containsMouse || activeFocus ? panel.foreground : panel.dim
    signal clicked()

    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: if (enabled) clicked()
    implicitWidth: label ? row.implicitWidth + panel.px(16) : size
    implicitHeight: size
    radius: panel.px(Style.radius.control)
    opacity: enabled ? 1 : 0.35
    color: primary ? (area.containsMouse ? Qt.lighter(panel.accent, 1.08) : panel.accent)
        : area.containsMouse ? panel.tone(0.12) : wide ? panel.tone(0.06) : "transparent"
    border.width: activeFocus ? 2 : 0
    border.color: primary ? panel.foreground : panel.accent
    activeFocusOnTab: enabled && visible
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Row {
        id: row
        x: press.wide ? press.panel.px(12) : (parent.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        spacing: press.panel.px(6)
        Text {
            visible: press.glyph !== 0
            anchors.verticalCenter: parent.verticalCenter
            text: press.glyph ? String.fromCodePoint(press.glyph) : ""
            Accessible.ignored: true
            color: press.ink
            font.family: press.panel.monoFont
            font.pixelSize: press.glyphSize
        }
        Text {
            visible: press.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: press.label
            textFormat: Text.PlainText
            Accessible.ignored: true
            color: press.ink
            font.family: press.panel.textFont
            font.pixelSize: press.panel.px(Style.text.body)
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: press.clicked()
    }
}
