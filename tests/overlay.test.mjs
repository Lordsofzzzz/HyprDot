import test from "node:test"
import assert from "node:assert/strict"
import {
    initialState,
    resolveTargetScreen,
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

test("toggleOverlay handles open, same-monitor close, null-screen close, move, and mutual exclusion", () => {
    const s1 = { id: "s1" }
    const s2 = { id: "s2" }

    // Open closed overlay
    const opened = toggleOverlay(initialState(), "quick-settings", s1, "Battery")
    assert.deepEqual(opened, { activeId: "quick-settings", activeScreen: s1, activePage: "Battery" })

    // Same overlay on same monitor closes
    assert.deepEqual(toggleOverlay(opened, "quick-settings", s1, ""), initialState())

    // Same overlay with null target screen closes
    assert.deepEqual(toggleOverlay(opened, "quick-settings", null, ""), initialState())

    // Same overlay on a different monitor moves and updates page
    const moved = toggleOverlay(opened, "quick-settings", s2, "Wi-Fi")
    assert.deepEqual(moved, { activeId: "quick-settings", activeScreen: s2, activePage: "Wi-Fi" })

    // Opening another overlay closes the previous one (mutual exclusion)
    for (const id of ["calendar", "launcher", "powermenu", "wallpaper"]) {
        const next = toggleOverlay(moved, id, s2, "")
        assert.deepEqual(next, { activeId: id, activeScreen: s2, activePage: "" })
    }

    // Empty id resets state
    assert.deepEqual(toggleOverlay(moved, "", s1, ""), initialState())
})

test("closeOverlay guards against stale focus-grab close races", () => {
    const s1 = { id: "s1" }
    const openLauncher = toggleOverlay(initialState(), "launcher", s1, "")

    // Stale focus-grab clear from previous overlay "calendar" must NOT close "launcher"
    assert.equal(closeOverlay(openLauncher, "calendar"), openLauncher)

    // Matching close clears state
    assert.deepEqual(closeOverlay(openLauncher, "launcher"), initialState())

    // Wildcard close clears state
    assert.deepEqual(closeOverlay(openLauncher, ""), initialState())
})

test("suppression predicates target only quick-settings and calendar", () => {
    assert.equal(shouldSuppressOsd({ activeId: "quick-settings" }), true)
    assert.equal(shouldSuppressOsd({ activeId: "calendar" }), false)
    assert.equal(shouldSuppressOsd(initialState()), false)

    assert.equal(shouldSuppressToasts({ activeId: "calendar" }), true)
    assert.equal(shouldSuppressToasts({ activeId: "launcher" }), false)
    assert.equal(shouldSuppressToasts(initialState()), false)
})
