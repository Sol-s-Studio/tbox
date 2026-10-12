--!strict

-- tbox_squish 테스트 진입점. 저장소 루트에서 `mise run test-squish` 로 실행한다 (test/helper.luau 머리말 참고).
-- 파일 이름을 init.luau 로 짓지 말 것 (저장소 루트 CLAUDE.md).

print("[test-squish] compile + squishCodecs round trip")
require("./roundtrip")

print("[test-squish] compile errors")
require("./errors")

print("all tbox_squish tests passed.")
