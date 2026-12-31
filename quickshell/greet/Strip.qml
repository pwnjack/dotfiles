import QtQuick
import "style"
import "style/style.mjs" as Style

// The strip at the bottom, shaped like the bar: on-screen keyboard, layout,
// session or music, power.
Item {
    id: strip
    required property var view
    readonly property var host: view.host
    property bool keys: false       // the on-screen keyboard is open
    property bool menu: false       // the power choices are open
    property string sure: ""        // the choice waiting for its second press
    implicitWidth: row.implicitWidth + view.px(16)
    implicitHeight: view.px(64)
    onMenuChanged: sure = ""

    component Divider: Item {
        width: strip.view.px(17)
        height: strip.view.px(30)
        anchors.verticalCenter: parent.verticalCenter
        Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: strip.view.tone(Style.tone.outline) }
    }
    component Part: Press { view: strip.view; height: strip.view.px(48); anchors.verticalCenter: parent.verticalCenter; family: strip.host.monoFont }

    Rectangle {
        anchors.fill: parent
        radius: strip.view.px(Style.radius.panel)
        color: Qt.alpha(strip.host.background, 0.88)
        border.width: 1
        border.color: strip.view.tone(Style.tone.outline)
    }
    MouseArea { anchors.fill: parent } // a11y: not a control
    Row {
        id: row
        anchors.centerIn: parent
        height: parent.height
        spacing: strip.view.px(2)
        Part { objectName: "keyboard"; icon: "keyboard"; name: "On-screen keyboard"; on: strip.keys; onPressed: { strip.menu = false; strip.keys = !strip.keys; strip.view.take(); } }
        // Without a second layout there is nothing to switch to.
        Part { objectName: "layout"; visible: strip.host.layouts.length > 1; label: strip.host.layout.toUpperCase(); name: "Keyboard layout, " + strip.host.layout; onPressed: { strip.host.nextLayout(); strip.view.take(); } }
        Divider { visible: strip.host.users.length > 1 || strip.host.sessions.length > 0 || strip.host.track !== null }
        // Only where there is a second account to log in to.
        Part { objectName: "user"; visible: strip.host.users.length > 1; label: strip.host.name; name: "Account, " + label; onPressed: { strip.host.nextUser(); strip.view.take(); } }
        Part { objectName: "session"; visible: strip.host.sessions.length > 0; label: strip.host.sessions[strip.host.session] || ""; name: "Session, " + label; onPressed: { strip.host.nextSession(); strip.view.take(); } }
        Row {
            id: song
            visible: strip.host.track !== null
            anchors.verticalCenter: parent.verticalCenter
            spacing: strip.view.px(12)
            leftPadding: strip.view.px(6)
            rightPadding: strip.view.px(6)
            Rectangle {
                width: strip.view.px(44)
                height: width
                radius: strip.view.px(Style.radius.control)
                color: strip.view.tone(0.14)
                clip: true
                Image { anchors.fill: parent; source: strip.host.track?.art || ""; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { width: Math.min(implicitWidth, strip.view.px(240)); elide: Text.ElideRight; textFormat: Text.PlainText; text: strip.host.track?.title || ""; color: strip.host.foreground; font.family: strip.host.textFont; font.pixelSize: strip.view.px(Style.text.title); font.weight: Font.DemiBold }
                Text { width: Math.min(implicitWidth, strip.view.px(240)); elide: Text.ElideRight; textFormat: Text.PlainText; visible: text !== ""; text: strip.host.track?.artist || ""; color: strip.view.dim; font.family: strip.host.textFont; font.pixelSize: strip.view.px(Style.text.reading) }
            }
        }
        Part { visible: strip.host.track?.canToggle ?? false; icon: strip.host.track?.playing ? "pause" : "play"; name: strip.host.track?.playing ? "Pause" : "Play"; onPressed: strip.host.togglePlaying() }
        Part { visible: strip.host.track?.canNext ?? false; icon: "next"; name: "Next track"; onPressed: strip.host.nextTrack() }
        Divider {}
        Part { objectName: "power"; icon: "power"; name: "Power"; on: strip.menu; onPressed: { strip.keys = false; strip.menu = !strip.menu; } }
    }
    Rectangle {
        id: choices
        anchors.horizontalCenter: parent.horizontalCenter
        width: options.implicitWidth + strip.view.px(14)
        height: strip.view.px(64)
        y: -height - strip.view.px(strip.menu ? 12 : 0)
        radius: strip.view.px(Style.radius.panel)
        color: strip.host.background
        border.width: 1
        border.color: strip.view.tone(Style.tone.outline)
        opacity: strip.menu ? 1 : 0
        visible: opacity > 0
        enabled: strip.menu
        Behavior on opacity { Fade {} }
        Behavior on y { Glide {} }
        MouseArea { anchors.fill: parent } // a11y: not a control
        Row {
            id: options
            anchors.centerIn: parent
            spacing: strip.view.px(4)
            Repeater {
                model: strip.host.powers
                Press {
                    required property var modelData
                    objectName: "power-" + modelData.act
                    view: strip.view
                    height: strip.view.px(50)
                    width: strip.view.px(158)
                    icon: modelData.icon
                    strong: strip.sure === modelData.act
                    label: modelData.word + (strong ? "?" : "")
                    // What ends the session asks once more.
                    onPressed: {
                        if (modelData.ask && !strong) { strip.sure = modelData.act; return; }
                        strip.menu = false;
                        strip.host.power(modelData.act);
                    }
                }
            }
        }
    }
}
