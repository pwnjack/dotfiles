import QtQuick
import "style"
import "style/style.mjs" as Style
import "greet"

// One choice: a glyph over its word. The accent marks what Enter would press.
Rectangle {
    id: tile
    required property var view
    property string icon: ""
    property string word: ""
    property bool selected: false
    signal pressed()
    signal pointed()
    readonly property color ink: selected ? view.controller.overAccent : view.controller.foreground

    radius: view.px(Style.radius.group)
    color: selected ? view.controller.accent : view.raised
    Behavior on color { Tint {} }
    Accessible.role: Accessible.Button
    Accessible.name: word
    Accessible.focused: selected
    Accessible.onPressAction: if (enabled) pressed()

    Column {
        anchors.centerIn: parent
        spacing: tile.view.px(10)
        Icon {
            visible: tile.icon !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            name: tile.icon
            size: tile.view.px(Style.icon.hero)
            color: tile.ink
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tile.word
            color: tile.ink
            font.pixelSize: tile.view.px(Style.text.title)
            font.weight: Font.Medium
            Accessible.ignored: true
        }
    }
    // Only a pointer that moves selects: the menu may open under a still one.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        property point last: Qt.point(-1, -1)
        onEntered: last = Qt.point(mouseX, mouseY)
        onPositionChanged: mouse => { if (mouse.x !== last.x || mouse.y !== last.y) tile.pointed(); }
        onClicked: tile.pressed()
    }
}
