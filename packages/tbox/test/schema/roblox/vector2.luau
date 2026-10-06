--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
-- 제약 검사기는 Roblox 전역 없이 직접 확인해야 하므로 모듈을 바로 가져온다 (repo CLAUDE.md 참고)
const Def = require("../../../src/schema/roblox/vector2")
const Util = require("../../../src/util")

Helper.expectFail(Type:runtimeTypeCheck(Type.Vector2(), 123), "Vector2 expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.Vector2()), "Vector2")
Helper.expectEqual(Type:format(Type.Vector2()), "TVector2")

-- Vector2 값의 프로퍼티 모양만 흉내낸 목(mock) 테이블
const function mockVector2(x: number, y: number)
    return { X = x, Y = y, Magnitude = math.sqrt(x * x + y * y) }
end

const schema = Type.Vector2({ maxMagnitude = 10, minMagnitude = 1 })

Helper.expectOk(Def.runtimeConstraintChecker(schema, mockVector2(3, 4)))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockVector2(100, 0)),
    "vector too long. maximum allowed magnitude is 10"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockVector2(0.1, 0)),
    "vector too short. minimum allowed magnitude is 1"
)

const strict = Type.Vector2({ integerOnly = true, notNan = true })
Helper.expectOk(Def.runtimeConstraintChecker(strict, mockVector2(1, 4)))
Helper.expectFail(
    Def.runtimeConstraintChecker(strict, mockVector2(1.5, 4)),
    "x component must be an integer, but got 1.5"
)
Helper.expectFail(Def.runtimeConstraintChecker(strict, mockVector2(0 / 0, 4)), "x component must not be nan")

const bounded = Type.Vector2({ min = mockVector2(0, 0) :: any, max = mockVector2(10, 10) :: any })
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockVector2(11, 0)),
    "x value too big. maximum allowed x value is 10"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(bounded, mockVector2(-1, 0)),
    "x value too small. minimum allowed x value is 0"
)

-- NaN 성분은 magnitude/성분 비교를 그대로 통과했었다. 범위가 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(Def.runtimeConstraintChecker(bounded, mockVector2(nan, 0)), "x component must not be nan")
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector2({ max = mockVector2(10, 10) :: any }), mockVector2(0, nan)),
    "y component must not be nan"
)
Helper.expectFail(Def.runtimeConstraintChecker(schema, mockVector2(0, nan)), "y component must not be nan")
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector2({ minMagnitude = 1 }), mockVector2(nan, 0)),
    "x component must not be nan"
)
-- 범위가 없으면 NaN 도 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Def.runtimeConstraintChecker(Type.Vector2(), mockVector2(nan, nan)))

-- 실제 값은 float32 로 저장된다. 경계값 그 자체로 만든 값의 크기는 toFloat32(경계) 와 같으므로 통과해야 하고
-- (예전에는 64비트 경계와 비교해 반대편에 놓였다), float32 로 한 칸 바깥이면 거부해야 한다
Helper.expectOk(Def.runtimeConstraintChecker(Type.Vector2({ maxMagnitude = 0.1 }), mockVector2(Util.toFloat32(0.1), 0)))
Helper.expectOk(Def.runtimeConstraintChecker(Type.Vector2({ minMagnitude = 2.3 }), mockVector2(0, Util.toFloat32(2.3))))

-- notInf 는 범위 없이도 무한대 성분을 거부한다
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector2({ notInf = true }), mockVector2(math.huge, 0)),
    "x component must not be inf"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector2({ notInf = true }), mockVector2(0, -math.huge)),
    "y component must not be inf"
)
Helper.expectOk(Def.runtimeConstraintChecker(Type.Vector2({ notInf = true }), mockVector2(1, 2)))
Helper.expectOk(Def.runtimeConstraintChecker(Type.Vector2(), mockVector2(math.huge, 0)))

-- float32 로 한 칸 바깥은 거부한다
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.Vector2({ maxMagnitude = 0.1 }), mockVector2(Util.toFloat32(0.1) + 1e-8, 0)),
    "vector too long. maximum allowed magnitude is 0.1"
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다 (agy regress2 NEW-03/04)
Helper.expectError(function()
    Type.Vector2({ minMagnitude = 5, maxMagnitude = 1 })
end, "minMagnitude must not be greater than maxMagnitude, but got minMagnitude = 5 and maxMagnitude = 1")
Helper.expectError(function()
    Type.Vector2({ min = { X = 3, Y = 0 } :: any, max = { X = 1, Y = 0 } :: any })
end, "min.x must not be greater than max.x, but got min.x = 3 and max.x = 1")

-- 크기/길이 경계는 음수일 수 없다 (agy regress3 RISK-01)
Helper.expectError(function()
    Type.Vector2({ maxMagnitude = -1 })
end, "maxMagnitude must be non-negative, but got -1")

return true
