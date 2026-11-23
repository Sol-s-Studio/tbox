--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Util = require("../../../src/util")

Helper.expectFail(Type.NumberRange():checkType(123), "NumberRange expected, but got number")
Helper.expectEqual(Type.NumberRange():luau(), "NumberRange")
Helper.expectEqual(Type.NumberRange():format(), "TNumberRange")

const schema = Type.NumberRange({ min = 0, max = 10, minSpan = 1, maxSpan = 5, nonEmptyOnly = true })

Helper.expectOk(schema:checkConstraints({ Min = 1, Max = 4 }))
Helper.expectFail(
    schema:checkConstraints({ Min = 5, Max = 5 }),
    "range must not be empty. min and max must not be equal"
)
Helper.expectFail(schema:checkConstraints({ Min = 1, Max = 11 }), "max too big. maximum allowed max is 10")
Helper.expectFail(schema:checkConstraints({ Min = -1, Max = 1 }), "min too small. minimum allowed min is 0")
Helper.expectFail(
    schema:checkConstraints({ Min = 1, Max = 7 }),
    "range too wide. maximum allowed span (max - min) is 5"
)
Helper.expectFail(
    schema:checkConstraints({ Min = 1, Max = 1.5 }),
    "range too narrow. minimum allowed span (max - min) is 1"
)

-- 실제 Min/Max 는 float32 로 저장된다 (NumberRange.new(0, 0.1).Max == 0.10000000149011612). 경계를 float32 로
-- 맞춰 비교하므로 경계값으로 만든 범위는 통과하고, float32 로 한 칸 위인 값은 거부된다
const tight = Type.NumberRange({ min = 0.1, max = 0.1 })
Helper.expectOk(tight:checkConstraints({ Min = Util.toFloat32(0.1), Max = Util.toFloat32(0.1) }))
Helper.expectFail(
    tight:checkConstraints({ Min = Util.toFloat32(0.1), Max = Util.toFloat32(0.1) + 1e-8 }),
    "max too big. maximum allowed max is 0.1"
)

-- NaN 과의 비교는 항상 거짓이라 경계를 그대로 통과했었다. 그 필드를 비교하는 옵션이 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(Type.NumberRange({ min = 0 }):checkConstraints({ Min = nan, Max = 1 }), "min must not be nan")
Helper.expectFail(Type.NumberRange({ max = 10 }):checkConstraints({ Min = 0, Max = nan }), "max must not be nan")
-- 폭(Max - Min)은 양 끝 모두에 의존하므로 폭 경계만 있어도 Min, Max 를 모두 본다
Helper.expectFail(Type.NumberRange({ maxSpan = 5 }):checkConstraints({ Min = nan, Max = 1 }), "min must not be nan")
Helper.expectFail(Type.NumberRange({ minSpan = 1 }):checkConstraints({ Min = 0, Max = nan }), "max must not be nan")
-- 경계가 없는 필드의 NaN 은 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Type.NumberRange({ min = 0 }):checkConstraints({ Min = 0, Max = nan }))
Helper.expectOk(Type.NumberRange():checkConstraints({ Min = nan, Max = nan }))

-- 실제 값은 float32 로 저장된다. 경계값 그 자체로 만든 값의 크기는 toFloat32(경계) 와 같으므로 통과해야 하고
-- (64비트 경계와 비교하면 반대편에 놓인다), float32 로 한 칸 바깥이면 거부해야 한다
Helper.expectOk(Type.NumberRange({ maxSpan = 0.1 }):checkConstraints({ Min = 0, Max = Util.toFloat32(0.1) }))
Helper.expectOk(Type.NumberRange({ minSpan = 2.3 }):checkConstraints({ Min = 0, Max = Util.toFloat32(2.3) }))

-- float32 로 한 칸 바깥(경계보다 큰 값)은 거부한다
Helper.expectFail(
    Type.NumberRange({ maxSpan = 0.1 }):checkConstraints({ Min = 0, Max = Util.toFloat32(0.1) + 1e-8 }),
    "range too wide. maximum allowed span (max - min) is 0.1"
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다
-- Ref: docs/code-review-2026-10-05.md agy regress2 NEW-03/04
Helper.expectError(function()
    Type.NumberRange({ min = 5, max = 1 })
end, "min must not be greater than max, but got min = 5 and max = 1")
Helper.expectError(function()
    Type.NumberRange({ minSpan = 5, maxSpan = 1 })
end, "minSpan must not be greater than maxSpan, but got minSpan = 5 and maxSpan = 1")

-- 크기/길이 경계는 음수일 수 없다
-- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
Helper.expectError(function()
    Type.NumberRange({ maxSpan = -1 })
end, "maxSpan must be non-negative, but got -1")
Helper.expectError(function()
    Type.NumberRange({ minSpan = -1 })
end, "minSpan must be non-negative, but got -1")

return true
