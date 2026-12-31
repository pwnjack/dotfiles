// Display configuration shared by the backend (GJS), the Displays page (QML)
// and the tests (Node). Pure functions only: no I/O, no Hyprland calls.

// The tracked catch-all in hypr/config/hardware/monitor.lua, per output.
export const AUTOMATIC = { mode: "highres@highrr", position: "auto", scale: 1, transform: 0 }
export const STATE_HEADER = "-- Written by the Super+I settings panel (Displays): one hl.monitor() per output.\n" +
    "-- Loaded by hypr/config/hardware/monitor.lua after its host-neutral default.\n"
// Hyprland's auto-* keywords place a display relative to the whole layout, so
// no pixel offset is stored that would go stale when another mode changes.
export const positions = [
    { label: "Automatic", value: "auto" },
    { label: "Left of the others", value: "auto-left" },
    { label: "Right of the others", value: "auto-right" },
    { label: "Above the others", value: "auto-up" },
    { label: "Below the others", value: "auto-down" },
    { label: "Left of the others, centred", value: "auto-center-left" },
    { label: "Right of the others, centred", value: "auto-center-right" },
    { label: "Above the others, centred", value: "auto-center-up" },
    { label: "Below the others, centred", value: "auto-center-down" },
]
export const transforms = ["Normal", "90°", "180°", "270°", "Flipped", "Flipped 90°", "Flipped 180°", "Flipped 270°"]
    .map((label, value) => ({ label, value }))

const modePattern = /^(\d+)x(\d+)@(\d+(?:\.\d+)?)$/
export function modeChoices(monitor) {
    // An entry in a format this code does not know is skipped, never fatal:
    // one odd mode must not take the whole Displays page down.
    const modes = (monitor.availableModes || []).map(mode => mode.replace(/Hz$/, "").match(modePattern)).filter(Boolean)
    return [{ label: "Automatic", value: AUTOMATIC.mode }].concat(modes.map(([value, width, height, hertz]) =>
        ({ label: `${width} × ${height} · ${Math.round(Number(hertz))} Hz`, value })))
}
// highres@highrr picks the largest mode, so Automatic scales against that one.
export function modeSize(mode, monitor) {
    const match = mode.match(modePattern)
    if (match) return [Number(match[1]), Number(match[2])]
    const sizes = (monitor.availableModes || []).map(entry => entry.match(/^(\d+)x(\d+)/)).filter(Boolean)
        .map(([, width, height]) => [Number(width), Number(height)])
    return sizes.length ? sizes.reduce((best, size) => size[0] * size[1] > best[0] * best[1] ? size : best) : [monitor.width, monitor.height]
}
// Fractional scaling is expressed in 1/120 steps, and Hyprland needs a whole
// logical size, so only scales that divide both dimensions are offered.
export function scaleChoices(width, height) {
    const scales = []
    for (let step = 120; step <= 360; step++)
        if ((width * 120) % step === 0 && (height * 120) % step === 0)
            scales.push({ label: `${Math.round(step / 1.2)} %`, value: step / 120 })
    return scales
}

// Object.assign, concat and reduce: QML's engine has no object spread, flatMap or fromEntries.
// ── The arrangement map ───────────────────────────────────────────
// Every position is a keyword, so the map never invents coordinates: it runs
// Hyprland's own placement (arrange() in src/state/MonitorPositionController.cpp)
// on the keywords, and a drop picks the nearest layout that one changed keyword
// can make.

// The size a display takes on the desktop: scaled, and turned on its side by a quarter turn.
export function logicalSize(monitor, staged = {}) {
    const [width, height] = staged.mode === undefined ? [monitor.width, monitor.height] : modeSize(staged.mode, monitor)
    const scale = staged.scale ?? monitor.scale ?? 1
    const size = { w: Math.round(width / scale), h: Math.round(height / scale) }
    return (staged.transform ?? monitor.transform ?? 0) % 2 ? { w: size.h, h: size.w } : size
}
// items: [{name, w, h, position} or {name, w, h, x, y}] in Hyprland's order; explicit places come first.
export function arrange(items) {
    const layout = {}
    const bounds = () => Object.values(layout).reduce((box, m) => ({
        left: Math.min(box.left, m.x), top: Math.min(box.top, m.y),
        right: Math.max(box.right, m.x + m.w), bottom: Math.max(box.bottom, m.y + m.h) }), { left: 0, top: 0, right: 0, bottom: 0 })
    for (const { name, w, h, x, y, position } of items)
        if (position === undefined) layout[name] = { x, y, w, h }
    for (const { name, w, h, position } of items) {
        if (position === undefined) continue
        const box = bounds()
        const side = position.replace(/^auto-?(center-)?/, "") || "right"
        const centre = position.startsWith("auto-center-")
        const place = { x: 0, y: 0, w, h }
        if (side === "left") place.x = box.left - w
        if (side === "right") place.x = box.right
        if (side === "up") place.y = box.top - h
        if (side === "down") place.y = box.bottom
        if (centre && (side === "left" || side === "right")) place.y = box.top + Math.trunc((box.bottom - box.top - h) / 2)
        if (centre && (side === "up" || side === "down")) place.x = box.left + Math.trunc((box.right - box.left - w) / 2)
        layout[name] = place
    }
    return layout
}
const savedPosition = monitor => monitor.saved?.position ?? AUTOMATIC.position
function item(monitor, staged = {}) {
    const size = logicalSize(monitor, staged)
    // A line edited by hand may hold anything; where the display is now stands in for it.
    if (monitor.handEdited) return { name: monitor.name, w: size.w, h: size.h, x: monitor.x, y: monitor.y }
    return { name: monitor.name, w: size.w, h: size.h, position: staged.position ?? savedPosition(monitor) }
}
function orders(list) {
    if (list.length < 2) return [list]
    return list.reduce((all, first, index) =>
        all.concat(orders(list.filter((_, at) => at !== index)).map(rest => [first].concat(rest))), [])
}
// Hyprland places displays in the order they were connected, which hyprctl does not
// promise to list. The order that explains where the displays are now is the one used.
function placed(monitors) {
    const on = monitors.filter(monitor => !monitor.disabled)
    if (on.length > 4) return on
    return orders(on).find(order => {
        const layout = arrange(order.map(monitor => item(monitor)))
        return on.every(m => layout[m.name].x === m.x && layout[m.name].y === m.y)
    }) || on
}
const byName = (list, name, value) => list.reduce((all, one) => { all[name(one)] = value(one); return all }, {})
const keptOn = (monitor, staged) => !(staged[monitor.name]?.disabled)
// What the map draws: where the displays are, or where the staged edits would put them.
export function layoutOf(monitors, staged = {}) {
    if (Object.values(staged).some(edit => Object.keys(edit).length))
        return arrange(placed(monitors).filter(m => keptOn(m, staged)).map(m => item(m, staged[m.name])))
    return byName(monitors.filter(m => !m.disabled), m => m.name, m => Object.assign({ x: m.x, y: m.y }, logicalSize(m)))
}
// How far two layouts differ, wherever each has its origin: measured from the centre of the other displays.
function distance(one, two, name) {
    const centres = layout => {
        const points = Object.entries(layout).map(([key, m]) => ({ key, x: m.x + m.w / 2, y: m.y + m.h / 2 }))
        const others = points.filter(point => point.key !== name)
        const x = others.reduce((sum, p) => sum + p.x, 0) / others.length, y = others.reduce((sum, p) => sum + p.y, 0) / others.length
        return byName(points, p => p.key, p => [p.x - x, p.y - y])
    }
    const a = centres(one), b = centres(two), sizes = Object.values(one)
    // In screen widths and heights: a wide display then needs no longer drag sideways than up.
    const wide = sizes.reduce((sum, m) => sum + m.w, 0) / sizes.length, high = sizes.reduce((sum, m) => sum + m.h, 0) / sizes.length
    return Object.keys(a).reduce((sum, key) => sum + Math.hypot((a[key][0] - b[key][0]) / wide, (a[key][1] - b[key][1]) / high), 0)
}
// The layout nearest to `name` dropped at `at`: {output, position, layout}. The first display is
// placed before there is anything to be right of, so "first, on the right" is the other one on
// the left: `output` may be another display. Position edits already staged are replaced, since
// one output is applied at a time. output is "" when the nearest layout is the saved one.
export function dropTarget(monitors, staged, name, at) {
    const kept = withPosition(monitors, staged, "", "")
    const order = placed(monitors).filter(m => keptOn(m, staged))
    const layoutWith = (output, position) => arrange(order.map(m => item(m, m.name === output ? Object.assign({}, kept[m.name], { position }) : kept[m.name])))
    const wanted = layoutOf(monitors, staged)
    if (order.length < 2 || !wanted[name]) return null
    wanted[name] = Object.assign({}, wanted[name], at)
    let best = { output: "", position: "", layout: layoutWith("", "") }
    let least = distance(best.layout, wanted, name)
    for (const monitor of [...order].sort((a, b) => (b.name === name) - (a.name === name))) {
        if (monitor.handEdited) continue
        for (const { value } of positions) {
            const layout = layoutWith(monitor.name, value)
            const cost = distance(layout, wanted, name)
            if (cost < least - 0.001) { least = cost; best = { output: monitor.name, position: value, layout } }
        }
    }
    return best
}
// "right of", "left of", "above" or "below": where one display stands from another.
export function relation(a, b) {
    if (a.x >= b.x + b.w) return "right of"
    if (a.x + a.w <= b.x) return "left of"
    return a.y + a.h <= b.y ? "above" : "below"
}

// {output: {field: value}} edits, with at most one staged position: a drop replaces the last.
export function withPosition(monitors, staged, output, position) {
    const next = {}
    for (const name of Object.keys(staged)) {
        const edit = without(staged[name], "position")
        if (Object.keys(edit).length) next[name] = edit
    }
    const monitor = monitors.find(m => m.name === output)
    if (monitor && position !== savedPosition(monitor)) next[output] = Object.assign({}, next[output], { position })
    return next
}
export function without(object, key) {
    const rest = Object.assign({}, object)
    delete rest[key]
    return rest
}
// What is saved for a display, with its staged edits on top.
export function configOf(monitor, staged = {}) {
    const saved = monitor.saved || (monitor.disabled ? { disabled: true } : AUTOMATIC)
    return Object.assign({}, saved.disabled ? AUTOMATIC : saved, { disabled: !!saved.disabled }, staged)
}
export function applyRequest(monitor, staged) {
    const { mode, position, scale, transform, disabled } = configOf(monitor, staged)
    return disabled ? { op: "displayApply", output: monitor.name, disabled: true }
        : { op: "displayApply", output: monitor.name, mode, position, scale, transform }
}
export function boundsOf(places) {
    const x = Math.min(...places.map(p => p.x)), y = Math.min(...places.map(p => p.y))
    return { x, y, w: Math.max(...places.map(p => p.x + p.w)) - x, h: Math.max(...places.map(p => p.y + p.h)) - y }
}
// The scale that fits a layout into width x height, and the desktop point at its centre.
export function fitInto(layout, width, height) {
    const places = Object.values(layout)
    if (!places.length) return { x: 0, y: 0, scale: 0.05 }
    const box = boundsOf(places)
    // One small display would otherwise fill the map.
    return { x: box.x + box.w / 2, y: box.y + box.h / 2, scale: Math.max(0.001, Math.min(width / box.w, height / box.h, 0.09)) }
}
// Where `name` lands in `to`, seen from the displays as `from` draws them.
export function landing(from, to, name) {
    const other = Object.keys(from).find(key => key !== name && to[key])
    if (!other || !to[name]) return null
    return { w: to[name].w, h: to[name].h, x: to[name].x - to[other].x + from[other].x, y: to[name].y - to[other].y + from[other].y }
}

const quoted = text => {
    if (typeof text !== "string" || !/^[\w.@:+-]+$/.test(text)) throw new Error("Invalid display value")
    return `"${text}"`
}
export function monitorLine(output, config) {
    if (config.disabled) return `hl.monitor({ output = ${quoted(output)}, disabled = true })`
    if (!Number.isFinite(config.scale) || !Number.isInteger(config.transform)) throw new Error("Invalid display value")
    return `hl.monitor({ output = ${quoted(output)}, mode = ${quoted(config.mode)}, position = ${quoted(config.position)}, scale = ${config.scale}, transform = ${config.transform} })`
}

const linePattern = /^hl\.monitor\(\{ output = "([\w.@:+-]+)", (?:disabled = true|mode = "([\w.@:+-]+)", position = "([\w-]+)", scale = (\d+(?:\.\d+)?), transform = ([0-7])) \}\)$/
// Lines in any other shape were edited by hand; the panel leaves those outputs alone.
export function parseStateFile(text) {
    const outputs = {}
    const handEdited = new Set()
    for (const line of text.split("\n")) {
        if (!line.trim() || line.startsWith("--")) continue
        const match = line.match(linePattern)
        // A second line for one output is not something the panel writes either.
        if (match && !Object.hasOwn(outputs, match[1])) {
            outputs[match[1]] = match[2] === undefined ? { disabled: true }
                : { mode: match[2], position: match[3], scale: Number(match[4]), transform: Number(match[5]) }
            continue
        }
        if (match) { delete outputs[match[1]]; handEdited.add(match[1]); continue }
        const named = line.match(/output\s*=\s*"([^"]+)"/)
        handEdited.add(named ? named[1] : "*")
    }
    return { outputs, handEdited }
}
const escaped = text => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
// Replace, add or (line = null) remove one output's line, keeping every other byte.
export function stateFileWith(text, output, line) {
    const base = text || STATE_HEADER
    const own = new RegExp(`^hl\\.monitor\\(\\{ output = "${escaped(output)}", .*\\n?`, "m")
    if (own.test(base)) return base.replace(own, () => line ? line + "\n" : "")
    if (!line) return base
    // A hand-edited file may lack its final newline; never glue onto its last line.
    return (base.endsWith("\n") ? base : base + "\n") + line + "\n"
}
