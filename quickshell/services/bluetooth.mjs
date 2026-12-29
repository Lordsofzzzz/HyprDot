export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function deviceKey(device) {
    return (device && (device.address || device.name)) || ""
}

export function deviceDisplayName(device) {
    return (device && (device.name || device.address)) || "device"
}

export function batterySuffix(device) {
    return device && device.connected && device.batteryAvailable
        ? " · " + Math.round(device.battery * 100) + "%"
        : ""
}

export function bluetoothSummary(adapterEnabled, adapterPresent, connectedDevice) {
    const available = !!adapterPresent
    const enabled = !!adapterEnabled
    const symbol = !enabled ? "bluetooth-off" : connectedDevice ? "bluetooth-connected" : "bluetooth"
    const detail = !enabled
        ? "Off"
        : connectedDevice
            ? (connectedDevice.name || connectedDevice.address || "") + batterySuffix(connectedDevice)
            : "On"
    return { available, enabled, symbol, detail }
}

export function emptyText(adapterEnabled, scanning, showNearby) {
    if (!adapterEnabled) return "Bluetooth is off"
    if (scanning) return "Searching…"
    return showNearby ? "No devices found" : "No paired devices"
}

export function isDeviceVisible(device, showNearby) {
    return !!(device && (device.paired || device.pairing || showNearby))
}

export function isDeviceAvailable(device) {
    if (!device) return false
    return !!device.pairing || (
        !device.blocked &&
        device.stateKind !== "connecting" &&
        device.stateKind !== "disconnecting"
    )
}

export function describeBluetoothDevice(device, pendingPairId = "") {
    const d = device || {}
    const isPending = !!(pendingPairId && deviceKey(d) === pendingPairId)
    const pairingNow = !!d.pairing || isPending
    const available = pairingNow || isDeviceAvailable(d)
    const manageable = available && !pairingNow && !!d.paired
    const status = d.blocked && !pairingNow
        ? "Blocked"
        : pairingNow
            ? "Cancel pairing"
            : !available
                ? "Updating…"
                : !d.paired
                    ? "Pair"
                    : d.connected
                        ? "Connected" + batterySuffix(d)
                        : "Paired"
    return {
        title: d.name || d.address || "",
        status,
        badge: "",
        selected: !!d.connected,
        available,
        manageable,
        manageLabel: "Manage device",
    }
}

export function decideBluetoothActivation(device, pendingPairId = "") {
    if (!device) return { action: "none" }
    if (pendingPairId && deviceKey(device) === pendingPairId) return { action: "cancelPair" }
    if (!isDeviceAvailable(device)) return { action: "none" }
    if (device.pairing) return { action: "cancelPair" }
    if (!device.paired) return { action: "pair" }
    return { action: "toggleConnect", nextConnected: !device.connected }
}

export function describeManagedBluetooth(device) {
    const d = device || {}
    return {
        title: d.name || d.address || "",
        subtitle: d.address || "",
        detailLine: "",
        secondaryActionLabel: d.trusted ? "Untrust" : "Trust",
        canForget: true,
    }
}

export function nextForgetState(confirmForget) {
    if (!confirmForget) return { confirmForget: true, shouldForget: false }
    return { confirmForget: false, shouldForget: true }
}

// ── Stateful pairing lifecycle machine ────────────────────────────────────────

function noEffects() {
    return {
        startPair: false,
        cancelPair: false,
        stopScan: false,
        closeManaged: false,
        startWatchdogMs: 0,
        startSettleMs: 0,
        stopTimers: false,
    }
}

function withEffects(state, overrides) {
    return { state, effects: Object.assign(noEffects(), overrides) }
}

export function createPairingState() {
    return {
        phase: "idle",
        deviceId: "",
        deviceLabel: "",
        error: "",
        unreadError: false,
        settleAttempts: 0,
    }
}

export function beginPairing(state, device, adapterEnabled) {
    const current = state || createPairingState()
    if (!adapterEnabled || !device) return withEffects(current, {})
    const hadActive = current.phase !== "idle"
    const next = {
        phase: "starting_agent",
        deviceId: deviceKey(device),
        deviceLabel: deviceDisplayName(device),
        error: "",
        unreadError: false,
        settleAttempts: 0,
    }
    return withEffects(next, {
        cancelPair: hadActive,
        stopScan: true,
        stopTimers: true,
        startWatchdogMs: 5000,
    })
}

export function handleAgentLine(state, line, pageOpen) {
    const current = state || createPairingState()
    const trimmed = typeof line === "string" ? line.trim() : ""
    if (!trimmed) return withEffects(current, {})

    if (trimmed === "ready" && current.phase === "starting_agent") {
        const next = Object.assign({}, current, { phase: "pairing", settleAttempts: 0 })
        return withEffects(next, { startPair: true, startWatchdogMs: 35000 })
    }

    if (trimmed.indexOf("error ") === 0 && current.phase !== "idle") {
        const msg = trimmed.slice(6).trim() || "Bluetooth pairing agent failed."
        return withEffects(
            Object.assign(createPairingState(), { error: msg, unreadError: !pageOpen }),
            { stopTimers: true }
        )
    }

    return withEffects(current, {})
}

export function handleAgentExited(state, exitCode, pageOpen) {
    const current = state || createPairingState()
    if (current.phase === "idle") return withEffects(current, {})
    const msg = current.error || "Bluetooth pairing agent stopped unexpectedly."
    return withEffects(
        Object.assign(createPairingState(), { error: msg, unreadError: !pageOpen }),
        { stopTimers: true }
    )
}

export function handlePairingDeviceUpdate(state, device, pageOpen) {
    const current = state || createPairingState()
    if (current.phase === "idle" || !device) return withEffects(current, {})
    if (device.paired) {
        return withEffects(createPairingState(), { stopTimers: true })
    }
    if (current.phase === "pairing" && !device.pairing) {
        const next = Object.assign({}, current, { phase: "settling", settleAttempts: 0 })
        return withEffects(next, { startSettleMs: 250 })
    }
    return withEffects(current, {})
}

export function handleSettleTick(state, device, pageOpen) {
    const current = state || createPairingState()
    if (current.phase !== "settling") return withEffects(current, {})
    if (!device || device.paired) {
        return withEffects(createPairingState(), { stopTimers: true })
    }
    if (device.pairing) {
        const next = Object.assign({}, current, { phase: "pairing", settleAttempts: 0 })
        return withEffects(next, {})
    }
    if (current.settleAttempts < 3) {
        const next = Object.assign({}, current, { settleAttempts: current.settleAttempts + 1 })
        return withEffects(next, { startSettleMs: 250 })
    }
    return withEffects(
        Object.assign(createPairingState(), {
            error: "Pairing failed. Put " + current.deviceLabel + " in pairing mode and try again.",
            unreadError: !pageOpen,
        }),
        { stopTimers: true }
    )
}

export function handleWatchdogTick(state, device, pageOpen) {
    const current = state || createPairingState()
    if (current.phase === "idle") return withEffects(current, {})
    if (current.phase === "starting_agent") {
        return withEffects(
            Object.assign(createPairingState(), {
                error: "Bluetooth pairing agent timed out.",
                unreadError: !pageOpen,
            }),
            { stopTimers: true }
        )
    }
    if (device && device.paired) {
        return withEffects(createPairingState(), { stopTimers: true })
    }
    return withEffects(
        Object.assign(createPairingState(), {
            error: "Pairing timed out. Put " + current.deviceLabel + " in pairing mode and try again.",
            unreadError: !pageOpen,
        }),
        { cancelPair: !!(device && device.pairing), stopTimers: true }
    )
}

export function cancelPairing(state) {
    return withEffects(createPairingState(), { cancelPair: true, stopTimers: true })
}

export function handleAdapterDisabled(state) {
    return withEffects(createPairingState(), { stopScan: true, closeManaged: true, stopTimers: true })
}

export function handlePageOpenChanged(state, pageOpen) {
    const current = state || createPairingState()
    if (!pageOpen) return current
    if (current.unreadError) {
        return Object.assign({}, current, { unreadError: false })
    }
    return Object.assign({}, current, { error: "" })
}

export function clearPairingError(state) {
    const current = state || createPairingState()
    return Object.assign({}, current, { error: "", unreadError: false })
}
