import test from "node:test"
import assert from "node:assert/strict"
import { execFile, execFileSync } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import {
    parsePalettesPayload,
    resolveWallpaperRestore,
    resolveApplyOutcome,
    formatStatusText,
    formatWallpaperCounter,
    buildApplyCommand,
} from "../quickshell/services/themeSelection.mjs"

const REPO_ROOT = path.resolve(import.meta.dirname, "..")
const THEME_APPLY = path.join(REPO_ROOT, "scripts/theme-apply")

function makeTempDir(prefix) {
    return fs.mkdtempSync(path.join(os.tmpdir(), prefix))
}

function copyDir(src, dst) {
    fs.mkdirSync(dst, { recursive: true })
    for (const entry of fs.readdirSync(src, { withFileTypes: true })) {
        const s = path.join(src, entry.name)
        const d = path.join(dst, entry.name)
        if (entry.isDirectory()) copyDir(s, d)
        else fs.copyFileSync(s, d)
    }
}

function makeSandbox() {
    const tmp = makeTempDir("hyprdot-theme-")
    const cfg = path.join(tmp, "config")
    const cache = path.join(tmp, "cache")
    const wpA = path.join(tmp, "wall-a.png")
    const wpB = path.join(tmp, "wall-b.png")
    const log = path.join(tmp, "adapter.log")
    const adapter = path.join(tmp, "adapter.sh")

    copyDir(path.join(REPO_ROOT, "templates"), path.join(cfg, "templates"))
    copyDir(path.join(REPO_ROOT, "themes"), path.join(cfg, "themes"))
    fs.mkdirSync(cache, { recursive: true })
    fs.writeFileSync(wpA, "PNG-A")
    fs.writeFileSync(wpB, "PNG-B")

    fs.writeFileSync(
        adapter,
        `#!/usr/bin/env bash
echo "$*" >> "${log}"
if [[ -n "\${ADAPTER_DELAY:-}" && "$1" == "wallpaper" ]]; then
    sleep "$ADAPTER_DELAY"
fi
if [[ "\${ADAPTER_FAIL:-}" == "$1" ]]; then
    echo "adapter failed on $1" >&2
    exit 1
fi
exit 0
`
    )
    fs.chmodSync(adapter, 0o755)

    const env = {
        ...process.env,
        XDG_CONFIG_HOME: cfg,
        XDG_CACHE_HOME: cache,
        THEME_ADAPTER: adapter,
    }
    return { tmp, cfg, cache, wpA, wpB, log, adapter, env }
}

function readLog(logPath) {
    if (!fs.existsSync(logPath)) return []
    return fs.readFileSync(logPath, "utf8").trim().split("\n").filter(Boolean)
}

test("parsePalettesPayload selects saved palette, defaults cleanly, and filters bad rows", () => {
    const payload = JSON.stringify({
        savedWallpaper: "/tmp/w.png",
        savedPalette: "fern",
        palettes: [
            { name: "cobalt", bg: "#010203", accent: "#112233", fg: "#ffffff" },
            { name: "broken", bg: "#000000", accent: "", fg: "#ffffff" },
            { name: "fern", bg: "#101010", accent: "#00ff00", fg: "#eeeeee" },
        ],
    })
    const parsed = parsePalettesPayload(payload)
    assert.equal(parsed.ok, true)
    assert.equal(parsed.savedWallpaper, "/tmp/w.png")
    assert.equal(parsed.palettes.length, 2)
    assert.equal(parsed.selectedPaletteIndex, 1)

    const unknown = parsePalettesPayload(JSON.stringify({ savedPalette: "missing", palettes: [{ name: "mono", bg: "#000", accent: "#fff", fg: "#ddd" }] }))
    assert.equal(unknown.selectedPaletteIndex, 0)

    const empty = parsePalettesPayload(JSON.stringify({ palettes: [] }))
    assert.equal(empty.selectedPaletteIndex, -1)

    assert.equal(parsePalettesPayload("{bad").ok, false)
})

test("resolveWallpaperRestore handles both async arrival orders, fallback, and cancellation", () => {
    const paths = ["/w/a.png", "/w/b.png", "/w/c.png"]

    // Order A: folderReady arrives before savedWallpaper
    assert.deepEqual(
        resolveWallpaperRestore({ restorePending: true, savedWallpaper: null }, paths, true),
        { resolved: false, index: -1, restorePending: true }
    )
    assert.deepEqual(
        resolveWallpaperRestore({ restorePending: true, savedWallpaper: "/w/b.png" }, paths, true),
        { resolved: true, index: 1, restorePending: false }
    )

    // Order B: savedWallpaper arrives before folderReady
    assert.deepEqual(
        resolveWallpaperRestore({ restorePending: true, savedWallpaper: "/w/c.png" }, [], false),
        { resolved: false, index: -1, restorePending: true }
    )
    assert.deepEqual(
        resolveWallpaperRestore({ restorePending: true, savedWallpaper: "/w/c.png" }, paths, true),
        { resolved: true, index: 2, restorePending: false }
    )

    // Missing saved wallpaper falls back to 0; empty folder falls back to -1
    assert.equal(resolveWallpaperRestore({ restorePending: true, savedWallpaper: "/w/gone.png" }, paths, true).index, 0)
    assert.equal(resolveWallpaperRestore({ restorePending: true, savedWallpaper: "/w/a.png" }, [], true).index, -1)

    // User cancellation blocks late restore
    assert.deepEqual(
        resolveWallpaperRestore({ restorePending: false, savedWallpaper: "/w/c.png" }, paths, true),
        { resolved: false, index: -1, restorePending: false }
    )
})

test("resolveApplyOutcome handles error, close, warning, and standalone modes", () => {
    assert.deepEqual(resolveApplyOutcome(1, 0, "", "bad palette\n", false), {
        outcome: "error",
        message: "bad palette",
    })
    assert.deepEqual(resolveApplyOutcome(1, 0, "", "", false), {
        outcome: "error",
        message: "Could not apply wallpaper.",
    })
    assert.deepEqual(resolveApplyOutcome(0, 0, JSON.stringify({ ok: true, warnings: [] }), "", false), {
        outcome: "close",
        message: "",
    })
    assert.deepEqual(
        resolveApplyOutcome(0, 0, JSON.stringify({ ok: true, warnings: ["GTK failed.", "Reload failed."] }), "", false),
        { outcome: "warning", message: "GTK failed. Reload failed." }
    )
    assert.deepEqual(
        resolveApplyOutcome(0, 0, JSON.stringify({ ok: true, warnings: ["GTK failed."] }), "", true),
        { outcome: "applied", message: "" }
    )
})

test("formatStatusText, formatWallpaperCounter, and buildApplyCommand", () => {
    assert.equal(formatStatusText({ applying: true }), "Applying wallpaper…")
    assert.equal(formatStatusText({ error: "boom" }), "boom")
    assert.equal(formatStatusText({ loading: true }), "Loading selection…")
    assert.equal(formatStatusText({ paletteCount: 0, themesDir: "/cfg/themes" }), "No palettes found in /cfg/themes")
    assert.equal(formatStatusText({ paletteCount: 2, wallpaperCount: 1, standalone: true }), "Apply selection  ↵")
    assert.equal(formatStatusText({ paletteCount: 2, wallpaperCount: 1, standalone: false }), "")

    assert.equal(formatWallpaperCounter(-1, 3, false, "a.png"), "")
    assert.equal(formatWallpaperCounter(0, 3, false, "a.png"), "1 / 3")
    assert.equal(formatWallpaperCounter(1, 3, true, "b.png"), "b.png   2 / 3")

    assert.deepEqual(buildApplyCommand("/s", "/w.png", "mono", false), ["bash", "/s", "--json", "/w.png", "mono"])
    assert.deepEqual(buildApplyCommand("/s", "/w.png", "mono", true), ["bash", "/s", "--json", "/w.png", "mono", "restore"])
})

test("scripts/theme-apply palettes supports tab and JSON output while skipping invalid palettes", () => {
    const sb = makeSandbox()
    try {
        // Add one invalid palette
        fs.mkdirSync(path.join(sb.cfg, "themes/broken"), { recursive: true })
        fs.writeFileSync(path.join(sb.cfg, "themes/broken/colors.toml"), 'background = "#000000"\n')

        const tabOut = execFileSync("bash", [THEME_APPLY, "palettes"], { env: sb.env, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] })
        assert.match(tabOut, /^cobalt\t#[0-9a-f]{6}\t#[0-9a-f]{6}$/m)
        assert.doesNotMatch(tabOut, /broken/)

        const jsonOut = execFileSync("bash", [THEME_APPLY, "palettes", "--json"], { env: sb.env, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] })
        const parsed = JSON.parse(jsonOut)
        assert.equal(parsed.savedWallpaper, "")
        assert.equal(parsed.savedPalette, "")
        assert.ok(parsed.palettes.some(p => p.name === "mono" && p.bg && p.accent && p.fg))
        assert.ok(!parsed.palettes.some(p => p.name === "broken"))
    } finally {
        fs.rmSync(sb.tmp, { recursive: true, force: true })
    }
})

test("scripts/theme-apply apply --json renders templates, skips redundant wallpaper set, and supports restore", () => {
    const sb = makeSandbox()
    try {
        const res1 = JSON.parse(execFileSync("bash", [THEME_APPLY, "--json", sb.wpA, "mono"], { env: sb.env, encoding: "utf8" }))
        assert.deepEqual(res1, { ok: true, warnings: [] })

        // All 6 templates rendered without unresolved {{ placeholders
        for (const rel of [
            "hypr/hyprlock.conf",
            "gtk-3.0/colors.css",
            "gtk-4.0/colors.css",
            "alacritty/colors.toml",
            "hypr/hyprland-colors.lua",
            "quickshell/colors.json",
        ]) {
            const content = fs.readFileSync(path.join(sb.cfg, rel), "utf8")
            const nonComments = content.split("\n").filter(l => !l.trim().startsWith("#")).join("\n")
            assert.doesNotMatch(nonComments, /\{\{/)
        }
        const log1 = readLog(sb.log)
        assert.ok(log1.some(l => l.startsWith(`wallpaper ${sb.wpA}`)))
        assert.ok(log1.some(l => l.startsWith("gtk ")))
        assert.ok(log1.includes("reload"))

        // Re-apply SAME wallpaper with different palette -> skips wallpaper adapter, runs reload
        fs.unlinkSync(sb.log)
        const res2 = JSON.parse(execFileSync("bash", [THEME_APPLY, "--json", sb.wpA, "fern"], { env: sb.env, encoding: "utf8" }))
        assert.deepEqual(res2, { ok: true, warnings: [] })
        const log2 = readLog(sb.log)
        assert.equal(log2.some(l => l.startsWith("wallpaper ")), false)
        assert.ok(log2.includes("reload"))

        // palettes --json reflects saved state
        const p = JSON.parse(execFileSync("bash", [THEME_APPLY, "palettes", "--json"], { env: sb.env, encoding: "utf8" }))
        assert.equal(p.savedWallpaper, sb.wpA)
        assert.equal(p.savedPalette, "fern")

        // restore mode uses transition=none
        fs.unlinkSync(sb.log)
        const res3 = JSON.parse(execFileSync("bash", [THEME_APPLY, "--json", "restore"], { env: sb.env, encoding: "utf8" }))
        assert.deepEqual(res3, { ok: true, warnings: [] })
        assert.ok(readLog(sb.log).includes(`wallpaper ${sb.wpA} none`))
    } finally {
        fs.rmSync(sb.tmp, { recursive: true, force: true })
    }
})

test("scripts/theme-apply rejects invalid palette and corrupt template before touching desktop", () => {
    const sb = makeSandbox()
    try {
        fs.mkdirSync(path.join(sb.cfg, "themes/incomplete"), { recursive: true })
        fs.writeFileSync(path.join(sb.cfg, "themes/incomplete/colors.toml"), 'background = "#111111"\n')

        assert.throws(() => {
            execFileSync("bash", [THEME_APPLY, "--json", sb.wpA, "incomplete"], { env: sb.env, stdio: ["ignore", "pipe", "pipe"] })
        })
        assert.deepEqual(readLog(sb.log), [])

        fs.appendFileSync(path.join(sb.cfg, "templates/quickshell.json"), "\n{{ does_not_exist }}\n")
        assert.throws(() => {
            execFileSync("bash", [THEME_APPLY, "--json", sb.wpA, "mono"], { env: sb.env, stdio: ["ignore", "pipe", "pipe"] })
        })
        assert.deepEqual(readLog(sb.log), [])
    } finally {
        fs.rmSync(sb.tmp, { recursive: true, force: true })
    }
})

test("scripts/theme-apply rolls back published files and wallpaper on mid-publish failure", () => {
    const sb = makeSandbox()
    const alacrittyDir = path.join(sb.cfg, "alacritty")
    try {
        execFileSync("bash", [THEME_APPLY, "--json", sb.wpA, "mono"], { env: sb.env })
        const beforeLock = fs.readFileSync(path.join(sb.cfg, "hypr/hyprlock.conf"), "utf8")
        const beforeGtk3 = fs.readFileSync(path.join(sb.cfg, "gtk-3.0/colors.css"), "utf8")
        const beforeGtk4 = fs.readFileSync(path.join(sb.cfg, "gtk-4.0/colors.css"), "utf8")
        const beforeState = fs.readFileSync(path.join(sb.cache, "hyprdot/state"), "utf8")

        fs.unlinkSync(sb.log)
        fs.chmodSync(alacrittyDir, 0o555)

        assert.throws(() => {
            execFileSync("bash", [THEME_APPLY, "--json", sb.wpB, "cobalt"], { env: sb.env, stdio: ["ignore", "pipe", "pipe"] })
        })

        // All early published outputs and state restored to mono / wpA
        assert.equal(fs.readFileSync(path.join(sb.cfg, "hypr/hyprlock.conf"), "utf8"), beforeLock)
        assert.equal(fs.readFileSync(path.join(sb.cfg, "gtk-3.0/colors.css"), "utf8"), beforeGtk3)
        assert.equal(fs.readFileSync(path.join(sb.cfg, "gtk-4.0/colors.css"), "utf8"), beforeGtk4)
        assert.equal(fs.readFileSync(path.join(sb.cache, "hyprdot/state"), "utf8"), beforeState)

        // Adapter was called to restore wpA with transition=none
        const logLines = readLog(sb.log)
        assert.ok(logLines.some(l => l.startsWith(`wallpaper ${sb.wpB}`)))
        assert.ok(logLines.includes(`wallpaper ${sb.wpA} none`))
    } finally {
        fs.chmodSync(alacrittyDir, 0o755)
        fs.rmSync(sb.tmp, { recursive: true, force: true })
    }
})

test("scripts/theme-apply surfaces non-fatal gtk and reload warnings in JSON and keeps pending marker", () => {
    const sb = makeSandbox()
    try {
        const gtkWarn = JSON.parse(execFileSync("bash", [THEME_APPLY, "--json", sb.wpA, "mono"], {
            env: { ...sb.env, ADAPTER_FAIL: "gtk" },
            encoding: "utf8",
        }))
        assert.equal(gtkWarn.ok, true)
        assert.deepEqual(gtkWarn.warnings, ["Could not set GTK theme"])

        const reloadWarn = JSON.parse(execFileSync("bash", [THEME_APPLY, "--json", sb.wpA, "fern"], {
            env: { ...sb.env, ADAPTER_FAIL: "reload" },
            encoding: "utf8",
        }))
        assert.equal(reloadWarn.ok, true)
        assert.deepEqual(reloadWarn.warnings, ["Hyprland reload failed. Reapply to retry."])
        assert.equal(fs.existsSync(path.join(sb.cache, "hyprdot/state.reload")), true)
    } finally {
        fs.rmSync(sb.tmp, { recursive: true, force: true })
    }
})

test("scripts/theme-apply serializes concurrent apply runs via flock", async () => {
    const sb = makeSandbox()
    try {
        const runAsync = (wp, pal) => new Promise((resolve, reject) => {
            execFile(
                "bash",
                [THEME_APPLY, "--json", wp, pal],
                { env: { ...sb.env, ADAPTER_DELAY: "0.2" }, encoding: "utf8" },
                (err, stdout, stderr) => {
                    if (err) reject(new Error(stderr || err.message))
                    else resolve(JSON.parse(stdout))
                }
            )
        })

        const [r1, r2] = await Promise.all([
            runAsync(sb.wpA, "cobalt"),
            runAsync(sb.wpB, "marigold"),
        ])
        assert.equal(r1.ok, true)
        assert.equal(r2.ok, true)

        const state = fs.readFileSync(path.join(sb.cache, "hyprdot/state"), "utf8").trim().split("\n")
        const qsColors = JSON.parse(fs.readFileSync(path.join(sb.cfg, "quickshell/colors.json"), "utf8"))
        const palettes = JSON.parse(execFileSync("bash", [THEME_APPLY, "palettes", "--json"], { env: sb.env, encoding: "utf8" }))
        const active = palettes.palettes.find(p => p.name === state[1])
        assert.ok(active)
        assert.equal(qsColors.bg, active.bg)
        assert.equal(qsColors.accent, active.accent)
    } finally {
        fs.rmSync(sb.tmp, { recursive: true, force: true })
    }
})
