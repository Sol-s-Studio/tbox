--!strict

const Type = require("../../src")
const Helper = require("../helper")

Helper.expectOk(Type.Nil():checkType(nil))
Helper.expectFail(Type.Nil():checkType(1), "nil expected, but got number")
Helper.expectTrue(Type.Nil():isNilable(), "Nil should accept nil")

Helper.expectEqual(Type.Nil():luau(), "nil")
Helper.expectEqual(Type.Nil():format(), "TNil")

return true
