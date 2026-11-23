--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Optional(Type.Number({ min = 0 }))

Helper.expectOk(schema:checkType(nil))
Helper.expectOk(schema:checkType(5))
Helper.expectFail(
    schema:checkType("5"),
    "optional value is not nil, but its inner type check failed.\n  number expected, but got string"
)

Helper.expectTrue(schema:isNilable(), "Optional should accept nil")

Helper.expectOk(schema:checkConstraints(nil))
Helper.expectOk(schema:checkConstraints(5))
Helper.expectFail(schema:checkConstraints(-1), "number too small. minimum allowed value is 0")

Helper.expectEqual(schema:luau(), "(number)?")
Helper.expectEqual(schema:format(), "TOptional<TNumber>")

-- 스키마가 아닌 값은 만드는 시점에 거부한다. 그대로 두면 검사할 때 내부 에러로 터진다
-- Ref: docs/code-review-2026-10-05.md agy regress3 API-02
Helper.expectError(function()
    Type.Optional(123 :: any)
end, "optional inner is not a schema")

return true
