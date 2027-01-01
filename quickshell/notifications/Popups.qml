pragma ComponentBehavior: Bound
import QtQuick
import "greet/style"
import "style/style.mjs" as Style

// The popups, newest nearest to the screen's edge. While the pointer is on one,
// none of them leaves.
Item {
    id: view
    required property var controller
    property alias model: repeater.model
    readonly property color dim: Qt.alpha(controller.foreground, Style.tone.dim)
    readonly property alias column: column
    function px(size) { return Math.round(size * controller.uiScale); }
    Column {
        id: column
        width: view.px(view.controller.set.width)
        y: view.controller.set.y === "bottom" ? parent.height - height : 0
        spacing: view.px(10)
        move: Transition { Glide { properties: "y" } }
        Repeater {
            id: repeater
            Popup {
                required property var modelData
                view: view
                entry: modelData
                width: column.width
            }
        }
        HoverHandler { onHoveredChanged: view.controller.held = hovered }
    }
}
