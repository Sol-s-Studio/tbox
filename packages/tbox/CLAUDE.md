# CLAUDE.md (packages/tbox)

`packages/tbox` (pesde 이름 `qwreey/tbox`) 에서 작업하는 에이전트를 위한 안내입니다.
워크스페이스 전체에 적용되는 규칙(코드 스타일, pesde 사용법 등)은 저장소 루트의 `CLAUDE.md` 를 먼저 보세요.
이 문서는 `tbox` 패키지 고유의 내용만 다룹니다.

## 프로젝트 개요

TBox 는 Roblox 엔진 언어인 **Luau** 용 스키마 라이브러리로, TypeScript 생태계의
[TypeBox](https://github.com/sinclairzx81/typebox) 와 같은 역할을 합니다. 스키마 객체 하나로 네 가지를 얻습니다.

1. **정적 Luau 타입** — `Type.Static<typeof(schema)>` 로 컴파일 타임 타입을 추출
2. **런타임 타입 검사** — `schema:checkType(value)`
3. **런타임 제약 검사** — `schema:checkConstraints(value)` (min/max/length 등). 둘을 순서대로 도는 `schema:check(value)`
4. **문자열화** — `schema:luau()` (Luau 타입 소스), `schema:format()` / `tostring(schema)` (사람이 읽는 형태)

TBox 는 **시리얼라이저가 아닙니다.** 값을 변환하거나 기본값을 채우지 않으며, 입력 타입과 출력 타입이
항상 동일합니다. (`README.md` 의 "Why x is not exist?" 참고 — 그래서 `Default`, `Never`, `Intersect` 가 없습니다.)

## 실행 / 검증

```bash
mise run test               # (어디서든) luau test/run.luau + lute run test/run.luau
luau test/run.luau          # 이 패키지 디렉터리에서 직접 실행
mise run format             # 포매팅. stylua 를 직접 쓸 땐 반드시 저장소 루트에서 (아래 참고)
```

- stylua 는 현재 디렉터리의 `stylua.toml` 만 찾습니다. 이 패키지 디렉터리에서 `stylua src test` 를 돌리면
  루트 설정(Luau 문법, 120컬럼, 스페이스 4칸)이 아니라 **기본 설정(탭, Lua 문법)이 조용히 적용됩니다.**
  실제로 `test/`, `scripts/` 가 이렇게 탭으로 포매팅돼 있었습니다. 항상 저장소 루트에서 실행하세요.
- 정식 테스트 프레임워크는 없습니다. `test/schema/*.luau` 가 `src/schema/*` 를 1:1로 미러링하는
  실행 가능한 문서 역할을 하며, `test/helper.luau` 의 `expectOk`/`expectFail`/`expectError`/`expectEqual`/
  `expectTrue`/`expectParsableType` 로 기대값을 확인합니다. 불일치하면 그 자리에서 `error()` 로 중단됩니다.
  그 밖에 `test/util.luau`, `kind.luau` 는 내부 모듈 단위 테스트, `test/nested.luau` 는
  컨테이너 중첩, `test/luauBuild.luau` 는 모든 타입의 `luauBuild` 결과가 실제로 파싱되는지를 봅니다.
  **새 스키마 타입을 추가하면 `test/schema/` 에 대응 파일을 추가하고 `test/run.luau` 의 require 목록과
  `test/luauBuild.luau` 의 `samples` 에도 반영하세요** (samples 에 빠진 등록 타입이 있으면 실패합니다).
- `test/run.luau` 를 `init.luau` 로 이름 짓지 마세요 — `test/init.luau` 안의 상대 경로는 패키지 루트 기준이 되어
  `require("../src")` 가 실패합니다 (저장소 루트 CLAUDE.md 참고).
- **정적 타입**은 `test/static/*.luau` 가 회귀 테스트입니다 (실행하지 않고 `mise run analyze` 가 luau-lsp 로 분석만 함).
  맞는 값과 틀린 값을 짝으로 쓰고, 타입 에러가 나야 하는 줄은 줄 끝에 `--! expect-error` 를 붙입니다. 표시한 줄에
  에러가 없거나 표시하지 않은 줄에 에러가 나면 실패합니다. src 는 에러가 하나도 없어야 합니다. 아직 고치지 않은
  정적 결함은 "알려진 문제" 절에 같은 표시로 고정해 두었습니다 — 고치면 그 줄이 실패하니 표시를 지우세요.
  analyzer 는 저장소 루트 `typedefs/` 의 Roblox 정의를 씁니다 (없으면 `Type` 전체가 `any` 처럼 무너져 아무것도
  검사하지 못합니다). `luau-analyze` 는 Roblox 타입을 몰라서 이 용도로 쓸 수 없습니다.
- 스위트는 luau CLI, Lute, Roblox Studio 세 환경에서 모두 돌아야 합니다. 소스 문자열을 컴파일해야 하면
  전역 `loadstring` 대신 `Helper.loadChunk` 를 쓰세요 (Lute 에는 `loadstring` 이 없습니다).
- Roblox 데이터타입 제약 검사기처럼 실제 값을 만들 수 없는 타입은 프로퍼티 모양만 흉내 낸 mock 테이블을
  `schema:checkConstraints(mock)` 에 넘겨 확인합니다 (제약 검사는 타입을 다시 보지 않으므로) — 자세한 이유는
  아래 "실행 환경은 Roblox 가 아닙니다" 절을 보세요. 단, 클래스/Enum 판별처럼 `checkType`
  안에서 `typeof(value)` 를 먼저 확인하는 분기는 mock 으로 우회할 수 없으므로(모의 테이블의
  `typeof` 는 항상 `"table"`) CLI 스위트에서는 테스트하지 않고, 아래 `test/studio/` 에서 실제 값으로 확인합니다.
- `test/studio/` 는 **Roblox Studio 전용** 스위트입니다 (`test/run.luau` 는 require 하지 않음). 진입점
  `test/studio/run.luau` 는 CLI 스위트 전체(`../run`)를 돌린 뒤 `test/studio/roblox/*` 에서 `test/schema/roblox/*` 의
  mock 시나리오를 실제 Roblox 값으로 `schema:checkType` → `schema:checkConstraints` 순서로 다시 돌립니다
  (`test/studio/common.luau` 의 `check`, Instance 는 부모 nil 로 만들고 반드시 Destroy 하는 `withInstances`).
  실행은 `mise run studio-bundle -- <part>` (= `lute run scripts/studio-bundle.luau <part>`)로 청크를 만들어
  Studio MCP `execute_luau`(Edit) 에 넘깁니다.
  MCP 프록시의 요청 크기 제한(약 100KB) 때문에 `all` 대신 `cli-core`, `cli-roblox`, `studio` 세 파트로 나눠
  돌려야 합니다 (자세한 내용은 스크립트 머리말). src 버그로 보이지만 수정 여부가 정해지지 않은 기대값은
  `Helper.pending` 으로 기록만 하고 실행 끝에 `[pending]` 으로 출력됩니다. 확인한 실제 동작은 `RobloxApi.md` 4절.
- `default.project.json` 은 Rojo 프로젝트로 `src` 를 `ReplicatedStorage.TBox` 에 매핑합니다.
- 정적 분석은 luau-lsp(new solver) 기준입니다 (저장소 루트 `.vscode/settings.json`).
  에디터나 세션 LSP 가 런타임 테스트(`test/schema/**`, `test/*.luau`)에 띄우는 타입 오류는 신경 쓰지 마세요. 일부러 타입을
  우회하는 코드라 `mise run analyze` 대상이 아닙니다. 판정은 `src` 와 `test/static` 뿐입니다.

### 중요: 실행 환경은 Roblox 가 아닙니다

`luau` CLI 에는 `Vector3`, `CFrame`, `Color3` 등 Roblox 전역이 **존재하지 않습니다.**
따라서 `src/schema/roblox/*` 모듈은 로드 시점에 Roblox 전역을 절대 참조하면 안 되고,
런타임 판별은 오직 `typeof(value) == "Vector3"` 같은 문자열 비교로만 해야 합니다.
자세한 내용과 데이터타입별 API 는 **`RobloxApi.md`** 를 보세요.

## 아키텍처

```
src/
  init.luau      공개 모듈 Type (팩토리 + Kind/New/isSchema) + 공개 타입 재수출 (진입점)
  kind.luau      Schema<T> / Kind / New / isSchema — 스키마 종류와 공통 메서드, 검사 실패(Failure)
  types.luau     타입 함수(type function) 유틸: Static, Merge, Union, Pack ...
  util.luau      식별자 검사, 문자열 이스케이프, 들여쓰기, 팩토리 옵션 검증
  collect.luau   미사용 (아이디어 메모만 있음)
  schema/        각 타입 정의 1파일 = 1종류
    json/        JSON 표현이 가능한 컨테이너 타입 (object, array, merge)
    roblox/      Roblox 데이터타입
```

설계 근거는 `docs/redesign-precedents.md`(메서드 기반 구조를 고른 이유)와 `docs/api-normalization.md`(메서드/옵션 이름
규칙)에 있습니다. 예전에는 스키마가 순수 데이터이고 동작이 네임스페이스(`registry.luau`)에 tag 로 등록돼 있었는데,
컨테이너가 기본 네임스페이스로만 재귀해서 커스텀 타입을 컨테이너에 넣을 수 없었습니다. 그 구조는 제거됐습니다.

### 스키마 인스턴스와 Kind (kind.luau)

스키마 **인스턴스**는 `{ tag, id?, title?, description?, ...타입별 필드 }` 테이블에 그 종류의 메타테이블이 붙은 것입니다.
`tag` 와 필드는 여전히 평범한 데이터라 tbox_squish 처럼 `schema.tag` 로 분기하는 코드는 그대로 동작합니다.

각 `src/schema/*.luau` 모듈은 `Kind.Kind(tag, methods, optionNames)` 로 종류를 정의하고, 팩토리에서 `Kind.New<<TFoo>>(FooKind, options, data)`
로 인스턴스를 만들며, `table.freeze({ factory = Foo, kind = FooKind })` 를 반환합니다. 종류를 정의할 때 넘기는 메서드:

| 메서드 | 필수 | 역할 |
| --- | --- | --- |
| `checkType(self, value)` | O | 런타임 타입이 맞는가. 실패 시 **실패 객체를 만드는 함수**(`LazyFailure`, 만든 객체의 phase 는 `"type"`)를 반환, 성공 시 `nil` |
| `checkConstraints(self, value)` | X | min/max/length 등 제약. **타입 검사를 이미 통과했다고 가정**. 실패 시 phase `"constraint"` 의 객체를 만드는 함수 |
| `luau(self)` | O | 실제 Luau 타입 소스 문자열 (`"number"`, `"{ a: string }"`) |
| `format(self)` | O | 디버깅용 표현 (`"TNumber"`, `"TArray<TString>"`). `__tostring` 으로도 쓰인다 |
| `isNilable(self)` | X | nil 을 허용하는가. `TObject` 가 필수 필드 여부를 판단할 때 사용 |
| `children(self)` | X | 안쪽 스키마 목록 (없으면 빈 배열) |

`check`(타입 → 제약)와 `is`(불리언) 는 Kind 가 모든 종류에 공통으로 붙입니다. `Type.Partial` 처럼 새 종류 없이 기존 종류의
스키마를 만들어 돌려주는 팩토리도 있습니다 (`src/schema/json/partial.luau`, 결과의 tag 는 `"Object"`). 컨테이너는 안쪽 스키마의 메서드를
직접 부릅니다 (`schema.inner:checkType(v)`). 그래서 사용자가 `Type.Kind` 로 만든 종류도 아무 등록 없이 컨테이너 안에서
동작합니다. Merge 처럼 다른 종류의 동작을 재사용할 땐 `Object.kind.methods` 를 씁니다.

- 메서드의 `self` 는 `any` 로 선언합니다 (자기 참조 시그니처가 new solver 에서 불일치를 놓치게 만듦).
- **데이터 필드 이름이 메서드 이름과 겹치면 안 됩니다** — 인스턴스 필드가 `__index` 보다 먼저 보여 메서드를 가립니다.
  `New` 가 거부합니다. 그래서 Number 의 옵션은 `format` 이 아니라 `encoding`, Unsafe 는 `isNilable` 이 아니라 `nilable` 입니다.
- 스키마 판정은 `Kind.isSchema` (Kind 가 만든 메타테이블인지)로 합니다. `tag` 필드를 가진 아무 테이블은 스키마가 아닙니다.
  신뢰 경계는 아닙니다: 메타테이블을 일부러 흉내 내면(`__metatable`) 속일 수 있고, 그건 호출하는 코드의 버그입니다.
- **인스턴스는 얼립니다** (`New` 가 `table.freeze`). 만든 뒤 필드를 바꾸거나 메서드를 가리는 필드를 대입할 수 없습니다.
  파생 데이터가 필요하면 약한 키 캐시에 둡니다 (`object.luau` 의 `checkOrderCache`).
- **모르는 옵션은 `New` 가 거부합니다** (`unknown option 'isFinite' for Number`). `Kind.Kind` 의 세 번째 인자가 그 종류의
  팩토리가 받는 옵션 이름 전부입니다 — 옵션을 추가하면 이 목록에도 넣어야 합니다 (빠뜨리면 그 옵션을 쓰는 테스트가 바로 실패).
  정적 타입은 옵션 테이블의 모르는 키를 잡지 못합니다 (new solver 가 테이블 리터럴의 남는 키를 검사하지 않음 — 옵션 타입을 어떻게 만들든 같음). 그래서 런타임 거부가 유일한 방어입니다.
- 사용자용 `Type.Kind` 는 `Kind.UserKind` 입니다. 내장 tag 를 거부하고, 메서드의 반환값이 규약(`checkType` 은 nil 또는 함수,
  `luau`/`format` 은 문자열 등)과 다르면 그 자리에서 에러를 냅니다 — `checkType` 이 `false` 를 돌려주면 모든 값이 조용히
  통과하기 때문입니다. 그 함수가 실제로 맞는 phase 의 실패 객체를 만드는지는 함수를 부를 때 확인합니다 (사용자 종류만 실패
  단계당 래퍼 클로저 하나가 더 생김). 내장 종류에는 이 확인을 씌우지 않습니다 (검사마다 함수 호출이 하나 더 생김).
- `children()` 은 "검사할 때 내려가는 안쪽 스키마"입니다. Merge 는 구성 요소 Object 들이 아니라 합쳐진 필드의 스키마를
  돌려줍니다 (구성 요소는 `schema.components`). Object 는 `children()` 이 비어 있지 않은 필드를 컨테이너로 보고 나중에 검사합니다.

**타입 검사와 제약 검사를 나눈 이유**가 이 설계의 핵심입니다. `TUnion` 은 분기를 고를 때
`checkType` 만 사용합니다 — 제약 조건까지 섞으면 "길이가 안 맞아서 다른 분기가 선택되는"
Luau 타입과 어긋난 동작이 생기기 때문입니다. 그래서 제약 검사는 타입이 확정된 뒤에만 돕니다.
그 귀결로 **타입이 같고 제약만 다른 분기**(예: `Number({ max = 10 })` 와 `Number({ min = 11 })`)는 뒤쪽이 영원히 선택되지
않습니다. 그런 구분이 필요하면 하나의 스키마에 제약을 합치거나, Singleton 태그 같은 타입 차이로 분기를 구별하세요.

같은 이유로 **"이 값이 이 타입인가"를 바꾸는 판단은 반드시 타입 검사에 둡니다.** 예: `TObject` 가 모르는 필드를
허용하느냐(필드가 더 많은 객체도 이 타입으로 볼 것인가 = 공변성)는 타입 검사에서 판단합니다 (`allowUnknownProps`
가 꺼져 있으면 거부). 이것을 제약에 두면 Union 이 필드가 더 적은 앞쪽 Object 분기를 고른 뒤 제약에서 실패해,
뒤쪽의 맞는 분기에 닿지 못합니다 (리뷰 A2-01). 반대로 Luau 타입(Static)과 `luau()` 로 표현할 수 없는 조건(개수 상한 등)은
타입 검사에 넣지 않습니다 (리뷰 문서 결정 9).

### 검사 실패 (Failure)

검사 메서드는 실패하면 **실패 객체를 만드는 함수**(`Kind.LazyFailure = () -> Failure`)를, 성공하면 nil 을 돌려줍니다. 실패 객체
(`Kind.Failure`)는 얼린 트리이고 사용자가 그 함수를 부를 때 비로소 만들어집니다. 설계와 결정 경위는 `docs/error-path-design.md` 의
"v2" 절에 있습니다.

- 검사는 실패하는 단계마다 클로저 하나만 만들고 실패 객체는 만들지 않습니다. Union 이 분기를 거부하는 것은 정상 흐름이라, 거기서
  객체를 만들면 성공하는 검사까지 비용을 냅니다 (검사 시점에 객체를 만들면 Union 경로가 2배 느려집니다. 설계 문서의 실측 참고).
- 잎은 `function() return Kind.TypeFailure(message, key?) end` (checkType 안) / `Kind.ConstraintFailure(message, key?)`
  (checkConstraints 안) 입니다. 생성자는 문자열만 받고 **그 함수 안에서** 부릅니다. phase 가 생성자 이름으로 정해지므로
  **어느 메서드 안에 있느냐에 맞춰 고르세요** (헬퍼 함수 안이면 그 헬퍼를 부르는 메서드 기준, `udim2.luau` 의 `checkAxis` 는 제약).
  `key` 는 그 실패가 말하는 멤버입니다: Object 의 빠진 필드와 허용되지 않은 필드는 그 이름, Array 의 빈 자리는 그 번호, 문자열이
  아닌 키는 경로에 넣을 수 있는 것(문자열, 숫자)만. 기본형의 잎은 nil 입니다.
- 컨테이너는 안쪽 스키마가 돌려준 함수를 **자기 함수 안에서 불러** `Kind.WrapFailure(key, inner(), header, target?)` 로 감쌉니다.
  `header` 는 **머리말 한 줄만** (`object property 'a' type check failed.`) 이고, 안쪽 메시지는 `message()` 가 `Kind.indent` 로
  붙입니다. phase 는 cause 의 것. Optional 처럼 자리가 없으면 key 는 nil, Map 은 `target` 으로 키/값을 구분하고 문자열, 숫자가 아닌
  키는 `tostring` 합니다. `mise run analyze`(luau-lsp, new solver)는 클로저 안에서 `if inner then` 의 좁히기를 풀어 `inner()` 를
  "nil 일 수 있는 값 호출"로 거부하므로(`const` 여도), 함수를 만들기 전에 `const failed: Kind.LazyFailure = inner` 로 받아 그것을
  부릅니다 (Object 는 `props[key]` 가 any 라서 걸리지 않을 뿐입니다).
- Union 은 거부한 분기의 함수만 모아 두고(첫 실패 때 테이블을 만듦), 돌려준 함수를 부를 때 분기마다 객체를 만들어 내부 전용
  `Kind.UnionFailure(branches, header)` 에 담습니다 (`path()` 가 여기서 멈춤). 제약 실패는 감싸지 않고 고른 분기의 함수를 그대로
  돌려줍니다.
- 함수는 나중에 불리므로, 바뀔 수 있는 값(테이블의 내용, Instance 의 `Name`, 배열의 빈 자리 번호, 임의의 키를 `tostring` 한
  경로 키와 표시 문자열)은 검사하는 시점에 지역 변수로 뽑아 두고 그것을 씁니다. Roblox 데이터타입(Vector3 등)과 원시값은 바뀌지
  않으니 그대로 읽어도 됩니다.
- 검사한 값은 실패의 어떤 필드에도 넣지 않습니다. 여러 실패를 모으지 않고 처음 찾은 하나만 돌려줍니다.
- 사용자 종류(`Type.Kind`)도 같은 규약입니다. 래퍼가 반환값이 함수인지는 바로, 만든 객체가 실패이고 phase 가 맞는지는 함수를
  부를 때 확인합니다.
- 각 스키마 테스트의 기대 문자열이 `message()` 의 렌더링(머리말 줄 + 들여쓴 안쪽 메시지)을 고정합니다.
- `util.luau` 가 `kind.luau` 를 require 하므로 들여쓰기 함수는 `Kind.indent` 에 있고 `Util.indent` 는 그것을 가리킵니다.

### 타입 레벨 (types.luau)

정적 타입 추출은 스키마 타입에 붙은 팬텀 필드로 동작합니다.

- `Kind.Schema<T>` 의 `read __inner: T` — `Static<S>` 가 여기서 실제 Luau 타입을 꺼냅니다 (`read` 라서 공변).
- `Types.NamedType<"Object">` = `{ __name: "Object" }` — 타입 함수가 스키마 종류를 판별할 때 씁니다
  (`TMerge` 가 병합 대상이 Object/Merge 인지 컴파일 타임에 검사).
- `Types.Merge<A, B>` — 테이블 타입을 하나로 합칩니다 (같은 키는 뒤가 이김). TMerge 의 Static 이 이 덮어쓰기에 기댑니다.
  옵션 타입 합성에도 쓰지만 거기서는 교집합(`&`)과 진단이 같습니다 (`(A & B)?` 가 깨진다는 예전 설명은 재현되지 않음).
- `Types.Pack<T...>` / `Types.PackType<T...>` — 가변 스키마 인자를 받는 통로.
  `TUnion`, `TMerge` 는 `Components...` 대신 `Pack` 을 받습니다. new solver 가 pack 을 추론하면
  뒤따르는 인자(`options`)까지 오염되기 때문입니다. 그래서 사용부가 `Type.Union(Type.Pack(a, b), opts)` 형태입니다.
- **알려진 정적 한계**: `Type.Pack(...)` 의 마지막 인자가 함수 호출이면 Union/Merge 의 Static 이 풀리지 않으니
  마지막 인자를 괄호로 감싸세요 (`Type.Pack(a, (Type.String()))`, 리뷰 A4-01). Singleton 필드가 두 단계 이상
  중첩된 스키마는 타입을 붙인 지역 변수의 리터럴이 넓혀져 에러가 나므로 `"buy" :: "buy"` 처럼 캐스트하세요 (A5-01).
  둘 다 `test/static/static.luau` 의 "알려진 문제" 에 고정돼 있습니다.
- `GetPackType`, `StaticPack`, `StaticNamePack`, `UnionInner`, `MergeInner`, `TObjectPropsFlatten`
  은 위 구조를 다루는 보조 타입 함수입니다.

## 새 스키마 타입 추가하기

> 라이브러리 **사용자**는 자기 코드에서 `Type.Kind` / `Type.New<<T>>` 로 같은 일을 합니다 (README "사용자 정의 타입").
> 아래는 이 저장소에 **내장** 타입을 추가하는 절차입니다.

`src/schema/<name>.luau` 를 만들고 아래 골격을 따릅니다 (`src/schema/number.luau` 가 가장 좋은 참고 대상,
컨테이너라면 `src/schema/json/array.luau`).

```luau
--!strict

const Kind = require("../kind")
const Types = require("../types")
-- const Util = require("../util")

export type TFoo =
    { someOption: number? }
    & Kind.Schema<Foo>              -- 이 스키마가 표현하는 실제 Luau 타입
    & Types.NamedType<"Foo">        -- 종류의 tag 와 동일 (타입 함수가 종류를 판별할 때 씀)
export type TFooOptions = Types.Merge<{ someOption: number? }, Kind.SchemaOptions>

const function luauBuilder(_schema: TFoo): string
    return "Foo"
end

const function formatter(_schema: TFoo): string
    return "TFoo"
end

const function runtimeTypeChecker(_schema: TFoo, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "Foo" then
        -- 실패 객체를 만드는 함수를 돌려준다. 생성자는 그 함수 안에서 부른다 (검사 시점에는 클로저 하나만 생긴다)
        return function()
            return Kind.TypeFailure(`Foo expected, but got {ty}`)
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TFoo, value: Foo): Kind.LazyFailure?
    -- value 는 이미 타입 검사를 통과했다고 가정한다
    if schema.someOption and value.Size > schema.someOption then
        return function()
            return Kind.ConstraintFailure("foo too big")
        end
    end
    return nil
end

-- 세 번째 인자는 팩토리가 받는 옵션 이름 전부다 (New 가 그 밖의 옵션을 거부한다)
const FooKind = Kind.Kind("Foo", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "someOption" })

-- 팩토리는 Kind 를 참조하므로 파일 끝에 둔다. 모순된 옵션은 여기서 거부한다 (Util.checkOrder 등).
-- 호버에 뜨는 사용법은 영어 `---` 로, 설계 이유는 그 위의 `--` 한국어 주석으로 (루트 CLAUDE.md 코드 스타일)
--- Creates a Foo schema. `someOption` caps the value's Size.
const function Foo(options: TFooOptions?): TFoo
    options = options or ({} :: TFooOptions)
    return Kind.New<<TFoo>>(FooKind, options, {
        someOption = options.someOption,
    })
end

return table.freeze({ factory = Foo, kind = FooKind })
```

옵션 이름은 `docs/api-normalization.md` 3절 규칙을 따릅니다 (경계는 `min`/`max`/`min<양>`, 불리언은 `<성질>Only`,
메서드 이름과 겹치는 필드 금지).

그다음 `src/init.luau` 의 **세 곳**을 수정합니다.

1. `const Foo = require("@self/schema/foo")`
2. `export type TFoo = Foo.TFoo` / `export type TFooOptions = Foo.TFooOptions`
3. `Type` 테이블에 `Foo = Foo.factory,` 추가

마지막으로 `test/schema/`(컨테이너라면 `test/schema/json/`, Roblox 타입이라면 `test/schema/roblox/`)에
`src/schema/` 와 동일한 파일명으로 테스트 파일을 추가하고, `test/run.luau` 의 require 목록과
`test/luauBuild.luau` 의 `samples` 에도 반영한 뒤 `mise run test` (또는 `luau test/run.luau`) 로 확인합니다.

## 현재 상태 / 작업 대상

### `src/schema/roblox/` — 17개 타입 구현 완료

`Vector2`, `Vector3`, `CFrame`, `Color3`, `ColorSequence`, `ColorSequenceKeypoint`, `NumberRange`,
`NumberSequence`, `NumberSequenceKeypoint`, `Rect`, `Region3`, `UDim`, `UDim2`, `DateTime`,
`Instance`, `Enum`, `EnumItem` 이 모두 `Type` 에 공개되어 있습니다.

Roblox 타입을 다룰 때 알아야 할 것:

- 데이터타입별 생성자/프로퍼티/제약과 아직 없는 타입 목록은 **`RobloxApi.md`** 에 있습니다.
- `luau` CLI 에는 Roblox 전역이 없습니다. **모듈 어디에서도 `Color3.new(...)` 같은 전역 참조를 하지 마세요.**
  검사 대상 `value` 의 프로퍼티/메서드와 사용자가 옵션으로 넘긴 값만 쓸 수 있습니다.
- 그래서 `test/schema/roblox/` 에서는 Roblox 값을 만들 수 없습니다. 새 Roblox 타입을 추가하면 타입 빌드
  (`luau()`/`format()`)와 음성 경로(`schema:checkType(123)`)만 테스트에 넣으세요.
  제약 검사기를 확인하려면 `schema:checkConstraints(mock)` 에 프로퍼티 모양만 흉내낸 테이블을 넘기면 됩니다.
  단, `Instance`/`EnumItem` 처럼 `checkType` 안에서 클래스/Enum 을 판별하는 분기는
  `typeof(value)` 를 먼저 확인하고 나서야 도달하므로, mock 테이블(`typeof` 가 항상 `"table"`)로는
  재현할 수 없습니다 — CLI 쪽에서는 넘어가고, 실제 값 검사는 `test/studio/roblox/` 에 추가하세요.
- `src/schema/vector.luau` (네이티브 `vector`, `typeof == "vector"`) 와 `roblox/vector3.luau`
  (Roblox `Vector3`, `typeof == "Vector3"`) 는 별개 타입입니다. 단 Roblox 안에서는 `typeof(vector.create(...))`
  도 `"Vector3"` 이므로(같은 값) `TVector` 는 `"vector"` 와 `"Vector3"` 를 모두 받습니다.
- `Instance` 와 `EnumItem` 은 `TUnsafe<T>` 처럼 정적 타입을 명시적 타입 인자로 받습니다:
  `Type.Instance<<BasePart>>("BasePart")`, `Type.EnumItem<<Enum.Material>>(Enum.Material)`.
  런타임 판별에 필요한 정보(클래스명, Enum 객체)는 별도로 첫 인자로 넘깁니다. `EnumItem` 의 옵션 타입은 제네릭
  (`allowedItems: { ItemType }?`)이라 `Types.Merge` 대신 교집합으로 합칩니다 (타입 함수는 제네릭 인자를 풀지 못함).
- `Instance` 의 클래스 판별(`IsA`/`ClassName`)과 `EnumItem` 의 `EnumType` 판별은 **타입 검사**에 있습니다.
  유니온 분기 선택에 쓰여야 하기 때문입니다. `namePattern`, `requiredChildren`, `allowedItems` 는 제약 검사입니다.
- 시퀀스 타입의 `sortedKeypointsOnly` 는 기본 꺼짐입니다. 엔진이 생성 시점에 이미 강제하는 규칙이라
  명시적으로 켰을 때만 검사합니다.

### 알려진 이슈

- 스키마의 `id` 는 예약 필드입니다. tbox 는 검사에 쓰지 않고, 앞으로 만들 API 명세·문서화 도구(Remote 명세 등)가 스키마를 참조 이름(`$id` 처럼)으로 써서 모든 것이 inline 으로 펼쳐지지 않게 하려는 자리입니다. 빼지 마세요.
- `src/collect.luau` 는 아이디어 메모뿐인 빈 모듈입니다.
- Object 의 **타입 검사**는 프로퍼티를 정해진 순서(단순한 스키마 먼저, 같은 그룹은 키 이름순)로 보므로 어느
  필드가 보고될지 결정적입니다 (`object.luau` 의 `checkOrder`, 태그 Union 을 선형 시간에 고르기 위한 것). 반면
  Object 의 **제약 검사**와 Map 은 입력값을 순회하므로, 여러 필드/항목이 동시에 실패하면 어느 것이 보고될지는
  순회 순서에 달려 있습니다. 테스트는 실패 지점이 하나뿐인 값으로 작성하세요.
- 스키마는 만든 뒤 바꾸지 않는다는 전제입니다 (Object 의 검사 순서 캐시, Merge 의 props 복사 등).

남은 계획은 `TODO.md` 에 있습니다.

## 하지 말 것

- `Default`, `Never`, `Intersect` 타입을 추가하지 마세요. 의도적으로 제외된 것이며 이유는 `README.md` 에 있습니다.
  객체 합성이 필요하면 `TMerge` 를 씁니다.
- 제약 검사(`checkConstraints`) 안에서 타입 검사를 다시 하지 마세요. 호출 규약상 타입은 이미 보장됩니다.
- 실패를 문자열로 반환하거나 실패 객체를 검사 시점에 만들지 마세요. 반드시 "부르면 `Kind.TypeFailure`/`Kind.ConstraintFailure`/
  `Kind.WrapFailure` 로 객체를 만드는 함수"를 돌려줍니다. 컨테이너의 `header` 에 안쪽 메시지를 직접 이어 붙이지 마세요
  (`message()` 가 붙입니다).
- `.trash/` 는 gitignore 된 폐기 코드 보관소입니다. 참고만 하고 수정하지 마세요.
