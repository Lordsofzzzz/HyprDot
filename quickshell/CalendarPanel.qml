// ── Calendar + notifications panel ─────────────────────────────────
// Frosted card under the bar clock: month grid on top, notification
// history alongside it. Opens from a clock click or ALT+C.
// ← → change month · Esc or click outside closes.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import "."
import "services"
import "components"

PanelWindow {
    id: root

    required property NotificationService notifs

    // ── Interface (same contract as PowerMenu) ─────────────────
    visible: false
    signal requestClose()
    signal requestToggle()

    onRequestToggle: root.toggle()
    onRequestClose: root.close()

    function toggle() {
        if (closing) {
            closing = false
            closeAnim.stop()
            contentItem.opacity = 1
        } else if (visible) {
            close()
        } else {
            visible = true
        }
    }

    function close() {
        if (!visible && !closing) return
        if (closing) return
        closing = true
        closeAnim.start()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: -1
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "calendar-panel"

    HyprlandFocusGrab {
        windows: [root]
        active: root.visible
        onCleared: root.requestClose()
    }

    GlobalShortcut {
        name: "calendar"
        description: "Toggle calendar and notifications"
        onPressed: root.toggle()
    }

    Connections {
        target: Panels
        function onToggleCalendar() { root.toggle() }
    }

    // ── Animation state (same fade-out as the other overlays) ──
    property bool closing: false

    SequentialAnimation {
        id: closeAnim
        NumberAnimation {
            target: root
            property: "contentItem.opacity"
            to: 0
            duration: Config.animationDuration
        }
        ScriptAction {
            script: {
                root.closing = false
                root.visible = false
            }
        }
    }

    // ── Calendar state ─────────────────────────────────────────
    SystemClock {
        id: clk
        precision: SystemClock.Minutes
    }

    property int viewYear: 2000
    property int viewMonth: 0
    readonly property int cellWidth: Math.floor(col.width / 7)
    readonly property int inset: 24

    function shiftMonth(delta) {
        let m = viewMonth + delta
        let y = viewYear
        if (m < 0) { m = 11; y-- }
        else if (m > 11) { m = 0; y++ }
        viewMonth = m
        viewYear = y
    }

    readonly property var cells: {
        const first = new Date(viewYear, viewMonth, 1).getDay()
        const days = new Date(viewYear, viewMonth + 1, 0).getDate()
        const total = Math.ceil((first + days) / 7) * 7
        const t = clk.date
        const isCurrent = t.getFullYear() === viewYear && t.getMonth() === viewMonth
        const out = []
        for (let i = 0; i < total; i++) {
            const d = i - first + 1
            out.push({
                day: (d >= 1 && d <= days) ? d : 0,
                today: isCurrent && d === t.getDate(),
                weekend: i % 7 === 0 || i % 7 === 6
            })
        }
        return out
    }

    function ago(ts) {
        const s = Math.max(0, (clk.date.getTime() - ts) / 1000)
        if (s < 60) return "now"
        const m = Math.floor(s / 60)
        if (m < 60) return m + "m"
        const h = Math.floor(m / 60)
        if (h < 24) return h + "h"
        return Math.floor(h / 24) + "d"
    }

    onVisibleChanged: {
        Panels.calendarOpen = visible
        if (visible) {
            contentItem.opacity = 1
            viewYear = clk.date.getFullYear()
            viewMonth = clk.date.getMonth()
            keys.forceActiveFocus()
        }
    }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: root.requestClose()
        Keys.onLeftPressed: root.shiftMonth(-1)
        Keys.onRightPressed: root.shiftMonth(1)
    }

    // ── Click-outside backdrop ─────────────────────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: root.requestClose()

        // ── Card ───────────────────────────────────────────────
        Rectangle {
            id: card
            readonly property bool hasHistory: nlist.count > 0
            readonly property bool sideBySide: hasHistory && parent.width >= 804
            readonly property int calendarWidth: Math.min(400, parent.width - 24)
            readonly property int extraHeight: hasHistory && !sideBySide
                ? history.implicitHeight + 2 * root.inset : 0

            // Keep the dates below the clock until the right edge runs out of room.
            x: Math.min((parent.width - calendarWidth) / 2, parent.width - width - 12)
            y: Config.barHeight + Config.barOuterMargin + 8
            width: sideBySide ? 780 : calendarWidth
            height: Math.min(col.implicitHeight + 2 * root.inset + extraHeight, parent.height - y - 12)
            radius: Config.squareRadius
            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)
            border.width: 1
            border.color: Config.glassBorder

            MouseArea { anchors.fill: parent }   // swallow clicks

            ColumnLayout {
                id: col
                x: root.inset
                y: root.inset
                width: card.calendarWidth - 2 * root.inset
                spacing: 18

                // ── Month header ───────────────────────────────
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: Qt.locale().monthName(root.viewMonth, Locale.LongFormat) + " " + root.viewYear
                        color: Colors.fg
                        font.pixelSize: Config.fontSize
                        font.weight: Font.Medium
                    }

                    Repeater {
                        model: [{ glyph: "\u2039", step: -1 }, { glyph: "\u203A", step: 1 }]

                        Text {
                            required property var modelData
                            Layout.preferredWidth: 28
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.glyph
                            color: arrow.containsMouse ? Colors.accent : Colors.dim
                            font.pixelSize: Config.fontSize + 4
                            Behavior on color { ColorAnimation { duration: 100 } }

                            MouseArea {
                                id: arrow
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.shiftMonth(modelData.step)
                            }
                        }
                    }
                }

                // ── Weekday labels ─────────────────────────────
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
                            font.pixelSize: Config.tinyFontSize
                        }
                    }
                }

                // ── Day grid ───────────────────────────────────
                Grid {
                    columns: 7
                    Layout.fillWidth: true

                    Repeater {
                        model: root.cells

                        Rectangle {
                            required property var modelData
                            width: root.cellWidth
                            height: root.height < 600 ? 32 : 40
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
                                font.pixelSize: Config.smallFontSize
                                font.weight: parent.modelData.today ? Font.Medium : Font.Normal
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: card.hasHistory
                x: card.sideBySide ? card.calendarWidth : root.inset
                y: card.sideBySide ? root.inset : col.y + col.height + root.inset
                width: card.sideBySide ? 1 : col.width
                height: card.sideBySide ? col.height : 1
                color: Config.glassBorder
            }

            ColumnLayout {
                id: history
                visible: card.hasHistory
                x: card.sideBySide ? card.calendarWidth + root.inset : root.inset
                y: card.sideBySide ? root.inset : col.y + col.height + 2 * root.inset
                width: card.width - x - root.inset
                height: Math.max(0, card.height - y - root.inset)
                spacing: 18

                RowLayout {
                    Layout.preferredHeight: 24
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        text: "Notifications"
                        color: Colors.fg
                        font.pixelSize: Config.fontSize
                        font.weight: Font.Medium
                    }

                    Text {
                        text: "Clear"
                        color: clearArea.containsMouse ? Colors.accent : Colors.dim
                        font.pixelSize: Config.tinyFontSize

                        MouseArea {
                            id: clearArea
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            onClicked: root.notifs.clearHistory()
                        }
                    }
                }

                // ── Notification history ───────────────────────
                ListView {
                    id: nlist
                    Layout.fillWidth: true
                    readonly property int rowHeight: 44
                    Layout.fillHeight: true
                    Layout.preferredHeight: Math.max(0, Math.min(count, 4) * (rowHeight + spacing) - spacing)
                    clip: true
                    spacing: 16
                    interactive: contentHeight > height
                    model: root.notifs.history

                    delegate: Item {
                        id: item
                        required property var modelData
                        readonly property bool critical: modelData.urgency === NotificationUrgency.Critical

                        width: ListView.view.width
                        height: nlist.rowHeight

                        RowLayout {
                            anchors.fill: parent
                            spacing: 14

                            NotifIcon {
                                Layout.alignment: Qt.AlignTop
                                Layout.topMargin: 4
                                iconSize: 18
                                appIcon: item.modelData.appIcon
                                appName: item.modelData.appName
                                urgency: item.modelData.urgency
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    Layout.fillWidth: true
                                    text: item.modelData.summary || item.modelData.appName
                                    elide: Text.ElideRight
                                    color: item.critical ? Colors.urgent : Colors.fg
                                    font.pixelSize: Config.smallFontSize
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    textFormat: Text.PlainText
                                    text: item.modelData.body.replace(/\s*\n\s*/g, " ")
                                    elide: Text.ElideRight
                                    color: Colors.dim
                                    font.pixelSize: Config.tinyFontSize
                                }
                            }

                            Text {
                                text: root.ago(item.modelData.ts)
                                color: Colors.dim
                                font.pixelSize: Config.tinyFontSize
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.notifs.removeHistory(item.modelData.notifId)
                        }
                    }
                }
            }
        }
    }
}
