import assert from "node:assert/strict";
import * as M from "../model.mjs";
import { spot } from "../../greet/model.mjs";

assert.deepEqual(M.fields(["A", "B"], "B"), ["B"]);
assert.deepEqual(M.fields(["A", "B"], ""), ["A", "B"]);
assert.deepEqual(M.fields(["A"], "gone"), ["A"], "a main monitor that is unplugged leaves a field somewhere");

const monitor = (name, id) => ({ name, id, x: id * 1920, y: 0, reserved: [0, 0, 0, 40], activeWorkspace: { id: id + 1 }, specialWorkspace: { id: 0 } });
const base = { screen: "A", width: 1920, height: 1080, monitors: [monitor("B", 1), monitor("A", 0)], clients: [], wanted: "", enabled: true };
const place = spot(1920, 1080, [0, 0, 0, 40]);
assert.deepEqual(M.landing(base), place, "the first monitor without a preference");
assert.equal(M.landing({ ...base, screen: "B" }), null);
assert.deepEqual(M.landing({ ...base, screen: "B", wanted: "B" }), place);
assert.equal(M.landing({ ...base, enabled: false }), null);
assert.equal(M.landing({ ...base, monitors: undefined }), null);
const window = { mapped: true, hidden: false, monitor: 0, workspace: { id: 1 }, at: [0, 0], size: [1920, 1040] };
assert.equal(M.landing({ ...base, clients: [window] }), null, "under a window it fades instead");

assert.ok(M.graced(5, 1000, 5999) && !M.graced(5, 1000, 6000) && !M.graced(0, 1000, 1000) && !M.graced(5, 1000, 900));
assert.ok(!M.moved(null, { x: 5, y: 5 }) && !M.moved({ x: 5, y: 5 }, { x: 8, y: 8 }) && M.moved({ x: 5, y: 5 }, { x: 12, y: 5 }));
assert.ok(M.hasFinger("Fingerprints for user x on Reader (press):\n - #0: right-index-finger\n"));
assert.ok(!M.hasFinger("User x has no fingers enrolled for Reader.") && !M.hasFinger(undefined));
console.log("ok: lock model");
