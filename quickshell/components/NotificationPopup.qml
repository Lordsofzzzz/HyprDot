import Quickshell
import Quickshell.Wayland
import QtQuick.Controls.impl
import QtQuick
import QtQuick.Layouts
import "../"
import "../services"

Scope {
    id: root

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: notifWindow
            required property var modelData
            screen: modelData

            // Toasts sit centered under the clock; hidden while Quick Settings is open.
            visible: Notifications.active.length > 0 && !OverlayController.suppressToasts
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
            implicitHeight: Notifications.active.length > 0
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
                            values: Notifications.active
                            objectProp: "notifId"
                        }

                        Rectangle {
                            id: notifCard
                            required property var modelData
                            readonly property bool critical: !!modelData.critical

                            width: notifColumn.width
                            height: content.implicitHeight + 32
                            radius: 14
                            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.denseGlassOpacity)

                            HoverHandler {
                                onHoveredChanged: if (notifCard.modelData) Notifications.setHovered(notifCard.modelData.notifId, hovered)
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.topMargin: content.y + header.height
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Notifications.dismiss(notifCard.modelData.notifId)
                            }

                            ColumnLayout {
                                id: content
                                x: 18
                                y: 16
                                width: parent.width - 2 * x
                                spacing: 6

                                readonly property bool hasCopy: !!(notifCard.modelData.summary || notifCard.modelData.body)
                                readonly property bool hasImage: !!notifCard.modelData.image

                                RowLayout {
                                    id: header
                                    Layout.fillWidth: true
                                    spacing: 8

                                    NotifIcon {
                                        appIcon: notifCard.modelData.appIcon
                                        appName: notifCard.modelData.appName
                                        critical: notifCard.critical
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
                                        Behavior on color { ColorAnimation { duration: 100 } }

                                        MouseArea {
                                            id: closeArea
                                            anchors.fill: parent
                                            anchors.margins: -8
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Notifications.dismiss(notifCard.modelData.notifId)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 14
                                    visible: content.hasCopy || content.hasImage

                                    ColumnLayout {
                                        id: copy
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 4
                                        visible: content.hasCopy

                                        Text {
                                            id: summary
                                            Layout.fillWidth: true
                                            visible: text !== ""
                                            text: notifCard.modelData.summary || ""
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
                                            Layout.fillWidth: true
                                            visible: text !== ""
                                            text: notifCard.modelData.body || ""
                                            textFormat: Text.PlainText
                                            color: Colors.dim
                                            font.family: "Inter"
                                            font.pixelSize: Config.tinyFontSize
                                            wrapMode: Text.Wrap
                                            maximumLineCount: 4
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Image {
                                        id: thumbnail
                                        visible: content.hasImage
                                        Layout.preferredWidth: 44
                                        Layout.preferredHeight: 44
                                        Layout.alignment: Qt.AlignTop
                                        source: notifCard.modelData.image || ""
                                        sourceSize: Qt.size(44, 44)
                                        fillMode: Image.PreserveAspectCrop
                                    }
                                }

                                Flow {
                                    Layout.fillWidth: true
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
                                            Behavior on color { ColorAnimation { duration: 100 } }

                                            MouseArea {
                                                id: actionArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Notifications.invokeAction(notifCard.modelData.notifId, parent.modelData.identifier)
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
