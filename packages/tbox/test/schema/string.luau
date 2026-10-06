--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.String({ minLength = 2, maxLength = 5 })

Helper.expectOk(Type:runtimeTypeCheck(schema, "abc"))
Helper.expectFail(Type:runtimeTypeCheck(schema, 123), "string expected, but got number")

Helper.expectOk(Type:runtimeConstraintCheck(schema, "abc"))
Helper.expectFail(Type:runtimeConstraintCheck(schema, "a"), "string too short. minimum allowed length is 2 bytes")
Helper.expectFail(Type:runtimeConstraintCheck(schema, "abcdef"), "string too long. maximum allowed length is 5 bytes")

const utf8Only = Type.String({ validUtf8Only = true })
Helper.expectOk(Type:runtimeConstraintCheck(utf8Only, "hello"))
-- 0xFF 는 어떤 UTF-8 시퀀스로도 시작할 수 없는 바이트다
Helper.expectFail(Type:runtimeConstraintCheck(utf8Only, string.char(0xFF)), "invalid UTF-8 string")

Helper.expectEqual(Type:luauBuild(Type.String()), "string")
Helper.expectEqual(Type:format(Type.String()), "TString")

-- 모순되거나 표현할 수 없는 옵션은 만드는 시점에 거부한다 (리뷰 A1-05)
Helper.expectError(function()
    Type.String({ maxLength = -1 })
end, "maxLength must be a non-negative integer, but got -1")
Helper.expectError(function()
    Type.String({ minLength = 1.5 })
end, "minLength must be a non-negative integer, but got 1.5")
Helper.expectError(function()
    Type.String({ minLength = 5, maxLength = 2 })
end, "minLength must not be greater than maxLength, but got minLength = 5 and maxLength = 2")

-- 길이는 바이트 단위다 (한글 한 글자는 UTF-8 로 3바이트)
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.String({ maxLength = 2 }), "한"),
    "string too long. maximum allowed length is 2 bytes"
)

return true
