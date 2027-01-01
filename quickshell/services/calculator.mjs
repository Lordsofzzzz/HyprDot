// Safe inline calculator & unit converter (no eval, no Function, no object spread).
// QJSEngine-safe ES module.

const CONSTANTS = {
    pi: Math.PI,
    e: Math.E,
}

const FUNCTIONS = {
    sqrt: function (args) { return args.length === 1 ? Math.sqrt(args[0]) : NaN },
    abs: function (args) { return args.length === 1 ? Math.abs(args[0]) : NaN },
    round: function (args) { return args.length === 1 ? Math.round(args[0]) : NaN },
    floor: function (args) { return args.length === 1 ? Math.floor(args[0]) : NaN },
    ceil: function (args) { return args.length === 1 ? Math.ceil(args[0]) : NaN },
    sin: function (args) { return args.length === 1 ? Math.sin(args[0]) : NaN },
    cos: function (args) { return args.length === 1 ? Math.cos(args[0]) : NaN },
    tan: function (args) { return args.length === 1 ? Math.tan(args[0]) : NaN },
    log: function (args) { return args.length === 1 ? (Math.log(args[0]) / Math.LN10) : NaN },
    ln: function (args) { return args.length === 1 ? Math.log(args[0]) : NaN },
    min: function (args) { return args.length >= 1 ? Math.min.apply(null, args) : NaN },
    max: function (args) { return args.length >= 1 ? Math.max.apply(null, args) : NaN },
}

const DATA_UNITS = {
    b: 1,
    kb: 1024,
    mb: 1024 * 1024,
    gb: 1024 * 1024 * 1024,
    tb: 1024 * 1024 * 1024 * 1024,
}

const DATA_LABELS = {
    b: "B",
    kb: "KB",
    mb: "MB",
    gb: "GB",
    tb: "TB",
}

const CONVERSION_RE = /^(-?\d+(?:\.\d+)?)\s*(px|rem|c|f|km|mi|kg|lb|b|kb|mb|gb|tb)\s+(?:to|in)\s+(px|rem|c|f|km|mi|kg|lb|b|kb|mb|gb|tb)$/i
const PCT_OF_RE = /^(.+?)\s*%\s+of\s+(.+)$/i
const FUNC_SIGNAL_RE = /\b(sqrt|abs|round|floor|ceil|sin|cos|tan|log|ln|min|max)\s*\(/i
const OP_SIGNAL_RE = /[+\-*/^%×÷]/

export function formatNumber(n) {
    if (typeof n !== "number" || !isFinite(n)) return ""
    if (Object.is(n, -0) || Math.abs(n) < 1e-15) return "0"
    const normalized = Number(n.toPrecision(12))
    if (Math.abs(normalized) >= 1e12 || (Math.abs(normalized) > 0 && Math.abs(normalized) < 1e-6)) {
        return String(normalized)
    }
    return String(normalized)
}

function tryConvert(expr) {
    const m = CONVERSION_RE.exec(expr)
    if (!m) return null
    const value = Number(m[1])
    if (!isFinite(value)) return null
    const from = m[2].toLowerCase()
    const to = m[3].toLowerCase()
    if (from === to) return null

    let result = NaN
    let unit = to

    if (from === "px" && to === "rem") result = value / 16
    else if (from === "rem" && to === "px") result = value * 16
    else if (from === "c" && to === "f") { result = value * 9 / 5 + 32; unit = "°F" }
    else if (from === "f" && to === "c") { result = (value - 32) * 5 / 9; unit = "°C" }
    else if (from === "km" && to === "mi") result = value * 0.621371192237334
    else if (from === "mi" && to === "km") result = value / 0.621371192237334
    else if (from === "kg" && to === "lb") result = value * 2.2046226218487757
    else if (from === "lb" && to === "kg") result = value / 2.2046226218487757
    else if (DATA_UNITS[from] && DATA_UNITS[to]) {
        result = value * DATA_UNITS[from] / DATA_UNITS[to]
        unit = DATA_LABELS[to]
    } else {
        return null
    }

    const formatted = formatNumber(result)
    if (!formatted) return null
    return {
        display: formatted + " " + unit,
        copyValue: formatted,
        expression: expr,
    }
}

function tokenize(src) {
    const tokens = []
    let i = 0
    while (i < src.length) {
        const ch = src[i]
        if (/\s/.test(ch)) {
            i++
            continue
        }
        if (ch === "×") { tokens.push({ type: "op", value: "*" }); i++; continue }
        if (ch === "÷") { tokens.push({ type: "op", value: "/" }); i++; continue }
        if ("+-*/^%".indexOf(ch) >= 0) {
            tokens.push({ type: "op", value: ch })
            i++
            continue
        }
        if (ch === "(") { tokens.push({ type: "lparen" }); i++; continue }
        if (ch === ")") { tokens.push({ type: "rparen" }); i++; continue }
        if (ch === ",") { tokens.push({ type: "comma" }); i++; continue }

        if (/[0-9.]/.test(ch)) {
            let j = i
            let sawDot = false
            while (j < src.length) {
                const c = src[j]
                if (c >= "0" && c <= "9") { j++; continue }
                if (c === "." && !sawDot) { sawDot = true; j++; continue }
                break
            }
            if (j < src.length && (src[j] === "e" || src[j] === "E")) {
                let k = j + 1
                if (k < src.length && (src[k] === "+" || src[k] === "-")) k++
                let sawExpDigit = false
                while (k < src.length && src[k] >= "0" && src[k] <= "9") {
                    sawExpDigit = true
                    k++
                }
                if (sawExpDigit) j = k
            }
            const rawNum = src.slice(i, j)
            if (rawNum === ".") return null
            const val = Number(rawNum)
            if (!isFinite(val)) return null
            tokens.push({ type: "num", value: val })
            i = j
            continue
        }

        if (/[a-zA-Z_]/.test(ch)) {
            let j = i
            while (j < src.length && /[a-zA-Z0-9_]/.test(src[j])) j++
            tokens.push({ type: "ident", value: src.slice(i, j).toLowerCase() })
            i = j
            continue
        }

        return null
    }
    return tokens
}

function isValueStart(tok) {
    if (!tok) return false
    return tok.type === "num" || tok.type === "ident" || tok.type === "lparen"
}

function parseMath(src) {
    const tokens = tokenize(src)
    if (!tokens || tokens.length === 0) return NaN
    let pos = 0

    function peek() {
        return pos < tokens.length ? tokens[pos] : null
    }

    function consume() {
        return tokens[pos++]
    }

    function parseExpr() {
        let left = parseTerm()
        let acc = left.value
        while (true) {
            const t = peek()
            if (!t || t.type !== "op" || (t.value !== "+" && t.value !== "-")) break
            consume()
            const right = parseTerm()
            if (right.isPercent) {
                acc = t.value === "+" ? acc + acc * right.value : acc - acc * right.value
            } else {
                acc = t.value === "+" ? acc + right.value : acc - right.value
            }
        }
        return { value: acc, isPercent: false }
    }

    function parseTerm() {
        let left = parseUnary()
        let isPct = left.isPercent
        let acc = left.value
        while (true) {
            const t = peek()
            if (!t || t.type !== "op") break
            if (t.value === "*" || t.value === "/") {
                consume()
                const right = parseUnary()
                acc = t.value === "*" ? acc * right.value : acc / right.value
                isPct = false
            } else if (t.value === "%" && isValueStart(tokens[pos + 1])) {
                consume()
                const right = parseUnary()
                acc = acc % right.value
                isPct = false
            } else {
                break
            }
        }
        return { value: acc, isPercent: isPct }
    }

    function parseUnary() {
        const t = peek()
        if (t && t.type === "op" && (t.value === "+" || t.value === "-")) {
            consume()
            const inner = parseUnary()
            return { value: t.value === "-" ? -inner.value : inner.value, isPercent: inner.isPercent }
        }
        return parsePower()
    }

    function parsePower() {
        const base = parsePostfix()
        const t = peek()
        if (t && t.type === "op" && t.value === "^") {
            consume()
            const exp = parseUnary()
            return { value: Math.pow(base.value, exp.value), isPercent: false }
        }
        return base
    }

    function parsePostfix() {
        let node = parsePrimary()
        while (true) {
            const t = peek()
            if (t && t.type === "op" && t.value === "%" && !isValueStart(tokens[pos + 1])) {
                consume()
                node = { value: node.value / 100, isPercent: true }
            } else {
                break
            }
        }
        return node
    }

    function parsePrimary() {
        const t = peek()
        if (!t) return { value: NaN, isPercent: false }

        if (t.type === "num") {
            consume()
            return { value: t.value, isPercent: false }
        }

        if (t.type === "lparen") {
            consume()
            const inner = parseExpr()
            const close = consume()
            if (!close || close.type !== "rparen") return { value: NaN, isPercent: false }
            return { value: inner.value, isPercent: false }
        }

        if (t.type === "ident") {
            consume()
            const next = peek()
            if (next && next.type === "lparen") {
                const fn = FUNCTIONS[t.value]
                if (!fn) return { value: NaN, isPercent: false }
                consume()
                const args = []
                if (peek() && peek().type !== "rparen") {
                    args.push(parseExpr().value)
                    while (peek() && peek().type === "comma") {
                        consume()
                        args.push(parseExpr().value)
                    }
                }
                const close = consume()
                if (!close || close.type !== "rparen") return { value: NaN, isPercent: false }
                return { value: fn(args), isPercent: false }
            }
            if (Object.prototype.hasOwnProperty.call(CONSTANTS, t.value)) {
                return { value: CONSTANTS[t.value], isPercent: false }
            }
            return { value: NaN, isPercent: false }
        }

        return { value: NaN, isPercent: false }
    }

    const res = parseExpr()
    if (pos !== tokens.length) return NaN
    return res.value
}

export function evaluate(rawInput) {
    if (typeof rawInput !== "string") return null
    const trimmed = rawInput.trim()
    if (!trimmed) return null

    const explicit = trimmed.charAt(0) === "="
    const expr = explicit ? trimmed.slice(1).trim() : trimmed
    if (!expr) return null

    const converted = tryConvert(expr)
    if (converted) return converted

    const pctMatch = PCT_OF_RE.exec(expr)
    if (pctMatch) {
        const pct = parseMath(pctMatch[1])
        const base = parseMath(pctMatch[2])
        const value = (pct / 100) * base
        const formatted = formatNumber(value)
        if (!formatted) return null
        return {
            display: formatted,
            copyValue: formatted,
            expression: expr,
        }
    }

    if (!explicit && !OP_SIGNAL_RE.test(expr) && !FUNC_SIGNAL_RE.test(expr)) {
        return null
    }

    const value = parseMath(expr)
    const formatted = formatNumber(value)
    if (!formatted) return null

    return {
        display: formatted,
        copyValue: formatted,
        expression: expr,
    }
}
