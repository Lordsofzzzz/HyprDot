import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Controls.impl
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

    property string page: ""
    property Item opener: null

    function batterySuffix(device) {
        return device.connected && device.batteryAvailable
            ? " · " + Math.round(device.battery * 100) + "%" : ""
    }

    function showDevices(title, button) {
        opener = button
        page = title
        const list = mixer.visible ? mixer : devices
        list.currentIndex = 0
        list.forceActiveFocus()
    }

    function back() {
        details.error = ""
        details.attempt = null
        if (details.prompt) {
            details.prompt = null
            devices.forceActiveFocus()
            return
        }
        page = ""
        if (opener?.visible) opener.forceActiveFocus(Qt.TabFocusReason)
        else root.forceActiveFocus()
    }

    implicitHeight: (page ? details.implicitHeight : body.implicitHeight) + 2 * body.y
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
        ToolTip.text: [text, detail, devicePage ? "Right-click for devices" : ""].filter(Boolean).join(" · ")
        TapHandler {
            enabled: key.devicePage !== ""
            acceptedButtons: Qt.RightButton
            onTapped: root.showDevices(key.devicePage, key)
        }
        Keys.onPressed: event => {
            if (devicePage && (event.key === Qt.Key_Menu ||
                    (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)))) {
                root.showDevices(devicePage, key)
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
        property bool master: false
        signal setLevel(int value)
        onSetLevel: value => { if (audioNode) audioNode.volume = value / 100 }
        spacing: 16
        IconKey {
            symbol: level.symbol
            text: level.label
            devicePage: level.master ? "Audio output" : ""
            detail: level.master ? Pipewire.defaultAudioSink?.description || "" : ""
            enabled: !!level.audioNode
            opacity: 1
            onClicked: level.audioNode.muted = !level.audioNode.muted
        }
        Slider {
            id: slider
            Accessible.name: level.label
            Layout.fillWidth: true
            implicitHeight: 34
            padding: 4
            ToolTip.visible: hovered || pressed || visualFocus
            ToolTip.text: Math.round(value) + "%"
            from: level.audioNode ? 0 : 1
            to: 100
            wheelEnabled: true
            stepSize: 1
            value: level.percent
            onMoved: level.setLevel(Math.round(value))
            background: Rectangle {
                x: slider.leftPadding
                y: (slider.height - height) / 2
                width: slider.availableWidth
                height: 2
                color: Config.glassBorder
                Rectangle {
                    width: parent.width * slider.visualPosition
                    height: parent.height
                    color: Colors.accent
                }
            }
            handle: Rectangle {
                visible: slider.hovered || slider.pressed || slider.visualFocus
                width: 8; height: 8; radius: 4
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: (slider.height - height) / 2
                color: slider.visualFocus || slider.pressed ? Colors.accent : Colors.fg
            }
        }
    }

    ColumnLayout {
        id: body
        visible: !root.page
        x: 40; y: 36
        width: parent.width - 2 * x
        spacing: 32
        RowLayout {
            spacing: 8
            Layout.fillWidth: true
            Tile {
                visible: !!root.wifi
                devicePage: "Wi-Fi"
                text: "Wi-Fi"
                symbol: onState ? "wifi" : "wifi-off"
                onState: Networking.wifiEnabled
                detail: onState ? root.network?.name || "On" : "Off"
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
                symbol: onState ? "moon-filled" : "moon"
                onState: root.notifications.doNotDisturb
                detail: onState ? "On" : "Off"
                onClicked: root.notifications.doNotDisturb = !onState
            }
            Tile {
                visible: !!root.mic
                devicePage: "Audio input"
                text: "Microphone"
                symbol: onState ? "mic-off" : "mic"
                onState: root.mic?.muted ?? false
                detail: onState ? "Muted" : "Gain " + Math.round((root.mic?.volume ?? 0) * 100) + "%"
                onClicked: root.mic.muted = !onState
            }
        }
        ColumnLayout {
            visible: !!root.audio || BrightnessService.available
            Layout.fillWidth: true
            spacing: 20
            Level {
                visible: !!root.audio
                label: "Volume"
                master: true
                audioNode: root.audio ?? null
                IconKey {
                    text: "Mixer"
                    symbol: "mixer"
                    tint: Colors.dim
                    onClicked: root.showDevices("Audio mixer", this)
                }
            }
            Level {
                visible: BrightnessService.available
                label: "Brightness"
                symbol: "brightness"
                percent: BrightnessService.pct
                onSetLevel: value => BrightnessService.setPercent(value)
                Item { implicitWidth: 36 }
            }
        }
        RowLayout {
            visible: !!root.player
            Layout.fillWidth: true
            Layout.leftMargin: 8
            spacing: 14
            LabelText {
                Layout.fillWidth: true
                color: Colors.dim
                text: [root.player?.trackTitle || root.player?.identity, root.player?.trackArtist]
                    .filter(Boolean).join("  ·  ")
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
    }

    ColumnLayout {
        id: details
        property var prompt: null
        property var attempt: null
        property string error: ""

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

        visible: !!root.page
        x: body.x; y: body.y
        width: body.width
        spacing: 22

        RowLayout {
            spacing: 0
            IconKey {
                symbol: "back"
                topPadding: 2
                iconSize: 18
                tint: Colors.dim
                text: "Back"
                onClicked: root.back()
            }
            LabelText {
                Layout.fillWidth: true
                text: details.prompt?.name || root.page
                font.weight: Font.Medium
            }
        }


        Level {
            visible: root.page === "Audio input" && !!root.mic
            Layout.fillWidth: true
            label: "Microphone gain"
            symbol: root.mic?.muted ? "mic-off" : "mic"
            audioNode: root.mic ?? null
            LabelText {
                text: parent.percent + "%"
                color: Colors.dim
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

        ListView {
            id: mixer
            visible: root.page === "Audio mixer"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(4, Math.max(count, 1)) * 68
            clip: true
            model: visible ? Pipewire.nodes.values.filter(n => n.audio && n.isStream && n.isSink) : []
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

        ListView {
            id: devices
            visible: !details.prompt && !mixer.visible
            Binding {
                target: root.wifi ?? null
                property: "scannerEnabled"
                value: true
                when: devices.wireless && !!root.wifi && Networking.wifiEnabled
            }

            readonly property bool output: root.page === "Audio output"
            readonly property bool bluetooth: root.page === "Bluetooth"
            readonly property bool wireless: root.page === "Wi-Fi"
            readonly property bool routing: output || root.page === "Audio input"
            readonly property string emptyText: bluetooth
                ? (root.adapter?.enabled ? "No paired devices" : "Bluetooth is off")
                : wireless ? (Networking.wifiEnabled ? "No networks in range" : "Wi-Fi is off")
                : "No audio devices"

            model: {
                if (routing) return Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.isSink === output)
                if (bluetooth && root.adapter?.enabled) return root.adapter.devices.values.filter(d => d.paired)
                if (wireless && Networking.wifiEnabled && root.wifi) return root.wifi.networks.values
                return []
            }
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(5, Math.max(count, 1)) * 50
            clip: true
            keyNavigationWraps: true
            Keys.onReturnPressed: currentItem?.choose()
            Keys.onEnterPressed: currentItem?.choose()
            Keys.onLeftPressed: root.back()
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
                    ? modelData === (devices.output ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource)
                    : modelData.connected
                readonly property bool openNetwork: devices.wireless &&
                    (modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe)
                readonly property bool supported: !devices.wireless || selected || modelData.known
                    || openNetwork || details.personal(modelData)
                readonly property bool available: devices.wireless ? supported && !modelData.stateChanging
                    : !devices.bluetooth || (!modelData.blocked && modelData.state !== BluetoothDeviceState.Connecting
                        && modelData.state !== BluetoothDeviceState.Disconnecting)
                enabled: available
                width: devices.width
                height: 50
                padding: 10
                text: (devices.routing ? modelData.description : "") || modelData.name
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
                            : !option.available ? "Updating…"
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
                }
                function choose() {
                    if (!available) return
                    if (devices.routing) {
                        if (devices.output) Pipewire.preferredDefaultAudioSink = modelData
                        else Pipewire.preferredDefaultAudioSource = modelData
                        root.back()
                    } else if (devices.bluetooth) {
                        modelData.connected = !selected
                    } else if (devices.wireless) {
                        details.selectNetwork(modelData)
                    }
                }
                onClicked: choose()
            }
        }
    }
}
