import test from "node:test"
import assert from "node:assert/strict"
import {
    volumeIcon,
    micIcon,
    isHeadphonesSink,
    toPercent,
    toVolume,
    formatOutputOsd,
    formatMicOsd,
    normalizedPeak,
    describeAudioDevice,
    describeAudioStream,
    computeStereoState,
    computeBalancedVolumes,
} from "../quickshell/services/audio.mjs"

test("volumeIcon prioritizes mute over headphones and applies level thresholds", () => {
    assert.equal(volumeIcon(80, true, true), "volume-off")
    assert.equal(volumeIcon(50, false, true), "headphones")
    assert.equal(volumeIcon(0, false, false), "volume-low")
    assert.equal(volumeIcon(33, false, false), "volume-low")
    assert.equal(volumeIcon(34, false, false), "volume")
    assert.equal(volumeIcon(66, false, false), "volume")
    assert.equal(volumeIcon(67, false, false), "volume-high")
    assert.equal(volumeIcon(100, false, false), "volume-high")
})

test("micIcon and isHeadphonesSink classify cleanly", () => {
    assert.equal(micIcon(true), "mic-off")
    assert.equal(micIcon(false), "mic")
    assert.equal(isHeadphonesSink("bluez_output.AA_BB.a2dp-sink"), true)
    assert.equal(isHeadphonesSink("alsa_output.pci-0000"), false)
    assert.equal(isHeadphonesSink(null), false)
})

test("toPercent and toVolume convert symmetrically", () => {
    assert.equal(toPercent(0.556), 56)
    assert.equal(toPercent(undefined), 0)
    assert.equal(toVolume(50), 0.5)
    assert.equal(toVolume(-10), 0)
})

test("formatOutputOsd and formatMicOsd format feedback payloads", () => {
    assert.deepEqual(formatOutputOsd(0.45, false, false), {
        icon: "volume",
        label: "45%",
        progress: 0.45,
    })
    assert.deepEqual(formatOutputOsd(0.45, true, true), {
        icon: "volume-off",
        label: "mute",
        progress: 0,
    })
    assert.deepEqual(formatOutputOsd(0.8, false, true), {
        icon: "headphones",
        label: "80%",
        progress: 0.8,
    })
    assert.deepEqual(formatMicOsd(true), { icon: "mic-off", label: "mic off", progress: 0 })
    assert.deepEqual(formatMicOsd(false), { icon: "mic", label: "mic on", progress: 1 })
})

test("normalizedPeak applies sqrt curve and clamps bounds", () => {
    assert.equal(normalizedPeak(false, 0.5), 0)
    assert.equal(normalizedPeak(true, 0), 0)
    assert.equal(normalizedPeak(true, -0.2), 0)
    assert.equal(normalizedPeak(true, 0.25), 0.5)
    assert.equal(normalizedPeak(true, 2.5), 1)
})

test("describeAudioDevice and describeAudioStream follow fallback chains", () => {
    assert.deepEqual(describeAudioDevice({ description: "Speakers", nickname: "SPK", name: "alsa" }, true), {
        title: "Speakers",
        status: "Default",
        badge: "",
        selected: true,
        available: true,
        manageable: false,
        manageLabel: "",
    })
    assert.equal(describeAudioDevice({ nickname: "SPK", name: "alsa" }, false).title, "SPK")
    assert.equal(describeAudioDevice({ name: "alsa" }, false).title, "alsa")
    assert.equal(describeAudioDevice({ name: "alsa" }, false).status, "")

    assert.deepEqual(
        describeAudioStream({ appName: "Firefox", description: "AudioStream", name: "ff", volume: 0.3, muted: false }),
        { title: "Firefox", percent: 30, muted: false, icon: "volume-low" }
    )
    assert.equal(describeAudioStream({ description: "MPV", name: "mpv", volume: 0.5, muted: true }).icon, "volume-off")
    assert.equal(describeAudioStream({ name: "raw", volume: 0.5, muted: false }).title, "raw")
})

test("computeStereoState and computeBalancedVolumes handle balance, swapped channels, zero volume, and non-stereo", () => {
    const FL = 1
    const FR = 2
    const centered = computeStereoState([FL, FR], [0.8, 0.8], FL, FR)
    assert.equal(centered.stereo, true)
    assert.equal(centered.balance, 0)
    assert.equal(centered.canAdjust, true)
    assert.deepEqual(computeBalancedVolumes(centered, -50), [0.8, 0.4])
    assert.deepEqual(computeBalancedVolumes(centered, 50), [0.4, 0.8])
    assert.deepEqual(computeBalancedVolumes(centered, -100), [0.8, 0])
    assert.deepEqual(computeBalancedVolumes(centered, 100), [0, 0.8])
    assert.deepEqual(computeBalancedVolumes(centered, 0), [0.8, 0.8])

    const leftShifted = computeStereoState([FL, FR], [0.8, 0.4], FL, FR)
    assert.equal(leftShifted.balance, -50)

    const rightShifted = computeStereoState([FL, FR], [0.4, 0.8], FL, FR)
    assert.equal(rightShifted.balance, 50)

    const swapped = computeStereoState([FR, FL], [0.4, 0.8], FL, FR)
    assert.equal(swapped.left, 1)
    assert.equal(swapped.right, 0)
    assert.equal(swapped.balance, -50)
    assert.deepEqual(computeBalancedVolumes(swapped, 50), [0.8, 0.4])

    const silent = computeStereoState([FL, FR], [0, 0], FL, FR)
    assert.equal(silent.stereo, true)
    assert.equal(silent.canAdjust, false)
    assert.equal(computeBalancedVolumes(silent, 50), null)

    const mono = computeStereoState([3], [0.5], FL, FR)
    assert.equal(mono.stereo, false)
    assert.equal(computeBalancedVolumes(mono, 0), null)

    const surround = computeStereoState([FL, FR, 3, 4], [0.5, 0.5, 0.5, 0.5], FL, FR)
    assert.equal(surround.stereo, false)
})
