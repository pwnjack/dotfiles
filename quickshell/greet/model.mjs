// What the lock and login screens decide, without drawing anything. Pure, and
// free of Quickshell: the login screen runs in SDDM.
import { LAYOUTS, NUMBERS, SYMBOLS } from "./layouts.mjs";

const two = value => String(value).padStart(2, "0");

// The desktop clock's place on a monitor, in its own pixels: 120 from the right
// and clear of the bar, whichever edge the bar has. `reserved` is Hyprland's
// left, top, right, bottom. The travelling clock lands exactly here.
export const SPOT = { right: 120, time: 195, date: 137 };
export function spot(width, height, reserved) {
    const [, , right, bottom] = reserved || [0, 0, 0, 0];
    return { right: width - (right || 0) - SPOT.right, time: height - (bottom || 0) - SPOT.time, date: height - (bottom || 0) - SPOT.date };
}

// True when a window of the workspace on screen covers part of the desktop
// clock: then the clock fades out instead of landing on top of the window.
export function covered(clients, monitor, place) {
    if (!monitor) return false;
    const box = { x: monitor.x + place.right - 400, y: monitor.y + place.time - 50, w: 400, h: 130 };
    const shown = [monitor.activeWorkspace?.id, monitor.specialWorkspace?.id].filter(id => id);
    return (clients || []).some(c => c.mapped && !c.hidden && c.monitor === monitor.id && (shown.includes(c.workspace?.id) || c.pinned)
        && c.at[0] < box.x + box.w && c.at[0] + c.size[0] > box.x && c.at[1] < box.y + box.h && c.at[1] + c.size[1] > box.y);
}

export function time(date, twelve) {
    const hours = date.getHours();
    return { text: two(twelve ? hours % 12 || 12 : hours) + ":" + two(date.getMinutes()), half: twelve ? (hours < 12 ? "AM" : "PM") : "" };
}

// ---- the on-screen keyboard

// Rows of { text } or { act }; `big` turns the letters into capitals.
export function keyboard(layout, big, symbols) {
    const letters = symbols ? SYMBOLS : LAYOUTS[layout] || LAYOUTS.us;
    const rows = [NUMBERS, ...letters].map((row, i) => [...row].map(c => ({ text: big && i > 0 && !symbols ? c.toUpperCase() : c, act: "" })));
    rows[3].unshift({ text: "", act: "shift" });
    rows[3].push({ text: "", act: "back" });
    rows.push([{ text: symbols ? "abc" : "#+=", act: "symbols" }, { text: " ", act: "space" }, { text: "", act: "enter" }]);
    return rows;
}
// Hyprland says "Italian" and "us,it"; the code is what the table knows.
export function layouts(device) {
    const codes = String(device?.layout || "us").split(",").map(code => code.trim()).filter(Boolean);
    const index = Number.isInteger(device?.active_layout_index) ? device.active_layout_index : 0;
    return { codes, current: codes[index] || codes[0] || "us" };
}
export function mainKeyboard(devices) {
    const all = devices?.keyboards || [];
    return all.find(k => k.main) || all[0] || null;
}

// ---- the password

// pam_faillock blocks an account after `deny` misses within `fail_interval`,
// for `unlock_time` from the last one. `listing` is what faillock(8) prints,
// `conf` its settings file. The answer is a time in ms, or 0.
export function blockedUntil(listing, conf) {
    const value = (name, fallback) => { const m = new RegExp("^\\s*" + name + "\\s*=\\s*(\\d+)", "m").exec(conf || ""); return m ? Number(m[1]) : fallback; };
    const deny = value("deny", 3), window = value("fail_interval", 900), wait = value("unlock_time", 600);
    const misses = [];
    for (const line of String(listing || "").split("\n")) {
        const m = /^(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)\s.*\sV\s*$/.exec(line);
        if (m) misses.push(new Date(+m[1], m[2] - 1, +m[3], +m[4], +m[5], +m[6]).getTime());
    }
    const last = Math.max(0, ...misses);
    if (!deny || misses.filter(at => last - at <= window * 1000).length < deny) return 0;
    return wait ? last + wait * 1000 : Infinity;
}
export function countdown(until, now) {
    const left = Math.max(0, Math.ceil((until - now) / 1000));
    return Math.floor(left / 60) + ":" + two(left % 60);
}

// The one line under the field. First match wins.
export function hint(state) {
    if (state.until === Infinity) return { text: "Too many wrong passwords. This account is blocked.", bad: true };
    if (state.until > state.now) return { text: "Too many wrong passwords. Try again in " + countdown(state.until, state.now), bad: true };
    if (state.done) return { text: "", bad: false };
    if (state.busy) return { text: "Checking", bad: false };
    if (state.problem) return { text: state.problem, bad: true };
    if (state.capsOn) return { text: "Caps Lock is on", bad: false };
    return { text: state.finger ? "or touch the fingerprint reader" : "", bad: false };
}

// ---- the login theme's settings: plain values, checked again by the root
// helper that installs them (sddm/update_sddm_root.sh).
export function colour(value, fallback) { return /^#[0-9a-fA-F]{6}$/.test(String(value || "")) ? String(value) : fallback; }
