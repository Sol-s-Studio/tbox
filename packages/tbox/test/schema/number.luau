--!strict

const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Number({ min = 0, max = 10 })
Helper.expectOk(Type:runtimeTypeCheck(schema, 5))
Helper.expectFail(Type:runtimeTypeCheck(schema, "5"), "number expected, but got string")

Helper.expectOk(Type:runtimeConstraintCheck(schema, 5))
Helper.expectFail(Type:runtimeConstraintCheck(schema, 11), "number too big. maximum allowed value is 10")
Helper.expectFail(Type:runtimeConstraintCheck(schema, -1), "number too small. minimum allowed value is 0")

const notInf = Type.Number({ notInf = true })
Helper.expectOk(Type:runtimeConstraintCheck(notInf, 1))
Helper.expectFail(Type:runtimeConstraintCheck(notInf, math.huge), "inf is not allowed")

const notNan = Type.Number({ notNan = true })
Helper.expectFail(Type:runtimeConstraintCheck(notNan, 0 / 0), "nan is not allowed")

const isFinite = Type.Number({ isFinite = true })
Helper.expectOk(Type:runtimeConstraintCheck(isFinite, 1))
Helper.expectFail(
    Type:runtimeConstraintCheck(isFinite, math.huge),
    "value must be a finite number, but a non-finite value inf was provided"
)

const notFinite = Type.Number({ isFinite = false })
Helper.expectOk(Type:runtimeConstraintCheck(notFinite, math.huge))
Helper.expectFail(
    Type:runtimeConstraintCheck(notFinite, 1),
    "value must be a non-finite number, but a finite value 1 was provided"
)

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
Helper.expectFail(
    Type:runtimeConstraintCheck(multipleOfOffset, 10),
    "value must be multiple of 5 with offset 2, but got 10"
)

Helper.expectEqual(Type:luauBuild(Type.Number()), "number")
Helper.expectEqual(Type:format(Type.Number()), "TNumber")

return true
