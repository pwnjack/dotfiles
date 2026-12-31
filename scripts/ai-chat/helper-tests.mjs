// Run by test-ai-chat.sh: chat.mjs as a real process, against a stand-in
// server that answers in each provider's own format.
import assert from "node:assert/strict";
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { spawn, spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import * as P from "./providers.mjs";

const home = process.argv[2];
const helper = path.join(path.dirname(fileURLToPath(import.meta.url)), "chat.mjs");
const seen = [];            // every request the stand-in got
let mode = "ok";
const sse = (res, rows) => { res.writeHead(200, { "content-type": "text/event-stream" }); for (const row of rows) res.write(`data: ${typeof row === "string" ? row : JSON.stringify(row)}\r\n\r\n`); res.end(); };
const server = http.createServer(async (req, res) => {
    let body = "";
    for await (const chunk of req) body += chunk;
    const who = req.url.split("/")[1], url = req.url.slice(who.length + 1);
    seen.push({ who, url, headers: req.headers, body: body ? JSON.parse(body) : null });
    const json = (value, status = 200) => { res.writeHead(status, { "content-type": "application/json" }); res.end(JSON.stringify(value)); };
    if (url.startsWith("/models?") || url === "/models") {
        if (mode === "bad-key") return json({ error: { message: "API key not valid." } }, 400);
        return json(MODELS[who] || { data: [] });
    }
    if (url === "/api/show") return json({ capabilities: ["completion", "vision"] });
    if (mode === "limit") return json([{ error: { message: "Quota exceeded" } }], 429);
    if (mode === "empty") return sse(res, []);
    if (mode === "drop") { res.writeHead(200); res.write('data: {"choices":[{"delta":{"content":"Half"}}]}\n\n'); setTimeout(() => res.destroy(), 100); return; }
    if (mode === "hang") { res.writeHead(200); res.write('data: {"choices":[{"delta":{"content":"Partial"}}]}\n\n'); return; }
    sse(res, REPLIES[who]);
});
const MODELS = {
    gemini: { models: [
        { name: "models/gemini-2.5-pro", displayName: "Gemini 2.5 Pro", outputTokenLimit: 65536, supportedGenerationMethods: ["generateContent"] },
        { name: "models/gemini-3.6-flash", displayName: "Gemini 3.6 Flash", outputTokenLimit: 65536, supportedGenerationMethods: ["generateContent"] },
        { name: "models/gemini-embedding-001", displayName: "Embedding", supportedGenerationMethods: ["embedContent"] },
        { name: "models/gemini-3.1-flash-image", displayName: "Image", supportedGenerationMethods: ["generateContent"] },
    ] },
    anthropic: { data: [{ id: "claude-opus-5-6", display_name: "Claude Opus 5.6", max_tokens: 128000, capabilities: { image_input: { supported: true } } }] },
    openai: { data: [{ id: "gpt-6-luna", created: 2 }, { id: "gpt-6.2-sol", created: 3 }, { id: "gpt-6.2-sol-2026-10-01", created: 3 }, { id: "text-embedding-4", created: 4 }, { id: "gpt-6-realtime", created: 5 }] },
    mistral: { data: [{ id: "mistral-medium-latest", capabilities: { completion_chat: true, vision: true } }, { id: "mistral-medium-2508", capabilities: { completion_chat: true } }, { id: "mistral-embed", capabilities: { completion_chat: false } }] },
    ollama: { data: [{ id: "llama3:8b", created: 1 }] },
};
const REPLIES = {
    gemini: [{ candidates: [{ content: { parts: [{ text: "secret", thought: true }] } }] }, { candidates: [{ content: { parts: [{ text: "Hé" }] } }] }, { candidates: [{ content: { parts: [{ text: "llo" }] }, finishReason: "MAX_TOKENS" }] }],
    anthropic: [{ type: "message_start", message: {} }, { type: "content_block_delta", delta: { type: "thinking_delta", thinking: "secret" } }, { type: "content_block_delta", delta: { type: "text_delta", text: "Héllo" } }, { type: "message_delta", delta: { stop_reason: "end_turn" } }, { type: "message_stop" }],
    openai: [{ type: "response.created" }, { type: "response.output_text.delta", delta: "Hé" }, { type: "response.output_text.delta", delta: "llo" }, { type: "response.completed", response: {} }],
    mistral: [{ choices: [{ delta: { content: [{ type: "thinking", thinking: [] }, { type: "text", text: "Hé" }] } }] }, { choices: [{ delta: { content: "llo" }, finish_reason: "stop" }] }, "[DONE]"],
    ollama: [{ choices: [{ delta: { content: "<thi" } }] }, { choices: [{ delta: { content: "nk>secret</think>\n\nHé" } }] }, { choices: [{ delta: { content: "llo" } }] }, "[DONE]"],
};
await new Promise(done => server.listen(0, "127.0.0.1", done));
const base = `http://127.0.0.1:${server.address().port}`;

const envFile = path.join(home, ".config/.env");
fs.mkdirSync(path.dirname(envFile), { recursive: true });
const urls = ["gemini", "anthropic", "openai", "mistral", "ollama"].map(id => `${id.toUpperCase()}_BASE_URL=${base}/${id}`).join("\n");
fs.writeFileSync(envFile, `# keys\nexport GEMINI_API_KEY="g-key"\nANTHROPIC_API_KEY='a-key'\nOPENAI_API_KEY=o-key\nMISTRAL_API_KEY=m-key\nGROQ_API_KEY=your-groq-key-here\n${urls}\n`);
const env = { PATH: process.env.PATH, HOME: home };

function start(command, args) {
    const child = spawn(process.execPath, [helper, command], { env });
    let out = "", err = "";
    child.stdout.on("data", d => { out += d; child.emit("line", out); });
    child.stderr.on("data", d => { err += d; });
    child.stdin.end(JSON.stringify(args || {}));
    child.result = new Promise(done => child.on("close", code => done({ code, err, rows: out.trim().split("\n").filter(Boolean).map(JSON.parse) })));
    return child;
}
const call = async (command, args) => { const r = await start(command, args).result; assert.equal(r.err, "", r.err); return r.rows; };
const one = async (command, args) => (await call(command, args))[0];
let count = 0;
async function test(name, body) {
    mode = "ok"; seen.length = 0;
    try { await body(); count++; console.log(`  ok   ${name}`); }
    catch (error) { console.log(`  FAIL ${name}\n${error.stack}`); process.exitCode = 1; }
}

await test("lists the models a person would pick", async () => {
    const { providers } = await one("models");
    const by = Object.fromEntries(providers.map(p => [p.id, p]));
    assert.deepEqual(by.gemini.models.map(m => m.name), ["Gemini 3.6 Flash", "Gemini 2.5 Pro"]);
    assert.deepEqual(by.anthropic.models, [{ id: "claude-opus-5-6", name: "Claude Opus 5.6", vision: true, max: 128000 }]);
    assert.deepEqual(by.openai.models.map(m => m.name), ["GPT-6.2 Sol", "GPT-6 Luna"]);
    assert.deepEqual(by.mistral.models.map(m => m.id), ["mistral-medium-latest"]);
    assert.equal(by.ollama.models[0].vision, true, "Ollama says what can see");
    assert.equal(by.groq.state, "no-key", "a placeholder is not a key");
    assert.equal(by.local.state, "absent");
    assert.equal(seen.find(r => r.who === "gemini").headers["x-goog-api-key"], "g-key");
    assert.equal(seen.find(r => r.who === "anthropic").headers["x-api-key"], "a-key");
});
await test("asks the network once a day, and again after .env changes", async () => {
    await one("models");
    assert.deepEqual([...new Set(seen.map(r => r.who))], ["ollama"], "only the local one is asked again");
    seen.length = 0;
    const later = new Date(Date.now() + 5);
    fs.utimesSync(envFile, later, later);
    mode = "bad-key";
    const { providers } = await one("models");
    assert.match(providers[0].problem, /Google Gemini refused the key: check GEMINI_API_KEY/);
    assert.equal(providers[0].models.length, 0);
    mode = "ok";
    await new Promise(done => setTimeout(done, 20));
    assert.equal((await one("models", { refresh: true })).providers[0].state, "ready");
});

for (const [who, model] of [["gemini", "gemini-3.6-flash"], ["anthropic", "claude-opus-5-6"], ["openai", "gpt-6.2-sol"], ["mistral", "mistral-medium-latest"], ["ollama", "llama3:8b"]])
    await test(`${who}: streams a reply and saves it`, async () => {
        const rows = await call("send", { text: "Hi <there>", model: `${who}:${model}` });
        assert.equal(rows[0].type, "chat");
        assert.equal(rows[0].chat.title, "Hi <there>");
        assert.equal(rows.filter(r => r.type === "delta").map(r => r.text).join(""), "Héllo");
        const reply = rows.at(-1).chat.messages[1];
        assert.equal(rows.at(-1).type, "done");
        assert.equal(reply.text, "Héllo");
        assert.equal(reply.notice, who === "gemini" ? "The reply hit the model's length limit." : "");
        const { chat } = await one("load", { id: rows[0].chat.id });
        assert.equal(chat.messages.length, 2);
        assert.ok(JSON.stringify(seen.at(-1).body).includes("Hyprland"), "the system prompt goes along");
        seen.length = 0;
        await call("send", { id: chat.id, text: "More", model: `${who}:${model}` });
        const body = seen.at(-1).body, list = body.contents || body.input || body.messages.filter(m => m.role !== "system");
        assert.deepEqual(list.map(m => m.role), ["user", who === "gemini" ? "model" : "assistant", "user"]);
    });

await test("retry replaces the reply, and a failed retry gives it back", async () => {
    const id = (await call("send", { text: "Q", model: "openai:gpt-6.2-sol" }))[0].chat.id;
    await call("send", { id, keep: 1, model: "anthropic:claude-opus-5-6" });
    assert.equal((await one("load", { id })).chat.messages[1].name, "Claude Opus 5.6");
    mode = "limit";
    const rows = await call("send", { id, keep: 1, model: "openai:gpt-6.2-sol" });
    assert.match(rows.at(-1).message, /OpenAI says you have reached your limit.*Quota exceeded/);
    assert.equal((await one("load", { id })).chat.messages.length, 2);
});
await test("a failed question is kept, and joined to the next one", async () => {
    mode = "empty";
    const rows = await call("send", { text: "First", model: "mistral:mistral-medium-latest" });
    assert.match(rows.at(-1).message, /empty reply/);
    mode = "ok";
    await call("send", { id: rows[0].chat.id, text: "Second", model: "mistral:mistral-medium-latest" });
    assert.equal(seen.at(-1).body.messages[1].content, "First\n\nSecond");
});
await test("editing drops what came after", async () => {
    const id = (await call("send", { text: "Old", model: "openai:gpt-6.2-sol" }))[0].chat.id;
    const rows = await call("send", { id, keep: 0, text: "New", model: "openai:gpt-6.2-sol" });
    assert.deepEqual(rows.at(-1).chat.messages.map(m => m.text), ["New", "Héllo"]);
    assert.equal(rows.at(-1).chat.title, "New");
});
await test("stop keeps what has arrived", async () => {
    mode = "hang";
    const child = start("send", { text: "Long", model: "mistral:mistral-medium-latest" });
    await new Promise(done => child.on("line", out => { if (out.includes("Partial")) done(); }));
    child.kill("SIGTERM");
    const { rows } = await child.result;
    assert.deepEqual([rows.at(-1).chat.messages[1].text, rows.at(-1).chat.messages[1].notice], ["Partial", "Stopped."]);
});
await test("a reply that breaks off is kept and says so", async () => {
    mode = "drop";
    const rows = await call("send", { text: "Long", model: "mistral:mistral-medium-latest" });
    assert.equal(rows.at(-1).chat.messages[1].text, "Half");
    assert.match(rows.at(-1).chat.messages[1].notice, /broke off/);
});
await test("a missing key and a stopped local server are said plainly", async () => {
    assert.match((await call("send", { text: "x", model: "groq:some" })).at(-1).message, /Add GROQ_API_KEY/);
    assert.match((await call("send", { text: "x", model: "local:some" })).at(-1).message, /Local server is not running/);
});
await test("search looks inside chats and shows where", async () => {
    await call("send", { text: "Bread\nwith a very particular semola flour", model: "openai:gpt-6.2-sol" });
    const { chats } = await one("list", { query: "semola" });
    assert.equal(chats.length, 1);
    assert.match(chats[0].snippet, /semola/);
    await one("delete", { id: chats[0].id });
    assert.equal((await one("list", { query: "semola" })).chats.length, 0);
});
await test("opening resumes the last chat until a new one is asked for", async () => {
    const id = (await call("send", { text: "Resume me", model: "openai:gpt-6.2-sol" }))[0].chat.id;
    const state = await one("open");
    assert.equal(state.chat.id, id);
    assert.equal(state.model, "openai:gpt-6.2-sol");
    await one("new");
    assert.equal((await one("open")).chat, null);
});
await test("a chat id cannot leave the chats folder", async () => {
    for (const id of ["../../.config", "", "a/b/c/d/e"]) {
        const { code, rows } = await start("delete", { id }).result;
        assert.equal(code, 1);
        assert.match(rows[0].error, /No such chat/);
    }
    assert.ok(fs.existsSync(envFile));
});
await test("chats are readable by the user alone", async () => {
    const id = (await call("send", { text: "Private", model: "openai:gpt-6.2-sol" }))[0].chat.id;
    const dir = path.join(home, ".local/share/ai-chat/chats", id);
    assert.equal(fs.statSync(dir).mode & 0o77, 0);
    assert.equal(fs.statSync(path.join(dir, "chat.json")).mode & 0o77, 0);
});
await test("a hidden <think> block never shows, open or closed", () => {
    assert.equal(P.withoutThinking("<thi"), "");
    assert.equal(P.withoutThinking("<think>a"), "");
    assert.equal(P.withoutThinking("<think>a</think>\nb"), "b");
    assert.equal(P.withoutThinking("<b> is a tag"), "<b> is a tag");
    assert.equal(P.withoutThinking("2 < 3"), "2 < 3");
});

if (spawnSync("magick", ["-version"]).status === 0) {
    const picture = path.join(home, "wide.png");
    spawnSync("magick", ["-size", "4000x1000", "xc:red", "-set", "comment", "taken at home", picture]);
    await test("a picture is shrunk, sent to a model that sees, and withheld from one that does not", async () => {
        const { image } = await one("attach", { path: picture });
        const size = spawnSync("magick", ["identify", "-format", "%wx%h %c", image]).stdout.toString();
        assert.equal(size.trim(), "2048x512", "shrunk, and the comment is gone");
        const rows = await call("send", { text: "What?", images: [image], model: "anthropic:claude-opus-5-6" });
        assert.equal(fs.existsSync(image), false, "the draft copy moved into the chat");
        const content = seen.at(-1).body.messages[0].content;
        assert.equal(content[0].source.media_type, "image/png");
        assert.ok(content[0].source.data.length > 50);
        const kept = rows.at(-1).chat.messages[0].images[0];
        assert.ok(fs.existsSync(kept));
        const list = P.turns([{ role: "user", text: "What?", images: [{}] }], false);
        assert.deepEqual(list, [{ role: "user", images: [], text: "[A picture was attached here; you cannot see it.]\n\nWhat?" }]);
        // An edit that keeps the picture sends the same file again.
        const again = await call("send", { id: rows[0].chat.id, keep: 0, text: "And now?", images: [kept], model: "openai:gpt-6.2-sol" });
        assert.equal(again.at(-1).chat.messages[0].images[0], kept);
        assert.match(seen.at(-1).body.input[0].content[0].image_url, /^data:image\/png;base64,/);
        await call("send", { id: rows[0].chat.id, keep: 0, text: "No picture", model: "openai:gpt-6.2-sol" });
        assert.equal(fs.existsSync(kept), false, "a dropped picture is deleted");
    });
    await test("only pictures can be attached, whatever the name says", async () => {
        const fake = path.join(home, "fake.png");
        fs.writeFileSync(fake, "push graphic-context\nviewbox 0 0 1 1\n");
        assert.match((await one("attach", { path: fake })).error, /Only pictures/);
        assert.match((await one("attach", { path: path.join(home, "missing.png") })).error, /could not be read/);
    });
}
server.close();
server.closeAllConnections();
console.log(`\n  AI sidebar helper: ${count} passed`);
