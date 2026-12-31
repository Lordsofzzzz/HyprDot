import test from "node:test"
import assert from "node:assert/strict"
import {
    selectPlayer,
    cyclePlayer,
    formatTimestamp,
    seekStepSeconds,
    computeSeekState,
    commitSeek,
    finishDrag,
} from "../quickshell/services/mediaPlayback.mjs"

test("selectPlayer prefers chosen, then playing, then first, then null", () => {
    const p1 = { id: 1, isPlaying: false }
    const p2 = { id: 2, isPlaying: true }
    const p3 = { id: 3, isPlaying: false }

    assert.equal(selectPlayer([p1, p2, p3], p3), p3)
    assert.equal(selectPlayer([p1, p2], p3), p2)
    assert.equal(selectPlayer([p1, p3], null), p1)
    assert.equal(selectPlayer([], p1), null)
})

test("cyclePlayer wraps in both directions and ignores single or empty lists", () => {
    const p1 = { id: 1 }
    const p2 = { id: 2 }
    const p3 = { id: 3 }

    assert.equal(cyclePlayer([p1, p2, p3], p1, 120), p3)
    assert.equal(cyclePlayer([p1, p2, p3], p1, -120), p2)
    assert.equal(cyclePlayer([p1, p2, p3], p3, -120), p1)
    assert.equal(cyclePlayer([p1], p1, -120), p1)
    assert.equal(cyclePlayer([], null, 120), null)
})

test("formatTimestamp formats mm:ss, h:mm:ss, and guards invalid values", () => {
    assert.equal(formatTimestamp(0), "0:00")
    assert.equal(formatTimestamp(65), "1:05")
    assert.equal(formatTimestamp(3661), "1:01:01")
    assert.equal(formatTimestamp(-10), "0:00")
    assert.equal(formatTimestamp(Number.NaN), "0:00")
})

test("seekStepSeconds scales with duration, Shift coarse mode, and hold repeats", () => {
    assert.equal(seekStepSeconds(180), 5)
    assert.equal(seekStepSeconds(180, true), 15)
    assert.equal(seekStepSeconds(1200), 10)
    assert.equal(seekStepSeconds(1200, true), 30)
    assert.equal(seekStepSeconds(3600), 15)
    assert.equal(seekStepSeconds(3600, true), 60)
    assert.equal(seekStepSeconds(9000), 30)
    assert.equal(seekStepSeconds(9000, true), 120)
    assert.equal(seekStepSeconds(9000, false, 8), 60)
    assert.equal(seekStepSeconds(9000, false, 18), 120)
    assert.equal(seekStepSeconds(0), 5)
})

test("computeSeekState and commitSeek recover from temporary capability drops on the same track", () => {
    const player = {
        uniqueId: 101,
        canSeek: true,
        positionSupported: true,
        lengthSupported: true,
        length: 200,
        position: 50,
    }
    const initial = computeSeekState(player, null)
    assert.equal(initial.visible, true)
    assert.equal(initial.enabled, true)
    assert.equal(initial.duration, 200)
    assert.equal(initial.tooltip, "0:50 / 3:20")

    const committed = commitSeek(player, 120, initial)
    assert.equal(committed.shouldSeek, true)
    assert.equal(committed.position, 120)

    // Same player object temporarily drops canSeek and lengthSupported while seeking same track
    player.canSeek = false
    player.lengthSupported = false
    player.length = 0
    const retained = computeSeekState(player, committed.lastSeek)
    assert.equal(retained.visible, true)
    assert.equal(retained.enabled, false)
    assert.equal(retained.duration, 200)

    // Different track on the same player clears retention
    const nextTrack = { ...player, uniqueId: 202 }
    assert.equal(computeSeekState(nextTrack, committed.lastSeek).visible, false)

    // Same player object on a new track clears retention
    player.uniqueId = 202
    assert.equal(computeSeekState(player, committed.lastSeek).visible, false)

    // Different player object with the original track id clears retention
    const otherPlayer = { ...player, uniqueId: 101 }
    assert.equal(computeSeekState(otherPlayer, committed.lastSeek).visible, false)

    // Restore track id and verify commit is rejected while disabled
    player.uniqueId = 101
    assert.equal(commitSeek(player, 120, retained).shouldSeek, false)
})

test("finishDrag commits only for the same player and track, otherwise refreshes", () => {
    const player = {
        uniqueId: 10,
        canSeek: true,
        positionSupported: true,
        lengthSupported: true,
        length: 180,
        position: 20,
    }
    const seekState = computeSeekState(player, null)
    const sameDrag = finishDrag(player, { player, track: 10 }, 90, seekState)
    assert.equal(sameDrag.action, "seek")
    assert.equal(sameDrag.shouldSeek, true)
    assert.equal(sameDrag.position, 90)

    const changedTrack = finishDrag(player, { player, track: 99 }, 90, seekState)
    assert.deepEqual(changedTrack, { action: "refresh" })

    const otherPlayer = { ...player }
    const changedPlayer = finishDrag(otherPlayer, { player, track: 10 }, 90, seekState)
    assert.deepEqual(changedPlayer, { action: "refresh" })
})
