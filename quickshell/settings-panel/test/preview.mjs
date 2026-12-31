import assert from 'node:assert/strict'
import fs from 'node:fs'
import * as preview from '../preview.mjs'

const catalog = JSON.parse(fs.readFileSync(new URL('../catalog.json', import.meta.url)))
const source = fs.readFileSync(new URL('../preview.mjs', import.meta.url), 'utf8')
for (const [, id] of source.matchAll(/v\["([\w.-]+)"\]/g)) assert.ok(catalog.rows.some(row => row.id === id), `${id} is a setting`)
console.log('ok: the preview reads settings that exist')

const inside = (r, w, h) => r.x >= 0 && r.y >= 0 && r.x + r.w <= w + 0.01 && r.y + r.h <= h + 0.01 && r.w > 0 && r.h > 0
for (const layout of ['dwindle', 'master']) for (const position of ['top', 'bottom']) for (const style of ['floating', 'docked'])
    for (const [gapsIn, gapsOut] of [[0, 0], [4, 10], [20, 30]]) {
        const s = preview.scene({ 'win.layout': layout, 'bar.position': position, 'bar.style': style, 'appearance.gaps-in': gapsIn, 'appearance.gaps-out': gapsOut })
        const { bar, windows } = preview.layout(s, 900, 309)
        const what = `${layout} ${position} ${style} ${gapsIn}/${gapsOut}`
        assert.equal(windows.length, 4, what)
        for (const r of windows.concat(bar)) assert.ok(inside(r, 900, 309), what + ' stays on the screen')
        for (const r of windows) assert.ok(position === 'top' ? r.y >= bar.y + bar.h : r.y + r.h <= bar.y, what + ' clears the bar')
        assert.ok(Math.abs(windows[1].x - windows[0].x - windows[0].w - 2 * gapsIn) < 0.01, what + ' keeps the gap')
        assert.equal(windows[0].x, gapsOut, what)
    }
console.log('ok: windows fill the screen beside the bar with the chosen gaps')

const plain = preview.scene({})
assert.equal(plain.rounding, 18); assert.equal(plain.dim, 0); assert.equal(plain.seeThrough, false)
assert.equal(preview.scene({ 'win.dim-inactive': true, 'win.dim-strength': 0.3 }).dim, 0.3)
assert.equal(preview.scene({ 'win.dim-strength': 0.3 }).dim, 0, 'strength does nothing while dimming is off')
assert.equal(preview.scene({ 'appearance.opacity-inactive': 0.5 }).seeThrough, true)
assert.equal(preview.scene({ 'bar.opacity': 0 }).barOpacity, 0)
assert.ok(preview.scene({ 'appearance.blur-size': 20 }).blurWidth < preview.scene({ 'appearance.blur-size': 1 }).blurWidth)
assert.equal(preview.scene({ 'appearance.desktop-clock': true }).clock, false, 'the clock sits on the wallpaper, which only Appearance leaves bare')
assert.equal(preview.scene({}, true).clock, true)
assert.equal(preview.layout(preview.scene({}, true), 900, 309).windows.length, 1)
console.log('ok: the scene follows the settings, with the desktop defaults until they are read')

const evening = new Date(2026, 0, 2, 20, 4, 9)
assert.equal(preview.time(evening, false, false), '20:04')
assert.equal(preview.time(evening, true, true), '8:04:09 PM')
assert.equal(preview.time(new Date(2026, 0, 2, 0, 5), true, false), '12:05 AM')
console.log('ok: the clock is drawn as the bar shows it')
