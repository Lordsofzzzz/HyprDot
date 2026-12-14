import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire

BarIcon {
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property int pct: Math.round((sink?.audio?.volume ?? 0) * 100)

    readonly property bool speaker: symbol !== "volume-off" && symbol !== "headphones"
    sourceSize: speaker ? Qt.size(18, 18) : Qt.size(16, 16)
    Layout.margins: speaker ? 0 : 1

    symbol: sink?.audio?.muted ? "volume-off"
          : sink?.name.startsWith("bluez") ? "headphones"
          : pct < 34 ? "volume-low"
          : pct < 67 ? "volume" : "volume-high"
}
