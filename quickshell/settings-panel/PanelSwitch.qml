import QtQuick
import QtQuick.Controls
import "style"
import "style/style.mjs" as Style

// The panel's toggle: a 38×22 track whose knob slides. Optional text sits to the
// right of the track. Every on/off control draws through this, so a switch looks the
// same on every page instead of falling back to the platform style.
Switch {
    id: toggle
    required property var theme
    // Drawn faded. A control that is only waiting for a save sets this false, so a page
    // does not blink on every change.
    property bool dimmed: !enabled
    implicitHeight: 28
    implicitWidth: text ? leftPadding + contentItem.implicitWidth + rightPadding : 38
    leftPadding: 0
    rightPadding: 0
    spacing: 8
    hoverEnabled: true
    opacity: dimmed ? 0.42 : 1
    indicator: Rectangle {
        x: toggle.leftPadding; y: (toggle.height - height) / 2
        width: 38; height: 22; radius: height / 2
        scale: toggle.down ? 0.96 : 1
        color: toggle.checked ? toggle.theme.accent
            : Qt.rgba(toggle.theme.foreground.r, toggle.theme.foreground.g, toggle.theme.foreground.b, toggle.hovered ? 0.26 : 0.18)
        border.width: toggle.visualFocus ? 2 : 0
        border.color: toggle.theme.foreground
        Behavior on color { Tint {} }
        Rectangle {
            width: 18; height: 18; radius: height / 2; y: 2
            x: toggle.checked ? 18 : 2
            color: toggle.checked ? toggle.theme.accentText : toggle.theme.foreground
            Behavior on x { Glide {} }
        }
    }
    contentItem: Text {
        text: toggle.text
        visible: !!toggle.text
        leftPadding: toggle.indicator.width + toggle.spacing
        color: toggle.theme.foreground
        font.pixelSize: Style.text.body
        verticalAlignment: Text.AlignVCenter
    }
}
