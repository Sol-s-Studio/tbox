--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/cframe")
const Util = require("../../../src/util")

Helper.expectFail(Type:runtimeTypeCheck(Type.CFrame(), 123), "CFrame expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.CFrame()), "CFrame")
Helper.expectEqual(Type:format(Type.CFrame()), "TCFrame")

const function mockVector3(x: number, y: number, z: number)
    const v = { X = x, Y = y, Z = z, Magnitude = math.sqrt(x * x + y * y + z * z) }
    function v.Cross(self, other)
        return mockVector3(
            self.Y * other.Z - self.Z * other.Y,
            self.Z * other.X - self.X * other.Z,
            self.X * other.Y - self.Y * other.X
        )
    end
    function v.Dot(self, other)
        return self.X * other.X + self.Y * other.Y + self.Z * other.Z
    end
    return v
end

-- 회전 검사는 기저 벡터(XVector/YVector/ZVector)의 Dot/Cross 만 쓰므로, 대각 성분으로 회전 행렬을 흉내낸다.
-- 기본은 단위행렬이고, isRightHanded 가 거짓이면 Z 축을 뒤집은 거울상이다.
const function mockCFrame(
    position: { X: number, Y: number, Z: number, Magnitude: number },
    isRightHanded: boolean,
    diagonal: { number }?
)
    const d = diagonal or { 1, 1, 1 }
    return {
        Position = position,
        XVector = mockVector3(d[1], 0, 0),
        YVector = mockVector3(0, d[2], 0),
        ZVector = mockVector3(0, 0, if isRightHanded then d[3] else -d[3]),
    }
end

const schema = Type.CFrame({
    minPosition = mockVector3(0, 0, 0) :: any,
    maxPosition = mockVector3(10, 10, 10) :: any,
    minPositionMagnitude = 1,
    maxPositionMagnitude = 20,
    notNan = true,
})

Helper.expectOk(Def.runtimeConstraintChecker(schema, mockCFrame(mockVector3(5, 5, 5), true)))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockCFrame(mockVector3(0 / 0, 0, 0), true)),
    "nan is not allowed in cframe position"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockCFrame(mockVector3(20, 0, 0), true)),
    "position x value too big. maximum allowed x value is 10"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockCFrame(mockVector3(-1, 5, 5), true)),
    "position x value too small. minimum allowed x value is 0"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, mockCFrame(mockVector3(0.1, 0.1, 0.1), true)),
    "position too close to origin. minimum allowed magnitude is 1"
)

const orthonormalOnly = Type.CFrame({ orthonormalOnly = true })
Helper.expectOk(Def.runtimeConstraintChecker(orthonormalOnly, mockCFrame(mockVector3(0, 0, 0), true)))
Helper.expectFail(
    Def.runtimeConstraintChecker(orthonormalOnly, mockCFrame(mockVector3(0, 0, 0), true, { 2, 1, 1 })),
    "cframe rotation must be orthonormal"
)

-- trace 를 보존하는 왜곡(대각 2, 0.5, 0.5)도 Gram 행렬로 직접 검사하므로 걸린다 (FuzzyEq 의 각도 근사는 놓칠 수 있음)
Helper.expectFail(
    Def.runtimeConstraintChecker(orthonormalOnly, mockCFrame(mockVector3(0, 0, 0), true, { 2, 0.5, 0.5 })),
    "cframe rotation must be orthonormal"
)
-- 누적 오차 수준의 드리프트는 기본 허용 오차(1e-5)로 걸리고, 허용 오차를 넓히면 통과한다
const drifted = mockCFrame(mockVector3(0, 0, 0), true, { 1.001, 1, 1 })
Helper.expectFail(Def.runtimeConstraintChecker(orthonormalOnly, drifted), "cframe rotation must be orthonormal")
Helper.expectOk(
    Def.runtimeConstraintChecker(Type.CFrame({ orthonormalOnly = true, orthonormalEpsilon = 1e-2 }), drifted)
)
-- 음수/NaN 허용 오차는 모든 값을 거부하게 되고, orthonormalOnly 없는 허용 오차는 쓰이지 않으므로 만드는 시점에 거부한다
Helper.expectError(function()
    Type.CFrame({ orthonormalOnly = true, orthonormalEpsilon = -1 })
end, "orthonormalEpsilon must be a non-negative number, but got -1")
Helper.expectError(function()
    Type.CFrame({ orthonormalOnly = true, orthonormalEpsilon = 0 / 0 })
end, "orthonormalEpsilon must be a non-negative number, but got nan")
Helper.expectError(function()
    Type.CFrame({ orthonormalEpsilon = 1e-2 })
end, "orthonormalEpsilon requires orthonormalOnly")
-- 허용 오차 0 은 정확히 정규직교인 값만 받는다는 뜻이라 허용된다
Helper.expectOk(
    Def.runtimeConstraintChecker(
        Type.CFrame({ orthonormalOnly = true, orthonormalEpsilon = 0 }),
        mockCFrame(mockVector3(0, 0, 0), true)
    )
)
-- 거울상은 정규직교이므로 orthonormalOnly 는 통과한다 (rightHandedOnly 가 따로 있는 이유)
Helper.expectOk(Def.runtimeConstraintChecker(orthonormalOnly, mockCFrame(mockVector3(0, 0, 0), false)))
-- NaN 회전은 정규직교가 아니다
Helper.expectFail(
    Def.runtimeConstraintChecker(orthonormalOnly, mockCFrame(mockVector3(0, 0, 0), true, { 0 / 0, 1, 1 })),
    "cframe rotation must be orthonormal"
)

-- notNan 은 회전 성분도 본다 (12성분 생성자는 값을 검증하지 않는다)
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.CFrame({ notNan = true }),
        mockCFrame(mockVector3(0, 0, 0), true, { 0 / 0, 1, 1 })
    ),
    "nan is not allowed in cframe rotation"
)
-- 위치 범위를 지정했다면 notNan 없이도 NaN 위치는 거부한다
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.CFrame({ maxPositionMagnitude = 10 }), mockCFrame(mockVector3(0 / 0, 0, 0), true)),
    "nan is not allowed in cframe position"
)

const rightHandedOnly = Type.CFrame({ rightHandedOnly = true })
Helper.expectOk(Def.runtimeConstraintChecker(rightHandedOnly, mockCFrame(mockVector3(0, 0, 0), true)))
Helper.expectFail(
    Def.runtimeConstraintChecker(rightHandedOnly, mockCFrame(mockVector3(0, 0, 0), false)),
    "cframe rotation must be right-handed. mirrored rotation is not allowed"
)
-- NaN 이 섞여 행렬식이 NaN 이 되면 오른손 좌표계라고 할 수 없다
Helper.expectFail(
    Def.runtimeConstraintChecker(rightHandedOnly, mockCFrame(mockVector3(0, 0, 0), true, { 0 / 0, 1, 1 })),
    "cframe rotation must be right-handed. mirrored rotation is not allowed"
)

-- 실제 값은 float32 로 저장된다. 경계값 그 자체로 만든 값의 크기는 toFloat32(경계) 와 같으므로 통과해야 하고
-- (예전에는 64비트 경계와 비교해 반대편에 놓였다), float32 로 한 칸 바깥이면 거부해야 한다
Helper.expectOk(
    Def.runtimeConstraintChecker(
        Type.CFrame({ maxPositionMagnitude = 0.1 }),
        mockCFrame(mockVector3(Util.toFloat32(0.1), 0, 0), true)
    )
)

-- notInf 는 위치와 회전 성분의 무한대를 거부한다
const notInf = Type.CFrame({ notInf = true })
Helper.expectFail(
    Def.runtimeConstraintChecker(notInf, mockCFrame(mockVector3(math.huge, 0, 0), true)),
    "inf is not allowed in cframe position"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(notInf, mockCFrame(mockVector3(0, 0, 0), true, { math.huge, 1, 1 })),
    "inf is not allowed in cframe rotation"
)
Helper.expectOk(Def.runtimeConstraintChecker(notInf, mockCFrame(mockVector3(1, 2, 3), true)))

-- float32 로 한 칸 바깥은 거부한다
Helper.expectFail(
    Def.runtimeConstraintChecker(
        Type.CFrame({ maxPositionMagnitude = 0.1 }),
        mockCFrame(mockVector3(Util.toFloat32(0.1) + 1e-8, 0, 0), true)
    ),
    "position too far from origin. maximum allowed magnitude is 0.1"
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다 (agy regress2 NEW-03/04)
Helper.expectError(
    function()
        Type.CFrame({ minPositionMagnitude = 5, maxPositionMagnitude = 1 })
    end,
    "minPositionMagnitude must not be greater than maxPositionMagnitude, but got minPositionMagnitude = 5 and maxPositionMagnitude = 1"
)
Helper.expectError(function()
    Type.CFrame({ minPosition = { X = 0, Y = 9, Z = 0 } :: any, maxPosition = { X = 1, Y = 2, Z = 3 } :: any })
end, "minPosition.y must not be greater than maxPosition.y, but got minPosition.y = 9 and maxPosition.y = 2")

-- 크기/길이 경계는 음수일 수 없다 (agy regress3 RISK-01)
Helper.expectError(function()
    Type.CFrame({ maxPositionMagnitude = -1 })
end, "maxPositionMagnitude must be non-negative, but got -1")

return true
