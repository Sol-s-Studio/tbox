--!strict

-- tbox_remote 테스트 진입점. 저장소 루트에서 `mise run test-remote` 로 실행한다 (test/helper.luau 머리말 참고).
-- 파일 이름을 init.luau 로 짓지 말 것 (저장소 루트 CLAUDE.md). 바인딩(server, client)은 Roblox 인스턴스가 필요해 여기서
-- 실행하지 않는다. 공개 모듈을 require 해서 Roblox 전역 없이 로드되는지만 본다.

print("[test-remote] limits (Remote.measure)")
require("./limits")

print("[test-remote] spec (Event, Function, define, luau)")
require("./spec")

print("[test-remote] pipeline")
require("./pipeline")

print("all tbox_remote tests passed.")
