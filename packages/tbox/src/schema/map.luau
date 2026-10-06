--!strict

const Base = require("../base")
const Types = require("../types")
const Util = require("../util")
const defaultUntypedNamespace = require("../registry").defaultUntypedNamespace

export type TMap<KeySchema, ValueSchema> =
    { maxItems: number?, minItems: number?, key: KeySchema, value: ValueSchema }
    & Base.TSchema
    & Types.InnerType<{ [Types.Static<KeySchema>]: Types.Static<ValueSchema> }>
    & Types.NamedType<"Map">
export type TMapOptions = Types.Merge<{ maxItems: number?, minItems: number? }, Base.TSchemaOptions>

const function Map<KeySchema, ValueSchema>(key: KeySchema, value: ValueSchema, options: TMapOptions?): TMap<KeySchema, ValueSchema>
    options = options or ({} :: TMapOptions)
    -- 테이블 키는 nil 일 수 없으므로 nil 을 허용하는 키 스키마는 의미가 없고, luauBuild 도 { [nil]: T } 같은 타입을 낸다
    Util.checkSchema("map key", key)
    Util.checkSchema("map value", value)
    if defaultUntypedNamespace:canBeNil(key :: any) then
        const shown = defaultUntypedNamespace:format(key :: any)
        error(`map key schema must not accept nil, because table keys cannot be nil. got {shown}`, 2)
    end
    Util.checkCount("minItems", options.minItems)
    Util.checkCount("maxItems", options.maxItems)
    Util.checkOrder("minItems", options.minItems, "maxItems", options.maxItems)

    return Base.SchemaFactory<<TMap<KeySchema, ValueSchema>>>("Map", options, {
        key = key,
        value = value,
        maxItems = options.maxItems,
        minItems = options.minItems,
    })
end

const function luauBuilder(schema: TMap<any, any>): string
    local key = defaultUntypedNamespace:luauBuild(schema.key)
    -- 테이블 타입에서 `["x"]: T` 는 인덱서가 아니라 필드 x 로 읽힌다 (Object 가 식별자가 아닌 키를 쓰는 형태).
    -- 키 타입이 문자열 싱글톤이면 괄호로 감싸 인덱서로 만든다. 괄호 안에서는 NUL 이 든 싱글톤도 파싱된다.
    if string.sub(key, 1, 1) == '"' then
        key = `({key})`
    end
    return `\{ [{key}]: {defaultUntypedNamespace:luauBuild(schema.value)} }`
end

const function formatter(schema: TMap<any, any>): string
    return `TMap<{defaultUntypedNamespace:format(schema.key)}, {defaultUntypedNamespace:format(schema.value)}>`
end

const function runtimeTypeChecker(schema: TMap<any, any>, value: any): (() -> string)?
    const ty = typeof(value)
    if ty ~= "table" then
        return function()
            return `table expected for {formatter(schema)}, but got {ty}`
        end
    end

    -- 입력의 메타테이블(__iter/__index)은 무시하고 실제 필드만 본다. 일반화 반복은 __iter 를 따르므로, 메타테이블이
    -- 있는 테이블이 내용을 거짓으로 보고하거나 검증 중에 임의 코드를 실행할 수 있다 (리뷰 A2-03).
    for key: any, innerValue: any in next, value do
        const keyCheck = defaultUntypedNamespace:runtimeTypeCheck(schema.key, key)
        if keyCheck then
            return function()
                return `map key {Util.describeKey(key)} type check failed.\n{Util.indent(keyCheck())}`
            end
        end

        const valueCheck = defaultUntypedNamespace:runtimeTypeCheck(schema.value, innerValue)
        if valueCheck then
            return function()
                return `map value type check failed at key {Util.describeKey(key)}.\n{Util.indent(valueCheck())}`
            end
        end
    end

    return nil
end

const function runtimeConstraintChecker(schema: TMap<any, any>, value: { [any]: any }): (() -> string)?
    local len = 0
    for key: any, innerValue: any in next, value do
        const keyCheck = defaultUntypedNamespace:runtimeConstraintCheck(schema.key, key)
        if keyCheck then
            return function()
                return `map key {Util.describeKey(key)} constraint check failed.\n{Util.indent(keyCheck())}`
            end
        end

        const valueCheck = defaultUntypedNamespace:runtimeConstraintCheck(schema.value, innerValue)
        if valueCheck then
            return function()
                return `map value constraint check failed at key {Util.describeKey(key)}.\n{Util.indent(valueCheck())}`
            end
        end

        len += 1
    end

    if schema.maxItems and len > schema.maxItems then
        return function()
            return `map has too many items. maximum allowed count is {schema.maxItems}`
        end
    end
    if schema.minItems and len < schema.minItems then
        return function()
            return `map has too few items. minimum allowed count is {schema.minItems}`
        end
    end

    return nil
end

const function inspectInner(schema: TMap<any, any>): { Base.TSchema }?
    return { schema.key, schema.value }
end

return Base.TypeDefFactory("Map", Map, {
    runtimeTypeChecker = runtimeTypeChecker,
    runtimeConstraintChecker = runtimeConstraintChecker,
    luauBuilder = luauBuilder,
    formatter = formatter,
    inspectInner = inspectInner,
})
