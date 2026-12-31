import QtQuick
import QtQuick.Effects
import "model.mjs" as Model
import "style/style.mjs" as Style

// An attached picture, with round corners. A click opens it full size.
Item {
    id: picture
    required property var panel
    required property string path
    property int maxWidth: panel.px(260)
    property int maxHeight: panel.px(180)
    property bool cover: false
    readonly property real ratio: file.implicitWidth > 0 ? Math.min(1, maxWidth / file.implicitWidth, maxHeight / file.implicitHeight) : 0
    width: cover ? maxWidth : ratio ? Math.max(panel.px(40), file.implicitWidth * ratio) : maxHeight
    height: cover ? maxHeight : ratio ? Math.max(panel.px(40), file.implicitHeight * ratio) : maxHeight * 0.6
    Accessible.role: Accessible.Button
    Accessible.name: "Open this picture"
    Accessible.onPressAction: if (enabled) panel.controller.openFile(path)
    Rectangle { anchors.fill: parent; radius: mask.radius; color: picture.panel.tone(0.08); visible: file.status !== Image.Ready }
    Image {
        id: file
        objectName: "picture"
        anchors.fill: parent
        source: Model.fileUrl(picture.path)
        // Both sides at twice the drawn size: sharp on a scaled output, and a
        // large photo does not stay in memory whole.
        sourceSize: Qt.size(picture.maxWidth * 2, picture.maxHeight * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    Rectangle { id: mask; anchors.fill: parent; radius: picture.panel.px(Style.radius.group); color: "white"; layer.enabled: true; visible: false }
    MultiEffect {
        anchors.fill: parent
        visible: file.status === Image.Ready
        source: file
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: picture.panel.controller.openFile(picture.path) }
}
