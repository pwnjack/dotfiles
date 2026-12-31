pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style/style.mjs" as Style

// The palette styles as swatches of what each makes of the current wallpaper: background,
// text and accent. Pointing at one shows it on the preview above.
GridLayout {
    id: picker
    required property var theme
    required property var row
    required property var value
    // scheme -> {background, foreground, accent, accentText}, or nothing before it is read.
    property var palettes: ({})
    property bool dimmed: false
    signal picked(var value)
    signal offered(var palette)
    columns: 3
    columnSpacing: 10; rowSpacing: 10
    opacity: dimmed ? 0.42 : 1
    Repeater {
        model: picker.row.items
        delegate: AbstractButton {
            id: tile
            required property var modelData
            readonly property bool selected: picker.value === modelData.value
            readonly property var palette: picker.palettes[modelData.value] || null
            readonly property bool pointed: enabled && (hovered || visualFocus)
            objectName: "palette-" + modelData.value
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 48
            hoverEnabled: true
            text: modelData.label
            Accessible.role: Accessible.RadioButton
            Accessible.name: picker.row.title + " " + text
            Accessible.checked: selected
            Accessible.onPressAction: if (enabled) clicked()
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            onClicked: if (!selected) picker.picked(modelData.value)
            onPointedChanged: picker.offered(pointed ? palette : null)
            contentItem: RowLayout {
                spacing: 10
                Row {
                    Layout.leftMargin: 10
                    spacing: -6
                    Repeater {
                        model: ["background", "foreground", "accent"]
                        delegate: Rectangle {
                            required property string modelData
                            width: 24; height: 24; radius: height / 2
                            color: tile.palette ? tile.palette[modelData] : picker.theme.raised
                            border.width: 2
                            border.color: tile.selected || tile.pointed ? picker.theme.hover : picker.theme.raised
                        }
                    }
                }
                Text {
                    text: tile.text
                    color: picker.theme.foreground
                    font.pixelSize: Style.text.body; font.weight: tile.selected ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    visible: tile.selected
                    Layout.rightMargin: 10
                    // md-check
                    text: picker.theme.glyph("f012c")
                    font.family: picker.theme.iconFont; font.pixelSize: Style.icon.row
                    color: picker.theme.accent
                    Accessible.ignored: true
                }
            }
            background: Rectangle {
                radius: Style.radius.control
                color: tile.selected || tile.pointed ? picker.theme.hover : picker.theme.raised
                border.width: tile.selected || tile.visualFocus ? 2 : 1
                border.color: tile.selected ? picker.theme.accent : tile.visualFocus ? picker.theme.foreground : picker.theme.line
            }
        }
    }
}
