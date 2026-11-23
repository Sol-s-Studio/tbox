--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.String({ minBytes = 2, maxBytes = 5 })

Helper.expectOk(schema:checkType("abc"))
Helper.expectFail(schema:checkType(123), "string expected, but got number")

Helper.expectOk(schema:checkConstraints("abc"))
Helper.expectFail(schema:checkConstraints("a"), "string too short. minimum allowed length is 2 bytes")
Helper.expectFail(schema:checkConstraints("abcdef"), "string too long. maximum allowed length is 5 bytes")

const utf8Only = Type.String({ validUtf8Only = true })
Helper.expectOk(utf8Only:checkConstraints("hello"))
-- 0xFF 는 어떤 UTF-8 시퀀스로도 시작할 수 없는 바이트다
Helper.expectFail(utf8Only:checkConstraints(string.char(0xFF)), "invalid UTF-8 string")

Helper.expectEqual(Type.String():luau(), "string")
Helper.expectEqual(Type.String():format(), "TString")

-- 모순되거나 표현할 수 없는 옵션은 만드는 시점에 거부한다
-- Ref: docs/code-review-2026-10-05.md A1-05
Helper.expectError(function()
    Type.String({ maxBytes = -1 })
end, "maxBytes must be a non-negative integer, but got -1")
Helper.expectError(function()
    Type.String({ minBytes = 1.5 })
end, "minBytes must be a non-negative integer, but got 1.5")
Helper.expectError(function()
    Type.String({ minBytes = 5, maxBytes = 2 })
end, "minBytes must not be greater than maxBytes, but got minBytes = 5 and maxBytes = 2")

-- 길이는 바이트 단위다 (한글 한 글자는 UTF-8 로 3바이트)
Helper.expectFail(
    Type.String({ maxBytes = 2 }):checkConstraints("한"),
    "string too long. maximum allowed length is 2 bytes"
)

return true
