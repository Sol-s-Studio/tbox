--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Number({ min = 0, max = 10 })
Helper.expectOk(Type:runtimeTypeCheck(schema, 5))
Helper.expectFail(Type:runtimeTypeCheck(schema, "5"), "number expected, but got string")

Helper.expectOk(Type:runtimeConstraintCheck(schema, 5))
Helper.expectFail(Type:runtimeConstraintCheck(schema, 11), "number too big. maximum allowed value is 10")
Helper.expectFail(Type:runtimeConstraintCheck(schema, -1), "number too small. minimum allowed value is 0")

-- 스키마 메서드 (docs/api-normalization.md). check 는 타입 → 제약 순서의 전체 검사다
Helper.expectOk(schema:check(5))
Helper.expectFail(schema:check("5"), "number expected, but got string")
Helper.expectFail(schema:check(11), "number too big. maximum allowed value is 10")
Helper.expectOk(schema:checkType(11))
Helper.expectFail(schema:checkConstraints(11), "number too big. maximum allowed value is 10")
Helper.expectTrue(schema:is(5), "5 should be accepted")
Helper.expectTrue(not schema:is(11), "11 should be rejected")
Helper.expectEqual(schema:luau(), "number")
Helper.expectEqual(schema:format(), "TNumber")
Helper.expectEqual(tostring(schema), "TNumber")
Helper.expectTrue(not schema:canBeNil(), "number cannot be nil")
Helper.expectEqual(#schema:children(), 0)
-- tag 와 옵션은 여전히 평범한 데이터 필드다
Helper.expectEqual(rawget(schema :: any, "tag"), "Number")
Helper.expectEqual(schema.max, 10)

const notInf = Type.Number({ notInf = true })
Helper.expectOk(Type:runtimeConstraintCheck(notInf, 1))
Helper.expectFail(Type:runtimeConstraintCheck(notInf, math.huge), "inf is not allowed")

const notNan = Type.Number({ notNan = true })
Helper.expectFail(Type:runtimeConstraintCheck(notNan, 0 / 0), "nan is not allowed")

-- 유한한 수만 받으려면 notNan 과 notInf 를 함께 준다 (예전의 isFinite = true 와 같다. isFinite 는 삭제됨)
const finite = Type.Number({ notNan = true, notInf = true })
Helper.expectOk(Type:runtimeConstraintCheck(finite, 1))
Helper.expectFail(Type:runtimeConstraintCheck(finite, -math.huge), "inf is not allowed")

-- NaN 은 모든 비교가 거짓이라 경계 검사를 빠져나갈 수 있다. 경계를 하나라도 지정하면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(Type:runtimeConstraintCheck(Type.Number({ min = 0, max = 10 }), nan), "nan is not allowed")
Helper.expectFail(Type:runtimeConstraintCheck(Type.Number({ max = 10 }), nan), "nan is not allowed")
Helper.expectFail(Type:runtimeConstraintCheck(Type.Number({ min = 0 }), nan), "nan is not allowed")
-- 경계가 없으면 (notNan 도 없으면) 기존처럼 막지 않는다
Helper.expectOk(Type:runtimeConstraintCheck(Type.Number(), nan))
-- 무한대는 비교가 정상 동작하므로 경계에 그대로 걸린다
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Number({ max = 10 }), math.huge),
    "number too big. maximum allowed value is 10"
)

const multipleOf = Type.Number({ multipleOf = 5 })
Helper.expectOk(Type:runtimeConstraintCheck(multipleOf, 10))
Helper.expectFail(Type:runtimeConstraintCheck(multipleOf, 7), "value must be multiple of 5 with offset 0, but got 7")

const multipleOfOffset = Type.Number({ multipleOf = 5, multipleOfOffset = 2 })
Helper.expectOk(Type:runtimeConstraintCheck(multipleOfOffset, 7))
Helper.expectOk(Type:runtimeConstraintCheck(multipleOfOffset, -3))
Helper.expectFail(
    Type:runtimeConstraintCheck(multipleOfOffset, 10),
    "value must be multiple of 5 with offset 2, but got 10"
)

-- 2진수로 정확히 표현되지 않는 단위도 부동소수 오차 때문에 거부되지 않는다 (0.3 % 0.1 == 0.0999…)
const tenth = Type.Number({ multipleOf = 0.1 })
for _, value in { 0, 0.1, 0.3, 0.7, 1.1, -0.3, 1e6 + 0.3 } do
    Helper.expectOk(Type:runtimeConstraintCheck(tenth, value))
end
Helper.expectFail(Type:runtimeConstraintCheck(tenth, 0.35), "value must be multiple of 0.1 with offset 0, but got 0.35")
Helper.expectFail(Type:runtimeConstraintCheck(tenth, 0 / 0), "value must be multiple of 0.1 with offset 0, but got nan")
Helper.expectFail(
    Type:runtimeConstraintCheck(tenth, math.huge),
    "value must be multiple of 0.1 with offset 0, but got inf"
)

-- 큰 수에서도 허용 오차가 정수 간격을 넘지 않는다 (5조 5 는 10 의 배수가 아니다. 예전 공식은 몫이 5천억을 넘으면 통과시켰다)
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Number({ multipleOf = 10 }), 5000000000005),
    "value must be multiple of 10 with offset 0, but got 5000000000005"
)
Helper.expectOk(Type:runtimeConstraintCheck(Type.Number({ multipleOf = 10 }), 5000000000010))
-- 정수끼리는 정확한 나머지로 판단하므로 2^53 에 가까운 큰 홀수도 2 의 배수로 통과하지 않는다
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Number({ multipleOf = 2 }), 500000000000001),
    "value must be multiple of 2 with offset 0, but got 500000000000001"
)
Helper.expectOk(Type:runtimeConstraintCheck(Type.Number({ multipleOf = 2 }), 2 ^ 52))

-- offset 이 [0, multipleOf) 밖이어도 같은 수열을 뜻한다 (5, 8, 2, -1 ... 은 모두 3 간격, 나머지 2)
const wideOffset = Type.Number({ multipleOf = 3, multipleOfOffset = 5 })
Helper.expectOk(Type:runtimeConstraintCheck(wideOffset, 5))
Helper.expectOk(Type:runtimeConstraintCheck(wideOffset, 2))
Helper.expectFail(Type:runtimeConstraintCheck(wideOffset, 6), "value must be multiple of 3 with offset 5, but got 6")
Helper.expectOk(Type:runtimeConstraintCheck(Type.Number({ multipleOf = 3, multipleOfOffset = -1 }), 2))

-- encoding 은 직렬화 폭이므로 그 폭에 담기지 않는 값은 거부한다 (직렬화에서 조용히 잘리지 않도록)
const u8 = Type.Number({ encoding = "u8" })
Helper.expectOk(Type:runtimeConstraintCheck(u8, 0))
Helper.expectOk(Type:runtimeConstraintCheck(u8, 255))
Helper.expectFail(
    Type:runtimeConstraintCheck(u8, 300),
    "number does not fit u8. expected an integer between 0 and 255, but got 300"
)
Helper.expectFail(
    Type:runtimeConstraintCheck(u8, -1),
    "number does not fit u8. expected an integer between 0 and 255, but got -1"
)
Helper.expectFail(
    Type:runtimeConstraintCheck(u8, 1.5),
    "number does not fit u8. expected an integer between 0 and 255, but got 1.5"
)
Helper.expectFail(
    Type:runtimeConstraintCheck(u8, 0 / 0),
    "number does not fit u8. expected an integer between 0 and 255, but got nan"
)
Helper.expectOk(Type:runtimeConstraintCheck(Type.Number({ encoding = "i32le" }), -2147483648))
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Number({ encoding = "i32le" }), 2 ^ 40),
    "number does not fit i32le. expected an integer between -2147483648 and 2147483647, but got 1099511627776"
)
const f32 = Type.Number({ encoding = "f32le" })
Helper.expectOk(Type:runtimeConstraintCheck(f32, 1.5))
Helper.expectOk(Type:runtimeConstraintCheck(f32, math.huge))
Helper.expectOk(Type:runtimeConstraintCheck(f32, 0 / 0))
Helper.expectFail(
    Type:runtimeConstraintCheck(f32, 1e39),
    "number does not fit f32le. maximum allowed magnitude is 3.4028234663852886e+38, but got 1e+39"
)
Helper.expectOk(Type:runtimeConstraintCheck(Type.Number({ encoding = "f64le" }), 1e300))

-- 표현할 수 없는 multipleOf 는 만드는 시점에 거부한다
Helper.expectError(function()
    Type.Number({ multipleOf = 0 })
end, "multipleOf must be a positive finite number, but got 0")
Helper.expectError(function()
    Type.Number({ multipleOf = -2 })
end, "multipleOf must be a positive finite number, but got -2")
Helper.expectError(function()
    Type.Number({ multipleOf = math.huge })
end, "multipleOf must be a positive finite number, but got inf")
Helper.expectError(function()
    Type.Number({ multipleOfOffset = 1 })
end, "multipleOfOffset requires multipleOf")
Helper.expectError(function()
    Type.Number({ multipleOf = 5, multipleOfOffset = 0 / 0 })
end, "multipleOfOffset must be a finite number, but got nan")

Helper.expectEqual(Type:luauBuild(Type.Number()), "number")
Helper.expectEqual(Type:format(Type.Number()), "TNumber")

-- 모순되거나 표현할 수 없는 옵션은 만드는 시점에 거부한다 (리뷰 A1-05)
Helper.expectError(function()
    Type.Number({ min = 10, max = 0 })
end, "min must not be greater than max, but got min = 10 and max = 0")

-- NaN 경계는 그 경계를 무의미하게 만든다 (max = nan 이면 모든 값이 통과했다)
Helper.expectError(function()
    Type.Number({ max = 0 / 0 })
end, "max must not be nan")

return true
