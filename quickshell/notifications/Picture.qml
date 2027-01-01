import QtQuick
import "style/style.mjs" as Style

// A picture in a mount with round corners. The processor draws this window, and
// there an Image cannot be masked (a Canvas could cut it, but keeps the file at
// full size): the mount is a thick border over the picture, wide enough to
// cover the picture's square corners.
Item {
    id: picture
    required property var view
    property string source: ""
    property real radius: 0
    readonly property int status: image.status
    readonly property real mount: Math.ceil(radius / 3)
    Image {
        id: image
        anchors.fill: parent
        anchors.margins: picture.mount
        source: picture.source
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        clip: true
        // A screenshot of a large monitor is not kept whole. Pictures an app
        // sends over the bus are small already.
        sourceSize.width: picture.source.startsWith("image:") ? 0 : 800
    }
    Rectangle {
        anchors.fill: parent
        radius: picture.radius
        color: "transparent"
        border.width: picture.mount
        border.color: Qt.tint(picture.view.controller.background, Qt.alpha(picture.view.controller.foreground, Style.tone.raised))
    }
}
