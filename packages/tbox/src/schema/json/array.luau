--!strict

const Base = require("../../base")
const Types = require("../../types")
const Util = require("../../util")
const defaultUntypedNamespace = require("../../registry").defaultUntypedNamespace

export type TArray<InnerSchema> = {
    maxItems: number?,
    minItems: number?,
    inner: InnerSchema,
    fixedLength: number?,
} & Base.TSchema & Types.InnerType<{ Types.Static<InnerSchema> }> & Types.NamedType<"Array">
export type TArrayOptions = Types.Merge<
    { maxItems: number?, minItems: number?, fixedLength: number? },
    Base.TSchemaOptions
>

const function Array<InnerSchema>(target: InnerSchema, options: TArrayOptions?): TArray<InnerSchema>
    options = options or ({} :: TArrayOptions)
    -- 배열은 1..n 이 빈틈없이 채워진 시퀀스만 허용한다. 원소 스키마가 nil 을 허용하면 nil 원소가 곧 구멍이 되어
    -- 길이(#)와 순회가 불안정해지므로 만드는 시점에 거부한다. Luau 에는 null 도 진짜 배열도 없어서 "nil 을 담는
    -- 배열" 은 표현할 수 없다 (nil 이 필요하면 Object 의 선택 필드나 Map 을 쓴다).
    if defaultUntypedNamespace:canBeNil(target :: any) then
        const shown = defaultUntypedNamespace:format(target :: any)
        error(`array element schema must not accept nil, because arrays cannot have holes. got {shown}`, 2)
    end

    Util.checkCount("minItems", options.minItems)
    Util.checkCount("maxItems", options.maxItems)
    Util.checkCount("fixedLength", options.fixedLength)
    Util.checkOrder("minItems", options.minItems, "maxItems", options.maxItems)
    Util.checkOrder("minItems", options.minItems, "fixedLength", options.fixedLength)
    Util.checkOrder("fixedLength", options.fixedLength, "maxItems", options.maxItems)

    return Base.SchemaFactory<<TArray<InnerSchema>>>("Array", options, {
        inner = target,
        maxItems = options.maxItems,
        minItems = options.minItems,
        fixedLength = options.fixedLength,
    })
end

const function luauBuilder(schema: TArray<any>): string
    return `\{{defaultUntypedNamespace:luauBuild(schema.inner)}}`
end

const function formatter(schema: TArray<any>): string
    return `TArray<{defaultUntypedNamespace:format(schema.inner)}>`
end

const function runtimeTypeChecker(schema: TArray<any>, value: any): (() -> string)?
    const ty = typeof(value)
    if ty ~= "table" then
        return function()
            return `table expected for {formatter(schema)}, but got {ty}`
        end
    end

    -- 입력의 메타테이블(__iter/__len/__index)은 무시하고 실제 필드만 본다. 일반화 반복과 # 는 메타메서드를 따르므로,
    -- 메타테이블이 있는 테이블이 내용을 거짓으로 보고하거나 검증 중에 임의 코드를 실행할 수 있다 (리뷰 A2-03).
    -- 키는 1 이상의 정수여야 하고, 개수와 가장 큰 키가 같아야 1..n 이 빈틈없이 채워진 것이다.
    -- (# 는 구멍이 있으면 아무 경계나 돌려줄 수 있어서 연속성 판단에 쓸 수 없다)
    local count = 0
    local maxKey = 0
    for key: any, innerValue: any in next, value do
        if typeof(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            return function()
                const shown = if typeof(key) == "string" then `"{Util.escapeLuauString(key)}"` else tostring(key)
                return `array keys must be positive integers, but got key {shown} ({typeof(key)})`
            end
        end
        count += 1
        if key > maxKey then
            maxKey = key
        end
        const check = defaultUntypedNamespace:runtimeTypeCheck(schema.inner, innerValue)
        if check then
            return function()
                return `array element type check failed at index {key}.\n{Util.indent(check())}`
            end
        end
    end
    if count ~= maxKey then
        return function()
            -- 실패했을 때만 첫 번째 빈 자리를 찾는다
            local missing = 1
            while rawget(value, missing) ~= nil do
                missing += 1
            end
            return `array must not have holes, but index {missing} is missing`
        end
    end

    return nil
end

const function runtimeConstraintChecker(schema: TArray<any>, value: { any }): (() -> string)?
    -- 타입 검사가 1..n 연속임을 보장하므로 여기서는 # 가 곧 원소 개수다
    const len = rawlen(value)
    if schema.fixedLength and len ~= schema.fixedLength then
        return function()
            return `allowed length is {schema.fixedLength}`
        end
    end
    if schema.maxItems and len > schema.maxItems then
        return function()
            return `array too long. maximum allowed length is {schema.maxItems}`
        end
    end
    if schema.minItems and len < schema.minItems then
        return function()
            return `array too short. minimum allowed length is {schema.minItems}`
        end
    end

    for key, innerValue: any in next, value do
        const check = defaultUntypedNamespace:runtimeConstraintCheck(schema.inner, innerValue)
        if check then
            return function()
                return `array element constraint check failed at index {key}.\n{Util.indent(check())}`
            end
        end
    end

    return nil
end

const function inspectInner(schema: TArray<any>): { Base.TSchema }?
    return { schema.inner }
end

return Base.TypeDefFactory("Array", Array, {
    runtimeTypeChecker = runtimeTypeChecker,
    runtimeConstraintChecker = runtimeConstraintChecker,
    luauBuilder = luauBuilder,
    formatter = formatter,
    inspectInner = inspectInner,
})
