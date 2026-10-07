--!strict

-- src/kind.luau: Kind/New/isSchema 단위 테스트 (스키마 종류 정의 규칙)

const Kind = require("../src/kind")
const Helper = require("./helper")

const function noFailure(): Kind.Failure?
    return nil
end
const function text(): string
    return "x"
end

-- 필수 메서드가 없으면 정의 시점에 거부한다
Helper.expectError(function()
    Kind.Kind("Broken", { luau = text, format = text } :: any)
end, "kind 'Broken' requires method 'checkType'")
Helper.expectError(function()
    Kind.Kind("", { checkType = noFailure, luau = text, format = text })
end, "kind tag must be a non-empty string, but got ")

const Plain = Kind.Kind("Plain", { checkType = noFailure, luau = text, format = text })
const plain = Kind.New<<any>>(Plain, { title = "t" }, { size = 1 })
Helper.expectEqual(plain.tag, "Plain")
Helper.expectEqual(plain.title, "t")
Helper.expectEqual(plain.size, 1)
Helper.expectTrue(Kind.isSchema(plain), "kind instance should be a schema")
-- 기본 메서드: 제약 없음, nil 불가, 자식 없음
Helper.expectOk(plain:checkConstraints(1))
Helper.expectTrue(not plain:canBeNil(), "default canBeNil should be false")
Helper.expectEqual(#plain:children(), 0)
Helper.expectEqual(tostring(plain), "x")

-- tag 필드를 가진 평범한 테이블은 스키마가 아니다 (덕 타이핑 오탐 방지)
Helper.expectTrue(not Kind.isSchema({ tag = "Plain" }), "duck-typed table is not a schema")
Helper.expectTrue(not Kind.isSchema(5), "number is not a schema")

-- 메서드와 같은 이름의 데이터 필드는 그 메서드를 가리므로 만들 때 거부한다
Helper.expectError(function()
    Kind.New<<any>>(Plain, nil, { format = "u8" })
end, "schema field 'format' of kind 'Plain' shadows the method of the same name")

return true
