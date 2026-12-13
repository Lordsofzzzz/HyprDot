pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int pct: Math.max(0, _pct)
    property int _pct: -1 // The first valid reading sets the baseline.

    signal changed(int newPct)

    readonly property bool available: _pct >= 0
    property int target: -1
    property int pendingSteps: 0
    property bool writing: false

    function setPercent(value) {
        target = Math.max(1, Math.min(100, Math.round(value)))
        pendingSteps = 0
        applyPending()
    }

    function adjust(steps) {
        pendingSteps += steps
        applyPending()
    }

    function applyPending() {
        if (writing) return
        if (target >= 0) {
            writing = true
            setProc.exec(["brightnessctl", "set", target + "%"])
            target = -1
            return
        }
        if (pendingSteps === 0) return
        // Match the Hyprland brightness keys and combine steps received during a write.
        const amount = Math.min(100, Math.abs(pendingSteps) * 2)
        const direction = pendingSteps > 0 ? "+" : "-"
        pendingSteps = 0
        writing = true
        setProc.exec(["brightnessctl", "-e4", "-n2", "set", amount + "%" + direction])
    }

    Process {
        id: reader
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = parseInt(this.text.trim().split(",")[3], 10)
                if (isNaN(value) || value < 0 || value > 100 || value === root._pct) return
                const previous = root._pct
                root._pct = value
                if (previous >= 0) root.changed(value)
            }
        }
    }

    Timer {
        id: debounce
        interval: 50
        onTriggered: reader.running = true
    }

    Process {
        id: watcher
        command: ["udevadm", "monitor", "--subsystem-match=backlight", "--udev"]
        running: true
        onExited: code => console.warn("Backlight monitor exited with code", code)
        stdout: SplitParser {
            onRead: debounce.restart()
        }
    }

    Process {
        id: setProc
        onExited: (code, status) => {
            root.writing = false
            if (code === 0 && status === 0) debounce.restart()
            Qt.callLater(root.applyPending)
        }
    }

    Component.onCompleted: reader.running = true
}
