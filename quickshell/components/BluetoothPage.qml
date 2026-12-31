import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../services"
import ".."

ColumnLayout {
    id: root
    signal backRequested()
    readonly property bool blocksShortcuts: false

    Binding { target: Bluetooth; property: "pageOpen"; value: true }

    spacing: 22

    function handleBack() {
        if (Bluetooth.managing) {
            Bluetooth.closeManaged()
            return true
        }
        return false
    }

    function focusDefault() {
        if (Bluetooth.managing) {
            if (Bluetooth.hasSecondaryAction) trust.forceActiveFocus(Qt.OtherFocusReason)
            else forget.forceActiveFocus(Qt.OtherFocusReason)
        } else {
            devices.currentIndex = 0
            devices.forceActiveFocus()
        }
    }

    Connections {
        target: Bluetooth
        function onManagingChanged() {
            if (Bluetooth.managing && Bluetooth.hasSecondaryAction) {
                trust.forceActiveFocus(Qt.OtherFocusReason)
            } else if (Bluetooth.managing) {
                forget.forceActiveFocus(Qt.OtherFocusReason)
            } else if (root.visible) {
                devices.forceActiveFocus()
            }
        }
    }

    SettingsPageHeader {
        id: header
        title: Bluetooth.managing ? Bluetooth.managedTitle : "Bluetooth"
        actionText: Bluetooth.canScan ? Bluetooth.scanLabel : ""
        onBackRequested: root.backRequested()
        onMoveDown: if (devices.visible) devices.focusKeyboard(0); else focusDefault()
        onActionClicked: {
            Bluetooth.toggleScan()
            devices.forceActiveFocus()
        }
    }

    Text {
        visible: Bluetooth.managing && Bluetooth.managedDetailLine !== ""
        Layout.fillWidth: true
        text: Bluetooth.managedDetailLine
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        color: Colors.dim
    }

    RowLayout {
        visible: Bluetooth.managing
        Layout.fillWidth: true
        spacing: 24

        Text {
            Layout.fillWidth: true
            text: Bluetooth.managedSubtitle
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.dim
        }

        AbstractButton {
            id: trust
            visible: Bluetooth.hasSecondaryAction
            text: Bluetooth.secondaryActionLabel
            HoverHandler { enabled: trust.enabled; cursorShape: Qt.PointingHandCursor }
            Keys.onUpPressed: header.focusBack(Qt.BacktabFocusReason)
            Keys.onLeftPressed: root.backRequested()
            Keys.onRightPressed: if (forget.enabled) forget.forceActiveFocus(Qt.TabFocusReason)
            Keys.onReturnPressed: if (enabled) click()
            Keys.onEnterPressed: if (enabled) click()
            background: null
            contentItem: Text {
                text: trust.text
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                color: trust.hovered || trust.visualFocus ? Colors.fg : Colors.accent
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            onClicked: Bluetooth.triggerSecondaryAction()
        }

        AbstractButton {
            id: forget
            enabled: Bluetooth.canForget
            text: Bluetooth.confirmForget ? "Confirm forget" : "Forget"
            HoverHandler { enabled: forget.enabled; cursorShape: Qt.PointingHandCursor }
            Keys.onUpPressed: header.focusBack(Qt.BacktabFocusReason)
            Keys.onLeftPressed: if (trust.visible) trust.forceActiveFocus(Qt.BacktabFocusReason); else root.backRequested()
            Keys.onReturnPressed: if (enabled) click()
            Keys.onEnterPressed: if (enabled) click()
            background: null
            contentItem: Text {
                text: forget.text
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                color: forget.hovered || forget.visualFocus || Bluetooth.confirmForget ? Colors.urgent : Colors.dim
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            onClicked: Bluetooth.requestForget()
        }
    }

    Text {
        visible: Bluetooth.error !== ""
        Layout.fillWidth: true
        text: Bluetooth.error
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        font.family: "Inter"
        font.pixelSize: Config.tinyFontSize
        color: Colors.urgent
    }

    DeviceListView {
        id: devices
        visible: !Bluetooth.managing
        model: Bluetooth.items
        describeItem: item => Bluetooth.describeItem(item)
        emptyText: Bluetooth.emptyText
        maxVisibleRows: 5
        onActivated: item => Bluetooth.activate(item)
        onManaged: item => Bluetooth.manage(item)
        onBackRequested: root.backRequested()
        onMoveUp: header.focusBack(Qt.BacktabFocusReason)
    }
}
