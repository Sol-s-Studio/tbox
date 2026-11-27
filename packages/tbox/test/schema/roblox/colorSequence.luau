--!strict

const Type = require("../../../src")
const Helper = require("../../helper")

Helper.expectFail(Type.ColorSequence():checkType(123), "ColorSequence expected, but got number")
Helper.expectEqual(Type.ColorSequence():luau(), "ColorSequence")
Helper.expectEqual(Type.ColorSequence():format(), "TColorSequence")

const function mockKeypoint(time: number)
    return { Time = time }
end

const schema = Type.ColorSequence({ minKeypoints = 2, maxKeypoints = 3 })
Helper.expectOk(schema:checkConstraints({ Keypoints = { mockKeypoint(0), mockKeypoint(1) } }))
Helper.expectFail(
    schema:checkConstraints({ Keypoints = { mockKeypoint(0) } }),
    "too few keypoints. minimum allowed keypoint count is 2"
)
Helper.expectFail(
    schema:checkConstraints({ Keypoints = { mockKeypoint(0), mockKeypoint(0.3), mockKeypoint(0.6), mockKeypoint(1) } }),
    "too many keypoints. maximum allowed keypoint count is 3"
)

-- sortedKeypointsOnly 는 엔진이 이미 강제하는 규칙이라 기본은 꺼져 있고, 켰을 때만 검사한다
const strict = Type.ColorSequence({ sortedKeypointsOnly = true })
Helper.expectOk(strict:checkConstraints({ Keypoints = { mockKeypoint(0), mockKeypoint(1) } }))
Helper.expectFail(
    strict:checkConstraints({ Keypoints = { mockKeypoint(0.1), mockKeypoint(1) } }),
    "first keypoint time must be 0, but got 0.1"
)
Helper.expectFail(
    strict:checkConstraints({ Keypoints = { mockKeypoint(0), mockKeypoint(0.9) } }),
    "last keypoint time must be 1, but got 0.9"
)
Helper.expectFail(
    strict:checkConstraints({ Keypoints = { mockKeypoint(0), mockKeypoint(0.6), mockKeypoint(0.3), mockKeypoint(1) } }),
    "keypoint times must be in non-decreasing order, but keypoint 3 has a smaller time than keypoint 2 (0.3 < 0.6)"
)

-- 키포인트 개수 경계는 음수/소수나 min > max 를 거부하고, 엔진이 만들 수 있는 2~20개 밖이어도 만드는 시점에 거부한다
Helper.expectError(function()
    Type.ColorSequence({ minKeypoints = -1 })
end, "minKeypoints must be a non-negative integer, but got -1")
Helper.expectError(function()
    Type.ColorSequence({ maxKeypoints = 2.5 })
end, "maxKeypoints must be a non-negative integer, but got 2.5")
Helper.expectError(function()
    Type.ColorSequence({ minKeypoints = 5, maxKeypoints = 3 })
end, "minKeypoints must not be greater than maxKeypoints, but got minKeypoints = 5 and maxKeypoints = 3")
Helper.expectError(function()
    Type.ColorSequence({ minKeypoints = 21 })
end, "minKeypoints must be between 2 and 20 since the engine only allows that many keypoints, but got 21")
Helper.expectError(function()
    Type.ColorSequence({ maxKeypoints = 1 })
end, "maxKeypoints must be between 2 and 20 since the engine only allows that many keypoints, but got 1")
Helper.expectError(function()
    Type.ColorSequence({ minKeypoints = 0 })
end, "minKeypoints must be between 2 and 20 since the engine only allows that many keypoints, but got 0")
-- 경계 자체(2, 20)는 허용된다
Helper.expectEqual(Type.ColorSequence({ minKeypoints = 2, maxKeypoints = 20 }):luau(), "ColorSequence")

-- 중간 키포인트의 NaN Time 은 어느 쪽과 비교해도 거짓이라 순서 검사를 빠져나갔다
Helper.expectFail(
    strict:checkConstraints({ Keypoints = { mockKeypoint(0), mockKeypoint(0 / 0), mockKeypoint(1) } }),
    "keypoint 2 time must not be nan"
)

-- color: 모든 키포인트의 Value(Color3) 를 Color3 스키마로 검사한다. 실패는 키포인트 번호와 "Value" 두 단계로 감싼다
const function mockColorKeypoint(time: number, r: number)
    return { Time = time, Value = { R = r, G = 0, B = 0 } }
end
const colored = Type.ColorSequence({ color = Type.Color3({ clampedOnly = true }) })
Helper.expectOk(colored:checkConstraints({ Keypoints = { mockColorKeypoint(0, 0), mockColorKeypoint(1, 1) } }))
Helper.expectFail(
    colored:checkConstraints({ Keypoints = { mockColorKeypoint(0, 0), mockColorKeypoint(1, 2) } }),
    "color sequence keypoint constraint check failed at index 2.\n  keypoint color constraint check failed.\n    color components must be within 0 and 1"
)
-- 키포인트 개수가 색보다 먼저 보고된다
Helper.expectFail(
    Type.ColorSequence({ maxKeypoints = 2, color = Type.Color3({ clampedOnly = true }) }):checkConstraints({
        Keypoints = { mockColorKeypoint(0, 2), mockColorKeypoint(0.5, 0), mockColorKeypoint(1, 0) },
    }),
    "too many keypoints. maximum allowed keypoint count is 2"
)
Helper.expectEqual(#colored:children(), 1)
Helper.expectEqual(#Type.ColorSequence():children(), 0)
-- 스키마가 아니면 거부한다. 다른 값을 다루는 스키마(Type.Number() 등)는 사용자 종류와 구별할 수 없어 런타임에는 받고,
-- 정적 타입(Kind.Schema<Color3>)이 막는다 (test/static/static.luau)
Helper.expectError(function()
    Type.ColorSequence({ color = { tag = "Color3" } :: any })
end, "keypoint color is not a schema")

return true
