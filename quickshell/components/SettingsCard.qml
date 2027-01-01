import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
import "../services"
import ".."

Item {
    id: root
    signal closeRequested()

    readonly property string page: QuickSettings.page
    readonly property bool topLevelView: QuickSettings.topLevelView
    readonly property int dotsReserve: topLevelView ? 28 : 0
    readonly property int contentPadding: 28
    readonly property int topAlignedY: contentPadding - 4
    readonly property int leftWidth: Math.round(width * 0.56)
    readonly property int rightWidth: Math.max(0, width - leftWidth - 1)
    readonly property real leftImplicitHeight: (page === ""
        ? (controlsLoader.implicitHeight || 0) + controlsLoader.y
        : (pageLoader.implicitHeight || 0) + topAlignedY) + contentPadding + dotsReserve

    property string openerKey: ""
    property bool _returningFromPage: false
    property bool _ready: false

    implicitHeight: Math.max(leftImplicitHeight, calendar.implicitHeight + 2 * contentPadding)
    focus: true

    function prepareOpen() {
        calendar.resetToToday()
        openerKey = ""
        _returningFromPage = false
        if (page === "") root.forceActiveFocus(Qt.OtherFocusReason)
        else if (pageLoader.item) pageLoader.item.focusDefault()
    }

    function back() {
        if (pageLoader.item?.handleBack()) return
        _returningFromPage = QuickSettings.page !== "" && QuickSettings.page !== "Audio input"
        QuickSettings.back()
    }

    onPageChanged: {
        if (_ready && page === "") _returningFromPage = true
    }

    Keys.onEscapePressed: page ? back() : closeRequested()
    Keys.onLeftPressed: if (page === "") controlsLoader.item?.focusToggleRow(Qt.BacktabFocusReason)
    Keys.onRightPressed: if (page === "") controlsLoader.item?.focusToggleRow(Qt.TabFocusReason)
    Keys.onUpPressed: if (page === "") controlsLoader.item?.stepControlsRow("toggles", -1)
    Keys.onDownPressed: if (page === "") controlsLoader.item?.focusToggleRow(Qt.TabFocusReason)

    Shortcut {
        sequences: ["Tab"]
        context: Qt.WindowShortcut
        enabled: root.visible && QuickSettings.topLevelView && !QuickSettings.drilledDown
            && !(pageLoader.item?.blocksShortcuts)
        onActivated: QuickSettings.cycleTopView()
    }

    Shortcut {
        sequences: ["["]
        context: Qt.WindowShortcut
        enabled: root.visible && !(pageLoader.item?.blocksShortcuts)
        onActivated: calendar.shiftMonth(-1)
    }

    Shortcut {
        sequences: ["]"]
        context: Qt.WindowShortcut
        enabled: root.visible && !(pageLoader.item?.blocksShortcuts)
        onActivated: calendar.shiftMonth(1)
    }

    Shortcut {
        sequences: ["0", "Home"]
        context: Qt.WindowShortcut
        enabled: root.visible && !(pageLoader.item?.blocksShortcuts)
        onActivated: calendar.resetToToday()
    }

    Component.onCompleted: _ready = true

    // Default Controls view loaded lazily as a peer page.
    Loader {
        id: controlsLoader
        active: root.page === ""
        source: Qt.resolvedUrl("ControlsPage.qml")
        x: root.contentPadding
        y: MediaPlayback.hasPlayer ? root.topAlignedY : root.contentPadding + 10
        width: Math.max(0, root.leftWidth - 2 * root.contentPadding)
        transform: Translate { id: controlsSlide; y: 0 }

        ParallelAnimation {
            id: controlsEnter
            NumberAnimation { target: controlsLoader; property: "opacity"; from: 0; to: 1; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { target: controlsSlide; property: "y"; from: 5; to: 0; duration: 140; easing.type: Easing.OutCubic }
        }

        onLoaded: {
            if (!root._ready) return
            if (root.openerKey !== "") {
                const key = root.openerKey
                root.openerKey = ""
                root._returningFromPage = false
                Qt.callLater(() => controlsLoader.item?.focusOpener(key))
                controlsEnter.restart()
            } else if (root._returningFromPage) {
                root._returningFromPage = false
                Qt.callLater(() => controlsLoader.item?.focusToggleRow(Qt.TabFocusReason))
                controlsEnter.restart()
            }
        }
    }

    Connections {
        target: controlsLoader.item
        ignoreUnknownSignals: true
        function onPageRequested(title, openerKey) {
            root.openerKey = openerKey
            QuickSettings.setPage(title)
        }
        function onCloseRequested() {
            root.closeRequested()
        }
    }

    // Domain-owned sub-pages loaded lazily behind the uniform page interface.
    Loader {
        id: pageLoader
        active: root.page !== ""
        x: root.contentPadding
        y: root.topAlignedY
        width: controlsLoader.width
        height: root.page === "Notifications"
            ? Math.max(implicitHeight, root.height - root.topAlignedY - root.contentPadding - root.dotsReserve)
            : implicitHeight
        sourceComponent: root.page === "Notifications" ? notificationsPage
            : root.page === "Wi-Fi" ? networkPage
            : root.page === "Bluetooth" ? bluetoothPage
            : root.page === "Audio" ? audioOutputPage
            : root.page === "Audio input" ? audioInputPage
            : root.page === "Keep awake" ? keepAwakePage
            : root.page === "Do not disturb" ? dndPage
            : root.page === "Night light" ? nightLightPage
            : root.page === "System" ? systemPage
            : root.page === "Battery" ? batteryPage
            : null
        transform: Translate { id: pageSlide; y: 0 }

        ParallelAnimation {
            id: pageEnter
            NumberAnimation { target: pageLoader; property: "opacity"; from: 0; to: 1; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { target: pageSlide; property: "y"; from: 5; to: 0; duration: 140; easing.type: Easing.OutCubic }
        }

        onLoaded: {
            if (!root._ready) return
            item?.focusDefault()
            pageEnter.restart()
        }
    }

    Connections {
        target: pageLoader.item
        ignoreUnknownSignals: true
        function onBackRequested() { root.back() }
    }

    Component { id: notificationsPage; NotificationsView {} }
    Component { id: networkPage; NetworkPage {} }
    Component { id: bluetoothPage; BluetoothPage {} }
    Component { id: audioOutputPage; AudioPage { inputMode: false } }
    Component { id: audioInputPage; AudioPage { inputMode: true } }
    Component { id: keepAwakePage; CountdownPage { title: "Keep awake"; timer: IdleInhibit.timer } }
    Component { id: dndPage; CountdownPage { title: "Do not disturb"; timer: Notifications.quietTimer } }
    Component { id: nightLightPage; NightLightPage {} }
    Component { id: systemPage; SystemPage {} }
    Component { id: batteryPage; BatteryPage {} }

    // Quiet top-level view indicator dots (Controls · Notifications · System).
    Row {
        id: viewDots
        visible: root.topLevelView
        anchors.horizontalCenter: controlsLoader.horizontalCenter
        y: root.height - root.contentPadding - 23
        spacing: 4

        Repeater {
            model: QuickSettings.topViews

            Item {
                id: dotSlot
                required property string modelData
                readonly property bool current: modelData === root.page
                readonly property bool unread: modelData === "Notifications" && !current

                width: 16
                height: 16

                Rectangle {
                    anchors.centerIn: parent
                    width: dotSlot.current || dotSlot.unread ? 5 : 4
                    height: width
                    radius: width / 2
                    color: dotSlot.unread ? Colors.accent
                        : dotSlot.current || dotArea.containsMouse ? Colors.fg
                        : Colors.dim
                    opacity: dotArea.containsMouse || dotSlot.current ? 1.0
                        : dotSlot.unread ? 0.75
                        : 0.45
                    Behavior on color { ColorAnimation { duration: 100 } }
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                }

                MouseArea {
                    id: dotArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: QuickSettings.setPage(dotSlot.modelData)
                }
            }
        }
    }

    // Single inset 1px vertical hairline divider between Left and Right columns.
    Rectangle {
        x: root.leftWidth
        y: root.contentPadding
        width: 1
        height: Math.max(0, root.height - 2 * root.contentPadding)
        color: Config.glassBorder
    }

    CalendarView {
        id: calendar
        x: root.leftWidth + 1 + root.contentPadding
        y: root.contentPadding
        width: Math.max(0, root.rightWidth - 2 * root.contentPadding)
    }
}
