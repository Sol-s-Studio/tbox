--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 값은 float32 로 저장되므로, 그 값으로 계산한 크기(magnitude/너비/span 등)도 숫자 경계를 Util.toFloat32 로
-- 맞춰 비교한다. 성분 하나로 정해지는 경우(축에 평행한 벡터, 원점에 붙은 Rect 등)는 이것으로 정확해지고, 일반적인
-- 경우의 남은 오차는 RobloxApi.md 4절의 한계로 문서화되어 있다 (util.luau 참고)
const Util = require("../../util")

export type TRect = {
    min: Vector2?,
    max: Vector2?,
    minWidth: number?,
    maxWidth: number?,
    minHeight: number?,
    maxHeight: number?,
    normalizedOnly: boolean?,
} & Kind.Schema<Rect> & Types.NamedType<"Rect">
export type TRectOptions = Types.Merge<{
    min: Vector2?,
    max: Vector2?,
    minWidth: number?,
    maxWidth: number?,
    minHeight: number?,
    maxHeight: number?,
    normalizedOnly: boolean?,
}, Kind.SchemaOptions>

const function luauBuilder(_schema: TRect): string
    return "Rect"
end

const function formatter(_schema: TRect): string
    return "TRect"
end

const function runtimeTypeChecker(_schema: TRect, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "Rect" then
        return function()
            return Kind.TypeFailure(`Rect expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TRect, value: Rect): Kind.LazyFailure?
    -- NaN 과의 비교는 항상 거짓이라 아래 경계 검사를 그대로 통과해버린다. 어떤 필드를 비교하는 옵션을 지정했다면
    -- 그 필드의 NaN 은 범위 안에 있다고 할 수 없으므로 notNan 없이도 거부한다 (number.luau 와 같은 정책).
    -- normalizedOnly 는 Min 과 Max 를 서로 비교하므로 양쪽 모서리를 모두 본다.
    if schema.min or schema.normalizedOnly then
        if value.Min.X ~= value.Min.X then
            return function()
                return Kind.ConstraintFailure("min.x must not be nan")
            end
        elseif value.Min.Y ~= value.Min.Y then
            return function()
                return Kind.ConstraintFailure("min.y must not be nan")
            end
        end
    end
    if schema.max or schema.normalizedOnly then
        if value.Max.X ~= value.Max.X then
            return function()
                return Kind.ConstraintFailure("max.x must not be nan")
            end
        elseif value.Max.Y ~= value.Max.Y then
            return function()
                return Kind.ConstraintFailure("max.y must not be nan")
            end
        end
    end
    -- Width/Height 는 Max - Min 이라 모서리의 NaN 은 물론 inf - inf 로도 NaN 이 될 수 있으므로 값 자체를 본다
    if (schema.minWidth or schema.maxWidth) and value.Width ~= value.Width then
        return function()
            return Kind.ConstraintFailure("width must not be nan")
        end
    end
    if (schema.minHeight or schema.maxHeight) and value.Height ~= value.Height then
        return function()
            return Kind.ConstraintFailure("height must not be nan")
        end
    end

    -- 실제 Rect.new 는 모서리를 정렬해 Min <= Max 로 저장하므로(RobloxApi.md 4절) 이 검사는 손으로 만든 값이나
    -- 다른 출처(역직렬화 등)의 값을 위한 것이다. NaN 모서리는 위의 NaN 검사에서 먼저 걸린다
    if schema.normalizedOnly then
        if value.Min.X > value.Max.X or value.Min.Y > value.Max.Y then
            return function()
                return Kind.ConstraintFailure("rect must be normalized, expected Min.X <= Max.X and Min.Y <= Max.Y")
            end
        end
    end

    const max = schema.max
    if max then
        if value.Max.X > max.X then
            return function()
                return Kind.ConstraintFailure(`max.x too big. maximum allowed max.x value is {max.X}`)
            end
        elseif value.Max.Y > max.Y then
            return function()
                return Kind.ConstraintFailure(`max.y too big. maximum allowed max.y value is {max.Y}`)
            end
        end
    end

    const min = schema.min
    if min then
        if value.Min.X < min.X then
            return function()
                return Kind.ConstraintFailure(`min.x too small. minimum allowed min.x value is {min.X}`)
            end
        elseif value.Min.Y < min.Y then
            return function()
                return Kind.ConstraintFailure(`min.y too small. minimum allowed min.y value is {min.Y}`)
            end
        end
    end

    if schema.maxWidth and value.Width > Util.toFloat32(schema.maxWidth) then
        return function()
            return Kind.ConstraintFailure(`width too big. maximum allowed width is {schema.maxWidth}`)
        end
    end

    if schema.minWidth and value.Width < Util.toFloat32(schema.minWidth) then
        return function()
            return Kind.ConstraintFailure(`width too small. minimum allowed width is {schema.minWidth}`)
        end
    end

    if schema.maxHeight and value.Height > Util.toFloat32(schema.maxHeight) then
        return function()
            return Kind.ConstraintFailure(`height too big. maximum allowed height is {schema.maxHeight}`)
        end
    end

    if schema.minHeight and value.Height < Util.toFloat32(schema.minHeight) then
        return function()
            return Kind.ConstraintFailure(`height too small. minimum allowed height is {schema.minHeight}`)
        end
    end

    return nil
end

const RectKind = Kind.Kind("Rect", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "max", "maxHeight", "maxWidth", "min", "minHeight", "minWidth", "normalizedOnly" })

--- Creates a schema for a Roblox `Rect`.
---
--- `min` (Vector2) bounds the `Min` corner from below and `max` the `Max` corner from above.
--- `minWidth`, `maxWidth`, `minHeight` and `maxHeight` bound the size, compared as float32.
--- `normalizedOnly` requires `Min <= Max` on both axes; the engine normalizes corners, so in practice
--- only NaN components fail it. Errors at construction when bounds are out of order or NaN, or a size
--- bound is negative.
const function Rect(options: TRectOptions?): TRect
    options = options or ({} :: TRectOptions)
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    Util.checkOrder("minWidth", options.minWidth, "maxWidth", options.maxWidth)
    Util.checkOrder("minHeight", options.minHeight, "maxHeight", options.maxHeight)
    -- 크기/길이는 음수가 될 수 없으므로 음수 경계는 아무것도 통과시키지 못하거나 아무것도 막지 못한다
    -- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
    Util.checkNonNegative("minWidth", options.minWidth)
    Util.checkNonNegative("maxWidth", options.maxWidth)
    Util.checkNonNegative("minHeight", options.minHeight)
    Util.checkNonNegative("maxHeight", options.maxHeight)
    -- 한쪽 경계만 있어도 NaN 성분은 그 경계를 조용히 무력화하므로 항상 성분별로 검사한다 (nil 이면 통과)
    const min, max = options.min, options.max
    Util.checkOrder("min.x", min and min.X, "max.x", max and max.X)
    Util.checkOrder("min.y", min and min.Y, "max.y", max and max.Y)
    return Kind.New<<TRect>>(RectKind, options, {
        min = options.min,
        max = options.max,
        minWidth = options.minWidth,
        maxWidth = options.maxWidth,
        minHeight = options.minHeight,
        maxHeight = options.maxHeight,
        normalizedOnly = options.normalizedOnly,
    })
end

return table.freeze({ factory = Rect, kind = RectKind })
