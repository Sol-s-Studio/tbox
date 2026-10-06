--!strict

const Base = require("../base")
const Types = require("../types")
const Util = require("../util")
const defaultUntypedNamespace = require("../registry").defaultUntypedNamespace

export type TUnion<Tuple> =
    { components: Tuple }
    & Base.TSchema
    & Types.InnerType<Types.UnionInner<Types.StaticTuple<Types.GetTupleType<Tuple>>>>
    & Types.NamedType<"Union">
-- export type TUnion<Components...> = { components: Types.Tuple<Components...> } & Base.TSchema & Types.InnerType<
--     TupleTypeToUnion<Types.StaticTuple<Types.TupleType<Components...>>>
-- >
export type TUnionOptions = Types.Merge<{}, Base.TSchemaOptions>

-- Components... 를 사용할 수 있지만, new solver 는 infer 중에 부작용이 있으므로
-- 명시적으로 요소를 추출합니다. (만약 pack 에 대해 infer 된다면 다른 후행 함수 인자 요소가 오염됩니다)
-- const function Union<Components...>(tup: Types.Tuple<Components...>, options: TUnionOptions?): TUnion<Components...>
const function Union<Tuple>(tup: Tuple, options: TUnionOptions?): TUnion<Tuple>
    -- 멤버가 없는 union 은 어떤 값도 받지 않는 never 에 해당한다. Luau 타입으로는 빈 문자열이 되어 파싱되지
    -- 않고, Never 는 의도적으로 두지 않은 개념이므로(README 참고) 만드는 시점에 거부한다.
    -- 튜플이 아닌 값(평범한 테이블 등)이나 nil 멤버를 받으면 나중에 luauBuild/검사에서 내부 에러로 터지므로 여기서 거부한다
    const count = (tup :: any).n
    if typeof(tup) ~= "table" or typeof(count) ~= "number" then
        error("union members must be passed as Type.Tuple(...)", 2)
    end
    if count == 0 then
        error("union requires at least one member", 2)
    end
    for index = 1, count do
        const member = (tup :: any)[index]
        if typeof(member) ~= "table" or typeof(member.tag) ~= "string" then
            error(`union member {index} is not a schema`, 2)
        end
    end
    options = options or ({} :: TUnionOptions)
    return Base.SchemaFactory<<TUnion<Tuple>>>("Union", options, {
        components = tup,
    })
end

const function luauBuilder(schema: TUnion<any>): string
    const items = table.create(schema.components.n) :: { string }
    for key = 1, schema.components.n do
        const inner = schema.components[key]
        table.insert(items, `({defaultUntypedNamespace:luauBuild(inner)})`)
    end

    return `{table.concat(items, " | ")}`
end

const function formatter(schema: TUnion<any>): string
    const items = table.create(schema.components.n) :: { string }
    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Base.TSchema
        table.insert(items, defaultUntypedNamespace:format(inner))
    end

    return `TUnion<{table.concat(items, ", ")}>`
end

const function runtimeTypeChecker(schema: TUnion<any>, value: any): (() -> string)?
    const errList = table.create(schema.components.n) :: { () -> string }

    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Base.TSchema
        const check = defaultUntypedNamespace:runtimeTypeCheck(inner, value)
        if not check then
            return nil
        end
        table.insert(errList, check)
    end

    return function()
        const mappedError = table.create(schema.components.n) :: { string }
        for index, check in errList do
            table.insert(mappedError, `branch {index}: {check()}`)
        end
        const errStr = table.concat(mappedError, "\n")
        return `union value check failed. value did not match any of the union members.\n{Util.indent(errStr)}`
    end
end

const function runtimeConstraintChecker(schema: TUnion<any>, value: any): (() -> string)?
    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Base.TSchema
        const check = defaultUntypedNamespace:runtimeTypeCheck(inner, value)

        if not check then
            return defaultUntypedNamespace:runtimeConstraintCheck(inner, value)
        end
    end
    return nil
end

const function inspectInner(schema: TUnion<any>): { Base.TSchema }
    const innerSchemas: { Base.TSchema } = {}

    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Base.TSchema
        table.insert(innerSchemas, inner)
    end

    return innerSchemas
end

const function canBeNil(schema: TUnion<any>): boolean
    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Base.TSchema
        if defaultUntypedNamespace:canBeNil(inner) then
            return true
        end
    end
    return false
end

return Base.TypeDefFactory("Union", Union, {
    runtimeTypeChecker = runtimeTypeChecker,
    runtimeConstraintChecker = runtimeConstraintChecker,
    luauBuilder = luauBuilder,
    formatter = formatter,
    canBeNil = canBeNil,
    inspectInner = inspectInner,
})
