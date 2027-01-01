export const PAGES = {
    "": { parent: "", topLevel: true },
    "Notifications": { parent: "", topLevel: true },
    "System": { parent: "", topLevel: true },
    "Battery": { parent: "", topLevel: false },
    "Wi-Fi": { parent: "", topLevel: false },
    "Bluetooth": { parent: "", topLevel: false },
    "Audio": { parent: "", topLevel: false },
    "Audio input": { parent: "Audio", topLevel: false },
    "Keep awake": { parent: "", topLevel: false },
    "Do not disturb": { parent: "", topLevel: false },
    "Night light": { parent: "", topLevel: false },
}

export function normalizePage(page) {
    const key = typeof page === "string" ? page : ""
    return Object.prototype.hasOwnProperty.call(PAGES, key) ? key : ""
}

export function isTopLevelPage(page) {
    return PAGES[normalizePage(page)].topLevel
}

export function resolveClockPage(historyCount) {
    return historyCount > 0 ? "Notifications" : ""
}

export function topPanelViews(hasNotifications) {
    return hasNotifications ? ["", "Notifications", "System"] : ["", "System"]
}

export function nextPanelView(currentPage, hasNotifications, drilledDown = false) {
    if (drilledDown) return null
    const views = topPanelViews(hasNotifications)
    const idx = views.indexOf(normalizePage(currentPage))
    if (idx === -1) return null
    return views[(idx + 1) % views.length]
}

export function stepBackPage(currentPage) {
    return PAGES[normalizePage(currentPage)].parent
}

export function decideBarToggle({ isOpen, currentScreen, targetScreen, currentPage, requestedPage }) {
    const cur = normalizePage(currentPage)
    const next = normalizePage(requestedPage)
    if (!isOpen) return { action: "open", page: next }
    if (targetScreen && currentScreen !== targetScreen) return { action: "open", page: next }
    if (next && next !== cur) return { action: "switch", page: next }
    return { action: "close", page: "" }
}
