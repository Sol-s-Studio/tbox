--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Map(Type.String(), Type.Number(), { maxItems = 2, minItems = 1 })

Helper.expectOk(schema:checkType({ a = 1, b = 2 }))
Helper.expectFail(schema:checkType(123), "table expected for TMap<TString, TNumber>, but got number")
Helper.expectFail(
    schema:checkType({ [1] = 1 }),
    "map key 1 (number) type check failed.\n  string expected, but got number"
)
Helper.expectFail(
    schema:checkType({ a = "not a number" }),
    'map value type check failed at key "a".\n  number expected, but got string'
)

Helper.expectOk(schema:checkConstraints({ a = 1 }))
Helper.expectFail(schema:checkConstraints({}), "map has too few items. minimum allowed count is 1")
Helper.expectFail(
    schema:checkConstraints({ a = 1, b = 2, c = 3 }),
    "map has too many items. maximum allowed count is 2"
)

Helper.expectEqual(schema:luau(), "{ [string]: number }")

-- 문자열 싱글톤 키는 괄호로 감싸 인덱서로 만든다. `{ ["x"]: number }` 는 필수 필드 x 라는 뜻이 되어,
-- 런타임이 받는 {} 를 거부하는 다른 타입이 된다
const singletonKey = Type.Map(Type.Singleton("x" :: "x"), Type.Number())
Helper.expectEqual(singletonKey:luau(), '{ [("x")]: number }')
Helper.expectOk(singletonKey:checkType({}))
-- 키에 NUL 이 있어도 괄호 안에서는 파싱된다
Helper.expectParsableType((Type.Map :: any)((Type.Singleton :: any)("a\0"), Type.Number()):luau())
Helper.expectEqual(schema:format(), "TMap<TString, TNumber>")

-- 메타테이블의 __iter 는 무시하고 실제 항목만 검사한다
const mapLiar = setmetatable({ a = "not a number" }, {
    __iter = function()
        return next, { a = 1 }
    end,
})
Helper.expectFail(
    Type.Map(Type.String(), Type.Number()):checkType(mapLiar),
    'map value type check failed at key "a".\n  number expected, but got string'
)

-- 모순되거나 표현할 수 없는 옵션은 만드는 시점에 거부한다
-- Ref: docs/code-review-2026-10-05.md A1-05
Helper.expectError(function()
    Type.Map(Type.Optional(Type.String()), Type.Number())
end, "map key schema must not accept nil, because table keys cannot be nil. got TOptional<TString>")
Helper.expectError(function()
    Type.Map(Type.String(), Type.Number(), { minItems = 2, maxItems = 1 })
end, "minItems must not be greater than maxItems, but got minItems = 2 and maxItems = 1")

-- 키 자체가 틀리면 어떤 키인지 메시지에 나온다 ("map key type check failed." 뿐이면 어느 키인지 찾을 수 없다)
const sideMap =
    Type.Map(Type.Union(Type.Pack(Type.Singleton("buy" :: "buy"), (Type.Singleton("sell" :: "sell")))), Type.Number())
Helper.expectFail(
    sideMap:checkType({ other = 1 }),
    'map key "other" type check failed.\n  union value check failed. value did not match any of the union members.\n    branch 1: "buy" expected, but got "other"\n    branch 2: "sell" expected, but got "other"'
)

-- 스키마가 아닌 키/값은 만드는 시점에 거부한다
-- Ref: docs/code-review-2026-10-05.md agy regress3 API-02
Helper.expectError(function()
    Type.Map(123 :: any, Type.Number())
end, "map key is not a schema")
Helper.expectError(function()
    Type.Map(Type.String(), 123 :: any)
end, "map value is not a schema")

return true
