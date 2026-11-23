--!strict

-- EnumItem 도 Instance 와 마찬가지로 정적 타입을 제네릭 인자로 받는다
-- (src/schema/unsafe.luau 의 TUnsafe<T> 패턴 참고).
-- 예: Type.EnumItem<<Enum.Material>>(Enum.Material)
const Kind = require("../../kind")
const Types = require("../../types")

-- enumType 은 실제 Enum(Enum.Material 등)만, allowedItems 는 그 Enum 의 항목만 받도록 타입을 조인다. 다른 Enum 의 항목을
-- 넣으면 정적으로 걸린다 (런타임은 모든 값을 거부하는 스키마가 된다). 옵션 타입은 제네릭이라 Types.Merge 대신 교집합을 쓴다
-- (타입 함수는 제네릭 인자를 받으면 풀리지 않아 allowedItems 키를 잃는다)
export type TEnumItem<ItemType> =
    { enumType: Enum?, enumName: string?, allowedItems: { ItemType }? }
    & Kind.Schema<ItemType>
    & Types.NamedType<"EnumItem">
export type TEnumItemOptions<ItemType> = { allowedItems: { ItemType }? } & Kind.SchemaOptions

const function luauBuilder(schema: TEnumItem<any>): string
    -- tostring(Enum.Material) 은 "Material" 을 반환하므로 Enum. 접두사를 붙이면
    -- 정확한 Roblox 타입 이름(Enum.Material)이 된다
    if schema.enumName then
        return `Enum.{schema.enumName}`
    end
    return "EnumItem"
end

const function formatter(schema: TEnumItem<any>): string
    return `TEnumItem<{luauBuilder(schema)}>`
end

const function runtimeTypeChecker(schema: TEnumItem<any>, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "EnumItem" then
        return function()
            return Kind.TypeFailure(`EnumItem expected, but got {ty}`)
        end
    end

    -- 어느 Enum 에 속하는지는 타입 정보이므로 타입 검사 단계에서 판별한다
    if schema.enumType ~= nil and value.EnumType ~= schema.enumType then
        return function()
            return Kind.TypeFailure(
                `EnumItem of {luauBuilder(schema)} expected, but got Enum.{tostring(value.EnumType)}.{value.Name}`
            )
        end
    end

    return nil
end

const function runtimeConstraintChecker(schema: TEnumItem<any>, value: any): Kind.LazyFailure?
    -- value 는 이미 타입 검사를 통과했다고 가정한다
    if schema.allowedItems then
        for _, item in schema.allowedItems do
            if item == value then
                return nil
            end
        end
        return function()
            const names = table.create(#schema.allowedItems)
            for _, item in schema.allowedItems do
                table.insert(names, tostring(item))
            end
            return Kind.ConstraintFailure(
                `enum item must be one of [{table.concat(names, ", ")}], but got {tostring(value)}`
            )
        end
    end
    return nil
end

const EnumItemKind = Kind.Kind("EnumItem", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "allowedItems" })

--- Creates a schema for an item of `enumType`, such as `Enum.Material.Plastic`.
---
--- Pass the item type (for example `Enum.Material`) as the explicit type argument; with
--- `allowedItems` it is inferred. The `EnumType` test is part of the type check, so a Union can pick a
--- branch by enum. Without `enumType` any EnumItem matches and `luau()` gives `EnumItem`.
--- `allowedItems` is an array of the only items accepted. Errors at construction when `enumType` is
--- not an Enum, or `allowedItems` is empty or not an array.
const function EnumItem<ItemType>(enumType: Enum?, options: TEnumItemOptions<ItemType>?): TEnumItem<ItemType>
    options = options or ({} :: TEnumItemOptions<ItemType>)
    -- enumType 이 nil 이면 tostring 을 호출하지 않는다 (전역 Enum 없이도 로드 가능해야 한다)
    local enumName: string? = nil
    if enumType ~= nil then
        -- enumType 은 tostring 결과가 luauBuild 에 그대로 들어가고 EnumType 과 == 로 비교되므로 실제 Enum 이어야 한다.
        -- 문자열 "Material" 은 Enum.Material 로 빌드되지만 실제 값은 전부 거부하고, EnumItem 을 넘기면
        -- Enum.Enum.Material.Plastic 이 된다. 전역 Enum 을 참조하지 않고 typeof 문자열로만 확인한다.
        const ty = typeof(enumType)
        if ty ~= "Enum" then
            error(`enumType must be an Enum such as Enum.Material, but got {ty}`, 2)
        end
        enumName = tostring(enumType)
    end
    -- allowedItems 는 배열로 순회한다. 빈 목록은 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다
    if options.allowedItems ~= nil and next(options.allowedItems) == nil then
        error("allowedItems must not be empty", 2)
    end
    -- 검사기는 allowedItems 를 ipairs 로 순회한다. { [Enum.Material.Plastic] = true } 같은 집합 모양은 비어 있지 않아
    -- 위 검사를 통과하지만 배열로는 항목이 없어, 모든 값을 조용히 거부하는 스키마가 된다. 배열이 아닌 키도 함께 거부한다
    if options.allowedItems ~= nil then
        const allowedItems: { [any]: any } = options.allowedItems
        -- 구멍 있는 테이블({ [1] = a, [100] = b })은 ipairs 가 100 번 항목에 닿지 못하므로 키 개수와 최대 키가
        -- 같은지로 연속성을 확인한다. 0 이하나 정수가 아닌 키도 배열 항목이 아니다
        local count, maxKey = 0, 0
        local isArray = true
        for key in next, allowedItems do
            if typeof(key) ~= "number" or key % 1 ~= 0 or key < 1 then
                isArray = false
                break
            end
            count += 1
            maxKey = math.max(maxKey, key)
        end
        if count ~= maxKey then
            isArray = false
        end
        if not isArray then
            error("allowedItems must be an array of enum items", 2)
        end
    end
    return Kind.New<<TEnumItem<ItemType>>>(EnumItemKind, options, {
        enumType = enumType,
        enumName = enumName,
        allowedItems = options.allowedItems,
    })
end

return table.freeze({ factory = EnumItem, kind = EnumItemKind })
