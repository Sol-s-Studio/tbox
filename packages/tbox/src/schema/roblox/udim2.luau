--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 필드는 float32 로 저장되므로 숫자 경계를 Util.toFloat32 로 맞춰 비교한다 (util.luau 참고)
const Util = require("../../util")

-- UDim2 의 X, Y 는 서로 독립적인 UDim 이므로 수치 범위 제약은 축별로 분리한다.
-- (예: 가로는 스케일로 꽉 채우고 세로만 오프셋 상한을 두는 UI 가 흔하다)
-- 반면 scaleOnly / offsetOnly / integerOffsetOnly 는 "이 UDim2 가 어떤 성격의 값인가" 에
-- 대한 제약이므로 두 축에 공통으로 적용한다.
-- 옵션에는 UDim 과 같은 이름(minScale/maxScale/minOffset/maxOffset)도 받아 두 축의 기본값으로 쓴다. 이 이름을 받지 않으면
-- 주어도 타입 에러 없이 조용히 무시돼 아무것도 막지 못한다. 축별 이름을 함께 주면 축별 이름이 이긴다.
export type TUDim2 = {
    minXScale: number?,
    maxXScale: number?,
    minXOffset: number?,
    maxXOffset: number?,
    minYScale: number?,
    maxYScale: number?,
    minYOffset: number?,
    maxYOffset: number?,
    integerOffsetOnly: boolean?,
    scaleOnly: boolean?,
    offsetOnly: boolean?,
} & Kind.Schema<UDim2> & Types.NamedType<"UDim2">
export type TUDim2Options = Types.Merge<{
    minXScale: number?,
    maxXScale: number?,
    minXOffset: number?,
    maxXOffset: number?,
    minYScale: number?,
    maxYScale: number?,
    minYOffset: number?,
    maxYOffset: number?,
    minScale: number?,
    maxScale: number?,
    minOffset: number?,
    maxOffset: number?,
    integerOffsetOnly: boolean?,
    scaleOnly: boolean?,
    offsetOnly: boolean?,
}, Kind.SchemaOptions>

const function luauBuilder(_schema: TUDim2): string
    return "UDim2"
end

const function formatter(_schema: TUDim2): string
    return "TUDim2"
end

const function runtimeTypeChecker(_schema: TUDim2, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "UDim2" then
        return function()
            return Kind.TypeFailure(`UDim2 expected, but got {ty}`)
        end
    end
    return nil
end

-- 한 축(UDim) 에 대한 검사. 축별 수치 제약은 인자로 받고, 공통 불리언 제약은 schema 에서 읽는다.
-- 에러 메시지에는 어느 축인지(prefix) 를 남긴다.
const function checkAxis(
    prefix: string,
    schema: TUDim2,
    value: UDim,
    minScale: number?,
    maxScale: number?,
    minOffset: number?,
    maxOffset: number?
): Kind.LazyFailure?
    if schema.scaleOnly and value.Offset ~= 0 then
        return function()
            return Kind.ConstraintFailure(`{prefix} offset must be zero when scaleOnly is set, but got {value.Offset}`)
        end
    end

    if schema.offsetOnly and value.Scale ~= 0 then
        return function()
            return Kind.ConstraintFailure(`{prefix} scale must be zero when offsetOnly is set, but got {value.Scale}`)
        end
    end

    if schema.integerOffsetOnly and value.Offset % 1 ~= 0 then
        return function()
            return Kind.ConstraintFailure(`{prefix} offset must be an integer, but got {value.Offset}`)
        end
    end

    -- NaN 과의 비교는 항상 거짓이라 아래 경계 검사를 그대로 통과해버린다. 이 축에 경계를 지정했다면 NaN 은
    -- 그 범위 안이라고 할 수 없으므로 거부한다 (number.luau, udim.luau 와 같은 정책).
    if (minScale or maxScale) and value.Scale ~= value.Scale then
        return function()
            return Kind.ConstraintFailure(`{prefix} scale must not be nan`)
        end
    end

    if (minOffset or maxOffset) and value.Offset ~= value.Offset then
        return function()
            return Kind.ConstraintFailure(`{prefix} offset must not be nan`)
        end
    end

    if maxScale and value.Scale > Util.toFloat32(maxScale) then
        return function()
            return Kind.ConstraintFailure(`{prefix} scale too big. maximum allowed {prefix} scale is {maxScale}`)
        end
    end

    if minScale and value.Scale < Util.toFloat32(minScale) then
        return function()
            return Kind.ConstraintFailure(`{prefix} scale too small. minimum allowed {prefix} scale is {minScale}`)
        end
    end

    if maxOffset and value.Offset > maxOffset then
        return function()
            return Kind.ConstraintFailure(`{prefix} offset too big. maximum allowed {prefix} offset is {maxOffset}`)
        end
    end

    if minOffset and value.Offset < minOffset then
        return function()
            return Kind.ConstraintFailure(`{prefix} offset too small. minimum allowed {prefix} offset is {minOffset}`)
        end
    end

    return nil
end

const function runtimeConstraintChecker(schema: TUDim2, value: UDim2): Kind.LazyFailure?
    return checkAxis("x", schema, value.X, schema.minXScale, schema.maxXScale, schema.minXOffset, schema.maxXOffset)
        or checkAxis("y", schema, value.Y, schema.minYScale, schema.maxYScale, schema.minYOffset, schema.maxYOffset)
end

const UDim2Kind = Kind.Kind("UDim2", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, {
    "integerOffsetOnly",
    "maxOffset",
    "maxScale",
    "maxXOffset",
    "maxXScale",
    "maxYOffset",
    "maxYScale",
    "minOffset",
    "minScale",
    "minXOffset",
    "minXScale",
    "minYOffset",
    "minYScale",
    "offsetOnly",
    "scaleOnly",
})

--- Creates a schema for a Roblox `UDim2`; the X and Y axes have separate bounds.
---
--- `minXScale`, `maxXScale`, `minXOffset`, `maxXOffset` and the `Y` options bound one axis each.
--- `minScale`, `maxScale`, `minOffset` and `maxOffset` set both axes; a per-axis option given as well
--- wins for its axis. `integerOffsetOnly`, `scaleOnly` and `offsetOnly` apply to both axes as in
--- `UDim`, and failure messages name the axis (`x` or `y`). Errors at construction when `scaleOnly`
--- and `offsetOnly` are both set, or an axis's bounds are out of order or NaN.
const function UDim2(options: TUDim2Options?): TUDim2
    options = options or ({} :: TUDim2Options)
    -- scaleOnly 와 offsetOnly 를 함께 켜면 두 성분이 모두 0 인 값만 통과하는데, 그런 의도라면 Singleton 등으로
    -- 표현해야 할 모순된 조합이므로 만드는 시점에 거부한다
    if options.scaleOnly and options.offsetOnly then
        error("scaleOnly and offsetOnly cannot be used together", 2)
    end
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    -- 축별 경계가 없으면 공용 경계(minScale 등)로 대체되므로, 대체가 끝난 값끼리 비교한다
    for _, axis in { "X", "Y" } do
        Util.checkOrder(
            `min{axis}Scale`,
            (options :: any)[`min{axis}Scale`] or options.minScale,
            `max{axis}Scale`,
            (options :: any)[`max{axis}Scale`] or options.maxScale
        )
        Util.checkOrder(
            `min{axis}Offset`,
            (options :: any)[`min{axis}Offset`] or options.minOffset,
            `max{axis}Offset`,
            (options :: any)[`max{axis}Offset`] or options.maxOffset
        )
    end
    return Kind.New<<TUDim2>>(UDim2Kind, options, {
        minXScale = options.minXScale or options.minScale,
        maxXScale = options.maxXScale or options.maxScale,
        minXOffset = options.minXOffset or options.minOffset,
        maxXOffset = options.maxXOffset or options.maxOffset,
        minYScale = options.minYScale or options.minScale,
        maxYScale = options.maxYScale or options.maxScale,
        minYOffset = options.minYOffset or options.minOffset,
        maxYOffset = options.maxYOffset or options.maxOffset,
        integerOffsetOnly = options.integerOffsetOnly,
        scaleOnly = options.scaleOnly,
        offsetOnly = options.offsetOnly,
    })
end

return table.freeze({ factory = UDim2, kind = UDim2Kind })
