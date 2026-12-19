pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    readonly property color bg: colors.bg
    readonly property color fg: colors.fg
    readonly property color accent: colors.accent
    readonly property color dim: colors.dim
    readonly property color urgent: colors.urgent

    FileView {
        path: Qt.resolvedUrl("./colors.json")
        watchChanges: true
        onFileChanged: this.reload()

        adapter: JsonAdapter {
            id: colors
            // Match Mono until the generated palette loads.
            property string bg: "#0a0a0a"
            property string fg: "#d0d0d0"
            property string accent: "#ffffff"
            property string dim: "#8c8c8c"
            property string urgent: "#f0f0f0"
        }
    }
}
