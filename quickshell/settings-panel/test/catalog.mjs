import assert from 'node:assert/strict'
import fs from 'node:fs'
import * as pages from '../pages.mjs'

const catalog = JSON.parse(fs.readFileSync(new URL('../catalog.json', import.meta.url)))
assert.deepEqual(pages.validateCatalog(catalog), [])
// Appearance leads: it is the page the panel opens on, so the panel opens at the top of the list.
assert.deepEqual(catalog.categories.map(c => c.id), ['appearance', 'bar', 'windows', 'animations', 'notifications',
    'network', 'bluetooth', 'devices', 'monitors', 'sound', 'power', 'input', 'accessibility', 'region', 'calendar', 'startup', 'apps', 'about'])
// Row ids are API: requests, live tags and saved overrides name them. A re-home never renames one.
assert.deepEqual(catalog.rows.map(row => row.id).sort(), ["a11y.text-scale", "a11y.zoom", "anim.border", "anim.fade",
    "anim.master", "anim.windows", "anim.windowsIn", "anim.windowsMove", "anim.windowsOut", "anim.workspaces",
    "appearance.blur", "appearance.blur-passes", "appearance.blur-size", "appearance.border", "appearance.color-scheme",
    "appearance.cursor-size", "appearance.cursor-theme", "appearance.desktop-clock", "appearance.desktop-clock-font", "appearance.font", "appearance.font-gtk", "appearance.gaps-in",
    "appearance.gaps-out", "appearance.gtk-theme", "appearance.icon-theme", "appearance.kvantum",
    "appearance.opacity-active", "appearance.opacity-inactive", "appearance.panel-background", "appearance.rounding", "appearance.shadows",
    "appearance.theme-contrast", "appearance.theme-prefer", "appearance.theme-scheme", "appearance.wallpaper-folder",
    "apps.aurhelper", "apps.browser", "apps.codeeditor", "apps.editor", "apps.filemanager", "apps.launcher",
    "apps.terminal", "bar.agenda", "bar.border", "bar.clock-seconds", "bar.cpu", "bar.disk", "bar.gpu", "bar.memory", "bar.network",
    "bar.opacity", "bar.output", "bar.position", "bar.style", "bar.updates", "bar.workspaces",
    "calendar.alert", "calendar.declined", "calendar.default", "calendar.duration", "input.accel-profile",
    "input.dwt", "input.follow-mouse", "input.hide-cursor", "input.kb-layout", "input.kb-options", "input.kb-variant",
    "input.left-handed", "input.natural-scroll", "input.no-warps", "input.numlock", "input.repeat-delay",
    "input.repeat-rate", "input.scroll-factor", "input.sensitivity", "input.tap-to-click", "mime.archives", "mime.audio",
    "mime.email", "mime.folders", "mime.images", "mime.pdf", "mime.text", "mime.video", "mime.web", "monitors.vrr",
    "network.wifi", "notif.cc-width", "notif.pos-x", "notif.pos-y", "notif.quickshell", "notif.timeout", "notif.timeout-low",
    "notif.transition", "notif.width", "power.dpms", "power.dpms-key", "power.dpms-mouse", "power.lock",
    "power.nightlight-end", "power.nightlight-start", "power.nightlight-temp", "power.profile", "power.quickshell-lock", "power.suspend",
    "region.clock", "region.formats", "region.language", "region.ntp", "region.timezone",
    "sound.input-port", "sound.output-port", "sound.output-profile",
    "startup.autologin", "startup.protonvpn", "startup.randomwallpaper", "win.dim-inactive", "win.dim-strength",
    "win.focus-on-activate", "win.layout", "win.overview-live", "win.preserve-split", "win.resize-border", "win.smart-split", "win.tearing",
    "win.xwayland"])
// Hyprland animation speeds are durations: their sliders are mirrored so right means faster.
for (const row of catalog.rows.filter(row => row.category === 'animations' && row.kind === 'slider')) {
    assert.equal(row.invert, true, row.id)
    assert.deepEqual(row.ends, ['Slow', 'Fast'], row.id)
    assert.equal(row.dependsOn, 'anim.master', row.id)
}
console.log('ok: catalog structure')

// A default written in the catalogue is the one the repo ships, or Reset puts back something else.
const tracked = path => fs.readFileSync(new URL('../../../' + path, import.meta.url), 'utf8')
const hyprVar = (text, name) => text.match(new RegExp(`^\\$${name}\\s*=\\s*(\\S+)`, 'm'))[1]
const minutes = clock => { const [h, m] = clock.split(':').map(Number); return h * 60 + m }
const gtkIni = key => tracked('defaults/gtk-3.0/settings.ini').match(new RegExp(`^${key}=(.*)$`, 'm'))[1]
const idle = tracked('hypr/hypridle.conf'), sunset = tracked('defaults/hypr/hyprsunset.conf'), swaync = JSON.parse(tracked('defaults/swaync/config.json'))
const shipped = {
    'power.lock': Number(hyprVar(idle, 'lock_timeout')), 'power.dpms': Number(hyprVar(idle, 'dpms_timeout')),
    'power.nightlight-start': minutes(hyprVar(sunset, 'night_time')), 'power.nightlight-end': minutes(hyprVar(sunset, 'day_time')),
    'power.nightlight-temp': Number(hyprVar(sunset, 'night_temp')),
    'appearance.gtk-theme': gtkIni('gtk-theme-name'), 'appearance.icon-theme': gtkIni('gtk-icon-theme-name'),
    'appearance.cursor-size': Number(gtkIni('gtk-cursor-theme-size')),
    'appearance.color-scheme': gtkIni('gtk-application-prefer-dark-theme') === 'true' ? 'prefer-dark' : 'default',
    ...Object.fromEntries(catalog.rows.filter(row => row.source === 'swaync').map(row => [row.id, swaync[row.key]])),
}
for (const [id, value] of Object.entries(shipped)) assert.equal(catalog.rows.find(row => row.id === id).default, value, `${id}: the catalogue's default is the shipped one`)
for (const row of catalog.rows.filter(row => row.source === 'option')) {
    const file = new URL(`../../../defaults/options/${row.key}`, import.meta.url)
    if (!fs.existsSync(file)) continue
    const text = fs.readFileSync(file, 'utf8').trim()
    if (row.default !== undefined) assert.equal(row.kind === 'toggle' ? text === 'enabled' : row.kind === 'slider' ? Number(text) : text, row.default, `${row.id}: the catalogue's default is the shipped one`)
    if (row.items) assert.ok(row.items.some(item => item.value === text), `${row.id}: the shipped ${text} is one of its choices`)
}
// A list of useful times offers the shipped one.
for (const row of catalog.rows.filter(row => row.stops && shipped[row.id] !== undefined)) assert.ok(row.stops.includes(shipped[row.id]), row.id)
console.log('ok: catalogue defaults are the shipped ones')
