--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Singleton("hello" :: "hello")
Helper.expectOk(Type:runtimeTypeCheck(schema, "hello"))
Helper.expectFail(Type:runtimeTypeCheck(schema, "world"), `"hello" expected, but got "world"`)
Helper.expectFail(Type:runtimeTypeCheck(schema, nil), `"hello" expected, but got nil`)

Helper.expectEqual(Type:luauBuild(schema), `"hello"`)
Helper.expectEqual(Type:format(schema), `TSingleton<"hello">`)

const boolSchema = Type.Singleton(true :: true)
Helper.expectOk(Type:runtimeTypeCheck(boolSchema, true))
Helper.expectFail(Type:runtimeTypeCheck(boolSchema, false), "true expected, but got false")
Helper.expectEqual(Type:luauBuild(boolSchema), "true")

-- 의미 있는 스키마가 될 수 없는 싱글톤 값은 만드는 시점에 거부한다 (리뷰 A1-12, A3-06)
Helper.expectError(function()
    (Type.Singleton :: any)(nil)
end, "singleton value must not be nil. use Type.Nil() instead")
Helper.expectError(function()
    (Type.Singleton :: any)(0 / 0)
end, "singleton value must not be nan, because nan never equals anything")

-- 숫자 싱글톤은 Luau 타입으로 표현할 수 없어 luauBuild 는 unknown 이지만, 메시지와 format 에는 값을 보여준다
const five = (Type.Singleton :: any)(5)
Helper.expectEqual(Type:luauBuild(five), "unknown")
Helper.expectEqual(Type:format(five), "TSingleton<5>")
Helper.expectFail(Type:runtimeTypeCheck(five, 6), "5 expected, but got 6")
Helper.expectFail(Type:runtimeTypeCheck(schema, {}), `"hello" expected, but got table`)
-- 제어문자는 이스케이프해서 보여준다
Helper.expectFail(Type:runtimeTypeCheck(schema, "a\nb"), `"hello" expected, but got "a\\nb"`)

return true
