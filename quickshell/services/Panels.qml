pragma Singleton

import QtQuick
import Quickshell

// Shared overlay state so widgets and popups can talk without wiring props.
Singleton {
    signal toggleCalendar()
    signal toggleQuickSettings(var output, string page)
    property bool quickSettingsOpen: false
    property alias keepAwake: awake.active
    TimedToggle { id: awake }
    readonly property alias awakeTimer: awake

    // True while the calendar + notifications panel is on screen.
    // Toasts hide while it is open (new items show in the panel list instead).
    property bool calendarOpen: false
}
