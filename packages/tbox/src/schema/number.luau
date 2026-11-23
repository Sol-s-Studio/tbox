--!strict

const Kind = require("../kind")
const Types = require("../types")
const Util = require("../util")

export type TNumberEncoding = "i8" | "u8" | "i16le" | "u16le" | "i32le" | "u32le" | "f32le" | "f64le"

export type TNumber = {
    min: number?,
    max: number?,
    notInf: boolean?,
    notNan: boolean?,
    encoding: TNumberEncoding?,
    multipleOf: number?,
    multipleOfOffset: number?,
} & Kind.Schema<number> & Types.NamedType<"Number">
export type TNumberOptions = Types.Merge<{
    min: number?,
    max: number?,
    notInf: boolean?,
    notNan: boolean?,
    encoding: TNumberEncoding?,
    multipleOf: number?,
    multipleOfOffset: number?,
}, Kind.SchemaOptions>

-- encoding 은 직렬화(tbox_squish 등)가 고정 폭 인코딩을 고르는 데 쓰는 힌트지만, 그 폭에 담기지 않는 값을 통과시키면
-- 직렬화 단계에서 조용히 잘린다 (u8 로 300 을 보내면 44 가 도착한다). 그래서 정수 포맷은 정수와 범위를, f32le 는
-- float32 가 표현할 수 있는 크기를 제약 검사에서 강제한다. NaN/무한대는 float32 로도 표현되므로 f32le 에서 막지 않는다.
const integerEncodingRanges: { [string]: { number } } = {
    i8 = { -128, 127 },
    u8 = { 0, 255 },
    i16le = { -32768, 32767 },
    u16le = { 0, 65535 },
    i32le = { -2147483648, 2147483647 },
    u32le = { 0, 4294967295 },
}
-- float32 의 가장 큰 유한값. 이보다 큰 유한값은 float32 로 바꾸면 무한대가 된다
const FLOAT32_MAX = 3.4028234663852886e38

const function luauBuilder(_schema: TNumber): string
    return "number"
end

const function formatter(_schema: TNumber): string
    return "TNumber"
end

const function runtimeTypeChecker(schema: TNumber, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "number" then
        return function()
            return Kind.TypeFailure(`number expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TNumber, value: number): Kind.LazyFailure?
    if schema.notInf and math.isinf(value) then
        return function()
            return Kind.ConstraintFailure("inf is not allowed")
        end
    end

    -- NaN 과의 비교는 항상 거짓이라 아래 min/max 검사를 그대로 통과해버린다. 범위를 지정했다면 NaN 은 그
    -- 범위 안에 있다고 할 수 없으므로, notNan 을 따로 주지 않아도 거부한다.
    if (schema.notNan or schema.max ~= nil or schema.min ~= nil) and math.isnan(value) then
        return function()
            return Kind.ConstraintFailure("nan is not allowed")
        end
    end

    if schema.max and value > schema.max then
        return function()
            return Kind.ConstraintFailure(`number too big. maximum allowed value is {schema.max}`)
        end
    end

    if schema.min and value < schema.min then
        return function()
            return Kind.ConstraintFailure(`number too small. minimum allowed value is {schema.min}`)
        end
    end

    const encoding = schema.encoding
    if encoding then
        const range = integerEncodingRanges[encoding]
        if range then
            if not (value % 1 == 0 and value >= range[1] and value <= range[2]) then
                return function()
                    return Kind.ConstraintFailure(
                        `number does not fit {encoding}. expected an integer between {range[1]} and {range[2]}, but got {value}`
                    )
                end
            end
        elseif encoding == "f32le" and math.isfinite(value) and math.abs(value) > FLOAT32_MAX then
            return function()
                return Kind.ConstraintFailure(
                    `number does not fit f32le. maximum allowed magnitude is {FLOAT32_MAX}, but got {value}`
                )
            end
        end
    end

    if schema.multipleOf ~= nil then
        const multipleOf = schema.multipleOf
        const offset = schema.multipleOfOffset or 0
        -- value - offset 을 쓰므로 offset 이 [0, multipleOf) 밖이거나 음수여도 그대로 동작한다.
        local isMultiple: boolean
        if multipleOf % 1 == 0 and offset % 1 == 0 and value % 1 == 0 and math.abs(value - offset) <= 2 ^ 53 then
            -- 정수 단위는 오차 없이 정확한 나머지로 판단한다. 2^53 이하 정수끼리의 뺄셈과 나머지는 정확하다.
            -- 허용 오차로 판단하면 몫이 아무리 커도 결국 오차가 0.5 를 넘어 홀수가 2 의 배수로 통과한다
            -- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-02
            isMultiple = (value - offset) % multipleOf == 0
        else
            -- 0.1 처럼 2진수로 정확히 표현되지 않는 단위에서는 나머지를 정확히 비교하면 0.3 % 0.1 이 0.0999... 가 되어
            -- 올바른 값을 거부한다. 대신 몫이 정수에 충분히 가까운지 본다. 허용 오차는 나눗셈 한 번의 반올림 오차
            -- 크기(|q| * 2^-52 의 몇 배)로 잡되, 정수 간격보다 훨씬 작게 0.01 을 넘지 않도록 막는다.
            -- NaN/무한대는 q - round(q) 가 NaN 이 되어 비교가 거짓이므로 실패한다.
            const quotient = (value - offset) / multipleOf
            const tolerance = math.min(1e-9 + 2e-15 * math.abs(quotient), 0.01)
            isMultiple = math.abs(quotient - math.round(quotient)) <= tolerance
        end
        if not isMultiple then
            return function()
                return Kind.ConstraintFailure(
                    `value must be multiple of {multipleOf} with offset {offset}, but got {value}`
                )
            end
        end
    end

    return nil
end

const NumberKind = Kind.Kind("Number", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "encoding", "max", "min", "multipleOf", "multipleOfOffset", "notInf", "notNan" })

--- Creates a schema for a number.
---
--- `min` and `max` are inclusive mathematical bounds, so `min = 0` accepts `math.huge`; add `notInf`
--- (and `notNan`) to accept finite numbers only. NaN is rejected whenever `min` or `max` is set.
--- `multipleOf` (positive and finite) requires `value - multipleOfOffset` to be a multiple of it.
--- `encoding` is a fixed-width hint for serializers and also enforces that width: an integer encoding
--- requires an integer in its range, `f32le` a magnitude that float32 can hold.
--- Errors at construction when `min > max`, a bound is NaN, `multipleOf` is not positive and finite,
--- or `multipleOfOffset` is not finite or is given without `multipleOf`.
const function Number(options: TNumberOptions?): TNumber
    options = options or ({} :: TNumberOptions)
    -- 표현할 수 없는 옵션은 검사할 때가 아니라 만드는 시점에 거부한다 (모든 값을 거부하는 스키마가 조용히 생기지 않도록)
    const multipleOf = options.multipleOf
    if multipleOf ~= nil and not (multipleOf > 0 and math.isfinite(multipleOf)) then
        error(`multipleOf must be a positive finite number, but got {multipleOf}`, 2)
    end
    if options.multipleOfOffset ~= nil and multipleOf == nil then
        error("multipleOfOffset requires multipleOf", 2)
    end
    if options.multipleOfOffset ~= nil and not math.isfinite(options.multipleOfOffset) then
        error(`multipleOfOffset must be a finite number, but got {options.multipleOfOffset}`, 2)
    end
    Util.checkOrder("min", options.min, "max", options.max)
    return Kind.New<<TNumber>>(NumberKind, options, {
        min = options.min,
        max = options.max,
        notInf = options.notInf,
        notNan = options.notNan,
        encoding = options.encoding,
        multipleOf = options.multipleOf,
        multipleOfOffset = options.multipleOfOffset,
    })
end

return table.freeze({ factory = Number, kind = NumberKind })
