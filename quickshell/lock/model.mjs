// What the lock screen decides about monitors and grace. Pure.
import { spot, covered } from "./greet/model.mjs";

// The monitors that show the field: options/mainmonitor when it is connected,
// otherwise every one, so there is always a field to type in.
export function fields(screens, wanted) { return screens.includes(wanted) ? [wanted] : screens; }

// Where the desktop clock is on `screen`, or null: switched off, on another
// monitor, or under a window. Without a main monitor it is on the first one.
export function landing({ screen, width, height, monitors, clients, wanted, enabled }) {
    const list = monitors || [];
    const home = list.find(m => m.name === wanted) || list.find(m => m.id === 0) || list[0];
    if (!enabled || !home || home.name !== screen) return null;
    const place = spot(width, height, home.reserved);
    return covered(clients, home, place) ? null : place;
}

// For `seconds` after the idle lock a key or a real move of the pointer
// dismisses it. By the wall clock, so a suspend ends it. A pointer that only
// arrives under a new surface has not moved.
export function graced(seconds, since, now) { return seconds > 0 && now >= since && now - since < seconds * 1000; }
export function moved(from, to) { return !!from && Math.hypot(to.x - from.x, to.y - from.y) > 6; }

// `fprintd-list <user>` prints " - #0: right-index-finger" per enrolled finger.
export function hasFinger(listing) { return /^\s*-\s*#\d+:/m.test(listing || ""); }
