import Quickshell
import Quickshell.Services.Pipewire

Scope {
    id: root

    required property bool output
    required property bool input
    readonly property var currentDevice: output ? AudioStatus.sink : AudioStatus.source
    readonly property var devices: output || input
        ? Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.isSink === output) : []
    readonly property var streams: output
        ? Pipewire.nodes.values.filter(n => n.audio && n.isStream && n.isSink) : []

    PwObjectTracker { objects: root.streams }

    function selectDevice(device) {
        if (output) Pipewire.preferredDefaultAudioSink = device
        else if (input) Pipewire.preferredDefaultAudioSource = device
    }

    readonly property var audio: output ? AudioStatus.output : null
    readonly property var channels: audio?.channels ?? []
    readonly property var volumes: audio?.volumes ?? []
    readonly property int left: channels.indexOf(PwAudioChannel.FrontLeft)
    readonly property int right: channels.indexOf(PwAudioChannel.FrontRight)
    readonly property bool stereo: channels.length === 2 && volumes.length === 2 && left >= 0 && right >= 0
    readonly property real peak: stereo ? Math.max(volumes[left], volumes[right]) : 0
    readonly property int balance: peak ? Math.round(100 * (volumes[right] - volumes[left]) / peak) : 0

    function setBalance(value) {
        if (!peak) return
        const levels = []
        levels[left] = peak * (1 - Math.max(0, value) / 100)
        levels[right] = peak * (1 + Math.min(0, value) / 100)
        audio.volumes = levels
    }
}
