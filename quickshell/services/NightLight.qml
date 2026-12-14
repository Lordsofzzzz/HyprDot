pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property alias enabled: filter.running
    property int temperature: 4000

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
