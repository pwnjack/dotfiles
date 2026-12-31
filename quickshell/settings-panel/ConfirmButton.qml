import QtQuick

// A button for something that cannot be undone here: the first press asks, the second
// does it, and an unanswered question lapses, so a later stray click changes nothing.
PanelButton {
    id: button
    property string label: ""
    property string question: "Confirm"
    property bool confirm: false
    signal confirmed()
    danger: true
    primary: confirm
    text: confirm ? question : label
    onClicked: {
        if (!confirm) { confirm = true; return; }
        confirm = false;
        confirmed();
    }
    Timer { interval: 5000; running: button.confirm; onTriggered: button.confirm = false }
}
