// What the power menu offers and what a key or a click does. No QML here:
// node tests it directly.
//
// A state is { ask, at }: the action waiting for a yes ("" when none is) and
// the selected tile. step() answers with the next state, plus `run` (an action
// for session.sh) or `close`.

// The words are the lock screen's. What ends the session has a question.
export const ACTIONS = [
    { act: "lock", icon: "lock", word: "Lock", question: "" },
    { act: "suspend", icon: "sleep", word: "Sleep", question: "" },
    { act: "logout", icon: "logout", word: "Log out", question: "Log out now?" },
    { act: "reboot", icon: "restart", word: "Restart", question: "Restart now?" },
    { act: "poweroff", icon: "power", word: "Shut down", question: "Shut down now?" },
]
export const START = { ask: "", at: 0 }

// A double click must not answer the question its first click asked.
export const SETTLED_AFTER = 500

const find = act => ACTIONS.find(action => action.act === act)
// Where the menu opens: on the choices, or on the question of one that has one.
export function start(ask) {
    const at = ACTIONS.findIndex(action => action.act === ask && action.question)
    return at < 0 ? START : { ask, at: 0 }
}
export const question = state => state.ask ? find(state.ask).question : ""

// The tiles on show. A question starts on No, so Enter twice is never destructive.
export function tiles(state) {
    if (!state.ask) return ACTIONS
    const asked = find(state.ask)
    return [{ act: "cancel", icon: "", word: "Cancel" }, { act: asked.act, icon: asked.icon, word: asked.word }]
}

// `opened` is the question the menu opened on: stepping back from it closes,
// since the choices behind it were never on show.
export function step(state, event, opened = "") {
    const shown = tiles(state)
    const back = state.ask && state.ask === opened ? Object.assign({ close: true }, state)
        : { ask: "", at: Math.max(0, ACTIONS.findIndex(action => action.act === state.ask)) }
    switch (event.kind) {
    case "move": return { ask: state.ask, at: (state.at + event.by + shown.length) % shown.length }
    case "select": return { ask: state.ask, at: Math.max(0, Math.min(shown.length - 1, event.at)) }
    case "back": return state.ask ? back : Object.assign({ close: true }, state)
    case "press": {
        const tile = shown[event.at === undefined ? state.at : event.at]
        if (!tile) return state
        if (tile.act === "cancel") return back
        if (!state.ask && tile.question) return { ask: tile.act, at: 0 }
        return Object.assign({}, state, { run: tile.act })
    }
    }
    return state
}

// "up 3 hours, 12 minutes", as `uptime -p` says it.
export function uptime(text) {
    const words = String(text || "").trim()
    return /^up \d/.test(words) ? "U" + words.slice(1) : ""
}
