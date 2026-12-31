import assert from "node:assert/strict";
import * as M from "../model.mjs";

const client = (address, ws, more = {}) => ({ address, mapped: true, hidden: false, at: [10, 50], size: [940, 1020], workspace: { id: ws, name: String(ws) },
    monitor: 0, floating: false, fullscreen: 0, pinned: false, class: "app", title: "Title", focusHistoryID: 5, ...more });
const monitor = (id, more = {}) => ({ id, name: "M-" + id, width: 1920, height: 1080, x: 0, y: 0, scale: 1, transform: 0, reserved: [0, 40, 0, 0], focused: id === 0,
    refreshRate: 144, activeWorkspace: { id: id + 1 }, ...more });

// Titles may hold brackets, quotes and backslashes: the batch is still cut right.
const nasty = 'a ] } " \\ [ {';
const batch = M.parseBatch(`${JSON.stringify([{ title: nasty }], null, 1)}\n\n\n${JSON.stringify([{ id: 1 }])}\n\n\n{"option":"animations:enabled","bool":false}\n`);
assert.equal(batch.length, 3);
assert.equal(batch[0][0].title, nasty);
assert.ok(M.isOff(batch[2]) && M.isOff({ int: 0 }) && !M.isOff({ int: 1 }) && !M.isOff({ bool: true }) && !M.isOff(undefined));

// Positions are the overview's own: beside the bar.
let s = M.scene([client("0xa", 1), client("0xb", 1, { floating: true, focusHistoryID: 0 }), client("0xc", 1, { hidden: true }), client("0xd", -98),
    client("0xe", 11), client("nonsense", 1), client("0xf", 2, { mapped: false })], [monitor(0)], "M-0");
assert.deepEqual(s.windows.map(w => w.id), ["0xa", "0xb"], "special, hidden, unmapped and odd ones stay out; floating is on top");
assert.deepEqual([s.windows[0].x, s.windows[0].y, s.w, s.h], [10, 10, 1920, 1040]);
assert.equal(s.refresh, 144);
assert.equal(M.scene([], [], "M-0"), null);
// A full-screen window hides the bar, so the surface covers it too.
s = M.scene([client("0xa", 1, { fullscreen: 2, at: [0, 0], size: [1920, 1080] })], [monitor(0)], "M-0");
assert.ok(s.full && s.h === 1080 && s.windows[0].y === 0);
// Another monitor's desktop is scaled to this one, and a turned, scaled monitor keeps its sides.
s = M.scene([client("0xa", 2, { monitor: 1, at: [1920, 40], size: [1440, 2520] })], [monitor(0), monitor(1, { x: 1920, width: 2560, height: 1440, transform: 1 })], "M-0");
const far = s.windows[0];
assert.ok(far.y >= 0 && far.y + far.h <= 1040.01 && far.x >= 0 && far.x + far.w <= 1920.01);
assert.ok(Math.abs(far.w / far.h - 1440 / 2520) < 0.001);
assert.deepEqual(s.elsewhere, [2]);

const W = (id, ws, x, y, w, h, more) => ({ id, title: id, app: "app", ws, x, y, w, h, floating: false, full: false, pinned: false, focus: 9, ...more });
const windows = [W("0x1", 1, 10, 10, 945, 1020, { focus: 0, title: "nvim model.mjs", app: "ghostty" }), W("0x2", 1, 965, 10, 945, 505, { focus: 1, title: "Zen", app: "zen" }),
    W("0x3", 1, 965, 525, 945, 505, { focus: 2 }), W("0x4", 3, 10, 10, 1900, 1020, { focus: 3, title: "Mail Zen" })];
const size = { w: 1920, h: 1040, unit: 1, foot: 36, bar: { x: 10, y: 0 } };
const state = { open: false, find: false, query: "", current: 1, pick: 1, windows, held: null };

assert.equal(M.focusBefore(windows, 1), "0x2");
assert.equal(M.focusBefore(windows, 3), "", "one window alone: Super+Tab stepped nowhere");

// Closed is an exact copy of the desktop: that is what makes the swap invisible.
let p = M.layout(state, size);
for (const w of windows.filter(w => w.ws === 1)) assert.deepEqual([p.windows[w.id].x, p.windows[w.id].y, p.windows[w.id].s, p.windows[w.id].o], [w.x, w.y, 1, 1]);
assert.deepEqual([p.cards[1].x, p.cards[1].y, p.cards[1].s, p.back, p.minis[1].o, p.frame.o], [0, 0, 1, 0, 0, 0]);
assert.equal(p.cards[3].x, 3840, "the others wait beside it");

for (const [w, h] of [[1920, 1040], [1366, 728], [3440, 1400], [1080, 1880], [2560, 1400]]) {
    const sz = { ...size, w, h, unit: Math.max(0.8, h / 1080) };
    const at = windows.map(o => ({ ...o, x: o.x * w / 1920, w: o.w * w / 1920, y: o.y * h / 1040, h: o.h * h / 1040 }));
    p = M.layout({ ...state, open: true, windows: at }, sz);
    const c = p.geometry.card, tiles = at.filter(o => o.ws === 1).map(o => p.windows[o.id]);
    assert.ok(new Set(tiles.map(t => t.s.toFixed(5))).size === 1, "one scale for all the windows of a desktop");
    for (const t of tiles) assert.ok(t.x > c.x && t.y > c.y && t.x + t.w * t.s < c.x + c.w && t.y + t.h * t.s < c.y + c.h, `${w}x${h}: inside its desktop`);
    const [a, b, d] = tiles;
    assert.ok(a.x + a.w * a.s < b.x && b.y + b.h * b.s + 20 * sz.unit < d.y, `${w}x${h}: room for a title between them`);
    assert.ok(c.y + c.h <= h - sz.foot && c.y > p.geometry.top + p.geometry.miniH + 20, `${w}x${h}: between the row and the keys`);
    const ten = M.layout({ ...state, open: true, windows: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map(i => W("0x" + i, i, 10, 10, 500, 500)) }, sz);
    assert.ok(ten.minis[1].x >= 0 && ten.minis[10].x + ten.geometry.miniW <= w, `${w}x${h}: ten desktops fit`);
    for (const query of ["", "zen", "nothing"]) {
        const f = M.layout({ ...state, open: true, find: true, query, windows: at }, sz);
        for (const o of M.hits({ windows: at, query })) { const t = f.windows[o.id]; assert.ok(t.o === 1 && t.x >= 0 && t.x + t.w * t.s <= w && t.y > p.geometry.stageTop && t.y + t.h * t.s <= h - sz.foot, `${w}x${h}: found windows fit`); }
    }
}

assert.deepEqual(M.used(state), [1, 2, 3, 4, 5]);
assert.deepEqual(M.used({ ...state, current: 8 }), [1, 2, 3, 4, 5, 8]);
assert.deepEqual(M.strip({ ...state, held: { id: "0x1" } }), [1, 2, 3, 4, 5, 6], "one more to drop a window on");
assert.equal(M.neighbour(state, -1), 0);
assert.equal(M.neighbour(state, 1), 2);

assert.deepEqual(M.hits({ windows, query: "zen" }).map(w => w.id), ["0x2", "0x4"], "latest focus first");
assert.deepEqual(M.hits({ windows, query: "  GHOST  nvim " }).map(w => w.id), ["0x1"]);

// A dropped window takes half of the last focused tile, along its long side.
let land = M.landing(windows, 3, size);
assert.deepEqual(land.slot, { x: 960, y: 10, w: 950, h: 1020 });
assert.deepEqual(land.shrunk, { id: "0x4", x: 10, y: 10, w: 950, h: 1020 });
assert.equal(M.landing(windows, 2, size).shrunk, null);

const open = { ...state, open: true };
p = M.layout(open, size);
const middle = id => [p.windows[id].x + 50, p.windows[id].y + 50];
assert.deepEqual(M.hit(open, p, size, ...middle("0x2")), { window: "0x2" });
assert.deepEqual(M.hit(open, p, size, p.minis[3].x + 5, 2), { ws: 3, mini: true }, "a throw to the top edge still counts");
assert.deepEqual(M.hit({ ...open, held: { id: "0x2" } }, M.layout({ ...open, held: { id: "0x2" } }, size), size, ...middle("0x2")), { ws: 1, mini: false }, "a held window is not in its own way");
assert.deepEqual(M.hit(open, p, size, 960, 1030), {});

assert.equal(M.tooSlow(Array(40).fill(1 / 60), 144), true);
assert.equal(M.tooSlow(Array(40).fill(1 / 144), 144), false);
assert.equal(M.tooSlow(Array(10).fill(1), 144), false, "too few to judge");

assert.deepEqual(M.wallpapers(": DP-1: 3440x1440, scale: 1, currently displaying: image: /home/a b/x, image: y.jpg\nHDMI-A-1: 1920x1080, scale: 1, currently displaying: color: 000000\n"),
    { "DP-1": "/home/a b/x, image: y.jpg" });
console.log("ok - overview model");
