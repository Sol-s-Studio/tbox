--!strict

-- Partial: Object/Merge 스키마의 모든 필드를 선택(Optional)으로 바꾼 새 Object 를 만든다.
-- 새로운 종류가 아니라 Object 를 만드는 팩토리다 (tag 도 "Object"). 그래서 Merge 의 멤버로 쓸 수 있고,
-- tbox_squish 처럼 tag 로 분기하는 쪽도 그대로 동작한다. 원본 스키마는 바꾸지 않는다.

const Kind = require("../../kind")
const Types = require("../../types")
const Object = require("./object")
const Optional = require("../optional")

-- 객체 타입의 모든 필드를 T? 로 바꾼다
type function PartialStatic(target: type): type
    -- 알 수 없는 타입은 그대로 둔다 (분해하려 하면 타입 함수가 런타임 에러로 죽는다)
    if target:is("any") or target:is("unknown") or not target:is("table") then
        return target
    end
    const result = types.newtable()
    for key, prop in target:properties() do
        -- 읽기/쓰기 타입이 같으면 한 번만 계산해 같은 타입 객체를 쓴다 (따로 계산하면 read/write 로 쪼개진다)
        -- Ref: docs/code-review-2026-10-05.md A3-05
        if prop.read and prop.read == prop.write then
            result:setproperty(key, types.optional(prop.read))
        else
            if prop.read then
                result:setreadproperty(key, types.optional(prop.read))
            end
            if prop.write then
                result:setwriteproperty(key, types.optional(prop.write))
            end
        end
    end
    const indexer = target:indexer()
    if indexer then
        result:setindexer(indexer.index, types.optional(indexer.readresult))
    end
    return result
end

export type TPartial<Schema> =
    Object.TObjectProps
    & Kind.Schema<PartialStatic<Types.Static<Schema>>>
    & Types.NamedType<"Object">

--- Creates a new Object with every field of an Object or Merge made optional.
---
--- Fields that already accept nil are kept as they are, and `target` is not changed. The result has
--- the tag `"Object"`, so it can be a member of `Type.Merge`. `allowUnknownProps` follows `target`
--- unless `options` sets it. Errors at construction when `target` is not an Object or Merge schema.
const function Partial<Schema>(target: Schema, options: Object.TObjectOptions?): TPartial<Schema>
    const source = target :: any
    if not Kind.isSchema(source) or (source.tag ~= "Object" and source.tag ~= "Merge") then
        error("partial target must be an Object or Merge schema", 2)
    end
    const props: { [string]: Kind.Schema<any> } = {}
    for key, prop in source.props do
        -- 이미 nil 을 받는 필드는 그대로 둔다 (다시 감싸면 `((T)?)?` 같은 타입 문자열이 된다)
        props[key] = if prop:isNilable() then prop else Optional.factory(prop)
    end
    -- 모르는 필드를 허용할지는 원본을 따르되, options 로 바꿀 수 있다
    const merged: Object.TObjectOptions = if options then table.clone(options) else {}
    if merged.allowUnknownProps == nil then
        merged.allowUnknownProps = source.allowUnknownProps
    end
    return (Object.factory(props, merged) :: any) :: TPartial<Schema>
end

return table.freeze({ factory = Partial, kind = Object.kind })
