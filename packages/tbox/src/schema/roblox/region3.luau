--!strict

const Kind = require("../../kind")
const Types = require("../../types")
const Util = require("../../util")

export type TRegion3 = {
    minSize: Vector3?,
    maxSize: Vector3?,
    maxVolume: number?,
} & Kind.Schema<Region3> & Types.NamedType<"Region3">
export type TRegion3Options = Types.Merge<{
    minSize: Vector3?,
    maxSize: Vector3?,
    maxVolume: number?,
}, Kind.SchemaOptions>

const function luauBuilder(_schema: TRegion3): string
    return "Region3"
end

const function formatter(_schema: TRegion3): string
    return "TRegion3"
end

const function runtimeTypeChecker(_schema: TRegion3, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "Region3" then
        return function()
            return Kind.TypeFailure(`Region3 expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TRegion3, value: Region3): Kind.LazyFailure?
    -- Region3 은 Min/Max 프로퍼티가 없으므로 Size 성분으로만 검사한다. Region3.new 는 뒤집힌 모서리(min > max)를
    -- 정규화하지 않고 음수 Size 로 저장하므로 (Studio 에서 확인, RobloxApi.md 4절) 축마다 크기(절댓값)로 비교한다.
    -- 그렇지 않으면 뒤집힌 영역이 maxSize 는 항상 통과하고, 실제로 충분히 큰 영역이 minSize 에서 거부된다.
    const sizeX = math.abs(value.Size.X)
    const sizeY = math.abs(value.Size.Y)
    const sizeZ = math.abs(value.Size.Z)

    -- NaN 과의 비교는 항상 거짓이라 아래 크기/부피 검사를 그대로 통과해버린다. 경계를 하나라도 지정했다면
    -- NaN 크기는 그 범위 안이라고 할 수 없으므로 거부한다 (number.luau 와 같은 정책). 부피는 세 축의 곱이라
    -- maxVolume 만 지정해도 세 축을 모두 본다.
    if schema.minSize or schema.maxSize or schema.maxVolume then
        if sizeX ~= sizeX then
            return function()
                return Kind.ConstraintFailure("size.x must not be nan")
            end
        elseif sizeY ~= sizeY then
            return function()
                return Kind.ConstraintFailure("size.y must not be nan")
            end
        elseif sizeZ ~= sizeZ then
            return function()
                return Kind.ConstraintFailure("size.z must not be nan")
            end
        end
    end

    const max = schema.maxSize
    if max then
        if sizeX > max.X then
            return function()
                return Kind.ConstraintFailure(`size.x too big. maximum allowed size.x value is {max.X}`)
            end
        elseif sizeY > max.Y then
            return function()
                return Kind.ConstraintFailure(`size.y too big. maximum allowed size.y value is {max.Y}`)
            end
        elseif sizeZ > max.Z then
            return function()
                return Kind.ConstraintFailure(`size.z too big. maximum allowed size.z value is {max.Z}`)
            end
        end
    end

    const min = schema.minSize
    if min then
        if sizeX < min.X then
            return function()
                return Kind.ConstraintFailure(`size.x too small. minimum allowed size.x value is {min.X}`)
            end
        elseif sizeY < min.Y then
            return function()
                return Kind.ConstraintFailure(`size.y too small. minimum allowed size.y value is {min.Y}`)
            end
        elseif sizeZ < min.Z then
            return function()
                return Kind.ConstraintFailure(`size.z too small. minimum allowed size.z value is {min.Z}`)
            end
        end
    end

    if schema.maxVolume then
        -- Region3.new 는 뒤집힌 모서리(min > max)를 정규화하지 않고 음수 Size 로 저장한다 (Studio 에서 확인,
        -- RobloxApi.md 4절). 음수 축이 홀수 개면 곱이 음수가 되어 어떤 크기든 통과하므로 절댓값으로 비교한다.
        const volume = math.abs(value.Size.X * value.Size.Y * value.Size.Z)
        -- 한 축이 0 이고 다른 축이 inf 면 각 축은 NaN 이 아닌데 곱만 NaN 이 되어 비교를 그대로 통과한다
        if volume ~= volume then
            return function()
                return Kind.ConstraintFailure("volume must not be nan")
            end
        end
        if volume > schema.maxVolume then
            return function()
                return Kind.ConstraintFailure(`volume too big. maximum allowed volume is {schema.maxVolume}`)
            end
        end
    end

    return nil
end

const Region3Kind = Kind.Kind("Region3", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "maxSize", "maxVolume", "minSize" })

--- Creates a schema for a Roblox `Region3`.
---
--- `minSize` and `maxSize` (Vector3) bound each axis of `Size`, and `maxVolume` bounds the volume.
--- Both use absolute values, because the engine stores a region built from swapped corners with a
--- negative `Size`. NaN sizes are rejected when any bound is set. Errors at construction when a bound
--- is negative or `minSize` is above `maxSize` on an axis.
const function Region3(options: TRegion3Options?): TRegion3
    options = options or ({} :: TRegion3Options)
    -- 검사는 Size 의 크기(절댓값)로 하므로 경계도 음이 아니어야 의미가 있다. 음수 maxSize/maxVolume 은 모든 영역을
    -- 거부하고, 음수 minSize 는 아무것도 막지 못한다
    -- Ref: docs/code-review-2026-10-05.md agy regress RISK-3
    const minSize, maxSize = options.minSize, options.maxSize
    for _, bound in { { "minSize", minSize }, { "maxSize", maxSize } } do
        const name, size = bound[1] :: string, bound[2] :: Vector3?
        if size and not (size.X >= 0 and size.Y >= 0 and size.Z >= 0) then
            error(`{name} components must be non-negative, but got ({size.X}, {size.Y}, {size.Z})`, 2)
        end
    end
    if minSize and maxSize then
        Util.checkOrder("minSize.x", minSize.X, "maxSize.x", maxSize.X)
        Util.checkOrder("minSize.y", minSize.Y, "maxSize.y", maxSize.Y)
        Util.checkOrder("minSize.z", minSize.Z, "maxSize.z", maxSize.Z)
    end
    if options.maxVolume ~= nil and not (options.maxVolume >= 0) then
        error(`maxVolume must be non-negative, but got {options.maxVolume}`, 2)
    end
    return Kind.New<<TRegion3>>(Region3Kind, options, {
        minSize = options.minSize,
        maxSize = options.maxSize,
        maxVolume = options.maxVolume,
    })
end

return table.freeze({ factory = Region3, kind = Region3Kind })
