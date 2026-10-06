--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/vector3")
const Util = require("../../../src/util")

Helper.expectFail(Type:runtimeTypeCheck(Type.Vector3(), 123), "Vector3 expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.Vector3()), "Vector3")
Helper.expectEqual(Type:format(Type.Vector3()), "TVector3")

const function mockVector3(x: number, y: number, z: number)
    return { X = x, Y = y, Z = z, Magnitude = math.sqrt(x * x + y * y + z * z) }
end

const schema = Type.Vector3({ maxMagnitude = 10, minMagnitude = 1 })

Helper.expectOk(Def.runtimeConstraintChecker(schema, mockVector3(1, 2, 2)))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockVector3(100, 0, 0)),
    "vector too long. maximum allowed magnitude is 10"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockVector3(0.1, 0, 0)),
    "vector too short. minimum allowed magnitude is 1"
)

const strict = Type.Vector3({ integerOnly = true, notNan = true })
Helper.expectOk(Def.runtimeConstraintChecker(strict, mockVector3(1, 2, 2)))
Helper.expectFail(
    Def.runtimeConstraintChecker(strict, mockVector3(1.5, 2, 2)),
    "x component must be an integer, but got 1.5"
)
Helper.expectFail(Def.runtimeConstraintChecker(strict, mockVector3(0 / 0, 2, 2)), "x component must not be nan")

const bounded = Type.Vector3({ min = mockVector3(0, 0, 0) :: any, max = mockVector3(10, 10, 10) :: any })
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockVector3(11, 0, 0)),
    "x value too big. maximum allowed x value is 10"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockVector3(-1, 0, 0)),
    "x value too small. minimum allowed x value is 0"
)

-- NaN 성분은 magnitude/성분 비교를 그대로 통과했었다. 범위가 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(Def.runtimeConstraintChecker(bounded, mockVector3(nan, 0, 0)), "x component must not be nan")
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector3({ min = mockVector3(0, 0, 0) :: any }), mockVector3(0, 0, nan)),
    "z component must not be nan"
)
Helper.expectFail(Def.runtimeConstraintChecker(schema, mockVector3(0, nan, 0)), "y component must not be nan")
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector3({ maxMagnitude = 10 }), mockVector3(0, 0, nan)),
    "z component must not be nan"
)
-- 범위가 없으면 NaN 도 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Def.runtimeConstraintChecker(Type.Vector3(), mockVector3(nan, nan, nan)))

-- 실제 값은 float32 로 저장된다. 경계값 그 자체로 만든 값의 크기는 toFloat32(경계) 와 같으므로 통과해야 하고
-- (예전에는 64비트 경계와 비교해 반대편에 놓였다), float32 로 한 칸 바깥이면 거부해야 한다
Helper.expectOk(
    Def.runtimeConstraintChecker(Type.Vector3({ maxMagnitude = 0.1 }), mockVector3(0, Util.toFloat32(0.1), 0))
)
Helper.expectOk(
    Def.runtimeConstraintChecker(Type.Vector3({ minMagnitude = 2.3 }), mockVector3(0, 0, Util.toFloat32(2.3)))
)

-- notInf 는 범위 없이도 무한대 성분을 거부한다
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector3({ notInf = true }), mockVector3(0, 0, math.huge)),
    "z component must not be inf"
)
Helper.expectOk(Def.runtimeConstraintChecker(Type.Vector3({ notInf = true }), mockVector3(1, 2, 3)))
Helper.expectOk(Def.runtimeConstraintChecker(Type.Vector3(), mockVector3(math.huge, 0, 0)))

-- float32 로 한 칸 바깥은 거부한다
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector3({ maxMagnitude = 0.1 }), mockVector3(0, Util.toFloat32(0.1) + 1e-8, 0)),
    "vector too long. maximum allowed magnitude is 0.1"
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다 (agy regress2 NEW-03/04)
Helper.expectError(function()
    Type.Vector3({ minMagnitude = 5, maxMagnitude = 1 })
end, "minMagnitude must not be greater than maxMagnitude, but got minMagnitude = 5 and maxMagnitude = 1")
Helper.expectError(function()
    Type.Vector3({ min = { X = 0, Y = 0, Z = 4 } :: any, max = { X = 1, Y = 1, Z = 2 } :: any })
end, "min.z must not be greater than max.z, but got min.z = 4 and max.z = 2")

-- 크기/길이 경계는 음수일 수 없다 (agy regress3 RISK-01)
Helper.expectError(function()
    Type.Vector3({ maxMagnitude = -1 })
end, "maxMagnitude must be non-negative, but got -1")

return true
