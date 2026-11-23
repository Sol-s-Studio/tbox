--!strict

const Kind = require("../kind")
const Types = require("../types")
const Util = require("../util")

export type TMap<KeySchema, ValueSchema> =
    { maxItems: number?, minItems: number?, key: KeySchema, value: ValueSchema }
    & Kind.Schema<{ [Types.Static<KeySchema>]: Types.Static<ValueSchema> }>
    & Types.NamedType<"Map">
export type TMapOptions = Types.Merge<{ maxItems: number?, minItems: number? }, Kind.SchemaOptions>

const function luauBuilder(schema: TMap<any, any>): string
    local key = schema.key:luau()
    -- 테이블 타입에서 `["x"]: T` 는 인덱서가 아니라 필드 x 로 읽힌다 (Object 가 식별자가 아닌 키를 쓰는 형태).
    -- 키 타입이 문자열 싱글톤이면 괄호로 감싸 인덱서로 만든다. 괄호 안에서는 NUL 이 든 싱글톤도 파싱된다.
    if string.sub(key, 1, 1) == '"' then
        key = `({key})`
    end
    return `\{ [{key}]: {schema.value:luau()} }`
end

const function formatter(schema: TMap<any, any>): string
    return `TMap<{schema.key:format()}, {schema.value:format()}>`
end

-- 실패 경로에 남길 키. 문자열과 숫자는 그대로 두고, 그 밖의 키(불리언, 테이블, Roblox 값 등)는 tostring 으로 바꾼다.
-- 값 자체를 경로에 담으면 실패를 로그로 넘길 때 입력값이 함께 새므로 키도 문자열로만 남긴다
const function pathKey(key: any): string | number
    const ty = type(key)
    if ty == "string" or ty == "number" then
        return key
    end
    return tostring(key)
end

const function runtimeTypeChecker(schema: TMap<any, any>, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "table" then
        return function()
            return Kind.TypeFailure(`table expected for {formatter(schema)}, but got {ty}`)
        end
    end

    -- 입력의 메타테이블(__iter/__index)은 무시하고 실제 필드만 본다. 일반화 반복은 __iter 를 따르므로, 메타테이블이
    -- 있는 테이블이 내용을 거짓으로 보고하거나 검증 중에 임의 코드를 실행할 수 있다.
    -- Ref: docs/code-review-2026-10-05.md A2-03
    for key: any, innerValue: any in next, value do
        const keyCheck = schema.key:checkType(key)
        if keyCheck then
            -- 클로저 안에서는 if 의 좁히기가 풀리므로 타입을 적은 지역으로 받는다 (luau-kb unions-singletons).
            -- 키의 tostring 은 Instance 의 Name 처럼 바뀌는 값을 읽을 수 있으므로 경로 키와 그런 키의 표시는 검사 시점에 만든다 (원시 키는 함수 안에서)
            const failed: Kind.LazyFailure = keyCheck
            const at = pathKey(key)
            const shown = Util.describeKeyNow(key)
            return function()
                return Kind.WrapFailure(
                    at,
                    failed(),
                    `map key {shown or Util.describeKey(key)} type check failed.`,
                    "key"
                )
            end
        end

        const valueCheck = schema.value:checkType(innerValue)
        if valueCheck then
            const failed: Kind.LazyFailure = valueCheck
            const at = pathKey(key)
            const shown = Util.describeKeyNow(key)
            return function()
                return Kind.WrapFailure(
                    at,
                    failed(),
                    `map value type check failed at key {shown or Util.describeKey(key)}.`,
                    "value"
                )
            end
        end
    end

    return nil
end

const function runtimeConstraintChecker(schema: TMap<any, any>, value: { [any]: any }): Kind.LazyFailure?
    local len = 0
    for key: any, innerValue: any in next, value do
        const keyCheck = schema.key:checkConstraints(key)
        if keyCheck then
            const failed: Kind.LazyFailure = keyCheck
            const at = pathKey(key)
            const shown = Util.describeKeyNow(key)
            return function()
                return Kind.WrapFailure(
                    at,
                    failed(),
                    `map key {shown or Util.describeKey(key)} constraint check failed.`,
                    "key"
                )
            end
        end

        const valueCheck = schema.value:checkConstraints(innerValue)
        if valueCheck then
            const failed: Kind.LazyFailure = valueCheck
            const at = pathKey(key)
            const shown = Util.describeKeyNow(key)
            return function()
                return Kind.WrapFailure(
                    at,
                    failed(),
                    `map value constraint check failed at key {shown or Util.describeKey(key)}.`,
                    "value"
                )
            end
        end

        len += 1
    end

    if schema.maxItems and len > schema.maxItems then
        return function()
            return Kind.ConstraintFailure(`map has too many items. maximum allowed count is {schema.maxItems}`)
        end
    end
    if schema.minItems and len < schema.minItems then
        return function()
            return Kind.ConstraintFailure(`map has too few items. minimum allowed count is {schema.minItems}`)
        end
    end

    return nil
end

const function inspectInner(schema: TMap<any, any>): { Kind.Schema<any> }
    return { schema.key, schema.value }
end

const MapKind = Kind.Kind("Map", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
    children = inspectInner,
}, { "maxItems", "minItems" })

--- Creates a schema for a table whose keys match `key` and values match `value`.
---
--- `minItems` and `maxItems` bound the number of entries; they are constraints, so the type check
--- visits every entry first. Metatables on the value are ignored. A failure at an entry has `target`
--- `"key"` or `"value"`, and its path key is the table key (`tostring` of it unless a string or number).
--- Errors at construction when `key` accepts nil, an argument is not a schema, or the counts are not
--- non-negative integers with `minItems <= maxItems`.
const function Map<KeySchema, ValueSchema>(key: KeySchema, value: ValueSchema, options: TMapOptions?): TMap<KeySchema, ValueSchema>
    options = options or ({} :: TMapOptions)
    -- 테이블 키는 nil 일 수 없으므로 nil 을 허용하는 키 스키마는 의미가 없고, luauBuild 도 { [nil]: T } 같은 타입을 낸다
    Util.checkSchema("map key", key)
    Util.checkSchema("map value", value)
    if (key :: any):isNilable() then
        const shown = (key :: any):format()
        error(`map key schema must not accept nil, because table keys cannot be nil. got {shown}`, 2)
    end
    Util.checkCount("minItems", options.minItems)
    Util.checkCount("maxItems", options.maxItems)
    Util.checkOrder("minItems", options.minItems, "maxItems", options.maxItems)

    return Kind.New<<TMap<KeySchema, ValueSchema>>>(MapKind, options, {
        key = key,
        value = value,
        maxItems = options.maxItems,
        minItems = options.minItems,
    })
end

return table.freeze({ factory = Map, kind = MapKind })
