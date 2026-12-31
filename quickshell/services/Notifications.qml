pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications as QsNotifications
import "../"
import "notifications.mjs" as Logic

Singleton {
    id: root

    TimedToggle {
        id: _quiet
    }

    readonly property TimedToggle quietTimer: _quiet
    property var _state: Logic.initialState()
    property var _handles: ({})

    property alias doNotDisturb: _quiet.active
    readonly property alias quietDuration: _quiet.duration
    readonly property alias quietStatus: _quiet.status
    readonly property var active: _state.active
    readonly property var history: _state.history

    function toggleDoNotDisturb() {
        _quiet.active = !_quiet.active
    }

    function enableQuietFor(minutes) {
        _quiet.enableFor(minutes)
    }

    function clearHistory() {
        _state = Logic.clearHistoryState(_state)
    }

    function removeHistory(id) {
        _state = Logic.removeHistoryItem(_state, id)
    }

    function dismiss(id) {
        _finalizeHandle(id, false)
    }

    function dismissAll() {
        const res = Logic.dismissAllActive(_state)
        _state = res.state
        for (let i = 0; i < res.dismissedIds.length; i++) {
            _finalizeHandle(res.dismissedIds[i], false)
        }
    }

    function setHovered(id, hovered) {
        const res = Logic.setNotificationHovered(_state, id, hovered)
        if (!res.found) return
        _state = res.state
        const handle = _handles[id]
        if (handle) {
            handle.timeoutMs = res.timeoutMs
            handle.timerActive = res.shouldRunTimer
        }
    }

    function invokeAction(id, identifier) {
        const handle = _handles[id]
        if (handle && handle.notification) {
            const actions = Logic.toArray(handle.notification.actions)
            const action = actions.find(item => item.identifier === identifier)
            if (action) action.invoke()
        }
        _finalizeHandle(id, false)
    }

    function formatRelativeTime(ts, nowMs) {
        return Logic.formatRelativeTime(ts, nowMs)
    }

    function _rawNotification(notification) {
        return {
            id: notification.id,
            summary: notification.summary,
            body: notification.body,
            appName: notification.appName,
            appIcon: notification.appIcon,
            image: notification.image,
            critical: notification.urgency === QsNotifications.NotificationUrgency.Critical,
            transient: !!notification.transient,
            expireTimeout: notification.expireTimeout,
            actions: Logic.toArray(notification.actions),
        }
    }

    function _ingest(notification) {
        const raw = _rawNotification(notification)
        if (Logic.isEmptyNotification(raw)) return
        notification.tracked = true
        _syncNotification(notification)
    }

    function _syncNotification(notification) {
        if (!notification) return
        const res = Logic.upsertNotification(_state, _rawNotification(notification), {
            doNotDisturb: root.doNotDisturb,
            maxActive: Config.maxNotifications,
            maxHistory: 30,
            defaultTimeoutMs: 5000,
            nowMs: Date.now(),
        })
        if (res.ignored) return
        _state = res.state
        const id = res.entry.notifId

        if (res.suppressedIds.length > 0) {
            const existing = _handles[id]
            if (existing) _finalizeHandle(id, false)
            else notification.dismiss()
            return
        }

        let handle = _handles[id]
        if (!handle) {
            handle = _handleFactory.createObject(root, { notifId: id, notification })
            _handles[id] = handle
        } else {
            handle.notification = notification
        }
        handle.timeoutMs = res.entry.timeoutMs
        handle.timerActive = res.timerAction !== "stop"
        if (res.timerAction === "restart") handle.restartTimer()

        for (let i = 0; i < res.evictedIds.length; i++) {
            _finalizeHandle(res.evictedIds[i], false)
        }
    }

    function _finalizeHandle(id, expired) {
        const removed = Logic.removeActive(_state, id)
        _state = removed.state

        const handle = _handles[id]
        if (!handle) return
        delete _handles[id]
        const live = handle.notification
        handle.notification = null
        handle.timerActive = false
        if (live) {
            if (expired) live.expire()
            else live.dismiss()
        }
        handle.destroy()
    }

    IpcHandler {
        target: "notifications"
        function dismiss_all(): void { root.dismissAll() }
        function clear_history(): void { root.clearHistory() }
        function dnd_toggle(): void { root.toggleDoNotDisturb() }
        function dnd_status(): string { return root.doNotDisturb ? "on" : "off" }
    }

    QsNotifications.NotificationServer {
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        keepOnReload: false

        onNotification: notification => root._ingest(notification)
    }

    Component {
        id: _handleFactory

        QtObject {
            id: handle
            required property int notifId
            property var notification: null
            property bool timerActive: false
            property int timeoutMs: 5000

            function restartTimer() {
                if (expiry.running) expiry.restart()
            }

            readonly property Connections changes: Connections {
                target: handle.notification
                function onSummaryChanged() { Qt.callLater(() => root._syncNotification(handle.notification)) }
                function onBodyChanged() { Qt.callLater(() => root._syncNotification(handle.notification)) }
                function onAppIconChanged() { Qt.callLater(() => root._syncNotification(handle.notification)) }
                function onAppNameChanged() { Qt.callLater(() => root._syncNotification(handle.notification)) }
                function onImageChanged() { Qt.callLater(() => root._syncNotification(handle.notification)) }
                function onUrgencyChanged() { Qt.callLater(() => root._syncNotification(handle.notification)) }
                function onActionsChanged() { Qt.callLater(() => root._syncNotification(handle.notification)) }
                function onTransientChanged() { Qt.callLater(() => root._syncNotification(handle.notification)) }
                function onClosed() {
                    handle.notification = null
                    root._finalizeHandle(handle.notifId, false)
                }
            }

            readonly property Timer expiry: Timer {
                running: handle.timerActive
                interval: handle.timeoutMs
                onTriggered: root._finalizeHandle(handle.notifId, true)
            }
        }
    }
}
