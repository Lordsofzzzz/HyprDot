pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "quickSettings.mjs" as Logic

Singleton {
    id: root

    readonly property bool open: OverlayController.activeId === "quick-settings"
    readonly property var screen: OverlayController.activeScreen
    property string _page: ""
    readonly property string page: open ? _page : ""
    readonly property bool topLevelView: Logic.isTopLevelPage(page)
    property bool drilledDown: false
    readonly property var topViews: Logic.topPanelViews(Notifications.history.length > 0)

    Connections {
        target: OverlayController
        function onStateChanged() {
            if (!root.open) {
                root._page = ""
                root.drilledDown = false
            }
        }
    }

    function toggle(output, requestedPage) {
        const target = OverlayController.resolveScreen(output)
        const decision = Logic.decideBarToggle({
            isOpen: root.open,
            currentScreen: root.screen,
            targetScreen: target,
            currentPage: root._page,
            requestedPage: requestedPage || "",
        })
        if (decision.action === "open") {
            root.drilledDown = false
            root._page = decision.page
            OverlayController.open("quick-settings", output)
        } else if (decision.action === "switch") {
            root.drilledDown = false
            root._page = decision.page
        } else {
            OverlayController.close("quick-settings")
        }
    }

    function toggleClock(output) {
        toggle(output, Logic.resolveClockPage(Notifications.history.length))
    }

    function setPage(nextPage) {
        if (!root.open) return
        root.drilledDown = false
        root._page = Logic.normalizePage(nextPage)
    }

    function back() {
        if (!root.open) return
        root.drilledDown = false
        root._page = Logic.stepBackPage(root._page)
    }

    function cycleTopView() {
        if (!root.open) return false
        const next = Logic.nextPanelView(root._page, Notifications.history.length > 0, root.drilledDown)
        if (next === null) return false
        root.drilledDown = false
        root._page = next
        return true
    }

    function close() {
        OverlayController.close("quick-settings")
    }

    GlobalShortcut {
        name: "quicksettings"
        description: "Toggle quick settings"
        onPressed: root.toggle(null, "")
    }

    GlobalShortcut {
        name: "calendar"
        description: "Toggle calendar and notifications"
        onPressed: root.toggleClock(null)
    }

    IpcHandler {
        target: "quicksettings"
        function open(page: string) {
            root.toggle(null, page)
        }
    }
}
