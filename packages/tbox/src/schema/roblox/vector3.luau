--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 값은 float32 로 저장되므로, 그 값으로 계산한 크기(magnitude/너비/span 등)도 숫자 경계를 Util.toFloat32 로
-- 맞춰 비교한다. 성분 하나로 정해지는 경우(축에 평행한 벡터, 원점에 붙은 Rect 등)는 이것으로 정확해지고, 일반적인
-- 경우의 남은 오차는 RobloxApi.md 4절의 한계로 문서화되어 있다 (util.luau 참고)
const Util = require("../../util")

export type TVector3 = {
    min: Vector3?,
    max: Vector3?,
    minMagnitude: number?,
    maxMagnitude: number?,
    integerOnly: boolean?,
    notNan: boolean?,
    notInf: boolean?,
} & Kind.Schema<Vector3> & Types.NamedType<"Vector3">
export type TVector3Options = Types.Merge<{
    min: Vector3?,
    max: Vector3?,
    minMagnitude: number?,
    maxMagnitude: number?,
    integerOnly: boolean?,
    notNan: boolean?,
    notInf: boolean?,
}, Kind.SchemaOptions>

const function luauBuilder(_schema: TVector3): string
    return "Vector3"
end

const function formatter(_schema: TVector3): string
    return "TVector3"
end

const function runtimeTypeChecker(_schema: TVector3, value: any): Kind.LazyFailure?
    const ty = typeof(value)

    if ty ~= "Vector3" then
        return function()
            return Kind.TypeFailure(`Vector3 expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TVector3, value: Vector3): Kind.LazyFailure?
    -- NaN 성분은 magnitude 비교와 성분 비교를 모두 그대로 통과해버린다. 범위를 하나라도 지정했다면 NaN 은
    -- 그 범위 안이라고 할 수 없으므로 notNan 없이도 거부한다 (number.luau, vector.luau 와 같은 정책)
    if schema.notNan or schema.min or schema.max or schema.minMagnitude or schema.maxMagnitude then
        if value.X ~= value.X then
            return function()
                return Kind.ConstraintFailure("x component must not be nan")
            end
        elseif value.Y ~= value.Y then
            return function()
                return Kind.ConstraintFailure("y component must not be nan")
            end
        elseif value.Z ~= value.Z then
            return function()
                return Kind.ConstraintFailure("z component must not be nan")
            end
        end
    end

    -- 무한대 성분은 비교가 정상 동작해서 범위가 있으면 걸리지만, 범위 없이 유한한 값만 받고 싶을 때를 위한 옵션이다
    -- (TNumber.notInf 와 같은 이름)
    if schema.notInf then
        if math.abs(value.X) == math.huge then
            return function()
                return Kind.ConstraintFailure("x component must not be inf")
            end
        elseif math.abs(value.Y) == math.huge then
            return function()
                return Kind.ConstraintFailure("y component must not be inf")
            end
        elseif math.abs(value.Z) == math.huge then
            return function()
                return Kind.ConstraintFailure("z component must not be inf")
            end
        end
    end

    if schema.integerOnly then
        if value.X % 1 ~= 0 then
            return function()
                return Kind.ConstraintFailure(`x component must be an integer, but got {value.X}`)
            end
        elseif value.Y % 1 ~= 0 then
            return function()
                return Kind.ConstraintFailure(`y component must be an integer, but got {value.Y}`)
            end
        elseif value.Z % 1 ~= 0 then
            return function()
                return Kind.ConstraintFailure(`z component must be an integer, but got {value.Z}`)
            end
        end
    end

    -- magnitude 는 필요할 때만 계산해 재사용한다
    local magnitude: number?

    if schema.maxMagnitude then
        if magnitude == nil then
            magnitude = value.Magnitude
        end
        if (magnitude :: number) > Util.toFloat32(schema.maxMagnitude) then
            return function()
                return Kind.ConstraintFailure(`vector too long. maximum allowed magnitude is {schema.maxMagnitude}`)
            end
        end
    end
    if schema.minMagnitude then
        if magnitude == nil then
            magnitude = value.Magnitude
        end
        if (magnitude :: number) < Util.toFloat32(schema.minMagnitude) then
            return function()
                return Kind.ConstraintFailure(`vector too short. minimum allowed magnitude is {schema.minMagnitude}`)
            end
        end
    end

    const max = schema.max
    if max then
        if value.X > max.X then
            return function()
                return Kind.ConstraintFailure(`x value too big. maximum allowed x value is {max.X}`)
            end
        elseif value.Y > max.Y then
            return function()
                return Kind.ConstraintFailure(`y value too big. maximum allowed y value is {max.Y}`)
            end
        elseif value.Z > max.Z then
            return function()
                return Kind.ConstraintFailure(`z value too big. maximum allowed z value is {max.Z}`)
            end
        end
    end
    const min = schema.min
    if min then
        if value.X < min.X then
            return function()
                return Kind.ConstraintFailure(`x value too small. minimum allowed x value is {min.X}`)
            end
        elseif value.Y < min.Y then
            return function()
                return Kind.ConstraintFailure(`y value too small. minimum allowed y value is {min.Y}`)
            end
        elseif value.Z < min.Z then
            return function()
                return Kind.ConstraintFailure(`z value too small. minimum allowed z value is {min.Z}`)
            end
        end
    end

    return nil
end

const Vector3Kind = Kind.Kind("Vector3", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "integerOnly", "max", "maxMagnitude", "min", "minMagnitude", "notInf", "notNan" })

--- Creates a schema for a Roblox `Vector3`.
---
--- `min` and `max` (Vector3) bound each component; `minMagnitude` and `maxMagnitude` bound
--- `Magnitude`, compared as float32. `integerOnly` requires whole components. `notNan` and `notInf`
--- reject NaN or infinite components; NaN is also rejected whenever a bound is set, because the engine
--- stores NaN components as given. Errors at construction when bounds are out of order or NaN, or
--- `maxMagnitude` is negative.
const function Vector3(options: TVector3Options?): TVector3
    options = options or ({} :: TVector3Options)
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    Util.checkOrder("minMagnitude", options.minMagnitude, "maxMagnitude", options.maxMagnitude)
    -- 크기/길이는 음수가 될 수 없으므로 음수 경계는 아무것도 통과시키지 못하거나 아무것도 막지 못한다
    -- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
    Util.checkNonNegative("maxMagnitude", options.maxMagnitude)
    -- 한쪽 경계만 있어도 NaN 성분은 그 경계를 조용히 무력화하므로 항상 성분별로 검사한다 (nil 이면 통과)
    const min, max = options.min, options.max
    Util.checkOrder("min.x", min and min.X, "max.x", max and max.X)
    Util.checkOrder("min.y", min and min.Y, "max.y", max and max.Y)
    Util.checkOrder("min.z", min and min.Z, "max.z", max and max.Z)
    return Kind.New<<TVector3>>(Vector3Kind, options, {
        min = options.min,
        max = options.max,
        minMagnitude = options.minMagnitude,
        maxMagnitude = options.maxMagnitude,
        integerOnly = options.integerOnly,
        notNan = options.notNan,
        notInf = options.notInf,
    })
end

return table.freeze({ factory = Vector3, kind = Vector3Kind })
