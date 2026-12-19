pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var output: sink?.audio ?? null
    readonly property var mic: source?.audio ?? null

    PwObjectTracker {
        objects: [sink, source]
    }

    readonly property int percent: Math.round((output?.volume ?? 0) * 100)
    readonly property string outputIcon: volumeIcon(percent, output?.muted, sink?.name?.startsWith("bluez"))

    function volumeIcon(level, muted, headphones = false) {
        if (muted) return "volume-off"
        if (headphones) return "headphones"
        if (level < 34) return "volume-low"
        return level < 67 ? "volume" : "volume-high"
    }
}
