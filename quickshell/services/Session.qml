pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "session.mjs" as Logic

Singleton {
    readonly property var powerActions: Logic.POWER_ACTIONS

    function runPowerAction(actionId) {
        const cmd = Logic.buildPowerCommand(actionId)
        if (!cmd) return
        _powerProc.exec(cmd)
    }

    function focusWorkspace(workspaceId) {
        const cmd = Logic.buildWorkspaceFocusCommand(workspaceId)
        if (!cmd) return
        _wsProc.command = cmd
        _wsProc.running = true
    }

    Process {
        id: _powerProc
        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text.length > 0) print("[session] stderr:", this.text)
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) print("[session] command failed with exit code", exitCode)
        }
    }

    Process {
        id: _wsProc
    }
}
