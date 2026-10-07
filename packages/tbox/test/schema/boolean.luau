--!strict

const Type = require("../../src")
const Helper = require("../helper")

Helper.expectOk(Type.Boolean():checkType(true))
Helper.expectOk(Type.Boolean():checkType(false))
Helper.expectFail(Type.Boolean():checkType(1), "boolean expected, but got number")
Helper.expectFail(Type.Boolean():checkType(nil), "boolean expected, but got nil")

Helper.expectEqual(Type.Boolean():luau(), "boolean")
Helper.expectEqual(Type.Boolean():format(), "TBoolean")

return true
