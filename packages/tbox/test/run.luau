--!strict

-- src/schema/* 를 1:1로 미러링하는 test/schema/* 를 전부 require 해 스모크 테스트를 실행한다.
-- 각 테스트 모듈은 require 되는 시점에 자신의 어서션을 즉시 실행하고, 실패하면 error() 로
-- 그 자리에서 중단된다 (정식 테스트 프레임워크는 두지 않기로 했다 - 레포 루트 CLAUDE.md 참고).
-- require 대상은 항상 문자열 리터럴로 명시한다 (동적 경로는 이 luau 빌드의 require 캐시에서
-- "could not reset to requiring context (ambiguous)" 오류를 일으킨다).
-- 새 스키마 타입을 추가하면 이 목록에도 동일한 순서로 추가할 것.
-- 스키마가 공통으로 기대는 내부 모듈(util 등) 테스트를 먼저 돌려, 실패 원인을 좁히기 쉽게 한다.

print("[test] Util")
require("./util")

print("[test] Kind")
require("./kind")

print("[test] Failure")
require("./failure")

print("[test] Any")
require("./schema/any")

print("[test] Boolean")
require("./schema/boolean")

print("[test] Nil")
require("./schema/nil")

print("[test] String")
require("./schema/string")

print("[test] Number")
require("./schema/number")

print("[test] Vector")
require("./schema/vector")

print("[test] Unsafe")
require("./schema/unsafe")

print("[test] Singleton")
require("./schema/singleton")

print("[test] Optional")
require("./schema/optional")

print("[test] Union")
require("./schema/union")

print("[test] Map")
require("./schema/map")

print("[test] Object")
require("./schema/json/object")

print("[test] Array")
require("./schema/json/array")

print("[test] Merge")
require("./schema/json/merge")

print("[test] Partial")
require("./schema/json/partial")

print("[test] Vector2")
require("./schema/roblox/vector2")

print("[test] Vector3")
require("./schema/roblox/vector3")

print("[test] CFrame")
require("./schema/roblox/cframe")

print("[test] Color3")
require("./schema/roblox/color3")

print("[test] ColorSequence")
require("./schema/roblox/colorSequence")

print("[test] ColorSequenceKeypoint")
require("./schema/roblox/colorSequenceKeypoint")

print("[test] NumberRange")
require("./schema/roblox/numberRange")

print("[test] NumberSequence")
require("./schema/roblox/numberSequence")

print("[test] NumberSequenceKeypoint")
require("./schema/roblox/numberSequenceKeypoint")

print("[test] Rect")
require("./schema/roblox/rect")

print("[test] Region3")
require("./schema/roblox/region3")

print("[test] UDim")
require("./schema/roblox/udim")

print("[test] UDim2")
require("./schema/roblox/udim2")

print("[test] DateTime")
require("./schema/roblox/dateTime")

print("[test] Instance")
require("./schema/roblox/instance")

print("[test] Enum")
require("./schema/roblox/enum")

print("[test] EnumItem")
require("./schema/roblox/enumItem")

-- 개별 타입 테스트가 모두 통과한 뒤에, 여러 타입을 가로지르는 테스트를 돌린다
print("[test] Nested")
require("./nested")

print("[test] LuauBuild")
require("./luauBuild")

print("all schema tests passed.")

-- Roblox Studio 에서는 test/studio/run.luau 가 이 파일을 ModuleScript 로 require 하는데, ModuleScript 는 값을
-- 정확히 하나 반환해야 하므로 반환값을 둔다 (luau CLI 로 직접 실행할 때는 영향 없음).
return true
