import QtQuick

// A glyph on a tinted accent tile: what a device, an account or a page result is.
Rectangle {
    id: tile
    required property var theme
    property string glyph: ""
    property string glyphName: ""
    property int size: 30
    implicitWidth: size
    implicitHeight: size
    radius: Math.round(size * 0.27)
    color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.22)
    Text {
        objectName: tile.glyphName
        anchors.centerIn: parent
        text: tile.glyph
        font.family: tile.theme.iconFont; font.pixelSize: Math.round(tile.size * 0.6)
        color: tile.theme.accent
        Accessible.ignored: true
    }
}
