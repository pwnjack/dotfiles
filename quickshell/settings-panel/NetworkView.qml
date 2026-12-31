pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "network.mjs" as Network
import "style/style.mjs" as Style

// Wi-Fi, wired and VPN in one view. Every write goes through controller.submit,
// so the queue, the stdin path and the post-write refresh are the ones every row uses.
ColumnLayout {
    id: page
    required property var controller
    required property var theme
    readonly property var model: controller.network
    readonly property var radio: controller.values["network.wifi"] || ({})
    property string expanded: ""
    // Kept off the delegates: a live read replaces controller.network with fresh
    // arrays on every poll, which recreates delegates and would otherwise wipe
    // whatever the user had half-typed into the password field.
    property string pskText: ""
    property bool pskFocused: false
    // The network whose Forget was pressed once. Kept here for the same reason.
    property string forgetting: ""
    Timer { interval: 5000; running: !!page.forgetting; onTriggered: page.forgetting = "" }
    readonly property string radioLine: {
        if (page.radio.error) return page.radio.error;
        const wifi = page.model?.wifi;
        if (!wifi || !wifi.available) return "No Wi-Fi adapter found";
        if (!wifi.enabled) return "Off";
        const current = wifi.networks.find(n => n.active) || wifi.networks.find(n => n.activating);
        return !current ? "Not connected" : (current.active ? "Connected to " : "Connecting to ") + current.ssid;
    }
    function wiredLine(d) {
        if (!d.carrier) return d.iface + " · Cable unplugged";
        const speed = !d.speed ? "" : d.speed >= 1000 ? d.speed / 1000 + " Gb/s" : d.speed + " Mb/s";
        return [d.iface, speed, d.ip4 || "No address"].filter(Boolean).join(" · ");
    }
    spacing: 22
    // Nerd Font glyphs by code point: pasted private-use characters vanish. Index = bars (1-4).
    readonly property var bars: ["", String.fromCodePoint(0xF091F), String.fromCodePoint(0xF0922), String.fromCodePoint(0xF0925), String.fromCodePoint(0xF0928)]
    readonly property string lock: String.fromCodePoint(0xF033E)

    onExpandedChanged: {
        pskText = "";
        pskFocused = false;
        // Pauses live reads to the Wi-Fi list while a password is being typed, so
        // the list does not jump under the user's hands (shell.qml honours this).
        controller.interacting = expanded ? "network.psk" : "";
    }
    onVisibleChanged: if (!visible) expanded = ""

    Label { objectName: "networkDown"; visible: !!page.model && !page.model.running; text: "NetworkManager is not running."; color: page.theme.warn; font.pixelSize: Style.text.body }
    Label { visible: !page.model; text: "Reading connections…"; color: page.theme.dim; font.pixelSize: Style.text.body }

    SettingsSection {
        visible: !!page.model?.running
        theme: page.theme
        title: "Wi-Fi"
        PanelRow {
            theme: page.theme
            RowLabel { theme: page.theme; title: "Wi-Fi"; detail: page.radioLine; detailName: "wifiState"; warn: !!page.radio.error }
            PanelButton { objectName: "networkEditor"; theme: page.theme; text: "Advanced…"; onClicked: page.controller.action("networkEditor") }
            PanelSwitch {
                id: radioSwitch
                theme: page.theme
                objectName: "wifiRadio"
                visible: page.radio.value !== undefined && !!page.model?.wifi?.available
                checked: page.radio.value === true
                enabled: !page.controller.busy
                dimmed: false
                Accessible.name: "Wi-Fi"
                onToggled: page.controller.change("network.wifi", checked)
            }
        }
        Repeater {
            model: page.model?.running && page.model.wifi.enabled ? page.model.wifi.networks : []
            delegate: Item {
                id: entry
                required property var modelData
                readonly property bool secured: modelData.security === "psk" || modelData.security === "sae"
                readonly property bool askPassword: page.expanded === modelData.ssid
                readonly property string statusText: modelData.active ? "Connected" : modelData.activating ? "Connecting…" : modelData.known ? "Saved" : ""
                readonly property string accessibleName: [modelData.ssid, modelData.bars + " of 4 bars",
                    (modelData.security === "open" || modelData.security === "owe") ? "open" : "secured"].concat(statusText ? [statusText] : []).join(", ")
                function activate() {
                    if (page.controller.busy || entry.modelData.activating) return;
                    if (entry.modelData.security === "unsupported" && !entry.modelData.known) return;
                    if (entry.modelData.active) return;
                    if (entry.modelData.known || !entry.secured) {
                        page.expanded = "";
                        page.controller.submit({op: "wifiConnect", ssid: entry.modelData.ssid});
                    } else page.expanded = entry.askPassword ? "" : entry.modelData.ssid;
                }
                objectName: "wifi-" + modelData.ssid
                Layout.fillWidth: true
                implicitHeight: Math.max(46, entryColumn.implicitHeight + 18)
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: entry.accessibleName
                Keys.onReturnPressed: entry.activate()
                Keys.onEnterPressed: entry.activate()
                Keys.onSpacePressed: entry.activate()
                Accessible.onPressAction: if (enabled) entry.activate()
                // Every network follows the Wi-Fi switch row, so each has a hairline.
                Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 14; height: 1; color: page.theme.line }
                Rectangle {
                    anchors.fill: parent; anchors.margins: 3
                    radius: Style.radius.control
                    color: rowArea.containsMouse && rowArea.enabled ? page.theme.tone(0.05) : "transparent"
                    border.width: entry.activeFocus ? 2 : 0
                    border.color: page.theme.accent
                }
                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !page.controller.busy && !entry.modelData.activating && (entry.modelData.security !== "unsupported" || entry.modelData.known)
                    onClicked: entry.activate()
                }
                ColumnLayout {
                    id: entryColumn
                    anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 14; anchors.rightMargin: 14
                    spacing: 8
                    RowLayout {
                        spacing: 10
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        Label { text: page.bars[entry.modelData.bars]; font.family: page.theme.iconFont; color: entry.modelData.active ? page.theme.accent : page.theme.foreground; font.pixelSize: Style.icon.row; Layout.preferredWidth: 20; horizontalAlignment: Text.AlignHCenter }
                        Label { text: entry.modelData.ssid; textFormat: Text.PlainText; color: page.theme.foreground; font.pixelSize: Style.text.body; font.weight: entry.modelData.active ? Font.DemiBold : Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true; Layout.maximumWidth: implicitWidth + 1 }
                        Label { visible: entry.modelData.security !== "open" && entry.modelData.security !== "owe"; text: page.lock; font.family: page.theme.iconFont; font.pixelSize: Style.icon.small; color: page.theme.dim }
                        Item { Layout.fillWidth: true }
                        // What a click does, shown while the pointer is on a network that takes one.
                        Label { visible: !entry.statusText && rowArea.containsMouse && rowArea.enabled && !entry.askPassword; text: "Connect"; color: page.theme.accent; font.pixelSize: Style.text.small }
                        Label { visible: !!entry.statusText; text: entry.statusText; color: page.theme.dim; font.pixelSize: Style.text.small }
                        Loader {
                            active: entry.modelData.known
                            visible: active
                            sourceComponent: PanelButton {
                                objectName: "forget-" + entry.modelData.ssid
                                readonly property bool asked: page.forgetting === entry.modelData.ssid
                                theme: page.theme
                                text: asked ? "Confirm" : "Forget"
                                danger: asked
                                primary: asked
                                dimmed: false
                                Accessible.name: (asked ? "Confirm forgetting " : "Forget ") + entry.modelData.ssid
                                enabled: !page.controller.busy
                                onClicked: {
                                    // The password goes with it, so the first press only asks.
                                    if (!asked) { page.forgetting = entry.modelData.ssid; return; }
                                    page.forgetting = "";
                                    page.controller.submit({op: "wifiForget", ssid: entry.modelData.ssid});
                                }
                            }
                        }
                        Loader {
                            // A known enterprise/WEP profile activates like any saved network;
                            // Advanced… is only for one we cannot offer to connect at all.
                            active: entry.modelData.security === "unsupported" && !entry.modelData.known
                            visible: active
                            sourceComponent: PanelButton {
                                objectName: "advanced-" + entry.modelData.ssid
                                theme: page.theme; text: "Advanced…"
                                Accessible.name: "Advanced settings for " + entry.modelData.ssid
                                onClicked: page.controller.action("networkEditor")
                            }
                        }
                    }
                    Item {
                        visible: entry.askPassword
                        Layout.fillWidth: true
                        Layout.bottomMargin: 5
                        implicitWidth: pskRow.implicitWidth
                        implicitHeight: pskRow.implicitHeight
                        // Swallows clicks inside the password row (including a disabled Connect
                        // button, which is transparent to input) so they cannot fall through to
                        // the entry's own MouseArea and collapse the row out from under the user.
                        // A sibling of the RowLayout, not its child: anchors inside a layout are undefined.
                        MouseArea { objectName: "pskShield-" + entry.modelData.ssid; anchors.fill: parent; onClicked: {} } // a11y: not a control
                        RowLayout {
                            id: pskRow
                            anchors.left: parent.left; anchors.right: parent.right
                            PanelField {
                                id: psk
                                theme: page.theme
                                objectName: "psk-" + entry.modelData.ssid
                                Layout.fillWidth: true
                                echoMode: TextInput.Password
                                placeholderText: "Password"
                                text: page.pskText
                                Accessible.name: "Password for " + entry.modelData.ssid
                                onTextEdited: page.pskText = text
                                onActiveFocusChanged: page.pskFocused = activeFocus
                                Component.onCompleted: if (page.pskFocused) forceActiveFocus()
                                onAccepted: { if (connectButton.enabled) connectButton.clicked(); }
                            }
                            PanelButton {
                                id: connectButton
                                objectName: "connect-" + entry.modelData.ssid
                                theme: page.theme; primary: true; text: "Connect"
                                Accessible.name: "Connect " + entry.modelData.ssid
                                enabled: !Network.passwordProblem(entry.modelData.security, page.pskText) && !page.controller.busy
                                onClicked: {
                                    page.controller.submit({op: "wifiConnect", ssid: entry.modelData.ssid, psk: page.pskText});
                                    page.pskText = "";
                                    page.expanded = "";
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    SettingsSection {
        visible: !!page.model?.running && page.model.wired.length > 0
        theme: page.theme
        title: "Wired"
        Repeater {
            model: page.model?.running ? page.model.wired : []
            delegate: PanelRow {
                id: wired
                required property var modelData
                required property int index
                theme: page.theme
                divider: index > 0
                RowLabel { theme: page.theme; title: "Ethernet"; detail: page.wiredLine(wired.modelData); detailName: "wired-" + wired.modelData.iface; clipped: true }
                Label { visible: !!wired.modelData.carrier; text: "Connected"; color: page.theme.dim; font.pixelSize: Style.text.small }
            }
        }
    }

    SettingsSection {
        visible: !!page.model?.running && (page.model.vpn.length > 0 || !!page.model.proton)
        theme: page.theme
        title: "VPN"
        PanelRow {
            visible: !!page.model?.proton
            theme: page.theme
            RowLabel { theme: page.theme; title: "Proton VPN"; detail: page.model?.proton?.active ? "Connected, managed in its own app" : "Managed in its own app" }
            PanelButton { objectName: "protonApp"; theme: page.theme; text: "Open Proton VPN"; onClicked: page.controller.action("protonApp") }
        }
        Repeater {
            model: page.model?.running ? page.model.vpn : []
            delegate: PanelRow {
                id: vpnRow
                required property var modelData
                required property int index
                theme: page.theme
                divider: index > 0 || !!page.model?.proton
                RowLabel {
                    theme: page.theme
                    title: vpnRow.modelData.name
                    detail: vpnRow.modelData.state === "activated" ? "Connected" + (vpnRow.modelData.iface ? " on " + vpnRow.modelData.iface : "")
                        : vpnRow.modelData.state === "activating" ? "Connecting…" : "Off"
                    clipped: true
                }
                Loader {
                    active: vpnRow.modelData.control === "switch"
                    visible: active
                    sourceComponent: PanelSwitch {
                        theme: page.theme
                        objectName: "vpn-" + vpnRow.modelData.uuid
                        checked: vpnRow.modelData.state !== "off"
                        enabled: !page.controller.busy
                        dimmed: false
                        Accessible.name: vpnRow.modelData.name
                        onToggled: page.controller.submit({op: "vpn", uuid: vpnRow.modelData.uuid, active: checked})
                    }
                }
            }
        }
    }
}
