#!/usr/bin/env node
// The AI sidebar's helper (docs/internals/ai-chat.md): the only thing that
// talks to an AI service, reads the keys, and reads or writes saved chats.
//
//   chat.mjs open              the last chat and the chosen model
//   chat.mjs models            who can answer: {"refresh":true} skips the cache
//   chat.mjs model             remember {"model"} as the chosen one
//   chat.mjs list              saved chats, newest first; {"query"} searches
//   chat.mjs load | delete     {"id"}
//   chat.mjs new               do not reopen the last chat
//   chat.mjs attach            {"path"} -> a cleaned, shrunk copy to send
//   chat.mjs paste             the clipboard's picture, or {"none":true}
//   chat.mjs capture           a part of the screen you drag over, or {"none":true}
//   chat.mjs send              {"id","keep","text","images","model"}: one JSON
//                              line per event: chat, delta, then done or error
//
// Every command takes one line of JSON on stdin, so what you type never shows
// in a process list, and prints JSON. A failure prints {"error"} and exits 1.
import fs from "node:fs";
import path from "node:path";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { fileURLToPath } from "node:url";
import * as P from "./providers.mjs";
import * as S from "./store.mjs";

const run = promisify(execFile);
const here = path.dirname(fileURLToPath(import.meta.url));
const stateFile = path.join(S.stateDir, "state.json");
const envFile = path.join(S.configDir, ".env");
const cacheFile = path.join(S.cacheDir, "models.json");
const DAY = 24 * 3600 * 1000;
const RESUME = 8 * 3600 * 1000;   // a chat older than this is not reopened by itself
const IMAGE_SIDE = 2048;          // no service looks at more
const IMAGE_BYTES = 3.5e6;        // Anthropic takes 5 MB once encoded

const say = value => process.stdout.write(JSON.stringify(value) + "\n");
// One line: the panel keeps the pipe open.
async function input() {
    let text = "";
    process.stdin.setEncoding("utf8");
    for await (const chunk of process.stdin) {
        text += chunk;
        if (chunk.includes("\n")) break;
    }
    return text.trim() ? JSON.parse(text) : {};
}

// .env as fish/config.fish reads it; a key there wins over the environment.
function settings() {
    const env = { ...process.env };
    let text = "";
    try { text = fs.readFileSync(envFile, "utf8"); } catch { /* no keys yet */ }
    for (const line of text.split("\n")) {
        const match = /^\s*(?:export\s+)?([A-Za-z_]\w*)\s*=(.*)$/.exec(line);
        if (match) env[match[1]] = match[2].trim().replace(/^["']+|["']+$/g, "");
    }
    return env;
}
// .env.example's placeholders ("your-gemini-api-key-here") are not keys.
const keyOf = (provider, env) => {
    const key = provider.key ? env[provider.key] || "" : "";
    return /your-(\w+-)*key-here/.test(key) ? "" : key;
};
const urlOf = (provider, env) => (env[`${provider.id.toUpperCase()}_BASE_URL`] || provider.url).replace(/\/+$/, "");

async function ask(provider, request, options) {
    let response;
    try { response = await fetch(request.url, { headers: request.headers, ...options }); }
    catch (error) {
        if (error.name === "AbortError") throw error;
        throw new Error(error.name === "TimeoutError" ? `${provider.name} did not answer in time.`
            : provider.local ? `${provider.name} is not running.` : `Cannot reach ${provider.name}: check your connection.`);
    }
    if (response.ok) return response;
    let detail = "";
    try {
        const body = JSON.parse(await response.text());
        const error = (Array.isArray(body) ? body[0] : body)?.error ?? body;
        detail = typeof error === "string" ? error : error?.message || body?.message || body?.detail || "";
        if (typeof detail !== "string") detail = JSON.stringify(detail);
    } catch { /* an HTML error page says nothing useful */ }
    throw new Error(P.explain(provider, response.status, detail.replace(/\s+/g, " ").trim().slice(0, 300)));
}

async function listModels(provider, env) {
    const response = await ask(provider, P.modelsRequest(provider, urlOf(provider, env), keyOf(provider, env)),
        { signal: AbortSignal.timeout(provider.local ? 1500 : 10000) });
    const models = P.parseModels(provider, await response.json());
    if (provider.id === "ollama") {
        // Only Ollama's own API says whether a model can see.
        const base = urlOf(provider, env).replace(/\/v1$/, "");
        await Promise.all(models.map(async model => {
            try {
                const answer = await fetch(`${base}/api/show`, { method: "POST", body: JSON.stringify({ model: model.id }), signal: AbortSignal.timeout(1500) });
                const can = (await answer.json()).capabilities;
                if (Array.isArray(can)) model.vision = can.includes("vision");
            } catch { /* not said */ }
        }));
    }
    return models;
}

// state: ready, no-key, absent (a local one that is not running) or error.
async function models({ refresh } = {}) {
    const env = settings();
    let changed = 0;
    try { changed = fs.statSync(envFile).mtimeMs; } catch { /* no .env */ }
    const cache = S.readJson(cacheFile, {});
    const providers = await Promise.all(P.PROVIDERS.map(async provider => {
        const row = { id: provider.id, name: provider.name, key: provider.key || "", local: !!provider.local, state: "ready", problem: "", models: [] };
        if (provider.key && !keyOf(provider, env)) return { ...row, state: "no-key" };
        if (!urlOf(provider, env)) return { ...row, state: "absent" };
        const known = cache[provider.id];
        const fresh = known && known.at > changed && Date.now() - known.at < DAY;
        if (fresh && !refresh && !provider.local) return { ...row, models: known.models };
        try {
            const list = await listModels(provider, env);
            if (!list.length && !provider.local) throw new Error(`${provider.name} lists no chat models for this key.`);
            cache[provider.id] = { at: Date.now(), models: list };
            return { ...row, models: list };
        } catch (error) {
            if (provider.local) return { ...row, state: "absent" };
            // A refused key must not hide behind yesterday's list, but a
            // train tunnel may.
            const old = known && known.at > changed ? known.models : [];
            return { ...row, state: old.length ? "ready" : "error", problem: error.message, models: old };
        }
    }));
    S.writeJson(cacheFile, cache);
    return providers;
}

// "gemini:gemini-3.6-flash" -> its provider and what is known about the model.
function findModel(full) {
    const at = (full || "").indexOf(":");
    const provider = P.PROVIDERS.find(p => p.id === full.slice(0, at));
    if (!provider) throw new Error("Pick a model first.");
    const id = full.slice(at + 1);
    const known = S.readJson(cacheFile, {})[provider.id]?.models?.find(m => m.id === id);
    return { provider, model: known || { id, name: P.prettyName(id), vision: null, max: null } };
}

function setState(change) { S.writeJson(stateFile, { ...S.readJson(stateFile, {}), ...change }); }

function open() {
    // Pictures that were attached and never sent.
    try {
        for (const name of fs.readdirSync(S.draftDir)) {
            const file = path.join(S.draftDir, name);
            if (Date.now() - fs.statSync(file).mtimeMs > 7 * DAY) fs.rmSync(file, { force: true });
        }
    } catch { /* none */ }
    const state = S.readJson(stateFile, {});
    let chat = null;
    try {
        const last = S.load(state.last);
        if (Date.now() - last.updated < RESUME) chat = S.view(last);
    } catch { /* none, or deleted */ }
    return { model: state.model || P.DEFAULT_MODEL, recent: state.recent || [], chat };
}

const TYPES = [
    ["png", b => b.subarray(0, 4).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47]))],
    ["jpeg", b => b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff],
    ["gif", b => b.subarray(0, 4).toString("latin1") === "GIF8"],
    ["webp", b => b.subarray(0, 4).toString("latin1") === "RIFF" && b.subarray(8, 12).toString("latin1") === "WEBP"],
    ["avif", b => b.subarray(4, 12).toString("latin1") === "ftypavif"],
    ["heic", b => /^ftyp(heic|heix|mif1)$/.test(b.subarray(4, 12).toString("latin1"))],
    ["bmp", b => b.subarray(0, 2).toString("latin1") === "BM"],
];
const MIME = { ".png": "image/png", ".jpg": "image/jpeg", ".gif": "image/gif", ".webp": "image/webp" };

// A copy without its metadata (a photo says where it was taken), upright, and
// no bigger than a service will look at. The type comes from the bytes, and
// ImageMagick is told it, so a file's name can never choose a decoder.
async function attach(file) {
    const head = Buffer.alloc(16);
    let size;
    try {
        const fd = fs.openSync(file, fs.constants.O_RDONLY | fs.constants.O_NONBLOCK);
        try { fs.readSync(fd, head, 0, 16, 0); size = fs.fstatSync(fd).size; } finally { fs.closeSync(fd); }
    } catch { throw new Error("This file could not be read."); }
    const type = TYPES.find(([, is]) => is(head))?.[0];
    if (!type) throw new Error("Only pictures can be attached for now.");
    S.makeDir(S.draftDir);
    const base = path.join(S.draftDir, S.newId());
    const photo = ["jpeg", "heic", "avif"].includes(type);
    const convert = async (out, extra) => {
        await run("magick", [`${type}:${path.resolve(file)}[0]`, "-auto-orient", "-resize", `${IMAGE_SIDE}x${IMAGE_SIDE}>`, "-strip", ...extra, out],
            { timeout: 30000 });
        fs.chmodSync(out, 0o600);
        return out;
    };
    try {
        let out = await convert(photo ? `${base}.jpg` : `${base}.png`, photo ? ["-quality", "90"] : []);
        if (fs.statSync(out).size > IMAGE_BYTES) {
            fs.rmSync(out);
            out = await convert(`${base}.jpg`, ["-background", "white", "-flatten", "-quality", "82"]);
        }
        return out;
    } catch (error) {
        if (error.code !== "ENOENT") throw new Error("This picture could not be opened.");
        const ext = { png: ".png", jpeg: ".jpg", gif: ".gif", webp: ".webp" }[type];
        if (!ext || size > IMAGE_BYTES) throw new Error("Install imagemagick to attach this picture.");
        fs.copyFileSync(file, base + ext);
        fs.chmodSync(base + ext, 0o600);
        return base + ext;
    }
}

// Raw picture bytes from another tool, through attach().
async function fromBytes(command, args, options) {
    const { stdout } = await run(command, args, { encoding: "buffer", maxBuffer: 200e6, ...options });
    if (!stdout.length) return { none: true };
    S.makeDir(S.draftDir);
    const raw = path.join(S.draftDir, `${S.newId()}.raw`);
    try {
        fs.writeFileSync(raw, stdout, { mode: 0o600 });
        return { image: await attach(raw) };
    } finally { fs.rmSync(raw, { force: true }); }
}

// A cancelled selection writes nothing, and hyprshot's exit status says little.
async function capture() {
    try { return await fromBytes(path.join(S.configDir, "scripts/hyprland/screenshot.sh"), ["region", "--stdout"]); }
    catch (error) {
        if (typeof error.code === "number") return { none: true };
        throw error;
    }
}

async function paste() {
    let types = "";
    try { types = (await run("wl-paste", ["--list-types"], { timeout: 3000 })).stdout; } catch { return { none: true }; }
    // Text wins: a copied spreadsheet cell or web paragraph offers a picture too.
    if (/^(text\/plain|UTF8_STRING|STRING)/m.test(types)) return { none: true };
    const type = ["image/png", "image/jpeg", "image/webp", "image/bmp"].find(t => types.split("\n").includes(t));
    if (!type) return { none: true };
    return fromBytes("wl-paste", ["--type", type], { timeout: 10000 });
}

// The `data:` lines of a server-sent event stream, parsed.
async function* events(response) {
    const decoder = new TextDecoder();
    let rest = "";
    const read = function* (lines) {
        for (const line of lines) {
            const data = /^data: ?(.*)$/.exec(line.replace(/\r$/, ""))?.[1];
            if (data && data !== "[DONE]") yield JSON.parse(data);
        }
    };
    for await (const chunk of response.body) {
        const lines = (rest + decoder.decode(chunk, { stream: true })).split("\n");
        rest = lines.pop();
        yield* read(lines);
    }
    yield* read([rest]);
}

async function send({ id, keep, text, images, model: full }) {
    const env = settings();
    const { provider, model } = findModel(full);
    const chat = id ? S.load(id) : { id: S.newId(), title: "", created: Date.now(), messages: [] };
    const before = chat.messages;
    if (Number.isInteger(keep)) chat.messages = chat.messages.slice(0, keep);
    if (text || images?.length)
        chat.messages.push({ role: "user", text: text || "", images: (images || []).map(file => S.keepImage(chat.id, file)), at: Date.now() });
    if (chat.messages.at(-1)?.role !== "user") throw new Error("There is nothing to answer.");
    if (!chat.title || chat.messages.length === 1) chat.title = S.titleOf(chat.messages[0].text);
    const store = () => { chat.updated = Date.now(); S.save(chat); };
    store();
    const state = S.readJson(stateFile, {});
    setState({ last: chat.id, model: full, recent: [full, ...(state.recent || []).filter(m => m !== full)].slice(0, 4) });
    say({ type: "chat", chat: S.view(chat) });

    // Stop is SIGTERM: what has arrived is kept.
    const stop = new AbortController();
    process.on("SIGTERM", () => stop.abort());
    let raw = "", shown = "", notice = "", failure = "";
    try {
        if (provider.key && !keyOf(provider, env)) throw new Error(`Add ${provider.key} to ~/.config/.env to use ${provider.name}.`);
        const history = chat.messages.map(m => ({
            role: m.role, text: m.text,
            images: model.vision === false ? m.images : (m.images || []).flatMap(name => {
                try { return [{ mime: MIME[path.extname(name)] || "image/png", data: fs.readFileSync(S.imagePath(chat.id, name)).toString("base64") }]; }
                catch { return []; }
            }),
        }));
        const request = P.chatRequest(provider, urlOf(provider, env), keyOf(provider, env), model,
            fs.readFileSync(path.join(here, "prompt.md"), "utf8"), P.turns(history, model.vision));
        const response = await ask(provider, request, { method: "POST", body: request.body, signal: stop.signal });
        for await (const data of events(response)) {
            const event = P.readEvent(provider, data);
            if (!event) continue;
            if (event.error) throw new Error(`${provider.name}: ${event.error}`);
            if (event.notice) notice = event.notice;
            if (!event.text) continue;
            raw += event.text;
            const visible = P.withoutThinking(raw);
            if (visible.length > shown.length) say({ type: "delta", text: visible.slice(shown.length) });
            shown = visible;
        }
        if (!shown) throw new Error(notice || `${provider.name} sent an empty reply.`);
    } catch (error) {
        if (stop.signal.aborted) notice = "Stopped.";
        else if (error instanceof TypeError || error instanceof SyntaxError) failure = `The connection to ${provider.name} broke off.`;
        else failure = error.message;
    }
    if (shown) {
        // A reply that broke off half way is kept, and says so.
        chat.messages.push({ role: "assistant", text: shown, model: full, name: model.name, notice: failure || notice, at: Date.now() });
        store();
        say({ type: "done", chat: S.view(chat) });
    } else {
        // A retry that brings nothing gives the old reply back.
        if (!text && !images?.length && before.length > chat.messages.length) { chat.messages = before; store(); }
        say({ type: "error", message: failure || notice, chat: S.view(chat) });
    }
}

const commands = {
    open: async () => say(open()),
    models: async args => say({ providers: await models(args) }),
    model: async ({ model }) => { findModel(model); setState({ model }); say({}); },
    list: async ({ query }) => say({ chats: S.list(query) }),
    load: async ({ id }) => { const chat = S.load(id); setState({ last: id }); say({ chat: S.view(chat) }); },
    new: async () => { setState({ last: "" }); say({}); },
    delete: async ({ id }) => { S.remove(id); say({}); },
    attach: async ({ path: file }) => say({ image: await attach(file) }),
    paste: async () => say(await paste()),
    capture: async () => say(await capture()),
    send,
};

const command = commands[process.argv[2]];
if (!command || process.argv.length !== 3) {
    console.error(`usage: chat.mjs ${Object.keys(commands).join("|")} < json`);
    process.exit(2);
}
try { await command(await input()); }
catch (error) {
    say({ type: "error", error: error.message, message: error.message });
    process.exitCode = 1;
}
