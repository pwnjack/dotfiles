import QtQuick
import QtQuick.Effects

// The account's picture, or its initial on the accent.
Item {
    id: face
    required property var view
    property url picture
    property string name: ""
    readonly property bool ready: image.status === Image.Ready
    Rectangle {
        anchors.fill: parent
        visible: !face.ready
        radius: height / 2
        color: face.view.host.accent
        Text {
            anchors.centerIn: parent
            text: face.name.trim().charAt(0).toLocaleUpperCase()
            textFormat: Text.PlainText
            color: face.view.host.overAccent
            font.family: face.view.host.textFont
            font.pixelSize: Math.round(face.height * 0.4)
            font.weight: Font.Bold
            Accessible.ignored: true
        }
    }
    Image {
        id: image
        anchors.fill: parent
        source: face.picture
        sourceSize: Qt.size(Math.ceil(face.width * 2), Math.ceil(face.height * 2))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    Rectangle { id: round; anchors.fill: parent; radius: height / 2; layer.enabled: true; visible: false }
    MultiEffect { anchors.fill: parent; visible: face.ready; source: image; maskEnabled: true; maskSource: round; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
}
