pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "pages.mjs" as Pages
import "style"
import "style/style.mjs" as Style

// One catalog row: title and secondary line on the left, then the reset button, then
// the control. Controls sit right-aligned at fixed widths, so they line up down a page
// the way a macOS settings pane does.
PanelRow {
    id: control
    required property var row
    required property var settingState
    required property var controller
    readonly property bool ready: settingState.value !== undefined && !settingState.error
    // Shown but not editable while the toggle it depends on is off (blur size without blur).
    readonly property bool dependencyOff: Pages.dependencyOff(row, controller.values)
    readonly property bool idle: !controller.busy && !controller.authPending && !controller.pendingDisplay
    readonly property bool editable: ready && idle && !dependencyOff
    // Faded only when it cannot be used, not for the moment a save takes.
    readonly property bool dimmed: !ready || dependencyOff || controller.authPending || !!controller.pendingDisplay
    readonly property string clock: controller.values["region.clock"]?.value || ""
    // What the row would become, while a slider is held and until the change is read back:
    // the desktop preview shows it at once.
    signal previewed(var value)
    function commit(value) { control.previewed(value); control.controller.change(control.row.id, value); }
    function formatted(value) { return Pages.formatValue(row, value, clock); }
    RowLabel {
        theme: control.theme
        opacity: control.dependencyOff ? 0.42 : 1
        title: control.row.title
        detail: control.settingState.error || control.settingState.note || control.row.description || ""
        detailName: control.settingState.note ? "note-" + control.row.id : control.settingState.error ? "error-" + control.row.id : ""
        warn: !!control.settingState.error
    }
    IconButton {
        objectName: "reset-" + control.row.id
        theme: control.theme
        visible: !!control.settingState.reset
        flat: true
        size: 24
        // md-restore
        glyph: control.theme.glyph("f099b")
        label: "Reset " + control.row.title
        tip: "Reset to default"
        enabled: control.ready && control.idle
        dimmed: false
        onClicked: control.controller.reset(control.row.id)
    }
    PanelSwitch {
        objectName: "toggle-" + control.row.id
        theme: control.theme
        visible: control.row.kind === "toggle"
        enabled: control.editable
        dimmed: control.dimmed
        checked: control.settingState.value === true
        Accessible.name: control.row.title
        onToggled: control.commit(checked)
    }
    Loader {
        // A palette's tiles need the whole width, so SettingsView puts them under this row.
        active: control.row.kind !== "toggle" && control.row.control !== "palette"
        visible: active
        enabled: control.editable
        readonly property bool dragged: control.row.kind === "slider" && !Pages.isPicked(control.row)
        Layout.preferredWidth: dragged ? 290 : item ? item.implicitWidth : 0
        sourceComponent: dragged ? sliderComponent : Pages.isPicked(control.row) ? stopsComponent
            : control.row.control === "app" ? appComponent
            : control.row.control === "segments" ? segmentsComponent : control.row.kind === "select" ? selectComponent : textComponent
    }
    Component {
        id: sliderComponent
        RowLayout {
            spacing: 10
            opacity: control.dimmed ? 0.42 : 1
            Label { visible: !!control.row.ends; text: control.row.ends ? control.row.ends[0] : ""; color: control.theme.dim; font.pixelSize: Style.text.small }
            Slider {
                id: slider
                objectName: "slider-" + control.row.id
                Layout.fillWidth: true
                implicitHeight: 28
                hoverEnabled: true
                from: control.row.min; to: control.row.max; stepSize: control.row.step
                // An inverted row (a duration shown as a speed) draws mirrored; `stored` is what is written.
                value: control.ready ? Pages.mirror(control.row, Number(control.settingState.value)) : from
                readonly property real stored: Pages.mirror(control.row, value)
                Accessible.name: control.row.title
                onMoved: { control.previewed(stored); if (!pressed) control.commit(Number(stored.toFixed(4))); }
                onPressedChanged: {
                    control.controller.interacting = pressed ? control.row.id : "";
                    if (!pressed && control.ready && Math.abs(stored - Number(control.settingState.value)) > 0.00001)
                        control.commit(Number(stored.toFixed(4)));
                }
                background: Rectangle {
                    x: slider.leftPadding; y: slider.topPadding + slider.availableHeight / 2 - height / 2
                    width: slider.availableWidth; height: 4; radius: height / 2
                    color: Qt.rgba(control.theme.foreground.r, control.theme.foreground.g, control.theme.foreground.b, 0.16)
                    Rectangle { width: slider.visualPosition * parent.width; height: parent.height; radius: height / 2; color: control.theme.accent }
                }
                handle: Rectangle {
                    x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                    y: slider.topPadding + slider.availableHeight / 2 - height / 2
                    width: 16; height: 16; radius: height / 2
                    color: control.theme.foreground
                    border.width: slider.visualFocus ? 2 : 0
                    border.color: control.theme.accent
                    // A halo says the handle can be grabbed, and that it has been.
                    Rectangle {
                        anchors.centerIn: parent
                        z: -1
                        width: 28; height: 28; radius: height / 2
                        color: control.theme.accent
                        opacity: slider.pressed ? 0.3 : slider.hovered ? 0.18 : 0
                        Behavior on opacity { Quick {} }
                    }
                }
            }
            Label { visible: !!control.row.ends; text: control.row.ends ? control.row.ends[1] : ""; color: control.theme.dim; font.pixelSize: Style.text.small }
            Label {
                objectName: "value-" + control.row.id
                visible: !control.row.ends
                text: control.ready ? control.formatted(slider.stored) : "…"
                color: control.theme.foreground
                horizontalAlignment: Text.AlignRight
                font.pixelSize: Style.text.small
                font.features: { "tnum": 1 }
                Layout.preferredWidth: 52
            }
        }
    }
    Component {
        id: selectComponent
        PanelCombo {
            theme: control.theme
            key: control.row.id
            choices: control.row.items || control.settingState.choices || []
            value: control.settingState.value
            commitOnArrows: !control.row.auth
            iconSource: name => control.controller.iconSource(name)
            dimmed: control.dimmed
            Accessible.name: control.row.title
            onPicked: value => control.commit(value)
            onOpenChanged: control.controller.interacting = open ? control.row.id : ""
        }
    }
    Component {
        id: appComponent
        AppPicker {
            theme: control.theme
            key: control.row.id
            label: control.row.title
            choices: control.settingState.choices || []
            value: control.ready ? String(control.settingState.value) : ""
            placeholder: control.row.placeholder || ""
            dimmed: control.dimmed
            iconSource: name => control.controller.iconSource(name)
            onPicked: value => control.commit(value)
            onOpenChanged: control.controller.interacting = open ? control.row.id : ""
        }
    }
    Component {
        id: segmentsComponent
        PanelSegments {
            theme: control.theme
            key: control.row.id
            label: control.row.title
            choices: control.row.items
            value: control.settingState.value
            source: control.settingState
            dimmed: control.dimmed
            onPicked: value => control.commit(value)
        }
    }
    Component {
        id: stopsComponent
        PanelCombo {
            theme: control.theme
            key: control.row.id
            choices: control.ready ? Pages.stopChoices(control.row, control.settingState.value, control.clock) : []
            value: control.settingState.value
            commitOnArrows: false
            dimmed: control.dimmed
            Accessible.name: control.row.title
            onPicked: value => control.commit(value)
            onOpenChanged: control.controller.interacting = open ? control.row.id : ""
        }
    }
    Component {
        id: textComponent
        RowLayout {
            id: textRow
            spacing: 8
            readonly property bool changed: control.ready && entry.text !== String(control.settingState.value)
            // Apply sits left of the field, so the field's edge stays aligned with every other control.
            PanelButton {
                objectName: "apply-" + control.row.id
                theme: control.theme
                primary: true
                text: "Apply"
                visible: textRow.changed
                enabled: entry.text.trim() !== "" || !!control.row.optional
                onClicked: control.controller.change(control.row.id, entry.text)
            }
            PanelField {
                id: entry
                theme: control.theme
                objectName: "entry-" + control.row.id
                Layout.preferredWidth: 200
                pending: textRow.changed
                dimmed: control.dimmed
                placeholderText: control.row.placeholder || ""
                text: control.ready ? String(control.settingState.value) : ""
                Accessible.name: control.row.title
                onAccepted: { if ((text.trim() || control.row.optional) && text !== String(control.settingState.value)) control.controller.change(control.row.id, text); }
            }
        }
    }
}
