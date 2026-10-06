--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/region3")

Helper.expectFail(Type:runtimeTypeCheck(Type.Region3(), 123), "Region3 expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.Region3()), "Region3")
Helper.expectEqual(Type:format(Type.Region3()), "TRegion3")

const function mockRegion3(x: number, y: number, z: number)
    return { Size = { X = x, Y = y, Z = z } }
end

const schema = Type.Region3({
    minSize = mockRegion3(1, 1, 1).Size :: any,
    maxSize = mockRegion3(10, 10, 10).Size :: any,
    maxVolume = 500,
})

Helper.expectOk(Def.runtimeConstraintChecker(schema, mockRegion3(5, 5, 5)))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockRegion3(20, 5, 5)),
    "size.x too big. maximum allowed size.x value is 10"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockRegion3(0.5, 5, 5)),
    "size.x too small. minimum allowed size.x value is 1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockRegion3(9, 9, 9)),
    "volume too big. maximum allowed volume is 500"
)
-- 실제 Region3 는 뒤집힌 모서리를 음수 Size 로 저장한다 (Region3.new((5,0,0), (0,5,5)).Size == (-5, 5, 5)).
-- 크기(절댓값)로 비교해야 뒤집힌 큰 영역이 maxSize 를 빠져나가지 않고, 충분히 큰 영역이 minSize 에서 거부되지 않는다
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockRegion3(-1000, 5, 5)),
    "size.x too big. maximum allowed size.x value is 10"
)
Helper.expectOk(Def.runtimeConstraintChecker(schema, mockRegion3(-5, 5, 5)))
-- 실제 Region3 는 뒤집힌 모서리를 음수 Size 로 저장한다. 음수 축이 홀수 개여도 부피는 크기로 비교해야 한다
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Region3({ maxVolume = 500 }), mockRegion3(-1000, 1000, 1000)),
    "volume too big. maximum allowed volume is 500"
)

-- NaN 과의 비교는 항상 거짓이라 경계를 그대로 통과했었다. 경계를 하나라도 지정하면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.Region3({ maxSize = mockRegion3(10, 10, 10).Size :: any }),
        mockRegion3(nan, 5, 5)
    ),
    "size.x must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Region3({ minSize = mockRegion3(1, 1, 1).Size :: any }), mockRegion3(5, nan, 5)),
    "size.y must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Region3({ maxVolume = 500 }), mockRegion3(5, 5, nan)),
    "size.z must not be nan"
)
-- 경계가 없으면 NaN 도 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Def.runtimeConstraintChecker(Type.Region3(), mockRegion3(nan, nan, nan)))

-- 크기로 비교하므로 경계도 음이 아니어야 한다 (음수 경계는 모든 영역을 거부하거나 아무것도 막지 못한다)
Helper.expectError(function()
    Type.Region3({ maxSize = mockRegion3(-10, 10, 10).Size :: any })
end, "maxSize components must be non-negative, but got (-10, 10, 10)")
Helper.expectError(function()
    Type.Region3({ maxVolume = -100 })
end, "maxVolume must be non-negative, but got -100")
Helper.expectError(function()
    Type.Region3({ minSize = mockRegion3(5, 1, 1).Size :: any, maxSize = mockRegion3(1, 1, 1).Size :: any })
end, "minSize.x must not be greater than maxSize.x, but got minSize.x = 5 and maxSize.x = 1")

-- 각 축은 NaN 이 아니어도 0 * inf 로 부피만 NaN 이 될 수 있다 (agy regress3 BUG-04)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Region3({ maxVolume = 500 }), mockRegion3(0, math.huge, 5)),
    "volume must not be nan"
)

return true
