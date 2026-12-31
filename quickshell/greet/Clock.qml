import QtQuick
import "model.mjs" as Model

// The one clock: on the wallpaper, and large on the lock and login screens. It
// is laid out at `size`; whoever moves it scales it, so it never reflows.
Row {
    id: clock
    property date now
    property bool twelve: false
    property real size: 80
    property string family: "Adwaita Sans"
    property color color: "white"
    readonly property var parts: Model.time(now, twelve)
    spacing: size * 0.09
    Text {
        id: digits
        text: clock.parts.text
        color: clock.color
        font.family: clock.family
        font.pixelSize: clock.size
        font.weight: Font.Bold
        font.letterSpacing: -clock.size * 0.03
        font.features: { "tnum": 1 }
        height: clock.size
        verticalAlignment: Text.AlignVCenter
    }
    Text {
        visible: text !== ""
        text: clock.parts.half
        color: clock.color
        font.family: clock.family
        font.pixelSize: clock.size * 0.38
        font.weight: Font.DemiBold
        anchors.baseline: digits.baseline
    }
}
