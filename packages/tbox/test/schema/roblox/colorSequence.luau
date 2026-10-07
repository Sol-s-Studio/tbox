--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/colorSequence")

Helper.expectFail(Type:runtimeTypeCheck(Type.ColorSequence(), 123), "ColorSequence expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.ColorSequence()), "ColorSequence")
Helper.expectEqual(Type:format(Type.ColorSequence()), "TColorSequence")

const function mockKeypoint(time: number)
    return { Time = time }
end

const schema = Type.ColorSequence({ minKeypoints = 2, maxKeypoints = 3 })
Helper.expectOk(Def.runtimeConstraintChecker(schema, { Keypoints = { mockKeypoint(0), mockKeypoint(1) } }))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Keypoints = { mockKeypoint(0) } }),
    "too few keypoints. minimum allowed keypoint count is 2"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(
        schema,
        { Keypoints = { mockKeypoint(0), mockKeypoint(0.3), mockKeypoint(0.6), mockKeypoint(1) } }
    ),
    "too many keypoints. maximum allowed keypoint count is 3"
)

-- sortedKeypointsOnly 는 엔진이 이미 강제하는 규칙이라 기본은 꺼져 있고, 켰을 때만 검사한다
const strict = Type.ColorSequence({ sortedKeypointsOnly = true })
Helper.expectOk(Def.runtimeConstraintChecker(strict, { Keypoints = { mockKeypoint(0), mockKeypoint(1) } }))
Helper.expectFail(
    Def.runtimeConstraintChecker(strict, { Keypoints = { mockKeypoint(0.1), mockKeypoint(1) } }),
    "first keypoint time must be 0, but got 0.1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(strict, { Keypoints = { mockKeypoint(0), mockKeypoint(0.9) } }),
    "last keypoint time must be 1, but got 0.9"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(
        strict,
        { Keypoints = { mockKeypoint(0), mockKeypoint(0.6), mockKeypoint(0.3), mockKeypoint(1) } }
    ),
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
Helper.expectEqual(Type:luauBuild(Type.ColorSequence({ minKeypoints = 2, maxKeypoints = 20 })), "ColorSequence")

-- 중간 키포인트의 NaN Time 은 어느 쪽과 비교해도 거짓이라 순서 검사를 빠져나갔다
Helper.expectFail(
    Def.runtimeConstraintChecker(strict, { Keypoints = { mockKeypoint(0), mockKeypoint(0 / 0), mockKeypoint(1) } }),
    "keypoint 2 time must not be nan"
)

return true
