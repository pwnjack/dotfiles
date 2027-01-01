import QtQuick
import "model.mjs" as Model
import "style/style.mjs" as Style

// Who it is from: a picture the app sent, a glyph for this desktop's own
// scripts, the app's icon, or a bell.
Rectangle {
    id: mark
    required property var view
    required property var entry
    property real size: 40
    readonly property int code: entry.glyph
    readonly property bool pictured: entry.picture !== "" && !entry.wide && face.status === Image.Ready
    readonly property bool drawn: !pictured && code === 0 && icon.status === Image.Ready
    width: view.px(size)
    height: width
    readonly property bool small: size <= 24
    radius: view.px(small ? Style.radius.control : Style.radius.group)
    color: Qt.alpha(view.controller.foreground, Style.tone.raised)
    Accessible.ignored: true
    Picture { id: face; view: mark.view; anchors.fill: parent; radius: mark.radius; visible: mark.pictured; source: mark.entry.wide ? "" : mark.entry.picture }
    Image {
        id: icon
        anchors.centerIn: parent
        width: parent.width * 0.6
        height: width
        sourceSize: Qt.size(mark.view.px(48), mark.view.px(48))
        visible: mark.drawn
        source: mark.code ? "" : mark.entry.icon
        asynchronous: true
    }
    Text {
        anchors.centerIn: parent
        visible: !mark.pictured && !mark.drawn
        text: String.fromCodePoint(mark.code || Model.BELL)
        color: mark.entry.urgent ? mark.view.controller.error : mark.view.controller.accent
        font.family: Style.iconFont
        font.pixelSize: Math.round(parent.width * 0.55)
    }
}
