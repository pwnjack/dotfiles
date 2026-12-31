// Saved chats: one folder per chat under ~/.local/share/ai-chat/chats, with
// chat.json and its pictures. Readable by the user alone: a chat is private.
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import crypto from "node:crypto";

const home = process.env.HOME || os.homedir();
export const dataDir = path.join(process.env.XDG_DATA_HOME || path.join(home, ".local/share"), "ai-chat");
export const stateDir = path.join(process.env.XDG_STATE_HOME || path.join(home, ".local/state"), "ai-chat");
export const cacheDir = path.join(process.env.XDG_CACHE_HOME || path.join(home, ".cache"), "ai-chat");
export const configDir = process.env.XDG_CONFIG_HOME || path.join(home, ".config");
export const draftDir = path.join(dataDir, "drafts");
const chatsDir = path.join(dataDir, "chats");

export function makeDir(dir) { fs.mkdirSync(dir, { recursive: true, mode: 0o700 }); }
export function readJson(file, fallback) {
    try { return JSON.parse(fs.readFileSync(file, "utf8")); } catch { return fallback; }
}
// Written beside and renamed, so a crash never leaves half a chat.
export function writeJson(file, value) {
    makeDir(path.dirname(file));
    const next = `${file}.${process.pid}.tmp`;
    fs.writeFileSync(next, JSON.stringify(value), { mode: 0o600 });
    fs.renameSync(next, file);
}

export const newId = () => Date.now().toString(36) + crypto.randomBytes(4).toString("hex");
function chatDir(id) {
    if (!/^[a-z0-9]{6,40}$/.test(id || "")) throw new Error("No such chat.");
    return path.join(chatsDir, id);
}

export function load(id) {
    const chat = readJson(path.join(chatDir(id), "chat.json"), null);
    if (!chat || !Array.isArray(chat.messages)) throw new Error("This chat could not be read.");
    return chat;
}
export function save(chat) {
    const file = path.join(chatDir(chat.id), "chat.json");
    writeJson(file, chat);
    // An edit or a retry may have dropped a message and with it its pictures.
    const used = new Set(chat.messages.flatMap(m => m.images || []));
    for (const name of fs.readdirSync(path.dirname(file)))
        if (/^[0-9a-f]+\.\w+$/.test(name) && !used.has(name)) fs.rmSync(path.join(path.dirname(file), name), { force: true });
}
export function remove(id) { fs.rmSync(chatDir(id), { recursive: true, force: true }); }

// Copies a picture into the chat and returns its name there. One that is in
// the chat already (an edited message's) keeps its name.
export function keepImage(id, file) {
    const dir = chatDir(id);
    if (path.dirname(path.resolve(file)) === dir) return path.basename(file);
    const name = crypto.randomBytes(8).toString("hex") + path.extname(file).toLowerCase();
    makeDir(dir);
    fs.copyFileSync(file, path.join(dir, name));
    fs.chmodSync(path.join(dir, name), 0o600);
    if (path.dirname(path.resolve(file)) === draftDir) fs.rmSync(file, { force: true });
    return name;
}
export const imagePath = (id, name) => path.join(chatDir(id), path.basename(name));

// The chat as the panel draws it, with whole paths to its pictures.
export function view(chat) {
    return { id: chat.id, title: chat.title, messages: chat.messages.map(m =>
        ({ ...m, images: (m.images || []).map(name => imagePath(chat.id, name)) })) };
}

export function titleOf(text) {
    const line = (text || "").trim().split("\n")[0].replace(/\s+/g, " ").trim();
    return !line ? "About a picture" : line.length > 60 ? line.slice(0, 59).trimEnd() + "…" : line;
}

// Newest first. With a query, every word must be somewhere in the chat, and
// `snippet` shows where the first one is when the title does not.
export function list(query) {
    const words = (query || "").toLowerCase().split(/\s+/).filter(Boolean);
    let names = [];
    try { names = fs.readdirSync(chatsDir); } catch { /* nothing saved yet */ }
    const out = [];
    for (const id of names) {
        const chat = readJson(path.join(chatsDir, id, "chat.json"), null);
        if (!chat || !Array.isArray(chat.messages)) continue;
        const body = chat.messages.map(m => m.text || "").join("\n");
        const all = (chat.title + "\n" + body).toLowerCase();
        if (!words.every(word => all.includes(word))) continue;
        let snippet = "";
        if (words.length && !chat.title.toLowerCase().includes(words[0])) {
            const at = Math.max(0, body.toLowerCase().indexOf(words[0]));
            snippet = (at > 24 ? "…" : "") + body.slice(Math.max(0, at - 24), at + 80).replace(/\s+/g, " ").trim();
        }
        out.push({ id: chat.id, title: chat.title, updated: chat.updated || 0, snippet });
    }
    return out.sort((a, b) => b.updated - a.updated);
}
