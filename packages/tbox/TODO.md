# TODO (packages/tbox)

`packages/tbox` 의 남은 계획입니다. 끝난 항목은 지웁니다 (경위는 git log 와 `docs/` 의 설계 문서에 있음).

- [ ] TString `pattern` 옵션: Lua 패턴(`string.match`, 앵커 없음)으로 내용을 제한. Instance 의 `namePattern` 과 같은 규칙
      (팩토리에서 빈 문자열로 한 번 돌려 거르고, 검사 중 터지는 패턴은 pcall 로 제약 실패). Luau 에 정규식은 없음.
- [ ] TString 글자 수(utf8.len, 코드포인트) 제한 옵션. `minBytes`/`maxBytes` 와 다른 이름(`minChars` 등)으로. 잘못된 UTF-8 이면
      utf8.len 이 nil 이라 `validUtf8Only` 와의 관계를 정해야 함. 조합형 자모, ZWJ 이모지는 보이는 1글자가 여러 코드포인트.
- [ ] 값만 나열하는 열거 편의 팩토리 (`Type.Literals("a", "b")` 같은 것. `Type.Enum` 은 Roblox Enum 스키마라 이름은 따로).
      지금은 `Union(Pack(Singleton("a" :: "a"), (Singleton("b" :: "b"))))` 로 충분하고(`RobloxApi.md` 2절,
      `docs/error-path-design.md` "범위 밖"), 정적 타입이 `T...` 에서 리터럴을 유지하는지가 열려 있음.
- [ ] Union/Merge 의 배열 API 실험 (`Type.Union({ a, b })`): Pack 의 마지막 인자를 괄호로 감싸는 우회(A4-01)를 없앨 수 있는지.
      `docs/code-review-2026-10-05.md` 결정 5.
- [ ] ColorSequence/ColorSequenceKeypoint 의 Color3 값 제약 옵션 (리뷰 B4-01).
- [ ] CI: 지금은 `mise run check` 를 사람이 돌림. GitHub Actions 라면 mise 설치와 `pesde install` 스텝부터.
