import QtQuick
import "style"
import "style/style.mjs" as Style

// The password field. The text itself lives in the host, once, so every
// monitor shows the same; the input here is unseen and only takes the keys.
Item {
    id: field
    required property var view
    readonly property var host: view.host
    readonly property bool filled: host.typed !== ""
    readonly property bool shut: host.blocked
    property bool arrow: true       // the button that sends it
    property string placeholder: "Password"
    implicitWidth: view.px(420)
    implicitHeight: view.px(60)

    function take() { input.forceActiveFocus(); }
    Connections {
        target: field.host
        function onTypedChanged() { if (input.text !== field.host.typed) input.text = field.host.typed; caret.opacity = 1; if (caret.visible) blink.restart(); }
        function onRefusedAgain() { shake.restart(); }
    }

    Rectangle {
        id: box
        anchors.centerIn: parent
        width: field.host.done ? height : field.width
        height: field.height
        radius: field.host.done ? height / 2 : field.view.px(Style.radius.group)
        color: field.host.done ? field.host.accent : Qt.alpha(field.host.background, 0.88)
        border.width: 1
        border.color: field.host.done ? field.host.accent : field.host.problem !== "" || field.shut ? field.host.error : field.view.tone(0.2)
        clip: true
        Behavior on width { enabled: field.view.moves; Glide {} }
        Behavior on radius { enabled: field.view.moves; Glide {} }
        Behavior on color { Tint {} }
        Behavior on border.color { Tint {} }
        transform: Translate { id: push }
        SequentialAnimation {
            id: shake
            running: false
            NumberAnimation { target: push; property: "x"; to: -field.view.px(14); duration: Style.time.shake }
            NumberAnimation { target: push; property: "x"; to: field.view.px(14); duration: 2 * Style.time.shake }
            NumberAnimation { target: push; property: "x"; to: -field.view.px(7); duration: 2 * Style.time.shake }
            NumberAnimation { target: push; property: "x"; to: field.view.px(4); duration: Style.time.shake }
            NumberAnimation { target: push; property: "x"; to: 0; duration: Style.time.shake }
        }

        TextInput {
            id: input
            anchors.fill: parent
            opacity: 0
            focus: true
            echoMode: TextInput.Password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            maximumLength: 512
            readOnly: field.host.busy || field.host.done || field.shut
            Accessible.role: Accessible.EditableText
            Accessible.name: "Password"
            Accessible.passwordEdit: true
            onTextEdited: field.host.type(text)
            onAccepted: field.host.submit()
            Keys.onEscapePressed: field.host.type("")
            Keys.onPressed: event => { field.host.keyPressed(event.key); event.accepted = false; }
        }
        MouseArea { anchors.fill: parent; onClicked: field.take() } // a11y: not a control

        // Lock, spinner or tick, in the same place.
        Item {
            id: lead
            width: box.height
            height: box.height
            readonly property color ink: field.host.done ? field.host.overAccent : field.host.problem !== "" || field.shut ? field.host.error : field.view.dim
            Icon { anchors.centerIn: parent; name: "lock"; size: field.view.px(24); color: lead.ink; opacity: field.host.busy || field.host.done ? 0 : 1; Behavior on opacity { Quick {} } }
            Icon { anchors.centerIn: parent; name: "check"; size: field.view.px(26); color: lead.ink; opacity: field.host.done ? 1 : 0; scale: field.host.done ? 1 : 0.5; Behavior on opacity { Fade {} } Behavior on scale { Glide {} } }
            Item {
                anchors.centerIn: parent
                width: field.view.px(24)
                height: width
                opacity: field.host.busy && !field.host.done ? 1 : 0
                Behavior on opacity { Quick {} }
                Rectangle { anchors.fill: parent; radius: height / 2; color: "transparent"; border.width: field.view.px(3); border.color: Qt.alpha(field.host.accent, 0.25) }
                Rectangle { width: field.view.px(6); height: width; radius: height / 2; color: field.host.accent; x: (parent.width - width) / 2; y: -field.view.px(1.5) }
                RotationAnimation on rotation { running: field.host.busy; from: 0; to: 360; duration: Style.time.turn; loops: Animation.Infinite }
            }
        }
        Item {
            anchors { left: lead.right; right: send.left; top: parent.top; bottom: parent.bottom; rightMargin: field.view.px(8) }
            opacity: field.host.done ? 0 : 1
            clip: true
            Behavior on opacity { Quick {} }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: field.placeholder
                textFormat: Text.PlainText
                color: field.view.dim
                font.family: field.host.textFont
                font.pixelSize: field.view.px(Style.text.heading)
                opacity: field.filled ? 0 : 1
                Behavior on opacity { Quick {} }
                Accessible.ignored: true
            }
            Rectangle {
                id: caret
                x: Math.min(dots.width + (field.filled ? field.view.px(6) : -field.view.px(5)), parent.width - width)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(1, field.view.px(2))
                height: field.view.px(26)
                color: field.host.accent
                visible: input.activeFocus && !input.readOnly
                // It comes to rest: a screen locked for hours draws nothing.
                SequentialAnimation on opacity {
                    id: blink
                    running: caret.visible
                    loops: 20
                    NumberAnimation { to: 0; duration: 0 }
                    PauseAnimation { duration: Style.time.blink }
                    NumberAnimation { to: 1; duration: 0 }
                    PauseAnimation { duration: Style.time.blink }
                }
            }
            Row {
                id: dots
                anchors.verticalCenter: parent.verticalCenter
                spacing: field.view.px(9)
                // As many as fit: how long the password is beyond that stays untold.
                Repeater {
                    model: Math.min(field.host.typed.length, 12)
                    Rectangle {
                        id: dot
                        width: field.view.px(12)
                        height: width
                        radius: height / 2
                        color: field.host.foreground
                        opacity: field.host.busy ? 0.6 : 1
                        NumberAnimation on scale { running: field.view.moves; from: 0; to: 1; duration: Style.time.fade; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            x: field.width - field.view.px(field.arrow ? 94 : 46)
            name: "caps"
            size: field.view.px(26)
            color: field.host.accent
            opacity: field.host.capsOn && !field.host.done ? 1 : 0
            Behavior on opacity { Fade {} }
        }
        Press {
            id: send
            objectName: "send"
            visible: field.arrow
            view: field.view
            x: field.width - width - field.view.px(8)
            anchors.verticalCenter: parent.verticalCenter
            width: field.view.px(44)
            height: width
            radius: field.view.px(Style.radius.control)
            icon: "enter"
            name: field.host.boot ? "Log in" : "Unlock"
            strong: true
            enabled: field.filled && !input.readOnly
            opacity: enabled ? 1 : 0
            scale: enabled ? 1 : 0.6
            Behavior on opacity { Fade {} }
            Behavior on scale { Glide {} }
            onPressed: field.host.submit()
        }
    }
}
