import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import "components"
import "services"
import "."

PanelWindow {
    id: bar
    required property var modelData
    readonly property int barH: Config.barHeight + Config.barOuterMargin
    readonly property bool wallpaperOpen: !!(wallpaperDrawerLoader.item && wallpaperDrawerLoader.item.openRequested)
    readonly property bool wallpaperGlassVisible: !!(wallpaperDrawerLoader.item && wallpaperDrawerLoader.item.glassVisible)

    anchors { top: true; left: true; right: true }
    implicitHeight: bar.screen?.height ?? 1080
    exclusiveZone: bar.barH
    color: "transparent"
    mask: Region {
        item: (drawer.openRequested || bar.wallpaperOpen) ? fullMask : barBg
    }
    WlrLayershell.namespace: "quickshell-bar"
    WlrLayershell.keyboardFocus: (drawer.openRequested || bar.wallpaperOpen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Item {
        id: fullMask
        anchors.fill: parent
    }

    // Keep the inhibitor on a persistent surface when Quick Settings closes.
    IdleInhibitor {
        window: bar
        enabled: IdleInhibit.active
    }

    QuickSettingsDrawer {
        id: drawer
        anchors.fill: parent
        focus: drawer.openRequested
        screen: bar.screen
        barH: bar.barH
    }

    Loader {
        id: wallpaperDrawerLoader
        anchors.fill: parent
        focus: bar.wallpaperOpen
        source: Qt.resolvedUrl("components/WallpaperDrawer.qml")
        onLoaded: {
            item.screen = Qt.binding(() => bar.screen)
            item.barH = Qt.binding(() => bar.barH)
        }
    }

    Rectangle {
        id: barBg
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: Config.barOuterMargin
            leftMargin: Config.barOuterMargin
            rightMargin: Config.barOuterMargin
        }
        height: Config.barHeight
        radius: Config.barRadius
        color: (drawer.glassVisible || bar.wallpaperGlassVisible)
            ? "transparent"
            : Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, Config.barOpacity)

        RowLayout {
            id: leftSection
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                leftMargin: Config.barInnerMargin
            }
            spacing: Config.looseSpacing

            Workspaces { id: workspaces; screen: bar.screen; Layout.alignment: Qt.AlignVCenter }
            WindowTitle {
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: Math.max(0, Math.min(300, clock.x - leftSection.x - workspaces.width - 2 * leftSection.spacing))
            }
        }

        ClockWidget {
            id: clock
            screen: bar.screen
            anchors.centerIn: parent
        }

        RowLayout {
            id: rightSection
            anchors {
                right: parent.right
                top: parent.top
                bottom: parent.bottom
                rightMargin: Config.barInnerMargin
            }
            spacing: Config.looseSpacing

            RowLayout {
                id: tray
                visible: trayItems.count > 0
                spacing: 10
                Layout.alignment: Qt.AlignVCenter
                Repeater {
                    id: trayItems
                    model: SystemTray.items
                    delegate: Image {
                        required property SystemTrayItem modelData
                        Layout.alignment: Qt.AlignVCenter
                        source: modelData.icon
                        sourceSize.width: 14; sourceSize.height: 14
                        width: 14; height: 14
                        smooth: true

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: function(event) {
                                if (event.button === Qt.RightButton && modelData.hasMenu) {
                                    var pos = mapToItem(barBg, event.x, event.y)
                                    modelData.display(bar, pos.x + barBg.x, pos.y + barBg.y)
                                } else if (event.button !== Qt.RightButton)
                                    modelData.activate()
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: tray.visible
                Layout.alignment: Qt.AlignVCenter
                width: 1
                height: 14
                color: Config.glassBorder
            }

            RowLayout {
                spacing: Config.looseSpacing
                TapHandler {
                    onTapped: point => QuickSettings.toggle(bar.screen,
                        battery.visible && point.position.x >= battery.x ? "Battery" : "")
                }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: QuickSettings.toggle(bar.screen, "System")
                }
                BarIcon {
                    visible: IdleInhibit.active
                    symbol: "coffee-filled"
                    color: Colors.accent
                    Layout.alignment: Qt.AlignVCenter
                }
                BluetoothWidget { Layout.alignment: Qt.AlignVCenter }
                NetworkWidget { Layout.alignment: Qt.AlignVCenter }

                AudioWidget { Layout.alignment: Qt.AlignVCenter }
                MicMuteWidget { Layout.alignment: Qt.AlignVCenter }

                BatteryWidget { id: battery; Layout.alignment: Qt.AlignVCenter }
            }
        }
    }
}
