export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function selectPlayer(players, chosenPlayer) {
    const list = toArray(players)
    if (chosenPlayer && list.includes(chosenPlayer)) return chosenPlayer
    const playing = list.find(p => p && p.isPlaying)
    return playing || list[0] || null
}

export function cyclePlayer(players, currentPlayer, delta) {
    const list = toArray(players)
    if (list.length <= 1) return currentPlayer || list[0] || null
    const idx = list.indexOf(currentPlayer)
    const step = delta > 0 ? -1 : 1
    return list[((idx < 0 ? 0 : idx) + step + list.length) % list.length]
}

export function formatTimestamp(seconds) {
    const safe = Number.isFinite(seconds) && seconds > 0 ? seconds : 0
    const minutes = Math.floor(safe / 60)
    const hours = Math.floor(minutes / 60)
    return (hours ? hours + ":" + String(minutes % 60).padStart(2, "0") : minutes)
        + ":" + String(Math.floor(safe % 60)).padStart(2, "0")
}

export function seekStepSeconds(duration, coarse = false, repeatCount = 0) {
    const safe = Number.isFinite(duration) && duration > 0 ? duration : 0
    let base = 5
    if (safe >= 7200) base = 30
    else if (safe >= 2700) base = 15
    else if (safe >= 600) base = 10
    const step = coarse ? (safe >= 2700 ? base * 4 : base * 3) : base
    if (repeatCount >= 18) return step * 4
    if (repeatCount >= 8) return step * 2
    return step
}

export function computeSeekState(player, lastSeek) {
    const sameTrack = !!player && !!lastSeek && lastSeek.player === player && lastSeek.track === player.uniqueId
    const canSeekNow = !!(player && player.canSeek && player.positionSupported)
    const duration = player && player.lengthSupported && player.length > 0
        ? player.length
        : (sameTrack ? lastSeek.duration : 0)
    const visible = duration > 0 && (sameTrack || canSeekNow)
    const position = player && typeof player.position === "number" ? player.position : 0
    return {
        visible,
        enabled: canSeekNow,
        duration,
        position,
        tooltip: formatTimestamp(position) + " / " + formatTimestamp(duration),
    }
}

export function commitSeek(player, value, seekState) {
    if (!player || !seekState || !seekState.visible || !seekState.enabled) {
        return { shouldSeek: false, lastSeek: null }
    }
    return {
        shouldSeek: true,
        position: value,
        lastSeek: { player, track: player.uniqueId, duration: seekState.duration },
    }
}

export function finishDrag(player, dragState, value, seekState) {
    if (player && dragState && dragState.player === player && dragState.track === player.uniqueId) {
        const result = commitSeek(player, value, seekState)
        return { action: "seek", shouldSeek: result.shouldSeek, position: result.position, lastSeek: result.lastSeek }
    }
    return { action: "refresh" }
}
