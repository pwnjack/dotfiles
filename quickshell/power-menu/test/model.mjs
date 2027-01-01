import assert from "node:assert/strict"
import * as M from "../model.mjs"
import { PATHS } from "../greet/icons.mjs"

const press = (state, at) => M.step(state, { kind: "press", at })
const at = act => M.ACTIONS.findIndex(action => action.act === act)

for (const action of M.ACTIONS) assert.ok(PATHS[action.icon], action.icon + " has an outline")
assert.equal(press(M.START).run, "lock", "the menu opens on Lock")
assert.equal(press(M.START, at("suspend")).run, "suspend")
for (const act of ["logout", "reboot", "poweroff"]) {
    const asked = press(M.START, at(act))
    assert.equal(asked.run, undefined, act + " asks first")
    assert.ok(M.question(asked).endsWith("?"))
    const twice = press(asked)
    assert.equal(twice.run, undefined, "Enter twice never runs " + act)
    assert.deepEqual(twice, { ask: "", at: at(act) }, "No goes back to the choice")
    assert.equal(press(M.step(asked, { kind: "move", by: 1 })).run, act)
    assert.deepEqual(M.step(asked, { kind: "back" }), { ask: "", at: at(act) })
}
assert.equal(M.start(""), M.START)
assert.equal(M.start("lock"), M.START, "only what has a question can open on it")
assert.equal(M.question(M.start("logout")), "Log out now?")
assert.equal(press(M.start("logout")).run, undefined, "and it opens on Cancel")
for (const event of [{ kind: "back" }, { kind: "press" }])
    assert.equal(M.step(M.start("logout"), event, "logout").close, true, "stepping back from the opening question closes")
assert.equal(M.step({ ask: "reboot", at: 0 }, { kind: "back" }, "").close, undefined, "one asked from the choices goes back to them")
assert.equal(M.step(M.START, { kind: "back" }).close, true)
assert.equal(M.step(M.START, { kind: "move", by: -1 }).at, M.ACTIONS.length - 1, "the row wraps")
assert.equal(M.step(M.START, { kind: "select", at: 99 }).at, M.ACTIONS.length - 1)
assert.equal(M.uptime("up 3 hours, 12 minutes\n"), "Up 3 hours, 12 minutes")
assert.equal(M.uptime("up "), "", "the first minute has nothing to say")
assert.equal(M.uptime(""), "")
console.log("ok: power menu model")
