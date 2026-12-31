// What the overview shows and where everything belongs. Pure: Overview.qml
// draws it and moves things from where they are to where layout() says.
// Lengths are pixels of the overview's own surface, the screen beside the bar.

export const COUNT = 10;   // as the bar's row (waybar/workspaces/model.c)
export const ALWAYS = 5;

const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
export const lerp = (a, b, t) => a + (b - a) * t;

// `hyprctl -j --batch` prints one JSON value per command with blank lines
// between them. A title may hold any text, so values are cut by brackets
// outside strings.
export function parseBatch(text) {
    const values = [];
    let depth = 0, start = -1, quoted = false;
    for (let i = 0; i < text.length; i++) {
        const c = text[i];
        if (quoted) {
            if (c === "\\") i++;
            else if (c === '"') quoted = false;
        } else if (c === '"') quoted = depth > 0;
        else if (c === "[" || c === "{") { if (depth++ === 0) start = i; }
        else if ((c === "]" || c === "}") && depth > 0 && --depth === 0) values.push(JSON.parse(text.slice(start, i + 1)));
    }
    return values;
}

// The clients and monitors of Hyprland, seen from the monitor called `name`.
// Null when that monitor is not there. A workspace of another monitor is
// scaled to this one, so every desktop in the row has one size.
export function scene(clients, monitors, name) {
    const here = monitors.find(m => m.name === name) || monitors.find(m => m.focused);
    if (!here) return null;
    const area = m => {
        const turned = m.transform % 2 === 1, scale = m.scale || 1;
        const w = (turned ? m.height : m.width) / scale, h = (turned ? m.width : m.height) / scale;
        const [l, t, r, b] = m.reserved || [0, 0, 0, 0];
        return { x: m.x + l, y: m.y + t, w: w - l - r, h: h - t - b, monitor: { x: m.x, y: m.y, w, h } };
    };
    const current = here.activeWorkspace.id;
    const full = clients.some(c => c.mapped && c.workspace.id === current && c.fullscreen >= 2);
    let mine = area(here);
    // A real full-screen window hides the bar, and the overview takes the screen.
    if (full) mine = Object.assign({}, mine, mine.monitor);
    const windows = [];
    for (const c of clients) {
        const id = c.workspace.id;
        if (!c.mapped || c.hidden || id < 1 || id > COUNT || !/^0x[0-9a-f]+$/i.test(c.address)) continue;
        if (!(c.size[0] > 0 && c.size[1] > 0)) continue;
        const from = c.monitor === here.id ? mine : area(monitors.find(m => m.id === c.monitor) || here);
        const s = from === mine ? 1 : Math.min(mine.w / from.w, mine.h / from.h);
        const dx = (mine.w - from.w * s) / 2, dy = (mine.h - from.h * s) / 2;
        windows.push({ id: c.address.toLowerCase(), title: c.title || c.initialTitle || c.class || "Window", app: c.class || c.initialClass || "",
            ws: id, x: (c.at[0] - from.x) * s + dx, y: (c.at[1] - from.y) * s + dy, w: c.size[0] * s, h: c.size[1] * s,
            floating: !!c.floating, full: c.fullscreen > 0, bare: c.fullscreen >= 2, pinned: !!c.pinned, focus: c.focusHistoryID });
    }
    // Drawn in this order: tiled, floating, full screen, and the latest focus on top.
    const rank = w => (w.full ? 2 : w.floating ? 1 : 0);
    windows.sort((a, b) => rank(a) - rank(b) || b.focus - a.focus);
    const elsewhere = monitors.filter(m => m.id !== here.id).map(m => m.activeWorkspace.id);
    return { name: here.name, x: mine.x, y: mine.y, w: mine.w, h: mine.h, monitor: mine.monitor, full, current: clamp(current, 1, COUNT), elsewhere, windows,
        refresh: here.refreshRate || 60 };
}

// Super+Tab steps to the next window at once and opens the overview only when
// it is held. Escape undoes that step: the window that had the focus before.
export function focusBefore(windows, current) {
    const here = windows.filter(w => w.ws === current);
    return here.length > 1 && here.some(w => w.focus === 0) ? (here.find(w => w.focus === 1) || {}).id || "" : "";
}

export function used(state) {
    const ids = [];
    for (let i = 1; i <= COUNT; i++)
        if (i <= ALWAYS || i === state.current || i === state.pick || state.windows.some(w => w.ws === i)) ids.push(i);
    return ids;
}
// The small desktops: while a window is held there is one more to drop it on.
export function strip(state) {
    const ids = used(state);
    if (!state.held) return ids;
    for (let i = ALWAYS + 1; i <= COUNT; i++) if (!ids.includes(i)) return ids.concat(i).sort((a, b) => a - b);
    return ids;
}

export function hits(state) {
    const words = state.query.trim().toLowerCase().split(/\s+/).filter(Boolean);
    return state.windows.filter(w => words.every(word => (w.title + " " + w.app).toLowerCase().includes(word)))
        .sort((a, b) => a.focus - b.focus);
}

// The bar's row of dots: 10 px each and 28 for the current one, 6 apart
// (waybar/workspaces/anim.c), 16 px in from the bar's edge (waybar/style.css).
const DOT = 10, PILL = 28, GAP = 6, INSET = 16;
export function dot(ids, id, current, bar) {
    let x = bar.x + INSET;
    for (const i of ids) {
        if (i === id) break;
        x += (i === current ? PILL : DOT) + GAP;
    }
    return { x, y: bar.y - DOT / 2, w: id === current ? PILL : DOT, h: DOT };
}

// A window about to land takes half of the one it will sit beside, the way
// dwindle splits: the last focused tile, along its longer side.
export function landing(windows, id, screen) {
    const tiles = windows.filter(w => w.ws === id && !w.floating && !w.full);
    if (!tiles.length) return { slot: { x: 10, y: 10, w: screen.w - 20, h: screen.h - 20 }, shrunk: null };
    const host = tiles.reduce((a, b) => (b.focus < a.focus ? b : a));
    const wide = host.w >= host.h, w = wide ? host.w / 2 : host.w, h = wide ? host.h : host.h / 2;
    return { slot: { x: host.x + (wide ? w : 0), y: host.y + (wide ? 0 : h), w, h }, shrunk: { id: host.id, x: host.x, y: host.y, w, h } };
}

// Where everything belongs. `state` is { open, find, query, current, pick,
// windows, held } and `size` is { w, h, unit, foot, bar }: the surface, the
// scale of the text, the height of the row of keys, and the bar's edge.
// -> { cards, minis, windows, frame, back, find } of { x, y, s, o, ... }
export function layout(state, size) {
    const { w: W, h: H, unit } = size;
    const px = n => n * unit;
    const ids = used(state), row = strip(state), n = row.length;
    const at = ids.indexOf(state.pick);
    const gap = px(12), top = px(16);
    const miniH = Math.min(clamp(H * 0.125, px(56), px(170)), (W - px(36) - gap * (n - 1)) / n * H / W);
    const miniW = miniH * W / H, miniX = (W - n * miniW - (n - 1) * gap) / 2;
    const stageTop = top + miniH + px(34), stageBottom = H - size.foot - px(8), room = stageBottom - stageTop;
    const zoom = Math.min(room / H, (W - 2 * Math.max(px(26), W * 0.07)) / W);
    const cardW = W * zoom, cardH = H * zoom, cardX = (W - cardW) / 2, cardY = stageTop + (room - cardH) / 2, cardGap = px(28);
    const out = { cards: {}, minis: {}, windows: {}, frame: null, back: state.open ? 1 : 0, find: state.open && state.find ? 1 : 0,
        geometry: { top, miniW, miniH, stageTop, zoom, card: { x: cardX, y: cardY, w: cardW, h: cardH } } };

    ids.forEach((id, i) => {
        const away = i - at;
        out.cards[id] = state.open
            ? { x: cardX + away * (cardW + cardGap), y: cardY, s: zoom, o: state.find ? 0 : 1, r: 1, q: away ? 0.6 : 0.3 }
            : { x: away * W, y: 0, s: 1, o: 1, r: 0, q: 0 };
    });
    row.forEach((id, i) => {
        const d = dot(row, id, state.current, size.bar);
        out.minis[id] = state.open ? { x: miniX + i * (miniW + gap), y: top, s: 1, o: 1 } : { x: d.x, y: d.y, s: d.w / miniW, o: 0 };
    });
    const under = out.minis[state.pick], pill = dot(row, state.pick, state.current, size.bar), rim = px(4);
    out.frame = state.open ? { x: under.x - rim, y: under.y - rim, w: miniW + 2 * rim, h: miniH + 2 * rim, o: state.find ? 0 : 1 }
        : { x: pill.x, y: pill.y, w: pill.w, h: pill.h, o: 0 };

    // The windows of a desktop part a little, to leave a line for each title.
    // One scale for all of them, so none changes size against its neighbour.
    const pad = px(12) / zoom, part = px(5) / zoom, line = px(24) / zoom;
    for (const id of ids) {
        const list = state.windows.filter(w => w.ws === id), card = out.cards[id];
        const cell = w => {
            const x = pad + w.x * (W - 2 * pad) / W + part, y = pad + w.y * (H - 2 * pad) / H + part;
            return { x, y, w: Math.max(1, w.w * (W - 2 * pad) / W - 2 * part), h: Math.max(1, w.h * (H - 2 * pad) / H - 2 * part - line) };
        };
        const common = Math.min(1, ...list.filter(w => w.w > 80 && w.h > 80).map(w => { const c = cell(w); return Math.min(c.w / w.w, c.h / w.h); }));
        for (const w of list) {
            let x = w.x, y = w.y, s = 1;
            if (state.open) {
                const c = cell(w);
                s = Math.min(common, c.w / w.w, c.h / w.h);
                if (w.w <= 80 || w.h <= 80) s = common;
                x = c.x + (c.w - w.w * s) / 2;
                y = c.y + (c.h - w.h * s) / 2;
            }
            out.windows[w.id] = { x: card.x + x * card.s, y: card.y + y * card.s, s: card.s * s, w: w.w, h: w.h, o: card.o,
                q: state.open && id !== state.pick ? 0.6 : 0, l: state.open && id === state.pick ? 1 : 0 };
        }
    }

    // Finding: the windows that match, from every desktop, in one grid.
    if (state.open && state.find) {
        const found = hits(state), gridTop = stageTop + px(44), gridW = Math.min(W - px(32), px(1500)), gridH = stageBottom - gridTop, space = px(26), under = px(24);
        let height = 0, columns = 1;
        for (let c = 1; c <= found.length; c++) {
            const rows = Math.ceil(found.length / c);
            const fit = Math.min((gridW - space * (c - 1)) / c / 1.5, (gridH - space * (rows - 1)) / rows - under);
            if (fit > height) { height = fit; columns = c; }
        }
        height = Math.min(height, H * 0.42);
        const width = height * 1.5, rows = Math.ceil(found.length / columns);
        const y0 = gridTop + Math.max(0, (gridH - rows * (height + under) - (rows - 1) * space) / 2);
        for (const w of state.windows) out.windows[w.id] = Object.assign({}, out.windows[w.id], { o: 0, l: 0 });
        found.forEach((w, i) => {
            const r = Math.floor(i / columns), wide = Math.min(columns, found.length - r * columns);
            const s = Math.min(width / w.w, height / w.h, 1);
            const x0 = (W - wide * width - (wide - 1) * space) / 2;
            out.windows[w.id] = { x: x0 + (i % columns) * (width + space) + (width - w.w * s) / 2,
                y: y0 + r * (height + under + space) + height - w.h * s, s, w: w.w, h: w.h, o: 1, q: 0, l: 1 };
        });
    }
    return out;
}

const within = (x, y, r) => x >= r.x && y >= r.y && x <= r.x + r.w && y <= r.y + r.h;

// What is under the pointer: { window }, { ws, mini } or {}.
export function hit(state, places, size, x, y) {
    const g = places.geometry;
    for (const id of strip(state)) {
        const m = places.minis[id];
        if (within(x, y, { x: m.x - 6, y: m.y - g.top, w: g.miniW + 12, h: g.miniH + g.top + 26 * size.unit })) return { ws: id, mini: true };
    }
    for (let i = state.windows.length - 1; i >= 0; i--) {
        const w = state.windows[i], p = places.windows[w.id];
        if (w.id === (state.held || {}).id || !p || p.o < 0.5 || (!state.find && w.ws !== state.pick)) continue;
        if (within(x, y, { x: p.x, y: p.y, w: p.w * p.s, h: p.h * p.s })) return { window: w.id };
    }
    if (state.find) return {};
    for (const id of used(state)) {
        const c = places.cards[id];
        if (within(x, y, { x: c.x, y: c.y, w: size.w * c.s, h: size.h * c.s })) return { ws: id, mini: false };
    }
    return {};
}

// The next desktop of the row, or 0 at either end.
export function neighbour(state, by) {
    const ids = used(state);
    return ids[ids.indexOf(state.pick) + by] || 0;
}

// Live previews cost a copy of every visible window per frame. When they push
// the average frame past one and a half refreshes, the stills come back.
export function tooSlow(frames, refresh) {
    if (frames.length < 40) return false;
    return frames.reduce((a, b) => a + b, 0) / frames.length > 1.5 / refresh;
}

// `awww query`: which image each monitor shows.
export function wallpapers(text) {
    const out = {};
    for (const line of text.split("\n")) {
        const match = /^(?:[^:]*: )?([^\s:]+): \d+x\d+,.*?\bimage: (.+)$/.exec(line.trim());
        if (match) out[match[1]] = match[2];
    }
    return out;
}

// `hyprctl -j getoption` of a switch: older versions answer with an int.
export const isOff = option => !!option && (option.bool === false || option.int === 0);
