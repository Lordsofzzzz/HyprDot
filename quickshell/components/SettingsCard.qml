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
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var device: adapter?.devices.values.find(d => d.connected)
    readonly property var audio: Pipewire.defaultAudioSink?.audio
    readonly property var mic: Pipewire.defaultAudioSource?.audio
    readonly property var players: Mpris.players.values
    property var chosenPlayer: null
    readonly property var player: players.includes(chosenPlayer) ? chosenPlayer
        : players.find(p => p.isPlaying) ?? players[0]

    // Discover cards before opening System so the panel can size itself immediately.
    Process {
        readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
        command: ["bash", config + "/scripts/system-stats", "cards"]
        running: true
        stdout: StdioCollector { id: inventory }
    }

    property string page: ""
    readonly property var countdown: page === "Keep awake" ? Panels.awakeTimer
        : page === "Do not disturb" ? notifications.quietTimer : null
    property Item currentView: body
    property Item opener: null

    function batterySuffix(device) {
        return device.connected && device.batteryAvailable
            ? " · " + Math.round(device.battery * 100) + "%" : ""
    }

    function showPage(title, button) {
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
        devices.currentIndex = devices.routing ? Math.max(0, devices.model.indexOf(devices.currentDefault)) : 0
        devices.forceActiveFocus()
    }

    function back() {
        if (page === "System" && info.item?.selection) {
            info.item.leave()
            return
        }
        details.error = ""
        details.attempt = null
        if (details.managed) {
            details.managed = null
            return
        }
        if (details.prompt) {
            details.prompt = null
            devices.forceActiveFocus()
            return
        }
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
    // Restore discovery before the settings loader destroys its bindings.
    Component.onDestruction: scan.stop()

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
        property string symbol: audioNode?.muted ? "volume-off"
                              : percent < 34 ? "volume-low"
                              : percent < 67 ? "volume" : "volume-high"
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
                visible: !!root.adapter
                devicePage: "Bluetooth"
                text: "Bluetooth"
                symbol: !onState ? "bluetooth-off" : root.device ? "bluetooth-connected" : "bluetooth"
                onState: root.adapter?.enabled ?? false
                detail: !onState ? "Off" : root.device ? root.device.name + root.batterySuffix(root.device) : "On"
                onClicked: root.adapter.enabled = !onState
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
                    detail: Pipewire.defaultAudioSink?.description || ""
                    audioNode: root.audio ?? null
                }
                Level {
                    visible: !!root.mic
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    label: "Microphone gain"
                    devicePage: "Audio input"
                    detail: Pipewire.defaultAudioSource?.description || ""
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
        property var prompt: null
        property var attempt: null
        property string error: ""
        property QtObject managed: null
        readonly property WifiNetwork saved: devices.wireless ? managed : null
        readonly property BluetoothDevice pairedDevice: devices.bluetooth ? managed : null
        property bool confirmForget: false
        property bool showNearby: false

        onManagedChanged: {
            confirmForget = false
            if (managed && devices.bluetooth) {
                scan.stop()
                trust.forceActiveFocus(Qt.TabFocusReason)
            } else if (managed) {
                forget.forceActiveFocus(Qt.TabFocusReason)
            } else {
                devices.forceActiveFocus()
            }
        }

        Timer {
            id: scan
            interval: 30000
        }

        Binding {
            target: root.adapter ?? null
            property: "discovering"
            value: true
            when: scan.running && devices.bluetooth && !!root.adapter?.enabled
        }

        Connections {
            target: details.pairedDevice
            function onPairedChanged() {
                if (!details.pairedDevice?.paired) details.managed = null
            }
        }

        Connections {
            target: details.saved
            function onKnownChanged() {
                if (!details.saved?.known) details.managed = null
            }
        }

        function personal(network) {
            return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security)
        }

        function selectNetwork(network) {
            error = ""
            attempt = null
            if (network.connected) {
                network.disconnect()
            } else if (!network.known && personal(network)) {
                prompt = network
            } else {
                attempt = network
                network.connect()
            }
        }

        onPromptChanged: {
            password.clear()
            if (prompt) password.forceActiveFocus()
            else if (visible) devices.forceActiveFocus()
        }

        Connections {
            target: details.attempt
            function onConnectedChanged() {
                if (details.attempt?.connected) details.attempt = null
            }
            function onConnectionFailed(reason) {
                const network = details.attempt
                details.attempt = null
                if (reason === ConnectionFailReason.WifiNetworkLost) {
                    details.error = "Network out of range"
                } else if (details.personal(network)) {
                    details.error = "Connection failed. Check the password and try again."
                    details.prompt = network
                } else {
                    details.error = "Could not connect. Check the network settings."
                }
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
                    : details.managed?.name || details.prompt?.name || root.page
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
                visible: devices.bluetooth && !!root.adapter?.enabled && !details.managed
                text: scan.running ? "Stop scan" : "Scan"
                contentItem: LabelText {
                    text: scanButton.text
                    color: scanButton.hovered || scanButton.visualFocus ? Colors.fg : Colors.accent
                }
                onClicked: {
                    details.showNearby = true
                    scan.running = !scan.running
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
                    details.pairedDevice.trusted = !details.pairedDevice.trusted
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
            visible: !!details.prompt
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
                enabled: !!details.prompt && password.length > 0 && !details.prompt.stateChanging
                contentItem: LabelText {
                    text: join.text
                    color: !join.enabled ? Colors.dim : join.hovered || join.visualFocus ? Colors.fg : Colors.accent
                }
                onClicked: {
                    details.error = ""
                    details.attempt = details.prompt
                    const secret = password.text
                    details.prompt = null
                    details.attempt.connectWithPsk(secret)
                }
            }
        }

        LabelText {
            visible: !!details.error
            Layout.fillWidth: true
            text: details.error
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
                    id: option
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
                            text: option.text
                            color: option.hovered || option.visualFocus ? Colors.accent : Colors.fg
                        }
                        LabelText { visible: option.selected; text: "✓"; color: Colors.accent }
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
            onLoaded: if (root.page === "System") {
                item.sample(inventory.text)
                item.opened.connect(() => backButton.forceActiveFocus(Qt.OtherFocusReason))
            }
            visible: !!item
            source: root.page === "System" ? "SystemDetails.qml"
                : root.page === "Battery" ? "BatteryDetails.qml" : ""
        }

        ListView {
            id: devices
            visible: (routing || bluetooth || wireless) && !details.prompt && !details.managed
            Binding {
                target: root.wifi ?? null
                property: "scannerEnabled"
                value: true
                when: devices.wireless && !!root.wifi && Networking.wifiEnabled
            }

            readonly property bool output: root.page === "Audio output"
            readonly property bool bluetooth: root.page === "Bluetooth"
            onBluetoothChanged: {
                scan.stop()
                details.showNearby = false
            }
            readonly property bool wireless: root.page === "Wi-Fi"
            readonly property var currentDefault: output ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource
            readonly property bool routing: output || root.page === "Audio input"
            readonly property string emptyText: bluetooth
                ? (!root.adapter?.enabled ? "Bluetooth is off" : scan.running ? "Searching…"
                    : details.showNearby ? "No devices found" : "No paired devices")
                : wireless ? (Networking.wifiEnabled ? "No networks in range" : "Wi-Fi is off")
                : "No audio devices"

            model: {
                if (routing) return Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.isSink === output)
                if (bluetooth && root.adapter?.enabled)
                    return root.adapter.devices.values.filter(d => d.paired || d.pairing || details.showNearby)
                if (wireless && Networking.wifiEnabled && root.wifi) return root.wifi.networks.values
                return []
            }
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(output ? 3 : 5, Math.max(count, 1)) * 50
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
                    ? modelData === devices.currentDefault
                    : modelData.connected
                readonly property bool openNetwork: devices.wireless &&
                    (modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe)
                readonly property bool supported: !devices.wireless || selected || modelData.known
                    || openNetwork || details.personal(modelData)
                readonly property bool available: devices.wireless ? supported && !modelData.stateChanging
                    : !devices.bluetooth || modelData.pairing || (!modelData.blocked && modelData.state !== BluetoothDeviceState.Connecting
                        && modelData.state !== BluetoothDeviceState.Disconnecting)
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
                        if (devices.output) Pipewire.preferredDefaultAudioSink = modelData
                        else Pipewire.preferredDefaultAudioSource = modelData
                        devices.currentIndex = option.index
                        devices.forceActiveFocus()
                    } else if (devices.bluetooth) {
                        if (modelData.pairing) modelData.cancelPair()
                        else if (!modelData.paired) modelData.pair()
                        else modelData.connected = !selected
                    } else if (devices.wireless) {
                        details.selectNetwork(modelData)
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
                node: enabled ? Pipewire.defaultAudioSource : null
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
            id: balance
            readonly property var channels: root.audio?.channels ?? []
            readonly property var volumes: root.audio?.volumes ?? []
            readonly property int leftIndex: channels.indexOf(PwAudioChannel.FrontLeft)
            readonly property int rightIndex: channels.indexOf(PwAudioChannel.FrontRight)
            readonly property real peak: visible ? Math.max(volumes[leftIndex], volumes[rightIndex]) : 0
            visible: devices.output && channels.length === 2 && volumes.length === 2 && leftIndex >= 0 && rightIndex >= 0
            enabled: peak > 0
            opacity: enabled ? 1 : 0.5
            spacing: 16

            function setBalance(value) {
                if (!peak) return
                const levels = []
                levels[leftIndex] = peak * (1 - Math.max(0, value) / 100)
                levels[rightIndex] = peak * (1 + Math.min(0, value) / 100)
                root.audio.volumes = levels
            }

            LabelText { text: "Balance" }
            LevelSlider {
                Accessible.name: "Stereo balance"
                from: -100
                value: balance.peak ? Math.round(100 * (balance.volumes[balance.rightIndex] - balance.volumes[balance.leftIndex]) / balance.peak) : 0
                onMoved: balance.setBalance(Math.round(value))
            }
            AbstractButton {
                id: center
                text: "Center"
                contentItem: LabelText {
                    text: center.text
                    color: center.hovered || center.visualFocus ? Colors.accent : Colors.dim
                }
                onClicked: balance.setBalance(0)
            }
        }

        LabelText {
            visible: devices.output
            text: "Mixer"
            font.weight: Font.Medium
        }

        ListView {
            id: mixer
            visible: devices.output
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(3, Math.max(count, 1)) * 68
            clip: true
            model: devices.output ? Pipewire.nodes.values.filter(n => n.audio && n.isStream && n.isSink) : []
            PwObjectTracker { objects: mixer.model }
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
