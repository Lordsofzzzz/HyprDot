pragma Singleton

import QtQuick
import QtCore
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property alias enabled: filter.running
    property alias temperature: prefs.temperature
    property alias scheduled: prefs.scheduled
    property alias startTime: prefs.startTime
    property alias endTime: prefs.endTime

    Settings {
        id: prefs
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/hyprdot-night-light.ini"
        property int temperature: 4000
        property bool scheduled: false
        property string startTime: "20:00"
        property string endTime: "07:00"
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property string now: Qt.formatDateTime(clock.date, "HH:mm")
    readonly property bool inWindow: startTime < endTime
        ? now >= startTime && now < endTime
        : now >= startTime || now < endTime

    // A manual toggle lasts until the next schedule boundary.
    function applySchedule() {
        if (scheduled) enabled = inWindow
    }
    onInWindowChanged: applySchedule()
    onScheduledChanged: enabled = scheduled && inWindow

    Process {
        id: filter
        command: ["hyprsunset", "-t", String(root.temperature)]
    }

    onTemperatureChanged: if (enabled) update.restart()
    Timer {
        id: update
        interval: 100
        onTriggered: if (root.enabled)
            Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature", String(root.temperature)])
    }
}
