--!strict

const Kind = require("../../kind")
const Types = require("../../types")
const Object = require("./object")

export type TMerge<Pack> =
    {
        components: Pack,
        __check: CheckMergeable<Types.StaticNamePack<Types.GetPackType<Pack>>>,
    }
    & Object.TObjectProps
    & Kind.Schema<Types.MergeInner<Types.StaticPack<Types.GetPackType<Pack>>>>
    & Types.NamedType<"Merge">
export type TMergeOptions = Types.Merge<{}, Object.TObjectOptions, Kind.SchemaOptions>

type function CheckMergeable(tupty: type): type
    if tupty:is("any") then
        return types.any
    end

    const head: { type } = tupty:parameters().head or {}
    local hasError = false

    for _, ty in head do
        if not ty:is("singleton") then
            print("unexpected tbox error. TMerge input tuple is not valid")
            hasError = true
            continue
        end

        if not (ty:value() == "Object" or ty:value() == "Merge") then
            print(`{ty:value()} cannot be merged`)
            hasError = true
            continue
        end
    end

    if hasError then
        return types.never
    end

    return types.any
end

const function formatter(schema: TMerge<any>): string
    const items: { string } = {}
    for idx = 1, schema.components.n do
        const inner: Kind.Schema<any> = schema.components[idx]
        table.insert(items, (inner:format()))
    end

    return `TMerge<{table.concat(items, ", ")}>`
end

-- 합친 props 는 Object 와 똑같이 검사하므로 Object 의 메서드를 그대로 쓴다 (format 만 다름)
const objectMethods = Object.kind.methods
const MergeKind = Kind.Kind("Merge", {
    checkType = objectMethods.checkType,
    checkConstraints = objectMethods.checkConstraints,
    luau = objectMethods.luau,
    format = formatter,
    children = objectMethods.children,
}, { "allowUnknownProps" })

--- Creates a schema with the fields of every Object or Merge in `Type.Pack(...)`.
---
--- It checks like an Object with those fields; when members share a field name, the later one wins.
--- Only this schema's `allowUnknownProps` applies, not the members' settings. Wrap the last member in
--- parentheses when it is a call, or the static type is not resolved. Errors at construction when the
--- members are not a `Type.Pack(...)` or a member is not an Object or Merge (a `Type.Partial` result
--- is an Object; a custom kind is rejected).
const function Merge<Pack>(tuple: Pack, options: TMergeOptions?): TMerge<Pack>
    options = options or ({} :: TMergeOptions)
    -- 튜플이 아니거나 Object/Merge 가 아닌 멤버는 아래에서 props 를 순회하다 내부 에러로 터지므로 여기서 거부한다
    -- (정적으로는 CheckMergeable 이 막지만, 타입이 없는 코드에서도 같은 보장을 준다)
    const count = (tuple :: any).n
    if typeof(tuple) ~= "table" or typeof(count) ~= "number" then
        error("merge members must be passed as Type.Pack(...)", 2)
    end
    for index = 1, count do
        const member = (tuple :: any)[index]
        if not Kind.isSchema(member) or (member.tag ~= "Object" and member.tag ~= "Merge") then
            error(`merge member {index} must be an Object or Merge schema`, 2)
        end
    end
    const props: { [string]: Kind.Schema<any> } = {}

    for idx = 1, (tuple :: Types.Pack<Kind.Schema<any>>).n do
        const mergeTarget: Kind.Schema<any> & Object.TObjectProps = (tuple :: Types.Pack<Kind.Schema<any>>)[idx]
        for key, schema in mergeTarget.props do
            props[key] = schema
        end
    end

    return Kind.New<<TMerge<Pack>>>(MergeKind, options, {
        props = props,
        components = tuple,
        -- 구성 요소 Object 들의 allowUnknownProps 는 이어받지 않고 Merge 자신의 옵션만 따른다. 합친 결과가 모르는 필드를
        -- 허용할지는 합친 쪽에서 정해야 하기 때문이다
        -- Ref: docs/code-review-2026-10-05.md A1-14
        allowUnknownProps = options.allowUnknownProps,
    })
end

return table.freeze({ factory = Merge, kind = MergeKind })
