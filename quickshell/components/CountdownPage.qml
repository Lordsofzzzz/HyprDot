import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import ".."

ColumnLayout {
    id: root
    required property string title
    required property var timer
    signal backRequested()
    readonly property bool blocksShortcuts: false

    spacing: 22

    function handleBack() {
        return false
    }

    function focusDefault() {
        const idx = root.timer.active ? Math.max(0, durations.model.indexOf(root.timer.duration)) : 0
        durations.itemAt(idx)?.forceActiveFocus(Qt.OtherFocusReason)
    }

    SettingsPageHeader {
        id: header
        title: root.title
        actionText: root.timer.active ? "Turn off" : ""
        actionAccent: false
        onBackRequested: root.backRequested()
        onMoveDown: durations.itemAt(0)?.forceActiveFocus(Qt.TabFocusReason)
        onActionClicked: {
            root.timer.active = false
            root.backRequested()
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            id: durations
            model: [15, 30, 60, 120, 0]

            AbstractButton {
                id: durationOption
                required property int modelData
                required property int index
                readonly property bool selected: root.timer.active && root.timer.duration === modelData

                Layout.fillWidth: true
                implicitHeight: 34
                padding: 0
                text: ["15 minutes", "30 minutes", "1 hour", "2 hours", "Until turned off"][index]
                Accessible.checked: selected

                HoverHandler { cursorShape: Qt.PointingHandCursor }

                background: Item {
                    Rectangle {
                        x: -8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2
                        height: durationOption.visualFocus ? 14 : 0
                        radius: 1
                        color: Colors.accent
                        opacity: durationOption.visualFocus ? 1 : 0
                        Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 100 } }
                    }
                }

                contentItem: RowLayout {
                    Text {
                        Layout.fillWidth: true
                        text: durationOption.text
                        font.family: "Inter"
                        font.pixelSize: Config.smallFontSize
                        color: durationOption.selected || durationOption.hovered || durationOption.visualFocus ? Colors.accent : Colors.fg
                        Behavior on color { ColorAnimation { duration: 100 } }
                    }
                    Text {
                        visible: durationOption.selected
                        text: "\u2713"
                        font.family: "Inter"
                        font.pixelSize: Config.smallFontSize
                        color: Colors.accent
                    }
                }

                Keys.onUpPressed: {
                    if (!visualFocus) forceActiveFocus(Qt.TabFocusReason)
                    else if (index === 0) header.focusBack(Qt.BacktabFocusReason)
                    else durations.itemAt(index - 1).forceActiveFocus(Qt.BacktabFocusReason)
                }
                Keys.onDownPressed: {
                    if (!visualFocus) forceActiveFocus(Qt.TabFocusReason)
                    else if (index < durations.count - 1) durations.itemAt(index + 1).forceActiveFocus(Qt.TabFocusReason)
                }
                Keys.onLeftPressed: root.backRequested()
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
                onClicked: {
                    if (durationOption.selected) root.timer.active = false
                    else root.timer.enableFor(modelData)
                    root.backRequested()
                }
            }
        }
    }
}
