pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "style/style.mjs" as Style

// Wireless peripherals from scripts/devices/devices.sh — the same reader the Waybar
// battery module and the low-battery toast use. shell.qml re-reads it every 10 s
// while this page is on screen, and never otherwise.
SettingsSection {
    id: page
    required property var controller
    objectName: "devicesView"
    readonly property var model: controller.devices
    readonly property bool ready: Array.isArray(model)
    readonly property var glyphs: ({gamepad: 0xF0297, mouse: 0xF037D, keyboard: 0xF030C, headset: 0xF02CB, other: 0xF0FB0})
    function known(d) { return (d.percent !== null && d.percent !== undefined) || !!d.level; }
    function value(d) {
        if (d.percent !== null && d.percent !== undefined) return d.percent + " %";
        if (d.level) return d.level.charAt(0).toUpperCase() + d.level.slice(1);
        return "No battery info";
    }
    function stateText(d) {
        if (d.state === "asleep") return d.percent !== null && d.percent !== undefined ? "Asleep · last reading" : "Asleep";
        return d.charging ? "Charging" : "Connected";
    }
    title: "Wireless devices"
    footer: "Battery levels refresh every 10 seconds."
    PanelRow {
        visible: !page.model
        theme: page.theme
        Label { text: "Reading devices…"; color: page.theme.dim; font.pixelSize: Style.text.body }
    }
    PanelRow {
        visible: !!page.model && !page.ready
        theme: page.theme
        Label {
            objectName: "devicesError"
            textFormat: Text.PlainText
            text: page.model && page.model.error ? "Could not read devices: " + page.model.error : ""
            color: page.theme.warn; font.pixelSize: Style.text.body; wrapMode: Text.Wrap; Layout.fillWidth: true
        }
    }
    PanelRow {
        visible: page.ready && !page.model.length
        theme: page.theme
        Label { objectName: "noDevices"; text: "No wireless devices found."; color: page.theme.dim; font.pixelSize: Style.text.body }
    }
    Repeater {
        model: page.ready ? page.model : []
        delegate: PanelRow {
            id: device
            required property var modelData
            required property int index
            readonly property bool alerting: modelData.alert === "low" || modelData.alert === "critical"
            theme: page.theme
            divider: index > 0
            IconTile { theme: page.theme; glyph: String.fromCodePoint(page.glyphs[device.modelData.kind] || page.glyphs.other); glyphName: "device-" + device.modelData.id + "-icon" }
            RowLabel {
                theme: page.theme
                title: device.modelData.name
                detail: page.stateText(device.modelData)
                detailName: "device-" + device.modelData.id + "-state"
                clipped: true
            }
            Label {
                objectName: "device-" + device.modelData.id + "-value"
                text: page.value(device.modelData)
                color: device.alerting ? page.theme.warn : page.known(device.modelData) ? page.theme.foreground : page.theme.dim
                font.pixelSize: Style.text.body; font.weight: device.alerting ? Font.DemiBold : Font.Normal
                opacity: device.modelData.state === "asleep" ? 0.6 : 1
            }
        }
    }
}
