import test from "node:test"
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { mkdtempSync, writeFileSync, readFileSync, existsSync, chmodSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import {
    normalizePreview,
    normalizeHexColor,
    classifyText,
    parseCliphistLine,
    parseCliphistList,
    recordNativeEntry,
    removeEntry,
    filterEntries,
    nextSelection,
    clampSelection,
    thumbnailFilename,
    cliphistDeleteInput,
} from "../quickshell/services/clipboard.mjs"

test("normalizePreview collapses newlines and repeated whitespace", () => {
    assert.equal(normalizePreview("  hello\r\n\tworld   foo  "), "hello world foo")
    assert.equal(normalizePreview("   \n\t "), "")
})

test("normalizeHexColor expands 3-digit hex and strips alpha from 8-digit hex", () => {
    assert.equal(normalizeHexColor("#f0a"), "#ff00aa")
    assert.equal(normalizeHexColor("#ff91ae"), "#ff91ae")
    assert.equal(normalizeHexColor("#ff91aecc"), "#ff91ae")
    assert.equal(normalizeHexColor("ff91ae"), "")
    assert.equal(normalizeHexColor("#zzzzzz"), "")
})

test("classifyText distinguishes colors, urls, code, and plain text", () => {
    assert.deepEqual(classifyText("#ff91ae"), {
        kind: "color",
        preview: "#ff91ae",
        meta: "Color",
        hex: "#ff91ae",
    })
    assert.deepEqual(classifyText("https://quickshell.outfoxxed.me/docs/types"), {
        kind: "url",
        preview: "https://quickshell.outfoxxed.me/docs/types",
        meta: "quickshell.outfoxxed.me",
        hex: "",
    })
    assert.equal(classifyText("hyprctl dispatch global quickshell:clipboard").kind, "code")
    assert.equal(classifyText("const x = () => foo()").kind, "code")
    assert.equal(classifyText("Buy groceries on the way home").kind, "text")
})

test("parseCliphistLine parses text and binary image entries", () => {
    const img = parseCliphistLine("42\t[[ binary data 412 KiB png 1920x1080 ]]")
    assert.equal(img.id, "42")
    assert.equal(img.kind, "image")
    assert.equal(img.isImage, true)
    assert.equal(img.imageFormat, "png")
    assert.equal(img.preview, "Image · 1920 × 1080 PNG")
    assert.equal(img.meta, "412 KiB")
    assert.equal(img.rawLine, "42\t[[ binary data 412 KiB png 1920x1080 ]]")

    const jpeg = parseCliphistLine("43\t[[ binary data 1.2 MiB jpeg 800x600 ]]")
    assert.equal(jpeg.imageFormat, "jpg")

    // Untrusted SVGs must not be auto-decoded as raster thumbnails.
    const svg = parseCliphistLine("46\t[[ binary data 4 KiB svg 64x64 ]]")
    assert.equal(svg.isImage, false)

    const txt = parseCliphistLine("44\tnode --test tests/*.test.mjs")
    assert.equal(txt.id, "44")
    assert.equal(txt.kind, "code")
    assert.equal(txt.isImage, false)
    assert.equal(txt.preview, "node --test tests/*.test.mjs")

    assert.equal(parseCliphistLine("malformed line"), null)
    assert.equal(parseCliphistLine("45\t   "), null)
})

test("parseCliphistList skips blank lines and honors maxEntries", () => {
    const stdout = [
        "10\tfirst entry",
        "",
        "9\t#ff91ae",
        "8\thttps://example.com/a",
        "7\tignored by cap",
    ].join("\n")
    const entries = parseCliphistList(stdout, 3)
    assert.equal(entries.length, 3)
    assert.deepEqual(entries.map(e => e.id), ["10", "9", "8"])
})

test("recordNativeEntry deduplicates, promotes newest, ignores blanks, and caps length", () => {
    let list = []
    list = recordNativeEntry(list, "first", 3)
    list = recordNativeEntry(list, "second", 3)
    list = recordNativeEntry(list, "   \n ", 3)
    list = recordNativeEntry(list, "first", 3)
    assert.deepEqual(list.map(e => e.text), ["first", "second"])

    list = recordNativeEntry(list, "third", 3)
    list = recordNativeEntry(list, "fourth", 3)
    assert.deepEqual(list.map(e => e.text), ["fourth", "third", "first"])
})

test("removeEntry deletes by matching id without mutating input", () => {
    const entries = parseCliphistList("1\talpha\n2\tbeta\n3\tgamma")
    const next = removeEntry(entries, "2")
    assert.deepEqual(next.map(e => e.id), ["1", "3"])
    assert.equal(entries.length, 3)
})

test("filterEntries preserves recency on empty query and ranks matches by specificity", () => {
    const entries = parseCliphistList([
        "1\tmy hyprdot config",
        "2\thyprctl reload",
        "3\ta/b/hypr/keybinds.lua",
        "4\tnotes about colors",
    ].join("\n"))

    assert.deepEqual(filterEntries(entries, "").map(e => e.id), ["1", "2", "3", "4"])
    assert.deepEqual(filterEntries(entries, "hypr").map(e => e.id), ["2", "1", "3"])
    assert.deepEqual(filterEntries(entries, "missing"), [])
})

test("selection helpers wrap and clamp safely", () => {
    assert.equal(nextSelection(0, -1, 4), 3)
    assert.equal(nextSelection(3, 1, 4), 0)
    assert.equal(nextSelection(0, 1, 0), 0)
    assert.equal(clampSelection(5, 3), 2)
    assert.equal(clampSelection(-1, 3), 0)
    assert.equal(clampSelection(2, 0), 0)
})

test("thumbnailFilename and cliphistDeleteInput produce safe outputs", () => {
    assert.equal(thumbnailFilename("42", "PNG"), "clip-42.png")
    assert.equal(thumbnailFilename("../bad", "png"), "clip-bad.png")
    assert.equal(thumbnailFilename("", "png"), "")

    const entry = parseCliphistLine("7\thello world")
    assert.equal(cliphistDeleteInput(entry), "7\thello world\n")
    assert.equal(cliphistDeleteInput({}), "")
})

test("scripts/clipboard-store skips sensitive/password-manager offers and stores normal copies", () => {
    const dir = mkdtempSync(join(tmpdir(), "hyprdot-clip-"))
    try {
        const bin = join(dir, "bin")
        const log = join(dir, "stored.txt")
        execFileSync("mkdir", ["-p", bin])

        const wlPaste = join(bin, "wl-paste")
        writeFileSync(wlPaste, "#!/usr/bin/env sh\nprintf '%s\\n' \"$FAKE_TYPES\"\n")
        chmodSync(wlPaste, 0o755)

        const cliphist = join(bin, "cliphist")
        writeFileSync(cliphist, `#!/usr/bin/env sh\ncat >> "${log}"\nprintf '\\n' >> "${log}"\n`)
        chmodSync(cliphist, 0o755)

        const script = join(process.cwd(), "scripts/clipboard-store")
        const baseEnv = { ...process.env, PATH: `${bin}:${process.env.PATH}` }

        // 1. Sensitive CLIPBOARD_STATE skips storage
        execFileSync(script, [], {
            input: "super-secret-1",
            env: { ...baseEnv, CLIPBOARD_STATE: "sensitive", FAKE_TYPES: "text/plain" },
        })
        assert.equal(existsSync(log), false)

        // 2. Password manager MIME hint skips storage
        execFileSync(script, [], {
            input: "super-secret-2",
            env: { ...baseEnv, FAKE_TYPES: "text/plain\nx-kde-passwordManagerHint" },
        })
        assert.equal(existsSync(log), false)

        // 3. Normal text stores cleanly
        execFileSync(script, [], {
            input: "hello clipboard",
            env: { ...baseEnv, FAKE_TYPES: "text/plain;charset=utf-8" },
        })
        assert.equal(readFileSync(log, "utf8").trim(), "hello clipboard")
    } finally {
        rmSync(dir, { recursive: true, force: true })
    }
})
