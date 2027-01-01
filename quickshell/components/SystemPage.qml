import QtQuick
import QtQuick.Layouts
import "../services"
import ".."

ColumnLayout {
    id: root
    signal backRequested()
    readonly property bool blocksShortcuts: false

    Binding { target: Telemetry; property: "systemActive"; value: true }
    Binding { target: Telemetry; property: "systemMetric"; value: details.metric }
    Binding { target: QuickSettings; property: "drilledDown"; value: !!details.selection }

    spacing: 22

    function handleBack() {
        if (details.selection) {
            details.leave()
            return true
        }
        return false
    }

    function focusDefault() {
        header.focusBack()
    }

    SettingsPageHeader {
        id: header
        title: details.heading
        subtitle: !details.selection ? details.uptime : ""
        onBackRequested: root.backRequested()
        onMoveDown: if (!details.selection) details.focusFirstRow()
    }

    SystemDetails {
        id: details
        Layout.fillWidth: true
        onOpened: header.focusBack()
        onMoveUp: header.focusBack(Qt.BacktabFocusReason)
        onBackRequested: root.backRequested()
    }
}
