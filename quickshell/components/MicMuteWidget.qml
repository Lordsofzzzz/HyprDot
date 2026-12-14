import QtQuick
import Quickshell.Services.Pipewire
import "../"

BarIcon {
    readonly property var mic: Pipewire.defaultAudioSource
    visible: !!mic?.ready && !!mic?.audio?.muted
    symbol: "mic-off"
    color: Colors.urgent
}
