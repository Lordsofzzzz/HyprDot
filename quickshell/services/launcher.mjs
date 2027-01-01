// Pure desktop-entry launch normalization for Launcher.qml.
// Fixes NixOS /usr/bin/* hardcoded Exec paths (e.g. /usr/bin/flatpak),
// strips empty Flatpak file-forwarding markers, and wraps Terminal=true apps.
// QJSEngine-safe (no object spread syntax).

const FIELD_CODE_RE = /^%[fFuUdDnNickvm]$/

export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function normalizeExecutable(bin) {
    if (typeof bin !== "string") return ""
    const trimmed = bin.trim()
    if (!trimmed) return ""
    if (trimmed.indexOf("/usr/bin/") === 0 && trimmed !== "/usr/bin/env") {
        const bare = trimmed.slice("/usr/bin/".length)
        if (bare && bare.indexOf("/") < 0) return bare
    }
    return trimmed
}

export function stripEmptyFileForwarding(args) {
    const list = toArray(args)
    const cleaned = []
    let hadForwardingMarkers = false
    let keptForwardedArg = false

    for (let i = 0; i < list.length; i++) {
        const tok = String(list[i] ?? "")
        if (!tok || FIELD_CODE_RE.test(tok)) continue

        if ((tok === "@@u" || tok === "@@") && i + 1 < list.length) {
            hadForwardingMarkers = true
            let j = i + 1
            const inner = []
            while (j < list.length && String(list[j] ?? "") !== "@@") {
                const item = String(list[j] ?? "")
                if (item && !FIELD_CODE_RE.test(item)) inner.push(item)
                j++
            }
            if (j < list.length && String(list[j] ?? "") === "@@") {
                if (inner.length > 0) {
                    keptForwardedArg = true
                    cleaned.push(tok)
                    for (let k = 0; k < inner.length; k++) cleaned.push(inner[k])
                    cleaned.push("@@")
                }
                i = j
                continue
            }
        }

        cleaned.push(tok)
    }

    if (hadForwardingMarkers && !keptForwardedArg) {
        const withoutFlag = []
        for (let i = 0; i < cleaned.length; i++) {
            if (cleaned[i] !== "--file-forwarding") withoutFlag.push(cleaned[i])
        }
        return withoutFlag
    }

    return cleaned
}

export function buildLaunchSpec(entry, terminalBin) {
    if (!entry) return null
    const raw = toArray(entry.command)
    if (raw.length === 0) return null

    const cleaned = stripEmptyFileForwarding(raw)
    if (cleaned.length === 0) return null

    cleaned[0] = normalizeExecutable(cleaned[0])
    if (!cleaned[0]) return null

    const wd = typeof entry.workingDirectory === "string" ? entry.workingDirectory.trim() : ""

    if (entry.runInTerminal) {
        const term = typeof terminalBin === "string" && terminalBin.trim() ? terminalBin.trim() : "alacritty"
        const wrapped = [term]
        if (wd) {
            wrapped.push("--working-directory")
            wrapped.push(wd)
        }
        wrapped.push("-e")
        for (let i = 0; i < cleaned.length; i++) wrapped.push(cleaned[i])
        return { command: wrapped, workingDirectory: "" }
    }

    return { command: cleaned, workingDirectory: wd }
}
