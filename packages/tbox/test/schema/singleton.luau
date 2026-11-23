--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Singleton("hello" :: "hello")
Helper.expectOk(schema:checkType("hello"))
Helper.expectFail(schema:checkType("world"), `"hello" expected, but got "world"`)
Helper.expectFail(schema:checkType(nil), `"hello" expected, but got nil`)

Helper.expectEqual(schema:luau(), `"hello"`)
Helper.expectEqual(schema:format(), `TSingleton<"hello">`)

const boolSchema = Type.Singleton(true :: true)
Helper.expectOk(boolSchema:checkType(true))
Helper.expectFail(boolSchema:checkType(false), "true expected, but got false")
Helper.expectEqual(boolSchema:luau(), "true")

-- 의미 있는 스키마가 될 수 없는 싱글톤 값은 만드는 시점에 거부한다
-- Ref: docs/code-review-2026-10-05.md A1-12, A3-06
Helper.expectError(function()
    (Type.Singleton :: any)(nil)
end, "singleton value must not be nil. use Type.Nil() instead")
Helper.expectError(function()
    (Type.Singleton :: any)(0 / 0)
end, "singleton value must not be nan, because nan never equals anything")

-- 숫자 싱글톤은 Luau 에 숫자 리터럴 타입이 없어 luauBuild 는 number 로 넓혀지지만, 메시지와 format 에는 값을 보여준다
const five = Type.Singleton(5)
Helper.expectEqual(five:luau(), "number")
Helper.expectEqual(five:format(), "TSingleton<5>")
Helper.expectFail(five:checkType(6), "5 expected, but got 6")
Helper.expectFail(schema:checkType({}), `"hello" expected, but got table`)
-- 제어문자는 이스케이프해서 보여준다
Helper.expectFail(schema:checkType("a\nb"), `"hello" expected, but got "a\\nb"`)

return true
