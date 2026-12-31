pragma Singleton

import QtQuick
import Quickshell

Singleton {
    TimedToggle {
        id: _timer
    }

    readonly property TimedToggle timer: _timer
    property alias active: _timer.active
    readonly property alias duration: _timer.duration
    readonly property alias status: _timer.status

    function enableFor(minutes) {
        _timer.enableFor(minutes)
    }

    function toggle() {
        _timer.active = !_timer.active
    }
}
