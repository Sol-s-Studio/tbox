--!strict

const Kind = require("../../kind")
const Types = require("../../types")
const Util = require("../../util")

export type TColor3 =
    { min: Color3?, max: Color3?, clampedOnly: boolean?, notNan: boolean? }
    & Kind.Schema<Color3>
    & Types.NamedType<"Color3">
export type TColor3Options = Types.Merge<
    { min: Color3?, max: Color3?, clampedOnly: boolean?, notNan: boolean? },
    Kind.SchemaOptions
>

const function luauBuilder(_schema: TColor3): string
    return "Color3"
end

const function formatter(_schema: TColor3): string
    return "TColor3"
end

const function runtimeTypeChecker(_schema: TColor3, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "Color3" then
        return function()
            return Kind.TypeFailure(`Color3 expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TColor3, value: Color3): Kind.LazyFailure?
    -- Color3.new 은 nan 성분도 그대로 저장한다. NaN 과의 비교는 항상 거짓이라 아래 범위 검사를 그대로
    -- 통과해버리므로, 범위(min / max / clampedOnly)를 지정했다면 notNan 없이도 거부한다 (number.luau 와 같은 정책)
    if schema.notNan or schema.min or schema.max or schema.clampedOnly then
        if value.R ~= value.R then
            return function()
                return Kind.ConstraintFailure("r component must not be nan")
            end
        end

        if value.G ~= value.G then
            return function()
                return Kind.ConstraintFailure("g component must not be nan")
            end
        end

        if value.B ~= value.B then
            return function()
                return Kind.ConstraintFailure("b component must not be nan")
            end
        end
    end

    if schema.clampedOnly then
        -- Color3.new 은 0~1 범위 밖 값도 그대로 저장하므로 별도로 검사해야 한다.
        -- not (0 <= v <= 1) 형태라 위 검사가 없더라도 NaN 성분은 실패한다
        if not (value.R >= 0 and value.R <= 1 and value.G >= 0 and value.G <= 1 and value.B >= 0 and value.B <= 1) then
            return function()
                return Kind.ConstraintFailure("color components must be within 0 and 1")
            end
        end
    end

    const max = schema.max
    if max then
        if value.R > max.R then
            return function()
                return Kind.ConstraintFailure(`r value too big. maximum allowed r value is {max.R}`)
            end
        elseif value.G > max.G then
            return function()
                return Kind.ConstraintFailure(`g value too big. maximum allowed g value is {max.G}`)
            end
        elseif value.B > max.B then
            return function()
                return Kind.ConstraintFailure(`b value too big. maximum allowed b value is {max.B}`)
            end
        end
    end

    const min = schema.min
    if min then
        if value.R < min.R then
            return function()
                return Kind.ConstraintFailure(`r value too small. minimum allowed r value is {min.R}`)
            end
        elseif value.G < min.G then
            return function()
                return Kind.ConstraintFailure(`g value too small. minimum allowed g value is {min.G}`)
            end
        elseif value.B < min.B then
            return function()
                return Kind.ConstraintFailure(`b value too small. minimum allowed b value is {min.B}`)
            end
        end
    end

    return nil
end

const Color3Kind = Kind.Kind("Color3", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "clampedOnly", "max", "min", "notNan" })

--- Creates a schema for a Roblox `Color3`.
---
--- `min` and `max` (Color3) bound each component. `clampedOnly` requires every component within 0 and
--- 1, which `Color3.new` does not enforce. `notNan` rejects NaN components; NaN is also rejected
--- whenever a bound or `clampedOnly` is set, because the engine stores NaN as given.
--- Errors at construction when `min` is above `max` in a component or a bound is NaN.
const function Color3(options: TColor3Options?): TColor3
    options = options or ({} :: TColor3Options)
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    -- 한쪽 경계만 있어도 NaN 성분은 그 경계를 조용히 무력화하므로 항상 성분별로 검사한다 (nil 이면 통과)
    const min, max = options.min, options.max
    Util.checkOrder("min.r", min and min.R, "max.r", max and max.R)
    Util.checkOrder("min.g", min and min.G, "max.g", max and max.G)
    Util.checkOrder("min.b", min and min.B, "max.b", max and max.B)
    return Kind.New<<TColor3>>(Color3Kind, options, {
        min = options.min,
        max = options.max,
        clampedOnly = options.clampedOnly,
        notNan = options.notNan,
    })
end

return table.freeze({ factory = Color3, kind = Color3Kind })
