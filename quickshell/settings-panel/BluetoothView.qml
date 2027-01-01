pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "bluetooth.mjs" as Model
import "style/style.mjs" as Style

// The Bluetooth page: the switch, this computer's devices and the ones nearby.
// It draws Model.view(controller.bluetooth) and calls controller.bluetoothDo().
ColumnLayout {
    id: page
    required property var theme
    required property var controller
    objectName: "bluetoothView"
    readonly property var info: Model.view(controller.bluetooth)
    spacing: 22

    component DeviceRow: PanelRow {
        id: row
        required property var modelData
        required property int index
        property bool mine: false
        theme: page.theme
        divider: index > 0 || !mine
        IconTile { theme: page.theme; glyph: String.fromCodePoint(row.modelData.glyph) }
        RowLabel {
            theme: page.theme
            title: row.modelData.name
            detail: row.modelData.detail
            detailName: "bluetooth-" + row.modelData.address + "-detail"
            warn: row.modelData.warn
            clipped: !row.modelData.warn
        }
        ConfirmButton {
            objectName: "bluetooth-" + row.modelData.address + "-forget"
            visible: row.mine
            theme: page.theme
            label: "Forget"
            Accessible.name: (confirm ? "Confirm forgetting " : "Forget ") + row.modelData.name
            enabled: !row.modelData.busy
            onConfirmed: page.controller.bluetoothDo("forget", row.modelData.address)
        }
        PanelButton {
            objectName: "bluetooth-" + row.modelData.address + "-act"
            theme: page.theme
            text: row.modelData.action
            Accessible.name: row.modelData.action + " " + row.modelData.name
            enabled: !row.modelData.busy || row.modelData.action === "Cancel"
            onClicked: page.controller.bluetoothDo("act", row.modelData.address)
        }
    }

    SettingsSection {
        theme: page.theme
        PanelRow {
            theme: page.theme
            RowLabel { theme: page.theme; title: "Bluetooth"; detail: page.info.message; detailName: "bluetoothMessage" }
            PanelSwitch {
                objectName: "bluetoothSwitch"
                theme: page.theme
                checked: page.info.on
                enabled: page.info.canSwitch
                Accessible.name: "Bluetooth"
                // The switch shows what the adapter says, not the click.
                onClicked: { page.controller.bluetoothDo("power", checked); checked = Qt.binding(() => page.info.on); }
            }
        }
    }
    SettingsSection {
        objectName: "bluetoothYours"
        visible: page.info.on
        theme: page.theme
        title: "Your devices"
        PanelRow {
            visible: !page.info.yours.length
            theme: page.theme
            Label { text: "None yet. Look for devices below."; color: page.theme.dim; font.pixelSize: Style.text.body }
        }
        Repeater { model: page.info.yours; delegate: DeviceRow { mine: true } }
    }
    SettingsSection {
        objectName: "bluetoothNearby"
        visible: page.info.on
        theme: page.theme
        title: "Nearby"
        footer: "Put the device in pairing mode first."
        PanelRow {
            theme: page.theme
            RowLabel {
                theme: page.theme
                title: page.info.searching ? "Looking for devices…" : "Look for devices"
                detail: page.info.searching ? "Stops by itself after a minute" : ""
            }
            PanelButton {
                objectName: "bluetoothSearch"
                theme: page.theme
                text: page.info.searching ? "Stop" : "Look"
                primary: !page.info.searching
                Accessible.name: page.info.searching ? "Stop looking for devices" : "Look for Bluetooth devices"
                onClicked: page.controller.bluetoothDo("search", !page.info.searching)
            }
        }
        Repeater { model: page.info.nearby; delegate: DeviceRow {} }
    }
    SettingsSection {
        visible: page.info.canSwitch
        theme: page.theme
        PanelRow {
            theme: page.theme
            RowLabel { theme: page.theme; title: "Bluetooth manager"; detail: "For a device that asks for a code, and for file transfers" }
            PanelButton {
                objectName: "bluetoothManager"
                theme: page.theme
                text: "Open…"
                Accessible.name: "Open the Bluetooth manager"
                onClicked: page.controller.action("bluetoothManager")
            }
        }
    }
}
