pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland as QsHyprland
import "overlayController.mjs" as Logic

Singleton {
    id: root

    property var _state: Logic.initialState()
    readonly property string activeId: _state?.activeId ?? ""
    readonly property var activeScreen: _state?.activeScreen ?? null
    readonly property bool suppressOsd: Logic.shouldSuppressOsd(_state)
    readonly property bool suppressToasts: Logic.shouldSuppressToasts(_state)

    signal stateChanged()

    function resolveScreen(output) {
        return Logic.resolveTargetScreen(
            output,
            QsHyprland.Hyprland.focusedMonitor,
            Quickshell.screens,
            screen => QsHyprland.Hyprland.monitorFor(screen)
        )
    }

    function open(id, output) {
        _state = Logic.openOverlay(_state, id, resolveScreen(output))
        stateChanged()
    }

    function toggle(id, output) {
        _state = Logic.toggleOverlay(_state, id, resolveScreen(output))
        stateChanged()
    }

    function close(id) {
        const next = Logic.closeOverlay(_state, id || "")
        if (next !== _state) {
            _state = next
            stateChanged()
        }
    }
}
