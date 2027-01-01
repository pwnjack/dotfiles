// What a notification says, how long it stays and how the list is grouped. No
// QML here: node tests it directly.

export const MOST = 4          // popups at once; the older ones wait in the list
export const KEPT = 100        // notifications in the list

const ENTITIES = { lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " ", amp: "&" }

// Apps send Pango markup whether or not the server asks for it. Everything here
// is drawn as plain text, so the tags go and the entities become characters.
export function plain(text) {
    return String(text ?? "")
        .replace(/<br\s*\/?>|<\/p>/gi, "\n")
        .replace(/<\/?(?:b|i|u|s|a|p|tt|big|small|sub|sup|strong|em|span|font|img)(?:\s[^<>]*)?\/?>/gi, "")
        .replace(/&(?:#(\d{1,7})|#x([0-9a-f]{1,6})|(lt|gt|quot|apos|nbsp|amp));/gi, (whole, dec, hex, name) => {
            if (name) return ENTITIES[name.toLowerCase()]
            const code = dec ? parseInt(dec, 10) : parseInt(hex, 16)
            return code > 0 && code <= 0x10ffff && !(code >= 0xd800 && code < 0xe000) ? String.fromCodePoint(code) : whole
        })
        .replace(/\n{2,}/g, "\n").trim()
}

const within = (value, least, most, fallback) => typeof value === "number" && isFinite(value) ? Math.max(least, Math.min(most, value)) : fallback

// swaync/config.json, which both notification centres follow, so the Settings
// page means the same with either.
export function settings(text) {
    let raw = {}
    try { raw = JSON.parse(text) || {} } catch (_) { /* the defaults */ }
    const fade = within(raw["transition-time"], 0, 1000, 100)
    return {
        x: ["left", "center", "right"].includes(raw.positionX) ? raw.positionX : "right",
        y: raw.positionY === "bottom" ? "bottom" : "top",
        normal: within(raw.timeout, 0, 3600, 5),
        low: within(raw["timeout-low"], 0, 3600, 3),
        critical: within(raw["timeout-critical"], 0, 3600, 0),
        fade,
        arrive: fade * 3,       // a popup also slides: 300 ms, as everything here, with the shipped 100
        // SwayNC counts its own margins in.
        width: within(raw["notification-window-width"], 200, 1000, 400) - 28,
        list: within(raw["control-center-width"], 200, 1000, 358),
    }
}

// Seconds on screen, 0 for "until closed". `asked` is the app's own wish in
// seconds: negative leaves it to us, 0 means it must not go by itself.
export function staysFor(level, asked, set) {
    if (level === "critical") return set.critical
    if (asked === 0) return 0
    if (asked > 0) return Math.min(asked, 3600)
    return level === "low" ? set.low : set.normal
}

// Glyphs (Material Design in the symbols font) for what this desktop's own
// scripts send, by the icon name they pass. Anything else shows the app's icon.
const GLYPHS = [
    [/^battery/, 0xf10cd], [/^(color-select|preferences-desktop-wallpaper)/, 0xf03d8], [/^edit-copy/, 0xf018f],
    [/^video-x-generic/, 0xf0567], [/^(image-x-generic|camera|applets-screenshooter)/, 0xf02e9],
    [/^(dialog-error|dialog-warning)/, 0xf0028], [/^(weather-clear-night|night-light)/, 0xf0594],
    [/^(weather-clear|daytime)/, 0xf0599], [/^(x-office-calendar|calendar)/, 0xf00ed], [/^(software-update|system-software)/, 0xf06b0],
]
export const BELL = 0xf009a, BELL_OFF = 0xf009b
export function glyph(icon) {
    for (const [name, code] of GLYPHS) if (name.test(icon || "")) return code
    return 0
}

// Only what is already on this machine: a notification must not make us fetch.
export function local(source) {
    const text = String(source || "")
    if (/^(image|file):\/\//.test(text)) return text
    return text.startsWith("/") ? "file://" + text.split("/").map(encodeURIComponent).join("/") : ""
}

// What an app names as its picture is often an icon's name, and Quickshell hands
// that over as image://icon/<name>. notify-send -i does it, with a path too.
// { icon, picture }, either of them "".
export function looks(image, appIcon) {
    const given = String(image || "")
    const named = given.startsWith("image://icon/") ? decodeURIComponent(given.slice(13).split("?")[0]) : ""
    const names = [named, String(appIcon || "")]
    return {
        icon: names.find(name => name && !/[/:]/.test(name)) || "",
        picture: (named ? "" : local(given)) || names.map(local).find(Boolean) || "",
    }
}

// A file somebody took or made is worth seeing; an avatar or an icon is not.
export function wide(width, height) { return width >= 160 && height > 0 && width / height >= 1.25 && width / height <= 4 }

// "default" is a click on the notification itself, not a button.
export function buttons(actions) {
    return (actions || []).filter(a => a && a.identifier !== "default" && String(a.text || "").trim() !== "")
        .slice(0, 3).map(a => ({ id: a.identifier, text: plain(a.text) }))
}

// The `value` hint, 0 to 1, or -1 without one.
export function progress(hints) {
    const value = hints ? Number(hints.value) : NaN
    return hints && hints.value !== undefined && isFinite(value) ? Math.max(0, Math.min(1, value / 100)) : -1
}

export function age(at, now) {
    const minutes = Math.floor(Math.max(0, now - at) / 60000)
    if (minutes < 1) return "now"
    if (minutes < 60) return minutes + " min"
    const hours = Math.floor(minutes / 60)
    return hours < 24 ? hours + " h" : Math.floor(hours / 24) + " d"
}

// Newest first, one group per app, in the order of each app's newest.
export function groups(entries) {
    const found = []
    for (const entry of entries) {
        const group = found.find(g => g.app === entry.app)
        if (group) group.entries.push(entry); else found.push({ app: entry.app, entries: [entry] })
    }
    return found
}

// What the list draws, top to bottom, and so what the arrow keys walk.
export function rows(found, open) {
    // Not flatMap: QML's engine throws on it.
    return found.reduce((all, g) => all.concat(g.app === open ? g.entries : g.entries.slice(0, 1)), [])
}

// One line for Waybar's module, in the shape swaync-client gives it.
export function bar(count, quiet) {
    const kind = (quiet ? "dnd-" : "") + (count ? "notification" : "none")
    const words = count ? count + (count === 1 ? " notification" : " notifications") : "No notifications"
    return JSON.stringify({ text: String(count), alt: kind, class: kind, tooltip: words + (quiet ? ", do not disturb" : "") }) + "\n"
}

// ---- the password prompt

// The line under the field. First match wins.
export function hint(state) {
    if (state.busy) return { text: "Checking", bad: false }
    if (state.said && (state.saidBad || !state.refused)) return { text: plain(state.said), bad: !!state.saidBad }
    if (state.refused) return { text: "Wrong password. Try again.", bad: true }
    return { text: state.capsOn ? "Caps Lock is on" : "", bad: false }
}
// PAM's own words ("Password: ") as a placeholder.
export function asks(prompt) { return plain(prompt).replace(/\s*:\s*$/, "") || "Password" }
