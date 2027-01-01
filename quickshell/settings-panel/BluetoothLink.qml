import QtQuick
import Quickshell.Bluetooth
import "bluetooth.mjs" as Model

// The Bluetooth page's only contact with BlueZ, through Quickshell's service.
// shell.qml loads it while the page is on screen; leaving the page ends a search
// for devices, which takes radio time from a headset.
QtObject {
    id: link
    readonly property var adapter: Bluetooth.defaultAdapter
    property bool ready: false
    // address -> "pair" | "connect", until the next attempt.
    property var failures: ({})
    property var attempt: null
    readonly property var state: ({
        ready: ready,
        adapter: adapter ? { enabled: adapter.enabled, blocked: adapter.state === BluetoothAdapterState.Blocked,
            changing: adapter.state === BluetoothAdapterState.Enabling || adapter.state === BluetoothAdapterState.Disabling,
            searching: adapter.discovering } : null,
        devices: adapter ? adapter.devices.values.map(plain) : [],
        failures: failures
    })
    onStateChanged: Qt.callLater(settle)

    function plain(device) {
        return { address: device.address, name: device.name, icon: device.icon, paired: device.paired, pairing: device.pairing,
            connected: device.connected, connecting: device.state === BluetoothDeviceState.Connecting,
            disconnecting: device.state === BluetoothDeviceState.Disconnecting,
            battery: device.batteryAvailable ? device.battery : null };
    }
    function find(address) { return adapter ? adapter.devices.values.find(device => device.address === address) || null : null; }
    function fail(address, kind) {
        const next = Object.assign({}, failures);
        if (kind) next[address] = kind; else delete next[address];
        failures = next;
    }
    function begin(device, kind) {
        fail(device.address, "");
        attempt = { address: device.address, kind: kind, seen: false };
        giveUp.restart();
        if (kind === "pair") device.pair(); else device.connect();
    }
    function settle() {
        if (!attempt) return;
        const device = find(attempt.address);
        const ended = Model.outcome(attempt, device ? plain(device) : null);
        if (!ended) {
            if (device.pairing || device.state === BluetoothDeviceState.Connecting) attempt.seen = true;
            return;
        }
        const was = attempt;
        attempt = null;
        giveUp.stop();
        if (ended === "failed") { fail(was.address, was.kind); return; }
        if (was.kind !== "pair") return;
        // A trusted device may connect by itself from now on, as after any pairing.
        device.trusted = true;
        if (!device.connected) begin(device, "connect");
    }

    function setOn(on) { if (adapter) adapter.enabled = on; }
    function search(on) {
        if (!adapter || !adapter.enabled) return;
        adapter.discovering = on;
        if (on) enough.restart(); else enough.stop();
    }
    function act(address) {
        const device = find(address);
        if (!device) return;
        if (device.pairing) { attempt = null; giveUp.stop(); device.cancelPair(); }
        else if (!device.paired) begin(device, "pair");
        else if (device.connected) device.disconnect();
        else begin(device, "connect");
    }
    function forget(address) { const device = find(address); if (device) device.forget(); }

    property Timer settling: Timer { interval: 1500; running: true; onTriggered: link.ready = true }
    property Timer enough: Timer { interval: 60000; onTriggered: link.search(false) }
    // BlueZ gives up by itself well before this; a request it never started has no other end.
    property Timer giveUp: Timer {
        interval: 45000
        onTriggered: if (link.attempt) { const was = link.attempt; link.attempt = null; link.fail(was.address, was.kind); }
    }
    Component.onDestruction: if (adapter && adapter.discovering && enough.running) adapter.discovering = false
}
