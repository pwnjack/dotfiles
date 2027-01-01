import assert from "node:assert/strict"
import * as M from "../model.mjs"

const node = (id, volume, muted = false, ready = true) => ({ id, ready, audio: { volume, muted } })
const read = (volume, muted = false, mic = false, sink = 1) => M.reading(node(sink, volume, muted), node(9, 0.5, mic))

assert.deepEqual(M.reading(null, undefined), { output: null, input: null })
assert.equal(M.reading(node(1, 0.4, false, false), null).output, null, "a node not described yet is no reading")
assert.equal(read(0.4).output.percent, 40)

assert.equal(M.changed(read(0.4), read(0.41)), "output")
assert.equal(M.changed(read(0.4), read(0.4001)), "", "less than a percent is not a change")
assert.equal(M.changed(read(0.4), read(0.4, true)), "output")
assert.equal(M.changed(read(0.4), read(0.4, false, true)), "input")
assert.equal(M.changed(M.reading(node(1, 0.4), node(9, 0.5)), M.reading(node(1, 0.4), node(9, 0.8))), "", "calls move the microphone's level")
assert.equal(M.changed({ output: null, input: null }, read(0.4)), "", "the first reading is not a change")
assert.equal(M.changed(read(0.4), read(0.9, false, false, 2)), "", "nor is another device")
assert.equal(M.swapped(read(0.4), read(0.9, false, false, 2)), true)
assert.equal(M.swapped(read(0.4), read(0.9)), false)
assert.equal(M.swapped({ output: null, input: null }, read(0.4)), true)

const glyph = volume => M.face("output", read(volume)).glyph
assert.equal(new Set([glyph(0.1), glyph(0.5), glyph(1)]).size, 3, "low, medium and high differ")
assert.equal(glyph(1), glyph(1.3))
assert.deepEqual(M.face("output", read(1.3)), { glyph: glyph(1), words: "130 %", level: 1 }, "past 100 the track is full and the number is honest")
assert.equal(M.face("output", read(0.4, true)).words, "Muted")
assert.equal(M.face("output", read(0.4, true)).level, 0.4, "a mute keeps the level in sight")
assert.equal(M.face("input", read(0.4, false, true)).words, "Microphone off")
assert.equal(M.face("input", read(0.4)).level, -1)
assert.equal(M.face("output", { output: null, input: null }).words, "", "a device that left says nothing")
console.log("ok: volume display model")
