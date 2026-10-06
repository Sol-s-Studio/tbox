--!strict

const Type = require("../../../src")
const Helper = require("../../helper")

const schema = Type.Array(Type.Boolean({ title = "metadata for document and type generation" }), { maxItems = 3 })

Helper.expectFail(Type:runtimeTypeCheck(schema, 123), "table expected for TArray<TBoolean>, but got number")
Helper.expectFail(
    Type:runtimeTypeCheck(schema, { true, false, 1 }),
    "array element type check failed at index 3.\n  boolean expected, but got number"
)
Helper.expectFail(
    Type:runtimeTypeCheck(schema, { [1] = true, x = false }),
    'array keys must be positive integers, but got key "x"'
)
-- 숫자 키라도 1 이상의 정수가 아니면 배열이 아니다
Helper.expectFail(
    Type:runtimeTypeCheck(schema, { [0] = true }),
    "array keys must be positive integers, but got key 0 (number)"
)
Helper.expectFail(
    Type:runtimeTypeCheck(schema, { [-1] = true }),
    "array keys must be positive integers, but got key -1 (number)"
)
Helper.expectFail(
    Type:runtimeTypeCheck(schema, { [1.5] = true }),
    "array keys must be positive integers, but got key 1.5 (number)"
)
Helper.expectFail(
    Type:runtimeTypeCheck(schema, { [math.huge] = true }),
    "array keys must be positive integers, but got key inf (number)"
)
-- 구멍이 있으면 거부한다. # 는 구멍이 있으면 아무 경계나 돌려줄 수 있어 길이 제약을 우회할 수 있었다
Helper.expectFail(Type:runtimeTypeCheck(schema, { [2] = true }), "array must not have holes, but index 1 is missing")
const holed = { true, false }
holed[4] = true
Helper.expectFail(Type:runtimeTypeCheck(schema, holed), "array must not have holes, but index 3 is missing")
Helper.expectOk(Type:runtimeTypeCheck(schema, {}))
Helper.expectOk(Type:runtimeTypeCheck(schema, { true, false, true }))

Helper.expectFail(
    Type:runtimeConstraintCheck(schema, { true, false, true, true }),
    "array too long. maximum allowed length is 3"
)

const fixed = Type.Array(Type.Number(), { fixedLength = 2 })
Helper.expectOk(Type:runtimeConstraintCheck(fixed, { 1, 2 }))
Helper.expectFail(Type:runtimeConstraintCheck(fixed, { 1, 2, 3 }), "array length must be exactly 2, but got 3")

const minItems = Type.Array(Type.Number(), { minItems = 2 })
Helper.expectFail(Type:runtimeConstraintCheck(minItems, { 1 }), "array too short. minimum allowed length is 2")

-- 원소 스키마가 nil 을 허용하면 nil 원소가 곧 구멍이므로 만드는 시점에 거부한다
Helper.expectError(function()
    Type.Array(Type.Optional(Type.Number()))
end, "array element schema must not accept nil, because arrays cannot have holes. got TOptional<TNumber>")
Helper.expectError(function()
    Type.Array(Type.Any())
end, "array element schema must not accept nil, because arrays cannot have holes. got TAny")

-- 메타테이블의 __len/__iter 는 무시한다. 실제 원소 수로 길이 제약을 검사한다
const lengthLiar = setmetatable({ true, true, true, true }, {
    __len = function()
        return 1
    end,
    __iter = function()
        return next, { true }
    end,
})
Helper.expectOk(Type:runtimeTypeCheck(schema, lengthLiar))
Helper.expectFail(Type:runtimeConstraintCheck(schema, lengthLiar), "array too long. maximum allowed length is 3")

const constrained = Type.Array(Type.Number({ max = 10 }))
Helper.expectFail(
    Type:runtimeConstraintCheck(constrained, { 1, 20 }),
    "array element constraint check failed at index 2.\n  number too big. maximum allowed value is 10"
)

Helper.expectEqual(Type:luauBuild(schema), "{boolean}")
Helper.expectEqual(Type:format(schema), "TArray<TBoolean>")

-- 모순되거나 표현할 수 없는 옵션은 만드는 시점에 거부한다 (리뷰 A1-05)
Helper.expectError(function()
    Type.Array(Type.Number(), { maxItems = -1 })
end, "maxItems must be a non-negative integer, but got -1")
Helper.expectError(function()
    Type.Array(Type.Number(), { minItems = 3, maxItems = 1 })
end, "minItems must not be greater than maxItems, but got minItems = 3 and maxItems = 1")
Helper.expectError(function()
    Type.Array(Type.Number(), { fixedLength = 2, minItems = 3 })
end, "minItems must not be greater than fixedLength, but got minItems = 3 and fixedLength = 2")
Helper.expectError(function()
    Type.Array(Type.Number(), { fixedLength = 5, maxItems = 3 })
end, "fixedLength must not be greater than maxItems, but got fixedLength = 5 and maxItems = 3")

-- 스키마가 아닌 원소는 만드는 시점에 거부한다 (agy regress3 API-02)
Helper.expectError(function()
    Type.Array(123 :: any)
end, "array element is not a schema")

return true
