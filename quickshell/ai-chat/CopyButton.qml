import QtQuick

// Copies `what` and says so for a moment.
Press {
    id: copy
    property string what: ""
    property bool copied: false
    size: panel.px(26)
    glyphSize: panel.px(13)
    glyph: copied ? 0xf012c : 0xf018f
    label: copied ? "Copied" : "Copy"
    onClicked: { panel.controller.copy(what); copied = true; reset.restart(); }
    Timer { id: reset; interval: 1400; onTriggered: copy.copied = false }
}
