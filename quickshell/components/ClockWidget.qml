import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../services"

Item {
    id: clock
    required property var screen
    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    SystemClock {
        id: sysclock
        precision: SystemClock.Minutes
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 10

        Text {
            text: Qt.formatDateTime(sysclock.date, "h:mm AP")
            color: Colors.fg
            font.family: "Inter"
            font.pixelSize: Config.fontSize
            font.weight: Font.Bold
        }

        Text {
            text: Qt.formatDateTime(sysclock.date, "ddd MMM dd")
            color: Colors.dim
            font.family: "Inter"
            font.pixelSize: Config.tinyFontSize
        }
    }

    // Click opens the unified top panel (Notifications when history > 0, else Controls).
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: QuickSettings.toggleClock(clock.screen)
    }
}
