// ── Clipboard history service ──────────────────────────────────────
// Deep service wrapping cliphist + wl-clipboard when available, with an
// automatic zero-dependency fallback to Quickshell.clipboardText.
// Zero idle polling: refreshes on demand when the overlay opens.

import QtQuick
import Quickshell
import Quickshell.Io
import "clipboard.mjs" as Logic

Scope {
    id: root

    property var _entries: []
    readonly property var entries: _entries
    property bool _hasCliphist: false
    readonly property bool hasCliphist: _hasCliphist
    readonly property string backend: _hasCliphist ? "cliphist" : "native"
    property bool _loading: false
    readonly property bool loading: _loading

    property var _thumbnails: ({})
    property var _thumbQueue: []
    property bool _decodingThumb: false
    property string _activeThumbId: ""
    property string _activeThumbPath: ""

    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/hyprdot/clipboard"

    signal thumbnailsUpdated()

    function filter(query) {
        return Logic.filterEntries(_entries, query)
    }

    function thumbnailUrl(entry) {
        if (!entry || !entry.isImage) return ""
        const path = _thumbnails[entry.id]
        return path ? ("file://" + path) : ""
    }

    function ensureThumbnail(entry) {
        if (!_hasCliphist || !entry || !entry.isImage || !entry.id) return
        if (_thumbnails[entry.id]) return
        for (let i = 0; i < _thumbQueue.length; i++) {
            if (_thumbQueue[i].id === entry.id) return
        }
        if (_activeThumbId === entry.id) return
        _thumbQueue.push({ id: entry.id, format: entry.imageFormat || "png" })
        _drainThumbQueue()
    }

    function _drainThumbQueue() {
        if (_decodingThumb || _thumbQueue.length === 0) return
        const next = _thumbQueue.shift()
        const fname = Logic.thumbnailFilename(next.id, next.format)
        if (!fname) {
            _drainThumbQueue()
            return
        }
        _decodingThumb = true
        _activeThumbId = next.id
        _activeThumbPath = root.cacheDir + "/" + fname
        thumbProc.exec([
            "sh", "-c",
            "umask 077 && mkdir -p \"$1\" && chmod 700 \"$1\" && { [ -s \"$2\" ] || cliphist decode \"$3\" > \"$2\"; }",
            "sh", root.cacheDir, _activeThumbPath, next.id
        ])
    }

    function refresh() {
        if (_hasCliphist) {
            if (listProc.running) return
            _loading = true
            listProc.exec(["cliphist", "list"])
        } else {
            _captureNative()
        }
    }

    function _captureNative() {
        const text = Quickshell.clipboardText
        if (text) _entries = Logic.recordNativeEntry(_entries, text, 50)
    }

    function copy(entry) {
        if (!entry) return
        if (_hasCliphist && entry.id) {
            copyProc.exec([
                "sh", "-c",
                "cliphist decode \"$1\" | wl-copy",
                "sh", String(entry.id)
            ])
        } else if (entry.text) {
            Quickshell.clipboardText = entry.text
            _entries = Logic.recordNativeEntry(_entries, entry.text, 50)
        }
    }

    function remove(entry) {
        if (!entry) return
        _entries = Logic.removeEntry(_entries, entry.id)

        let thumbPath = ""
        if (entry.isImage && entry.id) {
            const fname = Logic.thumbnailFilename(entry.id, entry.imageFormat || "png")
            thumbPath = _thumbnails[entry.id] || (fname ? (root.cacheDir + "/" + fname) : "")
            if (_thumbnails[entry.id]) {
                const updated = ({})
                const keys = Object.keys(_thumbnails)
                for (let i = 0; i < keys.length; i++) {
                    if (keys[i] !== String(entry.id)) updated[keys[i]] = _thumbnails[keys[i]]
                }
                _thumbnails = updated
            }
        }

        if (_hasCliphist && entry.rawLine) {
            deleteProc.exec([
                "sh", "-c",
                "printf '%s\\n' \"$1\" | cliphist delete; [ -n \"$2\" ] && rm -f -- \"$2\"",
                "sh", entry.rawLine, thumbPath
            ])
        }
    }

    function clear() {
        _entries = []
        _thumbnails = ({})
        _thumbQueue = []
        if (_hasCliphist) {
            wipeProc.exec([
                "sh", "-c",
                "cliphist wipe && rm -rf \"$1\"",
                "sh", root.cacheDir
            ])
        }
    }

    // Track in-session copies automatically when running in native fallback mode.
    Connections {
        target: Quickshell
        enabled: !root._hasCliphist
        function onClipboardTextChanged() {
            root._captureNative()
        }
    }

    Process {
        id: probeProc
        command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 && command -v wl-copy >/dev/null 2>&1"]
        onExited: code => {
            root._hasCliphist = (code === 0)
            root.refresh()
        }
    }

    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                root._entries = Logic.parseCliphistList(this.text, 100)
                root._loading = false
            }
        }
        onExited: code => {
            if (code !== 0) root._loading = false
        }
    }

    Process {
        id: copyProc
    }

    Process {
        id: deleteProc
    }

    Process {
        id: wipeProc
    }

    Process {
        id: thumbProc
        onExited: code => {
            if (code === 0 && root._activeThumbId && root._activeThumbPath) {
                const updated = ({})
                const keys = Object.keys(root._thumbnails)
                for (let i = 0; i < keys.length; i++) updated[keys[i]] = root._thumbnails[keys[i]]
                updated[root._activeThumbId] = root._activeThumbPath
                root._thumbnails = updated
                root.thumbnailsUpdated()
            }
            root._decodingThumb = false
            root._activeThumbId = ""
            root._activeThumbPath = ""
            Qt.callLater(root._drainThumbQueue)
        }
    }

    Component.onCompleted: probeProc.running = true
}
