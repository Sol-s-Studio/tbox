--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Singleton("hello" :: "hello")
Helper.expectOk(Type:runtimeTypeCheck(schema, "hello"))
Helper.expectFail(Type:runtimeTypeCheck(schema, "world"), `"hello" expected for Singleton<"hello">, but got string`)
Helper.expectFail(Type:runtimeTypeCheck(schema, nil), `"hello" expected for Singleton<"hello">, but got nil`)

Helper.expectEqual(Type:luauBuild(schema), `"hello"`)
Helper.expectEqual(Type:format(schema), `TSingleton<"hello">`)

const boolSchema = Type.Singleton(true :: true)
Helper.expectOk(Type:runtimeTypeCheck(boolSchema, true))
Helper.expectFail(Type:runtimeTypeCheck(boolSchema, false), "true expected for Singleton<true>, but got boolean")
Helper.expectEqual(Type:luauBuild(boolSchema), "true")

-- 의미 있는 스키마가 될 수 없는 싱글톤 값은 만드는 시점에 거부한다 (리뷰 A1-12, A3-06)
Helper.expectError(function()
    (Type.Singleton :: any)(nil)
end, "singleton value must not be nil. use Type.Nil() instead")
Helper.expectError(function()
    (Type.Singleton :: any)(0 / 0)
end, "singleton value must not be nan, because nan never equals anything")

return true
