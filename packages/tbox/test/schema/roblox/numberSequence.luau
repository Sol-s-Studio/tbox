--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/numberSequence")

Helper.expectFail(Type:runtimeTypeCheck(Type.NumberSequence(), 123), "NumberSequence expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.NumberSequence()), "NumberSequence")
Helper.expectEqual(Type:format(Type.NumberSequence()), "TNumberSequence")

const function mockKeypoint(time: number, value: number, envelope: number?)
    return { Time = time, Value = value, Envelope = envelope or 0 }
end

const schema =
    Type.NumberSequence({ minKeypoints = 2, maxKeypoints = 3, minValue = 0, maxValue = 1, maxEnvelope = 0.2 })

Helper.expectOk(Def.runtimeConstraintChecker(schema, { Keypoints = { mockKeypoint(0, 0), mockKeypoint(1, 1) } }))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Keypoints = { mockKeypoint(0, 0) } }),
    "too few keypoints. minimum allowed keypoint count is 2"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, {
        Keypoints = { mockKeypoint(0, 0), mockKeypoint(0.3, 0), mockKeypoint(0.6, 0), mockKeypoint(1, 0) },
    }),
    "too many keypoints. maximum allowed keypoint count is 3"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Keypoints = { mockKeypoint(0, 0), mockKeypoint(1, 2) } }),
    "keypoint 2 value too big. maximum allowed value is 1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Keypoints = { mockKeypoint(0, -1), mockKeypoint(1, 1) } }),
    "keypoint 1 value too small. minimum allowed value is 0"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Keypoints = { mockKeypoint(0, 0, 0.5), mockKeypoint(1, 1) } }),
    "keypoint 1 envelope too big. maximum allowed value is 0.2"
)

const strict = Type.NumberSequence({ sortedKeypointsOnly = true })
Helper.expectFail(
    Def.runtimeConstraintChecker(strict, { Keypoints = { mockKeypoint(0, 0) } }),
    "number sequence must have at least 2 keypoints, but got 1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(strict, { Keypoints = { mockKeypoint(0.1, 0), mockKeypoint(1, 1) } }),
    "first keypoint time must be 0, but got 0.1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(strict, { Keypoints = { mockKeypoint(0, 0), mockKeypoint(0.9, 1) } }),
    "last keypoint time must be 1, but got 0.9"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(
        strict,
        { Keypoints = { mockKeypoint(0, 0), mockKeypoint(0.6, 0), mockKeypoint(0.3, 0), mockKeypoint(1, 1) } }
    ),
    "keypoint times must be in non-decreasing order, but keypoint 3 has a smaller time than keypoint 2 (0.3 < 0.6)"
)

-- NaN 과의 비교는 항상 거짓이라 경계를 그대로 통과했었다. 그 필드에 경계가 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.NumberSequence({ maxValue = 1 }),
        { Keypoints = { mockKeypoint(0, 0), mockKeypoint(1, nan) } }
    ),
    "keypoint 2 value must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.NumberSequence({ minValue = 0 }),
        { Keypoints = { mockKeypoint(0, nan), mockKeypoint(1, 1) } }
    ),
    "keypoint 1 value must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.NumberSequence({ maxEnvelope = 0.2 }),
        { Keypoints = { mockKeypoint(0, 0), mockKeypoint(1, 1, nan) } }
    ),
    "keypoint 2 envelope must not be nan"
)
-- 경계가 없는 필드의 NaN 은 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(
    Def.runtimeConstraintChecker(
        Type.NumberSequence({ maxValue = 1 }),
        { Keypoints = { mockKeypoint(0, 0, nan), mockKeypoint(1, 1) } }
    )
)
Helper.expectOk(
    Def.runtimeConstraintChecker(
        Type.NumberSequence(),
        { Keypoints = { mockKeypoint(0, nan, nan), mockKeypoint(1, nan, nan) } }
    )
)

-- 키포인트 개수 경계는 음수/소수나 min > max 를 거부하고, 엔진이 만들 수 있는 2~20개 밖이어도 만드는 시점에 거부한다
Helper.expectError(function()
    Type.NumberSequence({ minKeypoints = -1 })
end, "minKeypoints must be a non-negative integer, but got -1")
Helper.expectError(function()
    Type.NumberSequence({ maxKeypoints = 2.5 })
end, "maxKeypoints must be a non-negative integer, but got 2.5")
Helper.expectError(function()
    Type.NumberSequence({ minKeypoints = 5, maxKeypoints = 3 })
end, "minKeypoints must not be greater than maxKeypoints, but got minKeypoints = 5 and maxKeypoints = 3")
Helper.expectError(function()
    Type.NumberSequence({ minKeypoints = 21 })
end, "minKeypoints must be between 2 and 20 since the engine only allows that many keypoints, but got 21")
Helper.expectError(function()
    Type.NumberSequence({ maxKeypoints = 1 })
end, "maxKeypoints must be between 2 and 20 since the engine only allows that many keypoints, but got 1")
Helper.expectError(function()
    Type.NumberSequence({ minKeypoints = 0 })
end, "minKeypoints must be between 2 and 20 since the engine only allows that many keypoints, but got 0")
-- 경계 자체(2, 20)는 허용된다
Helper.expectEqual(Type:luauBuild(Type.NumberSequence({ minKeypoints = 2, maxKeypoints = 20 })), "NumberSequence")

-- 중간 키포인트의 NaN Time 은 어느 쪽과 비교해도 거짓이라 순서 검사를 빠져나갔다
Helper.expectFail(
    Def.runtimeConstraintChecker(
        strict,
        { Keypoints = { mockKeypoint(0, 0), mockKeypoint(0 / 0, 0), mockKeypoint(1, 0) } }
    ),
    "keypoint 2 time must not be nan"
)

-- minEnvelope: 키포인트마다 envelope 하한을 검사하고, 경계가 있으면 NaN 도 거부한다 (agy regress2 NEW-06)
const minEnvelope = Type.NumberSequence({ minEnvelope = 0.125 })
Helper.expectOk(
    Def.runtimeConstraintChecker(minEnvelope, { Keypoints = { mockKeypoint(0, 0, 0.2), mockKeypoint(1, 1, 0.125) } })
)
Helper.expectFail(
    Def.runtimeConstraintChecker(minEnvelope, { Keypoints = { mockKeypoint(0, 0, 0.2), mockKeypoint(1, 1, 0.0625) } }),
    "keypoint 2 envelope too small. minimum allowed value is 0.125"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(minEnvelope, { Keypoints = { mockKeypoint(0, 0, nan), mockKeypoint(1, 1, 0.2) } }),
    "keypoint 1 envelope must not be nan"
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다 (agy regress2 NEW-03/04)
Helper.expectError(function()
    Type.NumberSequence({ minValue = 5, maxValue = 1 })
end, "minValue must not be greater than maxValue, but got minValue = 5 and maxValue = 1")

-- 크기/길이 경계는 음수일 수 없다 (agy regress3 RISK-01)
Helper.expectError(function()
    Type.NumberSequence({ maxEnvelope = -1 })
end, "maxEnvelope must be non-negative, but got -1")
Helper.expectError(function()
    Type.NumberSequence({ minEnvelope = -1 })
end, "minEnvelope must be non-negative, but got -1")

return true
