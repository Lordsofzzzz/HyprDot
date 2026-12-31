import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../services"
import ".."

ColumnLayout {
    id: root
    property bool inputMode: false
    signal backRequested()
    readonly property bool blocksShortcuts: false

    Binding { target: Audio; property: "outputPageOpen"; value: !root.inputMode }
    Binding { target: Audio; property: "inputPageOpen"; value: root.inputMode }

    spacing: 22

    function handleBack() {
        return false
    }

    function focusDefault() {
        devices.currentIndex = Audio.currentIndex
        devices.forceActiveFocus()
    }

    function focusMixerStream(idx) {
        if (root.inputMode || mixer.count <= 0) return false
        const i = Math.max(0, Math.min(mixer.count - 1, idx))
        mixer.positionViewAtIndex(i, ListView.Contain)
        const item = mixer.itemAtIndex(i)
        if (!item) return false
        item.focusSlider()
        return true
    }

    function focusBelowBalance() {
        if (focusMixerStream(0)) return
        if (!root.inputMode && Audio.hasMic) inputsButton.forceActiveFocus(Qt.TabFocusReason)
    }

    SettingsPageHeader {
        id: header
        title: root.inputMode ? "Audio input" : "Audio"
        onBackRequested: root.backRequested()
        onMoveDown: devices.focusKeyboard(Audio.currentIndex >= 0 ? Audio.currentIndex : 0)
    }

    DeviceListView {
        id: devices
        model: Audio.items
        describeItem: item => Audio.describeItem(item)
        emptyText: Audio.emptyText
        maxVisibleRows: root.inputMode ? 5 : 3
        onActivated: (item, index) => {
            Audio.activate(item)
            devices.currentIndex = index
            devices.forceActiveFocus()
        }
        onBackRequested: root.backRequested()
        onMoveUp: header.focusBack(Qt.BacktabFocusReason)
        onMoveDown: {
            if (!root.inputMode && Audio.stereo && Audio.canAdjustBalance) balanceSlider.forceActiveFocus(Qt.TabFocusReason)
            else root.focusBelowBalance()
        }
    }

    RowLayout {
        visible: root.inputMode && Audio.hasMic
        Layout.fillWidth: true
        spacing: 16

        Text {
            text: Audio.micMuted ? "Muted" : "Input level"
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.dim
        }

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
        visible: !root.inputMode && Audio.stereo
        enabled: Audio.canAdjustBalance
        opacity: enabled ? 1 : 0.5
        Layout.fillWidth: true
        spacing: 16

        Text {
            text: "Balance"
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.fg
        }

        LevelSlider {
            id: balanceSlider
            Accessible.name: "Stereo balance"
            from: -100
            value: Audio.balance
            Keys.onUpPressed: devices.focusKeyboard(Math.max(0, devices.count - 1))
            Keys.onDownPressed: root.focusBelowBalance()
            onMoved: Audio.setBalance(Math.round(value))
        }

        AbstractButton {
            id: center
            text: "Center"
            HoverHandler { enabled: center.enabled; cursorShape: Qt.PointingHandCursor }
            Keys.onUpPressed: devices.focusKeyboard(Math.max(0, devices.count - 1))
            Keys.onDownPressed: root.focusBelowBalance()
            Keys.onLeftPressed: balanceSlider.forceActiveFocus(Qt.BacktabFocusReason)
            Keys.onReturnPressed: if (enabled) click()
            Keys.onEnterPressed: if (enabled) click()
            background: null
            contentItem: Text {
                text: center.text
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                color: center.hovered || center.visualFocus ? Colors.accent : Colors.dim
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            onClicked: Audio.setBalance(0)
        }
    }

    Text {
        visible: !root.inputMode
        text: "Mixer"
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        font.weight: Font.Medium
        color: Colors.fg
    }

    ListView {
        id: mixer
        visible: !root.inputMode
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(3, Math.max(count, 1)) * 68
        clip: true
        model: Audio.streams

        Text {
            visible: !mixer.count
            anchors.centerIn: parent
            color: Colors.dim
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            text: "No apps playing audio"
        }

        delegate: ColumnLayout {
            id: stream
            required property var modelData
            required property int index
            readonly property var streamInfo: Audio.describeStream(modelData)
            width: mixer.width
            height: 68
            spacing: 0

            function focusSlider() {
                streamRow.focusSlider()
            }

            Text {
                id: app
                Layout.fillWidth: true
                text: stream.streamInfo.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                color: Colors.fg
            }

            SettingsLevelRow {
                id: streamRow
                label: app.text
                symbol: stream.streamInfo.icon
                percent: stream.streamInfo.percent
                interactive: true
                onMoveUp: {
                    if (stream.index > 0) root.focusMixerStream(stream.index - 1)
                    else if (Audio.stereo && Audio.canAdjustBalance) balanceSlider.forceActiveFocus(Qt.BacktabFocusReason)
                    else devices.focusKeyboard(Math.max(0, devices.count - 1))
                }
                onMoveDown: {
                    if (stream.index < mixer.count - 1) root.focusMixerStream(stream.index + 1)
                    else if (Audio.hasMic) inputsButton.forceActiveFocus(Qt.TabFocusReason)
                }
                onSetLevel: value => Audio.setStreamPercent(stream.modelData, value)
                onToggledMute: Audio.toggleStreamMute(stream.modelData)
            }
        }
    }

    RowLayout {
        visible: !root.inputMode && Audio.hasMic
        Layout.fillWidth: true

        Text {
            Layout.fillWidth: true
            text: "Microphone"
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            font.weight: Font.Medium
            color: Colors.fg
        }

        AbstractButton {
            id: inputsButton
            text: "Inputs \u203A"
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Keys.onUpPressed: {
                if (root.focusMixerStream(mixer.count - 1)) return
                if (Audio.stereo && Audio.canAdjustBalance) balanceSlider.forceActiveFocus(Qt.BacktabFocusReason)
                else devices.focusKeyboard(Math.max(0, devices.count - 1))
            }
            Keys.onDownPressed: micRow.focusSlider()
            Keys.onLeftPressed: root.backRequested()
            Keys.onRightPressed: if (enabled) click()
            Keys.onReturnPressed: if (enabled) click()
            Keys.onEnterPressed: if (enabled) click()
            background: null
            contentItem: Text {
                text: inputsButton.text
                font.family: "Inter"
                font.pixelSize: Config.tinyFontSize
                color: inputsButton.hovered || inputsButton.visualFocus ? Colors.accent : Colors.dim
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            onClicked: QuickSettings.setPage("Audio input")
        }
    }

    SettingsLevelRow {
        id: micRow
        visible: !root.inputMode && Audio.hasMic
        Layout.fillWidth: true
        label: "Microphone gain"
        contextHint: "Right-click for devices"
        detail: Audio.micDescription
        symbol: Audio.micIcon
        percent: Audio.micPercent
        interactive: Audio.hasMic
        onMoveUp: inputsButton.forceActiveFocus(Qt.BacktabFocusReason)
        onSetLevel: value => Audio.setMicPercent(value)
        onToggledMute: Audio.toggleMicMute()
        onContextRequested: QuickSettings.setPage("Audio input")
    }
}
