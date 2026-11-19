# tbox - 외부 모델(Gemini `agy`, OpenAI `codex`)용 진입점

<!-- 이 파일은 지식을 담지 않고 원본을 가리키기만 한다. 결정이나 구조를 여기 다시 적으면 낡는다. 6KB 이하로 유지.
     역할과 보고 규칙(실측/추정 구분, 제안은 결정이 아님)은 delegate 스킬이 실행마다 붙이므로 여기 적지 않는다. -->

TBox 는 Luau 용 스키마 라이브러리(pesde 모노레포)입니다. 주 작업자는 Claude 세션이고, 당신은 좁은 질문에 다른 시각을 주려고 불렸습니다.

## 원본 - 판단 기준은 이것뿐

이 파일과 다르면 아래가 이깁니다.

- `CLAUDE.md` (워크스페이스 공통: 코드 스타일, require 경로 규칙, 실행 환경), `packages/<pkg>/CLAUDE.md` (패키지 아키텍처)
- 설계 문서: `docs/` (`api-normalization.md`, `redesign-precedents.md`, `error-path-design.md`, `hydration-design.md`)
- Luau 공통 지식(읽기 전용): `/code/Projects/qwreey-harness/packs/luau-kb/AGENTS.md`

## 이미 알려진 것 - 다시 올리지 말 것

- 리뷰 원장: `docs/code-review-2026-10-05.md` (항목 번호 `A4-01`, Gemini 차수별 `HOLE-01` 등과 판정 표, 결정 1~11)
- 답을 기다리는 질문: `.claude/plan/decisions/`. 답한 결정: `.claude/archive/plan/decisions/`
- 알려진 한계: `packages/tbox/CLAUDE.md` 의 "알려진 이슈", `packages/tbox/test/static/static.luau` 의 "알려진 문제"
- 의도적으로 없는 것: `Default`/`Never`/`Intersect` 타입 (`packages/tbox/README.md`)

## 검사

판정은 exit code 입니다. mise 는 쓸 수 없고 고정 버전 도구(`luau`, `lute`, `luau-lsp`, `stylua`)가 PATH 에 있습니다.
- 런타임 테스트: `luau packages/tbox/test/run.luau` (마지막 줄 `all schema tests passed.`)
- 정적 분석: `cd packages/tbox && lute run scripts/analyze.luau` (`static analysis passed.`)
- 포맷: 저장소 루트에서 `stylua --check packages` (패키지 폴더 안에서 돌리면 설정이 안 적용되어 `f<<T>>` 가 망가짐)
- 프로브는 `packages/tbox/test/` 아래에 두고 상대 경로로 require 합니다 (예: `require("../src")`).

## 저장소 고유 주의

- luau CLI 에는 Roblox 전역(`Vector3` 등)이 없습니다. Roblox 스키마는 `test/schema/roblox/*.luau` 처럼 mock 테이블로 확인하고,
  실제 Roblox 값에 대한 주장은 "추정"으로 표시합니다.
- `tbox_squish` 는 워크스페이스 심볼릭 링크를 luau/lute 가 못 따라가 제자리에서 실행할 수 없습니다. 돌리려면 `mise.toml` 의
  `test-squish` 처럼 `src test roblox_packages` 를 `cp -rL` 로 임시 폴더에 복사해 `luau <그 폴더>/test/run.luau` 를 실행합니다.
- `.trash/` 는 폐기 코드 보관소입니다. 근거로 쓰지 마세요.
