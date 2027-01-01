import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import * as M from "../model.mjs"

assert.equal(M.plain("Are we <b>still</b> on &amp; <a href=\"http://x\">here</a>?<br/>Yes"), "Are we still on & here?\nYes")
assert.equal(M.plain("a < b and c > d"), "a < b and c > d", "only markup goes")
assert.equal(M.plain("&lt;b&gt; &#39;x&#x27; &amp;lt;"), "<b> 'x' &lt;", "decoded once, and not read as markup again")
assert.equal(M.plain("&#0; &#99999999;"), "&#0; &#99999999;", "no such character")
assert.equal(M.plain(undefined), "")

const shipped = M.settings(readFileSync(new URL("../../../defaults/swaync/config.json", import.meta.url), "utf8"))
assert.deepEqual(shipped, { x: "right", y: "top", normal: 5, low: 3, critical: 0, fade: 100, arrive: 300, width: 372, list: 358 })
assert.deepEqual(M.settings("{ broken"), shipped, "an unreadable file means the shipped values")
assert.equal(M.settings('{"positionX":"middle","timeout":"soon"}').x, "right")
assert.equal(M.settings('{"timeout":-4}').normal, 0)

assert.equal(M.staysFor("normal", -1, shipped), 5)
assert.equal(M.staysFor("low", -1, shipped), 3)
assert.equal(M.staysFor("critical", 2, shipped), 0, "an urgent one waits, whatever the app asks")
assert.equal(M.staysFor("normal", 0, shipped), 0, "the app asked for it to stay")
assert.equal(M.staysFor("normal", 12, shipped), 12)

assert.ok(M.glyph("battery-caution") && M.glyph("color-select") && !M.glyph("telegram") && !M.glyph(undefined))
// What Quickshell makes of `notify-send -i`.
assert.deepEqual(M.looks("image://icon/battery-caution", ""), { icon: "battery-caution", picture: "" })
assert.deepEqual(M.looks("image://icon//home/a/b%20c.png", ""), { icon: "", picture: "file:///home/a/b%20c.png" })
assert.deepEqual(M.looks("image://qsimage/3/1", "org.telegram.desktop"), { icon: "org.telegram.desktop", picture: "image://qsimage/3/1" })
assert.deepEqual(M.looks("https://example.com/a.png", "https://example.com/b.png"), { icon: "", picture: "" }, "nothing is fetched")
assert.deepEqual(M.looks(undefined, undefined), { icon: "", picture: "" })
assert.ok(M.wide(800, 450) && !M.wide(256, 256) && !M.wide(64, 48) && !M.wide(0, 0))

const actions = [{ identifier: "default", text: "Open" }, { identifier: "r", text: "Reply" }, { identifier: "e", text: " " }]
assert.deepEqual(M.buttons(actions), [{ id: "r", text: "Reply" }])
assert.deepEqual(M.buttons(undefined), [])
assert.equal(M.progress({ value: 64 }), 0.64)
assert.equal(M.progress({ value: 400 }), 1)
assert.equal(M.progress({}), -1)
assert.equal(M.progress(undefined), -1)

const minute = 60000
assert.deepEqual([0, 1, 59, 60, 1439, 1440].map(m => M.age(0, m * minute)), ["now", "1 min", "59 min", "1 h", "23 h", "1 d"])
assert.equal(M.age(5000, 0), "now", "the clock went back")

const list = [["a", 3], ["b", 2], ["a", 1]].map(([app, id]) => ({ app, id }))
assert.deepEqual(M.groups(list).map(g => [g.app, g.entries.length]), [["a", 2], ["b", 1]])
assert.deepEqual(M.rows(M.groups(list), "").map(e => e.id), [3, 2])
assert.deepEqual(M.rows(M.groups(list), "a").map(e => e.id), [3, 1, 2])

const line = (count, quiet) => JSON.parse(M.bar(count, quiet))
assert.equal(line(0, false).alt, "none")
assert.equal(line(2, false).class, "notification")
assert.equal(line(1, true).alt, "dnd-notification")
assert.equal(line(1, false).tooltip, "1 notification")
assert.ok(M.bar(1, false).endsWith("}\n") && M.bar(1, false).split("\n").length === 2, "Waybar reads lines")
// Every state has a glyph in the bar.
const bar = readFileSync(new URL("../../../waybar/config.jsonc", import.meta.url), "utf8")
for (const alt of ["none", "notification", "dnd-none", "dnd-notification"]) assert.ok(bar.includes(`"${alt}":`), alt)

const hint = state => M.hint({ busy: false, refused: false, capsOn: false, said: "", saidBad: false, ...state })
assert.deepEqual(hint({}), { text: "", bad: false })
assert.equal(hint({ busy: true, refused: true }).text, "Checking")
assert.deepEqual(hint({ refused: true, capsOn: true }), { text: "Wrong password. Try again.", bad: true })
assert.equal(hint({ capsOn: true }).text, "Caps Lock is on")
assert.deepEqual(hint({ refused: true, said: "The account is locked", saidBad: true }), { text: "The account is locked", bad: true })
assert.equal(hint({ said: "Touch the reader" }).text, "Touch the reader")
assert.equal(M.asks("Password: "), "Password")
assert.equal(M.asks("One-time code:"), "One-time code")
assert.equal(M.asks(undefined), "Password")
console.log("ok: notifications model")
