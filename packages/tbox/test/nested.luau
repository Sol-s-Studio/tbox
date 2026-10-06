--!strict

-- 컨테이너 타입(Object/Merge/Array/Map/Union/Optional)을 여러 단계로 섞었을 때의 동작을 확인한다.
-- test/schema/* 는 각 타입을 1~2단계만 조합하므로, 여기서는 특히 다음을 본다.
--   * luauBuild/format 결과가 깊이와 관계없이 올바른 괄호 구조를 가지고, 실제로 파싱되는지
--   * 에러 메시지의 들여쓰기(Util.indent)가 단계마다 정확히 한 번씩 누적되는지
--   * nil 허용 여부(canBeNil)와 union 분기 선택이 중첩을 거쳐도 그대로 전달되는지

const Helper = require("./helper")
const Type = require("../src")

-- luauBuild 결과를 정확히 비교하고, 파싱되는지도 함께 확인한다
const function expectBuild(schema: any, expected: string)
    const built = Type:luauBuild(schema)
    if built ~= expected then
        error(`expected:\n  {expected}\nbut got:\n  {built}`, 2)
    end
    Helper.expectParsableType(built)
end

----------------------------------------------------------------------------------------------------
-- luauBuild / format
----------------------------------------------------------------------------------------------------

expectBuild(Type.Array(Type.Array(Type.Array(Type.Number()))), "{{{number}}}")
Helper.expectEqual(Type:format(Type.Array(Type.Array(Type.Number()))), "TArray<TArray<TNumber>>")

-- 모든 union 멤버와 optional 내부는 괄호로 감싸므로, 중첩돼도 우선순위가 섞이지 않는다
const unionOfUnions = Type.Union(
    Type.Tuple(
        Type.Union(Type.Tuple(Type.Number(), Type.String())),
        Type.Optional(Type.Union(Type.Tuple(Type.Boolean(), Type.Nil())))
    )
)
expectBuild(unionOfUnions, "((number) | (string)) | (((boolean) | (nil))?)")
Helper.expectEqual(Type:format(unionOfUnions), "TUnion<TUnion<TNumber, TString>, TOptional<TUnion<TBoolean, TNil>>>")

expectBuild(Type.Optional(Type.Optional(Type.Array(Type.Number()))), "(({number})?)?")

const mapOfObjects = Type.Map(
    Type.String(),
    Type.Object({
        list = Type.Optional(Type.Array(Type.Number())),
        nested = Type.Merge(Type.Tuple(Type.Object({ a = Type.Number() }), Type.Object({ b = Type.String() }))),
    })
)
expectBuild(mapOfObjects, "{ [string]: { list: ({number})?, nested: { a: number, b: string } } }")
Helper.expectEqual(
    Type:format(mapOfObjects),
    "TMap<TString, TObject<{ list: TOptional<TArray<TNumber>>, nested: TMerge<TObject<{ a: TNumber }>, TObject<{ b: TString }>> }>>"
)

-- 식별자가 아닌 키와 이스케이프가 필요한 문자열 싱글톤이 깊은 곳에 있어도 올바르게 이스케이프된다
expectBuild(
    Type.Array(Type.Object({
        -- 싱글톤 타입으로 적을 수 없는 문자열이라 정적 검사를 우회한다
        ["with space"] = (Type.Singleton :: any)('say "hi"\0'),
        ["end"] = Type.Optional(Type.Array(Type.Map(Type.String(), Type.Boolean()))),
    })),
    '{{ ["end"]: ({{ [string]: boolean }})?, ["with space"]: "say \\"hi\\"\\000" }}'
)

-- 빈 Object 도 유효한 타입이다
expectBuild(Type.Array(Type.Object({})), "{{  }}")

----------------------------------------------------------------------------------------------------
-- 에러 메시지 들여쓰기 누적
----------------------------------------------------------------------------------------------------

-- 컨테이너마다 한 단계씩 들여쓰고, union 은 분기 메시지 전체를 한 단계 들여쓴다
const listOfUnion = Type.Object({
    list = Type.Array(Type.Union(Type.Tuple(Type.Number(), Type.Object({ x = Type.String() })))),
})
Helper.expectFail(
    Type:runtimeTypeCheck(listOfUnion, { list = { 1, { x = 5 } } }),
    table.concat({
        "object property 'list' type check failed.",
        "  array element type check failed at index 2.",
        "    union value check failed. value did not match any of the union members.",
        "      branch 1: number expected, but got table",
        "      branch 2: object property 'x' type check failed.",
        "        string expected, but got number",
    }, "\n")
)
Helper.expectOk(Type:runtimeTypeCheck(listOfUnion, { list = { 1, { x = "a" } } }))

-- union 안의 union: 안쪽 분기 목록이 바깥 분기 줄보다 한 단계 더 들여써진다
Helper.expectFail(
    Type:runtimeTypeCheck(unionOfUnions, {}),
    table.concat({
        "union value check failed. value did not match any of the union members.",
        "  branch 1: union value check failed. value did not match any of the union members.",
        "    branch 1: number expected, but got table",
        "    branch 2: string expected, but got table",
        "  branch 2: optional value is not nil, but its inner type check failed.",
        "    union value check failed. value did not match any of the union members.",
        "      branch 1: boolean expected, but got table",
        "      branch 2: nil expected, but got table",
    }, "\n")
)

-- 제약 검사도 같은 방식으로 누적된다
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Map(Type.String(), Type.Array(Type.Number({ max = 10 }))), { k = { 1, 50 } }),
    table.concat({
        "map value constraint check failed at index k.",
        "  array element constraint check failed at index 2.",
        "    number too big. maximum allowed value is 10",
    }, "\n")
)

-- 깊이를 늘려도 각 줄의 들여쓰기가 정확히 깊이 * 2 칸이다
const depth = 12
local deep: any = Type.Number()
for _ = 1, depth do
    deep = Type.Array(deep)
end
local deepValue: any = "leaf"
for _ = 1, depth do
    deepValue = { deepValue }
end
const deepCheck = Type:runtimeTypeCheck(deep, deepValue)
Helper.expectTrue(deepCheck ~= nil, "deeply nested wrong value should fail")
const lines = string.split((deepCheck :: () -> string)(), "\n")
Helper.expectEqual(#lines, depth + 1)
for index, line in lines do
    const indent = string.rep("  ", index - 1)
    const expected = if index <= depth
        then `{indent}array element type check failed at index 1.`
        else `{indent}number expected, but got string`
    Helper.expectEqual(line, expected)
end
Helper.expectEqual(Type:luauBuild(deep), `{string.rep("{", depth)}number{string.rep("}", depth)}`)

-- 태그 필드로 구분되는 Union 을 깊게 중첩해도 비용이 깊이에 비례해야 한다. Object 는 판별용 단순 필드(kind)를
-- 하위 트리보다 먼저 보므로 맞지 않는 분기는 바로 탈락한다 (예전에는 깊이 12 에서 타입 검사가 24,571 번 호출됐다).
local tagged: any = Type.Object({ kind = Type.Singleton("leaf" :: "leaf") })
for _ = 1, 12 do
    tagged = Type.Union(
        Type.Tuple(
            Type.Object({ kind = Type.Singleton("a" :: "a"), next = tagged }),
            (Type.Object({ kind = Type.Singleton("b" :: "b"), next = tagged }))
        )
    )
end
local taggedValue: any = { kind = "leaf" }
for _ = 1, 12 do
    taggedValue = { kind = "b", next = taggedValue }
end
-- 컨테이너는 기본 네임스페이스의 runtimeTypeCheck 를 거쳐 재귀하므로, 그 필드를 잠시 감싸 호출 횟수를 센다.
-- (괄호로 시작하는 문장은 stylua 가 앞 세미콜론을 지워 앞줄과 붙여버리므로 any 별칭으로 접근한다)
const namespace: any = Type
const originalTypeCheck = namespace.runtimeTypeCheck
local typeCheckCalls = 0
namespace.runtimeTypeCheck = function(self, schema, value)
    typeCheckCalls += 1
    return originalTypeCheck(self, schema, value)
end
const taggedResult = Type:runtimeTypeCheck(tagged, taggedValue)
namespace.runtimeTypeCheck = originalTypeCheck
Helper.expectOk(taggedResult)
Helper.expectTrue(
    typeCheckCalls < 200,
    `nested tagged union type check should be linear, but took {typeCheckCalls} calls`
)

----------------------------------------------------------------------------------------------------
-- nil 허용 여부와 union 분기 선택
----------------------------------------------------------------------------------------------------

-- canBeNil 은 Union/Optional 을 거쳐 전달되어, 해당 Object 필드를 필수가 아니게 만든다
const nilableFields = Type.Object({
    viaNil = Type.Union(Type.Tuple(Type.Number(), Type.Nil())),
    viaOptional = Type.Union(Type.Tuple(Type.String(), Type.Optional(Type.Number()))),
    viaAny = Type.Any(),
    required = Type.Union(Type.Tuple(Type.Number(), Type.String())),
})
Helper.expectOk(Type:runtimeTypeCheck(nilableFields, { required = 1 }))
Helper.expectFail(Type:runtimeTypeCheck(nilableFields, {}), "required object property 'required' not exist.")

-- Merge 로 합쳐도 필드의 nil 허용 여부는 유지된다
const merged = Type.Merge(
    Type.Tuple(
        Type.Object({ a = Type.Optional(Type.Number()) }),
        Type.Merge(Type.Tuple(Type.Object({ b = Type.Number() })))
    )
)
Helper.expectOk(Type:runtimeTypeCheck(merged, { b = 1 }))
Helper.expectFail(Type:runtimeTypeCheck(merged, { a = 1 }), "required object property 'b' not exist.")

-- union 은 타입 검사만으로 분기를 고르고, 제약 검사는 고른 분기에만 한다.
-- 첫 분기의 타입 검사가 통과하면, 제약 검사에서 실패하더라도 뒤 분기로 넘어가지 않는다
-- (packages/tbox/CLAUDE.md "타입 검사와 제약 검사를 나눈 이유").
const unionOfArrays = Type.Union(Type.Tuple(Type.Array(Type.Number({ max = 10 })), Type.Array(Type.String())))
Helper.expectOk(Type:runtimeConstraintCheck(unionOfArrays, { "long string" }))
Helper.expectFail(
    Type:runtimeConstraintCheck(unionOfArrays, { 100 }),
    "array element constraint check failed at index 1.\n  number too big. maximum allowed value is 10"
)

-- Object 는 모르는 필드를 타입 검사에서 거부하므로, 필드가 모두 선택적인 Object 둘도 어느 순서로든 한 Union 에
-- 넣을 수 있다. (예전에는 모르는 필드를 제약에서 거부해서, 앞쪽 분기가 항상 선택된 뒤 제약에서 실패했다)
const optionalA = Type.Object({ a = Type.Optional(Type.Number()) })
const optionalB = Type.Object({ b = Type.Optional(Type.String()) })
for _, union in { Type.Union(Type.Tuple(optionalA, optionalB)), Type.Union(Type.Tuple(optionalB, optionalA)) } do
    for _, value in { { a = 1 }, { b = "x" }, {} } do
        Helper.expectOk(Type:runtimeTypeCheck(union, value))
        Helper.expectOk(Type:runtimeConstraintCheck(union, value))
    end
    Helper.expectTrue(
        Type:runtimeTypeCheck(union, { a = 1, b = "x" }) ~= nil,
        "a value with both props matches neither"
    )
end

-- 기반 객체와 그것을 확장한 Merge 를 한 Union 에 넣으면, 확장 필드가 있는 값은 Merge 분기로 간다
const base = Type.Object({ kind = Type.String() })
const extended = Type.Merge(Type.Tuple(base, Type.Object({ extra = Type.Number() })))
const baseOrExtended = Type.Union(Type.Tuple(base, extended))
Helper.expectOk(Type:runtimeTypeCheck(baseOrExtended, { kind = "a", extra = 1 }))
Helper.expectOk(Type:runtimeConstraintCheck(baseOrExtended, { kind = "a", extra = 1 }))
Helper.expectOk(Type:runtimeConstraintCheck(baseOrExtended, { kind = "a" }))

-- 확장된 객체를 상위 타입으로 받으려면 allowUnknownProps 를 켠다. 그러면 Union 에서는 다시 앞쪽이 이긴다
const openBase = Type.Object({ kind = Type.String() }, { allowUnknownProps = true })
const shadowed = Type.Union(Type.Tuple(openBase, extended))
Helper.expectOk(Type:runtimeTypeCheck(shadowed, { kind = "a", extra = 1 }))

return true
