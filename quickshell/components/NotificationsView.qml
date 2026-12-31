import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"
import ".."

ColumnLayout {
    id: root
    signal backRequested()
    readonly property bool blocksShortcuts: false

    SystemClock {
        id: clk
        precision: SystemClock.Minutes
    }

    spacing: 16

    function handleBack() {
        return false
    }

    function focusDefault() {
        header.focusBack()
    }

    Connections {
        target: Notifications
        function onHistoryChanged() {
            if (root.visible && Notifications.history.length === 0) {
                root.backRequested()
            }
        }
    }

    SettingsPageHeader {
        id: header
        title: "Notifications"
        actionText: Notifications.history.length > 0 ? "Clear" : ""
        actionAccent: false
        onBackRequested: root.backRequested()
        onMoveDown: if (nlist.count > 0) {
            nlist.currentIndex = 0
            nlist.keyboardNav = true
            nlist.forceActiveFocus(Qt.TabFocusReason)
        }
        onActionClicked: {
            Notifications.clearHistory()
            root.backRequested()
        }
    }

    ListView {
        id: nlist
        Layout.fillWidth: true
        Layout.fillHeight: true
        readonly property int rowHeight: 44
        property bool keyboardNav: false
        Layout.preferredHeight: Math.min(Math.max(count, 1), 4) * (rowHeight + spacing) - (count > 0 ? spacing : 0)
        clip: true
        spacing: 14
        interactive: contentHeight > height
        model: Notifications.history

        onVisibleChanged: if (!visible) keyboardNav = false

        function dismissCurrent() {
            if (currentIndex >= 0 && currentIndex < Notifications.history.length) {
                Notifications.removeHistory(Notifications.history[currentIndex].notifId)
            }
        }

        Keys.onUpPressed: event => {
            if (currentIndex <= 0) {
                keyboardNav = false
                header.focusBack(Qt.BacktabFocusReason)
            } else {
                keyboardNav = true
                event.accepted = false
            }
        }
        Keys.onDownPressed: event => {
            keyboardNav = true
            event.accepted = false
        }
        Keys.onLeftPressed: root.backRequested()
        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) dismissCurrent() }
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) dismissCurrent() }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) dismissCurrent() }
        Keys.onDeletePressed: dismissCurrent()

        Text {
            visible: nlist.count === 0
            anchors.centerIn: parent
            text: "No notifications"
            color: Colors.dim
            font.family: "Inter"
            font.pixelSize: Config.smallFontSize
        }

        delegate: Item {
            id: item
            required property var modelData
            readonly property bool critical: !!modelData.critical
            readonly property bool keyFocused: ListView.view.activeFocus && ListView.view.keyboardNav && ListView.isCurrentItem
            readonly property bool highlighted: rowArea.containsMouse || keyFocused

            width: ListView.view.width
            height: nlist.rowHeight

            Rectangle {
                x: 0
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: item.keyFocused ? 18 : 0
                radius: 1
                color: item.critical ? Colors.urgent : Colors.accent
                opacity: item.keyFocused ? 1 : 0
                Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 100 } }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                spacing: 14

                NotifIcon {
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 4
                    iconSize: 18
                    appIcon: item.modelData.appIcon
                    appName: item.modelData.appName
                    critical: item.critical
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    Text {
                        Layout.fillWidth: true
                        text: item.modelData.summary || item.modelData.appName
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: item.critical ? Colors.urgent
                            : item.highlighted ? Colors.accent : Colors.fg
                        font.family: "Inter"
                        font.pixelSize: Config.smallFontSize
                        Behavior on color { ColorAnimation { duration: 100 } }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text !== ""
                        textFormat: Text.PlainText
                        text: item.modelData.previewBody
                        elide: Text.ElideRight
                        color: Colors.dim
                        font.family: "Inter"
                        font.pixelSize: Config.tinyFontSize
                    }
                }

                Text {
                    text: Notifications.formatRelativeTime(item.modelData.ts, clk.date.getTime())
                    color: item.highlighted ? (item.critical ? Colors.urgent : Colors.fg) : Colors.dim
                    font.family: "Inter"
                    font.pixelSize: Config.tinyFontSize
                    Behavior on color { ColorAnimation { duration: 100 } }
                }
            }

            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: nlist.keyboardNav = false
                onClicked: Notifications.removeHistory(item.modelData.notifId)
            }
        }
    }
}
