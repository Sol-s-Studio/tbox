# TODO (packages/tbox)

`packages/tbox` 의 남은 계획입니다. 끝난 항목은 지웁니다 (경위는 git log 와 `docs/` 의 설계 문서에 있음).

- [ ] 값만 나열하는 열거 편의 팩토리 (`Type.Literals("a", "b")` 같은 것. `Type.Enum` 은 Roblox Enum 스키마라 이름은 따로).
      지금은 `Union(Pack(Singleton("a" :: "a"), (Singleton("b" :: "b"))))` 로 충분하고(`RobloxApi.md` 2절,
      `docs/error-path-design.md` "범위 밖"), 정적 타입이 `T...` 에서 리터럴을 유지하는지가 열려 있음.
- [ ] Pack 괄호 규칙(A4-01) 감시: 지금 규칙을 유지하기로 함 (desk Q32). 배열 꼴은 채택 안 함, 인자 수별 오버로드는 준비된 대안 (`docs/union-array-api.md`).
      업스트림 luau#2386 이 고쳐지면 `test/static/static.luau` 의 A4-01 줄이 실패하니 그때 규칙을 지운다.
- [ ] Studio: `color` 옵션(`91263a8`)의 Studio 테스트(`test/studio/roblox/colorSequence*.luau`)를 tbox-test 에서 돌리고,
      엔진이 키포인트 색(Value)을 0~1 로 클램프하는지 재서 `RobloxApi.md` 에 적는다. 타입 단계는 CLI 에서 닿지 않아 아직 실행된 적 없음.
- [ ] CI: 지금은 `mise run check` 를 사람이 돌림. GitHub Actions 라면 mise 설치와 `pesde install` 스텝부터.
