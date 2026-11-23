--!strict

const Kind = require("../../kind")
const Types = require("../../types")
const Util = require("../../util")

export type TArray<InnerSchema> = {
    maxItems: number?,
    minItems: number?,
    inner: InnerSchema,
    exactItems: number?,
} & Kind.Schema<{ Types.Static<InnerSchema> }> & Types.NamedType<"Array">
export type TArrayOptions = Types.Merge<
    { maxItems: number?, minItems: number?, exactItems: number? },
    Kind.SchemaOptions
>

const function luauBuilder(schema: TArray<any>): string
    return `\{{schema.inner:luau()}}`
end

const function formatter(schema: TArray<any>): string
    return `TArray<{schema.inner:format()}>`
end

const function runtimeTypeChecker(schema: TArray<any>, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "table" then
        return function()
            return Kind.TypeFailure(`table expected for {formatter(schema)}, but got {ty}`)
        end
    end

    -- 입력의 메타테이블(__iter/__len/__index)은 무시하고 실제 필드만 본다. 일반화 반복과 # 는 메타메서드를 따르므로,
    -- 메타테이블이 있는 테이블이 내용을 거짓으로 보고하거나 검증 중에 임의 코드를 실행할 수 있다.
    -- 키는 1 이상의 정수여야 하고, 개수와 가장 큰 키가 같아야 1..n 이 빈틈없이 채워진 것이다.
    -- (# 는 구멍이 있으면 아무 경계나 돌려줄 수 있어서 연속성 판단에 쓸 수 없다)
    -- Ref: docs/code-review-2026-10-05.md A2-03
    local count = 0
    local maxKey = 0
    for key: any, innerValue: any in next, value do
        if typeof(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            -- 실패가 가리키는 자리는 그 키다. 경로에 넣을 수 있는 문자열과 숫자만 남기고, 그 밖은 nil 로 둔다
            const keyType = typeof(key)
            const pathKey = if keyType == "string" or keyType == "number" then key else nil
            const shown = Util.describeKeyNow(key)
            return function()
                return Kind.TypeFailure(
                    `array keys must be positive integers, but got key {shown or Util.describeKey(key)}`,
                    pathKey
                )
            end
        end
        count += 1
        if key > maxKey then
            maxKey = key
        end
        const check = schema.inner:checkType(innerValue)
        if check then
            -- 클로저 안에서는 if 의 좁히기가 풀리므로 타입을 적은 지역으로 받는다 (luau-kb unions-singletons)
            const failed: Kind.LazyFailure = check
            return function()
                return Kind.WrapFailure(key, failed(), `array element type check failed at index {key}.`)
            end
        end
    end
    if count ~= maxKey then
        -- 빈 자리는 지금 찾는다: 실패를 나중에 만들 때 찾으면 그사이 바뀐 배열을 보고 엉뚱한 자리를 말한다
        local missing = 1
        while rawget(value, missing) ~= nil do
            missing += 1
        end
        return function()
            return Kind.TypeFailure(`array must not have holes, but index {missing} is missing`, missing)
        end
    end

    return nil
end

const function runtimeConstraintChecker(schema: TArray<any>, value: { any }): Kind.LazyFailure?
    -- 타입 검사가 1..n 연속임을 보장하므로 여기서는 # 가 곧 원소 개수다
    const len = rawlen(value)
    if schema.exactItems and len ~= schema.exactItems then
        return function()
            return Kind.ConstraintFailure(`array length must be exactly {schema.exactItems}, but got {len}`)
        end
    end
    if schema.maxItems and len > schema.maxItems then
        return function()
            return Kind.ConstraintFailure(`array too long. maximum allowed length is {schema.maxItems}`)
        end
    end
    if schema.minItems and len < schema.minItems then
        return function()
            return Kind.ConstraintFailure(`array too short. minimum allowed length is {schema.minItems}`)
        end
    end

    for key, innerValue: any in next, value do
        const check = schema.inner:checkConstraints(innerValue)
        if check then
            const failed: Kind.LazyFailure = check
            return function()
                return Kind.WrapFailure(key, failed(), `array element constraint check failed at index {key}.`)
            end
        end
    end

    return nil
end

const function inspectInner(schema: TArray<any>): { Kind.Schema<any> }
    return { schema.inner }
end

const ArrayKind = Kind.Kind("Array", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
    children = inspectInner,
}, { "exactItems", "maxItems", "minItems" })

--- Creates a schema for an array whose elements match `target`.
---
--- The value must be a table with keys `1..n` and no holes; a hole fails at the missing index.
--- Metatables on the value are ignored. `exactItems`, `minItems` and `maxItems` bound the length.
--- Errors at construction when `target` accepts nil (an array cannot hold nil; use a Map or an Object
--- field), `target` is not a schema, or the counts are not non-negative integers in order.
const function Array<InnerSchema>(target: InnerSchema, options: TArrayOptions?): TArray<InnerSchema>
    options = options or ({} :: TArrayOptions)
    -- 배열은 1..n 이 빈틈없이 채워진 시퀀스만 허용한다. 원소 스키마가 nil 을 허용하면 nil 원소가 곧 구멍이 되어
    -- 길이(#)와 순회가 불안정해지므로 만드는 시점에 거부한다. Luau 에는 null 도 진짜 배열도 없어서 "nil 을 담는
    -- 배열" 은 표현할 수 없다 (nil 이 필요하면 Object 의 선택 필드나 Map 을 쓴다).
    Util.checkSchema("array element", target)
    if (target :: any):isNilable() then
        const shown = (target :: any):format()
        error(`array element schema must not accept nil, because arrays cannot have holes. got {shown}`, 2)
    end

    Util.checkCount("minItems", options.minItems)
    Util.checkCount("maxItems", options.maxItems)
    Util.checkCount("exactItems", options.exactItems)
    Util.checkOrder("minItems", options.minItems, "maxItems", options.maxItems)
    Util.checkOrder("minItems", options.minItems, "exactItems", options.exactItems)
    Util.checkOrder("exactItems", options.exactItems, "maxItems", options.maxItems)

    return Kind.New<<TArray<InnerSchema>>>(ArrayKind, options, {
        inner = target,
        maxItems = options.maxItems,
        minItems = options.minItems,
        exactItems = options.exactItems,
    })
end

return table.freeze({ factory = Array, kind = ArrayKind })
