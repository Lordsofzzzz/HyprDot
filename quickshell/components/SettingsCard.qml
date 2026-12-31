import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
import "../services"
import ".."

Item {
    id: root
    signal closeRequested()

    readonly property string page: QuickSettings.page
    readonly property bool topLevelView: page === "" || page === "Notifications" || page === "System"
    readonly property int dotsReserve: topLevelView ? 28 : 0
    readonly property int contentPadding: 28
    readonly property int topAlignedY: contentPadding - 4
    readonly property bool mediaVisible: MediaPlayback.hasPlayer
    readonly property int leftWidth: Math.round(width * 0.56)
    readonly property int rightWidth: Math.max(0, width - leftWidth - 1)
    readonly property real leftImplicitHeight: (page === "" ? body.implicitHeight + body.y
        : (pageLoader.implicitHeight || 0) + topAlignedY) + contentPadding + dotsReserve

    property Item opener: null
    property Item lastTile: null
    property bool _ready: false

    Binding { target: MediaPlayback; property: "active"; value: root.page === "" }

    implicitHeight: Math.max(leftImplicitHeight, calendar.implicitHeight + 2 * contentPadding)
    focus: true

    function resetCalendar() {
        calendar.resetToToday()
    }

    function visibleTiles() {
        return [wifiTile, btTile, dndTile, awakeTile, nightTile].filter(t => t && t.visible)
    }

    function focusToggleRow(reason) {
        const tiles = visibleTiles()
        if (tiles.length === 0) return false
        const target = (lastTile && lastTile.visible) ? lastTile : tiles[0]
        target.forceActiveFocus(reason ?? Qt.TabFocusReason)
        return true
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

    function focusFirstControl() {
        if (!focusToggleRow(Qt.OtherFocusReason)) root.forceActiveFocus()
    }

    function syncPageView(fromNavigation) {
        if (page === "") {
            if (!fromNavigation) {
                opener = null
                lastTile = null
                root.forceActiveFocus(Qt.OtherFocusReason)
                return
            }
            if (opener?.visible) {
                const target = opener
                opener = null
                if (typeof target.focusSlider === "function") target.focusSlider()
                else target.forceActiveFocus(Qt.TabFocusReason)
            } else if (!focusToggleRow(Qt.TabFocusReason)) {
                root.forceActiveFocus(Qt.OtherFocusReason)
            }
        } else {
            pageLoader.item?.focusDefault()
        }
    }

    function openPage(title, button) {
        opener = button
        QuickSettings.setPage(title)
    }

    function back() {
        if (pageLoader.item?.handleBack()) return
        QuickSettings.back()
    }

    onPageChanged: {
        if (_ready && page === "") bodyEnter.restart()
        Qt.callLater(() => syncPageView(true))
    }

    Keys.onEscapePressed: page ? back() : closeRequested()
    Keys.onLeftPressed: if (page === "") focusToggleRow(Qt.BacktabFocusReason)
    Keys.onRightPressed: if (page === "") focusToggleRow(Qt.TabFocusReason)
    Keys.onUpPressed: if (page === "") stepControlsRow("toggles", -1)
    Keys.onDownPressed: if (page === "") focusToggleRow(Qt.TabFocusReason)

    Shortcut {
        sequences: ["Tab"]
        context: Qt.WindowShortcut
        enabled: root.visible && !(pageLoader.item?.blocksShortcuts)
            && (root.page === "" || root.page === "Notifications" || root.page === "System")
        onActivated: QuickSettings.cycleTopView()
    }

    Shortcut {
        sequences: ["["]
        context: Qt.WindowShortcut
        enabled: root.visible && !(pageLoader.item?.blocksShortcuts)
        onActivated: calendar.shiftMonth(-1)
    }

    Shortcut {
        sequences: ["]"]
        context: Qt.WindowShortcut
        enabled: root.visible && !(pageLoader.item?.blocksShortcuts)
        onActivated: calendar.shiftMonth(1)
    }

    Shortcut {
        sequences: ["0", "Home"]
        context: Qt.WindowShortcut
        enabled: root.visible && !(pageLoader.item?.blocksShortcuts)
        onActivated: calendar.resetToToday()
    }

    Component.onCompleted: {
        syncPageView(false)
        _ready = true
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

    // Default Controls view: 5 flush edge-aligned toggles, 2 full-width sliders, inline media when a player is active.
    ColumnLayout {
        id: body
        visible: root.page === ""
        x: root.contentPadding
        y: root.mediaVisible ? root.topAlignedY : root.contentPadding + 10
        width: Math.max(0, root.leftWidth - 2 * root.contentPadding)
        spacing: root.mediaVisible ? 22 : 32
        transform: Translate { id: bodySlide; y: 0 }

        ParallelAnimation {
            id: bodyEnter
            NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { target: bodySlide; property: "y"; from: 5; to: 0; duration: 140; easing.type: Easing.OutCubic }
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
                onContextRequested: root.openPage("Wi-Fi", this)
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
                onContextRequested: root.openPage("Bluetooth", this)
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
                onContextRequested: root.openPage("Do not disturb", this)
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
                onContextRequested: root.openPage("Keep awake", this)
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
                onContextRequested: root.openPage("Night light", this)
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
                onContextRequested: root.openPage("Audio", this)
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
                property real pendingPos: -1
                property int repeatCount: 0
                value: pendingPos >= 0 ? pendingPos : MediaPlayback.seekPosition

                Timer {
                    id: seekPendingReset
                    interval: 450
                    onTriggered: seek.pendingPos = -1
                }

                Connections {
                    target: MediaPlayback
                    function onTitleChanged() {
                        seekPendingReset.stop()
                        seek.pendingPos = -1
                        seek.repeatCount = 0
                    }
                }

                function nudge(direction, event) {
                    if (MediaPlayback.seekDuration <= 0) return
                    repeatCount = event.isAutoRepeat ? repeatCount + 1 : 0
                    const deltaSeconds = direction * MediaPlayback.seekStep(
                        !!(event.modifiers & Qt.ShiftModifier), repeatCount)
                    const base = pendingPos >= 0 ? pendingPos : MediaPlayback.seekPosition
                    const next = Math.max(0, Math.min(MediaPlayback.seekDuration, base + deltaSeconds))
                    const dx = (next - base) / MediaPlayback.seekDuration * availableWidth
                    pendingPos = next
                    seekPendingReset.restart()
                    if (Math.abs(dx) > 0.1) pulseWave(dx)
                    MediaPlayback.seekTo(next)
                }

                Keys.onUpPressed: root.stepControlsRow("seek", -1)
                Keys.onDownPressed: root.stepControlsRow("seek", 1)
                Keys.onLeftPressed: event => nudge(-1, event)
                Keys.onRightPressed: event => nudge(1, event)
                Keys.onReleased: event => {
                    if (!event.isAutoRepeat && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
                        repeatCount = 0
                    }
                    event.accepted = false
                }
                Keys.onSpacePressed: if (MediaPlayback.canTogglePlaying) MediaPlayback.togglePlaying()

                onPressedChanged: {
                    if (pressed) {
                        seekPendingReset.stop()
                        pendingPos = -1
                        MediaPlayback.beginSeekDrag()
                    } else {
                        MediaPlayback.endSeekDrag(value)
                    }
                }
                onMoved: if (!pressed) MediaPlayback.seekTo(value)
            }
        }
    }

    // Domain-owned sub-pages loaded lazily behind the uniform page interface.
    Loader {
        id: pageLoader
        active: root.page !== ""
        x: root.contentPadding
        y: root.topAlignedY
        width: body.width
        height: root.page === "Notifications"
            ? Math.max(implicitHeight, root.height - root.topAlignedY - root.contentPadding - root.dotsReserve)
            : implicitHeight
        sourceComponent: root.page === "Notifications" ? notificationsPage
            : root.page === "Wi-Fi" ? networkPage
            : root.page === "Bluetooth" ? bluetoothPage
            : (root.page === "Audio" || root.page === "Audio output") ? audioOutputPage
            : root.page === "Audio input" ? audioInputPage
            : root.page === "Keep awake" ? keepAwakePage
            : root.page === "Do not disturb" ? dndPage
            : root.page === "Night light" ? nightLightPage
            : root.page === "System" ? systemPage
            : root.page === "Battery" ? batteryPage
            : null
        transform: Translate { id: pageSlide; y: 0 }

        ParallelAnimation {
            id: pageEnter
            NumberAnimation { target: pageLoader; property: "opacity"; from: 0; to: 1; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { target: pageSlide; property: "y"; from: 5; to: 0; duration: 140; easing.type: Easing.OutCubic }
        }

        onLoaded: {
            item?.focusDefault()
            if (root._ready) pageEnter.restart()
        }
    }

    Connections {
        target: pageLoader.item
        ignoreUnknownSignals: true
        function onBackRequested() { root.back() }
    }

    Component { id: notificationsPage; NotificationsView {} }
    Component { id: networkPage; NetworkPage {} }
    Component { id: bluetoothPage; BluetoothPage {} }
    Component { id: audioOutputPage; AudioPage { inputMode: false } }
    Component { id: audioInputPage; AudioPage { inputMode: true } }
    Component { id: keepAwakePage; CountdownPage { title: "Keep awake"; timer: IdleInhibit.timer } }
    Component { id: dndPage; CountdownPage { title: "Do not disturb"; timer: Notifications.quietTimer } }
    Component { id: nightLightPage; NightLightPage {} }
    Component { id: systemPage; SystemPage {} }
    Component { id: batteryPage; BatteryPage {} }

    // Quiet top-level view indicator dots (Controls · Notifications · System).
    Row {
        id: viewDots
        visible: root.topLevelView
        anchors.horizontalCenter: body.horizontalCenter
        y: root.height - root.contentPadding - 23
        spacing: 4

        Repeater {
            model: QuickSettings.topViews

            Item {
                id: dotSlot
                required property string modelData
                readonly property bool current: modelData === root.page
                readonly property bool unread: modelData === "Notifications" && !current

                width: 16
                height: 16

                Rectangle {
                    anchors.centerIn: parent
                    width: dotSlot.current || dotSlot.unread ? 5 : 4
                    height: width
                    radius: width / 2
                    color: dotSlot.unread ? Colors.accent
                        : dotSlot.current || dotArea.containsMouse ? Colors.fg
                        : Colors.dim
                    opacity: dotArea.containsMouse || dotSlot.current ? 1.0
                        : dotSlot.unread ? 0.75
                        : 0.45
                    Behavior on color { ColorAnimation { duration: 100 } }
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                }

                MouseArea {
                    id: dotArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: QuickSettings.setPage(dotSlot.modelData)
                }
            }
        }
    }

    // Single inset 1px vertical hairline divider between Left and Right columns.
    Rectangle {
        x: root.leftWidth
        y: root.contentPadding
        width: 1
        height: Math.max(0, root.height - 2 * root.contentPadding)
        color: Config.glassBorder
    }

    CalendarView {
        id: calendar
        x: root.leftWidth + 1 + root.contentPadding
        y: root.contentPadding
        width: Math.max(0, root.rightWidth - 2 * root.contentPadding)
    }
}
