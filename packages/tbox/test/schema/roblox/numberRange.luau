--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/numberRange")
const Util = require("../../../src/util")

Helper.expectFail(Type:runtimeTypeCheck(Type.NumberRange(), 123), "NumberRange expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.NumberRange()), "NumberRange")
Helper.expectEqual(Type:format(Type.NumberRange()), "TNumberRange")

const schema = Type.NumberRange({ min = 0, max = 10, minSpan = 1, maxSpan = 5, disallowEmpty = true })

Helper.expectOk(Def.runtimeConstraintChecker(schema, { Min = 1, Max = 4 }))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Min = 5, Max = 5 }),
    "NumberRange must not be empty. Min and Max must not be equal"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Min = 1, Max = 11 }),
    "NumberRange.Max too big. maximum allowed value is 10"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Min = -1, Max = 1 }),
    "NumberRange.Min too small. minimum allowed value is 0"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Min = 1, Max = 7 }),
    "NumberRange too wide. maximum allowed span (Max - Min) is 5"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Min = 1, Max = 1.5 }),
    "NumberRange too narrow. minimum allowed span (Max - Min) is 1"
)

-- 실제 Min/Max 는 float32 로 저장된다 (NumberRange.new(0, 0.1).Max == 0.10000000149011612). 경계를 float32 로
-- 맞춰 비교하므로 경계값으로 만든 범위는 통과하고, float32 로 한 칸 위인 값은 거부된다
const tight = Type.NumberRange({ min = 0.1, max = 0.1 })
Helper.expectOk(Def.runtimeConstraintChecker(tight, { Min = Util.toFloat32(0.1), Max = Util.toFloat32(0.1) }))
Helper.expectFail(
    Def.runtimeConstraintChecker(tight, { Min = Util.toFloat32(0.1), Max = Util.toFloat32(0.1) + 1e-8 }),
    "NumberRange.Max too big. maximum allowed value is 0.1"
)

-- NaN 과의 비교는 항상 거짓이라 경계를 그대로 통과했었다. 그 필드를 비교하는 옵션이 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.NumberRange({ min = 0 }), { Min = nan, Max = 1 }),
    "NumberRange.Min must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.NumberRange({ max = 10 }), { Min = 0, Max = nan }),
    "NumberRange.Max must not be nan"
)
-- 폭(Max - Min)은 양 끝 모두에 의존하므로 폭 경계만 있어도 Min, Max 를 모두 본다
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.NumberRange({ maxSpan = 5 }), { Min = nan, Max = 1 }),
    "NumberRange.Min must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.NumberRange({ minSpan = 1 }), { Min = 0, Max = nan }),
    "NumberRange.Max must not be nan"
)
-- 경계가 없는 필드의 NaN 은 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Def.runtimeConstraintChecker(Type.NumberRange({ min = 0 }), { Min = 0, Max = nan }))
Helper.expectOk(Def.runtimeConstraintChecker(Type.NumberRange(), { Min = nan, Max = nan }))

-- 실제 값은 float32 로 저장된다. 경계값 그 자체로 만든 값의 크기는 toFloat32(경계) 와 같으므로 통과해야 하고
-- (예전에는 64비트 경계와 비교해 반대편에 놓였다), float32 로 한 칸 바깥이면 거부해야 한다
Helper.expectOk(
    Def.runtimeConstraintChecker(Type.NumberRange({ maxSpan = 0.1 }), { Min = 0, Max = Util.toFloat32(0.1) })
)
Helper.expectOk(
    Def.runtimeConstraintChecker(Type.NumberRange({ minSpan = 2.3 }), { Min = 0, Max = Util.toFloat32(2.3) })
)

return true
