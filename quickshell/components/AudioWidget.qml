import QtQuick
import Quickshell.Services.Pipewire

BarIcon {
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property int pct: Math.round((sink?.audio?.volume ?? 0) * 100)

    symbol: sink?.audio?.muted ? "volume-off"
          : sink?.name.startsWith("bluez") ? "headphones"
          : pct < 34 ? "volume-low"
          : pct < 67 ? "volume" : "volume-high"
}
