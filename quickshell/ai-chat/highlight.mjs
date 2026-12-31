// Colours code for the sidebar: one pass over the text, one table of keywords
// per language family. Not a parser: it is right about comments, strings,
// numbers and keywords, and leaves the rest alone. Runs in Qt's V4 engine
// (see markdown.mjs), and every character it returns is escaped.
import { escape } from "./markdown.mjs";

const FAMILIES = {
    shell: "sh bash zsh fish shell console shellsession",
    python: "python py python3",
    hash: "yaml yml toml conf ini make makefile dockerfile ruby rb perl r nix elixir gitignore env properties hyprlang",
    js: "js jsx ts tsx javascript typescript mjs qml json jsonc json5",
    c: "c h cpp c++ cc hpp cs csharp java kotlin kt swift scala dart php go rust rs zig glsl css scss less",
    dash: "lua sql haskell hs",
    markup: "html xml svg vue",
    diff: "diff patch",
};
const WORDS = {
    shell: "if then else elif fi for while until do done case esac in function end begin switch return break continue set export local source alias and or not test exit sudo",
    python: "and as assert async await break class continue def del elif else except finally for from global if import in is lambda nonlocal not or pass raise return try while with yield match None True False self",
    hash: "true false null yes no def end do if else elsif unless module class require let in inherit with rec FROM RUN COPY CMD ENTRYPOINT ENV WORKDIR",
    js: "async await break case catch class const continue default delete do else export extends finally for from function if import in instanceof interface let new null of property readonly required return signal static super switch this throw true false try type typeof undefined var void while yield",
    c: "abstract as async await bool break case catch char class const continue default defer delete do double else enum extends false final float fn for foreach func go if impl implements import in int interface let long loop match mod move mut namespace new nil null package private protected pub public range ref return self sizeof static string struct super switch template this throw trait true try type typedef typename union unsafe unsigned use using val var virtual void where while yield",
    dash: "and break do else elseif end false for function goto if in local nil not or repeat return then true until while select from where insert into values update set delete create table join left right inner on group by order limit as distinct having null primary key",
};
const family = {}, words = {};
Object.keys(FAMILIES).forEach(name => FAMILIES[name].split(" ").forEach(lang => { family[lang] = name; }));
Object.keys(WORDS).forEach(name => { words[name] = {}; WORDS[name].split(" ").forEach(word => { words[name][word] = true; }); });

const STRING = "\"(?:\\\\[\\s\\S]|[^\"\\\\\\n])*\"?|'(?:\\\\[\\s\\S]|[^'\\\\\\n])*'?";
const NUMBER = "\\b(?:0x[0-9a-fA-F]+|\\d[\\d_]*(?:\\.\\d+)?)\\b";
const WORD = "[$@]?[A-Za-z_][\\w-]*";
// Groups: 1 comment, 2 string, 3 number, 4 word.
const RULES = {
    shell: ["(?:^|[ \\t])#[^\\n]*", "\"(?:\\\\[\\s\\S]|[^\"\\\\])*\"?|'[^']*'?"],
    python: ["#[^\\n]*", "\"\"\"[\\s\\S]*?(?:\"\"\"|$)|'''[\\s\\S]*?(?:'''|$)|" + STRING],
    hash: ["(?:^|[ \\t])[#;][^\\n]*", STRING],
    js: ["//[^\\n]*|/\\*[\\s\\S]*?(?:\\*/|$)", "`(?:\\\\[\\s\\S]|[^`\\\\])*`?|" + STRING],
    // A lone ' is a Rust lifetime, so a character needs its closing quote.
    c: ["//[^\\n]*|/\\*[\\s\\S]*?(?:\\*/|$)", "\"(?:\\\\[\\s\\S]|[^\"\\\\\\n])*\"?|'(?:\\\\[^\\n]{1,8}|[^'\\\\\\n])'"],
    dash: ["--\\[\\[[\\s\\S]*?(?:\\]\\]|$)|--[^\\n]*", STRING],
};
const LONGEST = 20000;

export function familyOf(lang) { return family[String(lang || "").toLowerCase()] || ""; }

// colors: { comment, string, number, keyword, name } as "#rrggbb".
export function highlight(code, lang, colors) {
    const kind = familyOf(lang);
    const paint = (color, text) => "<span style=\"color:" + color + "\">" + escape(text) + "</span>";
    if (!kind || code.length > LONGEST) return escape(code);
    if (kind === "diff") return code.split("\n").map(line =>
        /^(\+\+\+|---|@@|diff |index )/.test(line) ? paint(colors.comment, line)
        : line.charAt(0) === "+" ? paint(colors.string, line)
        : line.charAt(0) === "-" ? paint(colors.keyword, line) : escape(line)).join("\n");
    if (kind === "markup") return each(/(<!--[\s\S]*?(?:-->|$))|("[^"\n]*"?)|(<\/?[\w:-]+|\/?>)/g, code,
        m => paint(m[1] ? colors.comment : m[2] ? colors.string : colors.keyword, m[0]));

    const rule = RULES[kind], known = words[kind];
    const pattern = new RegExp("(" + rule[0] + ")|(" + rule[1] + ")|(" + NUMBER + ")|(" + WORD + ")", kind === "shell" || kind === "hash" ? "gm" : "g");
    const sql = /^sql$/i.test(lang);
    return each(pattern, code, m => {
        const text = m[0], after = code.slice(m.index + text.length, m.index + text.length + 40);
        if (m[1]) return paint(colors.comment, text);
        if (m[2]) return paint(kind === "js" && /^\s*:/.test(after) && /json/i.test(lang) ? colors.name : colors.string, text);
        if (m[3]) return paint(colors.number, text);
        if (known[sql ? text.toLowerCase() : text] === true) return paint(colors.keyword, text);
        if (text.charAt(0) === "$" || text.charAt(0) === "@") return paint(colors.number, text);
        if (kind === "shell") {
            // The command: first on its line, or after a pipe, sudo or $(.
            const before = code.slice(0, m.index);
            return /(^|[\n|;&(])[ \t]*(sudo[ \t]+)?$/.test(before.slice(-40)) && !/^\s*=/.test(after) ? paint(colors.name, text) : escape(text);
        }
        if (kind === "hash") return /^\s*[:=]/.test(after) ? paint(colors.name, text) : escape(text);
        return /^\s*\(/.test(after) ? paint(colors.name, text) : escape(text);
    });
}

// Replaces every match with paint(match) and escapes what lies between.
function each(pattern, text, paint) {
    let out = "", at = 0, match;
    while ((match = pattern.exec(text)) !== null) {
        if (match[0] === "") { pattern.lastIndex++; continue; }
        out += escape(text.slice(at, match.index)) + paint(match);
        at = match.index + match[0].length;
    }
    return out + escape(text.slice(at));
}
