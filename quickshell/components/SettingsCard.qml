import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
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

    function showDevices(title, button) {
        opener = button
        page = title
        devices.currentIndex = 0
        devices.forceActiveFocus()
    }

    function back() {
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

    component Glyph: Text {
        font.family: "Phosphor-Fill"
        font.pixelSize: 20
        color: Colors.fg
    }

    component IconKey: AbstractButton {
        id: key
        property color tint: Colors.fg
        property string devicePage: ""
        property string detail: ""
        Accessible.description: detail
        ToolTip.delay: 500
        ToolTip.visible: hovered && enabled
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
        contentItem: Glyph {
            text: key.symbol
            color: key.hovered ? Colors.accent : key.tint
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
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
        tint: onState ? Colors.accent : Colors.dim
    }

    component Level: RowLayout {
        id: level
        required property string symbol
        required property string label
        required property int percent
        property bool muteable: false
        signal toggleMute()
        signal setLevel(int value)
        spacing: 16
        IconKey {
            symbol: level.symbol
            text: level.label
            devicePage: level.muteable ? "Audio output" : ""
            detail: level.muteable ? Pipewire.defaultAudioSink?.description || "" : ""
            enabled: level.muteable
            opacity: 1
            onClicked: level.toggleMute()
        }
        Slider {
            id: slider
            Accessible.name: level.label
            Layout.fillWidth: true
            implicitHeight: 34
            padding: 4
            ToolTip.visible: hovered || pressed || visualFocus
            ToolTip.text: Math.round(value) + "%"
            from: level.muteable ? 0 : 1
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
        spacing: 30
        RowLayout {
            spacing: 0
            Layout.fillWidth: true
            Tile {
                visible: !!root.wifi
                devicePage: "Wi-Fi"
                text: "Wi-Fi"
                symbol: onState ? "\uE4EA" : "\uE4F2"
                onState: Networking.wifiEnabled
                detail: onState ? root.network?.name || "On" : "Off"
                onClicked: Networking.wifiEnabled = !onState
            }
            Tile {
                visible: !!root.adapter
                devicePage: "Bluetooth"
                text: "Bluetooth"
                symbol: root.device ? "\uE0DC" : "\uE0DA"
                onState: root.adapter?.enabled ?? false
                detail: onState ? root.device?.name || "On" : "Off"
                onClicked: root.adapter.enabled = !onState
            }
            Tile {
                text: "Do not disturb"
                symbol: "\uE330"
                onState: root.notifications.doNotDisturb
                detail: onState ? "On" : "Off"
                onClicked: root.notifications.doNotDisturb = !onState
            }
            Tile {
                visible: !!root.mic
                devicePage: "Audio input"
                text: "Microphone"
                symbol: onState ? "\uE328" : "\uE326"
                onState: root.mic?.muted ?? false
                detail: onState ? "Muted" : "Unmuted"
                onClicked: root.mic.muted = !onState
            }
        }
        ColumnLayout {
            visible: !!root.audio || BrightnessService.available
            spacing: 16
            Level {
                visible: !!root.audio
                label: "Volume"
                symbol: root.audio?.muted ? "\uE45C" : "\uE44A"
                percent: Math.round((root.audio?.volume ?? 0) * 100)
                muteable: true
                onToggleMute: root.audio.muted = !root.audio.muted
                onSetLevel: value => root.audio.volume = value / 100
            }
            Level {
                visible: BrightnessService.available
                label: "Brightness"
                symbol: "\uE472"
                percent: BrightnessService.pct
                onSetLevel: value => BrightnessService.setPercent(value)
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
                symbol: "\uE42E"; text: "Previous"
                enabled: root.player?.canGoPrevious ?? false
                onClicked: root.player.previous()
            }
            IconKey {
                symbol: root.player?.isPlaying ? "\uE39E" : "\uE3D0"
                text: root.player?.isPlaying ? "Pause" : "Play"
                enabled: root.player?.canTogglePlaying ?? false
                onClicked: root.player.togglePlaying()
            }
            IconKey {
                symbol: "\uE430"; text: "Next"
                enabled: root.player?.canGoNext ?? false
                onClicked: root.player.next()
            }
        }
    }

    ColumnLayout {
        id: details
        visible: !!root.page
        x: body.x; y: body.y
        width: body.width
        spacing: 20

        RowLayout {
            IconKey {
                symbol: "\uE138"
                text: "Back"
                onClicked: root.back()
            }
            LabelText {
                text: root.page
                font.weight: Font.Medium
            }
        }

        ListView {
            id: devices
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
                readonly property bool available: devices.wireless ? modelData.known && !modelData.stateChanging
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
                            : devices.wireless && !option.modelData.known ? "Not saved"
                            : devices.bluetooth && option.modelData.blocked ? "Blocked"
                            : !option.available ? "Updating…"
                            : option.selected ? "Connected" : devices.bluetooth ? "Paired" : "Saved"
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
                        if (selected) modelData.disconnect()
                        else modelData.connect()
                    }
                }
                onClicked: choose()
            }
        }
    }
}
