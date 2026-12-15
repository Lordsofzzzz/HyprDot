import QtQuick

Timer {
    property bool active: false
    property int duration: 0
    property double deadline: 0
    property int remaining: 0
    readonly property string status: !active ? "Off" : duration ? remaining + " min left" : "On"

    function enableFor(minutes) {
        duration = minutes
        remaining = minutes
        deadline = Date.now() + minutes * 60000
        active = true
    }

    onActiveChanged: if (!active) duration = 0
    running: active && duration > 0
    repeat: true
    interval: 1000
    onTriggered: {
        remaining = Math.ceil((deadline - Date.now()) / 60000)
        if (remaining <= 0) active = false
    }
}
