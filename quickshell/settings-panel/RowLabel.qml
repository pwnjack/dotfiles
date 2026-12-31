import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style/style.mjs" as Style

// The left side of every row: a title, and a quieter line under it when there is
// something to add. `warn` marks that line as a problem, by shape and by colour.
ColumnLayout {
    id: label
    required property var theme
    property string title: ""
    property string titleName: ""
    property string detail: ""
    property string detailName: ""
    property bool warn: false
    // One line, cut with an ellipsis: for names and paths this repo does not choose.
    property bool clipped: false
    Layout.fillWidth: true
    spacing: 2
    Label {
        objectName: label.titleName
        textFormat: Text.PlainText
        text: label.title
        color: label.theme.foreground
        font.pixelSize: Style.text.body; font.weight: Font.Medium
        wrapMode: label.clipped ? Text.NoWrap : Text.WordWrap
        elide: label.clipped ? Text.ElideRight : Text.ElideNone
        Layout.fillWidth: true
    }
    RowLayout {
        visible: !!label.detail
        Layout.fillWidth: true
        spacing: 5
        Text {
            visible: label.warn
            // md-alert_outline
            text: label.theme.glyph("f002a")
            font.family: label.theme.iconFont; font.pixelSize: Style.icon.small
            color: label.theme.warn
            Accessible.ignored: true
        }
        Label {
            objectName: label.detailName
            textFormat: Text.PlainText
            text: label.detail
            color: label.warn ? label.theme.warn : label.theme.dim
            font.pixelSize: Style.text.small
            wrapMode: label.clipped ? Text.NoWrap : Text.WordWrap
            elide: label.clipped ? Text.ElideRight : Text.ElideNone
            Layout.fillWidth: true
        }
    }
}
