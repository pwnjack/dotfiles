// The search bar's decisions, free of QML and I/O so Node can test them: how
// a row is matched and ranked, which groups are shown in which order, what
// counts as a sum, and how each source's raw output becomes rows.
//
// A row is a plain object:
//   key       identity across refreshes, "<kind>:<id>"
//   kind      app | window | action | setting | file | clip | wipe | emoji | sum | web
//   group     the heading it is listed under
//   title, detail, keys (keycaps), glyph (hex code point) or icon (theme name)
//   words     extra text that matches but is not shown
// plus whatever its kind needs to run (entry, address, run, page, path, line).

export const SECTIONS = [
    { id: "all", title: "All", hint: "Search or calculate" },
    { id: "apps", title: "Apps", hint: "Search apps" },
    { id: "windows", title: "Windows", hint: "Search open windows" },
    { id: "files", title: "Files", hint: "Search files in your home folder" },
    { id: "clipboard", title: "Clipboard", hint: "Search clipboard history" },
    { id: "emoji", title: "Emoji", hint: "Search emoji" },
    { id: "actions", title: "Actions", hint: "Search actions and settings" },
]
// Rows a section draws at most, and how many each group gets on the All page.
export const MAX_ROWS = 200
// From here up the title itself was hit, at the start of a word.
const STRONG = 65
const ALL_LIMIT = { apps: 6, windows: 5, actions: 5, clipboard: 3, emoji: 3, files: 6 }
// Files are searched by a program, so nothing is asked of it for one letter.
export const FILE_MIN = 2

export function sectionId(name) {
    return SECTIONS.some(section => section.id === name) ? name : "all"
}
export function stepSection(id, step) {
    const at = SECTIONS.findIndex(section => section.id === id)
    return SECTIONS[(at + step + SECTIONS.length) % SECTIONS.length].id
}

// ---- matching

export function fold(text) {
    return String(text || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
}
export function wordsOf(query) {
    return fold(query).split(/\s+/).filter(Boolean)
}
function startsWord(text, word) {
    for (let at = text.indexOf(word); at >= 0; at = text.indexOf(word, at + 1))
        if (at === 0 || !/[\p{L}\p{N}]/u.test(text[at - 1])) return true
    return false
}
function initials(text) {
    return text.split(/[^\p{L}\p{N}]+/u).map(word => word[0] || "").join("")
}

// 0 = no match, up to 100 = the query is the title. Every word has to match
// somewhere; what decides the rank is how the title was hit.
export function score(query, title, extra) {
    const words = wordsOf(query)
    if (!words.length) return 1
    const name = fold(title)
    const whole = words.join(" ")
    if (name === whole) return 100
    if (name.startsWith(whole)) return 90
    if (words.every(word => startsWord(name, word))) return 75
    if (words.length === 1 && whole.length > 1 && initials(name).startsWith(whole)) return 65
    if (words.every(word => name.includes(word))) return 50
    const all = name + " " + fold(extra)
    if (words.every(word => startsWord(all, word))) return 35
    return words.every(word => all.includes(word)) && whole.length > 2 ? 15 : 0
}

// What was used often, and lately, rises: at most 20 points, so it settles
// ties between similar matches and never beats a clearly better one.
export function habit(usage, key, now) {
    const used = usage[key]
    if (!used) return 0
    const days = (now - used.last) / 86400000
    const fresh = days < 4 ? 1 : days < 14 ? 0.7 : days < 31 ? 0.5 : days < 90 ? 0.25 : 0.1
    return Math.min(20, 6 * Math.log2(1 + used.count)) * fresh
}
export function remember(usage, key, now) {
    const next = Object.assign({}, usage)
    next[key] = { count: (next[key]?.count || 0) + 1, last: now }
    // Uninstalled apps would stay for ever: keep the 200 latest.
    const keep = Object.keys(next).sort((a, b) => next[b].last - next[a].last).slice(0, 200)
    // A loop: Object.fromEntries throws a TypeError in the QML engine.
    const out = {}
    for (const name of keep) out[name] = next[name]
    return out
}
export function parseUsage(text) {
    const out = {}
    try {
        const raw = JSON.parse(text)
        for (const key of Object.keys(raw || {}))
            if (raw[key]?.count > 0 && raw[key].last > 0) out[key] = { count: raw[key].count, last: raw[key].last }
    } catch (error) { /* first run, or a damaged file: start again */ }
    return out
}

// Best first; equal ones keep the order the source gave them. The index settles
// ties because the QML engine's sort is not stable.
function byPoints(scored) {
    scored.forEach((item, index) => { item.index = index })
    return scored.sort((a, b) => b.points - a.points || a.index - b.index)
}
export function rank(rows, query, usage, now) {
    const scored = []
    for (const row of rows) {
        const base = score(query, row.title, row.words)
        if (base) scored.push({ row, points: base + habit(usage, row.key, now) - (row.lower || 0) })
    }
    return byPoints(scored)
}

// ---- sources

export function appRows(entries) {
    const rows = []
    for (const entry of entries) {
        const extra = [entry.genericName, entry.comment, (entry.keywords || []).join(" "), entry.id].join(" ")
        rows.push({ key: "app:" + entry.id, kind: "app", group: "Apps", title: entry.name,
            detail: entry.genericName || entry.comment || "", icon: entry.icon || "", words: extra, entry })
        // "New Private Window" and the like: found by name, listed after the app.
        for (const action of entry.actions || [])
            rows.push({ key: "app:" + entry.id + ":" + action.id, kind: "app", group: "Apps", title: action.name,
                detail: entry.name, icon: action.icon || entry.icon || "", words: entry.name, entry: action, parent: entry, lower: 10 })
    }
    return rows.sort((a, b) => a.title.localeCompare(b.title))
}

// `hyprctl clients -j`, most recently focused first; the focused one goes
// last, since that is where the user already is.
export function windowRows(text) {
    let clients
    try { clients = JSON.parse(text) } catch (error) { return [] }
    if (!Array.isArray(clients)) return []
    const order = client => client.focusHistoryID === 0 ? Infinity : client.focusHistoryID
    return clients.filter(client => client.mapped !== false && /^0x[0-9a-f]+$/.test(client.address) && (client.title || client.class))
        .sort((a, b) => order(a) - order(b))
        .map(client => {
            const place = String(client.workspace?.name ?? "")
            return { key: "window:" + client.address, kind: "window", group: "Windows", title: client.title || client.class,
                detail: client.class + (place.startsWith("special") ? " · hidden" : place ? " · workspace " + place : ""),
                icon: client.class, words: client.class, address: client.address }
        })
}

// Words people type for the power menu's entries, which have no bind of their own.
const ALSO = { "Power menu": "shut down shutdown reboot restart log out logout suspend sleep power off spegni riavvia" }

// The keybindings that can run by themselves (keybinds-sheet.sh leaves `run`
// out of the rest), then the settings pages and rows.
export function actionRows(sheet, catalog) {
    const rows = []
    const seen = new Set()
    for (const section of sheet?.sections || [])
        for (const row of section.rows) {
            // A media key can repeat a shortcut's label; the bar need not open itself.
            if (!row.run || seen.has(row.label) || /search-bar\.sh"\)$/.test(row.run)) continue
            seen.add(row.label)
            rows.push({ key: "action:" + row.label, kind: "action", group: "Actions", title: row.label,
                detail: section.name, keys: row.keys, glyph: "f0633", words: ALSO[row.label] || "", run: row.run })
        }
    const pages = {}
    for (const page of catalog?.categories || []) {
        pages[page.id] = page
        rows.push({ key: "setting:" + page.id, kind: "setting", group: "Actions", title: page.title + " settings",
            detail: "Settings", glyph: page.icon || "f0493", words: "settings", page: page.id, lower: 5 })
    }
    for (const row of catalog?.rows || [])
        if (pages[row.category]) rows.push({ key: "setting:" + row.id, kind: "setting", group: "Actions", title: row.title,
            detail: "Settings › " + pages[row.category].title, glyph: pages[row.category].icon || "f0493",
            words: "settings " + (row.keywords || []).join(" "), page: row.category, lower: 12 })
    return rows
}

// NUL-separated paths; a folder ends in "/".
export function fileRows(text, home) {
    return text.split("\0").filter(Boolean).map(path => {
        const folder = path.endsWith("/")
        const clean = folder ? path.slice(0, -1) : path
        const cut = clean.lastIndexOf("/")
        const parent = clean.slice(0, cut) || "/"
        return { key: "file:" + clean, kind: "file", group: "Files", title: clean.slice(cut + 1),
            detail: parent === home ? "~" : parent.startsWith(home + "/") ? "~" + parent.slice(home.length) : parent,
            glyph: folder ? "f024b" : fileGlyph(clean), words: clean.slice(home.length), path: clean, folder }
    })
}
function fileGlyph(path) {
    const ext = path.slice(path.lastIndexOf(".") + 1).toLowerCase()
    if (/^(png|jpe?g|gif|webp|svg|avif|heic|bmp|xcf)$/.test(ext)) return "f021f"
    if (/^(mp4|mkv|webm|mov|avi)$/.test(ext)) return "f022b"
    if (/^(mp3|flac|ogg|opus|wav|m4a)$/.test(ext)) return "f0223"
    if (ext === "pdf") return "f0226"
    if (/^(zip|tar|gz|zst|xz|7z|rar)$/.test(ext)) return "f05c4"
    return "f0219"
}
// Among equal matches the shallower path wins: ~/Documents/cv.pdf before a
// copy eight folders down.
export function rankFiles(rows, query) {
    return byPoints(rank(rows, query, {}, 0)
        .map(item => ({ row: item.row, points: item.points - Math.min(12, item.row.path.split("/").length) })))
}

// `cliphist list`: an id, a tab, then a one-line preview.
export function clipRows(text) {
    const rows = []
    for (const line of text.split("\n")) {
        const tab = line.indexOf("\t")
        if (tab < 1) continue
        const preview = line.slice(tab + 1)
        const image = preview.match(/^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/)
        rows.push({ key: "clip:" + line.slice(0, tab), kind: "clip", group: "Clipboard", line, image: !!image,
            title: image ? "Image, " + image[3] + " × " + image[4] : preview.trim() || "(blank)",
            detail: image ? image[2].toUpperCase() + ", " + image[1] : "", glyph: image ? "f021f" : "f014c",
            words: image ? "image picture " + image[2] : "" })
    }
    return rows
}
export const WIPE = { key: "wipe:clipboard", kind: "wipe", group: "Clipboard", title: "Clear clipboard history",
    detail: "Forgets every entry", glyph: "f0a7a", words: "delete wipe empty" }

// emoji.txt, rofi-emoji's table: emoji, group, subgroup, name, keywords, tab-separated.
// The skin tone variants are left out: five of every gesture bury the rest.
export function emojiRows(text) {
    const rows = []
    const seen = new Set()
    for (const line of text.split("\n")) {
        const [emoji, group, , name, also] = line.split("\t")
        // The table repeats an emoji without its variation selector.
        if (!emoji || !name || seen.has(name) || /skin tone/.test(name)) continue
        seen.add(name)
        rows.push({ key: "emoji:" + emoji, kind: "emoji", group: "Emoji", title: name,
            detail: group, emoji, words: (also || "").replace(/\|/g, " ") })
    }
    return rows
}

// ---- sums

const FUNCTIONS = "sqrt|cbrt|sin|cos|tan|asin|acos|atan|log|log10|log2|ln|exp|abs|round|floor|ceil"
// Is this worth asking the calculator? It must read as a sum or a conversion:
// qalc finds a meaning in almost anything, "3 idiots" included.
export function isSum(query) {
    const text = query.trim()
    if (text.length > 200 || !/\d|\bpi\b|π/i.test(text)) return false
    if (/^=/.test(text)) return true
    if (!new RegExp("^([-+(\\d.,√π$€£¥]|pi\\b|(" + FUNCTIONS + ")\\s*\\()", "i").test(text)) return false
    if (/^[-+]?[\d.,\s]*$/.test(text)) return false
    // An address, a version or a date.
    if (/^\d+(\.\d+){2,}$|^\d{4}-\d\d?(-\d\d?)?$|^\d\d?\/\d\d?\/\d{2,4}$/.test(text)) return false
    // A letter after a minus is a name (7-zip), not a subtraction.
    return /[\d)%π!]\s*([-+*\/^×÷·]\s*[-+(\d.,√π$€£¥]|[+*\/^×÷·]\s*[a-z])/i.test(text)
        || /%\s*(of|di)\s/i.test(text)
        || /^[-\d.,]+\s*[^\s\d].*\s(to|in|into|as)\s+[^\s\d]\S*$/i.test(text)
        || /^[$€£¥]\s*[\d.,]+\s+(to|in|into|as)\s+[^\s\d]/i.test(text)
        || new RegExp("^(" + FUNCTIONS + ")\\s*\\(", "i").test(text)
        || /√|\d!$/.test(text)
}
// Numbers as qalc is asked for them, with a decimal point: 1,000.5 and 1.000,5
// and 3,5 all read as they are meant. Only "1,500" is ambiguous, and there the
// session's own decimal sign decides.
function plainNumber(text, decimal) {
    const point = text.lastIndexOf("."), comma = text.lastIndexOf(",")
    if (point < 0 && comma < 0) return text
    if (point >= 0 && comma >= 0) {
        const last = point > comma ? "." : ","
        return text.split(last === "." ? "," : ".").join("").replace(",", ".")
    }
    const sign = point >= 0 ? "." : ","
    const parts = text.split(sign)
    const thousands = parts.length > 2 || (sign !== decimal && /^[1-9]\d{0,2}$/.test(parts[0]) && parts[1].length === 3)
    return parts.join(thousands ? "" : ".")
}
export function sumText(query, decimal = ".") {
    return query.trim().replace(/\d[\d.,]*\d/g, number => plainNumber(number, decimal))
        .replace(/^=\s*/, "").replace(/%\s*(of|di)\s+/gi, "% * ")
        .replace(/\s+(into|as)\s+/i, " to ")
        .replace(/(\d)\s*°?([CF])(?=\s+(to|in)\s)/, "$1 °$2").replace(/\b(to|in)\s+°?([CF])$/, "$1 °$2")
}
export function sumRow(query, result) {
    const value = result.trim()
    // "10 things to do" and "5 km to kg": qalc reads every letter as a unit,
    // and gives a compound one, or the question back.
    if (/\s(to|in|into|as)\s/i.test(query) && (value.includes("·") || fold(query).startsWith(fold(value)))) return null
    if (!value || value.includes("\n") || /^(error|warning)/i.test(value) || value.replace(/\s/g, "") === query.replace(/\s/g, "")) return null
    return { key: "sum", kind: "sum", group: "Calculator", title: value, detail: query.trim().replace(/^=\s*/, "") + " =", value }
}

// ---- the list

function grouped(parts) {
    const rows = []
    for (const part of parts)
        for (const row of part) rows.push(Object.assign({ header: !rows.length || rows[rows.length - 1].group !== row.group }, row))
    return rows
}

// build(state) -> what the list shows. state: query, section, usage, now, the
// rows of each source (apps, windows, actions, files, clips, emoji) and sum.
export function build(state) {
    const query = state.query.trim()
    const source = { apps: state.apps, windows: state.windows, actions: state.actions, clipboard: state.clips, emoji: state.emoji }
    const ranked = id => id === "files"
        ? rankFiles(state.files, query)
        : rank(source[id], query, state.usage, state.now)
    const top = (list, limit) => list.slice(0, limit).map(item => item.row)

    if (state.section !== "all") {
        const id = state.section
        // With nothing typed, files arrive newest first and stay that way.
        const rows = id === "files" && !query ? state.files.slice(0, MAX_ROWS) : top(ranked(id), MAX_ROWS)
        const wipe = id === "clipboard" && state.clips.length && score(query, WIPE.title, WIPE.words) ? [WIPE] : []
        return grouped([rows, wipe])
    }
    if (!query) {
        const main = state.apps.filter(row => !row.parent)
        return grouped([top(rank(main, "", state.usage, state.now), ALL_LIMIT.apps), state.windows.slice(0, ALL_LIMIT.windows)])
    }
    // The group with the best match leads. Files come from a program that
    // answers later, so they never go above a good match, which would move the
    // row under Enter; they do go above weak ones, and there Enter waits for
    // them (awaitsFiles).
    const groups = ["apps", "windows", "actions", "clipboard", "emoji"]
        .filter(id => (id !== "clipboard" && id !== "emoji") || query.length > 2)
        .map((id, order) => ({ id, order, list: ranked(id) }))
        // An emoji is found here by its name; its keywords count in its section.
        .map(group => group.id === "emoji" ? Object.assign(group, { list: group.list.filter(item => item.points >= STRONG) }) : group)
        .filter(group => group.list.length)
    const strong = group => group.id !== "clipboard" && group.id !== "emoji" && group.list[0].points >= STRONG
    const lead = group => group.list[0].points - (group.id === "clipboard" || group.id === "emoji" ? 45 : 0)
    groups.sort((a, b) => lead(b) - lead(a) || a.order - b.order)
    const take = group => top(group.list, ALL_LIMIT[group.id])
    const web = { key: "web", kind: "web", group: "Web", glyph: "f059f", detail: "",
        title: /^https?:\/\/\S+$/i.test(query) ? "Open " + query : "Search the web for “" + query + "”" }
    return grouped([state.sum ? [state.sum] : [],
        ...groups.filter(strong).map(take),
        query.length >= FILE_MIN ? top(ranked("files"), ALL_LIMIT.files) : [],
        ...groups.filter(group => !strong(group)).map(take).map(rows => rows.map(row => Object.assign({ weak: true }, row))),
        [Object.assign(web, { weak: true })]])
}

// While the file search runs, is the row under Enter one it may still displace?
export function awaitsFiles(row) { return !row || !!row.weak }

// What Enter and Ctrl+Enter do, for the footer.
export function verbs(row) {
    switch (row?.kind) {
    case "app": return { main: "Open" }
    case "window": return { main: "Go to window" }
    case "action": return { main: "Run" }
    case "setting": return { main: "Open settings" }
    case "file": return { main: "Open", other: "Show in folder" }
    case "clip": return { main: "Copy", remove: "Delete" }
    case "wipe": return { main: "Clear history" }
    case "emoji": return { main: "Copy" }
    case "sum": return { main: "Copy result" }
    case "web": return { main: "Search" }
    }
    return {}
}
