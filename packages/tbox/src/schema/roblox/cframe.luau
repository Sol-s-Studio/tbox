--!strict

const Kind = require("../../kind")
const Types = require("../../types")
-- 이 타입의 값은 float32 로 저장되므로, 그 값으로 계산한 크기(magnitude/너비/span 등)도 숫자 경계를 Util.toFloat32 로
-- 맞춰 비교한다. 성분 하나로 정해지는 경우(축에 평행한 벡터, 원점에 붙은 Rect 등)는 이것으로 정확해지고, 일반적인
-- 경우의 남은 오차는 RobloxApi.md 4절의 한계로 문서화되어 있다 (util.luau 참고)
const Util = require("../../util")

-- 정규직교 여부 판정 시 기본으로 사용하는 허용 오차
const DEFAULT_ORTHONORMAL_EPSILON = 1e-5

export type TCFrame = {
    minPosition: Vector3?,
    maxPosition: Vector3?,
    minPositionMagnitude: number?,
    maxPositionMagnitude: number?,
    notNan: boolean?,
    notInf: boolean?,
    orthonormalOnly: boolean?,
    orthonormalEpsilon: number?,
    rightHandedOnly: boolean?,
} & Kind.Schema<CFrame> & Types.NamedType<"CFrame">
export type TCFrameOptions = Types.Merge<{
    minPosition: Vector3?,
    maxPosition: Vector3?,
    minPositionMagnitude: number?,
    maxPositionMagnitude: number?,
    notNan: boolean?,
    notInf: boolean?,
    orthonormalOnly: boolean?,
    orthonormalEpsilon: number?,
    rightHandedOnly: boolean?,
}, Kind.SchemaOptions>

const function luauBuilder(_schema: TCFrame): string
    return "CFrame"
end

const function formatter(_schema: TCFrame): string
    return "TCFrame"
end

const function runtimeTypeChecker(_schema: TCFrame, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "CFrame" then
        return function()
            return Kind.TypeFailure(`CFrame expected, but got {ty}`)
        end
    end
    return nil
end

const function hasNan(vector: Vector3): boolean
    return vector.X ~= vector.X or vector.Y ~= vector.Y or vector.Z ~= vector.Z
end

const function hasInf(vector: Vector3): boolean
    return math.abs(vector.X) == math.huge or math.abs(vector.Y) == math.huge or math.abs(vector.Z) == math.huge
end

const function runtimeConstraintChecker(schema: TCFrame, value: CFrame): Kind.LazyFailure?
    -- CFrame 은 성분이 12개(위치 3 + 회전 9)라 에러 메시지에 전부 노출하면 가독성이 떨어진다.
    -- 위치(Position) 관련 실패만 사람이 읽기 좋은 형태로 노출하고, 회전 실패는 별도 문구로 알린다.
    const position = value.Position

    -- NaN 과의 비교는 항상 거짓이라 위치 범위 검사를 그대로 통과해버린다. 위치 범위를 하나라도 지정했다면
    -- NaN 위치는 그 범위 안이라고 할 수 없으므로 notNan 없이도 거부한다 (number.luau 와 같은 정책).
    const hasPositionBound = schema.minPosition
        or schema.maxPosition
        or schema.minPositionMagnitude
        or schema.maxPositionMagnitude
    if (schema.notNan or hasPositionBound) and hasNan(position) then
        return function()
            return Kind.ConstraintFailure("nan is not allowed in cframe position")
        end
    end
    -- 12성분 생성자는 값을 검증하지 않으므로 회전 성분에도 NaN 이 들어올 수 있다 (RobloxApi.md 4절)
    if schema.notNan and (hasNan(value.XVector) or hasNan(value.YVector) or hasNan(value.ZVector)) then
        return function()
            return Kind.ConstraintFailure("nan is not allowed in cframe rotation")
        end
    end

    -- 무한대는 비교가 정상 동작해 위치 범위에는 걸리지만, 회전 성분이나 범위 없는 위치는 막을 방법이 없었다
    -- (TNumber.notInf 와 같은 이름). 12성분 생성자는 값을 검증하지 않으므로 회전 기저도 본다
    if schema.notInf then
        if hasInf(position) then
            return function()
                return Kind.ConstraintFailure("inf is not allowed in cframe position")
            end
        elseif hasInf(value.XVector) or hasInf(value.YVector) or hasInf(value.ZVector) then
            return function()
                return Kind.ConstraintFailure("inf is not allowed in cframe rotation")
            end
        end
    end

    const maxPosition = schema.maxPosition
    if maxPosition then
        if position.X > maxPosition.X then
            return function()
                return Kind.ConstraintFailure(`position x value too big. maximum allowed x value is {maxPosition.X}`)
            end
        elseif position.Y > maxPosition.Y then
            return function()
                return Kind.ConstraintFailure(`position y value too big. maximum allowed y value is {maxPosition.Y}`)
            end
        elseif position.Z > maxPosition.Z then
            return function()
                return Kind.ConstraintFailure(`position z value too big. maximum allowed z value is {maxPosition.Z}`)
            end
        end
    end

    const minPosition = schema.minPosition
    if minPosition then
        if position.X < minPosition.X then
            return function()
                return Kind.ConstraintFailure(`position x value too small. minimum allowed x value is {minPosition.X}`)
            end
        elseif position.Y < minPosition.Y then
            return function()
                return Kind.ConstraintFailure(`position y value too small. minimum allowed y value is {minPosition.Y}`)
            end
        elseif position.Z < minPosition.Z then
            return function()
                return Kind.ConstraintFailure(`position z value too small. minimum allowed z value is {minPosition.Z}`)
            end
        end
    end

    -- 필요할 때만 계산하는 지연 계산 패턴 (vector.luau 참고)
    local positionMagnitude: number?

    if schema.maxPositionMagnitude then
        if positionMagnitude == nil then
            positionMagnitude = position.Magnitude
        end
        if (positionMagnitude :: number) > Util.toFloat32(schema.maxPositionMagnitude) then
            return function()
                return Kind.ConstraintFailure(
                    `position too far from origin. maximum allowed magnitude is {schema.maxPositionMagnitude}`
                )
            end
        end
    end

    if schema.minPositionMagnitude then
        if positionMagnitude == nil then
            positionMagnitude = position.Magnitude
        end
        if (positionMagnitude :: number) < Util.toFloat32(schema.minPositionMagnitude) then
            return function()
                return Kind.ConstraintFailure(
                    `position too close to origin. minimum allowed magnitude is {schema.minPositionMagnitude}`
                )
            end
        end
    end

    -- 기저 벡터들의 내적(Gram 행렬)이 단위행렬과 eps 이내인지 직접 본다: 각 벡터의 길이 제곱이 1, 서로 수직.
    -- rotation:FuzzyEq(rotation:Orthonormalize(), eps) 로 판정하지 않는다: FuzzyEq 의 회전 비교는 "각도 차이의
    -- 빠른 근사" 로 문서화돼 있어 trace 를 보존하는 왜곡(예: 대각 2, 0.5, 0.5)을 놓칠 수 있다. 비교는
    -- not (d <= eps) 형태라 NaN 성분도 실패한다.
    if schema.orthonormalOnly then
        const epsilon = schema.orthonormalEpsilon or DEFAULT_ORTHONORMAL_EPSILON
        const x = value.XVector
        const y = value.YVector
        const z = value.ZVector
        const isOrthonormal = math.abs(x:Dot(x) - 1) <= epsilon
            and math.abs(y:Dot(y) - 1) <= epsilon
            and math.abs(z:Dot(z) - 1) <= epsilon
            and math.abs(x:Dot(y)) <= epsilon
            and math.abs(y:Dot(z)) <= epsilon
            and math.abs(z:Dot(x)) <= epsilon
        if not isOrthonormal then
            return function()
                return Kind.ConstraintFailure("cframe rotation must be orthonormal")
            end
        end
    end

    -- 손잡이(handedness) 검사. 정규직교성과는 별개의 결함이라 옵션을 나눈다.
    -- 왼손 좌표계(행렬식 -1)는 회전이 아니라 회전+거울반사이며, 어떤 물리적 회전으로도
    -- 도달할 수 없다. 누적 오차로는 부호가 뒤집히지 않으므로 이것이 나왔다면 조작되었거나
    -- 손상된 입력(fromMatrix 4인자 / 12성분 생성자 경로)이다.
    -- 특히 Orthonormalize() 는 그람-슈미트라 손잡이를 보존하므로 이 결함을 고쳐주지 못한다.
    if schema.rightHandedOnly then
        -- not (det > 0) 형태라 NaN 이 섞여 행렬식이 NaN 이 되어도 실패한다
        if not (value.XVector:Cross(value.YVector):Dot(value.ZVector) > 0) then
            return function()
                return Kind.ConstraintFailure("cframe rotation must be right-handed. mirrored rotation is not allowed")
            end
        end
    end

    return nil
end

const CFrameKind = Kind.Kind("CFrame", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, {
    "maxPosition",
    "maxPositionMagnitude",
    "minPosition",
    "minPositionMagnitude",
    "notInf",
    "notNan",
    "orthonormalEpsilon",
    "orthonormalOnly",
    "rightHandedOnly",
})

--- Creates a schema for a Roblox `CFrame`.
---
--- `minPosition` and `maxPosition` bound each position component; `minPositionMagnitude` and
--- `maxPositionMagnitude` bound the distance from the origin. `notNan` and `notInf` check both position
--- and rotation. `orthonormalOnly` requires unit, mutually perpendicular basis vectors within
--- `orthonormalEpsilon` (default 1e-5). `rightHandedOnly` rejects mirrored rotations, which pass
--- `orthonormalOnly` and survive `Orthonormalize()`. The 12-number `CFrame.new` and 4-argument
--- `CFrame.fromMatrix` store any rotation unchecked, so enable both for untrusted input.
--- Errors at construction when `orthonormalEpsilon` is negative or given without `orthonormalOnly`,
--- or bounds are out of order or NaN, or `maxPositionMagnitude` is negative.
const function CFrameType(options: TCFrameOptions?): TCFrame
    options = options or ({} :: TCFrameOptions)
    -- 허용 오차가 음수면 모든 값을, NaN 이면(비교가 항상 거짓) 역시 모든 값을 거부하는 스키마가 된다.
    -- orthonormalOnly 없이 준 허용 오차는 아무 데도 쓰이지 않으므로 (number.luau 의 multipleOfOffset 처럼) 함께 거부한다
    const orthonormalEpsilon = options.orthonormalEpsilon
    if orthonormalEpsilon ~= nil then
        if not (orthonormalEpsilon >= 0) then
            error(`orthonormalEpsilon must be a non-negative number, but got {orthonormalEpsilon}`, 2)
        end
        if not options.orthonormalOnly then
            error("orthonormalEpsilon requires orthonormalOnly", 2)
        end
    end
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    Util.checkOrder(
        "minPositionMagnitude",
        options.minPositionMagnitude,
        "maxPositionMagnitude",
        options.maxPositionMagnitude
    )
    -- 크기/길이는 음수가 될 수 없으므로 음수 경계는 아무것도 통과시키지 못하거나 아무것도 막지 못한다
    -- Ref: docs/code-review-2026-10-05.md agy regress3 RISK-01
    Util.checkNonNegative("maxPositionMagnitude", options.maxPositionMagnitude)
    -- 한쪽 경계만 있어도 NaN 성분은 그 경계를 조용히 무력화하므로 항상 성분별로 검사한다 (nil 이면 통과)
    const minPos, maxPos = options.minPosition, options.maxPosition
    Util.checkOrder("minPosition.x", minPos and minPos.X, "maxPosition.x", maxPos and maxPos.X)
    Util.checkOrder("minPosition.y", minPos and minPos.Y, "maxPosition.y", maxPos and maxPos.Y)
    Util.checkOrder("minPosition.z", minPos and minPos.Z, "maxPosition.z", maxPos and maxPos.Z)
    return Kind.New<<TCFrame>>(CFrameKind, options, {
        minPosition = options.minPosition,
        maxPosition = options.maxPosition,
        minPositionMagnitude = options.minPositionMagnitude,
        maxPositionMagnitude = options.maxPositionMagnitude,
        notNan = options.notNan,
        notInf = options.notInf,
        orthonormalOnly = options.orthonormalOnly,
        orthonormalEpsilon = options.orthonormalEpsilon,
        rightHandedOnly = options.rightHandedOnly,
    })
end

return table.freeze({ factory = CFrameType, kind = CFrameKind })
