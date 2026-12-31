pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style/style.mjs" as Style

// One subsection of a page: a caption over a rounded group of PanelRows,
// then an optional footnote. Catalog sections may carry buttons (Restart bar, Update
// now), each drawn as a last row that says what it does.
ColumnLayout {
    id: section
    required property var theme
    property string title: ""
    property string footer: ""
    property var actions: []
    property bool actionsEnabled: true
    signal triggered(string action)
    default property alias rows: body.data
    Layout.fillWidth: true
    spacing: 7
    Label {
        visible: !!section.title
        textFormat: Text.PlainText
        text: section.title
        color: section.theme.dim
        font.pixelSize: Style.text.small; font.weight: Font.DemiBold
        Layout.leftMargin: 14
        Accessible.role: Accessible.Heading
        Accessible.name: section.title
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: stack.implicitHeight
        radius: Style.radius.group
        color: section.theme.plate
        border.color: section.theme.line
        ColumnLayout {
            id: stack
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            spacing: 0
            ColumnLayout { id: body; Layout.fillWidth: true; spacing: 0 }
            Repeater {
                model: section.actions
                delegate: PanelRow {
                    id: actionRow
                    required property var modelData
                    theme: section.theme
                    divider: body.implicitHeight > 0
                    RowLabel { theme: section.theme; title: actionRow.modelData.title || ""; detail: actionRow.modelData.description || "" }
                    PanelButton {
                        objectName: "sectionAction-" + actionRow.modelData.action
                        theme: section.theme
                        text: actionRow.modelData.label
                        enabled: section.actionsEnabled
                        onClicked: section.triggered(actionRow.modelData.action)
                    }
                }
            }
        }
    }
    Label {
        visible: !!section.footer
        text: section.footer
        color: section.theme.dim
        font.pixelSize: Style.text.small
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Layout.leftMargin: 14; Layout.rightMargin: 14
    }
}
