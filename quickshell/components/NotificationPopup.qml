import Quickshell
import Quickshell.Wayland
import QtQuick.Controls.impl
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import "../"
import "../services"

Scope {
    id: root

    required property NotificationService notifications

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: notifWindow
            required property var modelData
            screen: modelData

            // Toasts sit centered under the clock, like the calendar panel.
            // While that panel is open they hide: new items show in its list.
            visible: root.notifications.active.length > 0 && !Panels.calendarOpen
            focusable: false
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "quickshell-notifications"
            exclusionMode: ExclusionMode.Ignore

            anchors { top: true }

            margins {
                top: Config.barHeight + Config.barOuterMargin + 8
            }

            readonly property int maxH: notifWindow.screen.height - margins.top - 16

            implicitWidth: 340
            implicitHeight: root.notifications.active.length > 0
                ? Math.min(notifColumn.implicitHeight, maxH)
                : 0

            Item {
                anchors.fill: parent
                clip: true

                Column {
                    id: notifColumn
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    spacing: Config.spacing

                    Repeater {
                        model: ScriptModel {
                            values: root.notifications.active
                            objectProp: "notifId"
                        }

                        Rectangle {
                            id: notifCard
                            required property var modelData
                            readonly property bool critical:
                                modelData.urgency === NotificationUrgency.Critical

                            width: notifColumn.width
                            height: content.implicitHeight + 32
                            radius: Config.squareRadius
                            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)
                            border.color: Config.glassBorder

                            HoverHandler {
                                onHoveredChanged: notifCard.modelData.hovered = hovered
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.topMargin: content.y + header.height
                                cursorShape: Qt.PointingHandCursor
                                onClicked: notifCard.modelData.finish()
                            }

                            Column {
                                id: content
                                x: 18
                                y: 16
                                width: parent.width - 2 * x
                                spacing: 6

                                RowLayout {
                                    id: header
                                    width: parent.width
                                    spacing: 8

                                    NotifIcon {
                                        appIcon: notifCard.modelData.appIcon
                                        appName: notifCard.modelData.appName
                                        urgency: notifCard.modelData.urgency
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: notifCard.modelData.appName || "Notification"
                                        textFormat: Text.PlainText
                                        color: notifCard.critical ? Colors.urgent : Colors.dim
                                        font.family: "Inter"
                                        font.pixelSize: Config.tinyFontSize
                                        elide: Text.ElideRight
                                    }

                                    IconImage {
                                        source: "../icons/close.svg"
                                        sourceSize: Qt.size(14, 14)
                                        color: closeArea.containsMouse ? Colors.fg : Colors.dim

                                        MouseArea {
                                            id: closeArea
                                            anchors.fill: parent
                                            anchors.margins: -8
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: notifCard.modelData.finish()
                                        }
                                    }
                                }

                                RowLayout {
                                    width: parent.width
                                    spacing: 14
                                    visible: copy.visible || thumbnail.visible

                                    Column {
                                        id: copy
                                        Layout.fillWidth: true
                                        spacing: 4
                                        visible: !!(summary.text || body.text)

                                        Text {
                                            id: summary
                                            width: parent.width
                                            visible: !!text
                                            text: notifCard.modelData.summary
                                            textFormat: Text.PlainText
                                            color: Colors.fg
                                            font.family: "Inter"
                                            font.pixelSize: Config.smallFontSize
                                            font.weight: Font.Medium
                                            wrapMode: Text.Wrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            id: body
                                            width: parent.width
                                            visible: !!text
                                            text: notifCard.modelData.body
                                            textFormat: Text.PlainText
                                            color: Colors.fg
                                            font.family: "Inter"
                                            font.pixelSize: Config.tinyFontSize
                                            wrapMode: Text.Wrap
                                            maximumLineCount: 4
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Image {
                                        id: thumbnail
                                        visible: !!notifCard.modelData.image
                                        Layout.preferredWidth: 44
                                        Layout.preferredHeight: 44
                                        Layout.alignment: Qt.AlignTop
                                        source: notifCard.modelData.image
                                        sourceSize: Qt.size(44, 44)
                                        fillMode: Image.PreserveAspectCrop
                                    }
                                }

                                Flow {
                                    width: parent.width
                                    visible: actions.count > 0
                                    spacing: 4

                                    Repeater {
                                        id: actions
                                        model: notifCard.modelData.actions

                                        Text {
                                            required property var modelData
                                            text: modelData.text || ""
                                            textFormat: Text.PlainText
                                            font.family: "Inter"
                                            font.pixelSize: Config.tinyFontSize
                                            color: actionArea.containsMouse ? Colors.fg : Colors.accent
                                            rightPadding: 12
                                            width: Math.min(implicitWidth, content.width)
                                            height: 26
                                            verticalAlignment: Text.AlignVCenter
                                            elide: Text.ElideRight

                                            MouseArea {
                                                id: actionArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: notifCard.modelData.invokeAction(parent.modelData.identifier)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
