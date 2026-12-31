pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "style"
import "style/style.mjs" as Style

// Two or three short choices side by side: every option is in view and one press away.
// Tab reaches each segment and Space or Return picks it, so moving never changes anything.
Rectangle {
    id: group
    required property var theme
    property string key: ""
    property string label: ""
    property var choices: []
    property var value
    // The row's state object. A read replaces it, also after a failed save, and with it
    // ends the wait for the choice just pressed.
    property var source
    property var picking
    readonly property var shown: picking !== undefined ? picking : value
    property bool dimmed: !enabled
    signal picked(var value)
    objectName: "segments-" + key
    onSourceChanged: picking = undefined
    implicitWidth: line.implicitWidth + 4
    implicitHeight: 28
    radius: Style.radius.control
    color: theme.raised
    border.color: theme.line
    opacity: dimmed ? 0.42 : 1
    Row {
        id: line
        anchors.centerIn: parent
        spacing: 2
        Repeater {
            model: group.choices
            delegate: AbstractButton {
                id: segment
                required property var modelData
                readonly property bool current: String(modelData.value) === String(group.shown)
                objectName: "segment-" + group.key + "-" + modelData.value
                implicitHeight: 24
                implicitWidth: Math.max(56, Math.ceil(metrics.advanceWidth(text)) + 24)
                text: modelData.label
                hoverEnabled: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: group.label + ": " + text
                Accessible.checkable: true
                Accessible.checked: current
                Accessible.onPressAction: if (enabled) clicked()
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                onClicked: {
                    if (current) return;
                    group.picking = modelData.value;
                    group.picked(modelData.value);
                }
                contentItem: Text {
                    textFormat: Text.PlainText
                    text: segment.text
                    color: segment.current ? group.theme.accentText : group.theme.foreground
                    font.pixelSize: Style.text.small; font.weight: segment.current ? Font.DemiBold : Font.Normal
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Style.radius.control
                    color: segment.current ? group.theme.accent : segment.hovered ? group.theme.pressed : "transparent"
                    border.width: segment.visualFocus ? 2 : 0
                    border.color: segment.current ? group.theme.foreground : group.theme.accent
                    Behavior on color { Tint {} }
                }
            }
        }
    }
    // Measured semi-bold, the widest a label gets, so picking one never moves the others.
    FontMetrics { id: metrics; font.pixelSize: Style.text.small; font.weight: Font.DemiBold }
}
