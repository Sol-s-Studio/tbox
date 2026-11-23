--!strict

const Kind = require("../kind")
const Types = require("../types")

export type TUnion<Pack> =
    { components: Pack }
    & Kind.Schema<Types.UnionInner<Types.StaticPack<Types.GetPackType<Pack>>>>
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

-- 어느 분기도 맞지 않으면 분기마다의 실패를 순서대로 든 Union 실패를 돌려준다. 경로는 여기서 멈춘다 (Failure.path).
-- 분기를 고르는 것은 정상 흐름이므로 거부한 분기의 함수만 모아 두고, 실패 객체는 돌려준 함수를 부를 때 분기마다 만든다.
-- 모으는 테이블도 첫 분기가 거부됐을 때 만든다 (첫 분기가 맞으면 할당이 없다)
const function runtimeTypeChecker(schema: TUnion<any>, value: any): Kind.LazyFailure?
    const count = schema.components.n
    local rejected: { Kind.LazyFailure }? = nil

    for key = 1, count do
        const inner = schema.components[key] :: Kind.Schema<any>
        const check = inner:checkType(value)
        if not check then
            return nil
        end
        if rejected == nil then
            rejected = table.create(count) :: { Kind.LazyFailure }
        end
        table.insert(rejected :: { Kind.LazyFailure }, check)
    end

    const failures = rejected :: { Kind.LazyFailure }
    return function()
        const branches = table.create(count) :: { Kind.Failure }
        for index, fail in failures do
            branches[index] = fail()
        end
        return Kind.UnionFailure(branches, "union value check failed. value did not match any of the union members.")
    end
end

-- 타입 검사로 분기가 이미 정해졌으므로 Union 노드로 감싸지 않고 그 분기의 실패를 그대로 돌려준다.
-- 그래서 제약 실패의 경로는 분기 안으로 이어진다
const function runtimeConstraintChecker(schema: TUnion<any>, value: any): Kind.LazyFailure?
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
-- 타입까지 오염시킨다. 그래서 Type.Pack(...) 로 한 번 감싼 값을 받아 명시적으로 요소를 추출한다.
--- Creates a schema that accepts a value matching any member of `Type.Pack(...)`.
---
--- The first member whose `checkType` passes is chosen, and only its constraints are checked. Members
--- of the same type that differ only in constraints are never told apart, so distinguish branches by
--- type (a Singleton tag field, for example). Wrap the last member in parentheses when it is a call, or
--- the static type is not resolved. A type failure holds one failure per member in `branches` and ends
--- the path there. Errors at construction when the members are not a `Type.Pack(...)` of schemas or
--- the pack is empty.
const function Union<Pack>(tup: Pack, options: TUnionOptions?): TUnion<Pack>
    -- 멤버가 없는 union 은 어떤 값도 받지 않는 never 에 해당한다. Luau 타입으로는 빈 문자열이 되어 파싱되지
    -- 않고, Never 는 의도적으로 두지 않은 개념이므로(README 참고) 만드는 시점에 거부한다.
    -- 튜플이 아닌 값(평범한 테이블 등)이나 nil 멤버를 받으면 나중에 luauBuild/검사에서 내부 에러로 터지므로 여기서 거부한다
    const count = (tup :: any).n
    if typeof(tup) ~= "table" or typeof(count) ~= "number" then
        error("union members must be passed as Type.Pack(...)", 2)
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
    return Kind.New<<TUnion<Pack>>>(UnionKind, options, {
        components = tup,
    })
end

return table.freeze({ factory = Union, kind = UnionKind })
