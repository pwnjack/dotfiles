// The AI services the sidebar can talk to (docs/internals/ai-chat.md). One row
// per provider, and one entry in `wires` per request format: a new provider
// that speaks a known format is one row. Free of I/O: chat.mjs does the
// fetching, and the tests feed recorded answers to the same functions.

// key: the variable in ~/.config/.env. url: replaced by <ID>_BASE_URL there.
// A local provider needs no key and is asked every time the panel opens.
export const PROVIDERS = [
    { id: "gemini", name: "Google Gemini", wire: "gemini", key: "GEMINI_API_KEY", url: "https://generativelanguage.googleapis.com/v1beta" },
    { id: "anthropic", name: "Anthropic", wire: "anthropic", key: "ANTHROPIC_API_KEY", url: "https://api.anthropic.com/v1" },
    { id: "openai", name: "OpenAI", wire: "responses", key: "OPENAI_API_KEY", url: "https://api.openai.com/v1" },
    { id: "mistral", name: "Mistral", wire: "chat", key: "MISTRAL_API_KEY", url: "https://api.mistral.ai/v1" },
    { id: "groq", name: "Groq", wire: "chat", key: "GROQ_API_KEY", url: "https://api.groq.com/openai/v1" },
    { id: "xai", name: "xAI", wire: "chat", key: "XAI_API_KEY", url: "https://api.x.ai/v1" },
    { id: "deepseek", name: "DeepSeek", wire: "chat", key: "DEEPSEEK_API_KEY", url: "https://api.deepseek.com/v1" },
    { id: "openrouter", name: "OpenRouter", wire: "chat", key: "OPENROUTER_API_KEY", url: "https://openrouter.ai/api/v1" },
    { id: "ollama", name: "Ollama", wire: "chat", local: true, url: "http://127.0.0.1:11434/v1" },
    // Any server that speaks OpenAI's chat format: LM Studio, llama.cpp, vLLM.
    { id: "local", name: "Local server", wire: "chat", local: true, url: "" },
];

export const DEFAULT_MODEL = "gemini:gemini-3.6-flash";

const newestFirst = (a, b) => (b.created || 0) - (a.created || 0)
    || b.id.localeCompare(a.id, "en", { numeric: true });

// "gemini-3.6-flash" -> "Gemini 3.6 Flash", for a list that has only ids.
export function prettyName(id) {
    const words = id.split("/").pop().replace(/-(latest|preview)$/, "").split(/[-_]/);
    return words.map(word => /^(gpt|glm|oss)$/i.test(word) ? word.toUpperCase()
        : word.charAt(0).toUpperCase() + word.slice(1)).join(" ").replace(/^GPT /, "GPT-");
}

const NOT_CHAT = /embed|whisper|tts|transcri|audio|speech|realtime|image|imagine|video|moderation|guard|rerank|ocr|dall-e|sora|orpheus|robotics|computer-use|deep-research|instruct-|babbage|davinci|-live|search-(api|preview)/i;

// A provider's answer to "which models do you have", as
// { id, name, vision, max }: vision is true, false or null (not said), max the
// longest reply in tokens or null.
export function parseModels(provider, body) {
    if (provider.wire === "gemini") {
        return (body.models || [])
            .filter(m => (m.supportedGenerationMethods || []).includes("generateContent"))
            .map(m => ({ id: m.name.replace(/^models\//, ""), name: m.displayName, vision: true, max: m.outputTokenLimit || null }))
            .filter(m => /^gemini-/.test(m.id) && !NOT_CHAT.test(m.id))
            .sort(newestFirst).map(finish);
    }
    let rows = (body.data || body.models || []).filter(m => m && typeof m.id === "string" && !NOT_CHAT.test(m.id));
    if (provider.wire === "anthropic") {
        return rows.map(m => finish({
            id: m.id, name: m.display_name, max: m.max_tokens || null,
            vision: m.capabilities?.image_input ? m.capabilities.image_input.supported === true : null,
        }));
    }
    // Only the names a person would pick: OpenAI lists a dated copy of each
    // model and Mistral every alias.
    if (provider.id === "openai") rows = rows.filter(m => /^(gpt-|chatgpt-|o\d)/.test(m.id) && !/-\d{4}-\d{2}-\d{2}$|-\d{4}$/.test(m.id));
    if (provider.id === "mistral") {
        rows = rows.filter(m => m.capabilities?.completion_chat !== false);
        if (rows.some(m => /-latest$/.test(m.id))) rows = rows.filter(m => /-latest$/.test(m.id));
        rows = rows.filter((m, i) => rows.findIndex(other => other.id === m.id) === i);
    }
    if (provider.id === "groq") rows = rows.filter(m => m.active !== false);
    if (provider.id === "openrouter") rows = rows.filter(m => (m.architecture?.output_modalities || ["text"]).includes("text"));
    return rows.sort(newestFirst).map(m => finish({
        id: m.id, name: m.name, max: null,
        vision: typeof m.capabilities?.vision === "boolean" ? m.capabilities.vision
            : Array.isArray(m.architecture?.input_modalities) ? m.architecture.input_modalities.includes("image")
            : provider.id === "openai" ? true : null,
    }));
}
function finish(m) {
    return { id: m.id, name: m.name && m.name !== m.id ? m.name : prettyName(m.id), vision: m.vision, max: m.max };
}

export function modelsRequest(provider, url, key) {
    const query = { gemini: "?pageSize=1000", anthropic: "?limit=1000" }[provider.wire] || "";
    return { url: `${url}/models${query}`, headers: auth(provider, key) };
}
function auth(provider, key) {
    if (provider.wire === "gemini") return { "x-goog-api-key": key };
    if (provider.wire === "anthropic") return { "x-api-key": key, "anthropic-version": "2026-10-21" };
    return key ? { authorization: `Bearer ${key}` } : {};
}

// What goes to the model: turns of { role, text, images: [{ mime, data }] },
// the roles alternating. A question that never got an answer is joined to the
// next one, and a model that cannot see gets a note where a picture was.
export function turns(messages, vision) {
    const out = [];
    for (const m of messages) {
        const images = vision === false ? [] : m.images || [];
        const lost = vision === false && m.images?.length ? "[A picture was attached here; you cannot see it.]" : "";
        const text = [lost, m.text].filter(Boolean).join("\n\n");
        const last = out.at(-1);
        if (last && last.role === m.role) {
            last.text = [last.text, text].filter(Boolean).join("\n\n");
            last.images = last.images.concat(images);
        } else out.push({ role: m.role, text, images });
    }
    return out;
}

const dataUrl = image => `data:${image.mime};base64,${image.data}`;
const parts = (turn, image, text) => [...turn.images.map(image), ...(turn.text ? [text(turn.text)] : [])];

// event(data) reads one parsed `data:` line: { text } to add, { notice } when
// the reply ended early, { error } when it failed, or null.
const wires = {
    gemini: {
        path: model => `/models/${encodeURIComponent(model.id)}:streamGenerateContent?alt=sse`,
        body: (model, system, list) => ({
            systemInstruction: { parts: [{ text: system }] },
            contents: list.map(t => ({
                role: t.role === "user" ? "user" : "model",
                parts: parts(t, i => ({ inlineData: { mimeType: i.mime, data: i.data } }), text => ({ text })),
            })),
        }),
        event(data) {
            if (data.error) return { error: data.error.message };
            if (data.promptFeedback?.blockReason) return { error: "Gemini declined to answer this." };
            const candidate = data.candidates?.[0];
            if (!candidate) return null;
            const text = (candidate.content?.parts || []).filter(p => !p.thought).map(p => p.text || "").join("");
            const reason = candidate.finishReason;
            return { text, notice: !reason || reason === "STOP" ? "" : reason === "MAX_TOKENS" ? CUT : DECLINED };
        },
    },
    anthropic: {
        path: () => "/messages",
        body: (model, system, list) => ({
            model: model.id, max_tokens: Math.min(64000, model.max || 64000), stream: true, system,
            cache_control: { type: "ephemeral" },
            messages: list.map(t => ({
                role: t.role,
                content: parts(t, i => ({ type: "image", source: { type: "base64", media_type: i.mime, data: i.data } }), text => ({ type: "text", text })),
            })),
        }),
        event(data) {
            if (data.type === "error") return { error: data.error?.message || "Anthropic reported an error." };
            if (data.type === "content_block_delta" && data.delta?.type === "text_delta") return { text: data.delta.text };
            if (data.type === "message_delta") {
                const reason = data.delta?.stop_reason;
                return { notice: reason === "refusal" ? DECLINED : reason === "max_tokens" || reason === "model_context_window_exceeded" ? CUT : "" };
            }
            return null;
        },
    },
    responses: {
        path: () => "/responses",
        body: (model, system, list) => ({
            model: model.id, instructions: system, stream: true, store: false,
            input: list.map(t => ({
                role: t.role,
                content: parts(t, i => ({ type: "input_image", image_url: dataUrl(i) }),
                    text => ({ type: t.role === "user" ? "input_text" : "output_text", text })),
            })),
        }),
        event(data) {
            if (data.type === "response.output_text.delta" || data.type === "response.refusal.delta") return { text: data.delta };
            if (data.type === "error") return { error: data.message || data.error?.message || "OpenAI reported an error." };
            if (data.type === "response.failed") return { error: data.response?.error?.message || "OpenAI could not answer." };
            if (data.type === "response.incomplete") return { notice: data.response?.incomplete_details?.reason === "content_filter" ? DECLINED : CUT };
            return null;
        },
    },
    chat: {
        path: () => "/chat/completions",
        body: (model, system, list) => ({
            model: model.id, stream: true,
            messages: [{ role: "system", content: system }].concat(list.map(t => ({
                role: t.role,
                content: t.images.length ? parts(t, i => ({ type: "image_url", image_url: { url: dataUrl(i) } }), text => ({ type: "text", text })) : t.text,
            }))),
        }),
        event(data) {
            if (data.error) return { error: data.error.message || String(data.error) };
            const choice = data.choices?.[0];
            if (!choice) return null;
            const content = choice.delta?.content;
            // Mistral's reasoning models send a list of parts, thinking included.
            const text = Array.isArray(content) ? content.filter(p => p.type === "text").map(p => p.text).join("") : content || "";
            return { text, notice: choice.finish_reason === "length" ? CUT : choice.finish_reason === "content_filter" ? DECLINED : "" };
        },
    },
};
const CUT = "The reply hit the model's length limit.";
const DECLINED = "The model declined to continue.";

export function chatRequest(provider, url, key, model, system, list) {
    const wire = wires[provider.wire];
    return {
        url: url + wire.path(model),
        headers: { "content-type": "application/json", ...auth(provider, key) },
        body: JSON.stringify(wire.body(model, system, list)),
    };
}
export const readEvent = (provider, data) => wires[provider.wire].event(data);

// Local reasoning models open with <think>...</think> in the reply itself.
// Nothing of it is shown, not even while the block is still open.
export function withoutThinking(text) {
    const start = text.trimStart();
    if (!start) return "";
    if ("<think>".startsWith(start.slice(0, 7)) && start.length < 7) return "";
    if (!start.startsWith("<think>")) return text;
    const end = start.indexOf("</think>");
    return end < 0 ? "" : start.slice(end + 8).trimStart();
}

// A failed request in words a person can act on.
export function explain(provider, status, detail) {
    const said = detail ? ` (${detail})` : "";
    if (status === 401 || status === 403 || /api key not valid|invalid api key|incorrect api key/i.test(detail))
        return `${provider.name} refused the key${provider.key ? `: check ${provider.key} in ~/.config/.env` : ""}.${said}`;
    if (status === 402) return `${provider.name} wants payment: check your balance there.${said}`;
    if (status === 404) return `${provider.name} does not have this model any more: pick another.${said}`;
    if (status === 413) return `This chat is too big for ${provider.name}: start a new one, or send fewer pictures.${said}`;
    if (status === 429) return `${provider.name} says you have reached your limit: wait a little, or pick another model.${said}`;
    if (status >= 500) return `${provider.name} is having trouble: try again in a moment.${said}`;
    return `${provider.name} could not answer.${said || ` (HTTP ${status})`}`;
}
