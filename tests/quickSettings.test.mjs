import test from "node:test"
import assert from "node:assert/strict"
import {
    normalizePage,
    isTopLevelPage,
    resolveClockPage,
    topPanelViews,
    nextPanelView,
    stepBackPage,
    decideBarToggle,
} from "../quickshell/services/quickSettings.mjs"
import { buildCalendarCells } from "../quickshell/components/calendar.mjs"

test("resolveClockPage routes to Notifications only when history is non-empty", () => {
    assert.equal(resolveClockPage(0), "")
    assert.equal(resolveClockPage(-1), "")
    assert.equal(resolveClockPage(1), "Notifications")
    assert.equal(resolveClockPage(5), "Notifications")
})

test("topPanelViews and nextPanelView cycle top-level views and skip subpages", () => {
    assert.deepEqual(topPanelViews(true), ["", "Notifications", "System"])
    assert.deepEqual(topPanelViews(false), ["", "System"])

    assert.equal(nextPanelView("", true), "Notifications")
    assert.equal(nextPanelView("Notifications", true), "System")
    assert.equal(nextPanelView("System", true), "")

    assert.equal(nextPanelView("", false), "System")
    assert.equal(nextPanelView("System", false), "")

    assert.equal(nextPanelView("Wi-Fi", true), null)
    assert.equal(nextPanelView("Audio", false), null)
    assert.equal(nextPanelView("Battery", true), null)

    // Drill-down inside System (or any top-level view) suppresses Tab cycling
    assert.equal(nextPanelView("System", true, true), null)
    assert.equal(nextPanelView("System", false, true), null)
})

test("normalizePage and isTopLevelPage validate page graph membership", () => {
    assert.equal(normalizePage("Battery"), "Battery")
    assert.equal(normalizePage("Audio input"), "Audio input")
    assert.equal(normalizePage("Audio output"), "")
    assert.equal(normalizePage("Nonexistent"), "")
    assert.equal(normalizePage(null), "")

    assert.equal(isTopLevelPage(""), true)
    assert.equal(isTopLevelPage("Notifications"), true)
    assert.equal(isTopLevelPage("System"), true)
    assert.equal(isTopLevelPage("Battery"), false)
    assert.equal(isTopLevelPage("Wi-Fi"), false)
    assert.equal(isTopLevelPage("Nonexistent"), true)
})

test("stepBackPage unwinds Audio input to Audio and everything else to root", () => {
    assert.equal(stepBackPage("Audio input"), "Audio")
    assert.equal(stepBackPage("Audio"), "")
    assert.equal(stepBackPage("Battery"), "")
    assert.equal(stepBackPage("Notifications"), "")
    assert.equal(stepBackPage(""), "")
})

test("decideBarToggle prevents split-brain close after internal back navigation", () => {
    const s1 = { id: "s1" }
    const s2 = { id: "s2" }

    // Closed -> opens requested page
    assert.deepEqual(
        decideBarToggle({ isOpen: false, currentScreen: null, targetScreen: s1, currentPage: "", requestedPage: "Battery" }),
        { action: "open", page: "Battery" }
    )

    // Regression: open Battery -> stepBackPage to "" -> click Battery again switches to Battery (does NOT close)
    const afterBack = stepBackPage("Battery")
    assert.equal(afterBack, "")
    assert.deepEqual(
        decideBarToggle({ isOpen: true, currentScreen: s1, targetScreen: s1, currentPage: afterBack, requestedPage: "Battery" }),
        { action: "switch", page: "Battery" }
    )

    // Clicking Battery while already on Battery closes
    assert.deepEqual(
        decideBarToggle({ isOpen: true, currentScreen: s1, targetScreen: s1, currentPage: "Battery", requestedPage: "Battery" }),
        { action: "close", page: "" }
    )

    // Empty requestedPage while open on same screen closes
    assert.deepEqual(
        decideBarToggle({ isOpen: true, currentScreen: s1, targetScreen: s1, currentPage: "System", requestedPage: "" }),
        { action: "close", page: "" }
    )

    // Different monitor moves and opens requested page
    assert.deepEqual(
        decideBarToggle({ isOpen: true, currentScreen: s1, targetScreen: s2, currentPage: "Battery", requestedPage: "System" }),
        { action: "open", page: "System" }
    )

    // Invalid requested page normalizes to Controls root
    assert.deepEqual(
        decideBarToggle({ isOpen: false, currentScreen: null, targetScreen: s1, currentPage: "", requestedPage: "Bogus" }),
        { action: "open", page: "" }
    )
})

test("buildCalendarCells computes accurate December 2026 grid with today and weekend flags", () => {
    const cells = buildCalendarCells(2026, 11, new Date(2026, 11, 31))
    assert.equal(cells.length, 35)

    assert.equal(cells[0].day, 0)
    assert.equal(cells[1].day, 0)
    assert.equal(cells[2].day, 1)
    assert.equal(cells[2].weekend, false)

    assert.equal(cells[6].day, 5)
    assert.equal(cells[6].weekend, true)
    assert.equal(cells[7].day, 6)
    assert.equal(cells[7].weekend, true)

    assert.equal(cells[32].day, 31)
    assert.equal(cells[32].today, true)
    assert.equal(cells[32].weekend, false)
    assert.equal(cells.filter(c => c.today).length, 1)

    const nov = buildCalendarCells(2026, 10, new Date(2026, 11, 31))
    assert.equal(nov.filter(c => c.today).length, 0)
})
