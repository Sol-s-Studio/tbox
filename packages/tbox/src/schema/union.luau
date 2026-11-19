--!strict

const Kind = require("../kind")
const Types = require("../types")
const Util = require("../util")

export type TUnion<Tuple> =
    { components: Tuple }
    & Kind.Schema<Types.UnionInner<Types.StaticTuple<Types.GetTupleType<Tuple>>>>
    & Types.NamedType<"Union">
export type TUnionOptions = Types.Merge<{}, Kind.SchemaOptions>

const function luauBuilder(schema: TUnion<any>): string
    const items = table.create(schema.components.n) :: { string }
    for key = 1, schema.components.n do
        const inner = schema.components[key]
        table.insert(items, `({inner:luau()})`)
    end

    return `{table.concat(items, " | ")}`
end

const function formatter(schema: TUnion<any>): string
    const items = table.create(schema.components.n) :: { string }
    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Kind.Schema<any>
        table.insert(items, inner:format())
    end

    return `TUnion<{table.concat(items, ", ")}>`
end

const function runtimeTypeChecker(schema: TUnion<any>, value: any): (() -> string)?
    const errList = table.create(schema.components.n) :: { () -> string }

    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Kind.Schema<any>
        const check = inner:checkType(value)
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
        const inner = schema.components[key] :: Kind.Schema<any>
        const check = inner:checkType(value)

        if not check then
            return inner:checkConstraints(value)
        end
    end
    return nil
end

const function inspectInner(schema: TUnion<any>): { Kind.Schema<any> }
    const innerSchemas: { Kind.Schema<any> } = {}

    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Kind.Schema<any>
        table.insert(innerSchemas, inner)
    end

    return innerSchemas
end

const function isNilable(schema: TUnion<any>): boolean
    for key = 1, schema.components.n do
        const inner = schema.components[key] :: Kind.Schema<any>
        if inner:isNilable() then
            return true
        end
    end
    return false
end

const UnionKind = Kind.Kind("Union", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
    isNilable = isNilable,
    children = inspectInner,
}, {})

-- 멤버를 가변 인자(Components...)로 직접 받을 수도 있지만, new solver 는 pack 을 추론하면서 뒤따르는 인자(options)의
-- 타입까지 오염시킨다. 그래서 Type.Tuple(...) 로 한 번 감싼 값을 받아 명시적으로 요소를 추출한다.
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
        if not Kind.isSchema(member) then
            error(`union member {index} is not a schema`, 2)
        end
    end
    options = options or ({} :: TUnionOptions)
    return Kind.New<<TUnion<Tuple>>>(UnionKind, options, {
        components = tup,
    })
end

return table.freeze({ factory = Union, kind = UnionKind })
