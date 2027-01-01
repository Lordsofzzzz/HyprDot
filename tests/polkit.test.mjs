import test from "node:test"
import assert from "node:assert/strict"
import {
    formatActionMessage,
    formatPromptPlaceholder,
    formatIdentityLabel,
    nextIdentityIndex,
    shouldMaskInput,
    canSubmit,
    resolveStatus,
} from "../quickshell/services/polkit.mjs"

test("formatActionMessage strips boilerplate prefix, trailing period, and capitalizes", () => {
    assert.equal(
        formatActionMessage("Authentication is required to run a program as another user."),
        "Run a program as another user"
    )
    assert.equal(
        formatActionMessage("Authentication is required to mount /dev/sda1"),
        "Mount /dev/sda1"
    )
    assert.equal(formatActionMessage("Unlock keyring"), "Unlock keyring")
    assert.equal(formatActionMessage(""), "Authentication required")
    assert.equal(formatActionMessage(null), "Authentication required")
})

test("formatPromptPlaceholder strips trailing colon and falls back to Password", () => {
    assert.equal(formatPromptPlaceholder("Password: "), "Password")
    assert.equal(formatPromptPlaceholder("  PIN:::  "), "PIN")
    assert.equal(formatPromptPlaceholder(""), "Password")
    assert.equal(formatPromptPlaceholder(null), "Password")
})

test("formatIdentityLabel extracts trimmed displayName safely", () => {
    assert.equal(formatIdentityLabel({ displayName: " aditya " }), "aditya")
    assert.equal(formatIdentityLabel({ displayName: "" }), "")
    assert.equal(formatIdentityLabel(null), "")
})

test("nextIdentityIndex wraps cleanly across multiple identities", () => {
    const a = { displayName: "aditya" }
    const b = { displayName: "root" }
    const c = { displayName: "wheel" }
    assert.equal(nextIdentityIndex([a, b, c], a, 1), 1)
    assert.equal(nextIdentityIndex([a, b, c], c, 1), 0)
    assert.equal(nextIdentityIndex([a, b, c], a, -1), 2)
    assert.equal(nextIdentityIndex([a], a, 1), 0)
    assert.equal(nextIdentityIndex([], null, 1), 0)
})

test("shouldMaskInput respects responseVisible and reveal toggle", () => {
    assert.equal(shouldMaskInput(false, false), true)
    assert.equal(shouldMaskInput(false, true), false)
    assert.equal(shouldMaskInput(true, false), false)
})

test("canSubmit guards against missing, busy, completed, or cancelled flows", () => {
    assert.equal(canSubmit(null, false), false)
    assert.equal(canSubmit({ isResponseRequired: true, isCompleted: false, isCancelled: false }, false), true)
    assert.equal(canSubmit({ isResponseRequired: true, isCompleted: false, isCancelled: false }, true), false)
    assert.equal(canSubmit({ isResponseRequired: false, isCompleted: false, isCancelled: false }, false), false)
    assert.equal(canSubmit({ isResponseRequired: true, isCompleted: true, isCancelled: false }, false), false)
    assert.equal(canSubmit({ isResponseRequired: true, isCompleted: false, isCancelled: true }, false), false)
})

test("resolveStatus prioritizes supplementary messages, failure, and verifying state", () => {
    assert.deepEqual(resolveStatus(null, false), { text: "", isError: false, busy: false })
    assert.deepEqual(
        resolveStatus({ supplementaryMessage: "Sorry, try again.", supplementaryIsError: true, isResponseRequired: true }, false),
        { text: "Sorry, try again.", isError: true, busy: false }
    )
    assert.deepEqual(
        resolveStatus({ supplementaryMessage: "Touch fingerprint sensor", supplementaryIsError: false, isResponseRequired: false }, false),
        { text: "Touch fingerprint sensor", isError: false, busy: false }
    )
    assert.deepEqual(
        resolveStatus({ supplementaryMessage: "", failed: true, isResponseRequired: true }, false),
        { text: "Authentication failed. Try again.", isError: true, busy: false }
    )
    assert.deepEqual(
        resolveStatus({ supplementaryMessage: "", failed: false, isResponseRequired: false, isCompleted: false, isCancelled: false }, false),
        { text: "Verifying…", isError: false, busy: true }
    )
    assert.deepEqual(
        resolveStatus({ supplementaryMessage: "", failed: false, isResponseRequired: true, isCompleted: false, isCancelled: false }, false),
        { text: "", isError: false, busy: false }
    )
})
