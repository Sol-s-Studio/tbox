--!strict

-- src/kind.luau: 스키마 종류 정의 규칙. 사용자 정의 종류는 공개 API (Type.Kind / Type.New / Type.isSchema) 로 확인한다.

const Type = require("../src")
const Helper = require("./helper")

const function noFailure(): Type.Failure?
    return nil
end
const function text(): string
    return "x"
end

-- 필수 메서드가 없거나 tag 가 잘못되면 정의 시점에 거부한다
Helper.expectError(function()
    Type.Kind("Broken", { luau = text, format = text } :: any)
end, "kind 'Broken' requires method 'checkType'")
Helper.expectError(function()
    Type.Kind("", { checkType = noFailure, luau = text, format = text })
end, "kind tag must be a non-empty string, but got ")
Helper.expectError(function()
    Type.Kind("Broken", { checkType = noFailure, luau = text, format = text, isNilable = true } :: any)
end, "kind 'Broken' method 'isNilable' must be a function")
-- 내장 tag 를 쓰면 tag 로 분기하는 쪽(tbox_squish 등)이 내장 타입으로 오해하므로 거부한다
-- Ref: docs/code-review-2026-10-05.md agy regress4 HOLE-06
Helper.expectError(function()
    Type.Kind("Number", { checkType = noFailure, luau = text, format = text })
end, "kind tag 'Number' is reserved for a built-in schema")

const Plain = Type.Kind("Plain", { checkType = noFailure, luau = text, format = text })
const plain = Type.New<<any>>(Plain, { id = "i", title = "t", description = "d" }, { size = 1 })
Helper.expectEqual(plain.tag, "Plain")
Helper.expectEqual(plain.id, "i")
Helper.expectEqual(plain.title, "t")
Helper.expectEqual(plain.description, "d")
Helper.expectEqual(plain.size, 1)
Helper.expectTrue(Type.isSchema(plain), "kind instance should be a schema")
-- 기본 메서드: 제약 없음, nil 불가, 자식 없음
Helper.expectOk(plain:check(1))
Helper.expectOk(plain:checkConstraints(1))
Helper.expectTrue(plain:is(1), "plain accepts anything")
Helper.expectTrue(not plain:isNilable(), "default isNilable should be false")
Helper.expectEqual(#plain:children(), 0)
Helper.expectEqual(tostring(plain), "x")

-- tag 필드를 가진 평범한 테이블은 스키마가 아니다 (덕 타이핑 오탐 방지)
Helper.expectTrue(not Type.isSchema({ tag = "Plain" }), "duck-typed table is not a schema")
Helper.expectTrue(not Type.isSchema(5), "number is not a schema")

-- 메서드와 같은 이름의 데이터 필드는 그 메서드를 가리므로 만들 때 거부한다
Helper.expectError(function()
    Type.New<<any>>(Plain, nil, { format = "u8" })
end, "schema field 'format' of kind 'Plain' shadows the method of the same name")

-- 인스턴스는 얼려 있다: 만든 뒤 필드를 바꾸거나 메서드를 가리는 필드를 대입할 수 없다
-- Ref: docs/code-review-2026-10-05.md agy regress4 HOLE-04
Helper.expectTrue(table.isfrozen(plain), "schema instance should be frozen")
Helper.expectTrue(table.isfrozen(Type.Number()), "built-in schema instance should be frozen")
Helper.expectTrue(not pcall(function()
    plain.checkType = noFailure
end), "assigning a method on an instance must fail")
-- 얼린 data 를 넘겨도 된다 (복사해서 쓴다)
Helper.expectEqual(Type.New<<any>>(Plain, nil, table.freeze({ size = 2 })).size, 2)

-- 선택 메서드를 주면 기본값 대신 쓰인다
const inner = Type.Number()
const Custom = Type.Kind("Custom", {
    checkType = noFailure,
    checkConstraints = function(_self, value)
        if value == "bad" then
            return function()
                return Type.ConstraintFailure("custom constraint failed")
            end
        end
        return nil
    end,
    luau = text,
    format = text,
    isNilable = function()
        return true
    end,
    children = function(self)
        return { self.inner }
    end,
})
const custom = Type.New<<Type.Schema<any>>>(Custom, nil, { inner = inner })
Helper.expectFail(custom:check("bad"), "custom constraint failed")
Helper.expectTrue(not custom:is("bad"), "constraint failure should make is() false")
Helper.expectTrue(custom:isNilable(), "overridden isNilable should be true")
Helper.expectEqual(custom:children()[1], inner)
-- nil 을 받는 사용자 정의 종류는 내장 Optional 과 똑같이 취급된다: Object 에서는 선택 필드, Array 원소로는 거부
Helper.expectOk(Type.Object({ field = custom }):check({}))
Helper.expectError(function()
    Type.Array(custom)
end, "array element schema must not accept nil, because arrays cannot have holes. got x")
Helper.expectError(function()
    Type.Map(custom, Type.Number())
end, "map key schema must not accept nil, because table keys cannot be nil. got x")

-- 메서드가 규약을 어긴 값을 돌려주면 그 자리에서 알린다. 조용히 두면 checkType 이 false 를 돌려주는 종류는
-- 모든 값을 통과시킨다
-- Ref: docs/code-review-2026-10-05.md agy regress4 HOLE-01, HOLE-02
const function broken(overrides: { [string]: any }): any
    const methods: { [string]: any } = { checkType = noFailure, luau = text, format = text }
    for name, method in overrides do
        methods[name] = method
    end
    return Type.New<<any>>(Type.Kind("BrokenReturn", methods :: any), nil, {})
end
const function returns(value: any): () -> any
    return function()
        return value
    end
end
Helper.expectError(function()
    broken({ checkType = returns(false) }):check(1)
end, "kind 'BrokenReturn' method 'checkType' must return nil or a failure function, but got boolean")
Helper.expectError(function()
    broken({ checkType = returns("failed") }):is(1)
end, "kind 'BrokenReturn' method 'checkType' must return nil or a failure function, but got string")
Helper.expectError(function()
    Type.Union(Type.Pack(broken({ checkType = returns(false) }), (Type.String()))):check(true)
end, "kind 'BrokenReturn' method 'checkType' must return nil or a failure function, but got boolean")
Helper.expectError(function()
    broken({ checkConstraints = returns(true) }):check(1)
end, "kind 'BrokenReturn' method 'checkConstraints' must return nil or a failure function, but got boolean")
-- 실패 객체를 바로 돌려주는 종류(함수로 감싸지 않음)도 거부한다
Helper.expectError(function()
    broken({ checkConstraints = returns(Type.ConstraintFailure("eager")) }):check(1)
end, "kind 'BrokenReturn' method 'checkConstraints' must return nil or a failure function, but got table")
-- 메시지 문자열을 돌려주는 함수는 함수라서 돌려준 자리에서는 통과하고, 부를 때 실패 객체가 아니므로 거부된다
const oldStyle = broken({ checkType = returns(function()
    return "old style"
end) }):check(1)
Helper.expectError(function()
    oldStyle()
end, "kind 'BrokenReturn' method 'checkType' failure function must return a failure, but got string")
-- 실패처럼 생긴 평범한 테이블은 실패가 아니다
Helper.expectError(function()
    broken({ checkConstraints = returns(function()
        return { phase = "constraint" }
    end) }):check(1)()
end, "kind 'BrokenReturn' method 'checkConstraints' failure function must return a failure, but got table")
Helper.expectError(function()
    broken({ luau = returns(nil) }):luau()
end, "kind 'BrokenReturn' method 'luau' must return a string, but got nil")
Helper.expectError(function()
    tostring(broken({ format = returns(1) }))
end, "kind 'BrokenReturn' method 'format' must return a string, but got number")
Helper.expectError(function()
    broken({ isNilable = returns(nil) }):isNilable()
end, "kind 'BrokenReturn' method 'isNilable' must return a boolean, but got nil")
Helper.expectError(function()
    broken({ children = returns(nil) }):children()
end, "kind 'BrokenReturn' method 'children' must return a table, but got nil")

-- 옵션 이름을 선언한 종류는 그 밖의 옵션을 거부한다. 선언하지 않으면 확인하지 않는다
const Limited = Type.Kind("Limited", { checkType = noFailure, luau = text, format = text }, { "limit" })
Helper.expectEqual(Type.New<<any>>(Limited, { limit = 3, title = "t" } :: any, {}).title, "t")
Helper.expectError(function()
    Type.New<<any>>(Limited, { limt = 3 } :: any, {})
end, "unknown option 'limt' for Limited")
Helper.expectEqual(Type.New<<any>>(Plain, { anything = 1 } :: any, {}).tag, "Plain")

-- 내장 타입은 모르는 옵션을 거부한다: 오타나 사라진 옛 이름이 조용히 무시되면 제약이 빠진 스키마가 된다.
-- 공통 메타(id/title/description)는 모든 내장 타입이 받는다
-- Ref: docs/code-review-2026-10-05.md agy regress4 OPT-02
Helper.expectError(function()
    Type.Number({ isFinite = true } :: any)
end, "unknown option 'isFinite' for Number")
Helper.expectError(function()
    Type.Number({ minn = 0 } :: any)
end, "unknown option 'minn' for Number")
Helper.expectError(function()
    Type.Array(Type.Number(), { fixedLength = 3 } :: any)
end, "unknown option 'fixedLength' for Array")
Helper.expectError(function()
    Type.Object({}, { allowUnknownProp = true } :: any)
end, "unknown option 'allowUnknownProp' for Object")
Helper.expectError(function()
    Type.Partial(Type.Object({}), { allowUnknownProp = true } :: any)
end, "unknown option 'allowUnknownProp' for Object")
for name, schema in
    {
        Number = Type.Number({ id = "i", title = "t", description = "d" }),
        String = Type.String({ id = "i", title = "t", description = "d" }),
        Array = Type.Array(Type.Number(), { id = "i", title = "t", description = "d" }),
        Object = Type.Object({}, { id = "i", title = "t", description = "d" }),
        Optional = Type.Optional(Type.Number(), { id = "i", title = "t", description = "d" }),
        Union = Type.Union(Type.Pack(Type.Number(), (Type.String())), { id = "i", title = "t", description = "d" }),
        Vector3 = Type.Vector3({ id = "i", title = "t", description = "d" }),
    } :: { [string]: any }
do
    Helper.expectEqual(schema.id, "i", `{name} id`)
    Helper.expectEqual(schema.title, "t", `{name} title`)
    Helper.expectEqual(schema.description, "d", `{name} description`)
end

return true
