import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../services"
import ".."

ColumnLayout {
    id: root
    signal backRequested()
    readonly property bool blocksShortcuts: true

    spacing: 22

    function handleBack() {
        return false
    }

    function focusDefault() {
        temperature.forceActiveFocus(Qt.OtherFocusReason)
    }

    SettingsPageHeader {
        id: header
        title: "Night light"
        onBackRequested: root.backRequested()
        onMoveDown: temperature.forceActiveFocus(Qt.TabFocusReason)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 16

        Text {
            text: "Warm"
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.fg
        }

        LevelSlider {
            id: temperature
            Accessible.name: "Night light temperature"
            from: 2500
            to: 6500
            stepSize: 100
            snapMode: Slider.SnapAlways
            value: NightLight.temperature
            Keys.onUpPressed: header.focusBack(Qt.BacktabFocusReason)
            Keys.onDownPressed: schedule.forceActiveFocus(Qt.TabFocusReason)
            onMoved: NightLight.temperature = Math.round(value)
        }

        Text {
            text: "Cool"
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.fg
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        AbstractButton {
            id: schedule
            Layout.fillWidth: true
            implicitHeight: 32
            padding: 0
            text: "Daily schedule"
            Accessible.checked: NightLight.scheduled
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            background: Item {
                Rectangle {
                    x: -8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2
                    height: schedule.visualFocus ? 14 : 0
                    radius: 1
                    color: Colors.accent
                    opacity: schedule.visualFocus ? 1 : 0
                    Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                }
            }
            contentItem: RowLayout {
                Text {
                    text: schedule.text
                    font.family: "Inter"
                    font.pixelSize: Config.smallFontSize
                    color: schedule.hovered || schedule.visualFocus ? Colors.accent : Colors.fg
                    Behavior on color { ColorAnimation { duration: 100 } }
                }
                Text {
                    Layout.fillWidth: true
                    text: NightLight.scheduled ? "On" : "Off"
                    font.family: "Inter"
                    font.pixelSize: Config.smallFontSize
                    color: NightLight.scheduled ? Colors.accent : Colors.dim
                    Behavior on color { ColorAnimation { duration: 100 } }
                }
            }
            Keys.onUpPressed: temperature.forceActiveFocus(Qt.BacktabFocusReason)
            Keys.onLeftPressed: root.backRequested()
            Keys.onRightPressed: startField.forceActiveFocus(Qt.TabFocusReason)
            Keys.onReturnPressed: click()
            Keys.onEnterPressed: click()
            onClicked: NightLight.scheduled = !NightLight.scheduled
        }

        TimeField {
            id: startField
            Accessible.name: "Start time"
            time: NightLight.startTime
            other: NightLight.endTime
            Keys.onUpPressed: temperature.forceActiveFocus(Qt.BacktabFocusReason)
            onCommitted: value => NightLight.startTime = value
        }

        Text {
            text: "to"
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
            color: Colors.dim
        }

        TimeField {
            id: endField
            Accessible.name: "End time"
            time: NightLight.endTime
            other: NightLight.startTime
            Keys.onUpPressed: temperature.forceActiveFocus(Qt.BacktabFocusReason)
            onCommitted: value => NightLight.endTime = value
        }
    }
}
