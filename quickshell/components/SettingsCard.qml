import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Controls.impl
import Quickshell
import "../services"
import "../"

Rectangle {
    id: root
    signal closeRequested()

    property string page: ""
    readonly property var deviceDomain: page === "Wi-Fi" ? Network
        : page === "Bluetooth" ? Bluetooth
        : (page === "Audio output" || page === "Audio input") ? Audio
        : null

    Binding { target: Network; property: "pageOpen"; value: root.page === "Wi-Fi" }
    Binding { target: Bluetooth; property: "pageOpen"; value: root.page === "Bluetooth" }
    Binding { target: Audio; property: "outputPageOpen"; value: root.page === "Audio output" }
    Binding { target: Audio; property: "inputPageOpen"; value: root.page === "Audio input" }
    Binding { target: MediaPlayback; property: "active"; value: root.currentView === body }
    Binding { target: Telemetry; property: "systemActive"; value: root.page === "System" }
    Binding { target: Telemetry; property: "systemMetric"; value: root.page === "System" ? (info.item?.metric ?? "") : "" }
    readonly property bool countdownOpen: page === "Keep awake" || page === "Do not disturb"
    readonly property bool countdownActive: page === "Keep awake" ? IdleInhibit.active
        : page === "Do not disturb" ? Notifications.doNotDisturb : false
    readonly property int countdownDuration: page === "Keep awake" ? IdleInhibit.duration
        : page === "Do not disturb" ? Notifications.quietDuration : 0

    function selectCountdown(minutes) {
        if (page === "Keep awake") IdleInhibit.enableFor(minutes)
        else if (page === "Do not disturb") Notifications.enableQuietFor(minutes)
    }
    property Item currentView: body
    property Item opener: null

    function showPage(title, button) {
        // A bar shortcut can switch pages without going through back().
        if (page !== title) {
            Network.resetPageState()
            Bluetooth.closeManaged()
        }
        opener = button
        page = title
        // Measure the new layout before the window sees the previous page size.
        details.ensurePolished()
        currentView = details
        if (title === "Battery" || title === "System") {
            backButton.forceActiveFocus(Qt.OtherFocusReason)
            return
        }
        if (countdownOpen) {
            durations.itemAt(Math.max(0, durations.model.indexOf(countdownDuration))).forceActiveFocus(Qt.TabFocusReason)
            return
        }
        if (title === "Night light") {
            temperature.forceActiveFocus(Qt.TabFocusReason)
            return
        }
        devices.currentIndex = (title === "Audio output" || title === "Audio input") ? Audio.currentIndex : 0
        devices.forceActiveFocus()
    }

    function back() {
        if (page === "System" && info.item?.selection) {
            info.item.leave()
            return
        }
        const hadPrompt = Network.prompting
        Network.resetPrompt()
        if (root.deviceDomain?.managing) {
            root.deviceDomain.closeManaged()
            return
        }
        if (hadPrompt) return
        currentView = body
        page = ""
        if (opener?.visible) opener.forceActiveFocus(Qt.TabFocusReason)
        else root.forceActiveFocus()
    }

    implicitHeight: currentView.implicitHeight + 2 * body.y
    color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)
    border.color: Config.glassBorder
    radius: Config.squareRadius
    focus: true
    Keys.onEscapePressed: page ? back() : closeRequested()
    Component.onCompleted: nextItemInFocusChain().forceActiveFocus(Qt.OtherFocusReason)

    component LabelText: Text {
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: Colors.fg
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component IconKey: AbstractButton {
        id: key
        property color tint: Colors.fg
        property int iconSize: 20
        property string devicePage: ""
        property string detail: ""
        Accessible.description: detail
        ToolTip.delay: 500
        ToolTip.visible: (hovered || visualFocus) && enabled
        ToolTip.text: [text, detail, devicePage === "Audio output" ? "Right-click for devices and mixer"
            : devicePage === "Night light" ? "Right-click for temperature and schedule"
            : devicePage === "Keep awake" || devicePage === "Do not disturb" ? "Right-click for duration"
            : devicePage ? "Right-click for devices" : ""].filter(Boolean).join(" · ")
        TapHandler {
            enabled: key.devicePage !== ""
            acceptedButtons: Qt.RightButton
            onTapped: root.showPage(key.devicePage, key)
        }
        Keys.onPressed: event => {
            if (devicePage && (event.key === Qt.Key_Menu ||
                    (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)))) {
                root.showPage(devicePage, key)
                event.accepted = true
            }
        }
        required property string symbol
        implicitWidth: 36
        implicitHeight: 32
        opacity: enabled ? 1 : 0.35
        background: Rectangle {
            anchors.centerIn: parent
            width: 34; height: 34
            radius: Config.softRadius
            color: key.visualFocus ? Config.surface : "transparent"
        }
        contentItem: Item {
            IconImage {
                anchors.centerIn: parent
                sourceSize: Qt.size(key.iconSize, key.iconSize)
                source: "../icons/" + key.symbol + ".svg"
                color: key.hovered ? Colors.accent : key.tint
            }
        }
    }

    component Tile: IconKey {
        property bool onState: false
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 40
        Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
        Keys.onRightPressed: nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
        Keys.onReturnPressed: click()
        tint: onState ? Colors.accent : Colors.fg
    }

    component Level: RowLayout {
        id: level
        required property string symbol
        required property string label
        property int percent: 0
        property bool interactive: false
        property string devicePage: ""
        property string detail: ""
        signal setLevel(int value)
        signal toggledMute()
        spacing: 16
        IconKey {
            symbol: level.symbol
            text: level.label
            devicePage: level.devicePage
            detail: level.detail
            enabled: level.interactive
            opacity: 1
            onClicked: level.toggledMute()
        }
        LevelSlider {
            Accessible.name: level.label
            from: level.interactive ? 0 : 1
            value: level.percent
            onMoved: level.setLevel(Math.round(value))
        }
    }

    ColumnLayout {
        id: body
        visible: root.currentView === body
        x: 44; y: 40
        width: parent.width - 2 * x
        spacing: 36
        RowLayout {
            spacing: 8
            Layout.fillWidth: true
            Tile {
                visible: Network.wifiAvailable
                devicePage: "Wi-Fi"
                text: "Wi-Fi"
                symbol: Network.wifiSymbol
                onState: Network.wifiEnabled
                detail: Network.wifiDetail
                onClicked: Network.toggleWifi()
            }
            Tile {
                visible: Bluetooth.available
                devicePage: "Bluetooth"
                text: "Bluetooth"
                symbol: Bluetooth.symbol
                onState: Bluetooth.enabled
                detail: Bluetooth.detail
                onClicked: Bluetooth.toggleEnabled()
            }
            Tile {
                text: "Do not disturb"
                devicePage: text
                symbol: onState ? "moon-filled" : "moon"
                onState: Notifications.doNotDisturb
                detail: Notifications.quietStatus
                onClicked: Notifications.toggleDoNotDisturb()
            }
            Tile {
                text: "Keep awake"
                devicePage: text
                symbol: onState ? "coffee-filled" : "coffee"
                onState: IdleInhibit.active
                detail: IdleInhibit.status
                onClicked: IdleInhibit.toggle()
            }
            Tile {
                text: "Night light"
                devicePage: text
                symbol: onState ? "sunset-filled" : "sunset"
                onState: NightLight.enabled
                detail: onState ? NightLight.temperature + " K" : "Off"
                onClicked: NightLight.enabled = !onState
            }
            Tile {
                id: systemTile
                text: "System"
                symbol: "activity"
                onClicked: root.showPage(text, systemTile)
            }
        }
        ColumnLayout {
            visible: Audio.hasOutput || Audio.hasMic || BrightnessService.available
            Layout.fillWidth: true
            spacing: 20

            RowLayout {
                visible: Audio.hasOutput || Audio.hasMic
                Layout.fillWidth: true
                spacing: 28

                Level {
                    visible: Audio.hasOutput
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    label: "Volume"
                    devicePage: "Audio output"
                    detail: Audio.outputDescription
                    symbol: Audio.outputSliderIcon
                    percent: Audio.outputPercent
                    interactive: Audio.hasOutput
                    onSetLevel: value => Audio.setOutputPercent(value)
                    onToggledMute: Audio.toggleOutputMute()
                }
                Level {
                    visible: Audio.hasMic
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    label: "Microphone gain"
                    devicePage: "Audio input"
                    detail: Audio.micDescription
                    symbol: Audio.micIcon
                    percent: Audio.micPercent
                    interactive: Audio.hasMic
                    onSetLevel: value => Audio.setMicPercent(value)
                    onToggledMute: Audio.toggleMicMute()
                }
            }
            Level {
                visible: BrightnessService.available
                label: "Brightness"
                symbol: "brightness"
                percent: BrightnessService.pct
                onSetLevel: value => BrightnessService.setPercent(value)
                Layout.fillWidth: true
            }
        }
        ColumnLayout {
            visible: MediaPlayback.hasPlayer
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
                            id: repeatTitle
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
                IconKey {
                    symbol: "previous"; text: "Previous"
                    enabled: MediaPlayback.canGoPrevious
                    onClicked: MediaPlayback.previous()
                }
                IconKey {
                    symbol: MediaPlayback.isPlaying ? "pause" : "play"
                    text: MediaPlayback.isPlaying ? "Pause" : "Play"
                    enabled: MediaPlayback.canTogglePlaying
                    onClicked: MediaPlayback.togglePlaying()
                }
                IconKey {
                    symbol: "next"; text: "Next"
                    enabled: MediaPlayback.canGoNext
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
                to: MediaPlayback.seekDuration
                value: MediaPlayback.seekPosition
                ToolTip.text: MediaPlayback.formatTimestamp(value) + " / " + MediaPlayback.formatTimestamp(to)

                onPressedChanged: {
                    if (pressed) MediaPlayback.beginSeekDrag()
                    else MediaPlayback.endSeekDrag(value)
                }
                onMoved: if (!pressed) MediaPlayback.seekTo(value)
            }
        }
    }

    ColumnLayout {
        id: details
        readonly property bool managingDevice: !!(root.deviceDomain?.managing)

        onManagingDeviceChanged: {
            if (managingDevice && root.deviceDomain?.hasSecondaryAction) {
                trust.forceActiveFocus(Qt.TabFocusReason)
            } else if (managingDevice) {
                forget.forceActiveFocus(Qt.TabFocusReason)
            } else if (details.visible) {
                devices.forceActiveFocus()
            }
        }

        Connections {
            target: Network
            function onPromptChanged() {
                password.clear()
                if (Network.prompting) password.forceActiveFocus()
                else if (details.visible) devices.forceActiveFocus()
            }
        }

        visible: root.currentView === details
        x: body.x; y: body.y
        width: body.width
        spacing: 22

        RowLayout {
            spacing: 0
            IconKey {
                id: backButton
                symbol: "back"
                topPadding: 2
                iconSize: 18
                tint: Colors.dim
                text: "Back"
                onClicked: root.back()
            }
            LabelText {
                Layout.fillWidth: true
                text: root.page === "System" ? info.item?.heading || root.page
                    : details.managingDevice ? root.deviceDomain.managedTitle
                    : Network.prompting ? Network.promptTitle
                    : root.page
                font.weight: Font.Medium
            }
            LabelText {
                visible: root.page === "System" && !info.item?.selection
                text: visible ? info.item?.uptime ?? "" : ""
                color: Colors.dim
                font.pixelSize: Config.tinyFontSize
            }
            AbstractButton {
                id: scanButton
                visible: root.page === "Bluetooth" && Bluetooth.canScan
                text: Bluetooth.scanLabel
                contentItem: LabelText {
                    text: scanButton.text
                    color: scanButton.hovered || scanButton.visualFocus ? Colors.fg : Colors.accent
                }
                onClicked: {
                    Bluetooth.toggleScan()
                    devices.forceActiveFocus()
                }
            }
        }

        LabelText {
            visible: details.managingDevice && !!(root.deviceDomain?.managedDetailLine)
            Layout.fillWidth: true
            text: root.deviceDomain?.managedDetailLine ?? ""
            color: Colors.dim
        }

        RowLayout {
            visible: details.managingDevice
            Layout.fillWidth: true
            spacing: 24
            LabelText {
                Layout.fillWidth: true
                text: root.deviceDomain?.managedSubtitle ?? ""
                color: Colors.dim
            }
            AbstractButton {
                id: trust
                visible: !!(root.deviceDomain?.hasSecondaryAction)
                text: root.deviceDomain?.secondaryActionLabel ?? ""
                contentItem: LabelText {
                    text: trust.text
                    color: trust.hovered || trust.visualFocus ? Colors.fg : Colors.accent
                }
                onClicked: root.deviceDomain?.triggerSecondaryAction()
            }
            AbstractButton {
                id: forget
                enabled: !!(root.deviceDomain?.canForget)
                text: root.deviceDomain?.confirmForget ? "Confirm forget" : "Forget"
                contentItem: LabelText {
                    text: forget.text
                    color: forget.hovered || forget.visualFocus || root.deviceDomain?.confirmForget ? Colors.urgent : Colors.dim
                }
                onClicked: root.deviceDomain?.requestForget()
            }
        }
        RowLayout {
            visible: Network.prompting
            Layout.fillWidth: true
            spacing: 16
            TextField {
                id: password
                Layout.fillWidth: true
                placeholderText: "Wi-Fi password"
                placeholderTextColor: Colors.dim
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                color: Colors.fg
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                padding: 12
                background: Rectangle { color: Config.surface; radius: Config.softRadius }
                onAccepted: if (join.enabled) join.click()
            }
            AbstractButton {
                id: join
                text: "Connect"
                enabled: Network.prompting && password.length > 0 && !Network.promptBusy
                contentItem: LabelText {
                    text: join.text
                    color: !join.enabled ? Colors.dim : join.hovered || join.visualFocus ? Colors.fg : Colors.accent
                }
                onClicked: Network.submitPassword(password.text)
            }
        }

        LabelText {
            visible: !!(root.deviceDomain?.error)
            Layout.fillWidth: true
            text: root.deviceDomain?.error ?? ""
            wrapMode: Text.WordWrap
            font.pixelSize: Config.tinyFontSize
            color: Colors.urgent
        }

        ColumnLayout {
            visible: root.countdownOpen
            spacing: 6
            Repeater {
                id: durations
                model: [15, 30, 60, 120, 0]
                AbstractButton {
                    id: durationOption
                    required property int modelData
                    required property int index
                    readonly property bool selected: root.countdownActive && root.countdownDuration === modelData
                    Layout.fillWidth: true
                    implicitHeight: 34
                    text: ["15 minutes", "30 minutes", "1 hour", "2 hours", "Until turned off"][index]
                    Accessible.checked: selected
                    contentItem: RowLayout {
                        LabelText {
                            Layout.fillWidth: true
                            text: durationOption.text
                            color: durationOption.hovered || durationOption.visualFocus ? Colors.accent : Colors.fg
                        }
                        LabelText { visible: durationOption.selected; text: "✓"; color: Colors.accent }
                    }
                    Keys.onUpPressed: durations.itemAt(Math.max(0, index - 1)).forceActiveFocus(Qt.BacktabFocusReason)
                    Keys.onDownPressed: durations.itemAt(Math.min(durations.count - 1, index + 1)).forceActiveFocus(Qt.TabFocusReason)
                    Keys.onReturnPressed: click()
                    onClicked: {
                        root.selectCountdown(modelData)
                        root.back()
                    }
                }
            }
        }

        RowLayout {
            visible: root.page === "Night light"
            spacing: 16
            LabelText { text: "Warm" }
            LevelSlider {
                id: temperature
                Accessible.name: "Night light temperature"
                from: 2500
                to: 6500
                stepSize: 100
                snapMode: Slider.SnapAlways
                value: NightLight.temperature
                ToolTip.text: value + " K"
                onMoved: NightLight.temperature = Math.round(value)
            }
            LabelText { text: "Cool" }
        }

        RowLayout {
            visible: root.page === "Night light"
            spacing: 14
            AbstractButton {
                id: schedule
                Layout.fillWidth: true
                implicitHeight: 32
                text: "Daily schedule"
                Accessible.checked: NightLight.scheduled
                contentItem: RowLayout {
                    LabelText { text: schedule.text; color: schedule.hovered || schedule.visualFocus ? Colors.accent : Colors.fg }
                    LabelText { Layout.fillWidth: true; text: NightLight.scheduled ? "On" : "Off"; color: NightLight.scheduled ? Colors.accent : Colors.dim }
                }
                Keys.onReturnPressed: click()
                onClicked: NightLight.scheduled = !NightLight.scheduled
            }
            TimeField {
                Accessible.name: "Start time"
                time: NightLight.startTime
                other: NightLight.endTime
                onCommitted: value => NightLight.startTime = value
            }
            LabelText { text: "to"; color: Colors.dim }
            TimeField {
                Accessible.name: "End time"
                time: NightLight.endTime
                other: NightLight.startTime
                onCommitted: value => NightLight.endTime = value
            }
        }

        Loader {
            Layout.fillWidth: true
            id: info
            visible: !!item
            sourceComponent: root.page === "System" ? systemPage
                : root.page === "Battery" ? batteryPage : null
        }
        Component {
            id: systemPage
            SystemDetails {
                onOpened: backButton.forceActiveFocus(Qt.OtherFocusReason)
            }
        }
        Component {
            id: batteryPage
            BatteryDetails {}
        }

        ListView {
            id: devices
            visible: !!root.deviceDomain && !Network.prompting && !details.managingDevice
            model: root.deviceDomain ? root.deviceDomain.items : []
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(root.page === "Audio output" ? 3 : 5, Math.max(count, 1)) * 50
            clip: true
            keyNavigationWraps: true
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) currentItem?.choose() }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) currentItem?.choose() }
            Keys.onLeftPressed: root.back()
            Keys.onRightPressed: if (currentItem?.manageable) root.deviceDomain?.manage(currentItem.modelData)
            Keys.onBackPressed: root.back()

            LabelText {
                visible: devices.count === 0
                anchors.centerIn: parent
                color: Colors.dim
                text: root.deviceDomain?.emptyText ?? ""
            }

            delegate: ItemDelegate {
                id: option
                required property var modelData
                required property int index
                readonly property var row: root.deviceDomain
                    ? root.deviceDomain.describeItem(modelData)
                    : ({ title: "", status: "", badge: "", selected: false, available: false, manageable: false, manageLabel: "" })
                readonly property bool manageable: row.manageable
                enabled: row.available
                width: devices.width
                height: 50
                padding: 10
                text: row.title
                background: Rectangle {
                    color: option.hovered || (devices.activeFocus && option.ListView.isCurrentItem)
                        ? Config.surface : "transparent"
                }
                contentItem: RowLayout {
                    LabelText {
                        Layout.fillWidth: true
                        text: option.text
                        color: option.row.selected ? Colors.accent : Colors.fg
                    }
                    LabelText {
                        font.pixelSize: Config.tinyFontSize
                        color: Colors.dim
                        text: option.row.status
                    }
                    LabelText {
                        visible: option.row.badge !== ""
                        Layout.preferredWidth: 44
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Config.tinyFontSize
                        color: Colors.dim
                        text: option.row.badge
                    }
                    IconKey {
                        visible: option.manageable
                        symbol: "back"
                        rotation: 180
                        iconSize: 18
                        tint: Colors.dim
                        text: option.row.manageLabel
                        onClicked: root.deviceDomain?.manage(option.modelData)
                    }
                }
                function choose() {
                    if (!root.deviceDomain || !row.available) return
                    root.deviceDomain.activate(modelData)
                    if (root.deviceDomain === Audio) {
                        devices.currentIndex = option.index
                        devices.forceActiveFocus()
                    }
                }
                onClicked: choose()
            }
        }

        RowLayout {
            visible: root.page === "Audio input" && Audio.hasMic
            spacing: 16
            LabelText { text: Audio.micMuted ? "Muted" : "Input level"; color: Colors.dim }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 3
                color: Config.glassBorder
                Rectangle {
                    height: parent.height
                    width: parent.width * Audio.inputLevel
                    color: Colors.accent
                }
            }
        }

        RowLayout {
            visible: Audio.stereo
            enabled: Audio.canAdjustBalance
            opacity: enabled ? 1 : 0.5
            spacing: 16

            LabelText { text: "Balance" }
            LevelSlider {
                Accessible.name: "Stereo balance"
                from: -100
                value: Audio.balance
                onMoved: Audio.setBalance(Math.round(value))
            }
            AbstractButton {
                id: center
                text: "Center"
                contentItem: LabelText {
                    text: center.text
                    color: center.hovered || center.visualFocus ? Colors.accent : Colors.dim
                }
                onClicked: Audio.setBalance(0)
            }
        }

        LabelText {
            visible: root.page === "Audio output"
            text: "Mixer"
            font.weight: Font.Medium
        }

        ListView {
            id: mixer
            visible: root.page === "Audio output"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(3, Math.max(count, 1)) * 68
            clip: true
            model: Audio.streams
            LabelText {
                visible: !mixer.count
                anchors.centerIn: parent
                color: Colors.dim
                text: "No apps playing audio"
            }
            delegate: ColumnLayout {
                id: stream
                required property var modelData
                readonly property var streamInfo: Audio.describeStream(modelData)
                width: mixer.width
                height: 68
                spacing: 0
                LabelText {
                    id: app
                    Layout.fillWidth: true
                    text: stream.streamInfo.title
                }
                Level {
                    label: app.text
                    symbol: stream.streamInfo.icon
                    percent: stream.streamInfo.percent
                    interactive: true
                    onSetLevel: value => Audio.setStreamPercent(stream.modelData, value)
                    onToggledMute: Audio.toggleStreamMute(stream.modelData)
                }
            }
        }
    }
}
