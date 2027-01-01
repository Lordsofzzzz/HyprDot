import QtQuick
import QtQuick.Layouts
import "../services"
import ".."

ColumnLayout {
    id: root

    signal pageRequested(string title, string openerKey)
    signal closeRequested()

    readonly property bool mediaVisible: MediaPlayback.hasPlayer
    property Item lastTile: null

    Binding { target: MediaPlayback; property: "active"; value: true }

    spacing: root.mediaVisible ? 22 : 32

    function visibleTiles() {
        return [wifiTile, btTile, dndTile, awakeTile, nightTile].filter(t => t && t.visible)
    }

    function tileForKey(key) {
        if (key === "Wi-Fi") return wifiTile
        if (key === "Bluetooth") return btTile
        if (key === "Do not disturb") return dndTile
        if (key === "Keep awake") return awakeTile
        if (key === "Night light") return nightTile
        return null
    }

    function focusToggleRow(reason) {
        const tiles = visibleTiles()
        if (tiles.length === 0) return false
        const target = (lastTile && lastTile.visible) ? lastTile : tiles[0]
        target.forceActiveFocus(reason ?? Qt.TabFocusReason)
        return true
    }

    function focusOpener(openerKey) {
        if (openerKey === "Audio" && volRow.visible) {
            volRow.focusSlider()
            return true
        }
        const tile = tileForKey(openerKey)
        if (tile && tile.visible) {
            tile.forceActiveFocus(Qt.TabFocusReason)
            return true
        }
        return focusToggleRow(Qt.TabFocusReason)
    }

    function stepTile(tile, delta) {
        const tiles = visibleTiles()
        const idx = tiles.indexOf(tile)
        if (idx < 0 || tiles.length === 0) return
        tiles[(idx + delta + tiles.length) % tiles.length].forceActiveFocus(
            delta > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason)
    }

    function focusControlsRow(rowIndex, reason) {
        const rows = []
        if (visibleTiles().length > 0) rows.push(() => focusToggleRow(reason))
        if (volRow.visible) rows.push(() => volRow.focusSlider())
        if (briRow.visible) rows.push(() => briRow.focusSlider())
        if (root.mediaVisible) rows.push(() => playBtn.forceActiveFocus(reason ?? Qt.TabFocusReason))
        if (root.mediaVisible && seek.visible && seek.enabled) rows.push(() => seek.forceActiveFocus(reason ?? Qt.TabFocusReason))
        if (rows.length === 0) return
        rows[((rowIndex % rows.length) + rows.length) % rows.length]()
    }

    function stepControlsRow(currentTag, delta) {
        const tags = []
        if (visibleTiles().length > 0) tags.push("toggles")
        if (volRow.visible) tags.push("vol")
        if (briRow.visible) tags.push("bri")
        if (root.mediaVisible) tags.push("media")
        if (root.mediaVisible && seek.visible && seek.enabled) tags.push("seek")
        const idx = tags.indexOf(currentTag)
        if (idx < 0 || tags.length === 0) return
        focusControlsRow(idx + delta, delta > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason)
    }

    component LabelText: Text {
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: Colors.fg
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Tile: SettingsIconButton {
        property bool onState: false
        implicitWidth: 36
        implicitHeight: 32
        onActiveFocusChanged: if (activeFocus) root.lastTile = this
        Keys.onLeftPressed: root.stepTile(this, -1)
        Keys.onRightPressed: root.stepTile(this, 1)
        Keys.onUpPressed: root.stepControlsRow("toggles", -1)
        Keys.onDownPressed: root.stepControlsRow("toggles", 1)
        tint: onState ? Colors.accent : Colors.fg
    }

    RowLayout {
        id: togglesRow
        spacing: 0
        Layout.fillWidth: true

        Tile {
            id: wifiTile
            visible: Network.wifiAvailable
            text: "Wi-Fi"
            contextHint: "Right-click for devices"
            symbol: Network.wifiSymbol
            onState: Network.wifiEnabled
            detail: Network.wifiDetail
            onClicked: Network.toggleWifi()
            onContextRequested: root.pageRequested("Wi-Fi", "Wi-Fi")
        }
        Item { Layout.fillWidth: true; visible: Network.wifiAvailable }
        Tile {
            id: btTile
            visible: Bluetooth.available
            text: "Bluetooth"
            contextHint: "Right-click for devices"
            symbol: Bluetooth.symbol
            onState: Bluetooth.enabled
            detail: Bluetooth.detail
            onClicked: Bluetooth.toggleEnabled()
            onContextRequested: root.pageRequested("Bluetooth", "Bluetooth")
        }
        Item { Layout.fillWidth: true; visible: Bluetooth.available }
        Tile {
            id: dndTile
            text: "Do not disturb"
            contextHint: "Right-click for duration"
            symbol: onState ? "moon-filled" : "moon"
            onState: Notifications.doNotDisturb
            detail: Notifications.quietStatus
            onClicked: Notifications.toggleDoNotDisturb()
            onContextRequested: root.pageRequested("Do not disturb", "Do not disturb")
        }
        Item { Layout.fillWidth: true }
        Tile {
            id: awakeTile
            text: "Keep awake"
            contextHint: "Right-click for duration"
            symbol: onState ? "coffee-filled" : "coffee"
            onState: IdleInhibit.active
            detail: IdleInhibit.status
            onClicked: IdleInhibit.toggle()
            onContextRequested: root.pageRequested("Keep awake", "Keep awake")
        }
        Item { Layout.fillWidth: true }
        Tile {
            id: nightTile
            text: "Night light"
            contextHint: "Right-click for temperature and schedule"
            symbol: onState ? "sunset-filled" : "sunset"
            onState: NightLight.enabled
            detail: onState ? NightLight.temperature + " K" : "Off"
            onClicked: NightLight.enabled = !onState
            onContextRequested: root.pageRequested("Night light", "Night light")
        }
    }

    ColumnLayout {
        visible: Audio.hasOutput || BrightnessService.available
        Layout.fillWidth: true
        spacing: root.mediaVisible ? 14 : 18

        SettingsLevelRow {
            id: volRow
            visible: Audio.hasOutput
            Layout.fillWidth: true
            label: "Volume"
            contextHint: "Right-click for devices, mixer and microphone"
            detail: Audio.outputDescription
            symbol: Audio.outputSliderIcon
            percent: Audio.outputPercent
            interactive: Audio.hasOutput
            onSetLevel: value => Audio.setOutputPercent(value)
            onToggledMute: Audio.toggleOutputMute()
            onContextRequested: root.pageRequested("Audio", "Audio")
            onMoveUp: root.stepControlsRow("vol", -1)
            onMoveDown: root.stepControlsRow("vol", 1)
        }
        SettingsLevelRow {
            id: briRow
            visible: BrightnessService.available
            Layout.fillWidth: true
            label: "Brightness"
            symbol: "brightness"
            percent: BrightnessService.pct
            onSetLevel: value => BrightnessService.setPercent(value)
            onMoveUp: root.stepControlsRow("bri", -1)
            onMoveDown: root.stepControlsRow("bri", 1)
        }
    }

    ColumnLayout {
        visible: root.mediaVisible
        Layout.fillWidth: true
        Layout.leftMargin: 8
        spacing: 6

        RowLayout {
            spacing: 14

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 4

                Item {
                    id: titleClip
                    Layout.fillWidth: true
                    implicitHeight: title.implicitHeight
                    clip: true
                    readonly property bool scrolling: visible && width > 0 && title.width > width
                    readonly property real travel: title.width + 36

                    LabelText {
                        id: title
                        text: MediaPlayback.title
                        onTextChanged: if (titleClip.scrolling) scroll.restart()
                        NumberAnimation on x {
                            id: scroll
                            running: titleClip.scrolling
                            from: 0
                            to: -titleClip.travel
                            duration: Math.round(-to * 1000 / 32)
                            loops: Animation.Infinite
                            onStopped: title.x = 0
                        }
                    }
                    LabelText {
                        visible: titleClip.scrolling
                        x: title.x + titleClip.travel
                        text: title.text
                    }
                }

                LabelText {
                    Layout.fillWidth: true
                    text: MediaPlayback.artist
                    visible: !!text
                    font.pixelSize: Config.tinyFontSize
                    color: Colors.dim
                }

                TapHandler {
                    enabled: MediaPlayback.canRaise
                    onTapped: {
                        MediaPlayback.raise()
                        root.closeRequested()
                    }
                }

                WheelHandler {
                    enabled: MediaPlayback.canCycle
                    onWheel: event => {
                        if (!event.angleDelta.y) return
                        MediaPlayback.cycle(event.angleDelta.y)
                    }
                }
            }

            SettingsIconButton {
                id: prevBtn
                symbol: "previous"; text: "Previous"
                enabled: MediaPlayback.canGoPrevious
                Keys.onUpPressed: root.stepControlsRow("media", -1)
                Keys.onDownPressed: root.stepControlsRow("media", 1)
                Keys.onRightPressed: if (playBtn.enabled) playBtn.forceActiveFocus(Qt.TabFocusReason)
                onClicked: MediaPlayback.previous()
            }
            SettingsIconButton {
                id: playBtn
                symbol: MediaPlayback.isPlaying ? "pause" : "play"
                text: MediaPlayback.isPlaying ? "Pause" : "Play"
                enabled: MediaPlayback.canTogglePlaying
                Keys.onUpPressed: root.stepControlsRow("media", -1)
                Keys.onDownPressed: root.stepControlsRow("media", 1)
                Keys.onLeftPressed: if (prevBtn.enabled) prevBtn.forceActiveFocus(Qt.BacktabFocusReason)
                Keys.onRightPressed: if (nextBtn.enabled) nextBtn.forceActiveFocus(Qt.TabFocusReason)
                onClicked: MediaPlayback.togglePlaying()
            }
            SettingsIconButton {
                id: nextBtn
                symbol: "next"; text: "Next"
                enabled: MediaPlayback.canGoNext
                Keys.onUpPressed: root.stepControlsRow("media", -1)
                Keys.onDownPressed: root.stepControlsRow("media", 1)
                Keys.onLeftPressed: if (playBtn.enabled) playBtn.forceActiveFocus(Qt.BacktabFocusReason)
                onClicked: MediaPlayback.next()
            }
        }

        LevelSlider {
            id: seek
            Accessible.name: "Playback position"
            visible: MediaPlayback.seekVisible
            enabled: MediaPlayback.seekEnabled
            implicitHeight: 22
            Layout.leftMargin: -4
            stepSize: MediaPlayback.seekStep(false, 0)
            to: MediaPlayback.seekDuration
            value: MediaPlayback.seekPosition

            Keys.onUpPressed: root.stepControlsRow("seek", -1)
            Keys.onDownPressed: root.stepControlsRow("seek", 1)
            Keys.onLeftPressed: event => {
                const delta = MediaPlayback.nudgeSeek(-1, !!(event.modifiers & Qt.ShiftModifier), event.isAutoRepeat)
                if (delta !== 0 && MediaPlayback.seekDuration > 0) pulseWave(delta / MediaPlayback.seekDuration * availableWidth)
            }
            Keys.onRightPressed: event => {
                const delta = MediaPlayback.nudgeSeek(1, !!(event.modifiers & Qt.ShiftModifier), event.isAutoRepeat)
                if (delta !== 0 && MediaPlayback.seekDuration > 0) pulseWave(delta / MediaPlayback.seekDuration * availableWidth)
            }
            Keys.onReleased: event => {
                if (!event.isAutoRepeat && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
                    MediaPlayback.resetSeekRepeat()
                }
                event.accepted = false
            }
            Keys.onSpacePressed: if (MediaPlayback.canTogglePlaying) MediaPlayback.togglePlaying()

            onPressedChanged: {
                if (pressed) MediaPlayback.beginSeekDrag()
                else MediaPlayback.endSeekDrag(value)
            }
            onMoved: if (!pressed) MediaPlayback.seekTo(value)
        }
    }
}
