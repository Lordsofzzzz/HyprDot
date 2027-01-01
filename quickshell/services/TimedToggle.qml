import QtQuick

Timer {
    property bool active: false
    property int duration: 0
    property int remainingSeconds: 0
    readonly property int remaining: Math.ceil(remainingSeconds / 60)
    readonly property string status: !active ? "Off" : duration ? remaining + " min left" : "On"

    function enableFor(minutes) {
        duration = minutes
        remainingSeconds = minutes * 60
        active = true
    }

    onActiveChanged: if (!active) {
        duration = 0
        remainingSeconds = 0
    }
    running: active && duration > 0
    repeat: true
    interval: 1000
    onTriggered: {
        remainingSeconds = Math.max(0, remainingSeconds - 1)
        if (remainingSeconds <= 0) active = false
    }
}
