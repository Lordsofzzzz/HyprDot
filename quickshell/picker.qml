import QtQuick
import Quickshell
import "."

ShellRoot {
    WallpaperPicker {
        standalone: true
        Component.onCompleted: visible = true
        onApplied: Qt.quit()
        onDismissed: Qt.quit()
    }
}
