pragma ComponentBehavior: Bound
import QtQuick
import "model.mjs" as Model
import "greet/style"
import "style/style.mjs" as Style

// The list: do not disturb, then one group per app. Arrows walk it, Enter opens,
// Delete removes, Escape closes.
Rectangle {
    id: view
    required property var controller
    property real most: 800         // the height it may take
    readonly property color dim: Qt.alpha(controller.foreground, Style.tone.dim)
    readonly property var found: Model.groups(controller.entries)
    property string open: ""
    property var at: null           // the entry the keys are on
    readonly property var walk: Model.rows(found, open)
    function px(size) { return Math.round(size * controller.uiScale); }
    function step(by) {
        if (!walk.length) return;
        const from = walk.indexOf(at);
        at = walk[from < 0 ? (by > 0 ? 0 : walk.length - 1) : Math.max(0, Math.min(walk.length - 1, from + by))];
    }
    function remove() {
        const from = walk.indexOf(at);
        if (from < 0) return;
        const gone = at;
        at = walk[from + 1] || walk[from - 1] || null;
        controller.dismiss(gone);
    }
    function reveal(item) {
        const y = item.mapToItem(groups, 0, 0).y;
        if (y < flick.contentY) flick.contentY = y;
        else if (y + item.height > flick.contentY + flick.height) flick.contentY = Math.min(y, y + item.height - flick.height);
    }

    width: px(controller.set.list)
    height: Math.min(most, head.height + quiet.height + groups.height + px(16 * 2 + 12 + 10))
    radius: px(Style.radius.panel)
    color: controller.surface
    border.width: 1
    border.color: Qt.alpha(controller.foreground, Style.tone.outline)
    focus: true
    Accessible.role: Accessible.Dialog
    Accessible.name: "Notifications"
    Keys.onPressed: event => {
        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Escape: controller.close(); break;
        case Qt.Key_Down: case Qt.Key_Tab: step(1); break;
        case Qt.Key_Up: case Qt.Key_Backtab: step(-1); break;
        case Qt.Key_Return: case Qt.Key_Enter: if (at && walk.includes(at)) controller.press(at); break;
        case Qt.Key_Delete: case Qt.Key_Backspace: if (event.modifiers & Qt.ShiftModifier) controller.clear(); else remove(); break;
        case Qt.Key_Right: if (at) open = at.app; break;
        case Qt.Key_Left: open = ""; break;
        case Qt.Key_D: if (!event.isAutoRepeat) controller.setQuiet(!controller.quiet); break;
        default: event.accepted = false;
        }
    }
    MouseArea { anchors.fill: parent } // a11y: not a control

    Item {
        id: head
        x: view.px(16)
        y: x
        width: parent.width - 2 * x
        height: view.px(34)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Notifications"
            color: view.controller.foreground
            font.pixelSize: view.px(Style.text.title)
            font.weight: Font.DemiBold
        }
        NoticeButton { objectName: "clear"; anchors.right: parent.right; view: view; text: "Clear all"; visible: view.controller.entries.length > 0; onClicked: view.controller.clear() }
    }
    Rectangle {
        id: quiet
        objectName: "quiet"
        x: head.x
        y: head.y + head.height + view.px(12)
        width: head.width
        height: view.px(44)
        radius: view.px(Style.radius.group)
        color: Qt.alpha(view.controller.foreground, quietArea.containsMouse ? Style.tone.hover : Style.tone.raised)
        Behavior on color { Tint {} }
        Accessible.role: Accessible.CheckBox
        Accessible.name: "Do not disturb"
        Accessible.checked: view.controller.quiet
        Accessible.onPressAction: if (enabled) view.controller.setQuiet(!view.controller.quiet)
        Text {
            id: bell
            x: view.px(12)
            anchors.verticalCenter: parent.verticalCenter
            text: String.fromCodePoint(view.controller.quiet ? Model.BELL_OFF : Model.BELL)
            color: view.controller.foreground
            font.family: Style.iconFont
            font.pixelSize: view.px(Style.icon.row)
        }
        Text {
            anchors { left: bell.right; leftMargin: view.px(10); verticalCenter: parent.verticalCenter }
            text: "Do not disturb"
            color: view.controller.foreground
            font.pixelSize: view.px(Style.text.body)
            font.weight: Font.DemiBold
        }
        Rectangle {
            anchors { right: parent.right; rightMargin: view.px(12); verticalCenter: parent.verticalCenter }
            width: view.px(42)
            height: view.px(24)
            radius: height / 2
            color: view.controller.quiet ? view.controller.accent : Qt.alpha(view.controller.foreground, 0.18)
            Behavior on color { Tint {} }
            Rectangle {
                width: view.px(18)
                height: width
                radius: height / 2
                y: view.px(3)
                x: view.controller.quiet ? parent.width - width - y : y
                color: view.controller.quiet ? view.controller.accentInk : view.controller.foreground
                Behavior on x { Glide {} }
            }
        }
        MouseArea { id: quietArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: view.controller.setQuiet(!view.controller.quiet) }
    }
    Flickable {
        id: flick
        x: head.x
        y: quiet.y + quiet.height + view.px(10)
        width: head.width
        height: parent.height - y - view.px(16)
        contentHeight: groups.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Column {
            id: groups
            width: parent.width
            spacing: view.px(10)
            Column {
                visible: view.found.length === 0
                width: parent.width
                topPadding: view.px(28)
                bottomPadding: view.px(28)
                spacing: view.px(8)
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: String.fromCodePoint(Model.BELL); color: view.dim; font.family: Style.iconFont; font.pixelSize: view.px(Style.icon.hero) }
                Text { objectName: "none"; anchors.horizontalCenter: parent.horizontalCenter; text: "No notifications"; color: view.dim; font.pixelSize: view.px(Style.text.body) }
            }
            Repeater {
                model: view.found
                Group { required property var modelData; view: view; group: modelData; width: groups.width }
            }
        }
    }
}
