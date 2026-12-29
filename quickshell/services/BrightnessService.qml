pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "session.mjs" as Logic

Singleton {
    id: root

    readonly property int pct: Math.max(0, _pct)
    property int _pct: -1 // The first valid reading sets the baseline.

    signal feedback(string icon, string label, real progress)

    readonly property bool available: _pct >= 0
    property int target: -1
    property bool writing: false

    function setPercent(value) {
        target = Logic.clampBrightnessPercent(value)
        applyPending()
    }

    function applyPending() {
        if (writing || target < 0) return
        writing = true
        setProc.exec(["brightnessctl", "set", target + "%"])
        target = -1
    }

    Process {
        id: reader
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = Logic.parseBrightnessOutput(this.text)
                if (value < 0 || value === root._pct) return
                const previous = root._pct
                root._pct = value
                if (previous >= 0) {
                    const fb = Logic.formatBrightnessOsd(value)
                    root.feedback(fb.icon, fb.label, fb.progress)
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
