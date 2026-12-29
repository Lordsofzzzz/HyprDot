import test from "node:test"
import assert from "node:assert/strict"
import {
    toArray,
    barSymbol,
    wifiSummary,
    emptyText,
    describeNetwork,
    describeManagedNetwork,
    decideNetworkActivation,
    resolveConnectionFailure,
    nextForgetState,
} from "../quickshell/services/network.mjs"

test("toArray copies array-like list proxies", () => {
    const proxy = { 0: "a", 1: "b", length: 2 }
    assert.deepEqual(toArray(proxy), ["a", "b"])
    assert.deepEqual(toArray(null), [])
})

test("barSymbol prioritizes connected ethernet over wifi off", () => {
    const devices = [
        { type: "wifi", connected: false },
        { type: "other", connected: true },
    ]
    assert.equal(barSymbol(devices, false), "ethernet")
})

test("barSymbol reflects wifi connected, disconnected, off, and missing hardware", () => {
    assert.equal(barSymbol([{ type: "wifi", connected: true }], true), "wifi")
    assert.equal(barSymbol([{ type: "wifi", connected: false }], true), "wifi-disconnected")
    assert.equal(barSymbol([{ type: "wifi", connected: false }], false), "wifi-off")
    assert.equal(barSymbol([{ type: "other", connected: false }], true), "wifi-off")
    assert.equal(barSymbol([], true), "wifi-off")
})

test("wifiSummary covers off, connected with and without SSID, and disconnected", () => {
    assert.deepEqual(wifiSummary({ connected: false }, null, false), {
        available: true,
        enabled: false,
        symbol: "wifi-off",
        detail: "Off",
    })
    assert.deepEqual(wifiSummary({ connected: true }, { name: "Home" }, true), {
        available: true,
        enabled: true,
        symbol: "wifi",
        detail: "Home",
    })
    assert.deepEqual(wifiSummary({ connected: true }, { name: "" }, true), {
        available: true,
        enabled: true,
        symbol: "wifi",
        detail: "Connected",
    })
    assert.deepEqual(wifiSummary({ connected: false }, null, true), {
        available: true,
        enabled: true,
        symbol: "wifi-disconnected",
        detail: "Not connected",
    })
    assert.equal(wifiSummary(null, null, false).available, false)
})

test("emptyText reflects wifi enabled state", () => {
    assert.equal(emptyText(true), "No networks in range")
    assert.equal(emptyText(false), "Wi-Fi is off")
})

test("describeNetwork handles open, owe, personal, saved, connected, connecting, and unsupported", () => {
    const open = describeNetwork({ name: "Cafe", securityKind: "open", signalStrength: 0.72 })
    assert.equal(open.status, "Open")
    assert.equal(open.badge, "72%")
    assert.equal(open.available, true)
    assert.equal(open.manageable, false)

    const owe = describeNetwork({ name: "Guest", securityKind: "owe", signalStrength: 0.5 })
    assert.equal(owe.status, "Open")

    const wpa = describeNetwork({ name: "Home", securityKind: "wpa2", signalStrength: 0.854 })
    assert.equal(wpa.status, "Secured")
    assert.equal(wpa.badge, "85%")
    assert.equal(wpa.available, true)
    assert.equal(wpa.manageable, false)

    const saved = describeNetwork({ name: "Home", securityKind: "sae", known: true, signalStrength: 0.9 })
    assert.equal(saved.status, "Saved")
    assert.equal(saved.manageable, true)

    const connected = describeNetwork({ name: "Home", securityKind: "wpa", known: true, connected: true, signalStrength: 1 })
    assert.equal(connected.status, "Connected")
    assert.equal(connected.selected, true)
    assert.equal(connected.manageable, true)

    const connecting = describeNetwork({ name: "Home", securityKind: "wpa2", known: true, stateChanging: true, signalStrength: 0.6 })
    assert.equal(connecting.status, "Connecting…")
    assert.equal(connecting.available, false)
    assert.equal(connecting.manageable, false)

    const enterprise = describeNetwork({ name: "Corp", securityKind: "other", signalStrength: 0.8 })
    assert.equal(enterprise.status, "Setup required")
    assert.equal(enterprise.available, false)
    assert.equal(enterprise.manageable, false)

    const knownEnterprise = describeNetwork({ name: "Corp", securityKind: "other", known: true, signalStrength: 0.8 })
    assert.equal(knownEnterprise.status, "Saved")
    assert.equal(knownEnterprise.available, true)
    assert.equal(knownEnterprise.manageable, true)
})

test("decideNetworkActivation routes disconnect, prompt, connect, and no-op", () => {
    assert.deepEqual(
        decideNetworkActivation({ connected: true, known: true, securityKind: "wpa2" }),
        { action: "disconnect" }
    )
    assert.deepEqual(
        decideNetworkActivation({ connected: false, known: false, securityKind: "sae" }),
        { action: "prompt" }
    )
    assert.deepEqual(
        decideNetworkActivation({ connected: false, known: true, securityKind: "wpa2" }),
        { action: "connect" }
    )
    assert.deepEqual(
        decideNetworkActivation({ connected: false, known: false, securityKind: "open" }),
        { action: "connect" }
    )
    assert.deepEqual(
        decideNetworkActivation({ connected: false, known: false, securityKind: "other" }),
        { action: "none" }
    )
    assert.deepEqual(
        decideNetworkActivation({ connected: false, known: true, securityKind: "wpa2", stateChanging: true }),
        { action: "none" }
    )
})

test("resolveConnectionFailure maps lost, personal, and non-personal errors", () => {
    assert.deepEqual(resolveConnectionFailure("lost", true), {
        error: "Network out of range",
        reprompt: false,
    })
    assert.deepEqual(resolveConnectionFailure("other", true), {
        error: "Connection failed. Check the password and try again.",
        reprompt: true,
    })
    assert.deepEqual(resolveConnectionFailure("other", false), {
        error: "Could not connect. Check the network settings.",
        reprompt: false,
    })
})

test("describeManagedNetwork strips IPv4 CIDR, handles empty IP, hides when disconnected", () => {
    const connected = describeManagedNetwork(
        { name: "Home", connected: true, signalStrength: 0.77, stateChanging: false },
        "WPA2",
        "192.168.1.42/24\n"
    )
    assert.deepEqual(connected, {
        title: "Home",
        subtitle: "WPA2 · 77%",
        detailLine: "IPv4  192.168.1.42",
        canForget: true,
    })

    const emptyIp = describeManagedNetwork(
        { name: "Home", connected: true, signalStrength: 0.5, stateChanging: true },
        "WPA2",
        "   \n"
    )
    assert.equal(emptyIp.detailLine, "IPv4  —")
    assert.equal(emptyIp.canForget, false)

    const disconnected = describeManagedNetwork(
        { name: "Home", connected: false, signalStrength: 0.5, stateChanging: false },
        "WPA2",
        "192.168.1.42/24"
    )
    assert.equal(disconnected.detailLine, "")
})

test("nextForgetState implements two-step confirmation", () => {
    assert.deepEqual(nextForgetState(false), { confirmForget: true, shouldForget: false })
    assert.deepEqual(nextForgetState(true), { confirmForget: false, shouldForget: true })
})
