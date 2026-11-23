--!strict

const Type = require("../../../src")
const Helper = require("../../helper")

-- 실사용 예: Type.EnumItem<<Enum.Material>>(Enum.Material). enumType 은 typeof 가 "Enum" 인 실제 Enum 이어야 하는데
-- 여기에는 Roblox 전역이 없어서 만들 수 없다. 그래서 CLI 에서는 enumType 을 생략한 EnumItem(nil) 과 팩토리 에러만
-- 확인하고, 실제 Enum 이 필요한 빌드 결과/EnumType 판별은 test/studio/roblox/enumItem.luau 에서 확인한다.
const anyEnumItem = Type.EnumItem(nil)
Helper.expectFail(anyEnumItem:checkType(123), "EnumItem expected, but got number")
-- enumType 을 생략하면 tostring 을 호출하지 않는다 (전역 Enum 없이도 로드 가능해야 한다)
Helper.expectEqual(anyEnumItem:luau(), "EnumItem")
Helper.expectEqual(anyEnumItem:format(), "TEnumItem<EnumItem>")

-- Enum 이 아닌 값을 enumType 으로 주면 만드는 시점에 거부된다. 거부하지 않으면 문자열 "Material" 이 Enum.Material 로
-- 빌드되면서 실제 값은 전부 거부하는 스키마가 조용히 만들어진다
Helper.expectError(function()
    Type.EnumItem("Material" :: any)
end, "enumType must be an Enum such as Enum.Material, but got string")
Helper.expectError(function()
    Type.EnumItem({} :: any)
end, "enumType must be an Enum such as Enum.Material, but got table")

-- 빈 allowedItems 는 모든 값을 거부하므로 만드는 시점에 거부된다
Helper.expectError(function()
    Type.EnumItem(nil, { allowedItems = {} })
end, "allowedItems must not be empty")
-- 집합 모양({ [item] = true })은 비어 있지 않지만 배열이 아니라 모든 값을 거부하게 되므로 같이 거부한다
-- Ref: docs/code-review-2026-10-05.md agy regress2 NEW-08
Helper.expectError(function()
    Type.EnumItem(nil, { allowedItems = { [{}] = true } :: any })
end, "allowedItems must be an array of enum items")
Helper.expectError(function()
    Type.EnumItem(nil, { allowedItems = { {}, name = true } :: any })
end, "allowedItems must be an array of enum items")
-- 구멍이 있거나 0 키가 있는 테이블은 배열이 아니다
-- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-03
Helper.expectError(function()
    Type.EnumItem(nil, { allowedItems = { [1] = {}, [100] = {} } :: any })
end, "allowedItems must be an array of enum items")
Helper.expectError(function()
    Type.EnumItem(nil, { allowedItems = { [0] = {}, [1] = {} } :: any })
end, "allowedItems must be an array of enum items")

const function mockEnumItem(enumType: string, name: string)
    return { EnumType = enumType, Name = name }
end

-- 주의: enumType 일치 여부는 runtimeTypeChecker 안에서 typeof(value) == "EnumItem" 을 먼저
-- 확인한 뒤에 비교된다. 목(mock) 테이블의 typeof 는 항상 "table" 이라 이 분기는 standalone luau
-- 에서 재현할 수 없다 (repo CLAUDE.md 참고). allowedItems 는 runtimeConstraintChecker 에 있고
-- typeof 를 보지 않으며 항목을 == 로만 비교하므로, enumType 을 생략한 스키마로 여기서 직접 확인할 수 있다.
const plastic = mockEnumItem("MockMaterial", "Plastic")
const wood = mockEnumItem("MockMaterial", "Wood")
const restricted = Type.EnumItem(nil, { allowedItems = { plastic, wood } })

const metal = mockEnumItem("MockMaterial", "Metal")

Helper.expectOk(restricted:checkConstraints(plastic))
Helper.expectFail(
    restricted:checkConstraints(metal),
    `enum item must be one of [{tostring(plastic)}, {tostring(wood)}], but got {tostring(metal)}`
)

return true
