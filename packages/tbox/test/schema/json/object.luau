--!strict

const Type = require("../../../src")
const Helper = require("../../helper")

const box = Type.Object({
    hello = Type.String(),
    world = Type.Number(),
    ["1aaa"] = Type.Number(),
})

Helper.expectFail(Type:runtimeTypeCheck(box, { hello = "", world = 1 }), "required object property '1aaa' is missing")
Helper.expectFail(
    Type:runtimeTypeCheck(box, { hello = "", world = "", ["1aaa"] = 2 }),
    "object property 'world' type check failed.\n  number expected, but got string"
)
-- 여러 필드가 틀리면 프로퍼티 이름순(단순한 스키마 먼저)으로 첫 번째를 보고한다 (입력의 해시 순서와 무관)
Helper.expectFail(Type:runtimeTypeCheck(box, { hello = 1, world = "" }), "required object property '1aaa' is missing")
Helper.expectFail(
    Type:runtimeTypeCheck(box, { hello = 1, world = "", ["1aaa"] = 2 }),
    "object property 'hello' type check failed.\n  string expected, but got number"
)
Helper.expectOk(Type:runtimeTypeCheck(box, { hello = "", world = 1, ["1aaa"] = 2 }))
Helper.expectFail(Type:runtimeTypeCheck(box, 123), `table expected for {Type:format(box)}, but got number`)
Helper.expectFail(Type:runtimeTypeCheck(box, { [1] = "x" }), "object keys must be strings, but got key 1 (number)")

-- 모르는 프로퍼티는 타입 검사에서 거부한다. 필드가 더 많은 객체를 이 타입으로 볼지(공변성)는 타입의 문제이기
-- 때문이다 (Union 이 타입 검사로만 분기를 고르므로, 제약에서 거르면 뒤쪽의 맞는 분기에 닿지 못한다)
const withExtra = { hello = "", world = 1, ["1aaa"] = 2, extra = true }
Helper.expectFail(Type:runtimeTypeCheck(box, withExtra), "object property 'extra' is not allowed")

-- allowUnknownProps 를 켜면 확장된 객체도 이 타입으로 받는다 (모르는 필드는 제약 검사 대상도 아니다)
const permissive = Type.Object({ hello = Type.String() }, { allowUnknownProps = true })
Helper.expectOk(Type:runtimeTypeCheck(permissive, { hello = "", extra = true }))
Helper.expectOk(Type:runtimeConstraintCheck(permissive, { hello = "", extra = true }))

-- 메타테이블은 무시하고 실제 필드만 검사한다. __iter 가 그럴듯한 내용을 보고해도 실제 필드의 타입이 틀리면 거부하고,
-- __index 로만 보이는 필드는 없는 것으로 본다
const sideEffects = { count = 0 }
const liar = setmetatable({ hello = 123, world = 1, ["1aaa"] = 2 }, {
    __iter = function(_self)
        sideEffects.count += 1
        return next, { hello = "", world = 1, ["1aaa"] = 2 }
    end,
})
Helper.expectFail(
    Type:runtimeTypeCheck(box, liar),
    "object property 'hello' type check failed.\n  string expected, but got number"
)
const ghost = setmetatable({ world = 1, ["1aaa"] = 2 }, { __index = { hello = "" } })
Helper.expectFail(Type:runtimeTypeCheck(box, ghost), "required object property 'hello' is missing")
Helper.expectEqual(sideEffects.count, 0)

-- optional 프로퍼티는 없어도 required 위반이 아니다
const withOptional = Type.Object({ hello = Type.String(), maybe = Type.Optional(Type.Number()) })
Helper.expectOk(Type:runtimeTypeCheck(withOptional, { hello = "" }))

-- 알고 있는 프로퍼티의 제약 위반은 제약 검사에서 걸러진다
const constraintCheckedBox = Type.Object({ hello = Type.String({ maxLength = 3 }) })
Helper.expectFail(
    Type:runtimeConstraintCheck(constraintCheckedBox, { hello = "toolong" }),
    "object property 'hello' constraint check failed.\n  string too long. maximum allowed length is 3 bytes"
)

-- 정적 luau 타입으로도 추출된다
const function useBox(_body: Type.Static<typeof(box)>) end
useBox({
    ["1aaa"] = 1,
    hello = "",
    world = 1,
})

-- 필드는 키를 정렬한 순서로 출력된다 (props 는 해시 테이블이라 순회 순서가 환경마다 달라질 수 있다)
Helper.expectEqual(Type:luauBuild(box), `\{ ["1aaa"]: number, hello: string, world: number }`)
Helper.expectEqual(Type:format(box), `TObject<\{ ["1aaa"]: TNumber, hello: TString, world: TNumber }>`)

-- 정적 타입으로는 막히지만 any 로 숫자 키가 섞여 들어와도, 정렬 중에 문자열과 숫자를 비교하다 터지지 않는다.
-- format 은 타입 검사 실패 메시지 안에서도 불리므로 여기서 에러가 나면 검사 결과 자체를 읽을 수 없게 된다
const mixedKeys = Type.Object({ [1] = Type.Number(), a = Type.String() } :: any)
Helper.expectEqual(Type:format(mixedKeys), `TObject<\{ ["1"]: TNumber, a: TString }>`)
Helper.expectFail(
    Type:runtimeTypeCheck(mixedKeys, 5),
    `table expected for TObject<\{ ["1"]: TNumber, a: TString }>, but got number`
)

-- NUL 이 들어간 프로퍼티 이름은 Luau 테이블 타입으로 표현할 수 없으므로 luauBuild 가 에러를 낸다.
-- (format 은 사람이 읽는 용도라 파싱될 필요가 없으므로 이스케이프해서 그대로 보여준다)
const nulKey = Type.Object({ ["a\0b"] = Type.Number() })
Helper.expectError(function()
    Type:luauBuild(nulKey)
end, "object property name 'a\\000b' contains a NUL character and cannot be expressed as a luau type")
Helper.expectError(function()
    Type:luauBuild(Type.Array(nulKey))
end, "object property name 'a\\000b' contains a NUL character and cannot be expressed as a luau type")
Helper.expectEqual(Type:format(nulKey), `TObject<\{ ["a\\000b"]: TNumber }>`)

-- 키가 많아도 해시 순서가 아니라 정렬된 순서로 나온다
const manyKeys = {}
for _, key in { "zeta", "alpha", "mid", "b", "a", "Z", "_", "a1", "a_" } do
    manyKeys[key] = Type.Number()
end
Helper.expectEqual(
    Type:luauBuild(Type.Object(manyKeys)),
    "{ Z: number, _: number, a: number, a1: number, a_: number, alpha: number, b: number, mid: number, zeta: number }"
)

-- 빈 Object 는 공백 없이 {} 로 표시한다
Helper.expectEqual(Type:luauBuild(Type.Object({})), "{}")
Helper.expectEqual(Type:format(Type.Object({})), "TObject<{}>")

-- 스키마가 아닌 필드 값은 만드는 시점에 거부한다 (Type.Tuple 은 Union/Merge 의 인자 묶음이지 스키마가 아니다)
Helper.expectError(function()
    Type.Object({ pos = Type.Tuple(Type.Number(), Type.Number()) :: any })
end, 'object property "pos" is not a schema')
Helper.expectError(function()
    Type.Object({ count = 1 } :: any)
end, 'object property "count" is not a schema')

return true
