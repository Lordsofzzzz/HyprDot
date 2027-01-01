export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function parseSnapshot(text) {
    if (!text || typeof text !== "string") return null
    try {
        const parsed = JSON.parse(text)
        return parsed && typeof parsed === "object" ? parsed : null
    } catch (_) {
        return null
    }
}

export function percent(used, total) {
    return total > 0 ? Math.max(0, Math.min(100, 100 * used / total)) : NaN
}

export function rateOfChange(value, last, seconds) {
    if (!Number.isFinite(value) || !Number.isFinite(last)) return NaN
    const change = value - last
    return change >= 0 && seconds > 0 ? change / seconds : NaN
}

export function appendWindowSample(history, entry, windowSeconds = 30, predicate = null) {
    const kept = []
    const list = toArray(history)
    for (let i = 0; i < list.length; i++) {
        const p = list[i]
        if (entry.time - p.time <= windowSeconds && (!predicate || predicate(p))) {
            kept.push(p)
        }
    }
    kept.push(entry)
    return kept
}

export function formatUptime(timeSeconds) {
    if (!Number.isFinite(timeSeconds) || timeSeconds <= 0) return ""
    const minutes = Math.floor(timeSeconds / 60)
    return "Up " + Math.floor(minutes / 60) + "h " + (minutes % 60) + "m"
}

export function formatTemp(celsius) {
    return Number.isFinite(celsius) ? Math.round(celsius) + "°C" : ""
}

export function formatBytes(bytes) {
    if (!Number.isFinite(bytes)) return ""
    const gib = bytes / 1073741824
    return gib < 1 ? Math.round(gib * 1024) + " MiB" : gib.toFixed(1) + " GiB"
}

export function formatRate(bytesPerSec) {
    if (!Number.isFinite(bytesPerSec) || bytesPerSec < 0) return "—"
    if (bytesPerSec < 1024) return Math.round(bytesPerSec) + " B/s"
    return bytesPerSec < 1048576
        ? Math.round(bytesPerSec / 1024) + " KiB/s"
        : (bytesPerSec / 1048576).toFixed(1) + " MiB/s"
}

export function formatNumber(value, unit, digits = 0) {
    return Number.isFinite(value) ? value.toFixed(digits) + unit : ""
}

export function formatDuration(minutes) {
    if (!Number.isFinite(minutes) || minutes <= 0) return ""
    return (minutes >= 60 ? Math.floor(minutes / 60) + " h " : "") + (minutes % 60) + " min"
}

function numOrNaN(v) {
    return typeof v === "number" && Number.isFinite(v) ? v : NaN
}

export function buildCardsMap(rawCards) {
    const list = toArray(rawCards)
    const gpuIds = []
    const vendorGroups = {}
    for (let i = 0; i < list.length; i++) {
        const c = list[i]
        if (!c || !c.id) continue
        gpuIds.push(c.id)
        if (!vendorGroups[c.vendor]) vendorGroups[c.vendor] = []
        vendorGroups[c.vendor].push(c.id)
    }
    const cards = {}
    for (let i = 0; i < list.length; i++) {
        const c = list[i]
        if (!c || !c.id) continue
        const peers = vendorGroups[c.vendor] || [c.id]
        const label = peers.length > 1
            ? c.vendor + " " + (peers.indexOf(c.id) + 1)
            : c.vendor
        const state = c.state || "unknown"
        cards[c.id] = {
            id: c.id,
            vendor: c.vendor,
            state,
            sleeping: state === "suspended" || state === "suspending",
            awakeTime: typeof c.rc6Ms === "number" && c.rc6Ms >= 0,
            temperature: numOrNaN(c.tempC),
            label,
            model: c.model || "",
            busyPercent: numOrNaN(c.busyPercent),
            rc6Ms: numOrNaN(c.rc6Ms),
            clockMHz: numOrNaN(c.clockMHz),
            vramUsedBytes: numOrNaN(c.vramUsedBytes),
            vramTotalBytes: numOrNaN(c.vramTotalBytes),
            watts: numOrNaN(c.watts),
            memoryClockMHz: numOrNaN(c.memoryClockMHz),
        }
    }
    return { gpuIds, cards }
}

export function isValidSample(data) {
    return !!(
        data &&
        typeof data.timeSeconds === "number" &&
        Number.isFinite(data.timeSeconds) &&
        data.cpu &&
        typeof data.cpu.busyTicks === "number" &&
        Number.isFinite(data.cpu.busyTicks) &&
        typeof data.cpu.idleTicks === "number" &&
        Number.isFinite(data.cpu.idleTicks)
    )
}

export function ingestSnapshot(text, previous, history, windowSeconds = 30) {
    const data = parseSnapshot(text)
    if (!isValidSample(data)) return { valid: false }

    const { gpuIds, cards } = buildCardsMap(data.cards)
    const prevCards = previous ? buildCardsMap(previous.cards).cards : {}
    const ram = data.ram || {}
    const disk = data.disk || {}
    const net = data.net || {}
    const cpu = data.cpu || {}

    const s = {
        time: data.timeSeconds,
        temp: numOrNaN(cpu.tempC),
        ram: percent(ram.usedBytes, ram.totalBytes),
        memoryBytes: numOrNaN(ram.usedBytes),
        disk: percent(disk.usedBytes, disk.totalBytes),
        storageBytes: numOrNaN(disk.usedBytes),
    }

    const dt = previous && isValidSample(previous) ? s.time - previous.timeSeconds : 0
    for (let i = 0; i < gpuIds.length; i++) {
        const id = gpuIds[i]
        const card = cards[id]
        const prevCard = prevCards[id]
        let value = card.busyPercent
        if (card.awakeTime && prevCard && prevCard.awakeTime && dt > 0) {
            const idle = card.rc6Ms - prevCard.rc6Ms
            if (idle >= 0) {
                const elapsed = dt * 1000
                value = percent(elapsed - idle, elapsed)
            }
        }
        s[id] = value
    }

    if (dt > 0) {
        const busy = cpu.busyTicks - previous.cpu.busyTicks
        const idle = cpu.idleTicks - previous.cpu.idleTicks
        s.cpu = percent(busy, busy + idle)
        s.down = rateOfChange(net.rxBytes, previous.net ? previous.net.rxBytes : NaN, dt)
        s.up = rateOfChange(net.txBytes, previous.net ? previous.net.txBytes : NaN, dt)
        if (
            typeof disk.readBytes === "number" &&
            typeof disk.writeBytes === "number" &&
            previous.disk &&
            typeof previous.disk.readBytes === "number" &&
            typeof previous.disk.writeBytes === "number"
        ) {
            s.read = rateOfChange(disk.readBytes, previous.disk.readBytes, dt)
            s.write = rateOfChange(disk.writeBytes, previous.disk.writeBytes, dt)
        }
        if (
            Array.isArray(cpu.cores) &&
            previous.cpu &&
            Array.isArray(previous.cpu.cores) &&
            cpu.cores.length > 0 &&
            cpu.cores.length === previous.cpu.cores.length
        ) {
            const cores = []
            for (let i = 0; i < cpu.cores.length; i++) {
                const active = cpu.cores[i][0] - previous.cpu.cores[i][0]
                const inactive = cpu.cores[i][1] - previous.cpu.cores[i][1]
                cores.push(percent(active, active + inactive))
            }
            s.cores = cores
        }
    }

    const samples = appendWindowSample(history, s, windowSeconds)
    return { valid: true, snapshot: data, sample: s, samples, gpuIds, cards }
}

export function describeGpuOverview(card, value, hasTime) {
    if (!card) return { label: "GPU", detail: "" }
    const detail = card.sleeping
        ? "Inactive"
        : !hasTime
            ? ""
            : card.awakeTime
                ? "Awake time"
                : (formatTemp(card.temperature) || (Number.isFinite(value) ? "" : "Unavailable"))
    return { label: card.label, detail }
}

export function describeResourceHeading(metric, snapshot, cards, fallbackTitle) {
    if (!metric) return "System"
    if (metric === "cpu" && snapshot && snapshot.detail === "cpu" && snapshot.cpu && snapshot.cpu.model) {
        return snapshot.cpu.model
    }
    const card = cards && cards[metric]
    if (card && card.model) return card.model
    return fallbackTitle || "System"
}

export function describeResourceDetail(metric, snapshot, current, cards, samples) {
    const d = snapshot && snapshot.detail === metric ? snapshot : null
    const s = current || {}
    const list = toArray(samples)
    const usage = formatNumber(s[metric], "%")
    let rawRows = []

    const card = cards && cards[metric]
    if (card) {
        const hasVram = Number.isFinite(card.vramUsedBytes) && card.vramUsedBytes >= 0 &&
            Number.isFinite(card.vramTotalBytes) && card.vramTotalBytes > 0
        rawRows = [
            [card.awakeTime ? "Awake time" : "Utilization", usage],
            ["Temperature", formatTemp(card.temperature)],
            ["VRAM", d && hasVram ? formatBytes(card.vramUsedBytes) + " / " + formatBytes(card.vramTotalBytes) : ""],
            ["Power draw", d ? formatNumber(card.watts, " W", 1) : ""],
            ["GPU clock", d ? formatNumber(card.clockMHz, " MHz") : ""],
            ["Memory clock", d ? formatNumber(card.memoryClockMHz, " MHz") : ""],
            ["Power state", card.state],
        ]
    } else if (metric === "cpu") {
        const cpu = d && d.cpu ? d.cpu : {}
        rawRows = [
            ["Utilization", usage || "—"],
            ["Temperature", formatTemp(s.temp)],
            ["Average clock", formatNumber(numOrNaN(cpu.clockMHz), " MHz")],
            ["Threads", formatNumber(numOrNaN(cpu.threads), "")],
            ["Per core", s.cores ? s.cores.map(v => formatNumber(v, "%")).join("    ") : "—"],
        ]
    } else if (metric === "ram") {
        const ram = d && d.ram ? d.ram : {}
        const avail = Number.isFinite(ram.totalBytes) && Number.isFinite(ram.usedBytes)
            ? ram.totalBytes - ram.usedBytes
            : NaN
        rawRows = [
            ["Used", formatBytes(s.memoryBytes)],
            ["Available", formatBytes(avail)],
            ["Total", formatBytes(numOrNaN(ram.totalBytes))],
            ["Cached", formatBytes(numOrNaN(ram.cachedBytes))],
            ["Swap", ram.swapTotalBytes > 0 ? formatBytes(numOrNaN(ram.swapUsedBytes)) + " / " + formatBytes(ram.swapTotalBytes) : ""],
        ]
    } else if (metric === "disk") {
        const disk = d && d.disk ? d.disk : {}
        const hasIo = typeof disk.readBytes === "number" && typeof disk.writeBytes === "number"
        rawRows = [
            ["Filesystem", disk.fs || ""],
            ["Used", formatBytes(s.storageBytes)],
            ["Available", formatBytes(numOrNaN(disk.availBytes))],
            ["Total", formatBytes(numOrNaN(disk.totalBytes))],
            ["Read", hasIo ? formatRate(s.read) : ""],
            ["Write", hasIo ? formatRate(s.write) : ""],
        ]
    } else if (metric === "net") {
        const net = d && d.net ? d.net : {}
        const addrs = toArray(net.addresses)
        for (let i = 0; i < addrs.length; i++) {
            rawRows.push([addrs[i][0], addrs[i][1]])
        }
        rawRows.push(["Download", formatRate(s.down)])
        rawRows.push(["Upload", formatRate(s.up)])
        rawRows.push(["Received", formatBytes(numOrNaN(net.rxBytes))])
        rawRows.push(["Sent", formatBytes(numOrNaN(net.txBytes))])
    }

    const rows = []
    for (let i = 0; i < rawRows.length; i++) {
        if (rawRows[i][1]) rows.push(rawRows[i])
    }

    const sparklineMetric = metric === "net" ? "down" : metric
    let maxDown = 1
    if (metric === "net") {
        for (let i = 0; i < list.length; i++) {
            const v = list[i].down || 0
            if (v > maxDown) maxDown = v
        }
    }
    const sparklineMaximum = metric === "net" ? maxDown : 100
    const sparklineVisible = list.some(p => Number.isFinite(p[sparklineMetric]))

    return { rows, sparklineMetric, sparklineMaximum, sparklineVisible }
}

export function describeBatterySummary(info) {
    const b = info || {}
    const present = !!b.present
    const pct = Math.round((b.percentage ?? 0) * 100)
    const stateKind = b.stateKind || "other"
    const stateLabel = b.stateLabel || ""
    const charging = stateKind === "charging"
    const discharging = stateKind === "discharging"
    const full = stateKind === "full"
    const pendingCharge = stateKind === "pendingCharge"
    const watts = present && (charging || discharging) ? Math.abs(b.changeRate ?? 0) : 0
    const powerText = watts >= 0.05 ? watts.toFixed(1) + " W" : ""
    const critical = !charging && !full && pct < 15
    const accented = charging || full || pct < 30
    const symbol = charging
        ? "battery-charging"
        : full || pct >= 90
            ? "battery-full"
            : critical
                ? "battery-critical"
                : pct < 35
                    ? "battery-low"
                    : pct < 65
                        ? "battery-half"
                        : "battery-high"
    const barLabel = full ? "Full" : pct + "%"
    const overviewDetail = powerText
        ? (charging ? "+" : "−") + powerText
        : pendingCharge
            ? "On hold"
            : full
                ? "Full"
                : stateLabel
    return {
        present,
        percent: pct,
        charging,
        discharging,
        full,
        pendingCharge,
        watts,
        powerText,
        critical,
        accented,
        symbol,
        barLabel,
        overviewDetail,
        stateLabel,
    }
}

export function describeBatteryDetails(summary, extra) {
    const s = summary || {}
    const e = extra || {}
    const limit = e.limit > 0 ? e.limit : 0
    const cycles = e.cycles > 0 ? e.cycles : 0
    const seconds = s.charging ? (e.timeToFull || 0) : s.discharging ? (e.timeToEmpty || 0) : 0
    const minutes = Math.ceil(seconds / 60)

    const headerLabel = s.present ? s.percent + "%" : "Battery unavailable"
    const headerValue = !s.present
        ? ""
        : s.pendingCharge
            ? (limit > 0 && s.percent >= limit ? "At charge limit" : "Not charging")
            : s.stateLabel

    const rows = []
    if (minutes > 0) {
        rows.push([s.charging ? "Time until full" : "Time remaining", formatDuration(minutes)])
    }
    if (limit > 0 && limit < 100) {
        rows.push(["Charge limit", limit + "%"])
    }
    if (e.healthSupported) {
        rows.push(["Battery health", (e.healthPercentage ?? 0).toFixed(1) + "%"])
    }
    if (cycles > 0) {
        rows.push(["Charge cycles", String(cycles)])
    }
    if (s.powerText) {
        rows.push([s.charging ? "Charging power" : "Power draw", s.powerText])
    }

    return {
        present: !!s.present,
        percent: s.percent ?? 0,
        headerLabel,
        headerValue,
        urgent: !!s.discharging && (s.percent ?? 0) < 15,
        rows,
        showSparkline: !!s.powerText,
    }
}

export function appendBatteryPowerSample(samples, timeSeconds, charging, watts, windowSeconds = 30) {
    const next = appendWindowSample(
        samples,
        { time: timeSeconds, charging: !!charging, watts: Number.isFinite(watts) ? watts : 0 },
        windowSeconds,
        p => p.charging === !!charging
    )
    let peak = 1
    for (let i = 0; i < next.length; i++) {
        if (next[i].watts > peak) peak = next[i].watts
    }
    return { samples: next, maximum: peak * 1.1 }
}

const BATTERY_ALERT_LEVELS = [5, 10, 20]

export function initialBatteryAlertState() {
    return { initialized: false, lastLevel: 100 }
}

function lowestCrossedBatteryLevel(percent) {
    for (let i = 0; i < BATTERY_ALERT_LEVELS.length; i++) {
        if (percent <= BATTERY_ALERT_LEVELS[i]) return BATTERY_ALERT_LEVELS[i]
    }
    return 100
}

export function evaluateBatteryAlert(state, summary) {
    const cur = state || initialBatteryAlertState()
    const s = summary || {}

    if (!s.present) {
        return { state: cur, alert: null }
    }

    const percent = typeof s.percent === "number" ? s.percent : 0
    const discharging = !!s.discharging

    // First valid reading establishes baseline without spamming on shell reload.
    if (!cur.initialized) {
        const baseline = discharging ? lowestCrossedBatteryLevel(percent) : 100
        return {
            state: { initialized: true, lastLevel: baseline },
            alert: null,
        }
    }

    if (!discharging || percent > 22) {
        if (cur.lastLevel === 100) return { state: cur, alert: null }
        return {
            state: { initialized: true, lastLevel: 100 },
            alert: null,
        }
    }

    const crossed = lowestCrossedBatteryLevel(percent)
    if (crossed >= cur.lastLevel) {
        return { state: cur, alert: null }
    }

    let urgency = "normal"
    let title = "Low battery (" + percent + "%)"
    let body = "Plug in your charger soon."
    if (crossed <= 5) {
        urgency = "critical"
        title = "Battery almost empty (" + percent + "%)"
        body = "System may shut down at any moment."
    } else if (crossed <= 10) {
        urgency = "critical"
        title = "Battery critically low (" + percent + "%)"
        body = "Plug in your charger now to avoid losing work."
    }

    return {
        state: { initialized: true, lastLevel: crossed },
        alert: {
            level: crossed,
            urgency: urgency,
            summary: title,
            body: body,
        },
    }
}
