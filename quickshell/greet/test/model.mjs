import assert from "node:assert/strict";
import * as M from "../model.mjs";
import { LAYOUTS, SYMBOLS } from "../layouts.mjs";
import { SPOT } from "../model.mjs";

assert.deepEqual(M.time(new Date(2026, 0, 1, 0, 5), true), { text: "12:05", half: "AM" });
assert.deepEqual(M.time(new Date(2026, 0, 1, 13, 5), true), { text: "01:05", half: "PM" });
assert.deepEqual(M.time(new Date(2026, 0, 1, 13, 5), false), { text: "13:05", half: "" });

assert.deepEqual(M.spot(1920, 1080, [0, 40, 0, 0]), { right: 1800, time: 1080 - SPOT.time, date: 1080 - SPOT.date }, "a bar on top leaves the clock alone");
assert.equal(M.spot(1920, 1080, [0, 0, 0, 40]).time, 1040 - SPOT.time);

const monitor = { id: 0, x: 1920, y: 0, activeWorkspace: { id: 2 }, specialWorkspace: { id: 0 } };
const place = M.spot(1920, 1080, null);
const client = more => ({ mapped: true, hidden: false, monitor: 0, workspace: { id: 2 }, at: [1930, 50], size: [1900, 1020], ...more });
assert.ok(M.covered([client()], monitor, place));
assert.ok(!M.covered([client({ workspace: { id: 3 } })], monitor, place), "another workspace");
assert.ok(M.covered([client({ workspace: { id: 3 }, pinned: true })], monitor, place));
assert.ok(!M.covered([client({ size: [900, 1020] })], monitor, place), "the left half");
assert.ok(!M.covered([client({ monitor: 1 })], monitor, place) && !M.covered([], monitor, place) && !M.covered([client()], null, place));

// Every layout: three rows of letters, no key twice, and no row too long for the board.
for (const [code, rows] of [...Object.entries(LAYOUTS), ["symbols", SYMBOLS]]) {
    assert.equal(rows.length, 3, code);
    const keys = rows.join("");
    assert.equal(new Set(keys).size, [...keys].length, code + " repeats a key");
    for (const row of rows) assert.ok([...row].length <= 11, code);
}
for (const rows of Object.values(LAYOUTS)) for (const c of "abcdefghijklmnopqrstuvwxyz") assert.ok(rows.join("").includes(c));
// Every printable ASCII character can be typed.
const reach = new Set([...M.keyboard("us", false, false), ...M.keyboard("us", true, false), ...M.keyboard("us", false, true)].flat().filter(k => !k.act || k.act === "space").map(k => k.text));
for (let c = 32; c < 127; c++) assert.ok(reach.has(String.fromCharCode(c)), "no key for " + String.fromCharCode(c));
assert.equal(M.keyboard("xx", false, false)[1][0].text, "q", "an unknown layout shows the US letters");

assert.deepEqual(M.layouts({ layout: "us,it", active_layout_index: 1 }), { codes: ["us", "it"], current: "it" });
assert.deepEqual(M.layouts(null), { codes: ["us"], current: "us" });
assert.equal(M.mainKeyboard({ keyboards: [{ name: "a" }, { name: "b", main: true }] }).name, "b");
assert.equal(M.mainKeyboard(null), null);

const miss = clock => `2026-12-30 ${clock} TTY   /dev/tty1                                    V`;
const list = (...clocks) => "berlin:\nWhen                Type  Source                                           Valid\n" + clocks.map(miss).join("\n") + "\n";
const at = clock => new Date(`2026-12-30T${clock}`).getTime();
assert.equal(M.blockedUntil(list("10:00:00", "10:00:05"), ""), 0);
assert.equal(M.blockedUntil(list("10:00:00", "10:00:05", "10:00:09"), "# deny = 9\n"), at("10:10:09"));
assert.equal(M.blockedUntil(list("09:00:00", "10:00:05", "10:00:09"), ""), 0, "an old miss no longer counts");
assert.equal(M.blockedUntil(list("10:00:00", "10:00:05", "10:00:09"), "deny = 5\n"), 0);
assert.equal(M.blockedUntil(list("10:00:00", "10:00:05", "10:00:09"), "unlock_time = 60"), at("10:01:09"));
assert.equal(M.blockedUntil(list("10:00:00", "10:00:05", "10:00:09"), "unlock_time=0"), Infinity);
assert.equal(M.blockedUntil(list("10:00:00", "10:00:05", "10:00:09"), "deny = 0"), 0);
assert.equal(M.blockedUntil(list("10:00:00", "10:00:05", "10:00:09").replace(/V$/gm, "I"), ""), 0, "misses a login has cleared");
assert.equal(M.countdown(at("10:10:09"), at("10:00:10")), "9:59");

const base = { until: 0, now: 5, done: false, busy: false, problem: "", capsOn: false, finger: false };
assert.deepEqual(M.hint({ ...base, finger: true }).text, "or touch the fingerprint reader");
assert.equal(M.hint({ ...base, capsOn: true, finger: true }).text, "Caps Lock is on");
assert.ok(M.hint({ ...base, problem: "x", capsOn: true }).bad);
assert.match(M.hint({ ...base, until: 61005, problem: "x" }).text, /1:01$/);
assert.equal(M.colour("#aabbcc", "x") + M.colour("red", "x") + M.colour(undefined, "x"), "#aabbccxx");
console.log("ok: greet model");
