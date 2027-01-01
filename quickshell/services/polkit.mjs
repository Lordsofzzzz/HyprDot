// Pure Polkit authentication prompt helpers.
// QJSEngine-safe (no object spread syntax).

export function formatActionMessage(message) {
    if (typeof message !== "string") return "Authentication required"
    let cleaned = message.trim()
    if (!cleaned) return "Authentication required"
    cleaned = cleaned.replace(/^authentication is required to\s+/i, "").replace(/\.+$/, "").trim()
    if (!cleaned) return "Authentication required"
    return cleaned.charAt(0).toUpperCase() + cleaned.slice(1)
}

export function formatPromptPlaceholder(inputPrompt) {
    if (typeof inputPrompt !== "string") return "Password"
    const cleaned = inputPrompt.trim().replace(/:+\s*$/, "").trim()
    return cleaned || "Password"
}

export function formatIdentityLabel(identity) {
    if (!identity) return ""
    if (typeof identity.displayName === "string" && identity.displayName.trim()) {
        return identity.displayName.trim()
    }
    return ""
}

export function nextIdentityIndex(identities, selectedIdentity, delta) {
    if (!identities || typeof identities.length !== "number" || identities.length <= 1) {
        return 0
    }
    let current = 0
    for (let i = 0; i < identities.length; i++) {
        if (identities[i] === selectedIdentity) {
            current = i
            break
        }
    }
    const step = typeof delta === "number" && delta !== 0 ? delta : 1
    return ((current + step) % identities.length + identities.length) % identities.length
}

export function shouldMaskInput(responseVisible, revealPassword) {
    if (responseVisible) return false
    return !revealPassword
}

export function canSubmit(flow, submitting) {
    if (!flow || submitting) return false
    if (flow.isCompleted || flow.isCancelled) return false
    return !!flow.isResponseRequired
}

export function resolveStatus(flow, submitting) {
    if (!flow) return { text: "", isError: false, busy: false }

    const supp = typeof flow.supplementaryMessage === "string" ? flow.supplementaryMessage.trim() : ""
    if (supp) {
        return { text: supp, isError: !!flow.supplementaryIsError, busy: false }
    }

    if (flow.failed) {
        return { text: "Authentication failed. Try again.", isError: true, busy: false }
    }

    if (submitting || (!flow.isResponseRequired && !flow.isCompleted && !flow.isCancelled)) {
        return { text: "Verifying…", isError: false, busy: true }
    }

    return { text: "", isError: false, busy: false }
}
