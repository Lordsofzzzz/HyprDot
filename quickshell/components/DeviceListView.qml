import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import ".."

ListView {
    id: list

    required property var describeItem
    property string emptyText: ""
    property int maxVisibleRows: 5
    property bool keyboardNav: false
    signal activated(var item, int index)
    signal managed(var item)
    signal backRequested()
    signal moveUp()
    signal moveDown()

    function focusKeyboard(index) {
        if (count <= 0) return
        currentIndex = Math.max(0, Math.min(count - 1, index ?? 0))
        keyboardNav = true
        forceActiveFocus(Qt.TabFocusReason)
    }

    Layout.fillWidth: true
    Layout.preferredHeight: Math.min(maxVisibleRows, Math.max(count, 1)) * 46
    clip: true
    keyNavigationWraps: false
    onVisibleChanged: if (!visible) keyboardNav = false
    Keys.onUpPressed: event => {
        if (!keyboardNav && count > 0) {
            keyboardNav = true
            currentIndex = Math.max(0, currentIndex)
            event.accepted = true
        } else if (currentIndex <= 0) {
            keyboardNav = false
            list.moveUp()
            event.accepted = true
        } else {
            event.accepted = false
        }
    }
    Keys.onDownPressed: event => {
        if (!keyboardNav && count > 0) {
            keyboardNav = true
            currentIndex = Math.max(0, currentIndex)
            event.accepted = true
        } else if (currentIndex >= count - 1) {
            list.moveDown()
            event.accepted = true
        } else {
            event.accepted = false
        }
    }
    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) currentItem?.choose() }
    Keys.onReturnPressed: event => {
        if (event.isAutoRepeat || !currentItem) return
        if (currentItem.manageable) list.managed(currentItem.modelData)
        else currentItem.choose()
    }
    Keys.onEnterPressed: event => {
        if (event.isAutoRepeat || !currentItem) return
        if (currentItem.manageable) list.managed(currentItem.modelData)
        else currentItem.choose()
    }
    Keys.onLeftPressed: list.backRequested()
    Keys.onRightPressed: if (currentItem?.manageable) list.managed(currentItem.modelData)
    Keys.onBackPressed: list.backRequested()

    Text {
        visible: list.count === 0
        anchors.centerIn: parent
        color: Colors.dim
        font.family: "Inter"
        font.pixelSize: Config.smallFontSize
        text: list.emptyText
    }

    delegate: ItemDelegate {
        id: option
        required property var modelData
        required property int index
        readonly property var row: list.describeItem(modelData)
        readonly property bool available: row.available ?? true
        readonly property bool manageable: !!row.manageable
        readonly property string badge: row.badge ?? ""
        readonly property string manageLabel: row.manageLabel ?? ""
        readonly property bool keyFocused: list.activeFocus && list.keyboardNav && option.ListView.isCurrentItem

        enabled: available
        width: list.width
        height: 46
        leftPadding: 10
        rightPadding: 4
        topPadding: 6
        bottomPadding: 6
        text: row.title

        onHoveredChanged: if (hovered) list.keyboardNav = false

        HoverHandler {
            enabled: option.enabled
            cursorShape: Qt.PointingHandCursor
        }

        background: Item {
            Rectangle {
                x: 0
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: option.keyFocused ? 16 : 0
                radius: 1
                color: Colors.accent
                opacity: option.keyFocused ? 1 : 0
                Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 100 } }
            }
        }

        contentItem: RowLayout {
            Text {
                Layout.fillWidth: true
                text: option.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: "Inter"
                font.pixelSize: Config.smallFontSize
                color: option.row.selected || option.hovered || option.keyFocused ? Colors.accent : Colors.fg
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            Text {
                text: option.row.status ?? ""
                textFormat: Text.PlainText
                font.family: "Inter"
                font.pixelSize: Config.tinyFontSize
                color: option.hovered || option.keyFocused ? Colors.fg : Colors.dim
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            Text {
                visible: option.badge !== ""
                Layout.preferredWidth: 44
                horizontalAlignment: Text.AlignRight
                text: option.badge
                textFormat: Text.PlainText
                font.family: "Inter"
                font.pixelSize: Config.tinyFontSize
                color: option.hovered || option.keyFocused ? Colors.fg : Colors.dim
                Behavior on color { ColorAnimation { duration: 100 } }
            }
            SettingsIconButton {
                visible: option.manageable
                symbol: "back"
                rotation: 180
                iconSize: 18
                tint: Colors.dim
                text: option.manageLabel
                onClicked: list.managed(option.modelData)
            }
        }

        function choose() {
            if (!option.available) return
            list.activated(option.modelData, option.index)
        }

        onClicked: choose()
    }
}
