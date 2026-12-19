pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Shared overlay state so widgets and popups can talk without wiring props.
Singleton {
    signal toggleCalendar(var output)
    signal toggleQuickSettings(var output, string page)

    function toggle(panel, output) {
        if (!output) {
            const focused = Hyprland.focusedMonitor
            output = focused && Quickshell.screens.find(screen => Hyprland.monitorFor(screen) === focused)
        }
        if (panel.visible && (!output || panel.screen === output)) {
            panel.visible = false
            return
        }
        if (output) panel.screen = output
        panel.visible = true
    }

    property bool quickSettingsOpen: false
    property alias keepAwake: awake.active
    TimedToggle { id: awake }
    readonly property alias awakeTimer: awake

    // True while the calendar + notifications panel is on screen.
    // Toasts hide while it is open (new items show in the panel list instead).
    property bool calendarOpen: false
}
