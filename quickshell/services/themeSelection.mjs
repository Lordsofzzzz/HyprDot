export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function parsePalettesPayload(text) {
    if (!text || typeof text !== "string") {
        return { ok: false, savedWallpaper: "", savedPalette: "", palettes: [], selectedPaletteIndex: -1 }
    }
    let parsed
    try {
        parsed = JSON.parse(text)
    } catch (_) {
        return { ok: false, savedWallpaper: "", savedPalette: "", palettes: [], selectedPaletteIndex: -1 }
    }
    if (!parsed || typeof parsed !== "object" || !Array.isArray(parsed.palettes)) {
        return { ok: false, savedWallpaper: "", savedPalette: "", palettes: [], selectedPaletteIndex: -1 }
    }

    const savedWallpaper = typeof parsed.savedWallpaper === "string" ? parsed.savedWallpaper : ""
    const savedPalette = typeof parsed.savedPalette === "string" ? parsed.savedPalette : ""
    const palettes = []
    let selectedPaletteIndex = -1

    for (let i = 0; i < parsed.palettes.length; i++) {
        const p = parsed.palettes[i]
        if (!p || !p.name || !p.bg || !p.accent || !p.fg) continue
        if (p.name === savedPalette) selectedPaletteIndex = palettes.length
        palettes.push({
            name: String(p.name),
            bg: String(p.bg),
            accent: String(p.accent),
            fg: String(p.fg),
        })
    }

    if (selectedPaletteIndex < 0 && palettes.length > 0) selectedPaletteIndex = 0
    return { ok: true, savedWallpaper, savedPalette, palettes, selectedPaletteIndex }
}

export function resolveWallpaperRestore(state, wallpaperPaths, folderReady) {
    const pending = !!(state && state.restorePending)
    const saved = state ? state.savedWallpaper : null
    if (!pending || saved === null || !folderReady) {
        return { resolved: false, index: -1, restorePending: pending }
    }
    const list = toArray(wallpaperPaths)
    let index = list.length > 0 ? 0 : -1
    for (let i = 0; i < list.length; i++) {
        if (list[i] === saved) {
            index = i
            break
        }
    }
    return { resolved: true, index, restorePending: false }
}

export function resolveApplyOutcome(exitCode, exitStatus, stdoutText, stderrText, standalone) {
    if (exitCode !== 0 || exitStatus !== 0) {
        const message = (stderrText || "").trim() || "Could not apply wallpaper."
        return { outcome: "error", message }
    }
    let warnings = []
    if (stdoutText && typeof stdoutText === "string") {
        try {
            const parsed = JSON.parse(stdoutText)
            if (parsed && Array.isArray(parsed.warnings)) {
                warnings = parsed.warnings.filter(w => typeof w === "string" && w.length > 0)
            }
        } catch (_) {
            warnings = []
        }
    }
    if (standalone) {
        return { outcome: "applied", message: "" }
    }
    if (warnings.length > 0) {
        return { outcome: "warning", message: warnings.join(" ") }
    }
    return { outcome: "close", message: "" }
}

export function formatStatusText(opts) {
    const o = opts || {}
    if (o.applying) return "Applying wallpaper…"
    if (o.error) return o.error
    if (o.loading) return "Loading selection…"
    if (!o.paletteCount) return "No palettes found in " + (o.themesDir || "")
    if (o.standalone && o.wallpaperCount) return "Apply selection  ↵"
    return ""
}

export function formatWallpaperCounter(currentIndex, count, hovered, fileName) {
    if (currentIndex < 0 || count <= 0) return ""
    const prefix = hovered && fileName ? fileName + "   " : ""
    return prefix + (currentIndex + 1) + " / " + count
}

export function buildApplyCommand(scriptPath, wallpaperPath, paletteName, standalone) {
    const args = ["bash", scriptPath, "--json", wallpaperPath, paletteName]
    if (standalone) args.push("restore")
    return args
}
