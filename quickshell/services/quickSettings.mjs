export function resolveClockPage(historyCount) {
    return historyCount > 0 ? "Notifications" : ""
}

export function topPanelViews(hasNotifications) {
    return hasNotifications ? ["", "Notifications", "System"] : ["", "System"]
}

export function nextPanelView(currentPage, hasNotifications) {
    const views = topPanelViews(hasNotifications)
    const idx = views.indexOf(currentPage || "")
    if (idx === -1) return null
    return views[(idx + 1) % views.length]
}

export function stepBackPage(currentPage) {
    return currentPage === "Audio input" ? "Audio" : ""
}

export function decideBarToggle({ isOpen, currentScreen, targetScreen, currentPage, requestedPage }) {
    const next = requestedPage || ""
    if (!isOpen) return { action: "open", page: next }
    if (targetScreen && currentScreen !== targetScreen) return { action: "open", page: next }
    if (next && next !== (currentPage || "")) return { action: "switch", page: next }
    return { action: "close", page: "" }
}
