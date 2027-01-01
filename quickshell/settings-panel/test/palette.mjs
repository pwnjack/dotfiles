import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

// Compare the UI's pre-generation colours with the shared loader's actual defaults.
const source = relative => fs.readFileSync(new URL(relative, import.meta.url), 'utf8')
const palette = source('../../../scripts/theming/palette.sh')
const slots = palette.match(/_WAL_FALLBACK=\(([\s\S]*?)\n\)/)[1].match(/#[0-9a-f]{6}/g)
const roles = Object.fromEntries([...palette.match(/_ROLE_FALLBACK=\(([\s\S]*?)\n\)/)[1]
    .matchAll(/([a-z0-9_]+)=(#[0-9a-f]{6})/g)].map(match => [match[1], match[2]]))
assert.equal(slots[7], roles.on_surface)
const theme = source('../../style/Theme.qml')
for (const [setting, name, colour] of [
    ['background', 'slot 0', slots[0]], ['foreground', 'on_surface', roles.on_surface],
    ['accent', 'primary', roles.primary], ['onAccent', 'on_primary', roles.on_primary],
    ['error', 'error', roles.error], ['green', 'slot 2', slots[2]], ['yellow', 'slot 3', slots[3]], ['blue', 'slot 4', slots[4]],
]) {
    const fallback = theme.match(new RegExp(`palette\\.${setting} \\|\\| "(#[0-9a-f]{6})"`))
    assert.ok(fallback, `${setting} has a fallback`)
    assert.equal(fallback[1], colour, `${setting} falls back to ${name}`)
}
const viewError = source('../SettingsView.qml').match(/readonly property color warn:\s*controller\.errorColor\s*\|\|\s*"(#[0-9a-f]{6})"/)
assert.ok(viewError, 'alerts use the supplied semantic error colour with a fallback')
assert.equal(viewError[1], roles.error)
// What is rendered is what Theme.qml reads.
const cache = fs.mkdtempSync(path.join(os.tmpdir(), 'panel-palette-'))
try {
    fs.mkdirSync(path.join(cache, 'wal'))
    fs.writeFileSync(path.join(cache, 'wal', 'roles'), 'error=#123456\n')
    execFileSync('bash', [fileURLToPath(new URL('../../apply_wal_colors.sh', import.meta.url))],
        { env: { ...process.env, XDG_CACHE_HOME: cache, XDG_CONFIG_HOME: fileURLToPath(new URL('../../..', import.meta.url)) } })
    const rendered = JSON.parse(fs.readFileSync(path.join(cache, 'wal', 'search.json'), 'utf8'))
    assert.equal(rendered.error, '#123456', 'the error role is rendered')
    for (const [, name] of theme.matchAll(/palette\.(\w+) \|\|/g)) assert.match(rendered[name], /^#[0-9a-f]{6}$/, `${name} is rendered`)
} finally {
    fs.rmSync(cache, { recursive: true, force: true })
}
console.log('ok: panel fallbacks match matugen slots and roles; every colour a panel reads is rendered')
