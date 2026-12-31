import test from "node:test"
import assert from "node:assert/strict"
import {
    initialState,
    resolveTargetScreen,
    openOverlay,
    toggleOverlay,
    closeOverlay,
    shouldSuppressOsd,
    shouldSuppressToasts,
} from "../quickshell/services/overlayController.mjs"

test("resolveTargetScreen prefers explicit screen, falls back to focused monitor match", () => {
    const m1 = { name: "DP-1" }
    const m2 = { name: "HDMI-A-1" }
    const s1 = { id: "s1", monitor: m1 }
    const s2 = { id: "s2", monitor: m2 }
    const proxy = { 0: s1, 1: s2, length: 2 }
    const monitorFor = s => s.monitor

    assert.equal(resolveTargetScreen(s2, m1, proxy, monitorFor), s2)
    assert.equal(resolveTargetScreen(null, m2, proxy, monitorFor), s2)
    assert.equal(resolveTargetScreen(null, { name: "other" }, proxy, monitorFor), null)
    assert.equal(resolveTargetScreen(null, null, proxy, monitorFor), null)
})

test("openOverlay and toggleOverlay handle open, close, monitor move, and mutual exclusion", () => {
    const s1 = { id: "s1" }
    const s2 = { id: "s2" }

    // Open closed overlay
    const opened = openOverlay(initialState(), "quick-settings", s1)
    assert.deepEqual(opened, { activeId: "quick-settings", activeScreen: s1 })

    // Re-opening same overlay keeps it open and preserves screen if target is null
    assert.deepEqual(openOverlay(opened, "quick-settings", null), { activeId: "quick-settings", activeScreen: s1 })

    // Opening on another monitor moves cleanly
    assert.deepEqual(openOverlay(opened, "quick-settings", s2), { activeId: "quick-settings", activeScreen: s2 })

    // Toggle closes when already open on same screen or null target
    assert.deepEqual(toggleOverlay(opened, "quick-settings", s1), initialState())
    assert.deepEqual(toggleOverlay(opened, "quick-settings", null), initialState())

    // Toggle on another monitor moves instead of closing
    const moved = toggleOverlay(opened, "quick-settings", s2)
    assert.deepEqual(moved, { activeId: "quick-settings", activeScreen: s2 })

    // Mutual exclusion across all four overlays
    for (const id of ["launcher", "powermenu", "wallpaper"]) {
        const next = toggleOverlay(moved, id, s2)
        assert.deepEqual(next, { activeId: id, activeScreen: s2 })
    }

    // Empty id resets state
    assert.deepEqual(toggleOverlay(moved, "", s1), initialState())
    assert.deepEqual(openOverlay(moved, "", s1), initialState())
})

test("closeOverlay guards against stale focus-grab close races", () => {
    const s1 = { id: "s1" }
    const openLauncher = toggleOverlay(initialState(), "launcher", s1)

    assert.equal(closeOverlay(openLauncher, "quick-settings"), openLauncher)
    assert.deepEqual(closeOverlay(openLauncher, "launcher"), initialState())
    assert.deepEqual(closeOverlay(openLauncher, ""), initialState())
})

test("suppression predicates target the unified quick-settings overlay", () => {
    assert.equal(shouldSuppressOsd({ activeId: "quick-settings" }), true)
    assert.equal(shouldSuppressOsd({ activeId: "launcher" }), false)
    assert.equal(shouldSuppressOsd(initialState()), false)

    assert.equal(shouldSuppressToasts({ activeId: "quick-settings" }), true)
    assert.equal(shouldSuppressToasts({ activeId: "launcher" }), false)
    assert.equal(shouldSuppressToasts(initialState()), false)
})
