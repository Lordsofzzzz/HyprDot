export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function initialState() {
    return { active: [], history: [] }
}

export function isEmptyNotification(n) {
    return !n || (!n.appName && !n.summary && !n.body && !n.image)
}

export function normalizeNotification(raw, nowMs, defaultTimeoutMs = 5000) {
    const r = raw || {}
    const body = r.body || ""
    const critical = !!r.critical
    const canExpire = !critical && r.expireTimeout !== 0
    const timeoutMs = r.expireTimeout > 0 ? r.expireTimeout : defaultTimeoutMs
    const actions = toArray(r.actions).map(a => ({
        identifier: a && a.identifier ? String(a.identifier) : "",
        text: a && a.text ? String(a.text) : "",
    }))
    return {
        notifId: r.id,
        summary: r.summary || "",
        body,
        previewBody: body.replace(/\s*\n\s*/g, " "),
        appName: r.appName || "",
        appIcon: r.appIcon || "",
        image: r.image || "",
        critical,
        transient: !!r.transient,
        canExpire,
        timeoutMs,
        actions,
        hovered: false,
        ts: nowMs,
    }
}

export function updateHistory(history, entry, maxHistory = 30) {
    const others = toArray(history).filter(item => item.notifId !== entry.notifId)
    if (entry.transient) return others
    const record = {
        notifId: entry.notifId,
        summary: entry.summary,
        body: entry.body,
        previewBody: entry.previewBody,
        appName: entry.appName,
        appIcon: entry.appIcon,
        critical: entry.critical,
        ts: entry.ts,
    }
    return [record, ...others].slice(0, maxHistory)
}

export function upsertNotification(state, raw, opts) {
    const current = state || initialState()
    const o = opts || {}
    const maxActive = o.maxActive > 0 ? o.maxActive : 5
    const maxHistory = o.maxHistory > 0 ? o.maxHistory : 30
    const defaultTimeoutMs = o.defaultTimeoutMs > 0 ? o.defaultTimeoutMs : 5000
    const nowMs = typeof o.nowMs === "number" ? o.nowMs : 0

    if (isEmptyNotification(raw)) {
        return {
            state: current,
            ignored: true,
            evictedIds: [],
            suppressedIds: [],
            timerAction: "none",
            entry: null,
        }
    }

    const entry = normalizeNotification(raw, nowMs, defaultTimeoutMs)
    const history = updateHistory(current.history, entry, maxHistory)

    if (o.doNotDisturb && !entry.critical) {
        const active = toArray(current.active).filter(item => item.notifId !== entry.notifId)
        return {
            state: { active, history },
            ignored: false,
            evictedIds: [],
            suppressedIds: [entry.notifId],
            timerAction: "stop",
            entry,
        }
    }

    const list = toArray(current.active)
    const existingIndex = list.findIndex(item => item.notifId === entry.notifId)
    if (existingIndex >= 0) {
        const existing = list[existingIndex]
        const updated = Object.assign({}, entry, { hovered: !!existing.hovered })
        const active = list.slice()
        active[existingIndex] = updated
        return {
            state: { active, history },
            ignored: false,
            evictedIds: [],
            suppressedIds: [],
            timerAction: updated.canExpire && !updated.hovered ? "restart" : "stop",
            entry: updated,
        }
    }

    const nextActive = [entry, ...list]
    const evictedIds = []
    while (nextActive.length > maxActive) {
        const popped = nextActive.pop()
        if (popped) evictedIds.push(popped.notifId)
    }
    return {
        state: { active: nextActive, history },
        ignored: false,
        evictedIds,
        suppressedIds: [],
        timerAction: entry.canExpire ? "start" : "stop",
        entry,
    }
}

export function setNotificationHovered(state, id, hovered) {
    const current = state || initialState()
    const list = toArray(current.active)
    const idx = list.findIndex(item => item.notifId === id)
    if (idx < 0) {
        return { state: current, found: false, shouldRunTimer: false, timeoutMs: 0 }
    }
    const updated = Object.assign({}, list[idx], { hovered: !!hovered })
    const active = list.slice()
    active[idx] = updated
    return {
        state: { active, history: current.history },
        found: true,
        shouldRunTimer: updated.canExpire && !updated.hovered,
        timeoutMs: updated.timeoutMs,
    }
}

export function removeActive(state, id) {
    const current = state || initialState()
    const list = toArray(current.active)
    const next = list.filter(item => item.notifId !== id)
    return {
        state: { active: next, history: current.history },
        removed: next.length !== list.length,
    }
}

export function dismissAllActive(state) {
    const current = state || initialState()
    const list = toArray(current.active)
    return {
        state: { active: [], history: current.history },
        dismissedIds: list.map(item => item.notifId),
    }
}

export function removeHistoryItem(state, id) {
    const current = state || initialState()
    return {
        active: current.active,
        history: toArray(current.history).filter(item => item.notifId !== id),
    }
}

export function clearHistoryState(state) {
    const current = state || initialState()
    return { active: current.active, history: [] }
}

export function formatRelativeTime(ts, nowMs) {
    const s = Math.max(0, (nowMs - ts) / 1000)
    if (s < 60) return "now"
    const m = Math.floor(s / 60)
    if (m < 60) return m + "m"
    const h = Math.floor(m / 60)
    if (h < 24) return h + "h"
    return Math.floor(h / 24) + "d"
}
