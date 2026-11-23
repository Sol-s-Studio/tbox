--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 필드는 float32 로 저장되므로 숫자 경계를 Util.toFloat32 로 맞춰 비교한다 (util.luau 참고)
const Util = require("../../util")

-- Min/Max 는 32비트 float 로 저장되므로, 아주 큰 정수는 정밀도가 손실될 수 있다.
export type TNumberRange =
    { min: number?, max: number?, minSpan: number?, maxSpan: number?, nonEmptyOnly: boolean? }
    & Kind.Schema<NumberRange>
    & Types.NamedType<"NumberRange">
export type TNumberRangeOptions = Types.Merge<
    { min: number?, max: number?, minSpan: number?, maxSpan: number?, nonEmptyOnly: boolean? },
    Kind.SchemaOptions
>

const function luauBuilder(_schema: TNumberRange): string
    return "NumberRange"
end

const function formatter(_schema: TNumberRange): string
    return "TNumberRange"
end

const function runtimeTypeChecker(_schema: TNumberRange, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "NumberRange" then
        return function()
            return Kind.TypeFailure(`NumberRange expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TNumberRange, value: NumberRange): Kind.LazyFailure?
    -- 엔진이 Min <= Max 를 이미 보장하므로 순서 검사는 하지 않는다
    if schema.nonEmptyOnly and value.Min == value.Max then
        return function()
            return Kind.ConstraintFailure("range must not be empty. min and max must not be equal")
        end
    end

    -- NaN 과의 비교는 항상 거짓이라 아래 경계/폭 검사를 그대로 통과해버린다. 그 필드를 비교하는 옵션을
    -- 지정했다면 NaN 은 범위 안이라고 할 수 없으므로 거부한다 (number.luau 와 같은 정책). 폭(Max - Min)은
    -- 양 끝 모두에 의존하므로 minSpan / maxSpan 은 Min, Max 를 둘 다 본다.
    const hasSpanBound = schema.minSpan or schema.maxSpan
    if (schema.min or hasSpanBound) and value.Min ~= value.Min then
        return function()
            return Kind.ConstraintFailure("min must not be nan")
        end
    end

    if (schema.max or hasSpanBound) and value.Max ~= value.Max then
        return function()
            return Kind.ConstraintFailure("max must not be nan")
        end
    end

    if schema.max and value.Max > Util.toFloat32(schema.max) then
        return function()
            return Kind.ConstraintFailure(`max too big. maximum allowed max is {schema.max}`)
        end
    end

    if schema.min and value.Min < Util.toFloat32(schema.min) then
        return function()
            return Kind.ConstraintFailure(`min too small. minimum allowed min is {schema.min}`)
        end
    end

    const span = value.Max - value.Min
    if schema.maxSpan and span > Util.toFloat32(schema.maxSpan) then
        return function()
            return Kind.ConstraintFailure(`range too wide. maximum allowed span (max - min) is {schema.maxSpan}`)
        end
    end

    if schema.minSpan and span < Util.toFloat32(schema.minSpan) then
        return function()
            return Kind.ConstraintFailure(`range too narrow. minimum allowed span (max - min) is {schema.minSpan}`)
        end
    end

    return nil
end

const NumberRangeKind = Kind.Kind("NumberRange", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "max", "maxSpan", "min", "minSpan", "nonEmptyOnly" })

--- Creates a schema for a Roblox `NumberRange`.
---
--- `min` bounds `Min` from below and `max` bounds `Max` from above; `minSpan` and `maxSpan` bound
--- `Max - Min`. All are compared as float32 like the stored fields. `nonEmptyOnly` rejects
--- `Min == Max`. Errors at construction when bounds are out of order or NaN, or a span bound is negative.
const function NumberRange(options: TNumberRangeOptions?): TNumberRange
    options = options or ({} :: TNumberRangeOptions)
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    Util.checkOrder("min", options.min, "max", options.max)
    Util.checkOrder("minSpan", options.minSpan, "maxSpan", options.maxSpan)
    -- 크기/길이는 음수가 될 수 없으므로 음수 경계는 아무것도 통과시키지 못하거나 아무것도 막지 못한다
    -- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
    Util.checkNonNegative("minSpan", options.minSpan)
    Util.checkNonNegative("maxSpan", options.maxSpan)
    return Kind.New<<TNumberRange>>(NumberRangeKind, options, {
        min = options.min,
        max = options.max,
        minSpan = options.minSpan,
        maxSpan = options.maxSpan,
        nonEmptyOnly = options.nonEmptyOnly,
    })
end

return table.freeze({ factory = NumberRange, kind = NumberRangeKind })
