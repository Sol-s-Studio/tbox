--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/udim2")

Helper.expectFail(Type:runtimeTypeCheck(Type.UDim2(), 123), "UDim2 expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.UDim2()), "UDim2")
Helper.expectEqual(Type:format(Type.UDim2()), "TUDim2")

const function mockUDim(scale: number, offset: number)
    return { Scale = scale, Offset = offset }
end

const function mockUDim2(xScale: number, xOffset: number, yScale: number, yOffset: number)
    return { X = mockUDim(xScale, xOffset), Y = mockUDim(yScale, yOffset) }
end

const schema = Type.UDim2({ maxXScale = 1, minYOffset = 0, maxYOffset = 100 })

Helper.expectOk(Def.runtimeConstraintChecker(schema, mockUDim2(0.5, 0, 0, 50)))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockUDim2(1.5, 0, 0, 0)),
    "x scale too big. maximum allowed x scale is 1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockUDim2(0, 0, 0, 200)),
    "y offset too big. maximum allowed y offset is 100"
)

const scaleOnly = Type.UDim2({ scaleOnly = true })
Helper.expectFail(
    Def.runtimeConstraintChecker(scaleOnly, mockUDim2(0.5, 10, 0, 0)),
    "x offset must be zero when scaleOnly is set, but got 10"
)

-- 둘을 함께 켜면 UDim2(0, 0, 0, 0) 만 통과하는 모순된 조합이라 만드는 시점에 거부한다
Helper.expectError(function()
    Type.UDim2({ scaleOnly = true, offsetOnly = true })
end, "scaleOnly and offsetOnly cannot be used together")

-- NaN 과의 비교는 항상 거짓이라 경계를 그대로 통과했었다. 그 축의 그 필드에 경계가 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(Def.runtimeConstraintChecker(schema, mockUDim2(nan, 0, 0, 0)), "x scale must not be nan")
Helper.expectFail(Def.runtimeConstraintChecker(schema, mockUDim2(0, 0, 0, nan)), "y offset must not be nan")
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.UDim2({ minYScale = 0 }), mockUDim2(0, 0, nan, 0)),
    "y scale must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.UDim2({ maxXOffset = 100 }), mockUDim2(0, nan, 0, 0)),
    "x offset must not be nan"
)
-- 경계가 없는 축/필드의 NaN 은 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Def.runtimeConstraintChecker(Type.UDim2({ maxXScale = 1 }), mockUDim2(0, nan, nan, nan)))
Helper.expectOk(Def.runtimeConstraintChecker(Type.UDim2(), mockUDim2(nan, nan, nan, nan)))

return true
