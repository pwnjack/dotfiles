import QtQuick
import "style"
import "style/style.mjs" as Style

// One window: its picture, scaled as a whole so a movement never resizes a
// texture, the border Hyprland gives it, and its title underneath.
Mover {
    id: card
    required property string wid
    readonly property var win: view.byId[wid] || null
    readonly property bool held: view.held !== null && view.held.id === wid
    readonly property bool lit: held || view.lit === wid
    readonly property bool focused: win !== null && win.focus === 0
    readonly property alias picture: picture.item
    // Asked for by the picture: when to take a still, and when to stay live.
    readonly property bool wanted: win !== null && view.wanted(win.ws)
    readonly property bool live: view.live && win !== null && (view.finding ? po > 0.5 : win.ws === view.pick)
    // Hyprland's own corners and border at the start, so the copy fits exactly;
    // rounder on screen as it shrinks, and less once it is small. A full-screen
    // window has neither.
    readonly property real dress: win && win.bare ? view.openness : 1
    readonly property real corner: dress * Math.min(view.controller.rounding / Math.max(0.01, scaleNow), Math.min(w, h) * 0.12)
    readonly property real rim: (lit ? Math.max(2, view.controller.border) : view.controller.border) / Math.max(0.01, scaleNow)

    // While it is held it follows the pointer, not the clock.
    property real holdScale: 1
    Behavior on holdScale { enabled: card.held; Quick {} }
    readonly property real scaleNow: held ? holdScale : ps
    readonly property real w: placed ? to.w : 0
    readonly property real h: placed ? to.h : 0

    x: held ? view.pointer.x - view.held.gx * w * holdScale : px
    y: held ? view.pointer.y - view.held.gy * h * holdScale : py
    width: w * scaleNow
    height: h * scaleNow
    opacity: held ? 0.94 : po
    z: held ? 60 : view.rising === wid ? 5 : 1
    visible: placed && po > 0.01 && x < view.width && x + width > 0

    function snapshotHeld() { return Object.assign(snapshot(), { x: x, y: y, s: scaleNow, o: opacity, l: 0 }); }

    Accessible.role: Accessible.Button
    Accessible.name: win ? win.title + ", workspace " + win.ws : ""
    Accessible.onPressAction: if (enabled && win) view.go(win.ws, win.id)

    Item {
        width: card.w
        height: card.h
        scale: card.scaleNow
        transformOrigin: Item.TopLeft

        // Until its picture is there, a window is a plate with its icon.
        Rectangle {
            anchors.fill: parent
            radius: card.corner
            color: card.view.plate
            visible: picture.opacity < 1
            Image {
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height) * 0.3
                height: width
                sourceSize: Qt.size(128, 128)
                source: card.win ? card.view.controller.iconSource(card.win.app) : ""
            }
        }
        Loader {
            id: picture
            anchors.fill: parent
            sourceComponent: card.view.controller.picture
            onLoaded: item.card = card
            opacity: item && item.ready ? 1 : 0
            // At the first frame the still must already stand for the window.
            Behavior on opacity { enabled: card.view.settled; Fade {} }
        }
        Rectangle {
            anchors.fill: parent
            radius: card.corner
            color: card.view.background
            opacity: card.at("q")
            visible: opacity > 0
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -card.rim
            radius: card.corner > 0 ? card.corner + card.rim : 0
            color: "transparent"
            opacity: card.dress
            border.width: card.rim
            border.color: card.lit ? card.view.accent : card.focused ? card.view.foreground : card.view.edge
            Behavior on border.color { Tint {} }
        }
    }

    Row {
        id: label
        readonly property real room: Math.max(card.view.px(90), card.width)
        x: (card.width - width) / 2
        y: card.height + card.view.px(4)
        spacing: card.view.px(6)
        opacity: card.at("l")
        visible: opacity > 0.01 && !card.held
        Image {
            id: icon
            anchors.verticalCenter: parent.verticalCenter
            width: card.view.px(Style.icon.row)
            height: width
            sourceSize: Qt.size(64, 64)
            source: card.win ? card.view.controller.iconSource(card.win.app) : ""
            visible: status === Image.Ready
        }
        Text {
            objectName: "title"
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, label.room - (icon.visible ? icon.width + label.spacing : 0) - (place.visible ? place.width + label.spacing : 0))
            text: card.win ? card.win.title : ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            maximumLineCount: 1
            color: card.view.foreground
            font.pixelSize: card.view.px(Style.text.body)
        }
        Text {
            id: place
            visible: card.view.finding
            anchors.verticalCenter: parent.verticalCenter
            text: card.win ? card.win.ws : ""
            color: card.view.accent
            font.family: card.view.monoFont
            font.pixelSize: card.view.px(Style.text.body)
        }
    }
}
