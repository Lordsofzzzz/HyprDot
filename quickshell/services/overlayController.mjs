export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function initialState() {
    return { activeId: "", activeScreen: null, activePage: "" }
}

export function resolveTargetScreen(explicitScreen, focusedMonitor, screens, monitorFor) {
    if (explicitScreen) return explicitScreen
    if (!focusedMonitor || typeof monitorFor !== "function") return null
    const list = toArray(screens)
    for (let i = 0; i < list.length; i++) {
        if (monitorFor(list[i]) === focusedMonitor) return list[i]
    }
    return null
}

export function toggleOverlay(state, id, targetScreen, page = "") {
    if (!id) return initialState()
    const current = state || initialState()
    if (current.activeId === id && (!targetScreen || current.activeScreen === targetScreen)) {
        return initialState()
    }
    return {
        activeId: id,
        activeScreen: targetScreen || null,
        activePage: page || "",
    }
}

export function closeOverlay(state, id = "") {
    const current = state || initialState()
    if (!id || current.activeId === id) return initialState()
    return current
}

export function shouldSuppressOsd(state) {
    return !!(state && state.activeId === "quick-settings")
}

export function shouldSuppressToasts(state) {
    return !!(state && state.activeId === "calendar")
}
