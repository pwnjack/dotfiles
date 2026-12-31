import QtQuick
import QtQuick.Effects
import "style"
import "style/style.mjs" as Style
import "model.mjs" as Model

// The lock and the login screen: one view, drawn by quickshell/lock and by the
// SDDM theme in sddm/login. It needs plain Qt Quick only. The host answers:
//   background foreground accent overAccent error, textFont monoFont clockFont
//   now twelve dateText deskDate, wallpaper, name picture, boot
//   typed busy done blocked problem capsOn hint { text, bad }, refusedAgain()
//   layouts layout, users, sessions session, track, powers
//   type(text) submit() keyPressed(key) nextLayout() nextSession() nextUser()
//   togglePlaying() nextTrack() power(act)
Item {
    id: view
    required property var host
    property bool primary: true     // the monitor with the field
    property bool through: false    // the desktop itself shows behind it
    property bool moves: true
    property url wallpaper: host.wallpaper || ""
    // "away": as the desktop. "open". "clear": on the way out.
    property string stage: "away"
    readonly property bool open: stage === "open"
    // Where the desktop clock is on this monitor, or null when there is none to
    // start from or to land on.
    property var spot: null
    property real spotSize: Style.text.desktop

    readonly property real uiScale: Math.max(0.6, Math.min(2.4, height / 1080, width / 900))
    readonly property color dim: tone(Style.tone.dim)
    function px(length) { return length * uiScale; }
    function tone(share) { return Qt.alpha(host.foreground, share); }
    function take() { if (primary) field.take(); else spare.forceActiveFocus(); }
    // Keys typed while the pointer is on a monitor without the field.
    Item {
        id: spare
        focus: !view.primary
        Keys.onPressed: event => {
            const host = view.host;
            host.keyPressed(event.key);
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) host.submit();
            else if (event.key === Qt.Key_Escape) host.type("");
            else if (event.key === Qt.Key_Backspace) host.type([...host.typed].slice(0, -1).join(""));
            else if (event.text >= " " && event.text !== "\x7f") host.type(host.typed + event.text);
        }
    }
    readonly property bool keys: open && primary && strip.keys
    readonly property real rise: keys ? px(306) : 0

    // ---- behind

    Rectangle { anchors.fill: parent; visible: !view.through; color: view.host.background }
    Image {
        id: paper
        anchors.fill: parent
        visible: !view.through
        source: view.wallpaper
        sourceSize: Qt.size(Math.round(view.width * Screen.devicePixelRatio), 0)
        fillMode: Image.PreserveAspectCrop
    }
    // Blurred once from a small copy and kept as one picture, as the workspace
    // overview does: no frame of a movement pays for a blur.
    Item {
        anchors.fill: parent
        opacity: view.open ? 1 : 0
        Behavior on opacity { enabled: view.moves; Glide {} }
        layer.enabled: true
        Rectangle { anchors.fill: parent; color: view.host.background }
        Image {
            id: small
            anchors.fill: parent
            source: view.wallpaper
            sourceSize: Qt.size(480, 0)
            fillMode: Image.PreserveAspectCrop
        }
        MultiEffect { anchors.fill: parent; source: small; autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 48 }
        Rectangle { anchors.fill: parent; color: Qt.alpha(view.host.background, 0.5) }
    }
    MouseArea { anchors.fill: parent; onClicked: { strip.menu = false; view.take(); } } // a11y: not a control

    // ---- the clock

    Clock {
        id: clock
        readonly property real full: Style.text.clock * view.uiScale
        readonly property bool landed: !view.open && view.spot !== null
        readonly property real ratio: landed ? view.spotSize / full : view.keys ? 0.62 : 1
        visible: view.primary || view.spot !== null
        now: view.host.now
        twelve: view.host.twelve
        family: view.host.clockFont
        color: view.host.foreground
        size: full
        transformOrigin: Item.Center
        // By its middle, so size and place move as one.
        x: (landed ? view.spot.right - width * ratio / 2 : view.width / 2) - width / 2
        y: (landed ? view.spot.time : view.keys ? view.px(122) : view.px(view.open ? 330 : 290)) - height / 2
        scale: ratio
        opacity: landed ? 0.8 : view.open && view.primary ? 1 : 0
        Behavior on x { enabled: view.moves; Glide { duration: Style.time.cross } }
        Behavior on y { enabled: view.moves; Glide { duration: Style.time.cross } }
        Behavior on scale { enabled: view.moves; Glide { duration: Style.time.cross } }
        Behavior on opacity { enabled: view.moves; Fade {} }
    }
    Text {
        objectName: "deskDate"
        visible: view.spot !== null
        x: view.spot ? view.spot.right - width : 0
        y: view.spot ? view.spot.date - height / 2 : 0
        text: view.host.deskDate
        textFormat: Text.PlainText
        color: view.host.foreground
        font.family: view.host.clockFont
        font.pixelSize: view.spotSize * 0.225
        opacity: view.open ? 0 : 0.8
        Behavior on opacity {
            enabled: view.moves
            SequentialAnimation { PauseAnimation { duration: view.open ? 0 : Style.time.travel } Fade {} }
        }
    }

    // ---- what arrives with it

    component Arriving: Item {
        id: arriving
        property real from: view.px(36)
        property int late: 0
        property real lift: 0
        anchors.horizontalCenter: view.horizontalCenter
        width: childrenRect.width
        height: childrenRect.height
        visible: view.primary && opacity > 0
        enabled: view.open
        opacity: view.open ? 1 : 0
        transform: Translate {
            y: view.open ? -arriving.lift : arriving.from
            Behavior on y { enabled: view.moves; SequentialAnimation { PauseAnimation { duration: view.open ? arriving.late : 0 } Glide {} } }
        }
        Behavior on opacity { enabled: view.moves; SequentialAnimation { PauseAnimation { duration: view.open ? arriving.late : 0 } Fade {} } }
    }
    Arriving {
        y: view.px(422)
        from: -view.px(24)
        lift: view.keys ? view.px(242) : 0
        Text {
            text: view.host.dateText
            textFormat: Text.PlainText
            color: view.host.foreground
            font.family: view.host.textFont
            font.pixelSize: view.px(Style.text.display)
            font.weight: Font.Medium
        }
    }
    Arriving {
        y: view.px(572)
        late: Style.time.shake
        lift: view.rise
        Column {
            Face { view: view; anchors.horizontalCenter: parent.horizontalCenter; width: view.px(84); height: width; picture: view.host.picture; name: view.host.name }
            Item { width: 1; height: view.px(12) }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, view.px(420))
                elide: Text.ElideRight
                text: view.host.name
                textFormat: Text.PlainText
                color: view.host.foreground
                font.family: view.host.textFont
                font.pixelSize: view.px(Style.text.display * 0.9)
                font.weight: Font.DemiBold
            }
            Item { width: 1; height: view.px(20) }
            PasswordField { id: field; view: view; anchors.horizontalCenter: parent.horizontalCenter }
            Item { width: 1; height: view.px(16) }
            Text {
                objectName: "hint"
                anchors.horizontalCenter: parent.horizontalCenter
                height: view.px(28)
                width: Math.min(implicitWidth, view.px(860))
                elide: Text.ElideRight
                text: view.host.hint.text
                textFormat: Text.PlainText
                color: view.host.hint.bad ? view.host.error : view.host.foreground
                font.family: view.host.textFont
                font.pixelSize: view.px(Style.text.heading)
                font.weight: Font.Medium
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
    }
    Keyboard {
        id: board
        view: view
        layout: view.host.layout
        anchors.horizontalCenter: parent.horizontalCenter
        y: view.px(566) + (view.keys ? 0 : view.px(60))
        opacity: view.keys ? 1 : 0
        visible: opacity > 0
        enabled: view.keys
        Behavior on opacity { Fade {} }
        Behavior on y { Glide {} }
    }
    Arriving {
        y: view.px(972)
        late: 2 * Style.time.shake
        Strip { id: strip; view: view }
    }
    onStageChanged: if (!open) { strip.menu = false; strip.keys = false; }
}
