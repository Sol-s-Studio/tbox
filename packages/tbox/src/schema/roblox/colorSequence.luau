--!strict

const Kind = require("../../kind")
const Types = require("../../types")
const Util = require("../../util")

export type TColorSequence = {
    minKeypoints: number?,
    maxKeypoints: number?,
    sortedKeypointsOnly: boolean?,
    color: Kind.Schema<Color3>?,
} & Kind.Schema<ColorSequence> & Types.NamedType<"ColorSequence">
export type TColorSequenceOptions = Types.Merge<{
    minKeypoints: number?,
    maxKeypoints: number?,
    sortedKeypointsOnly: boolean?,
    color: Kind.Schema<Color3>?,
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

const function luauBuilder(_schema: TColorSequence): string
    return "ColorSequence"
end

const function formatter(_schema: TColorSequence): string
    return "TColorSequence"
end

-- 키포인트 색의 실패는 ColorSequenceKeypoint 의 color 와 같은 모양으로 두 단계로 감싼다: 경로가 { 번호, "Value" } 가 된다
const function wrapColorFailure(index: number, failed: Kind.LazyFailure, stage: string): Kind.Failure
    return Kind.WrapFailure(
        index,
        Kind.WrapFailure("Value", failed(), `keypoint color {stage} check failed.`),
        `color sequence keypoint {stage} check failed at index {index}.`
    )
end

const function runtimeTypeChecker(schema: TColorSequence, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "ColorSequence" then
        return function()
            return Kind.TypeFailure(`ColorSequence expected, but got {ty}`)
        end
    end

    -- Value 는 언제나 Color3 이지만 color 스키마가 Union 이나 사용자 종류면 타입 단계에서도 거부할 수 있다
    const color = schema.color
    if color then
        for index, keypoint in value.Keypoints do
            const check = color:checkType(keypoint.Value)
            if check then
                -- 클로저 안에서는 if 의 좁히기가 풀리므로 타입을 적은 지역으로 받는다 (luau-kb unions-singletons)
                const failed: Kind.LazyFailure = check
                return function()
                    return wrapColorFailure(index, failed, "type")
                end
            end
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TColorSequence, value: ColorSequence): Kind.LazyFailure?
    const keypoints = value.Keypoints
    const len = #keypoints

    if schema.maxKeypoints and len > schema.maxKeypoints then
        return function()
            return Kind.ConstraintFailure(`too many keypoints. maximum allowed keypoint count is {schema.maxKeypoints}`)
        end
    end

    if schema.minKeypoints and len < schema.minKeypoints then
        return function()
            return Kind.ConstraintFailure(`too few keypoints. minimum allowed keypoint count is {schema.minKeypoints}`)
        end
    end

    if schema.sortedKeypointsOnly then
        -- 아래 규칙들은 엔진이 생성 시점에 이미 강제하지만, 명시적으로 켜졌을 때만 다시 확인한다
        if len < 2 then
            return function()
                return Kind.ConstraintFailure(`color sequence must have at least 2 keypoints, but got {len}`)
            end
        end

        if keypoints[1].Time ~= 0 then
            return function()
                return Kind.ConstraintFailure(`first keypoint time must be 0, but got {keypoints[1].Time}`)
            end
        end

        if keypoints[len].Time ~= 1 then
            return function()
                return Kind.ConstraintFailure(`last keypoint time must be 1, but got {keypoints[len].Time}`)
            end
        end

        for index = 2, len do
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

    const color = schema.color
    if color then
        for index, keypoint in keypoints do
            const check = color:checkConstraints(keypoint.Value)
            if check then
                const failed: Kind.LazyFailure = check
                return function()
                    return wrapColorFailure(index, failed, "constraint")
                end
            end
        end
    end

    return nil
end

const function inspectInner(schema: TColorSequence): { Kind.Schema<any> }
    return if schema.color then { schema.color } else {}
end

const ColorSequenceKind = Kind.Kind("ColorSequence", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
    children = inspectInner,
}, { "color", "maxKeypoints", "minKeypoints", "sortedKeypointsOnly" })

--- Creates a schema for a Roblox `ColorSequence`.
---
--- `minKeypoints` and `maxKeypoints` bound the keypoint count and must lie within the engine's
--- limit of 2 to 20. `sortedKeypointsOnly` checks the engine's own rules (at least 2 keypoints, first
--- time 0, last time 1, times in order); every real value already satisfies them, so it is off by
--- default. `color` is a schema that every keypoint's `Value` (the Color3) must match, such as
--- `Type.Color3({ clampedOnly = true })`; a failure's path is the keypoint index, then `"Value"`.
--- Errors at construction when a count is not a non-negative integer, is outside 2 to 20,
--- `minKeypoints > maxKeypoints`, or `color` is not a schema.
const function ColorSequence(options: TColorSequenceOptions?): TColorSequence
    options = options or ({} :: TColorSequenceOptions)
    -- 엔진은 키포인트 2~20개짜리 ColorSequence 만 만들 수 있다 (RobloxApi.md 4절). 이 범위 밖의 개수 경계는 모든 값을
    -- 거부하거나(min 21 이상, max 1 이하) 엔진이 만들 수 없는 개수를 허용한다고 오해하게 만들므로 만드는 시점에 거부한다
    Util.checkCount("minKeypoints", options.minKeypoints)
    Util.checkCount("maxKeypoints", options.maxKeypoints)
    Util.checkOrder("minKeypoints", options.minKeypoints, "maxKeypoints", options.maxKeypoints)
    checkKeypointLimit("minKeypoints", options.minKeypoints)
    checkKeypointLimit("maxKeypoints", options.maxKeypoints)
    if options.color ~= nil then
        Util.checkSchema("keypoint color", options.color)
    end
    return Kind.New<<TColorSequence>>(ColorSequenceKind, options, {
        minKeypoints = options.minKeypoints,
        maxKeypoints = options.maxKeypoints,
        sortedKeypointsOnly = options.sortedKeypointsOnly,
        color = options.color,
    })
end

return table.freeze({ factory = ColorSequence, kind = ColorSequenceKind })
