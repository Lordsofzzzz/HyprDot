import QtQuick
import QtQuick.Layouts
import "../services"

BarIcon {
    readonly property bool speaker: symbol !== "volume-off" && symbol !== "headphones"
    sourceSize: speaker ? Qt.size(18, 18) : Qt.size(16, 16)
    Layout.margins: speaker ? 0 : 1

    symbol: AudioStatus.outputIcon
}
