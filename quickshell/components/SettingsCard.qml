import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Controls.impl
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "../services"
import "../"

Rectangle {
    id: root
    required property NotificationService notifications
    signal closeRequested()

    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi)
    readonly property var network: wifi?.networks.values.find(n => n.connected)
    BluetoothDevices {
        id: bluetoothDevices
        pageOpen: root.page === "Bluetooth"
        managedDevice: details.pairedDevice
        onUnpaired: details.managed = null
    }
    AudioRouting {
        id: audioRouting
        output: root.page === "Audio output"
        input: root.page === "Audio input"
    }
    readonly property var audio: AudioStatus.output
    readonly property var mic: AudioStatus.mic
    readonly property var players: Mpris.players.values
    property var chosenPlayer: null
    readonly property var player: players.includes(chosenPlayer) ? chosenPlayer
        : players.find(p => p.isPlaying) ?? players[0]

    property string page: ""
    SystemMonitor {
        id: systemMonitor
        active: root.page === "System"
        metric: active ? info.item?.metric ?? "" : ""
    }
    readonly property var countdown: page === "Keep awake" ? Panels.awakeTimer
        : page === "Do not disturb" ? notifications.quietTimer : null
    property Item currentView: body
    property Item opener: null

    function batterySuffix(device) {
        return device.connected && device.batteryAvailable
            ? " · " + Math.round(device.battery * 100) + "%" : ""
    }

    function showPage(title, button) {
        // A bar shortcut can switch pages without going through back().
        if (page !== title) {
            wifiConnection.reset()
            details.managed = null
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
        if (countdown) {
            durations.itemAt(Math.max(0, durations.model.indexOf(countdown.duration))).forceActiveFocus(Qt.TabFocusReason)
            return
        }
        if (title === "Night light") {
            temperature.forceActiveFocus(Qt.TabFocusReason)
            return
        }
        devices.currentIndex = devices.routing ? Math.max(0, devices.model.indexOf(audioRouting.currentDevice)) : 0
        devices.forceActiveFocus()
    }

    function back() {
        if (page === "System" && info.item?.selection) {
            info.item.leave()
            return
        }
        const hadPrompt = !!wifiConnection.prompt
        wifiConnection.reset()
        if (details.managed) {
            details.managed = null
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
        property string symbol: AudioStatus.volumeIcon(percent, audioNode?.muted)
        required property string label
        property int percent: Math.round((audioNode?.volume ?? 0) * 100)
        property var audioNode: null
        property string devicePage: ""
        property string detail: ""
        signal setLevel(int value)
        onSetLevel: value => { if (audioNode) audioNode.volume = value / 100 }
        spacing: 16
        IconKey {
            symbol: level.symbol
            text: level.label
            devicePage: level.devicePage
            detail: level.detail
            enabled: !!level.audioNode
            opacity: 1
            onClicked: level.audioNode.muted = !level.audioNode.muted
        }
        LevelSlider {
            Accessible.name: level.label
            from: level.audioNode ? 0 : 1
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
                visible: !!root.wifi
                devicePage: "Wi-Fi"
                text: "Wi-Fi"
                symbol: !onState ? "wifi-off" : root.wifi?.connected ? "wifi" : "wifi-disconnected"
                onState: Networking.wifiEnabled
                detail: !onState ? "Off" : root.wifi?.connected ? root.network?.name || "Connected" : "Not connected"
                onClicked: Networking.wifiEnabled = !onState
            }
            Tile {
                visible: !!bluetoothDevices.adapter
                readonly property var device: bluetoothDevices.connectedDevice
                devicePage: "Bluetooth"
                text: "Bluetooth"
                symbol: !onState ? "bluetooth-off" : device ? "bluetooth-connected" : "bluetooth"
                onState: bluetoothDevices.adapter?.enabled ?? false
                detail: !onState ? "Off" : device ? device.name + root.batterySuffix(device) : "On"
                onClicked: bluetoothDevices.adapter.enabled = !onState
            }
            Tile {
                text: "Do not disturb"
                devicePage: text
                symbol: onState ? "moon-filled" : "moon"
                onState: root.notifications.doNotDisturb
                detail: root.notifications.quietTimer.status
                onClicked: root.notifications.doNotDisturb = !onState
            }
            Tile {
                text: "Keep awake"
                devicePage: text
                symbol: onState ? "coffee-filled" : "coffee"
                onState: Panels.keepAwake
                detail: Panels.awakeTimer.status
                onClicked: Panels.keepAwake = !onState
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
            visible: !!root.audio || !!root.mic || BrightnessService.available
            Layout.fillWidth: true
            spacing: 20

            RowLayout {
                visible: !!root.audio || !!root.mic
                Layout.fillWidth: true
                spacing: 28

                Level {
                    visible: !!root.audio
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    label: "Volume"
                    devicePage: "Audio output"
                    detail: AudioStatus.sink?.description || ""
                    audioNode: root.audio ?? null
                }
                Level {
                    visible: !!root.mic
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    label: "Microphone gain"
                    devicePage: "Audio input"
                    detail: AudioStatus.source?.description || ""
                    symbol: root.mic?.muted ? "mic-off" : "mic"
                    audioNode: root.mic ?? null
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
            visible: !!root.player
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
                            text: root.player?.trackTitle || root.player?.identity || ""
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
                        text: root.player?.trackArtist || ""
                        visible: !!text
                        font.pixelSize: Config.tinyFontSize
                        color: Colors.dim
                    }
                    TapHandler {
                        enabled: root.player?.canRaise ?? false
                        onTapped: {
                            root.player.raise()
                            root.closeRequested()
                        }
                    }
                    WheelHandler {
                        enabled: root.players.length > 1
                        onWheel: event => {
                            if (!event.angleDelta.y) return
                            const count = root.players.length
                            const delta = event.angleDelta.y > 0 ? -1 : 1
                            root.chosenPlayer = root.players[(root.players.indexOf(root.player) + delta + count) % count]
                        }
                    }
                }
                IconKey {
                    symbol: "previous"; text: "Previous"
                    enabled: root.player?.canGoPrevious ?? false
                    onClicked: root.player.previous()
                }
                IconKey {
                    symbol: root.player?.isPlaying ? "pause" : "play"
                    text: root.player?.isPlaying ? "Pause" : "Play"
                    enabled: root.player?.canTogglePlaying ?? false
                    onClicked: root.player.togglePlaying()
                }
                IconKey {
                    symbol: "next"; text: "Next"
                    enabled: root.player?.canGoNext ?? false
                    onClicked: root.player.next()
                }
            }
            LevelSlider {
                id: seek
                Accessible.name: "Playback position"
                // A player can temporarily drop its capabilities while seeking.
                property var lastSeek: null
                readonly property bool sameTrack: !!root.player && lastSeek?.player === root.player
                    && lastSeek.track === root.player.uniqueId
                visible: to > 0 && (sameTrack || enabled)
                enabled: !!root.player?.canSeek && root.player.positionSupported
                implicitHeight: 22
                Layout.leftMargin: -4
                to: root.player?.lengthSupported && root.player.length > 0 ? root.player.length
                    : sameTrack ? lastSeek.duration : 0
                value: root.player?.position ?? 0
                ToolTip.text: timestamp(value) + " / " + timestamp(to)

                function timestamp(seconds) {
                    const minutes = Math.floor(seconds / 60)
                    const hours = Math.floor(minutes / 60)
                    return (hours ? hours + ":" + String(minutes % 60).padStart(2, "0") : minutes)
                        + ":" + String(Math.floor(seconds % 60)).padStart(2, "0")
                }

                function seekToValue() {
                    if (!visible || !enabled) return
                    lastSeek = { player: root.player, track: root.player.uniqueId, duration: to }
                    root.player.position = value
                }

                property var dragPlayer: null
                property double dragTrack: 0
                onPressedChanged: {
                    if (pressed) {
                        dragPlayer = root.player
                        dragTrack = root.player?.uniqueId ?? 0
                    } else if (root.player && dragPlayer === root.player && dragTrack === root.player.uniqueId) {
                        seekToValue()
                    } else {
                        root.player?.positionChanged()
                    }
                }
                onMoved: if (!pressed) seekToValue()

                Timer {
                    running: seek.visible && !seek.pressed && !!root.player?.isPlaying
                    interval: 500
                    repeat: true
                    onTriggered: root.player.positionChanged()
                }
            }
        }
    }

    ColumnLayout {
        id: details
        property QtObject managed: null
        readonly property WifiNetwork saved: devices.wireless ? managed : null
        readonly property BluetoothDevice pairedDevice: devices.bluetooth ? managed : null
        property bool confirmForget: false

        onManagedChanged: {
            confirmForget = false
            if (managed && devices.bluetooth) {
                trust.forceActiveFocus(Qt.TabFocusReason)
            } else if (managed) {
                forget.forceActiveFocus(Qt.TabFocusReason)
            } else {
                devices.forceActiveFocus()
            }
        }

        Connections {
            target: details.saved
            function onKnownChanged() {
                if (!details.saved?.known) details.managed = null
            }
        }

        WifiConnection {
            id: wifiConnection
            onPromptChanged: {
                password.clear()
                if (prompt) password.forceActiveFocus()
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
                    : details.managed?.name || wifiConnection.prompt?.name || root.page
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
                visible: devices.bluetooth && !!bluetoothDevices.adapter?.enabled && !details.managed
                text: bluetoothDevices.scanning ? "Stop scan" : "Scan"
                contentItem: LabelText {
                    text: scanButton.text
                    color: scanButton.hovered || scanButton.visualFocus ? Colors.fg : Colors.accent
                }
                onClicked: {
                    bluetoothDevices.toggleScan()
                    devices.forceActiveFocus()
                }
            }
        }

        Loader {
            active: !!details.saved?.connected
            visible: active
            Layout.fillWidth: true
            sourceComponent: LabelText {
                text: "IPv4  " + (address.text.trim().split("/")[0] || "—")
                color: Colors.dim
                Process {
                    command: ["nmcli", "-g", "IP4.ADDRESS", "device", "show", root.wifi?.name || ""]
                    running: true
                    stdout: StdioCollector { id: address }
                }
            }
        }

        RowLayout {
            visible: !!details.managed
            Layout.fillWidth: true
            spacing: 24
            LabelText {
                Layout.fillWidth: true
                text: details.saved
                    ? WifiSecurityType.toString(details.saved.security) + " · " + Math.round(details.saved.signalStrength * 100) + "%"
                    : details.pairedDevice?.address || ""
                color: Colors.dim
            }
            AbstractButton {
                id: trust
                visible: !!details.pairedDevice
                text: details.pairedDevice?.trusted ? "Untrust" : "Trust"
                contentItem: LabelText {
                    text: trust.text
                    color: trust.hovered || trust.visualFocus ? Colors.fg : Colors.accent
                }
                onClicked: {
                    details.confirmForget = false
                    bluetoothDevices.toggleTrust()
                }
            }
            AbstractButton {
                id: forget
                enabled: !details.saved?.stateChanging
                text: details.confirmForget ? "Confirm forget" : "Forget"
                contentItem: LabelText {
                    text: forget.text
                    color: forget.hovered || forget.visualFocus || details.confirmForget ? Colors.urgent : Colors.dim
                }
                onClicked: {
                    if (!details.confirmForget) {
                        details.confirmForget = true
                        return
                    }
                    details.managed.forget()
                    details.managed = null
                }
            }
        }
        RowLayout {
            visible: !!wifiConnection.prompt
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
                enabled: !!wifiConnection.prompt && password.length > 0 && !wifiConnection.prompt.stateChanging
                contentItem: LabelText {
                    text: join.text
                    color: !join.enabled ? Colors.dim : join.hovered || join.visualFocus ? Colors.fg : Colors.accent
                }
                onClicked: wifiConnection.submitPassword(password.text)
            }
        }

        LabelText {
            visible: !!wifiConnection.error
            Layout.fillWidth: true
            text: wifiConnection.error
            font.pixelSize: Config.tinyFontSize
            color: Colors.urgent
        }

        ColumnLayout {
            visible: !!root.countdown
            spacing: 6
            Repeater {
                id: durations
                model: [15, 30, 60, 120, 0]
                AbstractButton {
                    id: durationOption
                    required property int modelData
                    required property int index
                    readonly property bool selected: !!root.countdown?.active && root.countdown.duration === modelData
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
                        root.countdown.enableFor(modelData)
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
                monitor: systemMonitor
                onOpened: backButton.forceActiveFocus(Qt.OtherFocusReason)
            }
        }
        Component {
            id: batteryPage
            BatteryDetails {}
        }

        ListView {
            id: devices
            visible: (routing || bluetooth || wireless) && !wifiConnection.prompt && !details.managed
            Binding {
                target: root.wifi ?? null
                property: "scannerEnabled"
                value: true
                when: devices.wireless && !!root.wifi && Networking.wifiEnabled
            }

            readonly property bool bluetooth: bluetoothDevices.pageOpen
            readonly property bool wireless: root.page === "Wi-Fi"
            readonly property bool routing: audioRouting.output || audioRouting.input
            readonly property string emptyText: bluetooth
                ? (!bluetoothDevices.adapter?.enabled ? "Bluetooth is off" : bluetoothDevices.scanning ? "Searching…"
                    : bluetoothDevices.showNearby ? "No devices found" : "No paired devices")
                : wireless ? (Networking.wifiEnabled ? "No networks in range" : "Wi-Fi is off")
                : "No audio devices"

            model: {
                if (routing) return audioRouting.devices
                if (bluetooth) return bluetoothDevices.devices
                if (wireless && Networking.wifiEnabled && root.wifi) return root.wifi.networks.values
                return []
            }
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(audioRouting.output ? 3 : 5, Math.max(count, 1)) * 50
            clip: true
            keyNavigationWraps: true
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) currentItem?.choose() }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) currentItem?.choose() }
            Keys.onLeftPressed: root.back()
            Keys.onRightPressed: if (currentItem?.manageable) details.managed = currentItem.modelData
            Keys.onBackPressed: root.back()

            LabelText {
                visible: devices.count === 0
                anchors.centerIn: parent
                color: Colors.dim
                text: devices.emptyText
            }

            delegate: ItemDelegate {
                id: option
                required property var modelData
                required property int index
                readonly property bool selected: devices.routing
                    ? modelData === audioRouting.currentDevice
                    : modelData.connected
                readonly property bool openNetwork: devices.wireless &&
                    (modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe)
                readonly property bool supported: !devices.wireless || selected || modelData.known
                    || openNetwork || wifiConnection.personal(modelData)
                readonly property bool available: devices.wireless ? supported && !modelData.stateChanging
                    : !devices.bluetooth || bluetoothDevices.available(modelData)
                readonly property bool manageable: available && (devices.wireless ? modelData.known : devices.bluetooth && modelData.paired)
                enabled: available
                width: devices.width
                height: 50
                padding: 10
                text: (devices.routing ? modelData.description || modelData.nickname : "") || modelData.name || (devices.bluetooth ? modelData.address : "")
                background: Rectangle {
                    color: option.hovered || (devices.activeFocus && option.ListView.isCurrentItem)
                        ? Config.surface : "transparent"
                }
                contentItem: RowLayout {
                    LabelText {
                        Layout.fillWidth: true
                        text: option.text
                        color: option.selected ? Colors.accent : Colors.fg
                    }
                    LabelText {
                        font.pixelSize: Config.tinyFontSize
                        color: Colors.dim
                        text: devices.routing ? (option.selected ? "Default" : "")
                            : !option.supported ? "Setup required"
                            : devices.wireless && option.modelData.stateChanging ? "Connecting…"
                            : devices.bluetooth && option.modelData.blocked ? "Blocked"
                            : devices.bluetooth && option.modelData.pairing ? "Cancel pairing"
                            : !option.available ? "Updating…"
                            : devices.bluetooth && !option.modelData.paired ? "Pair"
                            : devices.bluetooth ? (option.selected ? "Connected" + root.batterySuffix(option.modelData) : "Paired")
                            : option.selected ? "Connected" : option.modelData.known ? "Saved"
                            : option.openNetwork ? "Open" : "Secured"
                    }
                    LabelText {
                        visible: devices.wireless
                        Layout.preferredWidth: 44
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Config.tinyFontSize
                        color: Colors.dim
                        text: devices.wireless ? Math.round(option.modelData.signalStrength * 100) + "%" : ""
                    }
                    IconKey {
                        visible: option.manageable
                        symbol: "back"
                        rotation: 180
                        iconSize: 18
                        tint: Colors.dim
                        text: devices.wireless ? "Manage network" : "Manage device"
                        onClicked: details.managed = option.modelData
                    }
                }
                function choose() {
                    if (!available) return
                    if (devices.routing) {
                        audioRouting.selectDevice(modelData)
                        devices.currentIndex = option.index
                        devices.forceActiveFocus()
                    } else if (devices.bluetooth) {
                        bluetoothDevices.selectDevice(modelData)
                    } else if (devices.wireless) {
                        wifiConnection.selectNetwork(modelData)
                    }
                }
                onClicked: choose()
            }
        }

        RowLayout {
            visible: root.page === "Audio input" && !!root.mic
            spacing: 16
            PwNodePeakMonitor {
                id: inputPeak
                enabled: root.page === "Audio input" && !!root.mic && !root.mic.muted
                node: enabled ? AudioStatus.source : null
            }
            LabelText { text: root.mic?.muted ? "Muted" : "Input level"; color: Colors.dim }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 3
                color: Config.glassBorder
                Rectangle {
                    height: parent.height
                    width: inputPeak.enabled ? parent.width * Math.min(1, Math.sqrt(inputPeak.peak)) : 0
                    color: Colors.accent
                }
            }
        }

        RowLayout {
            visible: audioRouting.stereo
            enabled: audioRouting.peak > 0
            opacity: enabled ? 1 : 0.5
            spacing: 16

            LabelText { text: "Balance" }
            LevelSlider {
                Accessible.name: "Stereo balance"
                from: -100
                value: audioRouting.balance
                onMoved: audioRouting.setBalance(Math.round(value))
            }
            AbstractButton {
                id: center
                text: "Center"
                contentItem: LabelText {
                    text: center.text
                    color: center.hovered || center.visualFocus ? Colors.accent : Colors.dim
                }
                onClicked: audioRouting.setBalance(0)
            }
        }

        LabelText {
            visible: audioRouting.output
            text: "Mixer"
            font.weight: Font.Medium
        }

        ListView {
            id: mixer
            visible: audioRouting.output
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(3, Math.max(count, 1)) * 68
            clip: true
            model: audioRouting.streams
            LabelText {
                visible: !mixer.count
                anchors.centerIn: parent
                color: Colors.dim
                text: "No apps playing audio"
            }
            delegate: ColumnLayout {
                id: stream
                required property var modelData
                width: mixer.width
                height: 68
                spacing: 0
                LabelText {
                    id: app
                    Layout.fillWidth: true
                    text: stream.modelData.properties["application.name"] || stream.modelData.description || stream.modelData.name
                }
                Level {
                    label: app.text
                    audioNode: stream.modelData.audio
                }
            }
        }
    }
}
