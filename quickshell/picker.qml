import QtQuick
import Quickshell
import "."

ShellRoot {
    // Generating Colors.qml must not reload the picker before the apply finishes.
    Component.onCompleted: Quickshell.watchFiles = false

    WallpaperPicker {
        standalone: true
        Component.onCompleted: visible = true
        onApplied: Qt.quit()
    }
}
