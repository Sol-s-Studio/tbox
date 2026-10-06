--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/udim")

Helper.expectFail(Type:runtimeTypeCheck(Type.UDim(), 123), "UDim expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.UDim()), "UDim")
Helper.expectEqual(Type:format(Type.UDim()), "TUDim")

const function mockUDim(scale: number, offset: number)
    return { Scale = scale, Offset = offset }
end

const scaleOnly = Type.UDim({ scaleOnly = true })
Helper.expectOk(Def.runtimeConstraintChecker(scaleOnly, mockUDim(0.5, 0)))
Helper.expectFail(
    Def.runtimeConstraintChecker(scaleOnly, mockUDim(0.5, 10)),
    "offset must be zero when scaleOnly is set, but got 10"
)

const offsetOnly = Type.UDim({ offsetOnly = true })
Helper.expectOk(Def.runtimeConstraintChecker(offsetOnly, mockUDim(0, 10)))
Helper.expectFail(
    Def.runtimeConstraintChecker(offsetOnly, mockUDim(0.5, 10)),
    "scale must be zero when offsetOnly is set, but got 0.5"
)

-- 둘을 함께 켜면 UDim(0, 0) 만 통과하는 모순된 조합이라 만드는 시점에 거부한다
Helper.expectError(function()
    Type.UDim({ scaleOnly = true, offsetOnly = true })
end, "scaleOnly and offsetOnly cannot be used together")

const integerOffsetOnly = Type.UDim({ integerOffsetOnly = true })
Helper.expectFail(
    Def.runtimeConstraintChecker(integerOffsetOnly, mockUDim(0, 1.5)),
    "offset must be an integer, but got 1.5"
)

const bounded = Type.UDim({ minScale = 0, maxScale = 1, minOffset = 0, maxOffset = 100 })
Helper.expectFail(Def.runtimeConstraintChecker(bounded, mockUDim(1.5, 0)), "scale too big. maximum allowed scale is 1")
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockUDim(-0.5, 0)),
    "scale too small. minimum allowed scale is 0"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockUDim(0, 200)),
    "offset too big. maximum allowed offset is 100"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockUDim(0, -1)),
    "offset too small. minimum allowed offset is 0"
)

-- NaN 과의 비교는 항상 거짓이라 경계를 그대로 통과했었다. 그 필드에 경계가 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(Def.runtimeConstraintChecker(bounded, mockUDim(nan, 0)), "scale must not be nan")
Helper.expectFail(Def.runtimeConstraintChecker(Type.UDim({ maxScale = 1 }), mockUDim(nan, 0)), "scale must not be nan")
Helper.expectFail(Def.runtimeConstraintChecker(bounded, mockUDim(0, nan)), "offset must not be nan")
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.UDim({ minOffset = 0 }), mockUDim(0, nan)),
    "offset must not be nan"
)
-- 경계가 없는 필드의 NaN 은 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Def.runtimeConstraintChecker(Type.UDim({ maxScale = 1 }), mockUDim(0, nan)))
Helper.expectOk(Def.runtimeConstraintChecker(Type.UDim(), mockUDim(nan, nan)))

-- 모순된 경계 옵션은 만드는 시점에 거부한다 (agy regress2 NEW-03/04)
Helper.expectError(function()
    Type.UDim({ minScale = 1, maxScale = 0 })
end, "minScale must not be greater than maxScale, but got minScale = 1 and maxScale = 0")
Helper.expectError(function()
    Type.UDim({ minOffset = 10, maxOffset = -10 })
end, "minOffset must not be greater than maxOffset, but got minOffset = 10 and maxOffset = -10")

return true
