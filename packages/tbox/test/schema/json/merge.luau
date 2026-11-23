--!strict

const Type = require("../../../src")
const Helper = require("../../helper")

const mergedObjectTest = Type.Merge(Type.Pack(
    Type.Object({
        a = Type.Number({ notInf = true, notNan = true }),
    }),
    Type.Object({
        b = Type.Number({ max = 10 }),
    }),
    -- 중첩된 Merge 도 병합 대상이 될 수 있다
    Type.Merge(Type.Pack(Type.Object({
        optional = Type.Optional(Type.Number()),
    })))
))

Helper.expectEqual(
    mergedObjectTest:format(),
    "TMerge<TObject<{ a: TNumber }>, TObject<{ b: TNumber }>, TMerge<TObject<{ optional: TOptional<TNumber> }>>>"
)
Helper.expectEqual(mergedObjectTest:luau(), "{ a: number, b: number, optional: (number)? }")

-- 필수 필드가 여러 개 빠지면 어느 것이 보고될지는 순회 순서에 달려 있으므로, 하나만 빠뜨려서 확인한다
Helper.expectFail(mergedObjectTest:checkType({ b = 2 }), "required object property 'a' is missing")
Helper.expectOk(mergedObjectTest:checkType({ a = 1, b = 2 }))

Helper.expectFail(
    mergedObjectTest:checkConstraints({ a = 1, b = 100 }),
    "object property 'b' constraint check failed.\n  number too big. maximum allowed value is 10"
)

Helper.expectEqual(tostring(mergedObjectTest), mergedObjectTest:format())
Helper.expectTrue(not mergedObjectTest:isNilable(), "merge cannot be nil")
-- children 은 Object 와 같이 합쳐진 필드의 스키마다 (구성 요소 Object 들이 아니다): 실제로 검사되는 것이 합친 props
-- 이기 때문이다. 구성 요소는 schema.components 에 남아 있고 format() 이 그것을 보여준다
-- Ref: docs/code-review-2026-10-05.md agy regress4 REG-01
const mergedChildren = {}
for _, child in mergedObjectTest:children() do
    table.insert(mergedChildren, child:format())
end
table.sort(mergedChildren)
Helper.expectEqual(table.concat(mergedChildren, ", "), "TNumber, TNumber, TOptional<TNumber>")
Helper.expectEqual(mergedObjectTest.components.n, 3)

-- Merge 는 Object 의 메서드(Object.kind.methods)를 그대로 재사용한다. 그래서 필드 실패 메시지도 "object property" 다
Helper.expectFail(mergedObjectTest:checkType({ a = 1, b = 1, extra = true }), "object property 'extra' is not allowed")

const permissive = Type.Merge(Type.Pack(Type.Object({ a = Type.Number() })), { allowUnknownProps = true })
Helper.expectOk(permissive:checkType({ a = 1, extra = true }))
Helper.expectOk(permissive:checkConstraints({ a = 1, extra = true }))

-- 튜플이 아닌 입력이나 Object/Merge 가 아닌 멤버는 거부한다
-- Ref: docs/code-review-2026-10-05.md A1-13
Helper.expectError(function()
    (Type.Merge :: any)({ Type.Object({}) })
end, "merge members must be passed as Type.Pack(...)")
Helper.expectError(function()
    (Type.Merge :: any)(Type.Pack(Type.Object({}), Type.String()))
end, "merge member 2 must be an Object or Merge schema")

-- 타입 에러 메시지는 Merge 자신의 format 으로 스키마를 보여준다 (Object 의 것을 쓰면 TObject<...> 로 표시된다)
Helper.expectFail(permissive:checkType(5), "table expected for TMerge<TObject<{ a: TNumber }>>, but got number")

return true
