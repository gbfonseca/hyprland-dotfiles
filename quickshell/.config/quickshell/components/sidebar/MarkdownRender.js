.pragma library

function escapeHtml(str) {
    return (str || "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;");
}

// Parse text into alternating markdown & code segments (supports unclosed fences while streaming!)
function parseSegments(raw) {
    const text = raw || "";
    const segs = [];
    const lines = text.split("\n");
    let inCode = false;
    let codeLang = "";
    let buf = [];

    for (let i = 0; i < lines.length; i++) {
        const line = lines[i];
        const fence = line.match(/^```([a-zA-Z0-9_+#.-]*)\s*$/);
        if (fence) {
            if (!inCode) {
                const plain = buf.join("\n").trim();
                if (plain.length > 0) segs.push({ isCode: false, lang: "", text: plain });
                buf = [];
                inCode = true;
                codeLang = fence[1] || "code";
            } else {
                segs.push({ isCode: true, lang: codeLang, text: buf.join("\n") });
                buf = [];
                inCode = false;
                codeLang = "";
            }
        } else {
            buf.push(line);
        }
    }

    if (buf.length > 0) {
        if (inCode) {
            segs.push({ isCode: true, lang: codeLang, text: buf.join("\n") });
        } else {
            const tail = buf.join("\n").trim();
            if (tail.length > 0) segs.push({ isCode: false, lang: "", text: tail });
        }
    }

    if (segs.length === 0) segs.push({ isCode: false, lang: "", text: text });
    return segs;
}

function renderInlineMarkdown(escapedLine, colors) {
    let s = escapedLine;
    // Inline code `...`
    s = s.replace(/`([^`]+)`/g, function (_, code) {
        return '<span style="color:' + colors.cyan + ';background-color:' + colors.surface + ';">&nbsp;' + code + '&nbsp;</span>';
    });
    // Bold **...**
    s = s.replace(/\*\*([^*]+)\*\*/g, '<b style="color:' + colors.fg + ';">$1</b>');
    // Italic *...* (avoid matching inside tags)
    s = s.replace(/(^|[\s(])\*([^*\n]+)\*/g, '$1<i>$2</i>');
    // Strikethrough ~~...~~
    s = s.replace(/~~([^~]+)~~/g, '<s>$1</s>');
    // Markdown links [label](url)
    s = s.replace(/\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)/g, '<span style="color:' + colors.blue + ';text-decoration:underline;">$1</span>');
    return s;
}

function renderMarkdown(raw, colors) {
    const lines = (raw || "").split("\n");
    const out = [];

    for (let i = 0; i < lines.length; i++) {
        const line = lines[i];

        // Horizontal rule
        if (/^\s*([-*_]){3,}\s*$/.test(line)) {
            out.push('<span style="color:' + colors.border + ';">────────────────────</span>');
            continue;
        }

        // Headings
        const hMatch = line.match(/^(#{1,4})\s+(.*)$/);
        if (hMatch) {
            const lvl = hMatch[1].length;
            const size = lvl === 1 ? 14 : (lvl === 2 ? 13 : 12);
            const content = renderInlineMarkdown(escapeHtml(hMatch[2]), colors);
            out.push('<span style="font-size:' + size + 'px;font-weight:bold;color:' + colors.blue + ';">' + content + '</span>');
            continue;
        }

        // Blockquote
        const qMatch = line.match(/^>\s?(.*)$/);
        if (qMatch) {
            const content = renderInlineMarkdown(escapeHtml(qMatch[1]), colors);
            out.push('<span style="color:' + colors.purple + ';">▎</span> <i style="color:' + colors.fgMuted + ';">' + content + '</i>');
            continue;
        }

        // Unordered list
        const ulMatch = line.match(/^(\s*)[-*+]\s+(.*)$/);
        if (ulMatch) {
            const indent = ulMatch[1].replace(/ /g, "&nbsp;");
            const content = renderInlineMarkdown(escapeHtml(ulMatch[2]), colors);
            out.push(indent + '<span style="color:' + colors.blue + ';font-weight:bold;">•</span> ' + content);
            continue;
        }

        // Ordered list
        const olMatch = line.match(/^(\s*)(\d+)\.\s+(.*)$/);
        if (olMatch) {
            const indent = olMatch[1].replace(/ /g, "&nbsp;");
            const content = renderInlineMarkdown(escapeHtml(olMatch[3]), colors);
            out.push(indent + '<span style="color:' + colors.blue + ';font-weight:bold;">' + olMatch[2] + '.</span> ' + content);
            continue;
        }

        out.push(renderInlineMarkdown(escapeHtml(line), colors));
    }

    return out.join("<br/>");
}

const KEYWORDS = new Set([
    // General / JS / TS / Python / Lua / Rust / Go / C / Bash / QML / SQL
    "abstract", "and", "as", "async", "await", "bool", "break", "case", "catch",
    "char", "class", "const", "continue", "default", "def", "del", "do", "double",
    "elif", "else", "elseif", "end", "enum", "esac", "except", "export", "extends",
    "extern", "false", "False", "fi", "finally", "float", "fn", "for", "from",
    "func", "function", "global", "go", "goto", "if", "impl", "import", "in",
    "inline", "int", "interface", "is", "lambda", "let", "local", "long", "loop",
    "match", "mod", "mut", "namespace", "new", "nil", "None", "not", "null", "of",
    "or", "override", "package", "pass", "private", "property", "protected", "pub",
    "public", "raise", "readonly", "ref", "repeat", "required", "return", "self",
    "short", "signal", "signed", "sizeof", "static", "str", "string", "struct",
    "super", "switch", "template", "then", "this", "throw", "trait", "true", "True",
    "try", "type", "typeof", "undefined", "unsigned", "until", "use", "using",
    "var", "virtual", "void", "where", "while", "with", "yield",
    // Shell & SQL uppercase/common
    "echo", "exit", "sudo", "pacman", "git", "cd", "ls", "grep", "awk", "sed",
    "SELECT", "FROM", "WHERE", "INSERT", "INTO", "VALUES", "UPDATE", "SET",
    "DELETE", "CREATE", "TABLE", "DROP", "ALTER", "JOIN", "LEFT", "RIGHT",
    "INNER", "ON", "GROUP", "ORDER", "BY", "LIMIT", "AS", "AND", "OR", "NOT"
]);

// Single-pass universal syntax highlighter returning HTML safe for Qt RichText
function highlightCode(code, lang, colors) {
    const src = code || "";
    const tokenRe = /(\/\*[\s\S]*?\*\/|\/\/[^\n]*|#[^\n]*|--[^\n]*|"""[\s\S]*?"""|'''[\s\S]*?'''|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|`(?:\\.|[^`\\])*`|@[A-Za-z_]\w*|\b0x[0-9a-fA-F]+\b|\b\d+(?:\.\d+)?\b|\b[A-Za-z_]\w*(?=\s*\()|\b[A-Z][A-Za-z0-9_]*\b|\b[A-Za-z_]\w*\b)/g;

    let out = "";
    let last = 0;
    let m;

    while ((m = tokenRe.exec(src)) !== null) {
        if (m.index > last) {
            out += escapeHtml(src.slice(last, m.index));
        }
        const tok = m[0];
        const esc = escapeHtml(tok);
        const nextChar = src.charAt(tokenRe.lastIndex);

        if (tok.startsWith("//") || tok.startsWith("/*") || tok.startsWith("#") || tok.startsWith("--")) {
            out += '<i style="color:' + colors.fgDim + ';">' + esc + '</i>';
        } else if (tok.startsWith('"') || tok.startsWith("'") || tok.startsWith("`")) {
            // JSON / object property key ("key":)
            const rest = src.slice(tokenRe.lastIndex);
            if (tok.startsWith('"') && /^\s*:/.test(rest)) {
                out += '<span style="color:' + colors.cyan + ';">' + esc + '</span>';
            } else {
                out += '<span style="color:' + colors.green + ';">' + esc + '</span>';
            }
        } else if (tok.startsWith("@")) {
            out += '<span style="color:' + colors.cyan + ';">' + esc + '</span>';
        } else if (/^(0x[0-9a-fA-F]+|\d)/.test(tok)) {
            out += '<span style="color:' + colors.yellow + ';">' + esc + '</span>';
        } else if (KEYWORDS.has(tok)) {
            out += '<b style="color:' + colors.purple + ';">' + esc + '</b>';
        } else if (nextChar === "(" || /^\s*\(/.test(src.slice(tokenRe.lastIndex))) {
            out += '<span style="color:' + colors.blue + ';">' + esc + '</span>';
        } else if (/^[A-Z]/.test(tok)) {
            out += '<span style="color:' + colors.yellow + ';">' + esc + '</span>';
        } else {
            out += esc;
        }

        last = tokenRe.lastIndex;
    }

    if (last < src.length) {
        out += escapeHtml(src.slice(last));
    }

    // Preserve indentation & newlines in Qt RichText
    return out
        .replace(/\t/g, "&nbsp;&nbsp;&nbsp;&nbsp;")
        .replace(/  /g, "&nbsp;&nbsp;")
        .replace(/\n/g, "<br/>");
}

function lineNumbersFor(code) {
    const count = Math.max(1, (code || "").split("\n").length);
    const nums = [];
    for (let i = 1; i <= count; i++) nums.push(String(i));
    return nums.join("\n");
}
