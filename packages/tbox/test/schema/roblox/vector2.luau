--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
-- 제약 검사기는 Roblox 전역 없이 직접 확인해야 하므로 모듈을 바로 가져온다 (repo CLAUDE.md 참고)
const Util = require("../../../src/util")

Helper.expectFail(Type.Vector2():checkType(123), "Vector2 expected, but got number")
Helper.expectEqual(Type.Vector2():luau(), "Vector2")
Helper.expectEqual(Type.Vector2():format(), "TVector2")

-- Vector2 값의 프로퍼티 모양만 흉내낸 목(mock) 테이블
const function mockVector2(x: number, y: number)
    return { X = x, Y = y, Magnitude = math.sqrt(x * x + y * y) }
end

const schema = Type.Vector2({ maxMagnitude = 10, minMagnitude = 1 })

Helper.expectOk(schema:checkConstraints(mockVector2(3, 4)))
Helper.expectFail(schema:checkConstraints(mockVector2(100, 0)), "vector too long. maximum allowed magnitude is 10")
Helper.expectFail(schema:checkConstraints(mockVector2(0.1, 0)), "vector too short. minimum allowed magnitude is 1")

const strict = Type.Vector2({ integerOnly = true, notNan = true })
Helper.expectOk(strict:checkConstraints(mockVector2(1, 4)))
Helper.expectFail(strict:checkConstraints(mockVector2(1.5, 4)), "x component must be an integer, but got 1.5")
Helper.expectFail(strict:checkConstraints(mockVector2(0 / 0, 4)), "x component must not be nan")

const bounded = Type.Vector2({ min = mockVector2(0, 0) :: any, max = mockVector2(10, 10) :: any })
Helper.expectFail(bounded:checkConstraints(mockVector2(11, 0)), "x value too big. maximum allowed x value is 10")
Helper.expectFail(bounded:checkConstraints(mockVector2(-1, 0)), "x value too small. minimum allowed x value is 0")

-- NaN 성분은 magnitude/성분 비교를 그대로 통과했었다. 범위가 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(bounded:checkConstraints(mockVector2(nan, 0)), "x component must not be nan")
Helper.expectFail(
    Type.Vector2({ max = mockVector2(10, 10) :: any }):checkConstraints(mockVector2(0, nan)),
    "y component must not be nan"
)
Helper.expectFail(schema:checkConstraints(mockVector2(0, nan)), "y component must not be nan")
Helper.expectFail(
    Type.Vector2({ minMagnitude = 1 }):checkConstraints(mockVector2(nan, 0)),
    "x component must not be nan"
)
-- 범위가 없으면 NaN 도 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Type.Vector2():checkConstraints(mockVector2(nan, nan)))

-- 실제 값은 float32 로 저장된다. 경계값 그 자체로 만든 값의 크기는 toFloat32(경계) 와 같으므로 통과해야 하고
-- (64비트 경계와 비교하면 반대편에 놓인다), float32 로 한 칸 바깥이면 거부해야 한다
Helper.expectOk(Type.Vector2({ maxMagnitude = 0.1 }):checkConstraints(mockVector2(Util.toFloat32(0.1), 0)))
Helper.expectOk(Type.Vector2({ minMagnitude = 2.3 }):checkConstraints(mockVector2(0, Util.toFloat32(2.3))))

-- notInf 는 범위 없이도 무한대 성분을 거부한다
Helper.expectFail(
    Type.Vector2({ notInf = true }):checkConstraints(mockVector2(math.huge, 0)),
    "x component must not be inf"
)
Helper.expectFail(
    Type.Vector2({ notInf = true }):checkConstraints(mockVector2(0, -math.huge)),
    "y component must not be inf"
)
Helper.expectOk(Type.Vector2({ notInf = true }):checkConstraints(mockVector2(1, 2)))
Helper.expectOk(Type.Vector2():checkConstraints(mockVector2(math.huge, 0)))

-- float32 로 한 칸 바깥은 거부한다
Helper.expectFail(
    Type.Vector2({ maxMagnitude = 0.1 }):checkConstraints(mockVector2(Util.toFloat32(0.1) + 1e-8, 0)),
    "vector too long. maximum allowed magnitude is 0.1"
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다
-- Ref: docs/code-review-2026-10-05.md agy regress2 NEW-03/04
Helper.expectError(function()
    Type.Vector2({ minMagnitude = 5, maxMagnitude = 1 })
end, "minMagnitude must not be greater than maxMagnitude, but got minMagnitude = 5 and maxMagnitude = 1")
Helper.expectError(function()
    Type.Vector2({ min = { X = 3, Y = 0 } :: any, max = { X = 1, Y = 0 } :: any })
end, "min.x must not be greater than max.x, but got min.x = 3 and max.x = 1")

-- 크기/길이 경계는 음수일 수 없다
-- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
Helper.expectError(function()
    Type.Vector2({ maxMagnitude = -1 })
end, "maxMagnitude must be non-negative, but got -1")

return true
