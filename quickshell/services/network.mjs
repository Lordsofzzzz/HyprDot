export function toArray(list) {
    const out = []
    if (!list || typeof list.length !== "number") return out
    for (let i = 0; i < list.length; i++) out.push(list[i])
    return out
}

export function isPersonalSecurity(securityKind) {
    return securityKind === "wpa" || securityKind === "wpa2" || securityKind === "sae"
}

export function isOpenSecurity(securityKind) {
    return securityKind === "open" || securityKind === "owe"
}

export function barSymbol(devices, wifiEnabled) {
    const list = toArray(devices)
    const active = list.find(d => d && d.connected)
    if (active) return active.type === "wifi" ? "wifi" : "ethernet"
    if (wifiEnabled && list.some(d => d && d.type === "wifi")) return "wifi-disconnected"
    return "wifi-off"
}

export function wifiSummary(wifiDevice, connectedNetwork, wifiEnabled) {
    const available = !!wifiDevice
    const enabled = !!wifiEnabled
    const symbol = !enabled ? "wifi-off" : wifiDevice && wifiDevice.connected ? "wifi" : "wifi-disconnected"
    const detail = !enabled
        ? "Off"
        : wifiDevice && wifiDevice.connected
            ? (connectedNetwork && connectedNetwork.name ? connectedNetwork.name : "Connected")
            : "Not connected"
    return { available, enabled, symbol, detail }
}

export function emptyText(wifiEnabled) {
    return wifiEnabled ? "No networks in range" : "Wi-Fi is off"
}

export function describeNetwork(net) {
    const n = net || {}
    const open = isOpenSecurity(n.securityKind)
    const personal = isPersonalSecurity(n.securityKind)
    const supported = !!n.connected || !!n.known || open || personal
    const available = supported && !n.stateChanging
    const manageable = available && !!n.known
    const status = !supported
        ? "Setup required"
        : n.stateChanging
            ? "Connecting…"
            : n.connected
                ? "Connected"
                : n.known
                    ? "Saved"
                    : open
                        ? "Open"
                        : "Secured"
    const badge = Math.round((n.signalStrength ?? 0) * 100) + "%"
    return {
        title: n.name || "",
        status,
        badge,
        selected: !!n.connected,
        available,
        manageable,
        manageLabel: "Manage network",
    }
}

export function describeManagedNetwork(net, securityLabel, ipv4Raw) {
    const n = net || {}
    const addr = (ipv4Raw || "").trim().split("/")[0]
    const ipv4 = "IPv4  " + (addr || "—")
    const subtitle = (securityLabel || "") + " · " + Math.round((n.signalStrength ?? 0) * 100) + "%"
    return {
        title: n.name || "",
        subtitle,
        detailLine: n.connected ? ipv4 : "",
        canForget: !n.stateChanging,
    }
}

export function decideNetworkActivation(net) {
    if (!describeNetwork(net).available) return { action: "none" }
    if (net.connected) return { action: "disconnect" }
    if (!net.known && isPersonalSecurity(net.securityKind)) return { action: "prompt" }
    return { action: "connect" }
}

export function resolveConnectionFailure(reasonKind, networkIsPersonal) {
    if (reasonKind === "lost") {
        return { error: "Network out of range", reprompt: false }
    }
    if (networkIsPersonal) {
        return { error: "Connection failed. Check the password and try again.", reprompt: true }
    }
    return { error: "Could not connect. Check the network settings.", reprompt: false }
}

export function nextForgetState(confirmForget) {
    if (!confirmForget) return { confirmForget: true, shouldForget: false }
    return { confirmForget: false, shouldForget: true }
}
