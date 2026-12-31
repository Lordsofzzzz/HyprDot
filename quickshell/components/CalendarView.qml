import QtQuick
import QtQuick.Layouts
import Quickshell
import "calendar.mjs" as CalendarLogic
import ".."

Item {
    id: root

    SystemClock {
        id: clk
        precision: SystemClock.Minutes
    }

    property int viewYear: 2000
    property int viewMonth: 0
    readonly property int cellWidth: Math.floor(col.width / 7)
    readonly property var cells: CalendarLogic.buildCalendarCells(root.viewYear, root.viewMonth, clk.date)
    readonly property bool isCurrentMonth: clk.date.getFullYear() === root.viewYear && clk.date.getMonth() === root.viewMonth

    implicitHeight: col.implicitHeight
    focus: false
    activeFocusOnTab: false

    function resetToToday() {
        viewYear = clk.date.getFullYear()
        viewMonth = clk.date.getMonth()
    }

    function shiftMonth(delta) {
        let m = viewMonth + delta
        let y = viewYear
        if (m < 0) { m = 11; y-- }
        else if (m > 11) { m = 0; y++ }
        viewMonth = m
        viewYear = y
    }

    Component.onCompleted: resetToToday()

    Keys.onLeftPressed: root.shiftMonth(-1)
    Keys.onRightPressed: root.shiftMonth(1)

    WheelHandler {
        onWheel: event => {
            if (!event.angleDelta.y) return
            root.shiftMonth(event.angleDelta.y > 0 ? -1 : 1)
            event.accepted = true
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onPressed: mouse => {
            root.forceActiveFocus(Qt.MouseFocusReason)
            mouse.accepted = false
        }
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 12

        // Month header
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                Layout.fillWidth: true
                text: Qt.locale().monthName(root.viewMonth, Locale.LongFormat) + " " + root.viewYear
                color: monthHover.containsMouse && !root.isCurrentMonth ? Colors.accent : Colors.fg
                font.family: "Inter"
                font.pixelSize: Config.fontSize - 1
                font.weight: Font.Medium
                Behavior on color { ColorAnimation { duration: 100 } }

                MouseArea {
                    id: monthHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.isCurrentMonth ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: {
                        root.forceActiveFocus(Qt.MouseFocusReason)
                        if (!root.isCurrentMonth) root.resetToToday()
                    }
                }
            }

            Repeater {
                model: [{ glyph: "\u2039", step: -1 }, { glyph: "\u203A", step: 1 }]

                Text {
                    required property var modelData
                    Layout.preferredWidth: 24
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData.glyph
                    color: arrow.containsMouse ? Colors.accent : Colors.dim
                    font.family: "Inter"
                    font.pixelSize: Config.fontSize + 4
                    Behavior on color { ColorAnimation { duration: 100 } }

                    MouseArea {
                        id: arrow
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.forceActiveFocus(Qt.MouseFocusReason)
                            root.shiftMonth(modelData.step)
                        }
                    }
                }
            }
        }

        // Weekday labels
        Row {
            Layout.fillWidth: true

            Repeater {
                model: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

                Text {
                    required property string modelData
                    width: root.cellWidth
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Colors.dim
                    font.family: "Inter"
                    font.pixelSize: Config.tinyFontSize
                }
            }
        }

        // Day grid
        Grid {
            columns: 7
            Layout.fillWidth: true

            Repeater {
                model: root.cells

                Rectangle {
                    required property var modelData
                    width: root.cellWidth
                    height: 34
                    radius: Config.softRadius
                    color: modelData.today
                        ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                        : "transparent"

                    Text {
                        anchors.centerIn: parent
                        visible: parent.modelData.day > 0
                        text: parent.modelData.day
                        color: parent.modelData.today ? Colors.accent
                            : (parent.modelData.weekend ? Colors.dim : Colors.fg)
                        font.family: "Inter"
                        font.pixelSize: Config.smallFontSize
                        font.weight: parent.modelData.today ? Font.Medium : Font.Normal
                    }
                }
            }
        }
    }
}
