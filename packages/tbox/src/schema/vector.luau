--!strict

const Kind = require("../kind")
const Types = require("../types")
-- 네이티브 vector 성분도 float32 로 저장되므로(vector.create(0.1, 0, 0).x == 0.10000000149011612) magnitude 경계를
-- Roblox Vector 처럼 Util.toFloat32 로 맞춰 비교한다
const Util = require("../util")

export type TVector = {
    minMagnitude: number?,
    maxMagnitude: number?,
    min: vector?,
    max: vector?,
    notNan: boolean?,
    notInf: boolean?,
} & Kind.Schema<vector> & Types.NamedType<"Vector">
export type TVectorOptions = Types.Merge<
    { minMagnitude: number?, maxMagnitude: number?, min: vector?, max: vector?, notNan: boolean?, notInf: boolean? },
    Kind.SchemaOptions
>

const function luauBuilder(schema: TVector): string
    return "vector"
end

const function formatter(schema: TVector): string
    return "TVector"
end

const function runtimeTypeChecker(schema: TVector, value: any): Kind.LazyFailure?
    const ty = typeof(value)

    -- Roblox 에서는 네이티브 vector 가 곧 Vector3 이라 typeof(vector.create(...)) 가 "Vector3" 이다
    -- (Studio 에서 확인, RobloxApi.md 4절). 같은 값이므로 둘 다 받는다. standalone luau 에서는 "vector" 다.
    if ty ~= "vector" and ty ~= "Vector3" then
        return function()
            return Kind.TypeFailure(`vector expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TVector, value: vector): Kind.LazyFailure?
    -- 성분에 NaN 이 있으면 magnitude 비교와 성분 비교가 모두 거짓이 되어 아래 검사를 전부 통과해버린다.
    -- 범위를 지정했다면 NaN 은 그 범위 안에 있다고 할 수 없으므로 거부한다 (number.luau 와 같은 정책).
    if schema.notNan or schema.maxMagnitude or schema.minMagnitude or schema.max or schema.min then
        if value.x ~= value.x then
            return function()
                return Kind.ConstraintFailure("x component must not be nan")
            end
        elseif value.y ~= value.y then
            return function()
                return Kind.ConstraintFailure("y component must not be nan")
            end
        elseif value.z ~= value.z then
            return function()
                return Kind.ConstraintFailure("z component must not be nan")
            end
        end
    end

    -- 무한대 성분은 비교가 정상 동작해 범위에는 걸리지만, 범위 없이 유한한 값만 받고 싶을 때를 위한 옵션이다
    -- (TNumber.notInf, Roblox Vector2/Vector3 와 같은 이름)
    if schema.notInf then
        if math.abs(value.x) == math.huge then
            return function()
                return Kind.ConstraintFailure("x component must not be inf")
            end
        elseif math.abs(value.y) == math.huge then
            return function()
                return Kind.ConstraintFailure("y component must not be inf")
            end
        elseif math.abs(value.z) == math.huge then
            return function()
                return Kind.ConstraintFailure("z component must not be inf")
            end
        end
    end

    local magnitude: number?

    if schema.maxMagnitude then
        if magnitude == nil then
            magnitude = vector.magnitude(value)
        end
        if (magnitude :: number) > Util.toFloat32(schema.maxMagnitude) then
            return function()
                return Kind.ConstraintFailure(`vector too long. maximum allowed magnitude is {schema.maxMagnitude}`)
            end
        end
    end
    if schema.minMagnitude then
        if magnitude == nil then
            magnitude = vector.magnitude(value)
        end
        if (magnitude :: number) < Util.toFloat32(schema.minMagnitude) then
            return function()
                return Kind.ConstraintFailure(`vector too short. minimum allowed magnitude is {schema.minMagnitude}`)
            end
        end
    end
    const max = schema.max
    if max then
        if value.x > max.x then
            return function()
                return Kind.ConstraintFailure(`x value too big. maximum allowed x value is {max.x}`)
            end
        elseif value.y > max.y then
            return function()
                return Kind.ConstraintFailure(`y value too big. maximum allowed y value is {max.y}`)
            end
        elseif value.z > max.z then
            return function()
                return Kind.ConstraintFailure(`z value too big. maximum allowed z value is {max.z}`)
            end
        end
    end
    const min = schema.min
    if min then
        if value.x < min.x then
            return function()
                return Kind.ConstraintFailure(`x value too small. minimum allowed x value is {min.x}`)
            end
        elseif value.y < min.y then
            return function()
                return Kind.ConstraintFailure(`y value too small. minimum allowed y value is {min.y}`)
            end
        elseif value.z < min.z then
            return function()
                return Kind.ConstraintFailure(`z value too small. minimum allowed z value is {min.z}`)
            end
        end
    end

    return nil
end

const VectorKind = Kind.Kind("Vector", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "max", "maxMagnitude", "min", "minMagnitude", "notInf", "notNan" })

--- Creates a schema for a native Luau `vector`.
---
--- In Roblox `typeof` reports such a value as `"Vector3"`, so both are accepted. `min` and `max`
--- (vectors) bound each component; `minMagnitude` and `maxMagnitude` bound the length, compared as
--- float32. `notNan` and `notInf` reject NaN or infinite components; NaN is also rejected whenever a
--- bound is set. Errors at construction when bounds are out of order or NaN, or `maxMagnitude` is negative.
const function Vector(options: TVectorOptions?): TVector
    options = options or ({} :: TVectorOptions)
    Util.checkOrder("minMagnitude", options.minMagnitude, "maxMagnitude", options.maxMagnitude)
    -- 크기/길이는 음수가 될 수 없으므로 음수 경계는 아무것도 통과시키지 못하거나 아무것도 막지 못한다
    -- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
    Util.checkNonNegative("maxMagnitude", options.maxMagnitude)
    const min, max = options.min, options.max
    -- 한쪽 경계만 있어도 NaN 성분은 그 경계를 조용히 무력화하므로 항상 성분별로 검사한다 (nil 이면 통과)
    Util.checkOrder("min.x", min and min.x, "max.x", max and max.x)
    Util.checkOrder("min.y", min and min.y, "max.y", max and max.y)
    Util.checkOrder("min.z", min and min.z, "max.z", max and max.z)
    return Kind.New<<TVector>>(VectorKind, options, {
        minMagnitude = options.minMagnitude,
        maxMagnitude = options.maxMagnitude,
        min = options.min,
        max = options.max,
        notNan = options.notNan,
        notInf = options.notInf,
    })
end

return table.freeze({ factory = Vector, kind = VectorKind })
