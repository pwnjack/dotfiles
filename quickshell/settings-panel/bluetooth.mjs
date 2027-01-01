// What the Bluetooth page shows, from plain copies of Quickshell's Bluetooth
// objects (BluetoothLink.qml). No QML and no I/O, so Node tests it.

// BlueZ names a device's kind in its freedesktop icon name.
const GLYPHS = [["headset", 0xF02CB], ["headphone", 0xF02CB], ["audio", 0xF04C3], ["mouse", 0xF037D],
    ["keyboard", 0xF030C], ["gaming", 0xF0297], ["phone", 0xF011C], ["computer", 0xF0322], ["printer", 0xF042A]]
const OTHER = 0xF00AF   // md-bluetooth

export function glyph(icon) {
    const found = GLYPHS.find(([word]) => String(icon || "").includes(word))
    return found ? found[1] : OTHER
}

// A device that sends no name is listed by BlueZ under its address, with dashes.
// Nobody can tell which one it is, so a nearby one stays out of the list.
export function named(device) {
    const plain = text => String(text || "").toUpperCase().replace(/[^0-9A-F]/g, "")
    return !!device.name && (plain(device.name) !== plain(device.address) || /[G-Z]/i.test(device.name))
}

function detail(device, failed) {
    if (device.pairing) return "Pairing…"
    if (device.connecting) return "Connecting…"
    if (device.disconnecting) return "Disconnecting…"
    if (failed === "pair") return "Could not pair. Put it in pairing mode and try again, or use the manager if it asks for a code."
    if (failed === "connect") return "Could not connect. Is it on and nearby?"
    if (device.connected) return device.battery === null ? "Connected" : "Connected · " + Math.round(device.battery * 100) + " %"
    return device.paired ? "Not connected" : ""
}

// `state` is { ready, adapter: null | { enabled, blocked, changing, searching }, devices, failures },
// failures being address -> "pair" | "connect".
export function view(state) {
    const adapter = state && state.adapter
    const out = { message: "", on: false, canSwitch: false, searching: false, yours: [], nearby: [] }
    if (!state || (!adapter && !state.ready)) return Object.assign(out, { message: "Looking for Bluetooth…" })
    if (!adapter) return Object.assign(out, { message: "No Bluetooth adapter found." })
    if (adapter.blocked) return Object.assign(out, { message: "Bluetooth is switched off in hardware or by airplane mode." })
    Object.assign(out, { on: adapter.enabled, canSwitch: !adapter.changing, searching: adapter.enabled && adapter.searching })
    if (!adapter.enabled) return out
    const row = device => ({ address: device.address, name: device.name || device.address, glyph: glyph(device.icon),
        detail: detail(device, state.failures[device.address]), warn: !!state.failures[device.address] && !device.pairing && !device.connecting,
        busy: device.pairing || device.connecting || device.disconnecting, connected: device.connected,
        action: !device.paired ? (device.pairing ? "Cancel" : "Pair") : device.connected ? "Disconnect" : "Connect" })
    const order = (a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name) || a.address.localeCompare(b.address)
    out.yours = state.devices.filter(device => device.paired).map(row).sort(order)
    out.nearby = state.devices.filter(device => !device.paired && named(device)).map(row).sort(order)
    return out
}

// Whether an attempt ended, and how: "" while it runs, "done" or "failed" after.
// `seen` says that it was once running, since a request takes a moment to start.
export function outcome(attempt, device) {
    if (!device) return "failed"
    if (attempt.kind === "pair" ? device.paired : device.connected) return "done"
    const running = attempt.kind === "pair" ? device.pairing : device.connecting
    if (running) return ""
    return attempt.seen ? "failed" : ""
}
