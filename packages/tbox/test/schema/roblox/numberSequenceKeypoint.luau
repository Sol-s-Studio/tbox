--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/numberSequenceKeypoint")
const Util = require("../../../src/util")

Helper.expectFail(
    Type:runtimeTypeCheck(Type.NumberSequenceKeypoint(), 123),
    "NumberSequenceKeypoint expected, but got number"
)
Helper.expectEqual(Type:luauBuild(Type.NumberSequenceKeypoint()), "NumberSequenceKeypoint")
Helper.expectEqual(Type:format(Type.NumberSequenceKeypoint()), "TNumberSequenceKeypoint")

const schema = Type.NumberSequenceKeypoint({
    minTime = 0.2,
    maxTime = 0.8,
    minValue = 0,
    maxValue = 1,
    maxEnvelope = 0.1,
})

Helper.expectOk(Def.runtimeConstraintChecker(schema, { Time = 0.5, Value = 0.5, Envelope = 0 }))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Time = 0.9, Value = 0.5, Envelope = 0 }),
    "time too big. maximum allowed time is 0.8"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Time = 0.1, Value = 0.5, Envelope = 0 }),
    "time too small. minimum allowed time is 0.2"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Time = 0.5, Value = 2, Envelope = 0 }),
    "value too big. maximum allowed value is 1"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Time = 0.5, Value = -1, Envelope = 0 }),
    "value too small. minimum allowed value is 0"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { Time = 0.5, Value = 0.5, Envelope = 0.5 }),
    "envelope too big. maximum allowed envelope is 0.1"
)

-- 음수 봉투는 단독 키포인트로는 만들어지지만 NumberSequence.new 가 거부한다. minEnvelope = 0 으로 미리 걸러낸다
const nonNegativeEnvelope = Type.NumberSequenceKeypoint({ minEnvelope = 0 })
Helper.expectOk(Def.runtimeConstraintChecker(nonNegativeEnvelope, { Time = 0, Value = 0, Envelope = 0 }))
Helper.expectFail(
    Def.runtimeConstraintChecker(nonNegativeEnvelope, { Time = 0, Value = 0, Envelope = -0.5 }),
    "envelope too small. minimum allowed envelope is 0"
)
-- 다른 float32 경계처럼 옵션을 float32 로 반올림해 비교한다. 0.7 로 만든 봉투는 float32 로 0.69999998… 로 저장되어
-- 0.7 보다 작지만, minEnvelope = 0.7 을 통과해야 한다
Helper.expectTrue(Util.toFloat32(0.7) < 0.7, "toFloat32(0.7) is expected to round down")
Helper.expectOk(
    Def.runtimeConstraintChecker(
        Type.NumberSequenceKeypoint({ minEnvelope = 0.7 }),
        { Time = 0, Value = 0, Envelope = Util.toFloat32(0.7) }
    )
)

const zeroEnvelope = Type.NumberSequenceKeypoint({ envelopeMustBeZero = true })
Helper.expectOk(Def.runtimeConstraintChecker(zeroEnvelope, { Time = 0, Value = 0, Envelope = 0 }))
Helper.expectFail(
    Def.runtimeConstraintChecker(zeroEnvelope, { Time = 0, Value = 0, Envelope = 0.2 }),
    "envelope must be zero, but got 0.2"
)

-- NaN 과의 비교는 항상 거짓이라 경계를 그대로 통과했었다. 그 필드에 경계가 있으면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.NumberSequenceKeypoint({ maxTime = 0.8 }),
        { Time = nan, Value = 0, Envelope = 0 }
    ),
    "time must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.NumberSequenceKeypoint({ minValue = 0 }), { Time = 0, Value = nan, Envelope = 0 }),
    "value must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.NumberSequenceKeypoint({ maxEnvelope = 0.1 }),
        { Time = 0, Value = 0, Envelope = nan }
    ),
    "envelope must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.NumberSequenceKeypoint({ minEnvelope = 0 }),
        { Time = 0, Value = 0, Envelope = nan }
    ),
    "envelope must not be nan"
)
-- 경계가 없는 필드의 NaN 은 그대로 통과한다 (number.luau 와 같은 정책)
Helper.expectOk(
    Def.runtimeConstraintChecker(
        Type.NumberSequenceKeypoint({ maxTime = 0.8 }),
        { Time = 0, Value = nan, Envelope = nan }
    )
)
Helper.expectOk(
    Def.runtimeConstraintChecker(Type.NumberSequenceKeypoint(), { Time = nan, Value = nan, Envelope = nan })
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다 (agy regress2 NEW-03/04)
Helper.expectError(function()
    Type.NumberSequenceKeypoint({ minTime = 0.8, maxTime = 0.2 })
end, "minTime must not be greater than maxTime, but got minTime = 0.8 and maxTime = 0.2")
Helper.expectError(function()
    Type.NumberSequenceKeypoint({ minValue = 5, maxValue = 1 })
end, "minValue must not be greater than maxValue, but got minValue = 5 and maxValue = 1")
Helper.expectError(function()
    Type.NumberSequenceKeypoint({ minEnvelope = 5, maxEnvelope = 1 })
end, "minEnvelope must not be greater than maxEnvelope, but got minEnvelope = 5 and maxEnvelope = 1")

-- 크기/길이 경계는 음수일 수 없다 (agy regress3 RISK-01)
Helper.expectError(function()
    Type.NumberSequenceKeypoint({ maxEnvelope = -1 })
end, "maxEnvelope must be non-negative, but got -1")
Helper.expectError(function()
    Type.NumberSequenceKeypoint({ minEnvelope = -1 })
end, "minEnvelope must be non-negative, but got -1")

return true
