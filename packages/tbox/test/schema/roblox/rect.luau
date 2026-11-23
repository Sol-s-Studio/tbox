--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Util = require("../../../src/util")

Helper.expectFail(Type.Rect():checkType(123), "Rect expected, but got number")
Helper.expectEqual(Type.Rect():luau(), "Rect")
Helper.expectEqual(Type.Rect():format(), "TRect")

const function mockVector2(x: number, y: number)
    return { X = x, Y = y }
end

const function mockRect(minX: number, minY: number, maxX: number, maxY: number)
    return {
        Min = mockVector2(minX, minY),
        Max = mockVector2(maxX, maxY),
        Width = maxX - minX,
        Height = maxY - minY,
    }
end

const schema = Type.Rect({ normalizedOnly = true, maxWidth = 10, minWidth = 1, maxHeight = 10, minHeight = 1 })

Helper.expectOk(schema:checkConstraints(mockRect(0, 0, 5, 5)))
Helper.expectFail(
    schema:checkConstraints(mockRect(5, 0, 0, 5)),
    "rect must be normalized, expected Min.X <= Max.X and Min.Y <= Max.Y"
)
Helper.expectFail(schema:checkConstraints(mockRect(0, 0, 20, 5)), "width too big. maximum allowed width is 10")
Helper.expectFail(schema:checkConstraints(mockRect(0, 0, 0.5, 5)), "width too small. minimum allowed width is 1")
Helper.expectFail(schema:checkConstraints(mockRect(0, 0, 5, 20)), "height too big. maximum allowed height is 10")
Helper.expectFail(schema:checkConstraints(mockRect(0, 0, 5, 0.5)), "height too small. minimum allowed height is 1")

const bounded = Type.Rect({ min = mockVector2(0, 0) :: any, max = mockVector2(10, 10) :: any })
Helper.expectFail(bounded:checkConstraints(mockRect(0, 0, 20, 5)), "max.x too big. maximum allowed max.x value is 10")
Helper.expectFail(bounded:checkConstraints(mockRect(-1, 0, 5, 5)), "min.x too small. minimum allowed min.x value is 0")

-- NaN 과의 비교는 항상 거짓이라 경계를 그대로 통과했었다. 그 필드를 비교하는 옵션이 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(bounded:checkConstraints(mockRect(nan, 0, 5, 5)), "min.x must not be nan")
Helper.expectFail(bounded:checkConstraints(mockRect(0, 0, 5, nan)), "max.y must not be nan")
Helper.expectFail(
    Type.Rect({ normalizedOnly = true }):checkConstraints(mockRect(0, nan, 5, 5)),
    "min.y must not be nan"
)
Helper.expectFail(Type.Rect({ maxWidth = 10 }):checkConstraints(mockRect(0, 0, nan, 5)), "width must not be nan")
-- 모서리가 유한하지 않아도 inf - inf 로 폭이 NaN 이 될 수 있다
Helper.expectFail(
    Type.Rect({ minWidth = 1 }):checkConstraints(mockRect(math.huge, 0, math.huge, 5)),
    "width must not be nan"
)
Helper.expectFail(Type.Rect({ minHeight = 1 }):checkConstraints(mockRect(0, nan, 5, 5)), "height must not be nan")
-- 경계가 없는 필드의 NaN 은 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(Type.Rect({ maxWidth = 10 }):checkConstraints(mockRect(0, nan, 5, 5)))
Helper.expectOk(Type.Rect():checkConstraints(mockRect(nan, nan, nan, nan)))

-- 실제 값은 float32 로 저장된다. 경계값 그 자체로 만든 값의 크기는 toFloat32(경계) 와 같으므로 통과해야 하고
-- (64비트 경계와 비교하면 반대편에 놓인다), float32 로 한 칸 바깥이면 거부해야 한다
const f = Util.toFloat32
Helper.expectOk(Type.Rect({ maxWidth = 0.1, maxHeight = 0.1 }):checkConstraints(mockRect(0, 0, f(0.1), f(0.1))))
Helper.expectOk(Type.Rect({ minWidth = 2.3, minHeight = 2.3 }):checkConstraints(mockRect(0, 0, f(2.3), f(2.3))))
Helper.expectFail(
    Type.Rect({ maxWidth = 0.1 }):checkConstraints(mockRect(0, 0, f(0.1) + 1e-8, 0)),
    "width too big. maximum allowed width is 0.1"
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다
-- Ref: docs/code-review-2026-10-05.md agy regress2 NEW-03/04
Helper.expectError(function()
    Type.Rect({ minWidth = 5, maxWidth = 1 })
end, "minWidth must not be greater than maxWidth, but got minWidth = 5 and maxWidth = 1")
Helper.expectError(function()
    Type.Rect({ minHeight = 5, maxHeight = 1 })
end, "minHeight must not be greater than maxHeight, but got minHeight = 5 and maxHeight = 1")
Helper.expectError(function()
    Type.Rect({ min = { X = 0, Y = 4 } :: any, max = { X = 1, Y = 2 } :: any })
end, "min.y must not be greater than max.y, but got min.y = 4 and max.y = 2")

-- 크기/길이 경계는 음수일 수 없다
-- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
Helper.expectError(function()
    Type.Rect({ minWidth = -1 })
end, "minWidth must be non-negative, but got -1")
Helper.expectError(function()
    Type.Rect({ maxWidth = -1 })
end, "maxWidth must be non-negative, but got -1")
Helper.expectError(function()
    Type.Rect({ minHeight = -1 })
end, "minHeight must be non-negative, but got -1")
Helper.expectError(function()
    Type.Rect({ maxHeight = -1 })
end, "maxHeight must be non-negative, but got -1")

return true
