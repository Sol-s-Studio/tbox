# test-todo.md — `packages/tbox` 테스트 작업 인수인계

이 문서는 `/clear` 이후 후속 에이전트가 이어받을 수 있도록, `packages/tbox` 테스트 스위트 작업의
현재 상태와 남은 일을 정리한 것입니다. 작업 배경/설계 결정은 `packages/tbox/CLAUDE.md` 의
"실행 / 검증" 절에도 반영되어 있으니 먼저 그쪽을 읽으세요. 이 파일은 다 끝나면 지워도 됩니다.

## 현재 상태: 2차 완료, 전부 통과

`test.luau` (단일 파일) 를 `src/schema/` 구조를 1:1로 미러링하는 `test/` 디렉터리로 쪼갰고,
`src/schema/` 아래 **모든 리프 파일(31개)에 대응하는 테스트가 존재하며 전부 통과**합니다.

```bash
luau test/run.luau     # 직접 실행
mise run test          # luau 와 lute 양쪽에서 실행 (저장소 루트 mise.toml)
```

둘 다 마지막 줄에 `all schema tests passed.` 가 나오면 정상입니다. 실패하면 `error()` 로 그 자리에서
중단되고 어떤 파일의 어떤 어서션인지 스택트레이스에 나옵니다.

### 구조

```
test/
  run.luau            진입점. 문자열 리터럴로 아래 파일들을 순서대로 require
  helper.luau         expectOk/expectFail/expectError/expectEqual/expectTrue/expectParsableType (실패 시 error())
  util.luau           src/util.luau 단위 테스트 (loadstring 으로 실제 파서와 교차 검증)
  base.luau           src/base.luau 단위 테스트 (SchemaFactory, TypeDefFactory 기본 훅)
  registry.luau       src/registry.luau 단위 테스트 (네임스페이스 격리, 조회 실패, 재귀 한계)
  nested.luau         컨테이너 여러 단계 중첩: 출력, 에러 들여쓰기 누적, canBeNil/union 분기 전달
  luauBuild.luau      등록된 모든 타입의 luauBuild 결과가 실제로 파싱되는지 (+ 샘플 커버리지 검사)
  static/             정적 타입(Static<>) 회귀 테스트. mise run analyze 가 luau-lsp 로 분석만 함
  schema/             src/schema/ 를 1:1로 미러링 (any, boolean, number, string, union, map, ...)
    json/             object, array, merge
    roblox/            vector2, vector3, cframe, color3, ... (17개, RobloxApi.md 목록과 동일)
scripts/
  studio-bundle.luau  Roblox Studio 에서 돌릴 테스트 청크 생성 (Lute, darklua 사용)
```

## 이 세션에서 발견한 것 (반드시 읽을 것)

1. **`src/schema/vector.luau` 버그를 발견해서 고쳤습니다.** `Vector()` 팩토리가 세 번째 인자로
   빈 테이블 `{}` 을 넘겨서 `min`/`max`/`minMagnitude`/`maxMagnitude` 옵션이 스키마에 전혀
   반영되지 않고 있었습니다 (제약 검사가 항상 통과). 다른 스키마들과 동일한 패턴으로 고쳤고
   `test/schema/vector.luau` 가 이 회귀를 잡아냅니다.
2. **테스트 엔트리 파일을 `init.luau` 로 이름 지으면 안 됩니다.** 이 환경의 `luau` 는 `init.luau`
   를 디렉터리 인덱스로 특별 취급해서, `src/init.luau` 와 이름이 겹치면
   `could not reset to requiring context (ambiguous)` 오류가 납니다. 그래서 진입점 이름이
   `test/run.luau` 입니다 — 다시 `init.luau` 로 바꾸지 마세요.
3. **stylua 가 `f<<T>>(...)` 명시적 타입 인자 호출 문법을 이해하지 못합니다.** `<<`/`>>` 를
   시프트 연산자로 오해하고, 뒤 토큰이 우연히 시프트 식으로 파싱되면 **에러 없이 조용히** 코드를
   깨뜨립니다 (`Type.Unsafe<<number>>({...})` → `Type.Unsafe << number >> {...}` 로 재작성해버림).
   실제로 `test/schema/unsafe.luau` 가 이렇게 한 번 깨졌다가 diff 로 잡아서 고쳤습니다. `<<>>` 를
   쓰는 파일에 stylua 를 돌린 뒤에는 **반드시 diff 를 눈으로 확인**하세요. 자세한 내용은 루트
   `CLAUDE.md` "코드 스타일" 절에 경고로 남겨뒀습니다.
4. **`Instance`/`EnumItem` 의 클래스·Enum 판별 분기는 mock 으로 테스트할 수 없습니다.**
   `runtimeTypeChecker` 안에서 `typeof(value) == "Instance"` (또는 `"EnumItem"`) 를 먼저 확인하는데,
   mock 테이블의 `typeof` 는 항상 `"table"` 이라 이 분기엔 절대 도달할 수 없습니다. 그래서
   `test/schema/roblox/instance.luau`, `enumItem.luau` 는 이 부분을 의도적으로 테스트하지 않고
   주석으로 이유를 남겼습니다. "커버리지 채우려고" mock 을 억지로 만들지 마세요 — 안 됩니다.

## 2차 세션(2026-09-30)에서 발견하고 고친 것

1. `Util.escapeLuauString` 이 NUL 등 제어문자를 이스케이프하지 않아, NUL 이 든 싱글톤/키의
   `luauBuild` 결과가 파싱되지 않았습니다. 이제 `\a\b\f\n\r\t\v` 는 이름 있는 이스케이프로,
   나머지 제어문자는 세 자리 `\ddd` 로 이스케이프합니다.
2. `TObject`/`TMerge` 의 `luauBuild`/`format` 이 props 해시 순회 순서를 그대로 써서, 필드 순서가
   환경(Luau 버전, Roblox vs CLI)마다 달라질 수 있었습니다. 이제 키를 정렬해 출력합니다 (`tostring`
   기준 비교 — `any` 로 숫자 키가 섞여도 정렬 중에 터지지 않도록. 독립 리뷰에서 잡은 회귀입니다).
3. `Type.Union(Type.Tuple())` (멤버 0개) 는 `luauBuild` 가 빈 문자열을 냈습니다. 의미상 never 인데
   Never 는 의도적으로 제외된 개념이라, 사용자 결정에 따라 이제 생성 시점에 에러를 냅니다.
4. Luau 는 테이블 타입 프로퍼티 이름에 NUL 을 (이스케이프해도) 허용하지 않습니다. 그런 키를 가진
   `TObject` 의 `luauBuild` 는 이제 명확한 에러를 냅니다.
5. `vaild` 오타를 `valid` 로 고쳤습니다 — 공개 옵션 `TString.validUtf8Only` 포함 (breaking).
6. stylua 는 현재 디렉터리의 `stylua.toml` 만 찾습니다. 패키지 안에서 돌려서 `test/`, `scripts/` 가
   기본 설정(탭)으로 포매팅돼 있던 것을 루트 설정으로 복구했습니다.
7. pesde 0.7 은 스크립트에 런타임 명시가 필요해 `pesde run test` 가 깨져 있었습니다. 결국 pesde 의
   `[scripts]` 와 Lune 브릿지를 없애고, 루트 `mise.toml` 로 도구를 고정한 뒤 `mise run test` 가 luau 와
   lute 로 직접 실행하도록 바꿨습니다 (Lute 1.0 은 `const` 를 읽음).
8. Roblox Studio 실환경 검증(`test/studio/`)에서 `TVector` 가 Roblox 의 vector(typeof "Vector3")를 거부하던
   것, `Region3.maxVolume` 이 뒤집힌 영역(음수 Size)을 통과시키던 것, float32 로 저장되는 필드가 숫자 경계와
   어긋나던 것을 찾아 고쳤습니다. 관찰한 엔진 동작은 `RobloxApi.md` 4절.

고치지 않고 남겨둔 것:

- 여러 필드/요소가 동시에 실패할 때 **어느 것이 에러로 보고될지는 순회 순서에 달려 있습니다**
  (Object 의 값 순회, 필수 필드 누락, Array/Map 요소). 런타임 검사는 union 분기 선택에도 쓰이는
  hot path 라 정렬하지 않았습니다. 테스트는 실패 지점이 하나뿐인 값으로 작성하세요.
- ~~`StaticTuple ... unsupported type pack type` 은 luau-analyze 의 fflag 노이즈~~ — **틀린 설명이었습니다.**
  `Type.Tuple(...)` 의 마지막 인자가 함수 호출이면 Union/Merge 의 Static 이 실제로 풀리지 않는 결함입니다
  (리뷰 A4-01). 정적 타입은 이제 `mise run analyze`(luau-lsp + Roblox 정의)로 검사하며, 이 결함은
  `test/static/static.luau` 의 "알려진 문제" 에 고정돼 있습니다.

독립 리뷰에서 나왔지만 이번 범위 밖이라 남겨둔 것 (모두 이 작업 이전부터 있던 동작):

- 숫자 등 문자열/불리언이 아닌 `Singleton` 은 `luauBuild` 가 `unknown` 을 냅니다 (Luau 에 숫자 싱글톤
  타입이 없음). `Instance` 의 클래스명과 `Unsafe` 의 `luauType` 은 사용자 입력을 그대로 출력합니다.
- `TObject` 의 `inspectInner` 는 여전히 해시 순서로 돌려줍니다 (지금은 문자열화하는 곳이 없음).

## 남은 일 (우선순위 순)

- [x] **`src/util.luau` 직접 단위 테스트** — `test/util.luau` 추가. 생성된 소스를 `loadstring` 으로
      실제 Luau 파서에 넣어 교차 검증합니다. 이 과정에서 `escapeLuauString` 이 NUL 등 제어문자를
      이스케이프하지 않아 `luauBuild` 가 파싱 불가능한 타입을 내던 버그를 찾아 고쳤습니다.
- [x] **`src/registry.luau` 직접 단위 테스트** — `test/registry.luau` (+ `src/base.luau` 용
      `test/base.luau`) 추가. clone/registerType 격리, 조회 실패 에러, "재귀는 항상 기본 네임스페이스"
      한계를 고정했습니다. 조회 실패 에러 메시지를 코드 스타일에 맞게 소문자 시작으로 바꿨습니다.
- [x] **컨테이너 타입의 더 깊은 중첩 케이스** — `test/nested.luau` 추가. 들여쓰기 누적(12단계까지),
      union 속 union, canBeNil 전달, union 분기 선택과 Object 의 모르는 필드 처리(타입 검사에서 거부)의 상호작용을 고정했습니다.
      함께 `test/luauBuild.luau` 로 모든 타입의 출력이 파싱되는지 검사합니다.
- [x] **Roblox 실환경 검증** — `test/studio/` 로 mock 시나리오를 실제 Roblox 값으로 다시 돌립니다 (Studio MCP,
      `mise run studio-bundle -- <part>`). 세 파트 모두 통과했고, 찾은 src 버그는 위 8번처럼 고쳤습니다.
- [ ] **`packages/tbox_squish`, `packages/tbox_remote` 에는 테스트가 아예 없습니다.** 이번 작업
      범위 밖입니다 (`tbox_squish` 는 `compile()` 이 막 구현됨, `tbox_remote` 는 스캐폴드만 존재 —
      루트 `CLAUDE.md` "인수인계 메모" 참고). `tbox_squish` 부터 이 `test/` 구조를 참고해서 시작하면
      될 것 같습니다. 단, 루트 CLAUDE.md 의 "로컬 크로스 패키지 테스트가 막혀 있습니다" 이슈부터
      확인하세요 (워크스페이스 심볼릭 링크를 `luau`/`lute` 가 못 따라가고 `lune` 은 `const` 를 못 읽음).
      `~/Projects/quad` 의 `scripts/relink.sh` (링크를 복사본으로 바꾸는 방식)가 참고할 만합니다.
- [ ] (선택) CI 연동. 지금은 사람이 `mise run test` 를 수동으로 돌려야 합니다. GitHub Actions 등에
      아직 연결 안 되어 있습니다 — 필요하면 `luau`/`pesde` 설치 스텝부터 고민해야 합니다.

## 참고

- 새 스키마 타입을 추가하면 `test/luauBuild.luau` 의 `samples` 에도 추가하세요. 빠뜨리면 그 파일의
  커버리지 검사가 실패합니다.
- `test/run.luau` 에 새 스키마 타입을 추가할 땐 `require` 대상을 항상 문자열 **리터럴**로 쓰세요.
  동적 경로(테이블에 경로를 담고 루프 도는 방식)도 시도해봤는데 "ambiguous" 오류가 나서 리터럴
  나열 방식으로 되돌렸습니다.
- 새 Roblox 타입을 추가하면: 타입 빌드(`luauBuild`/`format`) + 음성 경로(`runtimeTypeCheck(schema, 123)`)
  는 `Type` 네임스페이스로, 제약 검사는 `require("../../../src/schema/roblox/<name>")` 로 모듈을
  직접 가져와 `Def.runtimeConstraintChecker(schema, mock)` 로 확인하세요 (`test/schema/roblox/*.luau`
  아무 파일이나 참고).
