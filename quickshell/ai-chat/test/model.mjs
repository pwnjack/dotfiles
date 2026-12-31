import assert from "node:assert/strict";
import { parse, inline, escape } from "../markdown.mjs";
import { highlight } from "../highlight.mjs";
import * as M from "../model.mjs";

const look = { mono: "Mono", codeBackground: "#222222", accent: "#ffb1c8" };
const html = text => inline(text, look);
const kinds = text => parse(text, look).map(b => b.kind + (b.depth || ""));
const plain = text => text.replace(/<br>/g, "\n").replace(/<[^>]*>/g, "").replace(/&nbsp;/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&amp;/g, "&");

// Inline marks.
assert.equal(html("a **b** *c* ~~d~~ ***e***"), "a <b>b</b> <i>c</i> <s>d</s> <b><i>e</i></b>");
assert.equal(html("**bold with `code` in it**").startsWith("<b>bold with <span"), true);
assert.equal(html("2 * 3 * 4, snake_case_name, __init__"), "2 * 3 * 4, snake_case_name, <b>init</b>");
assert.equal(html("**half"), "**half", "a mark still arriving stays as typed");
assert.equal(html("\\*not\\*"), "*not*");
assert.equal(plain(html("`a < b` and ``x`y``")), "a < b and x`y");
assert.equal(html("one\ntwo"), "one<br>two");

// Nothing from a reply is ever markup, a picture or an unexpected link.
for (const nasty of ["<img src=\"https://evil.example/?q=1\">", "<a href='file:///etc'>x</a>", "`<b>`", "**<script>**", "[<img src=x>](https://a.b)", "<https://a.b/\"onload=x>"]) {
    const out = html(nasty);
    assert.doesNotMatch(out, /<(img|script|a href='|iframe|style)/i, nasty);
}
assert.equal(html("![cat](https://evil.example/c.png)"), "<a href=\"https://evil.example/c.png\" style=\"color:#ffb1c8\">Picture: cat</a>");
assert.equal(html("[x](javascript:alert(1))"), "x");
assert.equal(html("[x](file:///etc/passwd)"), "x");
assert.match(html("see https://a.b/c_(d). Then"), /href="https:\/\/a\.b\/c_\(d"|href="https:\/\/a\.b\/c_\(d\)"/);
assert.match(html("[w](https://en.wikipedia.org/wiki/A_(b))"), /wiki\/A_\(b\)"/);

// Blocks.
assert.deepEqual(kinds("# T\n\ntext\n\n- a\n  - b\n- c\n\n> q\n\n---"), ["heading", "text", "item1", "item2", "item1", "quote", "rule"]);
const steps = parse("1. First:\n   ```fish\n   ls\n     -la\n   ```\n   then\n2. Second", look);
assert.deepEqual(steps.map(b => b.kind), ["item", "code", "text", "item"]);
assert.equal(steps[1].code, "ls\n  -la");
assert.equal(steps[1].lang, "fish");
assert.deepEqual([steps[0].marker, steps[3].marker, steps[2].depth], ["1.", "2.", 1]);
assert.equal(parse("```py\nprint(1)", look)[0].code, "print(1)", "a block still arriving");
assert.equal(parse("````md\n```\nx\n```\n````", look)[0].code, "```\nx\n```");
const table = parse("| a | b |\n|---|:-:|\n| `x|y` | **2** |\n| only |", look)[0];
assert.equal(table.columns, 2);
assert.deepEqual(table.rows.map(row => row.map(plain)), [["a", "b"], ["x|y", "2"], ["only", ""]]);
assert.deepEqual(kinds("a | b"), ["text"]);
assert.deepEqual(parse("- [x] done\n- [ ] not", look).map(b => b.marker), ["☑", "☐"]);
assert.deepEqual(parse("", look), []);

// Highlighting never changes the text, whatever the language.
const colors = { comment: "#111111", string: "#222222", number: "#333333", keyword: "#444444", name: "#555555" };
const samples = {
    fish: "# list\nsudo ss -ltnp 'sport = :8080' | grep \"$x\" # end",
    python: "def f(a: int) -> str:\n    \"\"\"doc # not a comment\"\"\"\n    return f\"{a}\" if a > 0x1F else None",
    js: "const a = `x ${1 < 2}`; // c\nfoo(a) /* open",
    json: "{\"key\": [1, true, \"v\"]}", rust: "fn a<'a>(x: &'a str) -> char { 'c' }",
    lua: "-- c\nlocal x = require(\"y\") --[[ long\n ]] return x", sql: "select * from t where a = 'b' -- c",
    html: "<!-- c --><a href=\"x\">t & u</a>", diff: "@@ -1 +1 @@\n-old\n+new", yaml: "a: 1 # c\nurl: http://x/#frag", nonsense: "<x> & 'y'",
};
for (const lang of Object.keys(samples)) assert.equal(plain(highlight(samples[lang], lang, colors)), samples[lang], lang);
assert.match(highlight(samples.fish, "fish", colors), /#555555">ss</, "the command after sudo");
assert.match(highlight(samples.python, "py", colors), /#444444">return</);
assert.match(highlight(samples.rust, "rust", colors), /#222222">'c'</);
assert.doesNotMatch(highlight(samples.rust, "rust", colors), /#222222">'a/, "a lifetime is not a string");
assert.equal(escape("<&\">"), "&lt;&amp;&quot;&gt;");

// Models.
const m = (id, vision) => ({ id, name: id.toUpperCase(), vision: vision === undefined ? true : vision, max: null });
const row = (id, over) => Object.assign({ id, name: id, key: id.toUpperCase() + "_KEY", local: false, state: "ready", problem: "", models: [] }, over);
const providers = [row("gemini", { models: [m("flash"), m("pro")] }), row("openai", { state: "no-key" }), row("groq", { state: "error", problem: "Refused" }),
    row("ollama", { local: true, key: "", models: [m("llama", false)] })];
assert.equal(M.current(null, "gemini:flash").ready, false);
assert.equal(M.current(providers, "gemini:pro").name, "PRO");
assert.equal(M.current(providers, "openai:gone").full, "gemini:flash", "falls back to one that can answer");
assert.equal(M.current(providers, "groq:x").problem, "Refused");
assert.equal(M.current([row("openai", { state: "no-key" })], "openai:x").ready, false);
let rows = M.pickerRows(providers, ["gemini:pro"], "", "gemini:pro");
assert.deepEqual(rows.map(r => r.kind), ["head", "model", "model", "head", "note", "head", "model", "head", "note"]);
assert.equal(rows.filter(r => r.selected).length, 1);
assert.match(rows[8].text, /openai {2}OPENAI_KEY/);
rows = M.pickerRows(providers, [], "ollama lla", "");
assert.deepEqual(rows.map(r => r.text), ["ollama", "LLAMA"]);
assert.equal(rows[1].detail, "text only");
assert.equal(M.pickerRows(providers, [], "zzz", "")[0].text, "No model matches.");
assert.equal(new Set(M.pickerRows(providers, ["gemini:pro"], "", "").map(r => r.key)).size, 9, "keys are unique");

// History.
const now = new Date(2026, 11, 31, 10).getTime(), day = 864e5;
rows = M.historyRows([{ id: "a", title: "A", updated: now }, { id: "b", title: "B", updated: now - day }, { id: "c", title: "C", updated: now - 3 * day }, { id: "d", title: "D", updated: now - 500 * day }], now, "");
assert.deepEqual(rows.filter(r => r.kind === "head").map(r => r.text), ["Today", "Yesterday", "This week", "2025"]);
assert.equal(M.historyRows([], now, "x")[0].text, "No chat matches.");

// Sending.
const sees = { ready: true, vision: true, name: "S" }, blind = { ready: true, vision: false, name: "B" };
assert.equal(M.sendState("  \n", [], sees, false, false).can, false);
assert.equal(M.sendState("", ["x"], sees, false, false).can, true);
assert.equal(M.sendState("hi", ["x"], blind, false, false).can, false);
assert.match(M.sendState("hi", ["x"], blind, false, false).hint, /B cannot see pictures/);
assert.equal(M.sendState("hi", [], sees, true, false).can, false);
assert.deepEqual(M.draftFrom("{\"text\":\"a\",\"images\":[\"/x\",3]}"), { text: "a", images: ["/x"] });
assert.deepEqual(M.draftFrom("rubbish"), { text: "", images: [] });
assert.deepEqual(M.localFiles(["file:///a%20b.png", "https://x/y.png"]), ["/a b.png"]);
assert.equal(M.fileUrl("/a b#c.png"), "file:///a%20b%23c.png");
console.log("AI sidebar model tests passed");
