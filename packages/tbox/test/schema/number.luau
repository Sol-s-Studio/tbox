--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Number({ min = 0, max = 10 })
Helper.expectOk(schema:checkType(5))
Helper.expectFail(schema:checkType("5"), "number expected, but got string")

Helper.expectOk(schema:checkConstraints(5))
Helper.expectFail(schema:checkConstraints(11), "number too big. maximum allowed value is 10")
Helper.expectFail(schema:checkConstraints(-1), "number too small. minimum allowed value is 0")

-- 스키마 메서드 (docs/api-normalization.md). check 는 타입 -> 제약 순서의 전체 검사다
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
Helper.expectTrue(not schema:isNilable(), "number cannot be nil")
Helper.expectEqual(#schema:children(), 0)
-- tag 와 옵션은 여전히 평범한 데이터 필드다
Helper.expectEqual(rawget(schema :: any, "tag"), "Number")
Helper.expectEqual(schema.max, 10)

const notInf = Type.Number({ notInf = true })
Helper.expectOk(notInf:checkConstraints(1))
Helper.expectFail(notInf:checkConstraints(math.huge), "inf is not allowed")

const notNan = Type.Number({ notNan = true })
Helper.expectFail(notNan:checkConstraints(0 / 0), "nan is not allowed")

-- 유한한 수만 받으려면 notNan 과 notInf 를 함께 준다 (isFinite 옵션은 없다. 두 옵션을 함께 주는 것이 그 뜻이다)
const finite = Type.Number({ notNan = true, notInf = true })
Helper.expectOk(finite:checkConstraints(1))
Helper.expectFail(finite:checkConstraints(-math.huge), "inf is not allowed")

-- NaN 은 모든 비교가 거짓이라 경계 검사를 빠져나갈 수 있다. 경계를 하나라도 지정하면 notNan 없이도 거부한다
const nan = 0 / 0
Helper.expectFail(Type.Number({ min = 0, max = 10 }):checkConstraints(nan), "nan is not allowed")
Helper.expectFail(Type.Number({ max = 10 }):checkConstraints(nan), "nan is not allowed")
Helper.expectFail(Type.Number({ min = 0 }):checkConstraints(nan), "nan is not allowed")
-- 경계가 없으면 (notNan 도 없으면) 기존처럼 막지 않는다
Helper.expectOk(Type.Number():checkConstraints(nan))
-- 무한대는 비교가 정상 동작하므로 경계에 그대로 걸린다
Helper.expectFail(Type.Number({ max = 10 }):checkConstraints(math.huge), "number too big. maximum allowed value is 10")

const multipleOf = Type.Number({ multipleOf = 5 })
Helper.expectOk(multipleOf:checkConstraints(10))
Helper.expectFail(multipleOf:checkConstraints(7), "value must be multiple of 5 with offset 0, but got 7")

const multipleOfOffset = Type.Number({ multipleOf = 5, multipleOfOffset = 2 })
Helper.expectOk(multipleOfOffset:checkConstraints(7))
Helper.expectOk(multipleOfOffset:checkConstraints(-3))
Helper.expectFail(multipleOfOffset:checkConstraints(10), "value must be multiple of 5 with offset 2, but got 10")

-- 2진수로 정확히 표현되지 않는 단위도 부동소수 오차 때문에 거부되지 않는다 (0.3 % 0.1 == 0.0999...)
const tenth = Type.Number({ multipleOf = 0.1 })
for _, value in { 0, 0.1, 0.3, 0.7, 1.1, -0.3, 1e6 + 0.3 } do
    Helper.expectOk(tenth:checkConstraints(value))
end
Helper.expectFail(tenth:checkConstraints(0.35), "value must be multiple of 0.1 with offset 0, but got 0.35")
Helper.expectFail(tenth:checkConstraints(0 / 0), "value must be multiple of 0.1 with offset 0, but got nan")
Helper.expectFail(tenth:checkConstraints(math.huge), "value must be multiple of 0.1 with offset 0, but got inf")

-- 큰 수에서도 허용 오차가 정수 간격을 넘지 않는다 (5조 5 는 10 의 배수가 아니다. 허용 오차로 판단하면 몫이 5천억을 넘을 때 통과한다)
Helper.expectFail(
    Type.Number({ multipleOf = 10 }):checkConstraints(5000000000005),
    "value must be multiple of 10 with offset 0, but got 5000000000005"
)
Helper.expectOk(Type.Number({ multipleOf = 10 }):checkConstraints(5000000000010))
-- 정수끼리는 정확한 나머지로 판단하므로 2^53 에 가까운 큰 홀수도 2 의 배수로 통과하지 않는다
Helper.expectFail(
    Type.Number({ multipleOf = 2 }):checkConstraints(500000000000001),
    "value must be multiple of 2 with offset 0, but got 500000000000001"
)
Helper.expectOk(Type.Number({ multipleOf = 2 }):checkConstraints(2 ^ 52))

-- offset 이 [0, multipleOf) 밖이어도 같은 수열을 뜻한다 (5, 8, 2, -1 ... 은 모두 3 간격, 나머지 2)
const wideOffset = Type.Number({ multipleOf = 3, multipleOfOffset = 5 })
Helper.expectOk(wideOffset:checkConstraints(5))
Helper.expectOk(wideOffset:checkConstraints(2))
Helper.expectFail(wideOffset:checkConstraints(6), "value must be multiple of 3 with offset 5, but got 6")
Helper.expectOk(Type.Number({ multipleOf = 3, multipleOfOffset = -1 }):checkConstraints(2))

-- encoding 은 직렬화 폭이므로 그 폭에 담기지 않는 값은 거부한다 (직렬화에서 조용히 잘리지 않도록)
const u8 = Type.Number({ encoding = "u8" })
Helper.expectOk(u8:checkConstraints(0))
Helper.expectOk(u8:checkConstraints(255))
Helper.expectFail(
    u8:checkConstraints(300),
    "number does not fit u8. expected an integer between 0 and 255, but got 300"
)
Helper.expectFail(u8:checkConstraints(-1), "number does not fit u8. expected an integer between 0 and 255, but got -1")
Helper.expectFail(
    u8:checkConstraints(1.5),
    "number does not fit u8. expected an integer between 0 and 255, but got 1.5"
)
Helper.expectFail(
    u8:checkConstraints(0 / 0),
    "number does not fit u8. expected an integer between 0 and 255, but got nan"
)
Helper.expectOk(Type.Number({ encoding = "i32le" }):checkConstraints(-2147483648))
Helper.expectFail(
    Type.Number({ encoding = "i32le" }):checkConstraints(2 ^ 40),
    "number does not fit i32le. expected an integer between -2147483648 and 2147483647, but got 1099511627776"
)
const f32 = Type.Number({ encoding = "f32le" })
Helper.expectOk(f32:checkConstraints(1.5))
Helper.expectOk(f32:checkConstraints(math.huge))
Helper.expectOk(f32:checkConstraints(0 / 0))
Helper.expectFail(
    f32:checkConstraints(1e39),
    "number does not fit f32le. maximum allowed magnitude is 3.4028234663852886e+38, but got 1e+39"
)
Helper.expectOk(Type.Number({ encoding = "f64le" }):checkConstraints(1e300))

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

Helper.expectEqual(Type.Number():luau(), "number")
Helper.expectEqual(Type.Number():format(), "TNumber")

-- 모순되거나 표현할 수 없는 옵션은 만드는 시점에 거부한다
-- Ref: docs/code-review-2026-10-05.md A1-05
Helper.expectError(function()
    Type.Number({ min = 10, max = 0 })
end, "min must not be greater than max, but got min = 10 and max = 0")

-- NaN 경계는 그 경계를 무의미하게 만든다 (max = nan 이면 모든 값이 통과했다)
Helper.expectError(function()
    Type.Number({ max = 0 / 0 })
end, "max must not be nan")

return true
