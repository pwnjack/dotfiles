import QtQuick
import "style/style.mjs" as Style

// The pill: a glyph, the level and its number, or a glyph and words for the
// microphone. Draws the controller's `face` (model.mjs) and takes no input.
Rectangle {
    id: pill
    required property var controller
    readonly property var face: controller.face
    readonly property bool quiet: face.words === "Muted"
    function px(size) { return Math.round(size * controller.uiScale); }
    function tone(share) { return Qt.tint(controller.background, Qt.alpha(controller.foreground, share)); }

    width: face.level < 0 ? line.implicitWidth + px(44) : px(300)
    height: px(52)
    radius: height / 2
    color: Qt.alpha(controller.background, 0.93)
    border.width: 1
    border.color: tone(Style.tone.outline)
    Accessible.role: Accessible.Notification
    Accessible.name: face.level < 0 ? face.words : "Volume " + face.words

    Row {
        id: line
        x: pill.px(22)
        height: parent.height
        spacing: pill.px(14)
        Text {
            objectName: "glyph"
            anchors.verticalCenter: parent.verticalCenter
            width: pill.px(24)
            horizontalAlignment: Text.AlignHCenter
            text: pill.face.glyph ? String.fromCodePoint(pill.face.glyph) : ""
            color: pill.quiet ? pill.tone(Style.tone.dim) : pill.controller.foreground
            font.family: "Symbols Nerd Font"
            font.pixelSize: pill.px(Style.icon.large)
            Accessible.ignored: true
        }
        Rectangle {
            id: track
            objectName: "track"
            visible: pill.face.level >= 0
            anchors.verticalCenter: parent.verticalCenter
            width: pill.width - 2 * line.x - 2 * line.spacing - pill.px(24) - words.width
            height: pill.px(6)
            radius: height / 2
            color: pill.tone(0.18)
            Rectangle {
                objectName: "level"
                width: parent.width * Math.max(0, pill.face.level)
                height: parent.height
                radius: height / 2
                color: pill.quiet ? pill.tone(0.45) : pill.controller.accent
                Behavior on width { NumberAnimation { duration: Style.time.quick; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            id: words
            objectName: "words"
            anchors.verticalCenter: parent.verticalCenter
            // As wide as its longest text, so the track does not move.
            width: pill.face.level < 0 ? implicitWidth : pill.px(52)
            horizontalAlignment: pill.face.level < 0 ? Text.AlignLeft : Text.AlignRight
            text: pill.face.words
            color: pill.controller.foreground
            font.pixelSize: pill.px(Style.text.title)
            font.weight: Font.Medium
            font.features: ({ "tnum": 1 })
            Accessible.ignored: true
        }
    }
}
