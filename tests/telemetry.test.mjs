import test from "node:test"
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import {
    parseSnapshot,
    ingestSnapshot,
    buildCardsMap,
    describeGpuOverview,
    describeResourceHeading,
    describeResourceDetail,
    describeBatterySummary,
    describeBatteryDetails,
    appendBatteryPowerSample,
    initialBatteryAlertState,
    evaluateBatteryAlert,
    formatUptime,
    formatTemp,
    formatBytes,
    formatRate,
    formatDuration,
} from "../quickshell/services/telemetry.mjs"

const REPO_ROOT = path.resolve(import.meta.dirname, "..")
const SYSTEM_STATS = path.join(REPO_ROOT, "scripts/system-stats")
const HYPRLOCK_BATTERY = path.join(REPO_ROOT, "scripts/hyprlock-battery")

function writeFixture(root, relPath, content, executable = false) {
    const full = path.join(root, relPath)
    fs.mkdirSync(path.dirname(full), { recursive: true })
    fs.writeFileSync(full, content, "utf8")
    if (executable) fs.chmodSync(full, 0o755)
    return full
}

function makeTempDir(prefix) {
    return fs.mkdtempSync(path.join(os.tmpdir(), prefix))
}

test("formatters render uptime, temp, bytes, rate, and duration cleanly", () => {
    assert.equal(formatUptime(0), "")
    assert.equal(formatUptime(7500), "Up 2h 5m")

    assert.equal(formatTemp(54.6), "55°C")
    assert.equal(formatTemp(Number.NaN), "")

    assert.equal(formatBytes(512 * 1048576), "512 MiB")
    assert.equal(formatBytes(2.5 * 1073741824), "2.5 GiB")
    assert.equal(formatBytes(Number.NaN), "")

    assert.equal(formatRate(-1), "—")
    assert.equal(formatRate(Number.NaN), "—")
    assert.equal(formatRate(512), "512 B/s")
    assert.equal(formatRate(2048), "2 KiB/s")
    assert.equal(formatRate(3 * 1048576), "3.0 MiB/s")

    assert.equal(formatDuration(0), "")
    assert.equal(formatDuration(45), "45 min")
    assert.equal(formatDuration(125), "2 h 5 min")
})

test("parseSnapshot and ingestSnapshot reject invalid JSON and incomplete baselines", () => {
    assert.equal(parseSnapshot("not json"), null)
    assert.equal(parseSnapshot(""), null)
    assert.equal(ingestSnapshot("{bad", null, []).valid, false)
    assert.equal(ingestSnapshot(JSON.stringify({ timeSeconds: 10, cpu: { busyTicks: null, idleTicks: 5 } }), null, []).valid, false)
})

test("ingestSnapshot computes CPU, per-core, Intel RC6, AMD/NVIDIA GPU, RAM, disk, net deltas and 30s window", () => {
    const s1 = {
        detail: "cpu",
        timeSeconds: 100,
        cards: [
            { id: "card0", vendor: "Intel", state: "active", busyPercent: null, tempC: null, rc6Ms: 1000, model: "Iris Xe" },
            { id: "card1", vendor: "AMD", state: "active", busyPercent: 25, tempC: 58, rc6Ms: null },
            { id: "card2", vendor: "AMD", state: "suspended", busyPercent: null, tempC: null, rc6Ms: null },
        ],
        cpu: { busyTicks: 100, idleTicks: 300, tempC: 50.4, model: "Ryzen 7", clockMHz: 3200, threads: 4, cores: [[50, 50], [20, 80]] },
        ram: { usedBytes: 4 * 1073741824, totalBytes: 16 * 1073741824 },
        disk: { usedBytes: 50 * 1073741824, totalBytes: 200 * 1073741824, readBytes: 1024, writeBytes: 2048 },
        net: { rxBytes: 1000, txBytes: 500, addresses: [] },
    }
    const r1 = ingestSnapshot(JSON.stringify(s1), null, [])
    assert.equal(r1.valid, true)
    assert.deepEqual(r1.gpuIds, ["card0", "card1", "card2"])
    assert.equal(r1.cards.card0.label, "Intel")
    assert.equal(r1.cards.card1.label, "AMD 1")
    assert.equal(r1.cards.card2.label, "AMD 2")
    assert.equal(r1.cards.card2.sleeping, true)
    assert.equal(r1.sample.ram, 25)
    assert.equal(r1.sample.disk, 25)

    // Second sample 2 seconds later:
    // CPU delta: busy=100, idle=100 -> 50%
    // Core 0: active=80, inactive=20 -> 80%; Core 1: active=20, inactive=80 -> 20%
    // Intel RC6 delta: 500ms idle out of 2000ms elapsed -> 75% awake
    // Net delta: rx=2048B/2s=1024 B/s, tx=1024B/2s=512 B/s
    // Disk IO delta: read=4096B/2s=2048 B/s, write=8192B/2s=4096 B/s
    const s2 = {
        ...s1,
        timeSeconds: 102,
        cards: [
            { ...s1.cards[0], rc6Ms: 1500 },
            { ...s1.cards[1], busyPercent: 40, tempC: 62 },
            s1.cards[2],
        ],
        cpu: { ...s1.cpu, busyTicks: 200, idleTicks: 400, cores: [[130, 70], [40, 160]] },
        disk: { ...s1.disk, readBytes: 5120, writeBytes: 10240 },
        net: { rxBytes: 3048, txBytes: 1524, addresses: [] },
    }
    const r2 = ingestSnapshot(JSON.stringify(s2), r1.snapshot, r1.samples)
    assert.equal(r2.valid, true)
    assert.equal(r2.sample.cpu, 50)
    assert.deepEqual(r2.sample.cores, [80, 20])
    assert.equal(r2.sample.card0, 75)
    assert.equal(r2.sample.card1, 40)
    assert.equal(r2.sample.down, 1024)
    assert.equal(r2.sample.up, 512)
    assert.equal(r2.sample.read, 2048)
    assert.equal(r2.sample.write, 4096)

    // Third sample 35 seconds after s1 evicts s1 from the 30s window
    const s3 = { ...s2, timeSeconds: 135 }
    const r3 = ingestSnapshot(JSON.stringify(s3), r2.snapshot, r2.samples, 30)
    assert.equal(r3.samples.length, 1)
    assert.equal(r3.samples[0].time, 135)
})

test("describeGpuOverview, describeResourceHeading, and describeResourceDetail format all resource views", () => {
    const built = buildCardsMap([
        { id: "card0", vendor: "Intel", state: "active", rc6Ms: 100, model: "Intel Arc" },
        { id: "card1", vendor: "NVIDIA", state: "suspended", model: "RTX 4060" },
        {
            id: "card2",
            vendor: "AMD",
            state: "active",
            busyPercent: 60,
            tempC: 65,
            clockMHz: 1800,
            vramUsedBytes: 2 * 1073741824,
            vramTotalBytes: 8 * 1073741824,
            watts: 72.34,
            memoryClockMHz: 2000,
        },
    ])
    assert.deepEqual(describeGpuOverview(built.cards.card0, 42, true), { label: "Intel", detail: "Awake time" })
    assert.deepEqual(describeGpuOverview(built.cards.card1, Number.NaN, true), { label: "NVIDIA", detail: "Inactive" })
    assert.deepEqual(describeGpuOverview(built.cards.card2, 60, true), { label: "AMD", detail: "65°C" })
    assert.equal(describeGpuOverview(built.cards.card2, 60, false).detail, "")

    assert.equal(describeResourceHeading("cpu", { detail: "cpu", cpu: { model: "i7-13700H" } }, built.cards, "CPU"), "i7-13700H")
    assert.equal(describeResourceHeading("card0", null, built.cards, "Intel"), "Intel Arc")
    assert.equal(describeResourceHeading("ram", null, built.cards, "Memory"), "Memory")

    const gpuDetail = describeResourceDetail(
        "card2",
        { detail: "card2" },
        { card2: 60 },
        built.cards,
        [{ time: 1, card2: 60 }]
    )
    assert.equal(gpuDetail.sparklineVisible, true)
    assert.equal(gpuDetail.sparklineMaximum, 100)
    assert.deepEqual(gpuDetail.rows, [
        ["Utilization", "60%"],
        ["Temperature", "65°C"],
        ["VRAM", "2.0 GiB / 8.0 GiB"],
        ["Power draw", "72.3 W"],
        ["GPU clock", "1800 MHz"],
        ["Memory clock", "2000 MHz"],
        ["Power state", "active"],
    ])

    const ramNoSwap = describeResourceDetail(
        "ram",
        { detail: "ram", ram: { usedBytes: 4 * 1073741824, totalBytes: 16 * 1073741824, cachedBytes: 1 * 1073741824, swapUsedBytes: 0, swapTotalBytes: 0 } },
        { ram: 25, memoryBytes: 4 * 1073741824 },
        {},
        [{ time: 1, ram: 25 }]
    )
    assert.equal(ramNoSwap.rows.some(r => r[0] === "Swap"), false)

    const netDetail = describeResourceDetail(
        "net",
        { detail: "net", net: { rxBytes: 2 * 1073741824, txBytes: 512 * 1048576, addresses: [["wlan0", "192.168.1.10"]] } },
        { down: 2048, up: 1024 },
        {},
        [{ time: 1, down: 512 }, { time: 2, down: 2048 }]
    )
    assert.equal(netDetail.sparklineMetric, "down")
    assert.equal(netDetail.sparklineMaximum, 2048)
    assert.deepEqual(netDetail.rows[0], ["wlan0", "192.168.1.10"])
})

test("battery summary, details, charge limit messaging, and power history direction reset", () => {
    const critical = describeBatterySummary({ present: true, percentage: 0.12, stateKind: "discharging", stateLabel: "Discharging", changeRate: 9.2 })
    assert.equal(critical.critical, true)
    assert.equal(critical.accented, true)
    assert.equal(critical.symbol, "battery-critical")
    assert.equal(critical.overviewDetail, "−9.2 W")

    const charging = describeBatterySummary({ present: true, percentage: 0.5, stateKind: "charging", stateLabel: "Charging", changeRate: 30.0 })
    assert.equal(charging.symbol, "battery-charging")
    assert.equal(charging.overviewDetail, "+30.0 W")

    const pending = describeBatterySummary({ present: true, percentage: 0.8, stateKind: "pendingCharge", stateLabel: "PendingCharge", changeRate: 0 })
    assert.equal(pending.overviewDetail, "On hold")

    const full = describeBatterySummary({ present: true, percentage: 1, stateKind: "full", stateLabel: "FullyCharged", changeRate: 0 })
    assert.equal(full.symbol, "battery-full")
    assert.equal(full.barLabel, "Full")
    assert.equal(full.overviewDetail, "Full")

    const atLimit = describeBatteryDetails(pending, { limit: 80, cycles: 142, healthSupported: true, healthPercentage: 93.45 })
    assert.equal(atLimit.headerValue, "At charge limit")
    assert.deepEqual(atLimit.rows, [
        ["Charge limit", "80%"],
        ["Battery health", "93.5%"],
        ["Charge cycles", "142"],
    ])

    const notCharging = describeBatteryDetails(pending, { limit: 90 })
    assert.equal(notCharging.headerValue, "Not charging")

    const dischargingDetails = describeBatteryDetails(critical, { timeToEmpty: 3660, limit: 100 })
    assert.equal(dischargingDetails.urgent, true)
    assert.deepEqual(dischargingDetails.rows, [
        ["Time remaining", "1 h 1 min"],
        ["Power draw", "9.2 W"],
    ])

    const p1 = appendBatteryPowerSample([], 10, false, 10)
    const p2 = appendBatteryPowerSample(p1.samples, 20, false, 20)
    assert.equal(p2.samples.length, 2)
    assert.equal(p2.maximum, 22)

    // Flipping charging direction discards prior direction's samples
    const p3 = appendBatteryPowerSample(p2.samples, 25, true, 30)
    assert.equal(p3.samples.length, 1)
    assert.equal(p3.samples[0].charging, true)

    // Window eviction drops samples older than 30s
    const p4 = appendBatteryPowerSample(p3.samples, 60, true, 15, 30)
    assert.equal(p4.samples.length, 1)
    assert.equal(p4.samples[0].time, 60)
})

test("battery alert state machine fires once per threshold, skips reload spam, and resets on charge", () => {
    // Baseline on startup while already at 18% must not spam a 20% toast on reload
    let st = initialBatteryAlertState()
    let r = evaluateBatteryAlert(st, { present: true, percent: 18, discharging: true })
    assert.equal(r.alert, null)
    assert.equal(r.state.lastLevel, 20)
    st = r.state

    // Dropping further to 10% fires critical 10% alert once
    r = evaluateBatteryAlert(st, { present: true, percent: 10, discharging: true })
    assert.equal(r.alert.level, 10)
    assert.equal(r.alert.urgency, "critical")
    assert.match(r.alert.summary, /10%/)
    st = r.state

    // Staying at 9% does not re-fire
    r = evaluateBatteryAlert(st, { present: true, percent: 9, discharging: true })
    assert.equal(r.alert, null)
    st = r.state

    // Dropping to 5% fires critical 5% alert
    r = evaluateBatteryAlert(st, { present: true, percent: 5, discharging: true })
    assert.equal(r.alert.level, 5)
    assert.equal(r.alert.urgency, "critical")
    st = r.state

    // Plugging in resets lastLevel so a later discharge alerts cleanly
    r = evaluateBatteryAlert(st, { present: true, percent: 15, discharging: false })
    assert.equal(r.alert, null)
    assert.equal(r.state.lastLevel, 100)
    st = r.state

    // Unplugging at 20% alerts normal low-battery toast
    r = evaluateBatteryAlert(st, { present: true, percent: 20, discharging: true })
    assert.equal(r.alert.level, 20)
    assert.equal(r.alert.urgency, "normal")
    assert.match(r.alert.summary, /20%/)
    st = r.state

    // Fluctuating up to 21% stays armed (hysteresis <= 22%), rising to 23% resets
    assert.equal(evaluateBatteryAlert(st, { present: true, percent: 21, discharging: true }).state.lastLevel, 20)
    assert.equal(evaluateBatteryAlert(st, { present: true, percent: 23, discharging: true }).state.lastLevel, 100)
})

test("scripts/system-stats runs against fixture /proc, /sys, and stubbed tools", () => {
    const tmp = makeTempDir("hyprdot-stats-")
    try {
        const procRoot = path.join(tmp, "proc")
        const sysRoot = path.join(tmp, "sys")
        const binDir = path.join(tmp, "bin")
        const diskDir = path.join(tmp, "disk")
        const nvsmiMarker = path.join(tmp, "nvsmi-called")
        fs.mkdirSync(diskDir, { recursive: true })

        // Stub commands
        writeFixture(binDir, "df", "#!/usr/bin/env bash\necho 'Used 1K-blocks Avail'\necho '1024 4096 3072'\n", true)
        writeFixture(binDir, "findmnt", "#!/usr/bin/env bash\necho 'btrfs 259:0'\n", true)
        writeFixture(binDir, "ip", "#!/usr/bin/env bash\necho '2: wlan0    inet 192.168.1.42/24 brd 192.168.1.255 scope global wlan0'\n", true)
        writeFixture(binDir, "udevadm", "#!/usr/bin/env bash\necho 'ID_MODEL_FROM_DATABASE=Iris Xe Graphics'\n", true)
        writeFixture(binDir, "nvidia-smi", `#!/usr/bin/env bash\ntouch "${nvsmiMarker}"\necho '35, 52, 512, [N/A], 24.5, 1410, 7000, RTX 4060'\n`, true)

        // /proc fixtures
        writeFixture(procRoot, "uptime", "12345.67 99999.00\n")
        writeFixture(procRoot, "stat", [
            "cpu  100 10 50 500 20 5 5 0 0 0",
            "cpu0 50 0 25 250 10 0 0 0 0 0",
            "cpu1 25 0 15 125 5 0 0 0 0 0",
            "cpu2 25 0 10 125 5 0 0 0 0 0",
            "",
        ].join("\n"))
        writeFixture(procRoot, "cpuinfo", [
            "processor : 0",
            "model name : Test CPU",
            "cpu MHz : 3000.0",
            "physical id : 0",
            "core id : 0",
            "",
            "processor : 1",
            "model name : Test CPU",
            "cpu MHz : 3600.0",
            "physical id : 0",
            "core id : 0",
            "",
            "processor : 2",
            "model name : Test CPU",
            "cpu MHz : 3300.0",
            "physical id : 0",
            "core id : 1",
            "",
        ].join("\n"))
        writeFixture(procRoot, "meminfo", [
            "MemTotal:       16384 kB",
            "MemAvailable:   12288 kB",
            "Cached:          2048 kB",
            "SwapTotal:       4096 kB",
            "SwapFree:        3072 kB",
            "",
        ].join("\n"))

        // CPU thermal hwmon fallback (Tdie)
        writeFixture(sysRoot, "class/hwmon/hwmon0/name", "k10temp\n")
        writeFixture(sysRoot, "class/hwmon/hwmon0/temp1_label", "Tdie\n")
        writeFixture(sysRoot, "class/hwmon/hwmon0/temp1_input", "54250\n")

        // Disk block stat (reads=10 sectors, writes=20 sectors)
        writeFixture(sysRoot, "dev/block/259:0/stat", "1 0 10 0 2 0 20 0 0 0 0\n")

        // Network interfaces: physical wlan0 (up) + virtual lo (ignored)
        writeFixture(sysRoot, "class/net/wlan0/device", "")
        writeFixture(sysRoot, "class/net/wlan0/operstate", "up\n")
        writeFixture(sysRoot, "class/net/wlan0/statistics/rx_bytes", "4096\n")
        writeFixture(sysRoot, "class/net/wlan0/statistics/tx_bytes", "2048\n")
        writeFixture(sysRoot, "class/net/lo/statistics/rx_bytes", "999999\n")
        writeFixture(sysRoot, "class/net/lo/statistics/tx_bytes", "999999\n")

        // DRM cards: Intel (active RC6), AMD (active), NVIDIA (active), unknown (ignored)
        writeFixture(sysRoot, "class/drm/card0/dev", "226:0\n")
        writeFixture(sysRoot, "class/drm/card0/device/vendor", "0x8086\n")
        writeFixture(sysRoot, "class/drm/card0/device/power/runtime_status", "active\n")
        writeFixture(sysRoot, "class/drm/card0/power/rc6_enable", "1\n")
        writeFixture(sysRoot, "class/drm/card0/power/rc6_residency_ms", "8888\n")
        writeFixture(sysRoot, "class/drm/card0/gt/gt0/rps_act_freq_mhz", "1100\n")

        writeFixture(sysRoot, "class/drm/card1/dev", "226:1\n")
        writeFixture(sysRoot, "class/drm/card1/device/vendor", "0x1002\n")
        writeFixture(sysRoot, "class/drm/card1/device/power/runtime_status", "active\n")
        writeFixture(sysRoot, "class/drm/card1/device/gpu_busy_percent", "33\n")
        writeFixture(sysRoot, "class/drm/card1/device/hwmon/hwmon1/temp1_input", "61000\n")
        writeFixture(sysRoot, "class/drm/card1/device/mem_info_vram_used", "1073741824\n")
        writeFixture(sysRoot, "class/drm/card1/device/mem_info_vram_total", "4294967296\n")

        writeFixture(sysRoot, "class/drm/card2/dev", "226:2\n")
        writeFixture(sysRoot, "class/drm/card2/device/vendor", "0x10de\n")
        writeFixture(sysRoot, "class/drm/card2/device/power/runtime_status", "active\n")

        writeFixture(sysRoot, "class/drm/card3/dev", "226:3\n")
        writeFixture(sysRoot, "class/drm/card3/device/vendor", "0x1234\n")

        const env = {
            ...process.env,
            PROC_ROOT: procRoot,
            SYS_ROOT: sysRoot,
            DISK_PATH: diskDir,
            PATH: `${binDir}:${process.env.PATH}`,
        }

        const run = arg => JSON.parse(execFileSync("bash", [SYSTEM_STATS, arg], { env, encoding: "utf8" }))

        // Inventory mode skips driver queries
        const inv = run("cards")
        assert.equal(inv.detail, "cards")
        assert.equal(inv.cards.length, 3)
        assert.equal(fs.existsSync(nvsmiMarker), false)

        // CPU detail groups threads 0+1 into core 0, thread 2 into core 1
        const cpu = run("cpu")
        assert.equal(cpu.timeSeconds, 12345.67)
        assert.equal(cpu.cpu.busyTicks, 170)
        assert.equal(cpu.cpu.idleTicks, 520)
        assert.equal(cpu.cpu.tempC, 54.25)
        assert.equal(cpu.cpu.model, "Test CPU")
        assert.equal(cpu.cpu.clockMHz, 3300)
        assert.equal(cpu.cpu.threads, 3)
        assert.deepEqual(cpu.cpu.cores, [[115, 390], [35, 130]])
        assert.equal(cpu.net.rxBytes, 4096)
        assert.equal(cpu.net.txBytes, 2048)

        // Intel detail
        const intel = run("card0")
        const c0 = intel.cards.find(c => c.id === "card0")
        assert.equal(c0.rc6Ms, 8888)
        assert.equal(c0.clockMHz, 1100)
        assert.equal(c0.model, "Iris Xe Graphics")

        // AMD detail
        const amd = run("card1")
        const c1 = amd.cards.find(c => c.id === "card1")
        assert.equal(c1.busyPercent, 33)
        assert.equal(c1.tempC, 61)
        assert.equal(c1.vramUsedBytes, 1073741824)
        assert.equal(c1.vramTotalBytes, 4294967296)

        // NVIDIA detail sanitizes [N/A] to null and converts MiB to bytes
        const nv = run("card2")
        const c2 = nv.cards.find(c => c.id === "card2")
        assert.equal(c2.busyPercent, 35)
        assert.equal(c2.tempC, 52)
        assert.equal(c2.vramUsedBytes, 512 * 1048576)
        assert.equal(c2.vramTotalBytes, null)
        assert.equal(c2.watts, 24.5)
        assert.equal(c2.clockMHz, 1410)
        assert.equal(c2.memoryClockMHz, 7000)
        assert.equal(c2.model, "RTX 4060")
        assert.equal(fs.existsSync(nvsmiMarker), true)

        // Suspended NVIDIA GPU must NOT invoke nvidia-smi
        fs.unlinkSync(nvsmiMarker)
        writeFixture(sysRoot, "class/drm/card2/device/power/runtime_status", "suspended\n")
        const nvSuspended = run("card2")
        assert.equal(fs.existsSync(nvsmiMarker), false)
        assert.equal(nvSuspended.cards.find(c => c.id === "card2").state, "suspended")

        // RAM, Disk, Net details
        const ram = run("ram")
        assert.equal(ram.ram.usedBytes, 4096 * 1024)
        assert.equal(ram.ram.totalBytes, 16384 * 1024)
        assert.equal(ram.ram.cachedBytes, 2048 * 1024)
        assert.equal(ram.ram.swapUsedBytes, 1024 * 1024)
        assert.equal(ram.ram.swapTotalBytes, 4096 * 1024)

        const disk = run("disk")
        assert.equal(disk.disk.fs, "btrfs")
        assert.equal(disk.disk.usedBytes, 1024 * 1024)
        assert.equal(disk.disk.totalBytes, 4096 * 1024)
        assert.equal(disk.disk.availBytes, 3072 * 1024)
        assert.equal(disk.disk.readBytes, 10 * 512)
        assert.equal(disk.disk.writeBytes, 20 * 512)

        const net = run("net")
        assert.deepEqual(net.net.addresses, [["wlan0", "192.168.1.42"]])
    } finally {
        fs.rmSync(tmp, { recursive: true, force: true })
    }
})

test("scripts/hyprlock-battery honors SYS_ROOT and thresholds", () => {
    const tmp = makeTempDir("hyprdot-bat-")
    try {
        const emptyOut = execFileSync("bash", [HYPRLOCK_BATTERY, "ff0000", "888888", "ffffff"], {
            env: { ...process.env, SYS_ROOT: tmp },
            encoding: "utf8",
        })
        assert.equal(emptyOut, "")

        const capPath = writeFixture(tmp, "class/power_supply/BAT0/capacity", "10\n")
        const lowOut = execFileSync("bash", [HYPRLOCK_BATTERY, "ff0000", "888888", "ffffff"], {
            env: { ...process.env, SYS_ROOT: tmp },
            encoding: "utf8",
        })
        assert.match(lowOut, /#ff0000/)
        assert.match(lowOut, /10%/)

        fs.writeFileSync(capPath, "25\n")
        const dimOut = execFileSync("bash", [HYPRLOCK_BATTERY, "ff0000", "888888", "ffffff"], {
            env: { ...process.env, SYS_ROOT: tmp },
            encoding: "utf8",
        })
        assert.match(dimOut, /#888888/)
        assert.match(dimOut, /25%/)

        fs.writeFileSync(capPath, "80\n")
        const okOut = execFileSync("bash", [HYPRLOCK_BATTERY, "ff0000", "888888", "ffffff"], {
            env: { ...process.env, SYS_ROOT: tmp },
            encoding: "utf8",
        })
        assert.match(okOut, /#ffffff/)
        assert.match(okOut, /80%/)

        fs.writeFileSync(capPath, "100\n")
        const fullOut = execFileSync("bash", [HYPRLOCK_BATTERY, "ff0000", "888888", "ffffff"], {
            env: { ...process.env, SYS_ROOT: tmp },
            encoding: "utf8",
        })
        assert.match(fullOut, /#ffffff/)
        assert.match(fullOut, /100%/)
    } finally {
        fs.rmSync(tmp, { recursive: true, force: true })
    }
})
