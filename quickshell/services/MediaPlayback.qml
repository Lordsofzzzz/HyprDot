pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris as QsMpris
import "mediaPlayback.mjs" as Logic

Singleton {
    id: root

    property bool active: false
    property bool dragging: false

    property var _chosenPlayer: null
    property var _lastSeek: null
    property var _dragState: null
    property var _seekBuffer: Logic.createSeekBuffer()

    readonly property var _players: Logic.toArray(QsMpris.Mpris.players.values)
    readonly property var _player: Logic.selectPlayer(_players, _chosenPlayer)
    readonly property var _seekState: Logic.computeSeekState(_player, _lastSeek)
    readonly property string _trackKey: _player ? String(_player.uniqueId) : ""

    on_PlayerChanged: _clearSeekBuffer()
    on_TrackKeyChanged: _clearSeekBuffer()

    readonly property bool hasPlayer: !!_player
    readonly property bool canCycle: _players.length > 1
    readonly property string title: _player?.trackTitle || _player?.identity || ""
    readonly property string artist: _player?.trackArtist || ""
    readonly property bool isPlaying: !!_player?.isPlaying
    readonly property bool canRaise: !!_player?.canRaise
    readonly property bool canGoPrevious: !!_player?.canGoPrevious
    readonly property bool canTogglePlaying: !!_player?.canTogglePlaying
    readonly property bool canGoNext: !!_player?.canGoNext

    readonly property bool seekVisible: _seekState.visible
    readonly property bool seekEnabled: _seekState.enabled
    readonly property real seekDuration: _seekState.duration
    readonly property real seekPosition: Logic.effectiveSeekPosition(_player, _seekState, _seekBuffer)

    function _clearSeekBuffer() {
        _seekSettle.stop()
        _seekBuffer = Logic.createSeekBuffer()
    }

    function cycle(delta) {
        _chosenPlayer = Logic.cyclePlayer(_players, _player, delta)
    }

    function raise() {
        if (_player?.canRaise) _player.raise()
    }

    function previous() {
        if (_player?.canGoPrevious) _player.previous()
    }

    function togglePlaying() {
        if (_player?.canTogglePlaying) _player.togglePlaying()
    }

    function next() {
        if (_player?.canGoNext) _player.next()
    }

    function beginSeekDrag() {
        _clearSeekBuffer()
        dragging = true
        _dragState = _player ? { player: _player, track: _player.uniqueId } : null
    }

    function endSeekDrag(value) {
        dragging = false
        const result = Logic.finishDrag(_player, _dragState, value, _seekState)
        _dragState = null
        if (result.action === "seek" && result.shouldSeek) {
            _lastSeek = result.lastSeek
            _player.position = result.position
        } else {
            _player?.positionChanged()
        }
    }

    function seekTo(value) {
        if (dragging) return
        const result = Logic.commitBufferedSeek(_player, _seekState, value)
        if (result.shouldSeek) {
            _lastSeek = result.lastSeek
            _seekBuffer = result.buffer
            _seekSettle.restart()
            _player.position = result.position
        }
    }

    function nudgeSeek(direction, coarse, isAutoRepeat) {
        if (dragging) return 0
        const result = Logic.stepSeekBuffer(_player, _seekState, _seekBuffer, direction, {
            coarse: !!coarse,
            isAutoRepeat: !!isAutoRepeat,
        })
        if (!result.changed) return 0
        _lastSeek = result.lastSeek
        _seekBuffer = result.buffer
        _seekSettle.restart()
        _player.position = result.position
        return result.delta
    }

    function resetSeekRepeat() {
        _seekBuffer = Logic.clearSeekRepeat(_seekBuffer)
    }

    function formatTimestamp(seconds) {
        return Logic.formatTimestamp(seconds)
    }

    function seekStep(coarse, repeatCount) {
        return Logic.seekStepSeconds(seekDuration, !!coarse, repeatCount || 0)
    }

    Timer {
        id: _seekSettle
        interval: 450
        onTriggered: root._seekBuffer = Logic.createSeekBuffer()
    }

    Timer {
        running: root.active && root.seekVisible && !root.dragging && root.isPlaying
        interval: 500
        repeat: true
        onTriggered: root._player?.positionChanged()
    }
}
