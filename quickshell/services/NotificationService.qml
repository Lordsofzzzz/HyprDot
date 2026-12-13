import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../"

Scope {
    id: root

    property bool doNotDisturb: false
    property list<var> active: []
    property list<var> history: []

    function clearHistory() {
        history = []
    }

    function removeHistory(id) {
        history = history.filter(item => item.notifId !== id)
    }

    function remember(notification) {
        const others = history.filter(item => item.notifId !== notification.id)
        if (notification.transient) {
            history = others
            return
        }
        // Copy values because Quickshell releases the notification on close.
        history = [{
            notifId: notification.id,
            summary: notification.summary,
            body: notification.body,
            appName: notification.appName,
            appIcon: notification.appIcon,
            urgency: notification.urgency,
            ts: Date.now()
        }, ...others].slice(0, 30)
    }

    function dismissAll() {
        for (const entry of [...active]) entry.finish()
    }

    IpcHandler {
        target: "notifications"
        function dismiss_all(): void { root.dismissAll() }
        function clear_history(): void { root.clearHistory() }
        function dnd_toggle(): void { root.doNotDisturb = !root.doNotDisturb }
        function dnd_status(): string { return root.doNotDisturb ? "on" : "off" }
    }

    NotificationServer {
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        keepOnReload: false

        onNotification: notification => {
            if (!notification.appName && !notification.summary && !notification.body && !notification.image)
                return

            notification.tracked = true
            const existing = root.active.find(entry => entry.notifId === notification.id)
            if (existing) {
                existing.notification = notification
                existing.refresh()
                return
            }

            const entry = entryFactory.createObject(root, { notification })
            entry.refresh()
            if (entry.finished) return
            root.active = [entry, ...root.active]
            if (root.active.length > Config.maxNotifications)
                root.active[root.active.length - 1].finish()
        }
    }

    Component {
        id: entryFactory

        QtObject {
            id: entry

            required property Notification notification
            property int notifId
            property string summary
            property string body
            property string appName
            property string appIcon
            property string image
            property int urgency
            property var actions: []
            property bool hovered: false
            property bool closingFade: false
            property bool expired: false
            property bool finished: false

            function refresh() {
                if (finished || closingFade || !notification) return
                notifId = notification.id
                summary = notification.summary
                body = notification.body
                appName = notification.appName
                appIcon = notification.appIcon
                image = notification.image
                urgency = notification.urgency
                actions = notification.actions.map(action => ({
                    identifier: action.identifier, text: action.text
                }))
                root.remember(notification)
                if (root.doNotDisturb) {
                    finish()
                    return
                }
                if (expiry.running) expiry.restart()
            }

            // Replacement notifications can update several properties together.
            readonly property Connections changes: Connections {
                target: entry.notification
                function onSummaryChanged() { Qt.callLater(entry.refresh) }
                function onBodyChanged() { Qt.callLater(entry.refresh) }
                function onAppIconChanged() { Qt.callLater(entry.refresh) }
                function onAppNameChanged() { Qt.callLater(entry.refresh) }
                function onImageChanged() { Qt.callLater(entry.refresh) }
                function onUrgencyChanged() { Qt.callLater(entry.refresh) }
                function onActionsChanged() { Qt.callLater(entry.refresh) }
                function onTransientChanged() { Qt.callLater(entry.refresh) }
                function onClosed() {
                    entry.notification = null
                    entry.dismiss()
                }
            }

            readonly property Timer expiry: Timer {
                running: !entry.closingFade && !entry.hovered
                         && entry.urgency !== NotificationUrgency.Critical
                         && entry.notification?.expireTimeout !== 0
                interval: entry.notification && entry.notification.expireTimeout > 0
                          ? entry.notification.expireTimeout : 5000
                onTriggered: {
                    entry.expired = true
                    entry.dismiss()
                }
            }

            readonly property Timer fade: Timer {
                interval: 200
                onTriggered: entry.finish()
            }

            function dismiss() {
                if (closingFade || finished) return
                closingFade = true
                fade.start()
            }

            function finish() {
                if (finished) return
                finished = true
                root.active = root.active.filter(item => item !== entry)
                if (notification) {
                    if (expired) notification.expire()
                    else notification.dismiss()
                }
                destroy()
            }

            function invokeAction(identifier) {
                if (closingFade || finished || !notification) return
                const action = notification.actions.find(item => item.identifier === identifier)
                if (action) action.invoke()
                finish()
            }
        }
    }
}
