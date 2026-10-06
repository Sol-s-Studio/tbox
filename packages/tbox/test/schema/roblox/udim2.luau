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

-- UDim 과 같은 이름(minScale/maxScale/minOffset/maxOffset)은 두 축의 기본값이 된다
const shared = Type.UDim2({ maxScale = 1, minOffset = 0 })
Helper.expectOk(Def.runtimeConstraintChecker(shared, mockUDim2(1, 0, 0.5, 10)))
Helper.expectFail(
    Def.runtimeConstraintChecker(shared, mockUDim2(1.5, 0, 0, 0)),
    "x scale too big. maximum allowed x scale is 1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(shared, mockUDim2(0, 0, 1.5, 0)),
    "y scale too big. maximum allowed y scale is 1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(shared, mockUDim2(0, -1, 0, 0)),
    "x offset too small. minimum allowed x offset is 0"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(shared, mockUDim2(0, 0, 0, -1)),
    "y offset too small. minimum allowed y offset is 0"
)
-- 축별 이름을 함께 주면 그 축은 축별 이름이 이긴다. 나머지 축은 공용 이름을 따른다
const overridden = Type.UDim2({ maxScale = 1, maxYScale = 2, maxOffset = 100, maxXOffset = 50 })
Helper.expectOk(Def.runtimeConstraintChecker(overridden, mockUDim2(1, 50, 2, 100)))
Helper.expectFail(
    Def.runtimeConstraintChecker(overridden, mockUDim2(1.5, 0, 0, 0)),
    "x scale too big. maximum allowed x scale is 1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(overridden, mockUDim2(0, 0, 2.5, 0)),
    "y scale too big. maximum allowed y scale is 2"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(overridden, mockUDim2(0, 60, 0, 0)),
    "x offset too big. maximum allowed x offset is 50"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(overridden, mockUDim2(0, 0, 0, 101)),
    "y offset too big. maximum allowed y offset is 100"
)
-- 공용 이름으로 준 경계도 NaN 거부 정책을 따른다
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.UDim2({ maxScale = 1 }), mockUDim2(0, 0, 0 / 0, 0)),
    "y scale must not be nan"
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

-- 모순된 경계 옵션은 만드는 시점에 거부한다 (agy regress2 NEW-03/04)
Helper.expectError(function()
    Type.UDim2({ minXScale = 1, maxXScale = 0 })
end, "minXScale must not be greater than maxXScale, but got minXScale = 1 and maxXScale = 0")
Helper.expectError(function()
    Type.UDim2({ minScale = 1, maxYScale = 0 })
end, "minYScale must not be greater than maxYScale, but got minYScale = 1 and maxYScale = 0")
Helper.expectError(function()
    Type.UDim2({ minXOffset = 7, maxOffset = 3 })
end, "minXOffset must not be greater than maxXOffset, but got minXOffset = 7 and maxXOffset = 3")

return true
