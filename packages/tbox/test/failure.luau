--!strict

-- src/kind.luau 의 검사 실패 (docs/error-path-design.md "결정과 구현 사양"). 메시지 문자열 자체는 각 스키마
-- 테스트가 보므로, 여기서는 실패 트리의 모양(경로, Map 의 target, Union 의 branches, 단계마다의 phase)과
-- 공개 생성자(Type.TypeFailure 등)를 확인한다.

const Type = require("../src")
const Helper = require("./helper")

-- 경로는 배열이라 원소를 하나씩 비교한다 (문자열 "1" 과 숫자 1 을 구분해야 하므로 tostring 으로 합치지 않는다)
const function expectPath(failure: Type.Failure?, expected: { string | number })
    Helper.expectTrue(failure ~= nil, "expected a failure, but the check passed")
    const path = (failure :: Type.Failure):path()
    Helper.expectEqual(#path, #expected)
    for index, key in expected do
        Helper.expectEqual(typeof(path[index]), typeof(key))
        Helper.expectEqual(path[index], key)
    end
end

-- 실패 트리의 모든 노드(cause 사슬과 branches)가 같은 phase 를 갖는지 본다
const function expectPhaseEverywhere(failure: Type.Failure, phase: Type.Phase)
    Helper.expectEqual(failure.phase, phase)
    if failure.cause then
        expectPhaseEverywhere(failure.cause, phase)
    end
    if failure.branches then
        for _, branch in failure.branches do
            expectPhaseEverywhere(branch, phase)
        end
    end
end

----------------------------------------------------------------------------------------------------
-- 경로: Object > Array > Object
----------------------------------------------------------------------------------------------------

const users = Type.Object({ users = Type.Array(Type.Object({ name = Type.String({ maxBytes = 3 }) })) })

const typeFailure = users:check({ users = { { name = "a" }, { name = 1 } } }) :: Type.Failure
expectPath(typeFailure, { "users", 2, "name" })
expectPhaseEverywhere(typeFailure, "type")
Helper.expectEqual(typeFailure.key, "users")
Helper.expectEqual((typeFailure.cause :: Type.Failure).key, 2)
Helper.expectFail(typeFailure:leaf(), "string expected, but got number")
Helper.expectEqual(typeFailure:leaf().key, nil)
Helper.expectEqual(typeFailure:leaf().cause, nil)
-- message() 는 단계마다 머리말 한 줄 + 안쪽 메시지를 들여 붙인 것이다
Helper.expectFail(
    typeFailure,
    "object property 'users' type check failed.\n"
        .. "  array element type check failed at index 2.\n"
        .. "    object property 'name' type check failed.\n"
        .. "      string expected, but got number"
)
Helper.expectEqual(tostring(typeFailure), typeFailure:message())

-- check() 의 제약 실패는 잎부터 맨 바깥까지 모든 노드가 "constraint" 다
const constraintFailure = users:check({ users = { { name = "long name" } } }) :: Type.Failure
expectPath(constraintFailure, { "users", 1, "name" })
expectPhaseEverywhere(constraintFailure, "constraint")

----------------------------------------------------------------------------------------------------
-- Map: 키 실패는 target "key", 값 실패는 target "value". 문자열, 숫자가 아닌 키는 tostring 으로 남는다
----------------------------------------------------------------------------------------------------

const stringToNumber = Type.Map(Type.String(), Type.Number())

const mapKeyFailure = stringToNumber:checkType({ [true] = 1 } :: any) :: Type.Failure
Helper.expectEqual(mapKeyFailure.target, "key")
expectPath(mapKeyFailure, { "true" })

const mapValueFailure = stringToNumber:checkType({ a = "x" } :: any) :: Type.Failure
Helper.expectEqual(mapValueFailure.target, "value")
expectPath(mapValueFailure, { "a" })

-- 숫자 키는 숫자 그대로 남는다
const numberKeyFailure = Type.Map(Type.Number(), Type.String()):checkType({ [3] = 1 } :: any) :: Type.Failure
Helper.expectEqual(numberKeyFailure.target, "value")
expectPath(numberKeyFailure, { 3 })

-- 불리언 키의 값 실패: 키는 tostring 으로, target 은 value
const booleanKeyFailure = Type.Map(Type.Boolean(), Type.Number()):checkType({ [true] = "x" } :: any) :: Type.Failure
Helper.expectEqual(booleanKeyFailure.target, "value")
expectPath(booleanKeyFailure, { "true" })

-- 테이블 키도 값 대신 tostring 결과만 남는다
const tableKey = {}
const tableKeyFailure = Type.Map(Type.Object({}), Type.Number()):checkType({ [tableKey] = "x" } :: any) :: Type.Failure
expectPath(tableKeyFailure, { tostring(tableKey) })

-- 제약 실패도 같은 규칙이다
const limitedValues = Type.Map(Type.String(), Type.Number({ max = 1 }))
const mapConstraintFailure = limitedValues:check({ a = 5 }) :: Type.Failure
Helper.expectEqual(mapConstraintFailure.target, "value")
expectPath(mapConstraintFailure, { "a" })
expectPhaseEverywhere(mapConstraintFailure, "constraint")

-- Map 이 아닌 단계에는 target 이 없다
Helper.expectEqual(typeFailure.target, nil)

----------------------------------------------------------------------------------------------------
-- Optional 은 경로에 단계를 더하지 않는다
----------------------------------------------------------------------------------------------------

const optionalField = Type.Object({ a = Type.Optional(Type.Number()) })
const optionalFailure = optionalField:checkType({ a = "x" }) :: Type.Failure
expectPath(optionalFailure, { "a" })
const optionalNode = optionalFailure.cause :: Type.Failure
Helper.expectEqual(optionalNode.key, nil)
Helper.expectTrue(optionalNode.cause ~= nil, "optional should wrap the inner failure")
Helper.expectFail(optionalFailure:leaf(), "number expected, but got string")

----------------------------------------------------------------------------------------------------
-- Union: 타입 실패는 경로가 멈추고 branches 를 분기 순서대로 든다. 제약 실패는 고른 분기 안으로 이어진다
----------------------------------------------------------------------------------------------------

const union = Type.Union(Type.Pack(Type.Number(), (Type.Object({ x = Type.Number({ max = 1 }) }))))
const unionField = Type.Object({ v = union })

const unionTypeFailure = unionField:checkType({ v = { x = "y" } }) :: Type.Failure
expectPath(unionTypeFailure, { "v" })
const unionNode = unionTypeFailure.cause :: Type.Failure
const branches = unionNode.branches :: { Type.Failure }
Helper.expectEqual(#branches, 2)
Helper.expectFail(branches[1], "number expected, but got table")
-- 분기 안의 경로는 그 분기 실패에서 직접 꺼낸다
expectPath(branches[2], { "x" })
-- Union 타입 실패에는 cause 가 없어서 leaf() 는 Union 노드 자신이다
Helper.expectEqual(unionTypeFailure:leaf(), unionNode)
Helper.expectEqual(unionNode.cause, nil)
expectPhaseEverywhere(unionTypeFailure, "type")

-- 제약 실패: 타입 검사로 이미 두 번째 분기가 정해졌으므로 Union 노드 없이 분기 안으로 경로가 이어진다
const unionConstraintFailure = unionField:check({ v = { x = 5 } }) :: Type.Failure
expectPath(unionConstraintFailure, { "v", "x" })
expectPhaseEverywhere(unionConstraintFailure, "constraint")
Helper.expectEqual((unionConstraintFailure.cause :: Type.Failure).branches, nil)

----------------------------------------------------------------------------------------------------
-- 실패는 얼려 있고, isFailure 로 판정한다
----------------------------------------------------------------------------------------------------

Helper.expectTrue(table.isfrozen(typeFailure), "failure should be frozen")
Helper.expectTrue(table.isfrozen(typeFailure:leaf()), "leaf failure should be frozen")
Helper.expectTrue(table.isfrozen(unionNode), "union failure should be frozen")
Helper.expectTrue(table.isfrozen(branches), "union branches should be frozen")
Helper.expectTrue(not pcall(function()
    (typeFailure :: any).key = "other"
end), "assigning a field on a failure must fail")
-- path() 는 매번 새 배열이라 바꿔도 실패에 영향이 없다
const path = typeFailure:path()
table.insert(path, "extra")
expectPath(typeFailure, { "users", 2, "name" })

Helper.expectTrue(Type.isFailure(typeFailure), "check result should be a failure")
Helper.expectTrue(Type.isFailure(Type.TypeFailure("x")), "constructed failure should be a failure")
Helper.expectTrue(not Type.isFailure({ phase = "type" }), "a plain table is not a failure")
Helper.expectTrue(not Type.isFailure(function()
    return "x"
end), "a closure is not a failure")
Helper.expectTrue(not Type.isFailure(nil), "nil is not a failure")
Helper.expectTrue(not Type.isFailure(Type.Number()), "a schema is not a failure")

----------------------------------------------------------------------------------------------------
-- 공개 생성자
----------------------------------------------------------------------------------------------------

-- describe 함수는 message() 를 부를 때만 호출된다 (Union 이 분기를 시도하다 실패할 때 문자열을 만들지 않도록)
local describeCalls = 0
const lazy = Type.ConstraintFailure(function()
    describeCalls += 1
    return "lazy"
end)
Helper.expectEqual(describeCalls, 0)
Helper.expectEqual(lazy.phase, "constraint")
Helper.expectFail(lazy, "lazy")
Helper.expectEqual(describeCalls, 1)

-- WrapFailure: phase 는 cause 의 것을 물려받고, key 가 nil 이면 경로에 남지 않는다
const wrapped = Type.WrapFailure("outer", Type.WrapFailure(nil, lazy, "middle."), "outer.")
Helper.expectEqual(wrapped.phase, "constraint")
Helper.expectEqual((wrapped.cause :: Type.Failure).phase, "constraint")
expectPath(wrapped, { "outer" })
Helper.expectFail(wrapped, "outer.\n  middle.\n    lazy")
Helper.expectEqual(wrapped:leaf(), lazy)
Helper.expectEqual(Type.WrapFailure(1, lazy, "map.", "key").target, "key")

-- 잘못된 인자는 만드는 자리에서 거부한다
Helper.expectError(function()
    Type.TypeFailure(1 :: any)
end, "failure describe must be a string or a function, but got number")
Helper.expectError(function()
    Type.WrapFailure(
        "a",
        (function()
            return "x"
        end) :: any,
        "a."
    )
end, "wrapped failure cause must be a failure, but got function")
Helper.expectError(function()
    Type.WrapFailure(true :: any, lazy, "a.")
end, "failure key must be a string, a number or nil, but got boolean")
Helper.expectError(function()
    Type.WrapFailure("a", lazy, "a.", "index" :: any)
end, 'failure target must be "key", "value" or nil, but got index')
Helper.expectError(function()
    Type.WrapFailure("a", lazy, nil :: any)
end, "failure describe must be a string or a function, but got nil")
-- describe 함수가 문자열이 아닌 것을 돌려주면 message() 에서 알린다
Helper.expectError(function()
    Type.TypeFailure(function()
        return 1 :: any
    end):message()
end, "failure describe must return a string, but got number")

----------------------------------------------------------------------------------------------------
-- 사용자 정의 종류: 잎 실패를 만들거나 안쪽 실패를 감싼다
----------------------------------------------------------------------------------------------------

const EvenKind = Type.Kind("FailureEven", {
    checkType = function(_self, value)
        if typeof(value) ~= "number" then
            return Type.TypeFailure(function()
                return `even number expected, but got {typeof(value)}`
            end)
        end
        return nil
    end,
    checkConstraints = function(_self, value)
        if value % 2 ~= 0 then
            return Type.ConstraintFailure("number must be even")
        end
        return nil
    end,
    luau = function()
        return "number"
    end,
    format = function()
        return "TFailureEven"
    end,
})
const even = Type.New<<Type.Schema<number>>>(EvenKind, nil, {})
const evenField = Type.Object({ n = even })
const evenTypeFailure = evenField:check({ n = "x" }) :: Type.Failure
expectPath(evenTypeFailure, { "n" })
expectPhaseEverywhere(evenTypeFailure, "type")
Helper.expectFail(evenTypeFailure, "object property 'n' type check failed.\n  even number expected, but got string")
const evenConstraintFailure = evenField:check({ n = 3 }) :: Type.Failure
expectPhaseEverywhere(evenConstraintFailure, "constraint")
Helper.expectFail(evenConstraintFailure:leaf(), "number must be even")

-- 안쪽 스키마의 실패를 WrapFailure 로 감싸 경로에 자기 단계를 더하는 컨테이너
const BoxKind = Type.Kind("FailureBox", {
    checkType = function(self, value)
        if typeof(value) ~= "table" then
            return Type.TypeFailure(`box expected, but got {typeof(value)}`)
        end
        const inner = self.inner:checkType(value.content)
        if inner then
            return Type.WrapFailure("content", inner, "box content type check failed.")
        end
        return nil
    end,
    checkConstraints = function(self, value)
        const inner = self.inner:checkConstraints(value.content)
        if inner then
            return Type.WrapFailure("content", inner, "box content constraint check failed.")
        end
        return nil
    end,
    luau = function(self)
        return `\{ content: {self.inner:luau()} }`
    end,
    format = function(self)
        return `TFailureBox<{self.inner:format()}>`
    end,
    children = function(self)
        return { self.inner }
    end,
})
const boxed = Type.Object({ box = Type.New<<Type.Schema<any>>>(BoxKind, nil, { inner = Type.Number({ max = 1 }) }) })
const boxTypeFailure = boxed:check({ box = { content = "x" } }) :: Type.Failure
expectPath(boxTypeFailure, { "box", "content" })
expectPhaseEverywhere(boxTypeFailure, "type")
Helper.expectFail(
    boxTypeFailure,
    "object property 'box' type check failed.\n  box content type check failed.\n    number expected, but got string"
)
const boxConstraintFailure = boxed:check({ box = { content = 5 } }) :: Type.Failure
expectPath(boxConstraintFailure, { "box", "content" })
expectPhaseEverywhere(boxConstraintFailure, "constraint")

-- 예전 규약(메시지를 만드는 클로저)을 돌려주는 사용자 종류는 그 자리에서 거부된다 (test/kind.luau 의 BrokenReturn 도 참고)
const OldStyleKind = Type.Kind("FailureOldStyle", {
    checkType = function(_self, _value)
        return (function()
            return "old style"
        end) :: any
    end,
    luau = function()
        return "number"
    end,
    format = function()
        return "TFailureOldStyle"
    end,
})
Helper.expectError(function()
    Type.Object({ a = Type.New<<Type.Schema<number>>>(OldStyleKind, nil, {}) }):check({ a = 1 })
end, "kind 'FailureOldStyle' method 'checkType' must return nil or a failure, but got function")

-- 사용자 종류는 메서드에 맞는 phase 의 실패를 돌려줘야 한다. 어기면 check() 의 phase 가 실제로 실패한 단계와 달라진다
const SwappedKind = Type.Kind("FailureSwapped", {
    checkType = function(_self, value)
        if value == "type" then
            return Type.ConstraintFailure("wrong phase")
        end
        return nil
    end,
    checkConstraints = function(_self, value)
        if value == "constraint" then
            return Type.TypeFailure("wrong phase")
        end
        return nil
    end,
    luau = function()
        return "string"
    end,
    format = function()
        return "FailureSwapped"
    end,
})
const swapped = Type.New<<Type.Schema<string>>>(SwappedKind, nil, {})
Helper.expectError(function()
    swapped:check("type")
end, "kind 'FailureSwapped' method 'checkType' must return a type failure, but got a constraint failure")
Helper.expectError(function()
    swapped:check("constraint")
end, "kind 'FailureSwapped' method 'checkConstraints' must return a constraint failure, but got a type failure")

-- 메시지는 검사한 시점의 값을 말한다: 실패를 받은 뒤 배열을 고쳐도 빈 자리가 바뀌지 않는다
const holed = { 1, nil, 3 } :: { any }
const holeFailure = Type.Array(Type.Number()):check(holed) :: Type.Failure
holed[2] = 2
Helper.expectEqual(holeFailure:message(), "array must not have holes, but index 2 is missing")

return true
