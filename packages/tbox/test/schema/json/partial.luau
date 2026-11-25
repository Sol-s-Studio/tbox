--!strict

const Type = require("../../../src")
const Helper = require("../../helper")

const Item = Type.Object({
    id = Type.Number({ min = 1 }),
    name = Type.String(),
    note = Type.Optional(Type.String()),
})
const partial = Type.Partial(Item)

-- 모든 필드가 선택이 된다. 값이 있으면 원래 타입과 제약을 그대로 따른다
Helper.expectOk(partial:check({}))
Helper.expectOk(partial:check({ id = 1 }))
Helper.expectOk(partial:check({ id = 1, name = "a", note = "n" }))
Helper.expectFail(
    partial:check({ id = "x" }),
    "object property 'id' type check failed.\n  optional value is not nil, but its inner type check failed.\n    number expected, but got string"
)
Helper.expectFail(
    partial:check({ id = 0 }),
    "object property 'id' constraint check failed.\n  number too small. minimum allowed value is 1"
)
-- 원본처럼 모르는 필드는 거부한다
Helper.expectFail(partial:check({ extra = 1 }), "object property 'extra' is not allowed")

-- 새 종류가 아니라 Object 다. 이미 nil 을 받는 필드는 다시 감싸지 않는다
Helper.expectEqual(partial.tag, "Object")
Helper.expectEqual(partial:luau(), "{ id: (number)?, name: (string)?, note: (string)? }")
Helper.expectEqual(
    partial:format(),
    "TObject<{ id: TOptional<TNumber>, name: TOptional<TString>, note: TOptional<TString> }>"
)
Helper.expectParsableType(partial:luau())

-- 원본 스키마는 바뀌지 않는다
Helper.expectFail(Item:check({}), "required object property 'id' is missing")

-- allowUnknownProps 는 원본을 따르고, options 로 바꿀 수 있다
const open = Type.Object({ a = Type.Number() }, { allowUnknownProps = true })
Helper.expectOk(Type.Partial(open):check({ extra = 1 }))
Helper.expectFail(
    Type.Partial(open, { allowUnknownProps = false }):check({ extra = 1 }),
    "object property 'extra' is not allowed"
)
Helper.expectOk(Type.Partial(Item, { allowUnknownProps = true }):check({ extra = 1 }))
Helper.expectEqual(Type.Partial(Item, { title = "patch" }).title, "patch")

-- Merge 도 받고, 결과는 다시 Merge 의 멤버가 될 수 있다
const merged = Type.Merge(Type.Pack(Item, (Type.Object({ price = Type.Number() }))))
const partialMerged = Type.Partial(merged)
Helper.expectOk(partialMerged:check({ price = 1 }))
Helper.expectFail(merged:check({ price = 1 }), "required object property 'id' is missing")
const patch = Type.Merge(Type.Pack(Type.Object({ key = Type.String() }), partial))
Helper.expectOk(patch:check({ key = "k" }))
Helper.expectFail(patch:check({}), "required object property 'key' is missing")

-- 같은 키는 뒤 구성 요소가 이기므로, Partial 과 합쳐 일부 필드를 필수로 되돌리려면 Partial 을 앞에 둔다
const Item = Type.Object({ id = Type.Number(), name = Type.String() })
const idRequired = Type.Merge(Type.Pack(Type.Partial(Item), (Type.Object({ id = Type.Number() }))))
Helper.expectFail(idRequired:check({ name = "x" }), "required object property 'id' is missing")
Helper.expectOk(idRequired:check({ id = 1 }))
-- 반대로 두면 Partial 의 선택 id 가 이겨 id 가 빠져도 통과한다
const idOptional = Type.Merge(Type.Pack(Type.Object({ id = Type.Number() }), (Type.Partial(Item))))
Helper.expectOk(idOptional:check({ name = "x" }))

-- Object/Merge 가 아니면 만드는 시점에 거부한다
Helper.expectError(function()
    Type.Partial(Type.Number() :: any)
end, "partial target must be an Object or Merge schema")
Helper.expectError(function()
    Type.Partial({ tag = "Object", props = {} } :: any)
end, "partial target must be an Object or Merge schema")

return true
