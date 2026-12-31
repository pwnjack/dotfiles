pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style/style.mjs" as Style

// The audio devices the sound popover lists: a name for each and a switch for whether it
// shows there. shell.qml re-reads soundDevices while the Sound page is on screen. The
// "Output" and "Input" sections above come from catalog.json like any other section.
SettingsSection {
    id: page
    required property var controller
    objectName: "soundView"
    title: "Names & visibility"
    footer: "Switched-off devices are left out of the bar's volume menu. They keep working."
    // The Repeater draws this array, not controller.sound: replacing a Repeater's array rebuilds its
    // delegates and wipes typed text, so a reply that lands while a name is being edited is held and
    // drawn once that field lets go.
    property var entries: []
    property string editing: ""
    property bool held: false
    readonly property var sound: controller.sound
    function build() {
        const sound = page.sound;
        if (!sound) return [];
        const tagged = (devices, tag) => (devices || []).map(device => ({ device: device, input: tag === "Mic", tag: device.virtual ? "Virtual" : tag,
            inUse: device.name === (tag === "Mic" ? sound.defaultSource : sound.defaultSink) }));
        return tagged(sound.outputs, "Speaker").concat(tagged(sound.inputs, "Mic"));
    }
    function sync() {
        if (page.editing) { page.held = true; return; }
        page.held = false;
        page.entries = page.build();
    }
    onSoundChanged: sync()
    onEditingChanged: if (!editing && held) sync()
    Component.onCompleted: sync()

    PanelRow {
        visible: !page.sound && !page.controller.soundError
        theme: page.theme
        Label { text: "Reading devices…"; color: page.theme.dim; font.pixelSize: Style.text.body }
    }
    PanelRow {
        objectName: "soundError"
        visible: !!page.controller.soundError
        theme: page.theme
        Label {
            objectName: "soundErrorText"
            textFormat: Text.PlainText
            text: page.controller.soundError + (page.sound ? " The list below may be out of date." : "")
            color: page.theme.warn; font.pixelSize: Style.text.body; wrapMode: Text.Wrap; Layout.fillWidth: true
        }
        PanelButton {
            objectName: "soundRetry"
            theme: page.theme
            text: "Retry"
            onClicked: page.controller.retrySound()
        }
    }
    PanelRow {
        visible: !!page.sound && !page.entries.length
        theme: page.theme
        Label { text: "No audio devices found."; color: page.theme.dim; font.pixelSize: Style.text.body }
    }
    Repeater {
        model: page.entries
        delegate: PanelRow {
            id: line
            required property var modelData
            required property int index
            readonly property var device: modelData.device
            readonly property bool changed: name.text.trim() !== device.custom
            theme: page.theme
            divider: index > 0
            IconTile {
                theme: page.theme
                // md-microphone, md-surround_sound, md-speaker
                glyph: page.theme.glyph(line.modelData.input ? "f036c" : line.device.virtual ? "f05c5" : "f04c3")
            }
            RowLabel {
                theme: page.theme
                title: line.device.custom || line.device.label
                titleName: "soundLabel-" + line.device.name
                detail: line.modelData.tag + (line.modelData.inUse ? " · In use, so always shown" : line.device.shown ? "" : " · Hidden")
                detailName: "soundTag-" + line.device.name
                clipped: true
            }
            PanelButton {
                objectName: "soundApply-" + line.device.name
                theme: page.theme
                primary: true
                text: "Apply"
                visible: line.changed
                onClicked: line.apply()
            }
            PanelField {
                id: name
                objectName: "soundName-" + line.device.name
                theme: page.theme
                Layout.preferredWidth: 200
                placeholderText: "Own name"
                text: line.device.custom
                pending: line.changed
                Accessible.name: line.device.description
                onAccepted: if (line.changed) line.apply()
                onActiveFocusChanged: {
                    if (activeFocus) page.editing = line.device.name;
                    else if (page.editing === line.device.name) page.editing = "";
                }
            }
            PanelSwitch {
                objectName: "show-" + line.device.name
                theme: page.theme
                checked: line.device.shown
                // The current device has to stay in the popover, so it cannot be hidden.
                enabled: !line.modelData.inUse
                Accessible.name: "Show " + (line.device.custom || line.device.label)
                onToggled: page.controller.submit({ op: "soundShow", name: line.device.name, shown: checked })
            }
            function apply() { page.controller.submit({ op: "soundName", name: device.name, label: name.text }); }
        }
    }
}
