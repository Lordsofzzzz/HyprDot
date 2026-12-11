import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import "../"
import "../services"

Scope {
    id: root

    property list<var> notifications: []
    property bool doNotDisturb: false
    readonly property int count: notifications.length

    // History shown in the calendar panel (survives toast expiry)
    property list<var> history: []
    property int _hid: 0

    function clearHistory(): void {
        root.history = [];
    }

    function removeHistory(hid): void {
        root.history = root.history.filter(function(h) { return h.hid !== hid; });
    }

    function _remove(notifData): void {
        root.notifications = root.notifications.filter(function(n) {
            return n !== notifData;
        });
    }

    function dismissAll(): void {
        const toRemove = [...root.notifications];
        root.notifications = [];
        for (const n of toRemove) {
            if (!n.closed) {
                n.closed = true;
                if (n.notification) try { n.notification.dismiss(); } catch(e) {}
                n.destroy();
            }
        }
    }

    IpcHandler {
        target: "notifications"

        function dismiss_all(): void {
            root.dismissAll();
        }

        function clear_history(): void {
            root.clearHistory();
        }

        function dnd_toggle(): void {
            root.doNotDisturb = !root.doNotDisturb;
        }

        function dnd_status(): string {
            return root.doNotDisturb ? "on" : "off";
        }
    }

    NotificationServer {
        id: server
        actionsSupported:    true
        bodySupported:       true
        bodyMarkupSupported: true
        imageSupported:      true
        keepOnReload:        false

        onNotification: function(notification) {
            if (root.doNotDisturb) return;
            if (!notification.appName && !notification.summary
                && !notification.body && !notification.image) return;

            notification.tracked = true;

            root._hid += 1;
            root.history = [{
                hid: root._hid,
                summary: notification.summary || "",
                body: notification.body || "",
                appName: notification.appName || "",
                appIcon: notification.appIcon || "",
                urgency: notification.urgency,
                ts: Date.now()
            }, ...root.history].slice(0, 30);

            const idStr = notification.id || -1;
            if (idStr !== -1) {
                const existing = root.notifications.find(function(n) {
                    return n.notifId === idStr;
                });
                if (existing && !existing.closed) {
                    existing.closed = true;
                    root.notifications = root.notifications.filter(function(n) {
                        return n !== existing;
                    });
                    existing.destroy();
                }
            }

            var data = notifDataComp.createObject(root, {
                notification: notification,
                serviceRoot: root
            });

            root.notifications = [data, ...root.notifications];

            if (root.notifications.length > Config.maxNotifications) {
                root.notifications[root.notifications.length - 1].dismiss();
            }
        }
    }

    Component {
        id: notifDataComp
        QtObject {
            id: notifData

            property Notification notification: null
            property var serviceRoot: null
            property bool closed: false
            property int notifId: -1
            property string summary: ""
            property string body: ""
            property string appIcon: ""
            property string appName: ""
            property string image: ""
            property var    actions: []
            property int    urgency: NotificationUrgency.Normal
            property real   expireTimeout: 5.0
            property bool   hovered: false

            readonly property Connections _conn: Connections {
                target: notifData.notification
                function onClosed(): void {
                    if (notifData.closed) return;
                    notifData.closed = true;
                    notifData.closingFade = true;
                    notifData.exitCleanupTimer.start();
                }
                function onSummaryChanged(): void { if (notifData.notification) notifData.summary = notifData.notification.summary || ""; }
                function onBodyChanged(): void {
                    if (notifData.notification) {
                        notifData.body = notifData.notification.body || "";
                    }
                }
                function onAppIconChanged(): void { if (notifData.notification) notifData.appIcon = notifData.notification.appIcon || ""; }
                function onAppNameChanged(): void { if (notifData.notification) notifData.appName = notifData.notification.appName || ""; }
                function onImageChanged(): void { if (notifData.notification) notifData.image = notifData.notification.image || ""; }
                function onUrgencyChanged(): void { if (notifData.notification) notifData.urgency = notifData.notification.urgency; }
                function onExpireTimeoutChanged(): void { if (notifData.notification) notifData.expireTimeout = notifData.notification.expireTimeout > 0 ? notifData.notification.expireTimeout : 5.0; }
                function onActionsChanged(): void {
                    if (!notifData.notification) return;
                    notifData.actions = notifData.notification.actions.map(function(a) {
                        return { identifier: a.identifier, text: a.text };
                    });
                }
            }

            readonly property Timer _timer: Timer {
                running: !notifData.closed && !notifData.hovered
                         && notifData.urgency !== NotificationUrgency.Critical
                interval: (notifData.expireTimeout > 0 ? notifData.expireTimeout : 5.0) * 1000
                onTriggered: {
                    notifData.expired = true;
                    notifData.dismiss();
                }
            }

            property bool closingFade: false
            property bool expired: false

            readonly property Timer exitCleanupTimer: Timer {
                interval: 200
                onTriggered: {
                    if (notifData.serviceRoot) notifData.serviceRoot._remove(notifData);
                    if (notifData.notification) {
                        try {
                            if (notifData.expired) notifData.notification.expire();
                            else notifData.notification.dismiss();
                        } catch(e) {}
                    }
                    notifData.destroy();
                }
            }

            Component.onCompleted: {
                if (!notification) return;
                notifId       = notification.id || -1;
                summary       = notification.summary   || "";
                body          = notification.body      || "";
                appIcon       = notification.appIcon   || "";
                appName       = notification.appName   || "";
                image         = notification.image     || "";
                urgency       = notification.urgency;
                expireTimeout = notification.expireTimeout > 0 ? notification.expireTimeout : 5.0;
                actions       = notification.actions.map(function(a) {
                    return { identifier: a.identifier, text: a.text };
                });
            }

            function dismiss(): void {
                if (closed) return;
                closed = true;
                closingFade = true;
                exitCleanupTimer.start();
            }

            function invokeAction(identifier): void {
                if (!identifier || closed) return;
                closed = true;
                if (serviceRoot) serviceRoot._remove(notifData);
                if (notification) {
                    const action = notification.actions.find(function(a) {
                        return a.identifier === identifier;
                    });
                    if (action) try { action.invoke(); } catch(e) {}
                }
                destroy();
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: notifWindow
            required property var modelData
            screen: modelData

            // Toasts sit centered under the clock, like the calendar panel.
            // While that panel is open they hide: new items show in its list.
            visible: root.notifications.length > 0 && !Panels.calendarOpen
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
            implicitHeight: root.notifications.length > 0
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
                            values: root.notifications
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
