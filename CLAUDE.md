# CLAUDE.md

TBox 저장소(모노레포)에서 작업하는 에이전트를 위한 안내입니다.
패키지별 세부 아키텍처는 각 패키지 디렉터리의 `CLAUDE.md` 를 보세요 — 예:
`packages/tbox/CLAUDE.md`. 이 문서는 워크스페이스 전체에 적용되는 내용만 다룹니다.

## 프로젝트 개요

TBox 는 Roblox 엔진 언어인 **Luau** 용 스키마 라이브러리입니다. 핵심 원칙은 라이브러리를 가볍게
유지하는 것입니다 — 스키마 정의, 런타임 타입/제약 검사, 타입 문자열화(`schema:luau()`/`schema:format()`)만 제공하고,
직렬화나 압축, 네트워킹 같은 나머지는 별도 패키지로 분리합니다. Luau 의 `require` 는 모듈 전체를
불러오는 구조라 "타입만 가져오고 런타임 구현은 선택적으로 연동" 하는 것이 어렵기 때문에, 하나의 거대한
패키지 대신 **pesde 워크스페이스(모노레포)** 로 여러 개의 작은 패키지를 두는 구조를 택했습니다.

## 워크스페이스 구조

```
pesde.toml              워크스페이스 루트 매니페스트 (private = true, workspace_members = ["packages/*"])
packages/
  tbox/                 qwreey/tbox         — 핵심 스키마 라이브러리 (구현 완료)
  tbox_squish/          qwreey/tbox_squish  — buffer 압축 직렬화 (compile() + squishCodecs 어댑터, test/ 있음)
  tbox_remote/          qwreey/tbox_remote  — RemoteEvent/RemoteFunction 페이로드 검증 (define 맵, 크기 사전 검사, 요청 파이프라인, test/ 있음)
```

각 패키지는 독립된 `pesde.toml` 과 `src/` 를 가지는 **하나의 pesde 패키지**입니다. `test/` 는 세 패키지 모두에 있고, (Rojo 용) `default.project.json` 은 `packages/tbox` 에만 있습니다. `tbox_squish`, `tbox_remote` 는 `tbox` 를 워크스페이스 의존성으로 참조합니다.

```toml
# packages/tbox_squish/pesde.toml 발췌
[dependencies]
tbox = { workspace = "qwreey/tbox", version = "^" }
```

새 패키지를 추가할 땐 `packages/<name>/` 아래에 `pesde.toml` (`name = "qwreey/<name>"`,
`[target] environment = "roblox", lib = "src/init.luau", build_files = ["src"]`) 을 만들고
루트에서 `pesde install` 을 실행해 워크스페이스에 편입시키세요. 패키지 이름의 `<name>` 부분은
pesde 규칙상 **소문자, 숫자, `_` 만 허용**됩니다 (하이픈 불가) — 디렉터리명도 이에 맞춥니다.

## pesde 사용법

```bash
pesde install     # 저장소 루트에서. 워크스페이스 전체(모든 packages/*)의 의존성을 한 번에 해석/링크
```

- 도구 버전(pesde, luau, stylua, lute, darklua, luau-lsp)은 루트 `mise.toml` 로 고정합니다. 처음 한 번
  `mise trust && mise install` 을 실행하세요. pesde 는 mise 레지스트리에 없어 `github:pesde-pkg/pesde` 로
  고정하며, **mise 로 고정한 pesde 에 `pesde self-upgrade` 를 쓰지 마세요** (`~/.pesde/bin/pesde` 를 새로
  만들어 고정 버전을 가립니다). 버전은 `mise.toml` 에서 올립니다.

- `pesde.lock` (루트 + 각 패키지)은 커밋합니다. 재현 가능한 설치를 위한 잠금 파일입니다.
- `roblox_packages/`, `luau_packages/`, `lune_packages/` 는 `pesde install` 이 생성하는 설치 결과물이며
  `.gitignore` 에 등록되어 있습니다. 커밋하지 마세요.
- **scope 는 `qwreey`** 로 통일합니다 (개인 계정 기준, 아직 실제 registry 에 publish 하지 않았습니다).
  회사(Sol-s-Studio) 스코프가 필요해지면 별도 스코프로 동시 배포하는 방식을 고려 중이며, 지금 임의로
  스코프를 바꾸거나 추가하지 마세요.
- `pesde install` 은 매번 `not having a roblox_sync_config_generator script in the manifest might cause issues with
  linking` 경고를 냅니다 (tbox_squish, 그 dev 의존성, tbox_remote). Rojo sourcemap 생성 스크립트를 두지 않아서이며,
  설치와 링크는 정상입니다.
- `pesde install` 시 "failed to parse file to extract types" 라는 긴 ERROR 로그가 나온다면 pesde 0.7.3
  이하를 쓰고 있는 것입니다. 부가적인 타입 스텁 추출기가 `const` 문법을 못 읽어서였고 0.7.4 에서 고쳐졌습니다
  (`mise.toml` 의 고정 버전). 설치 자체는 그때도 정상이었습니다. `const` 를 `local` 로 바꿔서 없애려 하지
  마세요 — 코드 스타일 위반입니다.
- **알려진 이슈: 크로스 패키지 코드는 저장소에서 직접 실행할 수 없습니다.** `tbox_squish`, `tbox_remote` 처럼 다른
  워크스페이스 패키지를 실제 require 하는 코드는 제자리에서 실행/테스트할 수 없습니다 (우회: 아래 `mise run test-squish`, `test-remote`). pesde 가
  워크스페이스 의존성을 심볼릭 링크로 연결하는데, `luau` CLI 와 `lute`(1.0.0) 는 심볼릭 링크를 못 따라가고
  (`could not resolve child component`), `lune` 은 `const` 문법을 못 읽습니다(0.10.5 까지 확인). 그래서
  `mise run test-squish` 는 `src`/`test`/`roblox_packages` 를 링크를 풀어(`cp -rL`) 임시 디렉터리에 복사한 뒤 거기서
  돌립니다 (저장소의 링크는 건드리지 않음). 새 크로스 패키지 테스트도 같은 방식을 쓰세요.
  이 상태를 "고치려고" 코드 스타일을 바꾸지 마세요. 자세한 내용과 재현 방법은
  `packages/tbox_squish/CLAUDE.md` 의 "알려진 이슈" 절을 보세요. 워크스페이스 패키지의 파일을 지우면 의존하는 쪽의
  `roblox_packages/.pesde/.../tbox/` 에 그 파일의 끊긴 링크가 남아 `cp -rL` 이 실패하니 `pesde install --force` 로 다시 링크하세요.

## 코드 스타일 (모든 패키지 공통)

- **`const` 지역 선언**을 기본으로 씁니다. 재할당이 필요할 때만 `local` 을 씁니다.
- **명시적 타입 인자 호출** `f<<T>>(...)` 문법을 씁니다. new solver 의 추론 부작용을 피하기 위한
  의도적인 선택입니다.
- 팩토리 / 생성자 함수는 파스칼 케이스, 그 외 함수는 카멜 케이스입니다.
- **`--` 설명 주석은 한국어로 작성합니다.** 기존 파일의 밀도와 톤을 따르세요 (왜 그렇게 했는지를 적는 편). 리뷰 id 같은
  추적 번호는 본문이 아니라 `Ref: docs/code-review-2026-10-05.md A1-05` 꼬리로 붙입니다.
- **`---` 문서 주석은 영어로 작성합니다.** luau-lsp 가 호버와 자동완성에 띄우는 것은 선언 바로 위의 `---` 줄뿐이고, 그것을 보는
  사람은 라이브러리 사용자입니다. 다른 모듈이 부르는 함수에는 첫 줄 한 문장 요약(약 80자)을 두고, 설계 이유는 그 위의 `--`
  한국어 주석에 따로 둡니다 (`---` 블록 사이에 `--` 나 빈 줄이 끼면 문서가 끊깁니다).
- 에러 메시지 문자열은 영어, 소문자로 시작합니다. 예: `` `number too big. maximum allowed value is {schema.max}` ``
- `stylua.toml` 은 루트에 하나만 두고 전체 패키지에 재귀 적용합니다: `stylua packages`.
  **반드시 저장소 루트에서 실행하세요.** stylua 는 현재 디렉터리의 설정 파일만 찾기 때문에, 패키지
  디렉터리 안에서 돌리면 에러 없이 기본 설정(탭, Lua 문법)으로 포매팅됩니다.
- `.vscode/settings.json` (luau-lsp new solver 설정) 도 루트에서 워크스페이스 전체에 적용됩니다.
  Claude 세션의 luau-lsp 플러그인은 `.claude/settings.json` 의 `LUAU_LSP_PLATFORM=roblox` 로 Roblox 정의를 싣습니다
  (저장소 루트에 Rojo 프로젝트가 없어 자동 감지가 안 됨, 빠지면 Roblox 모듈에 `Unknown type 'Vector3'` 같은 거짓 진단).
- **위험: 설정이 적용되지 않은 stylua 는 `f<<T>>(...)` 를 망가뜨립니다.** 루트의 `stylua.toml`
  (`syntax = "Luau"`)이 적용되면 명시적 타입 인자 호출은 그대로 보존됩니다. 설정 없이 돌면(패키지 폴더 안에서 실행 등)
  `<<`/`>>` 를 시프트 연산자로 읽어 인자 하나짜리 호출을 **exit code 0 으로 조용히**
  `Type.Unsafe << number >> {...}` 처럼 바꾸고, 인자가 여럿이면 파싱 에러를 냅니다 (stylua 2.5.2).
  그러니 반드시 루트에서 `mise run format` 으로 돌리세요. 이 문제를 "고치려고" `f<<T>>` 문법을 바꾸지 마세요.

패키지별 타입 네이밍 규칙(`T` 접두사 등)이나 아키텍처는 해당 패키지의 `CLAUDE.md` 를 보세요.

### require 경로 규칙 — `init.luau` 는 "자기가 들어있는 폴더" 입니다

Luau 의 require-by-string 은 `init.luau` 를 **그 파일이 들어있는 디렉터리 그 자체**로 취급합니다.
그래서 `init.luau` 안에서의 상대 경로는 다른 파일과 기준이 다릅니다. `packages/<pkg>/src/init.luau`
기준으로:

| 표기 | 가리키는 곳 |
| --- | --- |
| `@self/types` | `packages/<pkg>/src/types.luau` (init.luau 의 **형제**, 즉 자기 아래 요소) |
| `./roblox_packages/tbox` | `packages/<pkg>/roblox_packages/tbox.luau` (init.luau 가 든 폴더의 **형제**) |
| `../foo` | `packages/foo` — 패키지 바깥. **거의 항상 버그입니다.** |

- **워크스페이스/pesde 의존성은 항상 `require("./roblox_packages/<name>")` 로 씁니다.**
  `require("../roblox_packages/<name>")` 는 `packages/roblox_packages/...` 를 찾게 되어 실패합니다
  (실제로 `packages/tbox_squish/src/init.luau` 가 이 실수로 깨져 있었습니다).
- **자기 패키지 내부 모듈은 `@self/...`** 로 씁니다 (`packages/tbox/src/init.luau` 가 올바른 예시).
- `init.luau` **가 아닌** 파일(`src/schema/*.luau`, `test/*.luau` 등)은 평범한 "파일이 있는 디렉터리
  기준" 상대 경로입니다. 즉 `src/schema/number.luau` 의 `require("../kind")` 는 맞는 코드이니
  일괄 치환하지 마세요. 이 규칙은 **오직 `init.luau` 에만** 특별하게 적용됩니다.
- 워크스페이스 간 require 는 심볼릭 링크 문제로 제자리에서 실행 검증이 불가능합니다
  (`packages/tbox_squish/CLAUDE.md` 의 "알려진 이슈" 절). `tbox_squish` 는 `mise run test-squish` 가 실제 require 를
  돌리므로 경로가 틀리면 거기서 걸립니다 (`tbox_remote` 는 `mise run test-remote`). CLI 에서 실행되지 않는 코드(`tbox_remote` 의
  Roblox 바인딩 `src/server.luau`, `src/client.luau`)는 **눈으로 검토해야 합니다.** 규칙 자체를 확인하고 싶으면 스크래치 디렉터리에 `pkg/src/init.luau` +
  `pkg/roblox_packages/x.luau` 를 만들어 `luau` 로 직접 돌려보면 즉시 재현됩니다.

## 실행 / 검증

정식 테스트 프레임워크는 없습니다. 각 패키지의 `test/` 디렉터리(`test/run.luau` 진입점 +
`test/schema/*.luau` 가 `src/schema/*` 를 1:1로 미러링)가 실행 가능한 문서 겸 스모크 테스트입니다.
실패하면 어서션이 그냥 `error()` 로 중단시킵니다 (`packages/tbox/test/helper.luau` 참고) — 별도 테스트 프레임워크를 억지로 두지 않았습니다.

```bash
mise run check           # 커밋 전 전체 검사: 아래 test + test-squish + test-remote + analyze + analyze-remote + format-check
mise run test            # packages/tbox 스위트를 luau 와 lute 양쪽에서 실행
mise run test-squish     # packages/tbox_squish 스위트 (링크를 풀어 복사한 임시 디렉터리에서, pesde install 필요)
mise run test-remote     # packages/tbox_remote 스위트 (test-squish 와 같은 방식)
mise run analyze         # luau-lsp 정적 분석: src 무에러 + test/static 정적 타입 회귀 테스트
mise run analyze-remote  # packages/tbox_remote 의 같은 분석 (define 맵의 엔드포인트 타입)
mise run format-check    # stylua --check packages (고칠 땐 mise run format, 이후 f<<T>> diff 확인)
luau packages/tbox/test/run.luau   # mise 없이 직접 실행할 때
```

- 테스트는 pesde 의 `[scripts]` 를 쓰지 않습니다. `pesde run` 은 스크립트를 Lune 같은 엔진으로 실행하는데,
  Lune 은 `const` 를 못 읽어 브릿지 스크립트가 필요했고, pesde 가 엔진을 `~/.pesde/bin` 에서 **PATH 로**
  찾기 때문에(`execvp`) 그 경로를 PATH 에 넣지 않으면 `failed to replace process` 로 패닉했습니다. 그래서
  `mise.toml` 의 task 로 `luau` 와 `lute` 를 직접 실행합니다 (다른 Luau 프로젝트들도 같은 방식입니다).
- `lute`(1.0.0)는 `const` 를 파싱하므로 `fs`/`process` 가 필요한 도구 스크립트(`packages/tbox/scripts/*.luau`)는
  Lute 로 작성합니다. Lute 에는 전역 `loadstring` 이 없어서, 테스트는 소스 컴파일을 `Helper.loadChunk` 로
  거칩니다 (`@lute/luau` 로 대체).
- **테스트 엔트리 파일을 `init.luau` 로 이름 짓지 마세요.** 위 require 경로 규칙대로 `test/init.luau` 는
  `test/` 폴더 자체로 취급되어, 그 안의 상대 경로가 한 단계 위(패키지 루트) 기준이 됩니다. 다른 테스트 파일과 같은
  `require("../src")` 가 `could not resolve child component "src"` 로 실패합니다.
  `test/run.luau` 처럼 다른 이름을 쓰세요.
- 패키지를 추가/수정하면 `test/schema/` 아래에 대응 파일을 추가/갱신하고 `test/run.luau` 의
  require 목록에도 반영하세요 (`packages/tbox` 는 `test/luauBuild.luau` 의 `samples` 에도). require 대상은 항상 문자열 리터럴로 적습니다 (동적 경로는
  `could not reset to requiring context (ambiguous)` 같은 오류를 유발할 수 있습니다).

### 중요: 실행 환경은 Roblox 가 아닙니다

`luau` CLI 에는 `Vector3`, `CFrame`, `Color3` 등 Roblox 전역이 **존재하지 않습니다.** Roblox 데이터타입을
다루는 모듈은 로드 시점에 Roblox 전역을 절대 참조하면 안 되고, 런타임 판별은 오직
`typeof(value) == "Vector3"` 같은 문자열 비교로만 해야 합니다. 자세한 내용은
`packages/tbox/RobloxApi.md`, `packages/tbox/CLAUDE.md` 를 보세요.

## 저장소 상태에 대한 참고

- git remote 는 현재 `Sol-s-Studio/tbox` (조직 레포) 입니다. 추후 개인 계정으로 옮겨 개발하고,
  조직 레포는 안정화된 변경만 반영하는 방식으로 분리할 계획입니다 — `pesde.toml` 의 `repository` 필드나
  git remote 를 임의로 바꾸지 마세요.
- 라이선스는 MIT 입니다. 루트와 각 패키지 디렉터리에 `LICENSE` 파일이 있고, 각 패키지 `pesde.toml` 에
  `license = "MIT"` 가 설정되어 있습니다.

### 인수인계 메모 (단일 플랫 패키지 → pesde 모노레포 전환)

원래 플랫 구조(저장소 루트에 `src/`, `test.luau` 등)였던 이 저장소를 지금의 `packages/tbox`,
`packages/tbox_squish`, `packages/tbox_remote` 워크스페이스 구조로 옮기고, `tbox_squish` 의
`compile()` 을 실제로 구현했습니다. 이 전환은 `ef7b0e2` 로 커밋되었습니다 (사용자의 별개 작업이던
`packages/tbox/src/schema/json/array.luau` 의 `numericIndexOnly` 옵션 제거도 같은 커밋에 들어 있습니다).
그 뒤의 `packages/tbox` 테스트 보강은 끝나 인수인계 파일(`test-todo.md`)은 지웠고, 남은 계획은 `packages/tbox/TODO.md` 에 있습니다.

- `packages/tbox_squish/src/init.luau` 의 `compile()` 은 `Number`/`String`/`Boolean`/`Singleton`/
  `Optional`/`Array`/`Object`/`Merge`/`Union`/`Map` 을 지원하는 실제 구현입니다. `Any`/`Nil`/`Unsafe`/
  `Vector`/Roblox 데이터타입은 아직 미지원(TODO, compile 시점 error). 설계 근거와 최근 리팩터
  (컨테이너는 주입된 `record`/`array`/`map`/`optional` 합성 빌더에 위임, `Union` 만 태그+payload 직접
  처리, `Squish.variant` 를 쓸 수 없는 이유)는 `packages/tbox_squish/CLAUDE.md` 를 보세요.
- `packages/tbox_remote` 는 `docs/remote-design.md` 대로 구현되었습니다 (명세, 크기 사전 검사, 서버 파이프라인은 `mise run
  test-remote` 로 검증, Roblox 바인딩은 Play 모드 실측으로 확인, `packages/tbox_remote/CLAUDE.md` "Studio 실측"). 구조는 같은
  파일을 보세요.
- 워크스페이스 간 실제 `require` 는 제자리에서 실행할 수 없어서(위 "알려진 이슈"), `tbox_squish` 의 `compile()` 과
  `squishCodecs` 는 `mise run test-squish`(링크를 풀어 복사한 임시 디렉터리에서 실행)로 검증합니다.

## 작업 방식

- 테스트를 쓰다 찾은 src 버그는 기록만 하지 말고 회귀 테스트와 함께 바로 고칩니다.
- 끝난 항목마다 `mise run check` 를 통과시킨 뒤 main 에 따로 커밋합니다. push 는 하지 않습니다.
- 물어볼 것은 작업 항목을 시작할 때 한 번에 묻고, 그 뒤로는 권장안으로 진행해서 끝에 보고합니다.
- 서브에이전트는 동시에 3개까지, sonnet/opus 만, 아껴서 씁니다. 다른 모델 계열(agy, codex)은 qwreey-delegate 플러그인으로만 부르고
  모든 주장을 직접 검증합니다.
- 나중에 breaking change 를 부를 수 있는 기능(예: 스키마 hydration)은 종이 설계를 먼저 하고, 지금 모양을 정해야 하는 부분만
  구현합니다. 나머지는 나중에 덧붙이는 로직으로 둡니다 (`docs/hydration-design.md` 가 그 예).

## 하지 말 것

- `Default`, `Never`, `Intersect` 타입을 추가하지 마세요 (의도적으로 제외됨, 이유는
  `packages/tbox/README.md` 참고). 객체 합성이 필요하면 `TMerge` 를 씁니다.
- `.trash/` 는 gitignore 된 폐기 코드 보관소입니다. 참고만 하고 수정하지 마세요.
- 워크스페이스 밖(저장소 루트)에 `src/`, `test/` 등을 다시 만들지 마세요 — 모든 실제 구현은
  `packages/<name>/` 아래에 있어야 합니다.
