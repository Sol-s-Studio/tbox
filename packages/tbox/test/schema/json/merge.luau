--!strict

const Type = require("../../../src")
const Helper = require("../../helper")

const mergedObjectTest = Type.Merge(Type.Tuple(
    Type.Object({
        a = Type.Number({ notInf = true, notNan = true }),
    }),
    Type.Object({
        b = Type.Number({ max = 10 }),
    }),
    -- 중첩된 Merge 도 병합 대상이 될 수 있다
    Type.Merge(Type.Tuple(Type.Object({
        optional = Type.Optional(Type.Number()),
    })))
))

Helper.expectEqual(
    Type:format(mergedObjectTest),
    "TMerge<TObject<{ a: TNumber }>, TObject<{ b: TNumber }>, TMerge<TObject<{ optional: TOptional<TNumber> }>>>"
)
Helper.expectEqual(Type:luauBuild(mergedObjectTest), "{ a: number, b: number, optional: (number)? }")

-- 필수 필드가 여러 개 빠지면 어느 것이 보고될지는 순회 순서에 달려 있으므로, 하나만 빠뜨려서 확인한다
Helper.expectFail(Type:runtimeTypeCheck(mergedObjectTest, { b = 2 }), "required object property 'a' is missing")
Helper.expectOk(Type:runtimeTypeCheck(mergedObjectTest, { a = 1, b = 2 }))

Helper.expectFail(
    Type:runtimeConstraintCheck(mergedObjectTest, { a = 1, b = 100 }),
    "object property 'b' constraint check failed.\n  number too big. maximum allowed value is 10"
)

-- Merge 는 Object 와 동일한 훅(runtimeTypeChecker/runtimeConstraintChecker/...)을 그대로 재사용한다
Helper.expectFail(
    Type:runtimeTypeCheck(mergedObjectTest, { a = 1, b = 1, extra = true }),
    "object property 'extra' is not allowed"
)

const permissive = Type.Merge(Type.Tuple(Type.Object({ a = Type.Number() })), { allowUnknownProps = true })
Helper.expectOk(Type:runtimeTypeCheck(permissive, { a = 1, extra = true }))
Helper.expectOk(Type:runtimeConstraintCheck(permissive, { a = 1, extra = true }))

-- 튜플이 아닌 입력이나 Object/Merge 가 아닌 멤버는 거부한다 (리뷰 A1-13)
Helper.expectError(function()
    (Type.Merge :: any)({ Type.Object({}) })
end, "merge members must be passed as Type.Tuple(...)")
Helper.expectError(function()
    (Type.Merge :: any)(Type.Tuple(Type.Object({}), Type.String()))
end, "merge member 2 must be an Object or Merge schema")

-- 타입 에러 메시지는 Merge 자신의 format 으로 스키마를 보여준다 (예전에는 TObject<...> 로 표시됐다)
Helper.expectFail(
    Type:runtimeTypeCheck(permissive, 5),
    "table expected for TMerge<TObject<{ a: TNumber }>>, but got number"
)

return true
