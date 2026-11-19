--!strict

const Type = require("../../src")
const Helper = require("../helper")

-- Unsafe 는 런타임 검사를 전혀 하지 않고 항상 통과한다 (정적 타입만 명시적 타입 인자로 부여)
const schema = Type.Unsafe<<number>>({ luauType = "number" })
Helper.expectOk(schema:checkType("not a number at all"))
Helper.expectOk(schema:checkType(nil))

Helper.expectEqual(schema:luau(), "number")
Helper.expectEqual(schema:format(), "TUnsafe<number>")

-- luauType 을 생략하면 "unknown", isNilable 은 false 가 기본값이다
const bare = Type.Unsafe()
Helper.expectEqual(bare:luau(), "unknown")
Helper.expectTrue(not bare:isNilable(), "isNilable should default to false")

const nilable = Type.Unsafe({ nilable = true })
Helper.expectTrue(nilable:isNilable(), "isNilable should reflect the option")

return true
