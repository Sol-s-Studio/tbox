--!strict

-- src/kind.luau 의 검사 실패 (docs/error-path-design.md "v2"). 메시지 문자열 자체는 각 스키마 테스트가 보므로,
-- 여기서는 검사가 돌려주는 함수(LazyFailure)가 언제 실패 객체를 만드는지, 실패 트리의 모양(경로, Map 의 target,
-- Union 의 branches, 단계마다의 phase)과 공개 생성자(Type.TypeFailure 등)를 확인한다.

const Type = require("../src")
const Helper = require("./helper")

-- 검사가 실패를 돌려줬는지 확인하고 실패 객체를 만들어 돌려준다
const function fail(lazy: Type.LazyFailure?): Type.Failure
    Helper.expectTrue(lazy ~= nil, "expected a failure, but the check passed")
    return (lazy :: Type.LazyFailure)()
end

-- 경로는 배열이라 원소를 하나씩 비교한다 (문자열 "1" 과 숫자 1 을 구분해야 하므로 tostring 으로 합치지 않는다)
const function expectPath(failure: Type.Failure, expected: { string | number })
    const path = failure:path()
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
-- 지연: 실패 객체는 돌려받은 함수를 부를 때 비로소, 부를 때마다 새로 만들어진다
----------------------------------------------------------------------------------------------------

-- 생성자 호출 횟수를 세는 사용자 종류. 검사 자체는 생성자를 부르지 않아야 한다
local built = 0
const CountingKind = Type.Kind("FailureCounting", {
    checkType = function(_self, value)
        if typeof(value) ~= "number" then
            return function()
                built += 1
                return Type.TypeFailure(`counted number expected, but got {typeof(value)}`)
            end
        end
        return nil
    end,
    luau = function()
        return "number"
    end,
    format = function()
        return "TFailureCounting"
    end,
})
const counting = Type.New<<Type.Schema<number>>>(CountingKind, nil, {})
const countingField = Type.Object({ n = counting })
const countingUnion = Type.Union(Type.Pack(counting, (Type.String())))

const countingLazy = countingField:check({ n = "x" }) :: Type.LazyFailure
Helper.expectEqual(built, 0)
const first = countingLazy()
Helper.expectEqual(built, 1)
Helper.expectEqual(first:message(), "object property 'n' type check failed.\n  counted number expected, but got string")
-- 다시 부르면 새 객체를 만든다 (실패 객체는 얼려 있어 공유해도 되지만, 함수는 캐시하지 않는다)
const second = countingLazy()
Helper.expectEqual(built, 2)
Helper.expectTrue(first ~= second, "each call should make a new failure")
Helper.expectEqual(second:message(), first:message())

-- Union 이 분기를 거부하는 것은 정상 흐름이라 거기서도 생성자가 불리지 않는다
built = 0
Helper.expectOk(countingUnion:check("text"))
Helper.expectEqual(built, 0)
const unionLazy = countingUnion:check(true) :: Type.LazyFailure
Helper.expectEqual(built, 0)
Helper.expectEqual(#(unionLazy().branches :: { Type.Failure }), 2)
Helper.expectEqual(built, 1)

----------------------------------------------------------------------------------------------------
-- 경로: Object > Array > Object
----------------------------------------------------------------------------------------------------

const users = Type.Object({ users = Type.Array(Type.Object({ name = Type.String({ maxBytes = 3 }) })) })

const typeFailure = fail(users:check({ users = { { name = "a" }, { name = 1 } } }))
expectPath(typeFailure, { "users", 2, "name" })
expectPhaseEverywhere(typeFailure, "type")
Helper.expectEqual(typeFailure.key, "users")
Helper.expectEqual((typeFailure.cause :: Type.Failure).key, 2)
Helper.expectEqual(typeFailure:leaf():message(), "string expected, but got number")
Helper.expectEqual(typeFailure:leaf().key, nil)
Helper.expectEqual(typeFailure:leaf().cause, nil)
-- message() 는 단계마다 머리말 한 줄 + 안쪽 메시지를 들여 붙인 것이다
Helper.expectEqual(
    typeFailure:message(),
    "object property 'users' type check failed.\n"
        .. "  array element type check failed at index 2.\n"
        .. "    object property 'name' type check failed.\n"
        .. "      string expected, but got number"
)
Helper.expectEqual(tostring(typeFailure), typeFailure:message())

-- check() 의 제약 실패는 잎부터 맨 바깥까지 모든 노드가 "constraint" 다
const constraintFailure = fail(users:check({ users = { { name = "long name" } } }))
expectPath(constraintFailure, { "users", 1, "name" })
expectPhaseEverywhere(constraintFailure, "constraint")

----------------------------------------------------------------------------------------------------
-- 잎도 자리를 가리킨다: 빠진 필드, 허용되지 않은 필드, 배열의 빈 자리는 그 멤버가 경로의 끝이다
----------------------------------------------------------------------------------------------------

const profile = Type.Object({ user = Type.Object({ name = Type.String(), age = Type.Number() }) })

const missingFailure = fail(profile:check({ user = { age = 1 } }))
expectPath(missingFailure, { "user", "name" })
Helper.expectEqual(missingFailure:leaf().key, "name")
Helper.expectEqual(missingFailure:leaf():message(), "required object property 'name' is missing")

const unknownFailure = fail(profile:check({ user = { name = "a", age = 1, extra = true } }))
expectPath(unknownFailure, { "user", "extra" })
Helper.expectEqual(unknownFailure:leaf():message(), "object property 'extra' is not allowed")

-- 문자열이 아닌 키: 숫자는 경로에 남고, 테이블 같은 키는 자리를 표현할 수 없어 빠진다
const numberKeyObject = fail(profile:check({ user = { name = "a", age = 1, [2] = true } }))
expectPath(numberKeyObject, { "user", 2 })
const tableKeyObject = fail(profile:check({ user = { name = "a", age = 1, [{}] = true } }))
expectPath(tableKeyObject, { "user" })

const holes = Type.Object({ items = Type.Array(Type.Number()) })
const holeFailure = fail(holes:check({ items = { 1, nil, 3 } :: { any } }))
expectPath(holeFailure, { "items", 2 })
const badIndexFailure = fail(holes:check({ items = { 1, [1.5] = 2 } :: any }))
expectPath(badIndexFailure, { "items", 1.5 })
const stringIndexFailure = fail(holes:check({ items = { 1, x = 2 } :: any }))
expectPath(stringIndexFailure, { "items", "x" })

-- ColorSequence 의 color: 키포인트 번호, 그다음 프로퍼티 이름 "Value" (mock 이라 제약 단계만 본다)
const sequenceColor = Type.ColorSequence({ color = Type.Color3({ clampedOnly = true }) })
const colorFailure = fail(sequenceColor:checkConstraints({
    Keypoints = { { Time = 0, Value = { R = 0, G = 0, B = 0 } }, { Time = 1, Value = { R = 0, G = 0, B = 2 } } },
}))
expectPath(colorFailure, { 2, "Value" })
expectPhaseEverywhere(colorFailure, "constraint")
Helper.expectEqual(colorFailure:leaf():message(), "color components must be within 0 and 1")

----------------------------------------------------------------------------------------------------
-- Map: 키 실패는 target "key", 값 실패는 target "value". 문자열, 숫자가 아닌 키는 tostring 으로 남는다
----------------------------------------------------------------------------------------------------

const stringToNumber = Type.Map(Type.String(), Type.Number())

const mapKeyFailure = fail(stringToNumber:checkType({ [true] = 1 } :: any))
Helper.expectEqual(mapKeyFailure.target, "key")
expectPath(mapKeyFailure, { "true" })

const mapValueFailure = fail(stringToNumber:checkType({ a = "x" } :: any))
Helper.expectEqual(mapValueFailure.target, "value")
expectPath(mapValueFailure, { "a" })

-- 숫자 키는 숫자 그대로 남는다
const numberKeyFailure = fail(Type.Map(Type.Number(), Type.String()):checkType({ [3] = 1 } :: any))
Helper.expectEqual(numberKeyFailure.target, "value")
expectPath(numberKeyFailure, { 3 })

-- 불리언 키의 값 실패: 키는 tostring 으로, target 은 value
const booleanKeyFailure = fail(Type.Map(Type.Boolean(), Type.Number()):checkType({ [true] = "x" } :: any))
Helper.expectEqual(booleanKeyFailure.target, "value")
expectPath(booleanKeyFailure, { "true" })

-- 테이블 키도 값 대신 tostring 결과만 남는다
const tableKey = {}
const tableKeyFailure = fail(Type.Map(Type.Object({}), Type.Number()):checkType({ [tableKey] = "x" } :: any))
expectPath(tableKeyFailure, { tostring(tableKey) })

-- 제약 실패도 같은 규칙이다
const limitedValues = Type.Map(Type.String(), Type.Number({ max = 1 }))
const mapConstraintFailure = fail(limitedValues:check({ a = 5 }))
Helper.expectEqual(mapConstraintFailure.target, "value")
expectPath(mapConstraintFailure, { "a" })
expectPhaseEverywhere(mapConstraintFailure, "constraint")

-- Map 이 아닌 단계에는 target 이 없다
Helper.expectEqual(typeFailure.target, nil)

----------------------------------------------------------------------------------------------------
-- Optional 은 경로에 단계를 더하지 않는다
----------------------------------------------------------------------------------------------------

const optionalField = Type.Object({ a = Type.Optional(Type.Number()) })
const optionalFailure = fail(optionalField:checkType({ a = "x" }))
expectPath(optionalFailure, { "a" })
const optionalNode = optionalFailure.cause :: Type.Failure
Helper.expectEqual(optionalNode.key, nil)
Helper.expectTrue(optionalNode.cause ~= nil, "optional should wrap the inner failure")
Helper.expectEqual(optionalFailure:leaf():message(), "number expected, but got string")

----------------------------------------------------------------------------------------------------
-- Union: 타입 실패는 경로가 멈추고 branches 를 분기 순서대로 든다. 제약 실패는 고른 분기 안으로 이어진다
----------------------------------------------------------------------------------------------------

const union = Type.Union(Type.Pack(Type.Number(), (Type.Object({ x = Type.Number({ max = 1 }) }))))
const unionField = Type.Object({ v = union })

const unionTypeFailure = fail(unionField:checkType({ v = { x = "y" } }))
expectPath(unionTypeFailure, { "v" })
const unionNode = unionTypeFailure.cause :: Type.Failure
const branches = unionNode.branches :: { Type.Failure }
Helper.expectEqual(#branches, 2)
Helper.expectEqual(branches[1]:message(), "number expected, but got table")
-- 분기 안의 경로는 그 분기 실패에서 직접 꺼낸다
expectPath(branches[2], { "x" })
-- Union 타입 실패에는 cause 가 없어서 leaf() 는 Union 노드 자신이다
Helper.expectEqual(unionTypeFailure:leaf(), unionNode)
Helper.expectEqual(unionNode.cause, nil)
expectPhaseEverywhere(unionTypeFailure, "type")

-- 제약 실패: 타입 검사로 이미 두 번째 분기가 정해졌으므로 Union 노드 없이 분기 안으로 경로가 이어진다
const unionConstraintFailure = fail(unionField:check({ v = { x = 5 } }))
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

Helper.expectTrue(Type.isFailure(typeFailure), "a made failure should be a failure")
Helper.expectTrue(Type.isFailure(Type.TypeFailure("x")), "constructed failure should be a failure")
Helper.expectTrue(not Type.isFailure({ phase = "type" }), "a plain table is not a failure")
Helper.expectTrue(not Type.isFailure(users:check(1)), "the check result is a function, not a failure")
Helper.expectTrue(not Type.isFailure(nil), "nil is not a failure")
Helper.expectTrue(not Type.isFailure(Type.Number()), "a schema is not a failure")

----------------------------------------------------------------------------------------------------
-- 공개 생성자
----------------------------------------------------------------------------------------------------

const leaf = Type.ConstraintFailure("leaf")
Helper.expectEqual(leaf.phase, "constraint")
Helper.expectEqual(leaf.key, nil)
Helper.expectEqual(leaf:message(), "leaf")
expectPath(leaf, {})
-- 잎의 key 는 그 실패가 말하는 멤버다
const keyedLeaf = Type.TypeFailure("missing", "name")
Helper.expectEqual(keyedLeaf.phase, "type")
expectPath(keyedLeaf, { "name" })

-- WrapFailure: phase 는 cause 의 것을 물려받고, key 가 nil 이면 경로에 남지 않는다
const wrapped = Type.WrapFailure("outer", Type.WrapFailure(nil, leaf, "middle."), "outer.")
Helper.expectEqual(wrapped.phase, "constraint")
Helper.expectEqual((wrapped.cause :: Type.Failure).phase, "constraint")
expectPath(wrapped, { "outer" })
Helper.expectEqual(wrapped:message(), "outer.\n  middle.\n    leaf")
Helper.expectEqual(wrapped:leaf(), leaf)
Helper.expectEqual(Type.WrapFailure(1, leaf, "map.", "key").target, "key")

-- 잘못된 인자는 만드는 자리에서 거부한다. 문자열을 돌려주는 describe 함수도 받지 않는다
Helper.expectError(function()
    Type.TypeFailure(1 :: any)
end, "failure message must be a string, but got number")
Helper.expectError(function()
    Type.ConstraintFailure((function()
        return "x"
    end) :: any)
end, "failure message must be a string, but got function")
Helper.expectError(function()
    Type.TypeFailure("x", true :: any)
end, "failure key must be a string, a number or nil, but got boolean")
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
    Type.WrapFailure(true :: any, leaf, "a.")
end, "failure key must be a string, a number or nil, but got boolean")
Helper.expectError(function()
    Type.WrapFailure("a", leaf, "a.", "index" :: any)
end, 'failure target must be "key", "value" or nil, but got index')
Helper.expectError(function()
    Type.WrapFailure("a", leaf, nil :: any)
end, "failure message must be a string, but got nil")

----------------------------------------------------------------------------------------------------
-- 사용자 정의 종류: 잎 실패를 만들거나 안쪽 실패를 감싼다
----------------------------------------------------------------------------------------------------

const EvenKind = Type.Kind("FailureEven", {
    checkType = function(_self, value)
        if typeof(value) ~= "number" then
            return function()
                return Type.TypeFailure(`even number expected, but got {typeof(value)}`)
            end
        end
        return nil
    end,
    checkConstraints = function(_self, value)
        if value % 2 ~= 0 then
            return function()
                return Type.ConstraintFailure("number must be even")
            end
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
const evenTypeFailure = fail(evenField:check({ n = "x" }))
expectPath(evenTypeFailure, { "n" })
expectPhaseEverywhere(evenTypeFailure, "type")
Helper.expectEqual(
    evenTypeFailure:message(),
    "object property 'n' type check failed.\n  even number expected, but got string"
)
const evenConstraintFailure = fail(evenField:check({ n = 3 }))
expectPhaseEverywhere(evenConstraintFailure, "constraint")
Helper.expectEqual(evenConstraintFailure:leaf():message(), "number must be even")

-- 안쪽 스키마의 실패를 WrapFailure 로 감싸 경로에 자기 단계를 더하는 컨테이너. 안쪽 함수는 자기 함수 안에서 부른다
const BoxKind = Type.Kind("FailureBox", {
    checkType = function(self, value)
        if typeof(value) ~= "table" then
            return function()
                return Type.TypeFailure(`box expected, but got {typeof(value)}`)
            end
        end
        const inner = self.inner:checkType(value.content)
        if inner then
            return function()
                return Type.WrapFailure("content", inner(), "box content type check failed.")
            end
        end
        return nil
    end,
    checkConstraints = function(self, value)
        const inner = self.inner:checkConstraints(value.content)
        if inner then
            return function()
                return Type.WrapFailure("content", inner(), "box content constraint check failed.")
            end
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
const boxTypeFailure = fail(boxed:check({ box = { content = "x" } }))
expectPath(boxTypeFailure, { "box", "content" })
expectPhaseEverywhere(boxTypeFailure, "type")
Helper.expectEqual(
    boxTypeFailure:message(),
    "object property 'box' type check failed.\n  box content type check failed.\n    number expected, but got string"
)
const boxConstraintFailure = fail(boxed:check({ box = { content = 5 } }))
expectPath(boxConstraintFailure, { "box", "content" })
expectPhaseEverywhere(boxConstraintFailure, "constraint")

-- 실패 객체를 함수로 감싸지 않고 바로 돌려주는 사용자 종류는 그 자리에서 거부된다 (test/kind.luau 의 BrokenReturn 도 참고)
const EagerKind = Type.Kind("FailureEager", {
    checkType = function(_self, _value)
        return Type.TypeFailure("eager") :: any
    end,
    luau = function()
        return "number"
    end,
    format = function()
        return "TFailureEager"
    end,
})
Helper.expectError(function()
    Type.Object({ a = Type.New<<Type.Schema<number>>>(EagerKind, nil, {}) }):check({ a = 1 })
end, "kind 'FailureEager' method 'checkType' must return nil or a failure function, but got table")

-- 사용자 종류는 메서드에 맞는 phase 의 실패를 만들어야 한다. 어기면 check() 의 phase 가 실제로 실패한 단계와 달라진다.
-- 확인은 함수를 부를 때 한다 (검사 자체는 함수만 돌려주고 끝난다)
const SwappedKind = Type.Kind("FailureSwapped", {
    checkType = function(_self, value)
        if value == "type" then
            return function()
                return Type.ConstraintFailure("wrong phase")
            end
        end
        return nil
    end,
    checkConstraints = function(_self, value)
        if value == "constraint" then
            return function()
                return Type.TypeFailure("wrong phase")
            end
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
const swappedType = swapped:check("type") :: Type.LazyFailure
Helper.expectError(function()
    swappedType()
end, "kind 'FailureSwapped' method 'checkType' must return a type failure, but got a constraint failure")
const swappedConstraint = swapped:check("constraint") :: Type.LazyFailure
Helper.expectError(function()
    swappedConstraint()
end, "kind 'FailureSwapped' method 'checkConstraints' must return a constraint failure, but got a type failure")

-- 메시지는 검사한 시점의 값을 말한다: 실패를 받은 뒤 배열을 고쳐도 빈 자리가 바뀌지 않는다
const holed = { 1, nil, 3 } :: { any }
const holeLazy = Type.Array(Type.Number()):check(holed) :: Type.LazyFailure
holed[2] = 2
Helper.expectEqual(holeLazy():message(), "array must not have holes, but index 2 is missing")

-- 테이블 키의 표시(tostring)도 검사한 시점의 것이다: __tostring 이 나중에 다른 이름을 돌려줘도 경로와 메시지는 그대로다
const namedKey = setmetatable({ name = "before" }, {
    __tostring = function(self)
        return self.name
    end,
})
const keyedMapLazy = Type.Map(Type.String(), Type.Number()):check({ [namedKey] = 1 } :: any) :: Type.LazyFailure
const keyedObjectLazy = Type.Object({}):check({ [namedKey] = 1 } :: any) :: Type.LazyFailure
namedKey.name = "after"
expectPath(keyedMapLazy(), { "before" })
Helper.expectEqual(keyedMapLazy():leaf():message(), "string expected, but got table")
Helper.expectEqual(
    keyedMapLazy():message(),
    "map key before (table) type check failed.\n  string expected, but got table"
)
Helper.expectEqual(keyedObjectLazy():message(), "object keys must be strings, but got key before (table)")

return true
