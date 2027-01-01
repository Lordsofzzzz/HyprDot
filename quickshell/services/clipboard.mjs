// Pure clipboard history parsing, classification, filtering, and state helpers.
// QJSEngine-safe (no object spread syntax).

const IMAGE_RE = /^\[\[\s*binary data\s+(.+?)\s+(png|jpe?g|webp|gif|bmp|avif)\s+(\d+x\d+)\s*\]\]$/i
const HEX_COLOR_RE = /^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i
const URL_RE = /^https?:\/\/\S+$/i
const CODE_HINT_RE = /^(?:sudo\s+|git\s+|hyprctl\s+|nix\S*\s+|wl-\S+\s+|node\s+|npm\s+|pnpm\s+|cargo\s+|python\d*\s+|ssh\s+|curl\s+|chmod\s+|systemctl\s+|export\s+|import\s+|const\s+|let\s+|function\s+|pragma\s+)/
const CODE_SYMBOL_RE = /[{}();=>]|--[a-z0-9-]+|\|\||&&|\$\(|\bhttps?:\/\//

export function normalizePreview(raw) {
    if (typeof raw !== "string") return ""
    return raw.replace(/\r\n/g, "\n").replace(/[\t\n]+/g, " ").replace(/\s{2,}/g, " ").trim()
}

export function normalizeHexColor(text) {
    const trimmed = typeof text === "string" ? text.trim() : ""
    const match = HEX_COLOR_RE.exec(trimmed)
    if (!match) return ""
    const digits = match[1]
    if (digits.length === 3) {
        return "#" + digits[0] + digits[0] + digits[1] + digits[1] + digits[2] + digits[2]
    }
    if (digits.length === 8) {
        return "#" + digits.slice(0, 6)
    }
    return "#" + digits
}

export function classifyText(raw) {
    const preview = normalizePreview(raw)
    if (!preview) return { kind: "text", preview: "", meta: "", hex: "" }

    const hex = normalizeHexColor(preview)
    if (hex) {
        return { kind: "color", preview: preview, meta: "Color", hex: hex }
    }

    if (URL_RE.test(preview)) {
        let host = ""
        const hostMatch = /^https?:\/\/([^/?#]+)/i.exec(preview)
        if (hostMatch) host = hostMatch[1]
        return { kind: "url", preview: preview, meta: host, hex: "" }
    }

    if (CODE_HINT_RE.test(preview) || (preview.indexOf(" ") >= 0 && CODE_SYMBOL_RE.test(preview))) {
        return { kind: "code", preview: preview, meta: "", hex: "" }
    }

    return { kind: "text", preview: preview, meta: "", hex: "" }
}

export function parseCliphistLine(line) {
    if (typeof line !== "string" || !line) return null
    const tab = line.indexOf("\t")
    if (tab <= 0) return null

    const id = line.slice(0, tab).trim()
    const rawPreview = line.slice(tab + 1)
    if (!id || !rawPreview.trim()) return null

    const imgMatch = IMAGE_RE.exec(rawPreview.trim())
    if (imgMatch) {
        const sizeLabel = imgMatch[1].trim()
        const format = imgMatch[2].toLowerCase()
        const dims = imgMatch[3]
        const displayDims = dims.replace("x", " × ")
        return {
            id: id,
            kind: "image",
            preview: "Image · " + displayDims + " " + format.toUpperCase(),
            meta: sizeLabel,
            hex: "",
            isImage: true,
            imageFormat: format === "jpeg" ? "jpg" : format,
            rawLine: line,
            text: "",
        }
    }

    const classified = classifyText(rawPreview)
    if (!classified.preview) return null

    return {
        id: id,
        kind: classified.kind,
        preview: classified.preview,
        meta: classified.meta,
        hex: classified.hex,
        isImage: false,
        imageFormat: "",
        rawLine: line,
        text: rawPreview,
    }
}

export function parseCliphistList(stdout, maxEntries) {
    if (typeof stdout !== "string" || !stdout) return []
    const limit = typeof maxEntries === "number" && maxEntries > 0 ? maxEntries : 100
    const lines = stdout.split("\n")
    const out = []
    for (let i = 0; i < lines.length && out.length < limit; i++) {
        const entry = parseCliphistLine(lines[i])
        if (entry) out.push(entry)
    }
    return out
}

export function recordNativeEntry(entries, text, maxEntries) {
    const list = Array.isArray(entries) ? entries : []
    if (typeof text !== "string") return list
    const classified = classifyText(text)
    if (!classified.preview) return list

    const limit = typeof maxEntries === "number" && maxEntries > 0 ? maxEntries : 50
    const next = [{
        id: "native:" + text,
        kind: classified.kind,
        preview: classified.preview,
        meta: classified.meta,
        hex: classified.hex,
        isImage: false,
        imageFormat: "",
        rawLine: "",
        text: text,
    }]

    for (let i = 0; i < list.length && next.length < limit; i++) {
        if (list[i] && list[i].text !== text) next.push(list[i])
    }
    return next
}

export function removeEntry(entries, id) {
    const list = Array.isArray(entries) ? entries : []
    if (id === undefined || id === null || id === "") return list
    const target = String(id)
    const out = []
    for (let i = 0; i < list.length; i++) {
        if (list[i] && String(list[i].id) !== target) out.push(list[i])
    }
    return out
}

export function scoreText(text, query) {
    if (!text || !query) return -1
    const hay = text.toLowerCase()
    if (hay.indexOf(query) === 0) return 100
    if (hay.indexOf(" " + query) >= 0) return 80
    if (hay.indexOf(query) >= 0) return 60
    let pos = 0
    for (let i = 0; i < hay.length && pos < query.length; i++) {
        if (hay[i] === query[pos]) pos++
    }
    return pos === query.length ? 20 : -1
}

export function filterEntries(entries, query) {
    const list = Array.isArray(entries) ? entries : []
    const q = typeof query === "string" ? query.trim().toLowerCase() : ""
    if (!q) return list

    const scored = []
    for (let i = 0; i < list.length; i++) {
        const entry = list[i]
        if (!entry) continue
        const pScore = scoreText(entry.preview || "", q)
        const mScore = scoreText(entry.meta || "", q)
        const kScore = scoreText(entry.kind || "", q)
        const best = Math.max(pScore, mScore >= 0 ? mScore - 10 : -1, kScore >= 0 ? kScore - 20 : -1)
        if (best >= 0) {
            scored.push({ entry: entry, score: best, index: i })
        }
    }

    scored.sort(function (a, b) {
        if (b.score !== a.score) return b.score - a.score
        return a.index - b.index
    })

    const out = []
    for (let i = 0; i < scored.length; i++) out.push(scored[i].entry)
    return out
}

export function nextSelection(currentIndex, delta, count) {
    if (!count || count <= 0) return 0
    const cur = typeof currentIndex === "number" ? currentIndex : 0
    return ((cur + delta) % count + count) % count
}

export function clampSelection(currentIndex, count) {
    if (!count || count <= 0) return 0
    if (currentIndex < 0) return 0
    if (currentIndex >= count) return count - 1
    return currentIndex
}

export function thumbnailFilename(id, format) {
    const safeId = String(id || "").replace(/[^a-zA-Z0-9_-]/g, "")
    const safeExt = String(format || "png").toLowerCase().replace(/[^a-z0-9]/g, "") || "png"
    if (!safeId) return ""
    return "clip-" + safeId + "." + safeExt
}

export function cliphistDeleteInput(entry) {
    if (!entry || !entry.rawLine) return ""
    return entry.rawLine + "\n"
}
