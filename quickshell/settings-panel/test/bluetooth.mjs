import assert from 'node:assert/strict'
import * as M from '../bluetooth.mjs'

const device = extra => Object.assign({ address: '00:11:22:33:44:55', name: 'Headphones', icon: 'audio-headphones', paired: true, pairing: false,
    connected: false, connecting: false, disconnecting: false, battery: null }, extra)
const state = (devices, adapter, extra) => Object.assign({ ready: true, devices, failures: {},
    adapter: Object.assign({ enabled: true, blocked: false, changing: false, searching: false }, adapter) }, extra)

assert.match(M.view(null).message, /Looking/)
assert.match(M.view({ ready: false, adapter: null, devices: [], failures: {} }).message, /Looking/, 'BlueZ has not answered yet')
assert.match(M.view({ ready: true, adapter: null, devices: [], failures: {} }).message, /No Bluetooth adapter/)
assert.equal(M.view(state([], { blocked: true, enabled: false })).canSwitch, false)
const off = M.view(state([device()], { enabled: false }))
assert.deepEqual([off.on, off.canSwitch, off.yours.length], [false, true, 0], 'switched off it lists nothing')
assert.equal(M.view(state([], { changing: true })).canSwitch, false)
console.log('ok: the page follows the adapter')

const list = M.view(state([device({ name: 'Zed' }), device({ address: '2', name: 'Mouse', icon: 'input-mouse', connected: true, battery: 0.8 }),
    device({ address: '3', name: 'Phone', icon: 'phone', paired: false }), device({ address: 'AA:BB:CC:DD:EE:FF', name: 'AA-BB-CC-DD-EE-FF', paired: false })]))
assert.deepEqual(list.yours.map(row => [row.name, row.action, row.detail]), [['Mouse', 'Disconnect', 'Connected · 80 %'], ['Zed', 'Connect', 'Not connected']])
assert.deepEqual(list.nearby.map(row => [row.name, row.action]), [['Phone', 'Pair']], 'a nearby device without a name is left out')
assert.equal(M.named({ name: 'Face', address: 'FA:CE:00:00:00:00' }), true)
assert.notEqual(M.glyph('input-mouse'), M.glyph(''))
const failed = M.view(state([device({ paired: false })], {}, { failures: { '00:11:22:33:44:55': 'pair' } })).nearby[0]
assert.ok(failed.warn && /manager/.test(failed.detail))
assert.deepEqual((row => [row.action, row.busy, row.detail])(M.view(state([device({ paired: false, pairing: true })])).nearby[0]), ['Cancel', true, 'Pairing…'])
console.log('ok: devices are sorted, named and say what a press does')

const pair = { kind: 'pair', seen: false }
assert.equal(M.outcome(pair, device({ paired: false })), '', 'not started yet')
assert.equal(M.outcome(pair, device({ paired: false, pairing: true })), '')
assert.equal(M.outcome({ kind: 'pair', seen: true }, device({ paired: false })), 'failed')
assert.equal(M.outcome({ kind: 'pair', seen: true }, device()), 'done')
assert.equal(M.outcome({ kind: 'connect', seen: true }, device()), 'failed')
assert.equal(M.outcome({ kind: 'connect', seen: true }, null), 'failed', 'it went out of range')
console.log('ok: an attempt ends as done or failed')
