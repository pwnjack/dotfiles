pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The installed apps with their icons, or any other command typed by hand.
RowLayout {
    id: picker
    required property var theme
    required property string key
    property string label: ""
    property var choices: []
    property string value: ""
    property string placeholder: ""
    property bool dimmed: false
    property var iconSource: null
    property bool typing: false
    readonly property alias open: combo.open
    readonly property bool changed: entry.text.trim() !== "" && entry.text !== value
    signal picked(var value)
    // No option file can hold a line break, so this never collides with a command.
    readonly property string other: "\n"
    function commit() { if (changed) picked(entry.text.trim()); typing = false; }
    function start() { typing = true; entry.text = value; entry.forceActiveFocus(); entry.selectAll(); }
    onValueChanged: typing = false
    spacing: 8
    IconButton {
        objectName: "listApps-" + picker.key
        visible: picker.typing
        theme: picker.theme
        flat: true
        size: 24
        // md-close
        glyph: picker.theme.glyph("f0156")
        label: "Back to the list of apps"
        onClicked: picker.typing = false
    }
    PanelButton {
        objectName: "apply-" + picker.key
        theme: picker.theme
        primary: true
        text: "Apply"
        visible: picker.typing && picker.changed
        onClicked: picker.commit()
    }
    PanelField {
        id: entry
        objectName: "entry-" + picker.key
        visible: picker.typing
        theme: picker.theme
        Layout.preferredWidth: 200
        pending: picker.changed
        dimmed: picker.dimmed
        placeholderText: picker.placeholder || "Command"
        Accessible.name: picker.label + " command"
        onAccepted: picker.commit()
        // Claimed before the panel's own Escape shortcut, which would close it.
        Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape
        Keys.onEscapePressed: picker.typing = false
    }
    PanelCombo {
        id: combo
        visible: !picker.typing
        theme: picker.theme
        key: picker.key
        iconSource: picker.iconSource
        // A command that is not one of the apps is still the choice in use, so it is listed.
        choices: picker.choices.concat(picker.value && !picker.choices.some(item => item.value === picker.value) ? [{label: picker.value, value: picker.value, icon: picker.value.split(" ")[0]}] : [],
            [{label: "Other command…", value: picker.other, glyph: "f018d"}])
        value: picker.value
        // Arrow keys would otherwise step onto "Other command…" and change apps on the way.
        commitOnArrows: false
        dimmed: picker.dimmed
        Accessible.name: picker.label
        onPicked: value => { if (value === picker.other) picker.start(); else if (value !== picker.value) picker.picked(value); }
    }
}
