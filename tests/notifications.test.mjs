import test from "node:test"
import assert from "node:assert/strict"
import {
    initialState,
    isEmptyNotification,
    normalizeNotification,
    upsertNotification,
    setNotificationHovered,
    removeActive,
    dismissAllActive,
    removeHistoryItem,
    clearHistoryState,
    formatRelativeTime,
} from "../quickshell/services/notifications.mjs"

test("empty notifications are ignored without touching active or history", () => {
    assert.equal(isEmptyNotification(null), true)
    assert.equal(isEmptyNotification({ appName: "", summary: "", body: "", image: "" }), true)
    const res = upsertNotification(initialState(), { id: 1, appName: "", summary: "", body: "", image: "" }, { nowMs: 1000 })
    assert.equal(res.ignored, true)
    assert.deepEqual(res.state, initialState())
})

test("normal notification populates active, history, previewBody, and expiry", () => {
    const res = upsertNotification(
        initialState(),
        {
            id: 1,
            appName: "Chat",
            summary: "Hi",
            body: "line one\n  line two\n\nline three",
            expireTimeout: -1,
            actions: [{ identifier: "reply", text: "Reply" }],
        },
        { nowMs: 1234 }
    )
    assert.equal(res.ignored, false)
    assert.equal(res.timerAction, "start")
    assert.equal(res.state.active.length, 1)
    assert.equal(res.state.history.length, 1)
    assert.equal(res.state.active[0].previewBody, "line one line two line three")
    assert.equal(res.state.active[0].timeoutMs, 5000)
    assert.equal(res.state.active[0].canExpire, true)
    assert.deepEqual(res.state.active[0].actions, [{ identifier: "reply", text: "Reply" }])

    const custom = normalizeNotification({ id: 2, summary: "s", expireTimeout: 2500 }, 2000)
    assert.equal(custom.timeoutMs, 2500)
    assert.equal(custom.canExpire, true)

    const sticky = normalizeNotification({ id: 3, summary: "s", expireTimeout: 0 }, 2000)
    assert.equal(sticky.canExpire, false)

    const crit = normalizeNotification({ id: 4, summary: "s", critical: true, expireTimeout: 1000 }, 2000)
    assert.equal(crit.critical, true)
    assert.equal(crit.canExpire, false)
})

test("transient notifications show in active and are excluded from history", () => {
    const saved = upsertNotification(initialState(), { id: 7, summary: "Saved" }, { nowMs: 100 })
    assert.equal(saved.state.history.length, 1)

    const replacedAsTransient = upsertNotification(
        saved.state,
        { id: 7, summary: "Ephemeral", transient: true },
        { nowMs: 200 }
    )
    assert.equal(replacedAsTransient.state.active.length, 1)
    assert.equal(replacedAsTransient.state.active[0].summary, "Ephemeral")
    assert.equal(replacedAsTransient.state.history.length, 0)
})

test("replacement coalescing preserves hovered state and controls timer restart", () => {
    const first = upsertNotification(initialState(), { id: 10, summary: "First" }, { nowMs: 100 })
    assert.equal(first.timerAction, "start")

    // Hover pauses timer
    const hovered = setNotificationHovered(first.state, 10, true)
    assert.equal(hovered.found, true)
    assert.equal(hovered.shouldRunTimer, false)

    // Replacement while hovered keeps hovered=true and keeps timer stopped
    const replacedHovered = upsertNotification(hovered.state, { id: 10, summary: "Second" }, { nowMs: 200 })
    assert.equal(replacedHovered.state.active.length, 1)
    assert.equal(replacedHovered.state.history.length, 1)
    assert.equal(replacedHovered.state.active[0].summary, "Second")
    assert.equal(replacedHovered.state.active[0].hovered, true)
    assert.equal(replacedHovered.timerAction, "stop")

    // Unhover resumes timer
    const unhovered = setNotificationHovered(replacedHovered.state, 10, false)
    assert.equal(unhovered.shouldRunTimer, true)

    // Replacement while unhovered restarts timer
    const replacedActive = upsertNotification(unhovered.state, { id: 10, summary: "Third" }, { nowMs: 300 })
    assert.equal(replacedActive.timerAction, "restart")

    // Replacement turning critical stops timer
    const replacedCrit = upsertNotification(replacedActive.state, { id: 10, summary: "Urgent", critical: true }, { nowMs: 400 })
    assert.equal(replacedCrit.timerAction, "stop")
})

test("maxActive evicts oldest active notifications and history caps at 30", () => {
    let state = initialState()
    const evicted = []
    for (let i = 1; i <= 35; i++) {
        const res = upsertNotification(state, { id: i, summary: "N" + i }, { maxActive: 3, maxHistory: 30, nowMs: i * 10 })
        state = res.state
        evicted.push(...res.evictedIds)
    }
    assert.deepEqual(state.active.map(n => n.notifId), [35, 34, 33])
    assert.equal(evicted.length, 32)
    assert.equal(evicted[0], 1)
    assert.equal(state.history.length, 30)
    assert.equal(state.history[0].notifId, 35)
    assert.equal(state.history[29].notifId, 6)
})

test("doNotDisturb archives non-transient notifications without showing toast and clears matching active", () => {
    const existing = upsertNotification(initialState(), { id: 5, summary: "Old" }, { nowMs: 100 })
    const dnd = upsertNotification(
        existing.state,
        { id: 5, summary: "Quiet" },
        { doNotDisturb: true, nowMs: 200 }
    )
    assert.deepEqual(dnd.suppressedIds, [5])
    assert.equal(dnd.state.active.length, 0)
    assert.equal(dnd.state.history.length, 1)
    assert.equal(dnd.state.history[0].summary, "Quiet")

    const transientDnd = upsertNotification(
        dnd.state,
        { id: 6, summary: "Skip", transient: true },
        { doNotDisturb: true, nowMs: 300 }
    )
    assert.deepEqual(transientDnd.suppressedIds, [6])
    assert.equal(transientDnd.state.history.length, 1)

    const criticalDnd = upsertNotification(
        transientDnd.state,
        { id: 7, summary: "Battery critically low", critical: true },
        { doNotDisturb: true, nowMs: 400 }
    )
    assert.deepEqual(criticalDnd.suppressedIds, [])
    assert.equal(criticalDnd.state.active.length, 1)
    assert.equal(criticalDnd.state.active[0].summary, "Battery critically low")
})

test("removeActive, dismissAllActive, removeHistoryItem, and clearHistoryState operate cleanly", () => {
    let state = upsertNotification(initialState(), { id: 1, summary: "A" }, { nowMs: 10 }).state
    state = upsertNotification(state, { id: 2, summary: "B" }, { nowMs: 20 }).state

    const rem = removeActive(state, 1)
    assert.equal(rem.removed, true)
    assert.deepEqual(rem.state.active.map(n => n.notifId), [2])
    assert.equal(rem.state.history.length, 2)

    const all = dismissAllActive(state)
    assert.deepEqual(all.dismissedIds, [2, 1])
    assert.equal(all.state.active.length, 0)
    assert.equal(all.state.history.length, 2)

    const remHist = removeHistoryItem(all.state, 1)
    assert.deepEqual(remHist.history.map(n => n.notifId), [2])

    const cleared = clearHistoryState(remHist)
    assert.equal(cleared.history.length, 0)
})

test("formatRelativeTime covers now, minutes, hours, days, and future clamping", () => {
    const now = 10_000_000
    assert.equal(formatRelativeTime(now + 5000, now), "now")
    assert.equal(formatRelativeTime(now - 59_000, now), "now")
    assert.equal(formatRelativeTime(now - 5 * 60_000, now), "5m")
    assert.equal(formatRelativeTime(now - 3 * 3600_000, now), "3h")
    assert.equal(formatRelativeTime(now - 2 * 86400_000, now), "2d")
})
