import test from "node:test"
import assert from "node:assert/strict"
import { spawn } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import {
    batterySuffix,
    bluetoothSummary,
    emptyText,
    isDeviceVisible,
    isDeviceAvailable,
    describeBluetoothDevice,
    decideBluetoothActivation,
    describeManagedBluetooth,
    nextForgetState,
    createPairingState,
    beginPairing,
    handleAgentLine,
    handleAgentExited,
    handlePairingDeviceUpdate,
    handleSettleTick,
    handleWatchdogTick,
    cancelPairing,
    handleAdapterDisabled,
    handlePageOpenChanged,
    clearPairingError,
} from "../quickshell/services/bluetooth.mjs"

const REPO_ROOT = path.resolve(import.meta.dirname, "..")
const AGENT_SCRIPT = path.join(REPO_ROOT, "scripts/bluetooth-agent")

function makeTempDir(prefix) {
    return fs.mkdtempSync(path.join(os.tmpdir(), prefix))
}

function runAgentStub(stubBody, envOverrides = {}) {
    const tmp = makeTempDir("hyprdot-bt-agent-")
    const stub = path.join(tmp, "fake-bluetoothctl")
    fs.writeFileSync(stub, `#!/usr/bin/env bash\n${stubBody}\n`, "utf8")
    fs.chmodSync(stub, 0o755)
    const child = spawn("bash", [AGENT_SCRIPT], {
        env: { ...process.env, BLUETOOTH_AGENT_BIN: stub, ...envOverrides },
        stdio: ["pipe", "pipe", "pipe"],
    })
    return {
        tmp,
        child,
        cleanup() {
            fs.rmSync(tmp, { recursive: true, force: true })
        },
    }
}

test("batterySuffix formats connected device battery only when available", () => {
    assert.equal(batterySuffix({ connected: true, batteryAvailable: true, battery: 0.846 }), " · 85%")
    assert.equal(batterySuffix({ connected: false, batteryAvailable: true, battery: 0.85 }), "")
    assert.equal(batterySuffix({ connected: true, batteryAvailable: false, battery: 0.85 }), "")
    assert.equal(batterySuffix(null), "")
})

test("bluetoothSummary covers off, idle, and connected with or without battery", () => {
    assert.deepEqual(bluetoothSummary(false, true, null), {
        available: true,
        enabled: false,
        symbol: "bluetooth-off",
        detail: "Off",
    })
    assert.deepEqual(bluetoothSummary(true, true, null), {
        available: true,
        enabled: true,
        symbol: "bluetooth",
        detail: "On",
    })
    assert.deepEqual(
        bluetoothSummary(true, true, { name: "Headphones", connected: true, batteryAvailable: true, battery: 0.6 }),
        {
            available: true,
            enabled: true,
            symbol: "bluetooth-connected",
            detail: "Headphones · 60%",
        }
    )
    assert.deepEqual(
        bluetoothSummary(true, true, { name: "Mouse", connected: true, batteryAvailable: false }),
        {
            available: true,
            enabled: true,
            symbol: "bluetooth-connected",
            detail: "Mouse",
        }
    )
    assert.equal(bluetoothSummary(false, false, null).available, false)
})

test("emptyText handles off, scanning, nearby, and paired-only modes", () => {
    assert.equal(emptyText(false, false, false), "Bluetooth is off")
    assert.equal(emptyText(true, true, true), "Searching…")
    assert.equal(emptyText(true, false, true), "No devices found")
    assert.equal(emptyText(true, false, false), "No paired devices")
})

test("isDeviceVisible shows paired, pairing, or nearby when enabled", () => {
    assert.equal(isDeviceVisible({ paired: true }, false), true)
    assert.equal(isDeviceVisible({ pairing: true }, false), true)
    assert.equal(isDeviceVisible({ paired: false, pairing: false }, false), false)
    assert.equal(isDeviceVisible({ paired: false, pairing: false }, true), true)
})

test("isDeviceAvailable allows pairing even if blocked/connecting, rejects blocked and busy otherwise", () => {
    assert.equal(isDeviceAvailable({ pairing: true, blocked: true, stateKind: "connecting" }), true)
    assert.equal(isDeviceAvailable({ blocked: true, stateKind: "other" }), false)
    assert.equal(isDeviceAvailable({ blocked: false, stateKind: "connecting" }), false)
    assert.equal(isDeviceAvailable({ blocked: false, stateKind: "disconnecting" }), false)
    assert.equal(isDeviceAvailable({ blocked: false, stateKind: "other" }), true)
})

test("describeBluetoothDevice produces all six status labels, pending pair state, and manageable flag", () => {
    const blocked = describeBluetoothDevice({ name: "Speaker", blocked: true, paired: true, stateKind: "other" })
    assert.equal(blocked.status, "Blocked")
    assert.equal(blocked.available, false)
    assert.equal(blocked.manageable, false)

    const pairing = describeBluetoothDevice({ name: "Pad", pairing: true, stateKind: "connecting" })
    assert.equal(pairing.status, "Cancel pairing")
    assert.equal(pairing.available, true)
    assert.equal(pairing.manageable, false)

    const pending = describeBluetoothDevice({ name: "Pad", address: "11:22", paired: false, pairing: false, stateKind: "other" }, "11:22")
    assert.equal(pending.status, "Cancel pairing")
    assert.equal(pending.available, true)

    const updating = describeBluetoothDevice({ name: "Buds", paired: true, stateKind: "connecting" })
    assert.equal(updating.status, "Updating…")
    assert.equal(updating.available, false)
    assert.equal(updating.manageable, false)

    const unpaired = describeBluetoothDevice({ address: "AA:BB:CC", paired: false, stateKind: "other" })
    assert.equal(unpaired.title, "AA:BB:CC")
    assert.equal(unpaired.status, "Pair")
    assert.equal(unpaired.manageable, false)

    const connected = describeBluetoothDevice({
        name: "Buds",
        paired: true,
        connected: true,
        batteryAvailable: true,
        battery: 0.42,
        stateKind: "other",
    })
    assert.equal(connected.status, "Connected · 42%")
    assert.equal(connected.selected, true)
    assert.equal(connected.manageable, true)

    const paired = describeBluetoothDevice({ name: "Keyboard", paired: true, connected: false, stateKind: "other" })
    assert.equal(paired.status, "Paired")
    assert.equal(paired.selected, false)
    assert.equal(paired.manageable, true)
})

test("decideBluetoothActivation chooses cancelPair (including pending), pair, toggleConnect, or none", () => {
    assert.deepEqual(decideBluetoothActivation({ blocked: true, stateKind: "other" }), { action: "none" })
    assert.deepEqual(decideBluetoothActivation({ address: "AA:BB", paired: false, pairing: false, stateKind: "other" }, "AA:BB"), { action: "cancelPair" })
    assert.deepEqual(decideBluetoothActivation({ pairing: true, stateKind: "other" }), { action: "cancelPair" })
    assert.deepEqual(decideBluetoothActivation({ paired: false, stateKind: "other" }), { action: "pair" })
    assert.deepEqual(
        decideBluetoothActivation({ paired: true, connected: false, stateKind: "other" }),
        { action: "toggleConnect", nextConnected: true }
    )
    assert.deepEqual(
        decideBluetoothActivation({ paired: true, connected: true, stateKind: "other" }),
        { action: "toggleConnect", nextConnected: false }
    )
})

test("describeManagedBluetooth exposes trust label and address subtitle", () => {
    assert.deepEqual(
        describeManagedBluetooth({ name: "Buds", address: "11:22:33", trusted: false }),
        {
            title: "Buds",
            subtitle: "11:22:33",
            detailLine: "",
            secondaryActionLabel: "Trust",
            canForget: true,
        }
    )
    assert.equal(
        describeManagedBluetooth({ name: "Buds", address: "11:22:33", trusted: true }).secondaryActionLabel,
        "Untrust"
    )
})

test("nextForgetState implements two-step confirmation", () => {
    assert.deepEqual(nextForgetState(false), { confirmForget: true, shouldForget: false })
    assert.deepEqual(nextForgetState(true), { confirmForget: false, shouldForget: true })
})

test("pairing state machine happy path gates pair() on agent ready and completes even while pairing=true", () => {
    const dev = { name: "Buds", address: "AA:BB" }
    const start = beginPairing(createPairingState(), dev, true)
    assert.equal(start.state.phase, "starting_agent")
    assert.equal(start.effects.stopScan, true)
    assert.equal(start.effects.startPair, false)
    assert.equal(start.effects.startWatchdogMs, 5000)

    const ready = handleAgentLine(start.state, "ready", true)
    assert.equal(ready.state.phase, "pairing")
    assert.equal(ready.effects.startPair, true)
    assert.equal(ready.effects.startWatchdogMs, 35000)

    // BlueZ may emit paired=true while pairing is still true; must finish immediately without looping.
    const done = handlePairingDeviceUpdate(ready.state, { paired: true, pairing: true }, true)
    assert.equal(done.state.phase, "idle")
    assert.equal(done.state.error, "")
    assert.equal(done.effects.stopTimers, true)
})

test("pairing state machine handles bounded settle window and watchdog timeouts", () => {
    const dev = { name: "Keyboard", address: "11:22" }
    const ready = handleAgentLine(beginPairing(createPairingState(), dev, true).state, "ready", true)

    // Drop pairing=false before paired=true -> enters settling
    let cur = handlePairingDeviceUpdate(ready.state, { paired: false, pairing: false }, true)
    assert.equal(cur.state.phase, "settling")
    assert.equal(cur.effects.startSettleMs, 250)

    // Succeed if paired arrives during settle window
    const recovered = handleSettleTick(cur.state, { paired: true, pairing: false }, true)
    assert.equal(recovered.state.phase, "idle")
    assert.equal(recovered.state.error, "")

    // Otherwise fails cleanly after bounded retries (no infinite polling)
    for (let i = 0; i < 3; i++) {
        cur = handleSettleTick(cur.state, { paired: false, pairing: false }, true)
        assert.equal(cur.state.phase, "settling")
    }
    const failed = handleSettleTick(cur.state, { paired: false, pairing: false }, true)
    assert.equal(failed.state.phase, "idle")
    assert.match(failed.state.error, /Pairing failed.*Keyboard/)

    // Agent startup watchdog timeout
    const starting = beginPairing(createPairingState(), dev, true).state
    const startTimeout = handleWatchdogTick(starting, dev, true)
    assert.equal(startTimeout.state.phase, "idle")
    assert.match(startTimeout.state.error, /agent timed out/)

    // Active pairing watchdog timeout cancels in-flight BlueZ pairing
    const pairTimeout = handleWatchdogTick(ready.state, { pairing: true, paired: false }, true)
    assert.equal(pairTimeout.state.phase, "idle")
    assert.equal(pairTimeout.effects.cancelPair, true)
    assert.match(pairTimeout.state.error, /Pairing timed out/)
})

test("pairing state machine surfaces agent errors, preserves background failures across reopen, handles cancel and adapter off", () => {
    const dev = { name: "Mouse", address: "CC:DD" }
    const starting = beginPairing(createPairingState(), dev, true).state

    // Agent fails while page is closed -> unreadError retained across first reopen
    const agentErr = handleAgentLine(starting, "error Failed to register agent", false)
    assert.equal(agentErr.state.phase, "idle")
    assert.equal(agentErr.state.error, "Failed to register agent")
    assert.equal(agentErr.state.unreadError, true)

    const reopen1 = handlePageOpenChanged(agentErr.state, true)
    assert.equal(reopen1.error, "Failed to register agent")
    assert.equal(reopen1.unreadError, false)

    const reopen2 = handlePageOpenChanged(reopen1, true)
    assert.equal(reopen2.error, "")

    // Agent crash while pairing
    const crashed = handleAgentExited(starting, 1, true)
    assert.equal(crashed.state.phase, "idle")
    assert.match(crashed.state.error, /stopped unexpectedly/)

    // Concurrent pair cancels previous attempt
    const second = beginPairing(starting, { name: "Other", address: "EE:FF" }, true)
    assert.equal(second.effects.cancelPair, true)
    assert.equal(second.state.deviceId, "EE:FF")

    // Cancel clears state and stops timers
    const cancelled = cancelPairing(second.state)
    assert.equal(cancelled.state.phase, "idle")
    assert.equal(cancelled.effects.cancelPair, true)
    assert.equal(cancelled.effects.stopTimers, true)

    // Adapter disabled stops scan, closes managed, and clears pairing
    const disabled = handleAdapterDisabled(second.state)
    assert.equal(disabled.state.phase, "idle")
    assert.equal(disabled.effects.stopScan, true)
    assert.equal(disabled.effects.closeManaged, true)
    assert.equal(disabled.effects.stopTimers, true)

    // clearPairingError wipes stale errors when opening managed device
    assert.equal(clearPairingError(agentErr.state).error, "")
})

test("scripts/bluetooth-agent emits ready, stays alive while stdin open, and exits 0 on EOF", async () => {
    const { child, cleanup } = runAgentStub(`
        echo -e "\\x1b[0;94m[bluetoothctl]> \\x1b[0m\\rAgent registered"
        cat >/dev/null
    `)
    try {
        const lines = []
        child.stdout.on("data", chunk => {
            lines.push(...chunk.toString("utf8").split("\n").filter(Boolean))
        })

        const gotReady = await new Promise((resolve, reject) => {
            const timer = setTimeout(() => reject(new Error("timed out waiting for ready")), 3000)
            child.stdout.on("data", () => {
                if (lines.includes("ready")) {
                    clearTimeout(timer)
                    resolve(true)
                }
            })
        })
        assert.equal(gotReady, true)
        assert.equal(child.exitCode, null)

        // Closing parent stdin causes clean exit 0 (no orphan bluetoothctl)
        child.stdin.end()
        const exitCode = await new Promise(resolve => child.on("close", code => resolve(code)))
        assert.equal(exitCode, 0)
    } finally {
        cleanup()
    }
})

test("scripts/bluetooth-agent reports registration failure and missing backend", async () => {
    const failed = runAgentStub(`
        echo -e "\\x1b[0;91mFailed to register agent object\\x1b[0m"
        sleep 1
    `)
    try {
        let out = ""
        failed.child.stdout.on("data", chunk => { out += chunk.toString("utf8") })
        const code = await new Promise(resolve => failed.child.on("close", c => resolve(c)))
        assert.notEqual(code, 0)
        assert.match(out, /^error Failed to register agent object/m)
    } finally {
        failed.cleanup()
    }

    const missing = spawn("bash", [AGENT_SCRIPT], {
        env: { ...process.env, BLUETOOTH_AGENT_BIN: "definitely-not-a-real-bluetoothctl" },
        stdio: ["pipe", "pipe", "pipe"],
    })
    let missingOut = ""
    missing.stdout.on("data", chunk => { missingOut += chunk.toString("utf8") })
    const missingCode = await new Promise(resolve => missing.on("close", c => resolve(c)))
    assert.notEqual(missingCode, 0)
    assert.match(missingOut, /^error .*missing from PATH/m)
})

test("scripts/bluetooth-agent exits cleanly on SIGTERM", async () => {
    const { child, cleanup } = runAgentStub(`
        echo "Agent registered"
        exec cat >/dev/null
    `)
    try {
        await new Promise((resolve, reject) => {
            const timer = setTimeout(() => reject(new Error("timed out waiting for ready")), 3000)
            child.stdout.on("data", chunk => {
                if (chunk.toString("utf8").includes("ready")) {
                    clearTimeout(timer)
                    resolve()
                }
            })
        })
        child.kill("SIGTERM")
        const exited = await new Promise(resolve => {
            const timer = setTimeout(() => resolve(false), 3000)
            child.on("close", () => {
                clearTimeout(timer)
                resolve(true)
            })
        })
        assert.equal(exited, true)
    } finally {
        if (child.exitCode === null) child.kill("SIGKILL")
        cleanup()
    }
})
