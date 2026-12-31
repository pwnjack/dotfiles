// Markdown for the sidebar: a reply's text in, a flat list of blocks out, each
// with the small HTML that Prose.qml draws. Its own parser rather than Qt's
// (Text.MarkdownText), which fetches the pictures a reply names: a reply can be
// steered by a web page or a file somebody pasted, and a picture's address can
// carry the chat away. Here every character is escaped, a picture becomes a
// link, and a link is only ever http, https or mailto.
//
// Kept inside what Qt's V4 engine runs: no object spread, matchAll, trimEnd,
// Object.hasOwn or Array.at. Its input is often half a reply, still arriving.

export function escape(text) {
    return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// look: { mono, codeBackground, accent }, the only values from outside that
// reach a style attribute.
function link(url, html, look) {
    if (!/^(https?:\/\/|mailto:)[^\s]+$/i.test(url)) return html;
    return "<a href=\"" + escape(url) + "\" style=\"color:" + look.accent + "\">" + html + "</a>";
}

// The end of `mark` after `from`, or -1. It may not follow a space, so
// "2 * 3 * 4" stays as it is.
function closing(text, mark, from) {
    for (let at = text.indexOf(mark, from); at >= 0; at = text.indexOf(mark, at + 1)) {
        if (at === from || /\s/.test(text.charAt(at - 1)) || text.charAt(at - 1) === "\\") continue;
        if (mark.length === 1 && text.charAt(at + 1) === mark) { at++; continue; }
        if (mark.charAt(0) === "_" && /\w/.test(text.charAt(at + mark.length))) continue;
        return at;
    }
    return -1;
}

export function inline(text, look) {
    let out = "", at = 0;
    while (at < text.length) {
        const c = text.charAt(at), rest = text.slice(at);
        let m;
        if (c === "\\" && /^\\[!-\/:-@\[-`{-~]/.test(rest)) { out += escape(text.charAt(at + 1)); at += 2; continue; }
        if (c === "`") {
            const ticks = /^`+/.exec(rest)[0];
            let end = text.indexOf(ticks, at + ticks.length);
            while (end >= 0 && text.charAt(end + ticks.length) === "`") {
                while (text.charAt(end) === "`") end++;
                end = text.indexOf(ticks, end);
            }
            if (end >= 0) {
                const code = text.slice(at + ticks.length, end).replace(/^ (.*[^ ].*) $/, "$1");
                // The no-break spaces are padding inside the coloured box.
                out += "<span style=\"font-family:'" + look.mono + "';background-color:" + look.codeBackground + "\">&nbsp;" + escape(code) + "&nbsp;</span>";
                at = end + ticks.length;
                continue;
            }
            out += ticks; at += ticks.length; continue;
        }
        m = /^!?\[((?:[^\[\]\\]|\\.|\[[^\[\]]*\])*)\]\(\s*<?([^\s<>()]*(?:\([^\s<>()]*\)[^\s<>()]*)*)>?(?:\s+["'][^)]*["'])?\s*\)/.exec(rest);
        if (m && (c === "[" || c === "!")) {
            const label = c === "!" ? "Picture: " + (m[1] || m[2]) : m[1];
            out += link(m[2], inline(label, look), look);
            at += m[0].length;
            continue;
        }
        m = /^<((?:https?:\/\/|mailto:)[^\s<>]+)>/i.exec(rest) || (!/\w/.test(text.charAt(at - 1)) && /^(https?:\/\/[^\s<>"'`|]*[^\s<>"'`|.,;:!?*_)\]])/i.exec(rest));
        if (m) { out += link(m[1], escape(m[1]), look); at += m[0].length; continue; }
        m = /^<br\s*\/?>/i.exec(rest);
        if (m) { out += "<br>"; at += m[0].length; continue; }
        if (c === "*" || c === "_" || c === "~") {
            const run = /^(\*{1,3}|_{1,3}|~~)/.exec(rest);
            const mark = run ? run[1] : "";
            const opens = mark && !/^\s|^$/.test(text.charAt(at + mark.length)) && !(c === "_" && /\w/.test(text.charAt(at - 1)));
            const end = opens ? closing(text, mark, at + mark.length) : -1;
            if (end >= 0) {
                const tags = c === "~" ? ["<s>", "</s>"] : [["<i>", "</i>"], ["<b>", "</b>"], ["<b><i>", "</i></b>"]][mark.length - 1];
                out += tags[0] + inline(text.slice(at + mark.length, end), look) + tags[1];
                at = end + mark.length;
                continue;
            }
            out += mark || c; at += (mark || c).length; continue;
        }
        if (c === "\n") { out += "<br>"; at++; continue; }
        const plain = /^[^\\`!\[<*_~\nh]+/.exec(rest);
        out += escape(plain ? plain[0] : c);
        at += plain ? plain[0].length : 1;
    }
    return out;
}

function cells(line) {
    const out = [""];
    let code = false;
    const row = line.trim().replace(/^\|/, "").replace(/\|$/, "");
    for (let i = 0; i < row.length; i++) {
        const c = row.charAt(i);
        if (c === "\\" && row.charAt(i + 1) === "|") { out[out.length - 1] += "|"; i++; continue; }
        if (c === "`") code = !code;
        if (c === "|" && !code) out.push(""); else out[out.length - 1] += c;
    }
    return out.map(cell => cell.trim());
}

const FENCE = /^(\s*)(`{3,}|~{3,})\s*([^\s`{]*)[^`]*$/;
const ITEM = /^(\s*)([-*+]|\d{1,9}[.)])\s+(.*)$/;
const RULE = /^ {0,3}([-*_])(\s*\1){2,}\s*$/;
const HEADING = /^ {0,3}(#{1,6})\s+(.*?)\s*#*\s*$/;
const DIVIDER = /^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$/;

// Blocks: { kind, depth, ... } where kind is
//   text, quote { html } | heading { html, level } | rule
//   item { html, marker } with depth from its indent
//   code { code, lang } | table { rows: [[html]], columns }, its first row the head
export function parse(source, look) {
    const lines = String(source || "").replace(/\r\n?/g, "\n").replace(/\t/g, "    ").split("\n");
    const blocks = [];
    let indents = [];          // the open list's indents, outermost first
    let paragraph = null;      // { kind, depth, marker, lines }
    const flush = () => {
        if (!paragraph) return;
        const block = { kind: paragraph.kind, depth: paragraph.depth, html: inline(paragraph.lines.join("\n"), look) };
        if (paragraph.marker) block.marker = paragraph.marker;
        blocks.push(block);
        paragraph = null;
    };
    for (let i = 0; i < lines.length; i++) {
        const line = lines[i];
        const indent = /^ */.exec(line)[0].length;
        if (!line.trim()) { flush(); continue; }

        let m = FENCE.exec(line);
        if (m) {
            flush();
            const close = new RegExp("^\\s*" + m[2].charAt(0) + "{" + m[2].length + ",}\\s*$");
            const code = [];
            for (i++; i < lines.length && !close.test(lines[i]); i++)
                code.push(lines[i].slice(Math.min(m[1].length, /^ */.exec(lines[i])[0].length)));
            blocks.push({ kind: "code", depth: indents.length && indent > 0 ? indents.length : 0, lang: m[3], code: code.join("\n") });
            continue;
        }
        if (RULE.test(line)) { flush(); indents = []; blocks.push({ kind: "rule", depth: 0 }); continue; }
        m = HEADING.exec(line);
        if (m) { flush(); indents = []; blocks.push({ kind: "heading", depth: 0, level: m[1].length, html: inline(m[2], look) }); continue; }
        m = ITEM.exec(line);
        if (m) {
            flush();
            while (indents.length && indent < indents[indents.length - 1]) indents.pop();
            if (!indents.length || indent > indents[indents.length - 1] + 1) indents.push(indent);
            const task = /^\[([ xX])\]\s+(.*)$/.exec(m[3]);
            paragraph = { kind: "item", depth: indents.length, lines: [task ? task[2] : m[3]],
                marker: task ? (task[1] === " " ? "☐" : "☑") : /\d/.test(m[2]) ? m[2] : indents.length > 1 ? "◦" : "•" };
            continue;
        }
        if (line.indexOf("|") >= 0 && i + 1 < lines.length && lines[i + 1].indexOf("|") >= 0 && DIVIDER.test(lines[i + 1])) {
            flush();
            const rows = [cells(line)];
            for (i += 2; i < lines.length && lines[i].trim() && lines[i].indexOf("|") >= 0; i++) rows.push(cells(lines[i]));
            i--;
            const columns = rows[0].length;
            blocks.push({ kind: "table", depth: 0, columns: columns, rows: rows.map(row => {
                const out = [];
                for (let n = 0; n < columns; n++) out.push(inline(row[n] || "", look));
                return out;
            }) });
            continue;
        }
        m = /^\s{0,3}>\s?(.*)$/.exec(line);
        if (m) {
            if (!paragraph || paragraph.kind !== "quote") { flush(); indents = []; paragraph = { kind: "quote", depth: 0, lines: [] }; }
            paragraph.lines.push(m[1]);
            continue;
        }
        if (paragraph && paragraph.kind !== "quote") { paragraph.lines.push(line.trim()); continue; }
        flush();
        if (indent < 2) indents = [];
        paragraph = { kind: "text", depth: indents.length, lines: [line.trim()] };
    }
    flush();
    return blocks;
}
