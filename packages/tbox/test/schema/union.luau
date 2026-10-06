--!strict

const Type = require("../../src")
const Helper = require("../helper")

-- Optional 처럼 동작하는 hoisted union
const unionTest = Type.Union(Type.Tuple(Type.Number(), Type.Optional(Type.String())))
type unionTest = Type.Static<typeof(unionTest)> -- (number | string)?

Helper.expectOk(Type:runtimeTypeCheck(unionTest, 1))
Helper.expectOk(Type:runtimeTypeCheck(unionTest, "str"))
Helper.expectOk(Type:runtimeTypeCheck(unionTest, nil))
Helper.expectTrue(Type:canBeNil(unionTest), "a union containing an Optional branch should accept nil")

-- 오브젝트 유니온: 어떤 분기와도 일치하지 않으면 각 분기별 실패 사유를 모두 보여준다
const objectUnionTest = Type.Union(
    Type.Tuple(
        Type.Object({ a = Type.Boolean(), c = Type.Number() }),
        Type.Object({ b = Type.Boolean(), c = Type.Number() })
    )
)

Helper.expectFail(
    Type:runtimeTypeCheck(objectUnionTest, { c = 1 }),
    "union value check failed. value did not match any of the union members.\n"
        .. "  branch 1: required object property 'a' is missing\n"
        .. "  branch 2: required object property 'b' is missing"
)
Helper.expectOk(Type:runtimeTypeCheck(objectUnionTest, { a = true, c = 1 }))

-- 제약 검사는 타입 검사를 먼저 통과하는 분기 하나에만 적용된다 (분기 선택엔 타입만 관여한다)
const constrainedUnion = Type.Union(Type.Tuple(Type.Number({ max = 10 }), Type.String()))
Helper.expectFail(Type:runtimeConstraintCheck(constrainedUnion, 11), "number too big. maximum allowed value is 10")

Helper.expectEqual(Type:luauBuild(unionTest), "(number) | ((string)?)")

-- 멤버가 없는 union 은 never 에 해당하므로 만드는 시점에 거부한다
Helper.expectError(function()
    Type.Union(Type.Tuple())
end, "union requires at least one member")

-- 튜플이 아닌 입력이나 스키마가 아닌 멤버는 나중에 내부 에러로 터지기 전에 거부한다 (리뷰 A1-13)
Helper.expectError(function()
    (Type.Union :: any)({ Type.String(), Type.Number() })
end, "union members must be passed as Type.Tuple(...)")
Helper.expectError(function()
    (Type.Union :: any)(Type.Tuple(Type.String(), 1))
end, "union member 2 is not a schema")

return true
