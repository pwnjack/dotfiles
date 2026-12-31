// What the sidebar shows, as pure functions: no I/O and no clock. shell.qml
// runs the helper and passes its answers in; Panel.qml only draws.
//
// Kept inside what Qt's V4 engine runs (see markdown.mjs).

export function parseReply(text) {
    try { return JSON.parse(text); } catch (e) { return { error: "The AI helper did not answer." }; }
}

function words(query) { return String(query || "").toLowerCase().split(/\s+/).filter(word => word); }

// Every model that can be picked now, as { full, name, provider, vision }.
function pickable(providers) {
    const out = [];
    providers.forEach(p => p.models.forEach(m =>
        out.push({ full: p.id + ":" + m.id, name: m.name, id: m.id, provider: p.name, vision: m.vision })));
    return out;
}

// The model a message goes to: the chosen one while its provider can answer,
// otherwise the first there is. `ready` is false until the list has come, and
// `problem` says what to do when nothing can answer.
export function current(providers, wanted) {
    if (!providers) return { full: wanted, name: "", vision: null, ready: false, problem: "" };
    const all = pickable(providers);
    const chosen = all.find(m => m.full === wanted);
    const provider = providers.find(p => p.id === String(wanted).split(":")[0]);
    // Kept although it is not listed: the provider could not be asked just now.
    if (!chosen && provider && provider.state === "error")
        return { full: wanted, name: wanted.slice(wanted.indexOf(":") + 1), vision: null, ready: true, problem: provider.problem };
    const model = chosen || all[0];
    if (!model) return { full: "", name: "No model", vision: null, ready: false, problem: "" };
    return { full: model.full, name: model.name, vision: model.vision, ready: true, problem: "" };
}

// The picker's rows: { kind: "head" | "model" | "note", ... }. Recently used
// models come first; providers without a key share one line at the end.
export function pickerRows(providers, recent, query, selected) {
    if (!providers) return [{ kind: "note", key: "loading", text: "Asking who can answer…" }];
    const all = pickable(providers), wanted = words(query), rows = [];
    const matches = m => wanted.every(word => (m.provider + " " + m.name + " " + m.id).toLowerCase().indexOf(word) >= 0);
    const row = (m, group) => ({ kind: "model", key: group + m.full, full: m.full, text: m.name, selected: m.full === selected,
        detail: group === "recent " ? m.provider : m.vision === false ? "text only" : "" });
    if (!wanted.length) {
        const used = recent.map(full => all.find(m => m.full === full)).filter(m => m);
        if (used.length && all.length > 6) {
            rows.push({ kind: "head", key: "recent", text: "Recent" });
            used.forEach(m => rows.push(row(m, "recent ")));
        }
    }
    providers.forEach(p => {
        const found = pickable([p]).filter(matches);
        const problem = p.problem && !wanted.length ? p.problem : "";
        if (!found.length && !problem) return;
        rows.push({ kind: "head", key: p.id, text: p.name });
        if (problem) rows.push({ kind: "note", key: p.id + " problem", text: problem });
        found.forEach(m => rows.push(row(m, "")));
    });
    if (wanted.length && !rows.length) rows.push({ kind: "note", key: "none", text: "No model matches." });
    if (!wanted.length) {
        const keyless = providers.filter(p => p.state === "no-key");
        const local = providers.filter(p => p.local && p.models.length);
        if (keyless.length) {
            rows.push({ kind: "head", key: "more", text: "More providers" });
            rows.push({ kind: "note", key: "more keys", text: "Add a key to ~/.config/.env and open this list again:\n"
                + keyless.map(p => p.name + "  " + p.key).join("\n") });
        }
        if (!local.length) {
            rows.push({ kind: "head", key: "local", text: "On this computer" });
            rows.push({ kind: "note", key: "local none", text: "Nothing is running. Models you add to Ollama show up here by themselves." });
        }
    }
    return rows;
}

// Saved chats under the day they were last used. now and updated are ms.
export function historyRows(chats, now, query) {
    if (!chats) return [];
    if (!chats.length) return [{ kind: "note", key: "none", text: words(query).length ? "No chat matches." : "Nothing here yet. Every chat is saved by itself." }];
    const start = new Date(now);
    start.setHours(0, 0, 0, 0);
    const label = at => {
        const day = new Date(at);
        day.setHours(0, 0, 0, 0);
        const ago = Math.round((start - day) / 864e5);
        return ago <= 0 ? "Today" : ago === 1 ? "Yesterday" : ago < 7 ? "This week" : ago < 31 ? "This month" : String(day.getFullYear() === start.getFullYear() ? "Earlier this year" : day.getFullYear());
    };
    const rows = [];
    let last = "";
    chats.forEach(chat => {
        const group = label(chat.updated);
        if (group !== last) rows.push({ kind: "head", key: "head " + group, text: group });
        last = group;
        rows.push({ kind: "chat", key: chat.id, id: chat.id, text: chat.title, detail: chat.snippet });
    });
    return rows;
}

// Whether the composer may send, and what stands in the way.
export function sendState(text, images, model, busy, attaching) {
    const filled = /\S/.test(text) || images.length > 0;
    const blind = images.length > 0 && model.vision === false;
    return {
        can: filled && model.ready && !blind && !busy && !attaching,
        hint: blind ? model.name + " cannot see pictures. Pick another model." : "",
    };
}

// A message's identity for the list: a changed one is drawn again, the rest
// keep their place, their selection and their scroll.
export function messageKey(message, index) {
    return index + " " + message.role + " " + (message.at || 0);
}

export function draftFrom(text) {
    const draft = parseReply(text || "{}");
    return {
        text: typeof draft.text === "string" ? draft.text : "",
        images: Array.isArray(draft.images) ? draft.images.filter(image => typeof image === "string") : [],
    };
}

// What a drop or a paste of files offers: local paths only.
export function localFiles(urls) {
    const out = [];
    for (let i = 0; i < urls.length; i++) {
        const url = String(urls[i]);
        if (/^file:\/\/\//.test(url)) out.push(decodeURIComponent(url.slice(7)));
    }
    return out;
}
export function fileUrl(path) { return "file://" + String(path).split("/").map(encodeURIComponent).join("/"); }
