pragma ComponentBehavior: Bound
import QtQuick
import "style"
import "style/style.mjs" as Style

// One desktop of the row at the top, with its windows in small. Their pictures
// are the large ones, drawn once at this size.
Mover {
    id: mini
    required property int ws
    readonly property bool over: view.held !== null && view.held.over === ws
    readonly property bool fresh: !view.usedIds.includes(ws)
    readonly property real ratio: width / Math.max(1, view.width)
    readonly property bool quiet: view.finding && !view.found.some(w => w.ws === ws)

    x: px
    y: py
    width: view.places ? view.places.geometry.miniW : 0
    height: view.places ? view.places.geometry.miniH : 0
    scale: ps
    transformOrigin: Item.TopLeft
    opacity: po
    visible: placed && po > 0.01

    Accessible.role: Accessible.Button
    Accessible.name: "Workspace " + ws
    Accessible.checked: ws === view.pick
    Accessible.onPressAction: if (enabled) view.pickOrGo(ws)

    Loader {
        anchors.fill: parent
        sourceComponent: mini.fresh ? null : mini.view.controller.desktop
        onLoaded: { item.corner = Qt.binding(() => mini.view.px(Style.radius.control)); item.small = true; }
    }
    Rectangle {
        anchors.fill: parent
        radius: mini.view.px(Style.radius.control)
        color: mini.view.background
        opacity: mini.fresh ? 0.55 : mini.quiet ? 0.6 : 0.25
        Behavior on opacity { Fade {} }
    }
    Repeater {
        model: mini.view.model
        Loader {
            id: slot
            required property string wid
            readonly property var win: mini.view.byId[wid] || null
            active: win !== null && win.ws === mini.ws
            sourceComponent: Rectangle {
                id: pane
                readonly property var place: mini.over && mini.view.landing.shrunk && mini.view.landing.shrunk.id === slot.wid ? mini.view.landing.shrunk : slot.win
                readonly property var picture: mini.view.pictures[slot.wid] || null
                x: place.x * mini.ratio
                y: place.y * mini.ratio
                width: place.w * mini.ratio
                height: place.h * mini.ratio
                radius: mini.view.px(Style.radius.mark)
                color: mini.view.plate
                clip: true
                // Gone from here while it is held outside, and until it has landed.
                visible: !(mini.view.held && mini.view.held.id === slot.wid && mini.view.held.out) && mini.view.sinking !== slot.wid
                Behavior on x { enabled: mini.view.settled; Settle {} }
                Behavior on y { enabled: mini.view.settled; Settle {} }
                Behavior on width { enabled: mini.view.settled; Settle {} }
                Behavior on height { enabled: mini.view.settled; Settle {} }
                ShaderEffectSource {
                    id: copy
                    readonly property int taken: pane.picture ? pane.picture.taken : 0
                    onTakenChanged: retake.restart()
                    Timer { id: retake; interval: Style.time.quick; onTriggered: copy.scheduleUpdate() }
                    anchors.fill: parent
                    sourceItem: pane.picture
                    live: false
                    textureSize: Qt.size(Math.ceil(slot.win.w * mini.ratio * 2), Math.ceil(slot.win.h * mini.ratio * 2))
                    opacity: pane.picture ? 1 : 0
                    Behavior on opacity { Fade {} }
                }
                Image {
                    anchors.centerIn: parent
                    width: Math.min(mini.height * 0.24, parent.width * 0.6, parent.height * 0.6)
                    height: width
                    sourceSize: Qt.size(64, 64)
                    source: mini.view.controller.iconSource(slot.win.app)
                }
            }
        }
    }
    // Where a held window would land.
    Rectangle {
        visible: mini.over && mini.view.held.ws !== mini.ws
        readonly property var place: mini.view.landing.slot
        x: place ? place.x * mini.ratio : 0
        y: place ? place.y * mini.ratio : 0
        width: place ? place.w * mini.ratio : 0
        height: place ? place.h * mini.ratio : 0
        radius: mini.view.px(Style.radius.mark)
        color: Qt.rgba(mini.view.accent.r, mini.view.accent.g, mini.view.accent.b, 0.28)
        border.width: 1
        border.color: mini.view.accent
    }
    Rectangle {
        anchors.fill: parent
        radius: mini.view.px(Style.radius.control)
        color: "transparent"
        border.width: mini.over ? 2 : 1
        border.color: mini.over ? mini.view.accent : mini.view.line
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height + mini.view.px(5)
        text: mini.ws
        color: mini.ws === mini.view.pick && !mini.view.finding ? mini.view.accent : mini.view.foreground
        font.family: mini.view.monoFont
        font.pixelSize: mini.view.px(Style.text.small)
    }
}
