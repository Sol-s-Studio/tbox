--!strict

const Base = require("../../base")
const Types = require("../../types")
const defaultUntypedNamespace = require("../../registry").defaultUntypedNamespace
const Object = require("./object")

export type TMerge<Tuple> =
    {
        components: Tuple,
        __check: CheckMergeable<Types.StaticNameTuple<Types.GetTupleType<Tuple>>>,
    }
    & Object.TObjectProps
    & Base.TSchema
    & Types.InnerType<Types.MergeInner<Types.StaticTuple<Types.GetTupleType<Tuple>>>>
    & Types.NamedType<"Merge">
export type TMergeOptions = Types.Merge<{}, Object.TObjectOptions, Base.TSchemaOptions>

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

const function Merge<Tuple>(tuple: Tuple, options: TMergeOptions?): TMerge<Tuple>
    options = options or ({} :: TMergeOptions)
    -- 튜플이 아니거나 Object/Merge 가 아닌 멤버는 아래에서 props 를 순회하다 내부 에러로 터지므로 여기서 거부한다
    -- (정적으로는 CheckMergeable 이 막지만, 타입이 없는 코드에서도 같은 보장을 준다)
    const count = (tuple :: any).n
    if typeof(tuple) ~= "table" or typeof(count) ~= "number" then
        error("merge members must be passed as Type.Tuple(...)", 2)
    end
    for index = 1, count do
        const member = (tuple :: any)[index]
        if typeof(member) ~= "table" or (member.tag ~= "Object" and member.tag ~= "Merge") then
            error(`merge member {index} must be an Object or Merge schema`, 2)
        end
    end
    const props: { [string]: Base.TSchema } = {}

    for idx = 1, (tuple :: Types.Tuple<Base.TSchema>).n do
        const mergeTarget: Base.TSchema & Object.TObjectProps = (tuple :: Types.Tuple<Base.TSchema>)[idx]
        for key, schema in mergeTarget.props do
            props[key] = schema
        end
    end

    return Base.SchemaFactory<<TMerge<Tuple>>>("Merge", options, {
        props = props,
        components = tuple,
        -- 구성 요소 Object 들의 allowUnknownProps 는 이어받지 않고 Merge 자신의 옵션만 따른다. 합친 결과가 모르는 필드를
        -- 허용할지는 합친 쪽에서 정해야 하기 때문이다 (리뷰 A1-14)
        allowUnknownProps = options.allowUnknownProps,
    })
end

const function formatter(schema: TMerge<any>): string
    const items: { string } = {}
    for idx = 1, schema.components.n do
        const inner: Base.TSchema = schema.components[idx]
        table.insert(items, defaultUntypedNamespace:format(inner))
    end

    return `TMerge<{table.concat(items, ", ")}>`
end

return Base.TypeDefFactory("Merge", Merge, {
    runtimeTypeChecker = Object.runtimeTypeChecker,
    runtimeConstraintChecker = Object.runtimeConstraintChecker,
    luauBuilder = Object.luauBuilder,
    formatter = formatter,
    inspectInner = Object.inspectInner,
})
