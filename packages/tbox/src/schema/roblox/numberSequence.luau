--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 필드는 float32 로 저장되므로 숫자 경계를 Util.toFloat32 로 맞춰 비교한다 (util.luau 참고)
const Util = require("../../util")

export type TNumberSequence = {
    minKeypoints: number?,
    maxKeypoints: number?,
    minValue: number?,
    maxValue: number?,
    minEnvelope: number?,
    maxEnvelope: number?,
    sortedKeypointsOnly: boolean?,
} & Kind.Schema<NumberSequence> & Types.NamedType<"NumberSequence">
export type TNumberSequenceOptions = Types.Merge<{
    minKeypoints: number?,
    maxKeypoints: number?,
    minValue: number?,
    maxValue: number?,
    minEnvelope: number?,
    maxEnvelope: number?,
    sortedKeypointsOnly: boolean?,
}, Kind.SchemaOptions>

-- 엔진이 생성 시점에 강제하는 키포인트 개수 범위 (Studio 에서 확인: 2개 미만이나 21개 이상이면 생성자가 에러를 낸다)
const ENGINE_MIN_KEYPOINTS = 2
const ENGINE_MAX_KEYPOINTS = 20

-- 팩토리 옵션 검증. Util.checkCount 와 같이 level 3 으로 이 함수를 부른 팩토리가 아니라 사용자 코드를 가리킨다
const function checkKeypointLimit(name: string, value: number?)
    if value ~= nil and (value < ENGINE_MIN_KEYPOINTS or value > ENGINE_MAX_KEYPOINTS) then
        error(
            `{name} must be between {ENGINE_MIN_KEYPOINTS} and {ENGINE_MAX_KEYPOINTS} since the engine only allows that many keypoints, but got {value}`,
            3
        )
    end
end

const function luauBuilder(_schema: TNumberSequence): string
    return "NumberSequence"
end

const function formatter(_schema: TNumberSequence): string
    return "TNumberSequence"
end

const function runtimeTypeChecker(_schema: TNumberSequence, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "NumberSequence" then
        return function()
            return Kind.TypeFailure(`NumberSequence expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TNumberSequence, value: NumberSequence): Kind.LazyFailure?
    const keypoints = value.Keypoints
    const count = #keypoints

    if schema.maxKeypoints and count > schema.maxKeypoints then
        return function()
            return Kind.ConstraintFailure(`too many keypoints. maximum allowed keypoint count is {schema.maxKeypoints}`)
        end
    end

    if schema.minKeypoints and count < schema.minKeypoints then
        return function()
            return Kind.ConstraintFailure(`too few keypoints. minimum allowed keypoint count is {schema.minKeypoints}`)
        end
    end

    -- 최소 2개 / Time 비내림차순 / 첫 Time == 0 / 마지막 Time == 1 은 엔진이 생성 시점에
    -- 이미 강제하는 규칙이므로, 명시적으로 켰을 때만 검사한다
    if schema.sortedKeypointsOnly then
        if count < 2 then
            return function()
                return Kind.ConstraintFailure(`number sequence must have at least 2 keypoints, but got {count}`)
            end
        end

        if keypoints[1].Time ~= 0 then
            return function()
                return Kind.ConstraintFailure(`first keypoint time must be 0, but got {keypoints[1].Time}`)
            end
        end

        if keypoints[count].Time ~= 1 then
            return function()
                return Kind.ConstraintFailure(`last keypoint time must be 1, but got {keypoints[count].Time}`)
            end
        end

        for index = 2, count do
            -- NaN Time 은 앞뒤 어느 쪽과 비교해도 거짓이라 순서 검사를 빠져나간다. 순서를 요구했다면 NaN 은 어떤
            -- 순서에도 놓일 수 없으므로 따로 거부한다 (첫 키포인트는 위의 "time must be 0" 검사에서 걸린다)
            const time = keypoints[index].Time
            if time ~= time then
                return function()
                    return Kind.ConstraintFailure(`keypoint {index} time must not be nan`)
                end
            end
            if time < keypoints[index - 1].Time then
                return function()
                    return Kind.ConstraintFailure(
                        `keypoint times must be in non-decreasing order, but keypoint {index} has a smaller time than keypoint {index - 1} ({time} < {keypoints[index - 1].Time})`
                    )
                end
            end
        end
    end

    for index = 1, count do
        const keypoint = keypoints[index]

        -- NaN 과의 비교는 항상 거짓이라 아래 경계 검사를 그대로 통과해버린다. 경계를 지정했다면 NaN 은
        -- 그 범위 안이라고 할 수 없으므로 거부한다 (number.luau 와 같은 정책)
        if (schema.minValue or schema.maxValue) and keypoint.Value ~= keypoint.Value then
            return function()
                return Kind.ConstraintFailure(`keypoint {index} value must not be nan`)
            end
        end

        if (schema.minEnvelope or schema.maxEnvelope) and keypoint.Envelope ~= keypoint.Envelope then
            return function()
                return Kind.ConstraintFailure(`keypoint {index} envelope must not be nan`)
            end
        end

        if schema.maxValue and keypoint.Value > Util.toFloat32(schema.maxValue) then
            return function()
                return Kind.ConstraintFailure(
                    `keypoint {index} value too big. maximum allowed value is {schema.maxValue}`
                )
            end
        end

        if schema.minValue and keypoint.Value < Util.toFloat32(schema.minValue) then
            return function()
                return Kind.ConstraintFailure(
                    `keypoint {index} value too small. minimum allowed value is {schema.minValue}`
                )
            end
        end

        if schema.maxEnvelope and keypoint.Envelope > Util.toFloat32(schema.maxEnvelope) then
            return function()
                return Kind.ConstraintFailure(
                    `keypoint {index} envelope too big. maximum allowed value is {schema.maxEnvelope}`
                )
            end
        end

        if schema.minEnvelope and keypoint.Envelope < Util.toFloat32(schema.minEnvelope) then
            return function()
                return Kind.ConstraintFailure(
                    `keypoint {index} envelope too small. minimum allowed value is {schema.minEnvelope}`
                )
            end
        end
    end

    return nil
end

const NumberSequenceKind = Kind.Kind("NumberSequence", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "maxEnvelope", "maxKeypoints", "maxValue", "minEnvelope", "minKeypoints", "minValue", "sortedKeypointsOnly" })

--- Creates a schema for a Roblox `NumberSequence`.
---
--- `minKeypoints` and `maxKeypoints` bound the keypoint count and must lie within the engine's
--- limit of 2 to 20. `sortedKeypointsOnly` checks the engine's own rules (at least 2 keypoints, first
--- time 0, last time 1, times in order); every real value already satisfies them, so it is off by
--- default.
--- `minValue`/`maxValue` and `minEnvelope`/`maxEnvelope` bound every keypoint, compared as float32.
--- `minValue`/`maxValue` ignore `Envelope`, while consumers such as ParticleEmitter draw values from
--- `Value +- Envelope`, so bound the envelope too to limit the values produced.
--- Errors at construction when a count is not a non-negative integer or is outside 2 to 20, bounds are
--- out of order or NaN, or an envelope bound is negative.
const function NumberSequence(options: TNumberSequenceOptions?): TNumberSequence
    options = options or ({} :: TNumberSequenceOptions)
    -- 엔진은 키포인트 2~20개짜리 NumberSequence 만 만들 수 있다 (RobloxApi.md 4절). 이 범위 밖의 개수 경계는 모든 값을
    -- 거부하거나(min 21 이상, max 1 이하) 엔진이 만들 수 없는 개수를 허용한다고 오해하게 만들므로 만드는 시점에 거부한다
    Util.checkCount("minKeypoints", options.minKeypoints)
    Util.checkCount("maxKeypoints", options.maxKeypoints)
    Util.checkOrder("minKeypoints", options.minKeypoints, "maxKeypoints", options.maxKeypoints)
    checkKeypointLimit("minKeypoints", options.minKeypoints)
    checkKeypointLimit("maxKeypoints", options.maxKeypoints)
    Util.checkOrder("minValue", options.minValue, "maxValue", options.maxValue)
    Util.checkOrder("minEnvelope", options.minEnvelope, "maxEnvelope", options.maxEnvelope)
    -- 크기/길이는 음수가 될 수 없으므로 음수 경계는 아무것도 통과시키지 못하거나 아무것도 막지 못한다
    -- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
    Util.checkNonNegative("minEnvelope", options.minEnvelope)
    Util.checkNonNegative("maxEnvelope", options.maxEnvelope)
    return Kind.New<<TNumberSequence>>(NumberSequenceKind, options, {
        minKeypoints = options.minKeypoints,
        maxKeypoints = options.maxKeypoints,
        minValue = options.minValue,
        maxValue = options.maxValue,
        minEnvelope = options.minEnvelope,
        maxEnvelope = options.maxEnvelope,
        sortedKeypointsOnly = options.sortedKeypointsOnly,
    })
end

return table.freeze({ factory = NumberSequence, kind = NumberSequenceKind })
