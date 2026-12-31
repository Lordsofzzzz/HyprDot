import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: root
    signal backRequested()
    readonly property bool blocksShortcuts: false

    spacing: 22

    function handleBack() {
        return false
    }

    function focusDefault() {
        header.focusBack()
    }

    SettingsPageHeader {
        id: header
        title: "Battery"
        onBackRequested: root.backRequested()
    }

    BatteryDetails {
        Layout.fillWidth: true
    }
}
