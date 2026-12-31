import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../services"
import ".."

ColumnLayout {
    id: root
    signal backRequested()
    readonly property bool blocksShortcuts: Network.prompting

    Binding { target: Network; property: "pageOpen"; value: true }

    spacing: 22

    function handleBack() {
        const hadPrompt = Network.prompting
        Network.resetPrompt()
        if (Network.managing) {
            Network.closeManaged()
            return true
        }
        return hadPrompt
    }

    function focusDefault() {
        if (Network.prompting) password.forceActiveFocus()
        else if (Network.managing) forget.forceActiveFocus(Qt.OtherFocusReason)
        else {
            devices.currentIndex = 0
            devices.forceActiveFocus()
        }
    }

    Connections {
        target: Network
        function onPromptChanged() {
            password.clear()
            if (Network.prompting) password.forceActiveFocus()
            else if (root.visible) devices.forceActiveFocus()
        }
        function onManagingChanged() {
            if (Network.managing) forget.forceActiveFocus(Qt.OtherFocusReason)
            else if (root.visible && !Network.prompting) devices.forceActiveFocus()
        }
    }

    SettingsPageHeader {
        id: header
        title: Network.managing ? Network.managedTitle
            : Network.prompting ? Network.promptTitle
            : "Wi-Fi"
        onBackRequested: root.backRequested()
        onMoveDown: if (devices.visible) devices.focusKeyboard(0); else focusDefault()
    }

    Text {
        visible: Network.managing && Network.managedDetailLine !== ""
        Layout.fillWidth: true
        text: Network.managedDetailLine
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: Colors.dim
    }

    RowLayout {
        visible: Network.managing
        Layout.fillWidth: true
        spacing: 24

        Text {
            Layout.fillWidth: true
            text: Network.managedSubtitle
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.dim
        }

        AbstractButton {
            id: forget
            enabled: Network.canForget
            text: Network.confirmForget ? "Confirm forget" : "Forget"
            HoverHandler { enabled: forget.enabled; cursorShape: Qt.PointingHandCursor }
            Keys.onUpPressed: header.focusBack(Qt.BacktabFocusReason)
            Keys.onLeftPressed: root.backRequested()
            Keys.onReturnPressed: if (enabled) click()
            Keys.onEnterPressed: if (enabled) click()
            background: null
            contentItem: Text {
                text: forget.text
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                color: forget.hovered || forget.visualFocus || Network.confirmForget ? Colors.urgent : Colors.dim
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            onClicked: Network.requestForget()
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
            Keys.onUpPressed: header.focusBack(Qt.BacktabFocusReason)
            onAccepted: if (join.enabled) join.click()
        }

        AbstractButton {
            id: join
            text: "Connect"
            enabled: Network.prompting && password.length > 0 && !Network.promptBusy
            HoverHandler { enabled: join.enabled; cursorShape: Qt.PointingHandCursor }
            Keys.onUpPressed: header.focusBack(Qt.BacktabFocusReason)
            Keys.onLeftPressed: password.forceActiveFocus(Qt.BacktabFocusReason)
            Keys.onReturnPressed: if (enabled) click()
            Keys.onEnterPressed: if (enabled) click()
            background: null
            contentItem: Text {
                text: join.text
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                color: !join.enabled ? Colors.dim : join.hovered || join.visualFocus ? Colors.fg : Colors.accent
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            onClicked: Network.submitPassword(password.text)
        }
    }

    Text {
        visible: Network.error !== ""
        Layout.fillWidth: true
        text: Network.error
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        font.family: "Inter"
        font.pixelSize: Config.tinyFontSize
        color: Colors.urgent
    }

    DeviceListView {
        id: devices
        visible: !Network.prompting && !Network.managing
        model: Network.items
        describeItem: item => Network.describeItem(item)
        emptyText: Network.emptyText
        maxVisibleRows: 5
        onActivated: item => Network.activate(item)
        onManaged: item => Network.manage(item)
        onBackRequested: root.backRequested()
        onMoveUp: header.focusBack(Qt.BacktabFocusReason)
    }
}
