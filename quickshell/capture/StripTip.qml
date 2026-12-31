import QtQuick
import QtQuick.Controls
import "style/style.mjs" as Style

// The strip's tooltip, shared by its tabs, controls and action button.
ToolTip {
    id: tip
    required property var strip
    popupType: Popup.Item
    delay: 600
    contentItem: Text {
        // contentItem is reparented to the popup: name the tip, not parent.
        text: tip.text
        color: tip.strip.foreground
        font.family: tip.strip.monoFont
        font.pixelSize: tip.strip.px(Style.text.small)
    }
    background: Rectangle {
        color: tip.strip.background
        radius: tip.strip.px(Style.radius.control)
        border.color: tip.strip.hairline
    }
}
