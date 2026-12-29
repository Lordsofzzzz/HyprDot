export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function volumeIcon(percent, muted, headphones = false) {
    if (muted) return "volume-off"
    if (headphones) return "headphones"
    if (percent < 34) return "volume-low"
    return percent < 67 ? "volume" : "volume-high"
}

export function micIcon(muted) {
    return muted ? "mic-off" : "mic"
}

export function isHeadphonesSink(sinkName) {
    return !!(sinkName && sinkName.startsWith("bluez"))
}

export function toPercent(volume) {
    return Math.round((volume ?? 0) * 100)
}

export function toVolume(percent) {
    return Math.max(0, percent) / 100
}

export function formatOutputOsd(volume, muted, headphones) {
    const percent = toPercent(volume)
    return {
        icon: volumeIcon(percent, muted, headphones),
        label: muted ? "mute" : percent + "%",
        progress: muted ? 0 : (volume ?? 0),
    }
}

export function formatMicOsd(muted) {
    return {
        icon: micIcon(muted),
        label: muted ? "mic off" : "mic on",
        progress: muted ? 0 : 1,
    }
}

export function normalizedPeak(enabled, peak) {
    if (!enabled || !peak || peak <= 0) return 0
    return Math.min(1, Math.sqrt(peak))
}

export function describeAudioDevice(device, isCurrent) {
    const d = device || {}
    return {
        title: d.description || d.nickname || d.name || "",
        status: isCurrent ? "Default" : "",
        badge: "",
        selected: !!isCurrent,
        available: true,
        manageable: false,
        manageLabel: "",
    }
}

export function describeAudioStream(stream) {
    const s = stream || {}
    const percent = toPercent(s.volume)
    const muted = !!s.muted
    return {
        title: s.appName || s.description || s.name || "",
        percent,
        muted,
        icon: volumeIcon(percent, muted, false),
    }
}

export function computeStereoState(channels, volumes, leftChannel, rightChannel) {
    const ch = toArray(channels)
    const vol = toArray(volumes)
    const left = ch.indexOf(leftChannel)
    const right = ch.indexOf(rightChannel)
    const stereo = ch.length === 2 && vol.length === 2 && left >= 0 && right >= 0
    const peak = stereo ? Math.max(vol[left], vol[right]) : 0
    const balance = peak > 0 ? Math.round(100 * (vol[right] - vol[left]) / peak) : 0
    return { stereo, left, right, peak, balance, canAdjust: stereo && peak > 0 }
}

export function computeBalancedVolumes(stereoState, value) {
    if (!stereoState || !stereoState.canAdjust) return null
    const levels = []
    levels[stereoState.left] = stereoState.peak * (1 - Math.max(0, value) / 100)
    levels[stereoState.right] = stereoState.peak * (1 + Math.min(0, value) / 100)
    return levels
}
