--!strict

-- 네이티브 vector 타입 (typeof == "vector"). Roblox Vector3 (typeof == "Vector3") 와는 별개다.
const Type = require("../../src")
const Helper = require("../helper")

const schema = Type.Vector({ maxMagnitude = 10, minMagnitude = 1 })

-- Roblox 에서는 typeof(vector.create(...)) 가 "Vector3" 이지만 같은 값이므로 어느 환경에서든 통과해야 한다
Helper.expectOk(Type:runtimeTypeCheck(schema, vector.create(1, 0, 0)))
Helper.expectFail(Type:runtimeTypeCheck(schema, 123), "vector expected, but got number")

Helper.expectOk(Type:runtimeConstraintCheck(schema, vector.create(1, 0, 0)))
Helper.expectFail(
    Type:runtimeConstraintCheck(schema, vector.create(100, 0, 0)),
    "vector too long. maximum allowed magnitude is 10"
)
Helper.expectFail(
    Type:runtimeConstraintCheck(schema, vector.create(0.1, 0, 0)),
    "vector too short. minimum allowed magnitude is 1"
)

const bounded = Type.Vector({ min = vector.create(0, 0, 0), max = vector.create(10, 10, 10) })
Helper.expectOk(Type:runtimeConstraintCheck(bounded, vector.create(5, 5, 5)))
Helper.expectFail(
    Type:runtimeConstraintCheck(bounded, vector.create(11, 0, 0)),
    "x value too big. maximum allowed x value is 10"
)
Helper.expectFail(
    Type:runtimeConstraintCheck(bounded, vector.create(-1, 0, 0)),
    "x value too small. minimum allowed x value is 0"
)

-- NaN 성분은 magnitude/성분 비교를 모두 빠져나간다. 경계를 하나라도 지정하면 거부한다
const nan = 0 / 0
Helper.expectFail(Type:runtimeConstraintCheck(bounded, vector.create(nan, 0, 0)), "x component must not be nan")
Helper.expectFail(Type:runtimeConstraintCheck(bounded, vector.create(0, 0, nan)), "z component must not be nan")
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Vector({ maxMagnitude = 1 }), vector.create(0, nan, 0)),
    "y component must not be nan"
)
Helper.expectOk(Type:runtimeConstraintCheck(Type.Vector(), vector.create(nan, nan, nan)))

Helper.expectEqual(Type:luauBuild(Type.Vector()), "vector")
Helper.expectEqual(Type:format(Type.Vector()), "TVector")

-- 모순되거나 표현할 수 없는 옵션은 만드는 시점에 거부한다 (리뷰 A1-05)
Helper.expectError(function()
    Type.Vector({ minMagnitude = 2, maxMagnitude = 1 })
end, "minMagnitude must not be greater than maxMagnitude, but got minMagnitude = 2 and maxMagnitude = 1")
Helper.expectError(function()
    Type.Vector({ min = vector.create(0, 5, 0), max = vector.create(1, 1, 1) })
end, "min.y must not be greater than max.y, but got min.y = 5 and max.y = 1")

-- 성분은 float32 로 저장되므로, 경계값 그 자체로 만든 벡터의 magnitude 는 toFloat32(경계) 와 같아 통과해야 한다
Helper.expectOk(Type:runtimeConstraintCheck(Type.Vector({ maxMagnitude = 0.1 }), vector.create(0.1, 0, 0)))
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Vector({ maxMagnitude = 0.1 }), vector.create(0.1001, 0, 0)),
    "vector too long. maximum allowed magnitude is 0.1"
)
-- notNan / notInf 는 범위 없이도 그 성분을 거부한다
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Vector({ notNan = true }), vector.create(0, 0 / 0, 0)),
    "y component must not be nan"
)
Helper.expectFail(
    Type:runtimeConstraintCheck(Type.Vector({ notInf = true }), vector.create(0, 0, -math.huge)),
    "z component must not be inf"
)
Helper.expectOk(Type:runtimeConstraintCheck(Type.Vector({ notInf = true }), vector.create(1, 2, 3)))

-- 크기/길이 경계는 음수일 수 없다 (agy regress3 RISK-01)
Helper.expectError(function()
    Type.Vector({ maxMagnitude = -1 })
end, "maxMagnitude must be non-negative, but got -1")

return true
