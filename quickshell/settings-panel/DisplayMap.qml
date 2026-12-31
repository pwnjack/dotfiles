pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "displays.mjs" as Displays
import "style/style.mjs" as Style

// The displays as they stand on the desk. Drag one, or move it with the arrow keys: it snaps
// to the nearest layout Hyprland can make (displays.mjs), which is staged until Apply.
SettingsSection {
    id: map
    required property var controller
    property string selected: ""
    signal chosen(string name)
    readonly property var monitors: controller.monitors || []
    readonly property var staged: controller.stagedDisplays
    readonly property var layoutNow: Displays.layoutOf(monitors, staged)
    readonly property var names: Object.keys(layoutNow)
    readonly property bool movable: names.length > 1 && !controller.pendingDisplay && !controller.busy
    // The one output whose place is staged, if any: a drop replaces the last one.
    readonly property var moved: monitors.find(m => staged[m.name]?.position !== undefined) || null
    // While dragging: {name, x, y} in desktop pixels, the drop it would make, and a scale that stays put.
    property var drag: null
    property var target: null
    property var heldFit: null
    readonly property var fit: heldFit || Displays.fitInto(layoutNow, area.width * 0.64, area.height * 0.66)
    function label(name) { const m = monitors.find(entry => entry.name === name); return m && m.model ? m.model : name; }
    function begin(name) {
        heldFit = fit;
        controller.interacting = "display:map";
        chosen(name);
        moveTo(name, layoutNow[name].x, layoutNow[name].y);
    }
    function moveTo(name, x, y) {
        drag = { name: name, x: x, y: y };
        target = Displays.dropTarget(monitors, staged, name, { x: x, y: y });
    }
    function drop() {
        const to = target;
        drag = null; target = null; heldFit = null;
        controller.interacting = "";
        if (to) controller.stagedDisplays = Displays.withPosition(monitors, staged, to.output, to.position);
    }
    // An arrow key puts the display on that side of the others, centred.
    function step(name, dx, dy) {
        const own = layoutNow[name];
        const box = Displays.boundsOf(names.filter(other => other !== name).map(other => layoutNow[other]));
        const x = dx < 0 ? box.x - own.w : dx > 0 ? box.x + box.w : box.x + (box.w - own.w) / 2;
        const y = dy < 0 ? box.y - own.h : dy > 0 ? box.y + box.h : box.y + (box.h - own.h) / 2;
        chosen(name);
        const to = Displays.dropTarget(monitors, staged, name, { x: x, y: y });
        if (to) controller.stagedDisplays = Displays.withPosition(monitors, staged, to.output, to.position);
    }
    function apply() {
        const monitor = moved;
        const request = Displays.applyRequest(monitor, staged[monitor.name]);
        controller.stagedDisplays = Displays.without(staged, monitor.name);
        controller.submit(request);
    }
    title: "Arrangement"
    Item {
        id: area
        objectName: "displayArea"
        Layout.fillWidth: true
        implicitHeight: 250
        clip: true
        Canvas {
            anchors.fill: parent
            anchors.margins: 1
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.fillStyle = map.theme.tone(0.13);
                for (let x = 9; x < width; x += 18) for (let y = 9; y < height; y += 18) ctx.fillRect(x, y, 1.5, 1.5);
            }
        }
        // Where the drop would land.
        Rectangle {
            id: ghost
            objectName: "dropGhost"
            readonly property var place: map.drag && map.target ? Displays.landing(map.layoutNow, map.target.layout, map.drag.name) : null
            visible: !!place
            x: place ? area.width / 2 + (place.x - map.fit.x) * map.fit.scale : 0
            y: place ? area.height / 2 + (place.y - map.fit.y) * map.fit.scale : 0
            width: place ? place.w * map.fit.scale - 4 : 0
            height: place ? place.h * map.fit.scale - 4 : 0
            radius: Style.radius.control
            color: Qt.rgba(map.theme.accent.r, map.theme.accent.g, map.theme.accent.b, 0.12)
            border.width: 2
            border.color: Qt.rgba(map.theme.accent.r, map.theme.accent.g, map.theme.accent.b, 0.6)
        }
        Repeater {
            model: map.monitors
            delegate: AbstractButton {
                id: tile
                required property var modelData
                required property int index
                readonly property string name: modelData.name
                readonly property var place: map.layoutNow[name] || null
                readonly property bool on: !!place
                readonly property bool held: map.drag !== null && map.drag.name === name
                readonly property bool isSelected: map.selected === name
                // Displays that are off have no place: they wait in the corner, still selectable.
                readonly property int offIndex: map.monitors.slice(0, index).filter(m => !map.layoutNow[m.name]).length
                objectName: "displayTile-" + name
                z: held ? 2 : isSelected ? 1 : 0
                x: !on ? 12 + offIndex * 92 : area.width / 2 + ((held ? map.drag.x : place.x) - map.fit.x) * map.fit.scale
                y: !on ? area.height - 52 : area.height / 2 + ((held ? map.drag.y : place.y) - map.fit.y) * map.fit.scale
                width: on ? place.w * map.fit.scale - 4 : 84
                height: on ? place.h * map.fit.scale - 4 : 40
                hoverEnabled: true
                Accessible.role: Accessible.Button
                Accessible.name: map.label(name) + ", " + name + (on ? "" : ", off")
                Accessible.description: map.movable && on && !modelData.handEdited ? "Arrow keys move it to that side of the other displays" : ""
                Accessible.onPressAction: if (enabled) clicked()
                onClicked: map.chosen(name)
                Keys.onPressed: event => {
                    const steps = { [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] }[event.key];
                    if (!steps || !map.movable || !on || modelData.handEdited) return;
                    map.step(name, steps[0], steps[1]);
                    event.accepted = true;
                }
                DragHandler {
                    target: null
                    enabled: map.movable && tile.on && !tile.modelData.handEdited
                    cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property point start
                    onActiveChanged: {
                        if (active) { start = Qt.point(tile.place.x, tile.place.y); map.begin(tile.name); }
                        else if (map.drag) map.drop();
                    }
                    onActiveTranslationChanged: if (active && map.drag)
                        map.moveTo(tile.name, start.x + activeTranslation.x / map.fit.scale, start.y + activeTranslation.y / map.fit.scale)
                }
                contentItem: ColumnLayout {
                    spacing: 1
                    Item { Layout.fillHeight: true }
                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        textFormat: Text.PlainText
                        text: tile.on ? map.label(tile.name) : tile.name
                        color: map.theme.foreground
                        font.pixelSize: tile.on ? Style.text.body : Style.text.small; font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        textFormat: Text.PlainText
                        text: tile.on ? tile.name + (map.controller.mainMonitor === tile.name ? " · Main" : "") : "Off"
                        color: tile.isSelected && tile.on ? map.theme.accent : map.theme.dim
                        font.pixelSize: Style.text.small
                        elide: Text.ElideRight
                    }
                    Item { Layout.fillHeight: true }
                }
                background: Rectangle {
                    radius: Style.radius.control
                    opacity: tile.held ? 0.9 : 1
                    color: tile.isSelected ? Qt.tint(map.theme.background, Qt.rgba(map.theme.accent.r, map.theme.accent.g, map.theme.accent.b, 0.24)) : tile.hovered ? map.theme.hover : map.theme.raised
                    border.width: 2
                    border.color: tile.isSelected ? map.theme.accent : tile.visualFocus ? map.theme.foreground : map.theme.tone(0.25)
                }
            }
        }
    }
    PanelRow {
        theme: map.theme
        divider: true
        RowLabel {
            theme: map.theme
            readonly property string other: map.names.find(name => name !== map.selected) || ""
            readonly property string subject: map.layoutNow[map.selected] ? map.selected : map.names[0] || ""
            title: map.names.length < 2 ? "One display" : map.moved ? "Not applied yet"
                : map.names.length === 2 && other && subject && other !== subject
                    ? map.label(subject) + " is " + Displays.relation(map.layoutNow[subject], map.layoutNow[other]) + " " + map.label(other)
                : map.names.length + " displays"
            titleName: "arrangement"
            detail: map.names.length < 2 ? "Connect or turn on another to arrange them here"
                : map.moved ? "You then have 15 seconds to keep it" : "Drag a display to where it stands on your desk"
        }
        PanelButton {
            objectName: "undoArrangement"
            theme: map.theme
            visible: !!map.moved
            text: "Undo"
            onClicked: map.controller.stagedDisplays = Displays.withPosition(map.monitors, map.staged, "", "")
        }
        PanelButton {
            objectName: "applyArrangement"
            theme: map.theme
            visible: map.names.length > 1
            primary: true
            text: "Apply"
            enabled: map.movable && !!map.moved
            onClicked: map.apply()
        }
    }
}
