pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire as QsPipewire
import "audio.mjs" as Logic

Singleton {
    id: root

    property bool outputPageOpen: false
    property bool inputPageOpen: false

    readonly property var _sink: QsPipewire.Pipewire.defaultAudioSink
    readonly property var _source: QsPipewire.Pipewire.defaultAudioSource
    readonly property var _output: _sink?.audio ?? null
    readonly property var _mic: _source?.audio ?? null

    signal outputFeedback(string icon, string label, real progress)
    signal micFeedback(string icon, string label, real progress)

    QsPipewire.PwObjectTracker {
        objects: [root._sink, root._source]
    }

    readonly property bool hasOutput: !!_output
    readonly property bool hasMic: !!_mic
    readonly property int outputPercent: Logic.toPercent(_output?.volume)
    readonly property bool outputMuted: !!_output?.muted
    readonly property string outputIcon: Logic.volumeIcon(
        outputPercent,
        outputMuted,
        Logic.isHeadphonesSink(_sink?.name)
    )
    readonly property string outputSliderIcon: Logic.volumeIcon(outputPercent, outputMuted, false)
    readonly property string outputDescription: _sink?.description || ""

    readonly property int micPercent: Logic.toPercent(_mic?.volume)
    readonly property bool micMuted: !!_mic?.muted
    readonly property bool micIndicatorVisible: !!_source?.ready && micMuted
    readonly property string micIcon: Logic.micIcon(micMuted)
    readonly property string micDescription: _source?.description || ""

    readonly property var items: outputPageOpen || inputPageOpen
        ? Logic.toArray(QsPipewire.Pipewire.nodes.values).filter(
            n => n.audio && !n.isStream && n.isSink === root.outputPageOpen
        )
        : []
    readonly property int currentIndex: Math.max(0, items.indexOf(outputPageOpen ? _sink : _source))
    readonly property string emptyText: "No audio devices"
    readonly property bool managing: false
    readonly property string error: ""

    readonly property var streams: outputPageOpen
        ? Logic.toArray(QsPipewire.Pipewire.nodes.values).filter(n => n.audio && n.isStream && n.isSink)
        : []

    QsPipewire.PwObjectTracker {
        objects: root.streams
    }

    readonly property var _stereoState: outputPageOpen
        ? Logic.computeStereoState(
            _output?.channels ?? [],
            _output?.volumes ?? [],
            QsPipewire.PwAudioChannel.FrontLeft,
            QsPipewire.PwAudioChannel.FrontRight
        )
        : ({ stereo: false, left: -1, right: -1, peak: 0, balance: 0, canAdjust: false })

    readonly property bool stereo: outputPageOpen && _stereoState.stereo
    readonly property bool canAdjustBalance: stereo && _stereoState.canAdjust
    readonly property int balance: _stereoState.balance

    QsPipewire.PwNodePeakMonitor {
        id: _inputPeak
        enabled: root.inputPageOpen && root.hasMic && !root.micMuted
        node: enabled ? root._source : null
    }

    readonly property real inputLevel: Logic.normalizedPeak(_inputPeak.enabled, _inputPeak.peak)

    function _emitOutputFeedback() {
        if (!_output) return
        const fb = Logic.formatOutputOsd(_output.volume, _output.muted, Logic.isHeadphonesSink(_sink?.name))
        outputFeedback(fb.icon, fb.label, fb.progress)
    }

    function _emitMicFeedback() {
        if (!_mic) return
        const fb = Logic.formatMicOsd(_mic.muted)
        micFeedback(fb.icon, fb.label, fb.progress)
    }

    Connections {
        target: root._output
        function onVolumeChanged() { root._emitOutputFeedback() }
        function onMutedChanged() { root._emitOutputFeedback() }
    }

    Connections {
        target: root._mic
        function onMutedChanged() { root._emitMicFeedback() }
    }

    function setOutputPercent(pct) {
        if (_output) _output.volume = Logic.toVolume(pct)
    }

    function toggleOutputMute() {
        if (_output) _output.muted = !_output.muted
    }

    function setMicPercent(pct) {
        if (_mic) _mic.volume = Logic.toVolume(pct)
    }

    function toggleMicMute() {
        if (_mic) _mic.muted = !_mic.muted
    }

    function describeItem(node) {
        const current = outputPageOpen ? _sink : _source
        return Logic.describeAudioDevice(node, node === current)
    }

    function activate(node) {
        if (!node) return
        if (outputPageOpen) QsPipewire.Pipewire.preferredDefaultAudioSink = node
        else if (inputPageOpen) QsPipewire.Pipewire.preferredDefaultAudioSource = node
    }

    function setBalance(value) {
        const levels = Logic.computeBalancedVolumes(_stereoState, value)
        if (levels && _output) _output.volumes = levels
    }

    function describeStream(stream) {
        return Logic.describeAudioStream({
            appName: stream?.properties?.["application.name"] || "",
            description: stream?.description || "",
            name: stream?.name || "",
            volume: stream?.audio?.volume,
            muted: stream?.audio?.muted,
        })
    }

    function setStreamPercent(stream, pct) {
        if (stream?.audio) stream.audio.volume = Logic.toVolume(pct)
    }

    function toggleStreamMute(stream) {
        if (stream?.audio) stream.audio.muted = !stream.audio.muted
    }
}
