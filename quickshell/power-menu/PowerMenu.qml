pragma ComponentBehavior: Bound
import QtQuick
import "model.mjs" as Model
import "style"
import "style/style.mjs" as Style

// The menu, over the whole screen: a row of choices, or the question before
// what ends the session. A click outside closes it.
Item {
    id: menu
    required property var controller
    property var current: Model.start(controller.ask)
    property double changedAt: 0
    readonly property string question: Model.question(current)
    readonly property color raised: tone(Style.tone.raised)
    readonly property color dim: tone(Style.tone.dim)
    readonly property real uiScale: Math.max(1, Math.min(1.6, Math.min(height, width * 9 / 16) / 1000))
    function px(size) { return Math.round(size * uiScale); }
    function tone(share) { return Qt.tint(controller.background, Qt.alpha(controller.foreground, share)); }

    function step(event) {
        const next = Model.step(current, event, Model.start(controller.ask).ask);
        if (next.ask !== current.ask) changedAt = Date.now();
        current = { ask: next.ask, at: next.at };
        if (next.run) controller.run(next.run);
        else if (next.close) controller.close();
    }
    function click(at) { if (Date.now() - changedAt >= Model.SETTLED_AFTER) step({ kind: "press", at }); }

    focus: true
    opacity: 0
    Component.onCompleted: opacity = 1
    Behavior on opacity { Fade {} }

    Keys.onPressed: event => {
        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Escape: step({ kind: "back" }); break;
        case Qt.Key_Left: case Qt.Key_Backtab: step({ kind: "move", by: -1 }); break;
        case Qt.Key_Right: case Qt.Key_Tab: step({ kind: "move", by: 1 }); break;
        case Qt.Key_Home: step({ kind: "select", at: 0 }); break;
        case Qt.Key_End: step({ kind: "select", at: 99 }); break;
        // A held key must not run through the question.
        case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space: if (!event.isAutoRepeat) step({ kind: "press" }); break;
        default: event.accepted = false;
        }
    }

    Rectangle { anchors.fill: parent; color: Qt.alpha(menu.controller.background, 0.5) }
    MouseArea { anchors.fill: parent; onClicked: menu.controller.close() } // a11y: not a control

    Rectangle {
        id: panel
        objectName: "panel"
        anchors.centerIn: parent
        // As wide as the five choices, so the question does not resize it.
        width: Math.min(menu.width - menu.px(32), menu.px(5 * 132 + 4 * 10 + 2 * 20))
        height: content.height + menu.px(40)
        radius: menu.px(Style.radius.panel)
        color: menu.controller.surface
        border.width: 1
        border.color: menu.tone(Style.tone.outline)
        Accessible.role: Accessible.Dialog
        Accessible.name: menu.question || "Power menu"
        MouseArea { anchors.fill: parent } // a11y: not a control

        Column {
            id: content
            x: menu.px(20)
            y: menu.px(20)
            width: parent.width - 2 * x
            spacing: menu.px(16)
            Item {
                width: parent.width
                height: menu.px(28)
                Text {
                    objectName: "heading"
                    anchors.verticalCenter: parent.verticalCenter
                    text: menu.question || "Power"
                    color: menu.controller.foreground
                    font.pixelSize: menu.px(Style.text.heading)
                    font.weight: Font.DemiBold
                }
                Text {
                    objectName: "note"
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: menu.question ? "Open apps will close" : Model.uptime(menu.controller.uptime)
                    color: menu.dim
                    font.pixelSize: menu.px(Style.text.body)
                }
            }
            Row {
                id: row
                width: parent.width
                spacing: menu.px(10)
                Repeater {
                    id: shown
                    model: Model.tiles(menu.current)
                    Tile {
                        required property var modelData
                        required property int index
                        objectName: "tile-" + modelData.act
                        view: menu
                        width: (row.width - (shown.count - 1) * row.spacing) / shown.count
                        height: menu.px(116)
                        icon: modelData.icon
                        word: modelData.word
                        selected: index === menu.current.at
                        onPointed: if (!selected) menu.step({ kind: "select", at: index })
                        onPressed: menu.click(index)
                    }
                }
            }
        }
    }
}
