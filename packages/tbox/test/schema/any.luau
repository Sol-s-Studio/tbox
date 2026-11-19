--!strict

const Type = require("../../src")
const Helper = require("../helper")

Helper.expectOk(Type.Any():checkType(nil))
Helper.expectOk(Type.Any():checkType(123))
Helper.expectOk(Type.Any():checkType("hello"))
Helper.expectOk(Type.Any():checkType({ 1, 2, 3 }))

-- Any 는 nil 도 허용하므로 Object 의 required 판정에서 optional 취급된다
Helper.expectTrue(Type.Any():isNilable(), "Any should accept nil")

Helper.expectEqual(Type.Any():luau(), "any")
Helper.expectEqual(Type.Any():format(), "TAny")

return true
