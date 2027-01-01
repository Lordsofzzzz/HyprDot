import test from "node:test"
import assert from "node:assert/strict"
import {
    normalizeExecutable,
    stripEmptyFileForwarding,
    buildLaunchSpec,
} from "../quickshell/services/launcher.mjs"

test("normalizeExecutable rewrites /usr/bin/<name> except /usr/bin/env for NixOS PATH resolution", () => {
    assert.equal(normalizeExecutable("/usr/bin/flatpak"), "flatpak")
    assert.equal(normalizeExecutable("/usr/bin/env"), "/usr/bin/env")
    assert.equal(normalizeExecutable("/nix/store/abc/bin/distrobox"), "/nix/store/abc/bin/distrobox")
    assert.equal(normalizeExecutable("alacritty"), "alacritty")
    assert.equal(normalizeExecutable(""), "")
})

test("stripEmptyFileForwarding drops empty @@u @@ pairs and unused --file-forwarding", () => {
    assert.deepEqual(
        stripEmptyFileForwarding([
            "/usr/bin/flatpak", "run", "--branch=stable", "--file-forwarding",
            "md.obsidian.Obsidian", "@@u", "%U", "@@",
        ]),
        ["/usr/bin/flatpak", "run", "--branch=stable", "md.obsidian.Obsidian"]
    )

    assert.deepEqual(
        stripEmptyFileForwarding([
            "flatpak", "run", "--file-forwarding", "app.id", "@@", "@@",
        ]),
        ["flatpak", "run", "app.id"]
    )

    // Preserves non-empty forwarded arguments
    assert.deepEqual(
        stripEmptyFileForwarding([
            "flatpak", "run", "--file-forwarding", "app.id", "@@u", "https://example.com", "@@",
        ]),
        ["flatpak", "run", "--file-forwarding", "app.id", "@@u", "https://example.com", "@@"]
    )
})

test("buildLaunchSpec fixes /usr/bin/flatpak entries and wraps Terminal=true apps in alacritty", () => {
    const flatpak = buildLaunchSpec({
        command: [
            "/usr/bin/flatpak", "run", "--branch=stable", "--arch=x86_64",
            "--command=obsidian.sh", "--file-forwarding", "md.obsidian.Obsidian", "@@u", "@@",
        ],
        runInTerminal: false,
        workingDirectory: "",
    })
    assert.deepEqual(flatpak, {
        command: [
            "flatpak", "run", "--branch=stable", "--arch=x86_64",
            "--command=obsidian.sh", "md.obsidian.Obsidian",
        ],
        workingDirectory: "",
    })

    const btop = buildLaunchSpec({
        command: ["btop"],
        runInTerminal: true,
        workingDirectory: "/home/aditya",
    })
    assert.deepEqual(btop, {
        command: ["alacritty", "--working-directory", "/home/aditya", "-e", "btop"],
        workingDirectory: "",
    })

    const distrobox = buildLaunchSpec({
        command: ["/nix/store/abc-distrobox/bin/distrobox", "enter", "dev"],
        runInTerminal: true,
        workingDirectory: "",
    })
    assert.deepEqual(distrobox, {
        command: ["alacritty", "-e", "/nix/store/abc-distrobox/bin/distrobox", "enter", "dev"],
        workingDirectory: "",
    })

    assert.equal(buildLaunchSpec(null), null)
    assert.equal(buildLaunchSpec({ command: [] }), null)
})
