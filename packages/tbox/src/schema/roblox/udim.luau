--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 필드는 float32 로 저장되므로 숫자 경계를 Util.toFloat32 로 맞춰 비교한다 (util.luau 참고)
const Util = require("../../util")

export type TUDim = {
    minScale: number?,
    maxScale: number?,
    minOffset: number?,
    maxOffset: number?,
    integerOffsetOnly: boolean?,
    scaleOnly: boolean?,
    offsetOnly: boolean?,
} & Kind.Schema<UDim> & Types.NamedType<"UDim">
export type TUDimOptions = Types.Merge<{
    minScale: number?,
    maxScale: number?,
    minOffset: number?,
    maxOffset: number?,
    integerOffsetOnly: boolean?,
    scaleOnly: boolean?,
    offsetOnly: boolean?,
}, Kind.SchemaOptions>

const function luauBuilder(_schema: TUDim): string
    return "UDim"
end

const function formatter(_schema: TUDim): string
    return "TUDim"
end

const function runtimeTypeChecker(_schema: TUDim, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "UDim" then
        return function()
            return Kind.TypeFailure(`UDim expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TUDim, value: UDim): Kind.LazyFailure?
    -- scaleOnly / offsetOnly 는 생성자가 강제하지 않는 조합 제약이라 여기서 검사한다
    if schema.scaleOnly and value.Offset ~= 0 then
        return function()
            return Kind.ConstraintFailure(`offset must be zero when scaleOnly is set, but got {value.Offset}`)
        end
    end

    if schema.offsetOnly and value.Scale ~= 0 then
        return function()
            return Kind.ConstraintFailure(`scale must be zero when offsetOnly is set, but got {value.Scale}`)
        end
    end

    if schema.integerOffsetOnly and value.Offset % 1 ~= 0 then
        return function()
            return Kind.ConstraintFailure(`offset must be an integer, but got {value.Offset}`)
        end
    end

    -- NaN 과의 비교는 항상 거짓이라 아래 경계 검사를 그대로 통과해버린다. 경계를 지정했다면 NaN 은 그 범위
    -- 안이라고 할 수 없으므로 거부한다 (number.luau 와 같은 정책). 위의 scaleOnly / offsetOnly /
    -- integerOffsetOnly 는 NaN 이면 이미 실패하므로(NaN ~= 0) 그 메시지를 바꾸지 않도록 그 뒤에 둔다.
    if (schema.minScale or schema.maxScale) and value.Scale ~= value.Scale then
        return function()
            return Kind.ConstraintFailure("scale must not be nan")
        end
    end

    if (schema.minOffset or schema.maxOffset) and value.Offset ~= value.Offset then
        return function()
            return Kind.ConstraintFailure("offset must not be nan")
        end
    end

    if schema.maxScale and value.Scale > Util.toFloat32(schema.maxScale) then
        return function()
            return Kind.ConstraintFailure(`scale too big. maximum allowed scale is {schema.maxScale}`)
        end
    end

    if schema.minScale and value.Scale < Util.toFloat32(schema.minScale) then
        return function()
            return Kind.ConstraintFailure(`scale too small. minimum allowed scale is {schema.minScale}`)
        end
    end

    if schema.maxOffset and value.Offset > schema.maxOffset then
        return function()
            return Kind.ConstraintFailure(`offset too big. maximum allowed offset is {schema.maxOffset}`)
        end
    end

    if schema.minOffset and value.Offset < schema.minOffset then
        return function()
            return Kind.ConstraintFailure(`offset too small. minimum allowed offset is {schema.minOffset}`)
        end
    end

    return nil
end

const UDimKind = Kind.Kind("UDim", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "integerOffsetOnly", "maxOffset", "maxScale", "minOffset", "minScale", "offsetOnly", "scaleOnly" })

--- Creates a schema for a Roblox `UDim`.
---
--- `minScale`/`maxScale` bound `Scale` (compared as float32) and `minOffset`/`maxOffset` bound
--- `Offset`. `scaleOnly` requires `Offset == 0` and `offsetOnly` requires `Scale == 0`.
--- `integerOffsetOnly` requires a whole `Offset`; a real UDim always passes, as the engine stores it
--- as a 32-bit integer. Errors at construction when `scaleOnly` and `offsetOnly` are both set, or
--- bounds are out of order or NaN.
const function UDim(options: TUDimOptions?): TUDim
    options = options or ({} :: TUDimOptions)
    -- scaleOnly 와 offsetOnly 를 함께 켜면 두 성분이 모두 0 인 값만 통과하는데, 그런 의도라면 Singleton 등으로
    -- 표현해야 할 모순된 조합이므로 만드는 시점에 거부한다
    if options.scaleOnly and options.offsetOnly then
        error("scaleOnly and offsetOnly cannot be used together", 2)
    end
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    Util.checkOrder("minScale", options.minScale, "maxScale", options.maxScale)
    Util.checkOrder("minOffset", options.minOffset, "maxOffset", options.maxOffset)
    return Kind.New<<TUDim>>(UDimKind, options, {
        minScale = options.minScale,
        maxScale = options.maxScale,
        minOffset = options.minOffset,
        maxOffset = options.maxOffset,
        integerOffsetOnly = options.integerOffsetOnly,
        scaleOnly = options.scaleOnly,
        offsetOnly = options.offsetOnly,
    })
end

return table.freeze({ factory = UDim, kind = UDimKind })
