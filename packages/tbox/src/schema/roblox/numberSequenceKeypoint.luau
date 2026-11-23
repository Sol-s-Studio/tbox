--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 필드는 float32 로 저장되므로 숫자 경계를 Util.toFloat32 로 맞춰 비교한다 (util.luau 참고)
const Util = require("../../util")

export type TNumberSequenceKeypoint = {
    minTime: number?,
    maxTime: number?,
    minValue: number?,
    maxValue: number?,
    minEnvelope: number?,
    maxEnvelope: number?,
    zeroEnvelopeOnly: boolean?,
} & Kind.Schema<NumberSequenceKeypoint> & Types.NamedType<"NumberSequenceKeypoint">
export type TNumberSequenceKeypointOptions = Types.Merge<{
    minTime: number?,
    maxTime: number?,
    minValue: number?,
    maxValue: number?,
    minEnvelope: number?,
    maxEnvelope: number?,
    zeroEnvelopeOnly: boolean?,
}, Kind.SchemaOptions>

const function luauBuilder(_schema: TNumberSequenceKeypoint): string
    return "NumberSequenceKeypoint"
end

const function formatter(_schema: TNumberSequenceKeypoint): string
    return "TNumberSequenceKeypoint"
end

const function runtimeTypeChecker(_schema: TNumberSequenceKeypoint, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "NumberSequenceKeypoint" then
        return function()
            return Kind.TypeFailure(`NumberSequenceKeypoint expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(
    schema: TNumberSequenceKeypoint,
    value: NumberSequenceKeypoint
): Kind.LazyFailure?
    -- NaN 과의 비교는 항상 거짓이라 아래 경계 검사를 그대로 통과해버린다. 그 필드에 경계를 지정했다면 NaN 은
    -- 범위 안이라고 할 수 없으므로 거부한다 (number.luau 와 같은 정책). zeroEnvelopeOnly 는 NaN ~= 0 이라
    -- 이미 NaN 을 거부하므로 조건에 넣지 않는다.
    if (schema.minTime or schema.maxTime) and value.Time ~= value.Time then
        return function()
            return Kind.ConstraintFailure("time must not be nan")
        end
    end

    if (schema.minValue or schema.maxValue) and value.Value ~= value.Value then
        return function()
            return Kind.ConstraintFailure("value must not be nan")
        end
    end

    if (schema.minEnvelope or schema.maxEnvelope) and value.Envelope ~= value.Envelope then
        return function()
            return Kind.ConstraintFailure("envelope must not be nan")
        end
    end

    if schema.maxTime and value.Time > Util.toFloat32(schema.maxTime) then
        return function()
            return Kind.ConstraintFailure(`time too big. maximum allowed time is {schema.maxTime}`)
        end
    end

    if schema.minTime and value.Time < Util.toFloat32(schema.minTime) then
        return function()
            return Kind.ConstraintFailure(`time too small. minimum allowed time is {schema.minTime}`)
        end
    end

    if schema.maxValue and value.Value > Util.toFloat32(schema.maxValue) then
        return function()
            return Kind.ConstraintFailure(`value too big. maximum allowed value is {schema.maxValue}`)
        end
    end

    if schema.minValue and value.Value < Util.toFloat32(schema.minValue) then
        return function()
            return Kind.ConstraintFailure(`value too small. minimum allowed value is {schema.minValue}`)
        end
    end

    if schema.maxEnvelope and value.Envelope > Util.toFloat32(schema.maxEnvelope) then
        return function()
            return Kind.ConstraintFailure(`envelope too big. maximum allowed envelope is {schema.maxEnvelope}`)
        end
    end

    -- 단독으로 만든 키포인트는 음수 봉투도 그대로 저장하지만 NumberSequence.new 는 이를 거부한다 (RobloxApi.md 4절).
    -- 시퀀스에 넣을 키포인트를 받는다면 minEnvelope = 0 으로 미리 걸러낼 수 있다
    if schema.minEnvelope and value.Envelope < Util.toFloat32(schema.minEnvelope) then
        return function()
            return Kind.ConstraintFailure(`envelope too small. minimum allowed envelope is {schema.minEnvelope}`)
        end
    end

    if schema.zeroEnvelopeOnly and value.Envelope ~= 0 then
        return function()
            return Kind.ConstraintFailure(`envelope must be zero, but got {value.Envelope}`)
        end
    end

    return nil
end

const NumberSequenceKeypointKind = Kind.Kind("NumberSequenceKeypoint", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "maxEnvelope", "maxTime", "maxValue", "minEnvelope", "minTime", "minValue", "zeroEnvelopeOnly" })

--- Creates a schema for a Roblox `NumberSequenceKeypoint`.
---
--- `minTime`/`maxTime`, `minValue`/`maxValue` and `minEnvelope`/`maxEnvelope` bound the fields,
--- compared as float32. `zeroEnvelopeOnly` requires `Envelope == 0`. A standalone keypoint can hold a
--- negative envelope that `NumberSequence.new` rejects, so use `minEnvelope = 0` for keypoints meant
--- for a sequence. Errors at construction when bounds are out of order or NaN, or an envelope bound is
--- negative.
const function NumberSequenceKeypoint(options: TNumberSequenceKeypointOptions?): TNumberSequenceKeypoint
    options = options or ({} :: TNumberSequenceKeypointOptions)
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    Util.checkOrder("minTime", options.minTime, "maxTime", options.maxTime)
    Util.checkOrder("minValue", options.minValue, "maxValue", options.maxValue)
    Util.checkOrder("minEnvelope", options.minEnvelope, "maxEnvelope", options.maxEnvelope)
    -- 크기/길이는 음수가 될 수 없으므로 음수 경계는 아무것도 통과시키지 못하거나 아무것도 막지 못한다
    -- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
    Util.checkNonNegative("minEnvelope", options.minEnvelope)
    Util.checkNonNegative("maxEnvelope", options.maxEnvelope)
    return Kind.New<<TNumberSequenceKeypoint>>(NumberSequenceKeypointKind, options, {
        minTime = options.minTime,
        maxTime = options.maxTime,
        minValue = options.minValue,
        maxValue = options.maxValue,
        minEnvelope = options.minEnvelope,
        maxEnvelope = options.maxEnvelope,
        zeroEnvelopeOnly = options.zeroEnvelopeOnly,
    })
end

return table.freeze({ factory = NumberSequenceKeypoint, kind = NumberSequenceKeypointKind })
