pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style/style.mjs" as Style

// The wallpapers as pictures: one click sets one, and the palette follows it. The first
// ten; the carousel has all of them.
SettingsSection {
    id: picker
    required property var controller
    readonly property var look: controller.look || null
    readonly property var entries: look ? look.wallpapers : []
    readonly property string current: look ? look.current.path : ""
    // Marked from the click on; the next read confirms it, or puts the mark back.
    property string chosen: ""
    readonly property int count: 10
    // The one in use is always among them.
    readonly property var shown: {
        const first = entries.slice(0, count);
        const now = entries.find(entry => entry.path === current);
        return now && !first.includes(now) ? [now].concat(first.slice(0, count - 1)) : first;
    }
    onLookChanged: chosen = ""
    title: "Wallpaper"
    Item {
        Layout.fillWidth: true
        visible: picker.shown.length > 0
        implicitHeight: grid.implicitHeight + 24
        GridLayout {
            id: grid
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
            columns: 5
            columnSpacing: 10; rowSpacing: 10
            Repeater {
                model: picker.shown
                delegate: AbstractButton {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool selected: modelData.path === (picker.chosen || picker.current)
                    objectName: "wallpaper-" + index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: width * 0.62
                    hoverEnabled: true
                    enabled: !picker.controller.busy && !picker.controller.pendingDisplay
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: "Wallpaper " + modelData.name.replace(/\.[^.]+$/, "")
                    Accessible.checked: selected
                    Accessible.onPressAction: if (enabled) clicked()
                    Keys.onReturnPressed: clicked()
                    Keys.onEnterPressed: clicked()
                    onClicked: {
                        if (selected) return;
                        picker.chosen = modelData.path;
                        picker.controller.submit({op: "wallpaper", path: modelData.path});
                    }
                    ToolTip.visible: hovered
                    ToolTip.delay: 600
                    ToolTip.text: modelData.name
                    contentItem: Item {
                        Rectangle { anchors.fill: parent; anchors.margins: 4; radius: Style.radius.control; color: picker.theme.raised }
                        Image {
                            anchors.fill: parent; anchors.margins: 4
                            source: tile.modelData.url
                            asynchronous: true
                            autoTransform: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 320
                        }
                        // Rounds the picture's corners: a frame in the card's colour, over them.
                        Rectangle { anchors.fill: parent; radius: Style.radius.group; color: "transparent"; border.width: 4; border.color: picker.theme.plate }
                        Rectangle {
                            anchors.fill: parent; radius: Style.radius.group; color: "transparent"
                            border.width: tile.selected || tile.visualFocus || tile.hovered ? 2 : 0
                            border.color: tile.selected ? picker.theme.accent : tile.visualFocus ? picker.theme.foreground : picker.theme.tone(0.3)
                        }
                        Rectangle {
                            visible: tile.selected
                            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 9
                            width: 20; height: 20; radius: height / 2
                            color: picker.theme.accent
                            Text {
                                anchors.centerIn: parent
                                // md-check
                                text: picker.theme.glyph("f012c")
                                font.family: picker.theme.iconFont; font.pixelSize: Style.icon.inline
                                color: picker.theme.accentText
                                Accessible.ignored: true
                            }
                        }
                    }
                }
            }
            // Keeps one row of a few pictures at the size of a full one.
            Repeater { model: Math.max(0, 5 - picker.shown.length); delegate: Item { Layout.fillWidth: true; Layout.preferredWidth: 1 } }
        }
    }
    PanelRow {
        theme: picker.theme
        divider: picker.shown.length > 0
        RowLabel {
            theme: picker.theme
            title: !picker.look ? "Reading wallpapers…" : picker.entries.length ? "All wallpapers" : "No wallpapers found"
            detail: !picker.look ? "" : picker.look.error || (picker.entries.length === 1 ? "One picture, in the carousel" : picker.entries.length ? picker.entries.length + " pictures, in the carousel" : "Choose another folder below")
            detailName: "wallpaperCount"
            warn: !!picker.look?.error
        }
        PanelButton {
            objectName: "allWallpapers"
            theme: picker.theme
            text: "Browse…"
            enabled: !picker.controller.busy && !picker.controller.pendingDisplay
            // The carousel takes the whole screen, so the panel makes way.
            onClicked: { picker.controller.action("wallpapers"); picker.controller.close(); }
        }
    }
}
