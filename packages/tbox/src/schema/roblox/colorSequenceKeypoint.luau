--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 필드는 float32 로 저장되므로 숫자 경계를 Util.toFloat32 로 맞춰 비교한다 (util.luau 참고)
const Util = require("../../util")

export type TColorSequenceKeypoint =
    { minTime: number?, maxTime: number?, color: Kind.Schema<Color3>? }
    & Kind.Schema<ColorSequenceKeypoint>
    & Types.NamedType<"ColorSequenceKeypoint">
export type TColorSequenceKeypointOptions = Types.Merge<
    { minTime: number?, maxTime: number?, color: Kind.Schema<Color3>? },
    Kind.SchemaOptions
>

const function luauBuilder(_schema: TColorSequenceKeypoint): string
    return "ColorSequenceKeypoint"
end

const function formatter(_schema: TColorSequenceKeypoint): string
    return "TColorSequenceKeypoint"
end

const function runtimeTypeChecker(schema: TColorSequenceKeypoint, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "ColorSequenceKeypoint" then
        return function()
            return Kind.TypeFailure(`ColorSequenceKeypoint expected, but got {ty}`)
        end
    end

    -- Value 는 언제나 Color3 이지만 color 스키마가 Union 이나 사용자 종류면 타입 단계에서도 거부할 수 있다.
    -- Array 처럼 안쪽 타입 검사는 타입 단계에, 제약 검사는 제약 단계에 둔다
    const color = schema.color
    if color then
        const check = color:checkType(value.Value)
        if check then
            -- 클로저 안에서는 if 의 좁히기가 풀리므로 타입을 적은 지역으로 받는다 (luau-kb unions-singletons)
            const failed: Kind.LazyFailure = check
            return function()
                return Kind.WrapFailure("Value", failed(), "keypoint color type check failed.")
            end
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TColorSequenceKeypoint, value: ColorSequenceKeypoint): Kind.LazyFailure?
    -- NaN 과의 비교는 항상 거짓이라 아래 경계 검사를 그대로 통과해버린다. 경계를 지정했다면 NaN 은 그 범위
    -- 안이라고 할 수 없으므로 거부한다 (number.luau 와 같은 정책)
    if (schema.minTime or schema.maxTime) and value.Time ~= value.Time then
        return function()
            return Kind.ConstraintFailure("time must not be nan")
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

    const color = schema.color
    if color then
        const check = color:checkConstraints(value.Value)
        if check then
            const failed: Kind.LazyFailure = check
            return function()
                return Kind.WrapFailure("Value", failed(), "keypoint color constraint check failed.")
            end
        end
    end

    return nil
end

const function inspectInner(schema: TColorSequenceKeypoint): { Kind.Schema<any> }
    return if schema.color then { schema.color } else {}
end

const ColorSequenceKeypointKind = Kind.Kind("ColorSequenceKeypoint", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
    children = inspectInner,
}, { "color", "maxTime", "minTime" })

--- Creates a schema for a Roblox `ColorSequenceKeypoint`.
---
--- `minTime` and `maxTime` bound `Time`, compared as float32 like the stored field. A keypoint made
--- outside a sequence can have any `Time`. NaN is rejected when a bound is set. `color` is a schema
--- that `Value` (the Color3) must match, such as `Type.Color3({ clampedOnly = true })`; its failure
--- path ends in `"Value"`.
--- Errors at construction when the bounds are out of order or NaN, or `color` is not a schema.
const function ColorSequenceKeypoint(options: TColorSequenceKeypointOptions?): TColorSequenceKeypoint
    options = options or ({} :: TColorSequenceKeypointOptions)
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    Util.checkOrder("minTime", options.minTime, "maxTime", options.maxTime)
    if options.color ~= nil then
        Util.checkSchema("keypoint color", options.color)
    end
    return Kind.New<<TColorSequenceKeypoint>>(ColorSequenceKeypointKind, options, {
        minTime = options.minTime,
        maxTime = options.maxTime,
        color = options.color,
    })
end

return table.freeze({ factory = ColorSequenceKeypoint, kind = ColorSequenceKeypointKind })
