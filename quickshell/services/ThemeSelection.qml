pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "themeSelection.mjs" as Logic

Singleton {
    id: root

    readonly property bool pickerOpen: OverlayController.activeId === "wallpaper"
    readonly property var pickerScreen: OverlayController.activeScreen

    function closePicker() {
        OverlayController.close("wallpaper")
    }

    readonly property string _home: Quickshell.env("HOME")
    readonly property string _cfgDir: Quickshell.env("XDG_CONFIG_HOME") || (_home + "/.config")
    readonly property string _script: _cfgDir + "/scripts/theme-apply"
    readonly property string themesDir: _cfgDir + "/themes"
    readonly property string wallDir: Quickshell.env("HYPRDOT_WALLPAPERS") || (_home + "/Pictures/Wallpapers")

    property var palettes: []
    property int selectedPaletteIndex: -1
    property string error: ""
    readonly property bool loadingPalettes: _palProc.running
    readonly property bool applying: _applyProc.running

    property bool _restorePending: false
    property var _savedWallpaper: null
    property bool _applyStandalone: false

    signal palettesLoaded(int selectedIndex)
    signal applyCompleted(string outcome)

    function beginSession() {
        _restorePending = true
        _savedWallpaper = null
        error = ""
        if (!_palProc.running) {
            _palProc.running = true
        }
    }

    function endSession() {
        _restorePending = false
        _savedWallpaper = null
    }

    function cancelWallpaperRestore() {
        _restorePending = false
    }

    function tryRestoreWallpaper(wallpaperPaths, folderReady) {
        const res = Logic.resolveWallpaperRestore(
            { restorePending: _restorePending, savedWallpaper: _savedWallpaper },
            wallpaperPaths,
            folderReady
        )
        _restorePending = res.restorePending
        return res
    }

    function handleLoadTimeout() {
        if (_palProc.running) _palProc.running = false
        error = "Check " + wallDir + " and " + themesDir + ", then reopen the picker."
    }

    function apply(wallpaperPath, paletteName, standalone) {
        if (applying || !wallpaperPath || !paletteName) return
        error = ""
        _applyStandalone = !!standalone
        _applyProc.command = Logic.buildApplyCommand(_script, wallpaperPath, paletteName, standalone)
        _applyProc.running = true
    }

    function formatStatus(folderReady, wallpaperCount, standalone) {
        return Logic.formatStatusText({
            applying,
            error,
            loading: (loadingPalettes && palettes.length === 0) || !folderReady,
            paletteCount: palettes.length,
            wallpaperCount,
            standalone,
            themesDir,
        })
    }

    function formatCounter(currentIndex, count, hovered, fileName) {
        return Logic.formatWallpaperCounter(currentIndex, count, hovered, fileName)
    }

    Process {
        id: _palProc
        command: ["bash", root._script, "palettes", "--json"]
        onExited: (code, status) => {
            if (code !== 0 || status !== 0) {
                root.error = "Could not load palettes from " + root.themesDir
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = Logic.parsePalettesPayload(text)
                if (!parsed.ok) {
                    root.error = "Could not load palettes from " + root.themesDir
                    return
                }
                root.palettes = parsed.palettes
                root.selectedPaletteIndex = parsed.selectedPaletteIndex
                root._savedWallpaper = parsed.savedWallpaper
                root.palettesLoaded(parsed.selectedPaletteIndex)
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.length > 0) print("[wallpaper] palettes:", text)
        }
    }

    Process {
        id: _applyProc
        stdout: StdioCollector { id: _applyStdout }
        stderr: StdioCollector { id: _applyStderr }
        onExited: (code, status) => {
            const res = Logic.resolveApplyOutcome(
                code,
                status,
                _applyStdout.text,
                _applyStderr.text,
                root._applyStandalone
            )
            if (res.outcome === "error" || res.outcome === "warning") {
                root.error = res.message
            }
            root.applyCompleted(res.outcome)
        }
    }

    GlobalShortcut {
        name: "wallpaper"
        description: "Toggle wallpaper/palette picker"
        onPressed: OverlayController.toggle("wallpaper", null)
    }
}
