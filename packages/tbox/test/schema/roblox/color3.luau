--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/color3")

Helper.expectFail(Type:runtimeTypeCheck(Type.Color3(), 123), "Color3 expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.Color3()), "Color3")
Helper.expectEqual(Type:format(Type.Color3()), "TColor3")

const function mockColor3(r: number, g: number, b: number)
    return { R = r, G = g, B = b }
end

const schema = Type.Color3({ clampedOnly = true, notNan = true })

Helper.expectOk(Def.runtimeConstraintChecker(schema, mockColor3(0.5, 0.5, 0.5)))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockColor3(1.5, 0, 0)),
    "color components must be within 0 and 1"
)
Helper.expectFail(Def.runtimeConstraintChecker(schema, mockColor3(0 / 0, 0, 0)), "r component must not be nan")

const bounded = Type.Color3({ min = mockColor3(0, 0, 0) :: any, max = mockColor3(0.5, 0.5, 0.5) :: any })
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockColor3(0.9, 0, 0)),
    "r value too big. maximum allowed r value is 0.5"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockColor3(-0.1, 0, 0)),
    "r value too small. minimum allowed r value is 0"
)

-- NaN 과의 비교는 항상 거짓이라 범위 검사를 그대로 통과했었다. 범위가 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(Def.runtimeConstraintChecker(bounded, mockColor3(0, nan, 0)), "g component must not be nan")
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Color3({ max = mockColor3(0.5, 0.5, 0.5) :: any }), mockColor3(nan, 0, 0)),
    "r component must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Color3({ min = mockColor3(0, 0, 0) :: any }), mockColor3(0, 0, nan)),
    "b component must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Color3({ clampedOnly = true }), mockColor3(0, 0, nan)),
    "b component must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Color3({ clampedOnly = true }), mockColor3(0, 0, -0.1)),
    "color components must be within 0 and 1"
)
-- 범위가 없으면 NaN 도 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Def.runtimeConstraintChecker(Type.Color3(), mockColor3(nan, nan, nan)))

return true
