pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int pct: _pct
    property int _pct: 0

    signal changed(int newPct)

    property int pendingSteps: 0
    property bool writing: false

    function adjust(steps) {
        pendingSteps += steps
        applyPending()
    }

    function applyPending() {
        if (writing || pendingSteps === 0) return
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
                var parts = this.text.trim().split(",")
                if (parts.length >= 4) {
                    root._pct = parseInt(parts[3].replace("%", "")) || 0
                    root.changed(root._pct)
                }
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
        command: ["sh", "-c", "udevadm monitor --subsystem-match=backlight --udev"]
        running: true
        stdout: SplitParser {
            onRead: debounce.restart()
        }
    }

    Process {
        id: setProc
        onExited: {
            root.writing = false
            Qt.callLater(root.applyPending)
        }
    }

    Component.onCompleted: reader.running = true
}
