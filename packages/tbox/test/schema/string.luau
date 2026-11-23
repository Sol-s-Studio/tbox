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

-- 코드포인트 수로 센다 ("한글" 은 6바이트, 코드포인트 2개)
const chars = Type.String({ minUtf8Chars = 2, maxUtf8Chars = 3 })
Helper.expectOk(chars:checkConstraints("한글"))
Helper.expectOk(chars:checkConstraints("abc"))
Helper.expectFail(chars:checkConstraints("한"), "string too short. minimum allowed length is 2 UTF-8 characters")
Helper.expectFail(
    chars:checkConstraints("한글한글"),
    "string too long. maximum allowed length is 3 UTF-8 characters"
)
-- 조합형: 한글 자모 3개(ᄒ ᅡ ᆫ)는 보이는 한 글자지만 코드포인트 3개라 maxUtf8Chars = 2 를 넘는다
Helper.expectFail(
    Type.String({ maxUtf8Chars = 2 }):checkConstraints("\u{1112}\u{1161}\u{11AB}"),
    "string too long. maximum allowed length is 2 UTF-8 characters"
)
-- 코드포인트를 세려면 UTF-8 이어야 한다. validUtf8Only 없이도 잘못된 문자열은 같은 메시지로 거부한다
Helper.expectFail(chars:checkConstraints("a" .. string.char(0xFF)), "invalid UTF-8 string")
-- 바이트와 코드포인트 제한을 같이 주면 바이트가 먼저다
Helper.expectFail(
    Type.String({ maxBytes = 3, maxUtf8Chars = 10 }):checkConstraints("한글"),
    "string too long. maximum allowed length is 3 bytes"
)
Helper.expectError(function()
    Type.String({ minUtf8Chars = 3, maxUtf8Chars = 2 })
end, "minUtf8Chars must not be greater than maxUtf8Chars, but got minUtf8Chars = 3 and maxUtf8Chars = 2")
Helper.expectError(function()
    Type.String({ maxUtf8Chars = -1 })
end, "maxUtf8Chars must be a non-negative integer, but got -1")

-- pattern 은 앵커 없는 Lua 패턴이다. 메시지에는 값이 아니라 패턴이 들어간다
const ident = Type.String({ pattern = "^[%a_][%w_]*$" })
Helper.expectOk(ident:checkConstraints("item_1"))
Helper.expectFail(ident:checkConstraints("1item"), "string does not match pattern '^[%a_][%w_]*$'")
Helper.expectOk(Type.String({ pattern = "Part" }):checkConstraints("SpawnPartX"))
-- 패턴은 길이 검사 뒤에 돈다
Helper.expectFail(
    Type.String({ maxBytes = 2, pattern = "^%d+$" }):checkConstraints("abc"),
    "string too long. maximum allowed length is 2 bytes"
)
-- 잘못된 패턴은 만드는 시점에 거부한다 ("%" 하나는 빈 문자열에서도 터진다)
Helper.expectError(function()
    Type.String({ pattern = "%" })
end, "pattern is not a valid lua pattern: malformed pattern (ends with '%')")
Helper.expectError(function()
    Type.String({ pattern = 1 :: any })
end, "pattern must be a string, but got number")
-- 빈 문자열 확인을 빠져나가는 패턴("abc%" 는 빈 문자열에서 'a' 에서 멈춘다)은 검사할 때 제약 실패가 된다
Helper.expectFail(
    Type.String({ pattern = "abc%" }):checkConstraints("abc"),
    "pattern is not a valid lua pattern: malformed pattern (ends with '%')"
)
Helper.expectFail(
    Type.String({ pattern = "a[b" }):checkConstraints("abc"),
    "pattern is not a valid lua pattern: malformed pattern (missing ']')"
)

return true
