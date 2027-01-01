import test from "node:test"
import assert from "node:assert/strict"
import { evaluate, formatNumber } from "../quickshell/services/calculator.mjs"

test("formatNumber strips floating-point noise and normalizes -0", () => {
    assert.equal(formatNumber(0.1 + 0.2), "0.3")
    assert.equal(formatNumber(-0), "0")
    assert.equal(formatNumber(Infinity), "")
    assert.equal(formatNumber(NaN), "")
})

test("evaluate handles arithmetic precedence, powers, unary signs, and unicode operators", () => {
    assert.equal(evaluate("2 + 3 * 4").display, "14")
    assert.equal(evaluate("(2 + 3) * 4").display, "20")
    assert.equal(evaluate("2 ^ 3 ^ 2").display, "512")
    assert.equal(evaluate("-5 + 3").display, "-2")
    assert.equal(evaluate("0.1 + 0.2").display, "0.3")
    assert.equal(evaluate("12 × 3 ÷ 4").display, "9")
    assert.equal(evaluate("10 % 3").display, "1")
})

test("evaluate handles percentages and 'of' phrases", () => {
    assert.equal(evaluate("18% of 2450").display, "441")
    assert.equal(evaluate("2450 + 18%").display, "2891")
    assert.equal(evaluate("200 - 25%").display, "150")
    assert.equal(evaluate("50% * 80").display, "40")
})

test("evaluate handles functions and explicit constants", () => {
    assert.equal(evaluate("sqrt(144)").display, "12")
    assert.equal(evaluate("round(3.6)").display, "4")
    assert.equal(evaluate("max(4, 9, 2)").display, "9")
    assert.equal(evaluate("= pi").display, "3.14159265359")
    assert.equal(evaluate("= 42").display, "42")
})

test("evaluate handles unit conversions", () => {
    assert.deepEqual(evaluate("128 px to rem"), {
        display: "8 rem",
        copyValue: "8",
        expression: "128 px to rem",
    })
    assert.equal(evaluate("2 rem in px").display, "32 px")
    assert.equal(evaluate("100 c to f").display, "212 °F")
    assert.equal(evaluate("32 f to c").display, "0 °C")
    assert.equal(evaluate("10 km to mi").display, "6.21371192237 mi")
    assert.equal(evaluate("2 gb to mb").display, "2048 MB")
})

test("evaluate returns null for plain searches and invalid expressions", () => {
    for (const input of ["", "   ", "firefox", "gimp", "2024", "pi", "e", "10 / 0", "2 +", "10 px to px", "foo(1)"]) {
        assert.equal(evaluate(input), null, `expected null for ${JSON.stringify(input)}`)
    }
})
