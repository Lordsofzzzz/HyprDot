import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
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
                    spacing: 8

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

                            width: 340
                            height: cardContent.childrenRect.height + 28
                            radius: Config.squareRadius
                            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)
                            border.width: 1
                            border.color: notifCard.critical ? Colors.urgent : Config.glassBorder

                            HoverHandler {
                                onHoveredChanged: notifCard.modelData.hovered = hovered
                            }

                            NumberAnimation on opacity {
                                running: notifCard.modelData.closingFade
                                to: 0
                                duration: 180
                                easing.type: Easing.OutCubic
                            }

                            Column {
                                id: cardContent
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    margins: 14
                                }
                                spacing: 6

                                // Header: icon tile · app name · close
                                RowLayout {
                                    id: headerRow
                                    width: parent.width
                                    spacing: 8

                                    Rectangle {
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: Config.squareRadius
                                        color: notifCard.critical
                                               ? Qt.rgba(Colors.urgent.r, Colors.urgent.g, Colors.urgent.b, 0.16)
                                               : Config.surface

                                        NotifIcon {
                                            anchors.centerIn: parent
                                            iconSize: 14
                                            appIcon: notifCard.modelData.appIcon
                                            appName: notifCard.modelData.appName
                                            urgency: notifCard.modelData.urgency
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        text: (notifCard.modelData.appName || "notification").toLowerCase()
                                        color: Colors.dim
                                        font.pixelSize: Config.tinyFontSize
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        Layout.alignment: Qt.AlignTop
                                        radius: Config.squareRadius
                                        color: closeArea.containsMouse
                                               ? Qt.rgba(Colors.urgent.r, Colors.urgent.g, Colors.urgent.b, 0.15)
                                               : "transparent"
                                        Behavior on color { ColorAnimation { duration: 100 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\uE4F6"
                                            color: closeArea.containsMouse ? Colors.urgent : Colors.dim
                                            font.pixelSize: 13
                                            font.family: "Phosphor-Fill"
                                            Behavior on color { ColorAnimation { duration: 100 } }
                                        }

                                        MouseArea {
                                            id: closeArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: notifCard.modelData.dismiss()
                                        }
                                    }
                                }

                                // Summary
                                Text {
                                    width: parent.width
                                    height: notifCard.modelData.summary !== "" ? implicitHeight : 0
                                    visible: notifCard.modelData.summary !== ""
                                    text: notifCard.modelData.summary
                                    color: notifCard.critical ? Colors.urgent : Colors.fg
                                    font.pixelSize: Config.smallFontSize
                                    font.weight: Font.Medium
                                    wrapMode: Text.Wrap
                                }

                                // Body
                                Text {
                                    width: parent.width
                                    height: notifCard.modelData.body !== "" ? implicitHeight : 0
                                    visible: notifCard.modelData.body !== ""
                                    text: notifCard.modelData.body
                                    color: Colors.dim
                                    font.pixelSize: Config.tinyFontSize
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 4
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }

                                // Thumbnail
                                Rectangle {
                                    width: 44
                                    height: notifCard.modelData.image !== "" ? 44 : 0
                                    visible: notifCard.modelData.image !== ""
                                    radius: Config.squareRadius
                                    color: Config.surface

                                    Image {
                                        anchors.fill: parent
                                        source: notifCard.modelData.image
                                        fillMode: Image.PreserveAspectCrop
                                        sourceSize.width: 44
                                        sourceSize.height: 44
                                    }
                                }

                                // Action buttons
                                RowLayout {
                                    width: parent.width
                                    spacing: 6
                                    visible: notifCard.modelData.actions.length > 0

                                    Repeater {
                                        model: notifCard.modelData.actions

                                        Rectangle {
                                            id: actionBtn
                                            required property var modelData
                                            required property int index

                                            Layout.preferredHeight: 26
                                            Layout.preferredWidth: actionLabel.implicitWidth + 24
                                            radius: Config.squareRadius

                                            color: actionArea.containsMouse
                                                   ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.26)
                                                   : (actionBtn.index === 0
                                                      ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                                                      : Config.surface)
                                            Behavior on color { ColorAnimation { duration: 100 } }

                                            Text {
                                                id: actionLabel
                                                anchors.centerIn: parent
                                                text: actionBtn.modelData.text || ""
                                                color: Colors.accent
                                                font.pixelSize: Config.tinyFontSize
                                            }

                                            MouseArea {
                                                id: actionArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: notifCard.modelData.invokeAction(actionBtn.modelData.identifier)
                                            }
                                        }
                                    }
                                }
                            }

                            // Click anywhere on the card body to dismiss
                            MouseArea {
                                anchors.fill: parent
                                anchors.topMargin: cardContent.anchors.margins + headerRow.implicitHeight
                                z: -1
                                onClicked: notifCard.modelData.dismiss()
                                cursorShape: Qt.PointingHandCursor
                            }
                        }
                    }
                }
            }
        }
    }
}
