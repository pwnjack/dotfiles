import QtQuick
import QtQuick.Controls
import "style"
import "style/style.mjs" as Style

// A thin palette-coloured handle with no track. The platform's own is a wide grey bar.
ScrollBar {
    id: bar
    required property var theme
    implicitWidth: 6
    padding: 0
    minimumSize: 0.08
    policy: ScrollBar.AsNeeded
    visible: size < 1
    contentItem: Rectangle {
        implicitWidth: 6
        radius: Style.radius.mark
        color: bar.theme.tone(bar.pressed ? 0.45 : bar.hovered ? 0.34 : 0.18)
        Behavior on color { Tint {} }
    }
    background: null
}
