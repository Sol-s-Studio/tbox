# TBox 코드 리뷰 (2026-10-05)

저장소 전체(`packages/tbox`, `packages/tbox_squish`, `packages/tbox_remote`, 문서/설정)를 대상으로 한 첫 광범위
코드 리뷰 결과입니다. 이 문서는 **발견 사항 목록**이며, 아직 아무것도 고치지 않았습니다. 수정은 항목별로
결정한 뒤 진행합니다.

## 방법

- 영역을 셋으로 나눠 독립 리뷰어가 읽기 전용으로 검토했습니다.
  - **A 코어**: `base`, `registry`, `util`, `types`(타입 함수), `init`, 기본 스키마, 컨테이너(Object/Array/Merge/Union/Map/Optional), 테스트
  - **B Roblox**: `src/schema/roblox/*` 17개 — `RobloxApi.md` 4절(Studio 실측)을 기준으로 교차 검증
  - **C 주변부**: `tbox_squish`, `tbox_remote`, 문서 ↔ 코드 일치, 저장소 위생
- 라운드마다 **새 리뷰어**에게 이전 라운드 목록을 주고 "목록에 없는 것만" 찾게 했습니다. 한 라운드에서
  bug/risk/api 급 새 항목이 0건이면 그 영역을 종료했습니다 (문서·스타일 항목은 기준에서 제외 — 끝없이 나올 수 있음).
  - A: 5라운드 · B: 4라운드 · C: 2라운드
  - **예외 — 정적 타입 계층은 소진되지 않았습니다.** A 의 4·5라운드는 런타임 bug/risk 를 더 찾지 못했지만,
    `types.luau` 의 타입 함수와 new solver 의 상호작용에서 매 라운드 새 항목(A4-01, A5-01)이 나왔습니다. 이 계열은
    정적 회귀 테스트 기반(A2-05)을 먼저 만든 뒤 별도로 점검하는 편이 효율적이라 여기서 멈췄습니다.
- 런타임으로 관찰 가능한 항목은 `luau` 0.734 스크래치 스크립트로 재현했고, 정적 타입 항목은
  `luau-analyze --fflags=LuauDoNotExportBrokenTypeFunction=false` 로 확인했습니다 (2026-11-19 정정: 이 플래그는
  `luau-analyze` 에서 효과가 없어 플래그 없이 돌린 것과 같습니다. 그 뒤 정적 항목 중 A4-01·A5-01 등은 `test/static` 에 들어가
  `mise run analyze`(luau-lsp)가 매번 다시 확인합니다). 주요 버그 일부는 리뷰어와 별개로
  다시 재현했습니다 (표시 ✔). Studio 확인이 필요한 항목은 그렇게 표시했습니다.
- 이미 의도된 것으로 문서화된 사항(Default/Never/Intersect 없음, 재귀는 기본 네임스페이스, 다중 실패 시 보고 순서,
  `TSchema.id` 미사용, `collect.luau` 스텁 등)은 제외했습니다.

심각도: **bug** 잘못된 결과·크래시 / **risk** 특정 조건에서 문제가 되는 설계·누락 / **api** 사용성·계약 문제 /
**doc** 문서 불일치 / **style** 저장소 규칙 위반 / **nit** 사소함.

## 요약

| 영역 | bug | risk | api | doc | style/nit |
| --- | --- | --- | --- | --- | --- |
| A 코어 | 8 | 5 | 9 | 1 | 14 |
| B Roblox | 2 | 7 | 8 | 2 | 5 |
| C 주변부 | 0 | 2 | 1 | 7 | 8 |

(중복으로 합친 항목은 한 번만 셌습니다: C1-04 → A2-01, C1-01 → A1-04, C1-07 → A2-09, B4-03 → B1-01.)

**가장 먼저 볼 것**

1. **NaN 이 거의 모든 범위 검사를 통과합니다** (A1-01, B1-02, B1-03). `nan > max` 가 거짓이라 `min/max` 가 무력화됩니다.
2. **Union 의 제약 검사가 타입이 맞는 첫 분기만 봅니다** (A2-01/C1-04). 필드가 모두 선택적인 Object 둘은
   어떤 순서로도 한 Union 에 넣을 수 없고, `tbox_squish` 직렬화도 같은 규칙이라 필드가 유실됩니다.
3. **`Static<>` 이 문서화된 사용법에서 풀리지 않습니다** (A4-01, A5-01, A1-09, A2-02). `Type.Tuple(..., Type.X())` 처럼
   마지막 인자가 호출이면 Union/Merge 의 정적 타입이 해석되지 않습니다. 이전에 `test-todo.md` 에서 이를 "fflag 노이즈"로
   적었던 것은 **틀린 판단**이었습니다.
4. **Array 가 배열이 아닌 테이블을 받습니다** (A1-06) — `{[0]=…}`, `{[1.5]=…}`, 구멍 난 테이블, `#` 기반 길이 검사 우회.
5. **입력 테이블의 메타테이블(`__iter`/`__len`)이 검증을 속일 수 있습니다** (A2-03), **Union 매칭이 중첩 깊이에 대해
   지수적으로 느려집니다** (A1-10). 원격 페이로드를 다룰 `tbox_remote` 전에 정리가 필요합니다.

---

## 1. 버그

### A1-01 · NaN 이 min/max 경계를 통과 ✔
- `src/schema/number.luau:74-84`, `src/schema/vector.luau` (min/max/magnitude)
- `runtimeConstraintCheck(Number({ min = 0, max = 10 }), 0/0)` → 통과. NaN 과의 비교는 모두 거짓이라서입니다.
- 수정: min/max 가 있으면 `value ~= value` 를 거부하거나, 비교를 `not (v <= max)` / `not (v >= min)` 형태로.
- 같은 계열: B1-02 (CFrame 회전), B1-03 (Roblox 타입 전반), A3-06 (`Singleton(nan)`)

### A1-02 · `multipleOf` 가 소수 단위를 거부 ✔
- `src/schema/number.luau:99-106`
- `multipleOf = 0.1` 에서 `0.3` → "value must be multiple of 0.1 with offset 0, but got 0.3" (`0.3 % 0.1 = 0.09999999999999998`).
- 수정: `multipleOf` 에 비례한 허용 오차로 비교하거나, 2진수로 정확한 단위만 지원한다고 문서화.

### A1-03 · `multipleOfOffset` 정규화 없음
- `src/schema/number.luau:100-102`
- `(m=3, offset=5)` 에서 5 거부, `(m=3, offset=-1)` 에서 2 거부, 음수 `m` 도 아무것도 통과 못 함.
- 수정: `(value - offset) % m == 0` 으로 검사하거나 팩토리에서 거부.

### A1-06 · Array 가 비배열 테이블을 받음 ✔
- `src/schema/json/array.luau:47-80`
- 숫자 키이기만 하면 통과: `{[0]="a"}`, `{[-1]="a"}`, `{[1.5]="a"}`, `{[math.huge]="a"}`, `{[5]="a"}`.
  `fixedLength = 3` 이 `{"a", nil, "c"}` 를 통과, `minItems = 4` 가 `t[1], t[2], t[4]` 를 통과(`#t == 4`).
  파일 머리말의 "Inner must not be nil" 과도 모순됩니다. `numericIndexOnly` 제거(ef7b0e2) 후 대체 검사가 없습니다.
- 수정: 키가 1..n 연속 양의 정수인지 확인하고, 그 개수로 길이 제약을 검사.

### A1-09 · `Static<A | B>` 가 첫 멤버만 반환
- `src/types.luau:7-20`
- `type S = Static<TString | TNumber>; const v: S = 1` → "Expected this to be 'string'". `typeof(if c then String() else Number())` 에서 발생.
- 수정: 대상이 union 이면 각 멤버의 Static 을 `types.unionof` 로 합침.

### A2-01 · Union 제약 검사가 첫 분기만 시도 (C1-04 합침)
- `src/schema/union.luau:73-83`, `src/schema/json/object.luau:112-121`, `packages/tbox_squish/src/init.luau` (Union 인코딩)
- Object 의 타입 검사는 모르는 키를 무시하므로(공변성), 첫 Object 분기가 항상 타입 검사를 통과하고 제약 검사만 그
  분기로 실행됩니다.
  - `A = Object{a = Optional(Number)}`, `B = Object{b = Optional(String)}` → `A|B` 는 `{b='x'}` 거부, `B|A` 는 `{a=1}` 거부. 우회 방법 없음.
  - `Union(Base, Merge(Base, Ext))` 가 `{kind="a", extra=1}` 거부. `Union<Object{a}, Object{a,b}>` 가 `{a=1,b=2}` 거부.
  - `tbox_squish` 도 같은 규칙으로 분기를 고르므로 `{a=1,b=2}` 를 1번 분기로 인코딩해 `b` 가 사라집니다.
- `test/nested.luau:169-175` 가 이 동작을 "순서를 조심하라"는 기대값으로 고정하고 있습니다.
- 수정: 고른 분기의 제약 검사가 실패하면 타입이 맞는 다음 분기를 시도하고, 모두 실패할 때만 첫 분기 에러를 보고.
  `tbox_squish` 도 "타입 + 제약이 모두 맞는 첫 분기"로 맞춤.

### A2-02 · `Static<any>` 가 `never`, 인덱서 props 가 `{}`
- `src/types.luau:7-20, 41-55`
- `Static<any>` 가 `never` 가 되어 컨테이너로 번집니다 (`Array(dyn)` → `{never}`). `TObjectPropsFlatten<any>` 와
  인덱서만 있는 props 는 봉인된 `{}` 가 됩니다 (`o.foo` → "Key 'foo' not found").
- 수정: Static/StaticName 은 `any`(와 `unknown`)에 `types.any` 반환, TObjectPropsFlatten 은 `inner:indexer()` 를 옮겨 Static 적용.

### A3-01 · 문자열 싱글톤 키 Map 의 luauBuild 가 필드가 됨 ✔
- `src/schema/map.luau:28-30`
- `Map(Singleton("x"), Number())` → `{ ["x"]: number }` — 인덱서가 아니라 **필수 필드 `x`** 입니다. 런타임과 Static 은
  `{}` 를 받습니다. 키에 NUL 이 있으면 파싱 불가 (Object 의 NUL 가드가 이 경로를 막지 않음).
- 수정: `` `\{ [({key})]: {value} }` `` 처럼 키를 괄호로 감쌈 (`{ [("x")]: number }` 는 인덱서로 해석됨을 확인).

### B1-01 · Region3 `maxSize`/`minSize` 가 뒤집힌 영역에서 틀림 ✔ (B4-03 합침)
- `src/schema/roblox/region3.luau:46-78`
- 엔진은 뒤집힌 모서리를 음수 Size 로 저장합니다(4절). `maxSize = 10` 이 Size `(-1000, 5, 5)` 를 통과시키고,
  `minSize = 1` 은 실제 폭이 5 인 `(-5, 5, 5)` 를 "too small" 로 거부합니다. (`maxVolume` 은 이미 절댓값으로 고침)
- 수정: 축마다 `math.abs` 로 비교하거나 음수 Size 를 명시적으로 거부.

### B1-02 · CFrame `notNan` 이 회전 성분을 안 봄, `rightHandedOnly` 가 NaN 통과
- `src/schema/roblox/cframe.luau:67-73, 149-155`
- 회전 9성분에 NaN 이 있어도 `notNan` 통과, `nan <= 0` 이 거짓이라 `rightHandedOnly` 도 통과합니다. 12성분 생성자는
  검증하지 않으므로(4절) 실제로 도달 가능합니다.
- 수정: `notNan` 은 `GetComponents()` 전부 검사, 손잡이 검사는 `not (det > 0)`.

---

## 2. 위험

### A1-04 · `TNumber.format` 이 검증되지 않음 (C1-01 합침)
- `src/schema/number.luau:6,14,37`, `packages/tbox_squish/src/init.luau:74-84`
- `format = "u8"` 이 300, -1.5 를 통과시키고, `tbox_squish` 의 u8 왕복은 300 → 44 로 조용히 잘립니다.
  `format = "i32le"` 은 2^40 을 통과시킵니다.
- 수정: 정수 포맷은 정수·범위를, `f32le` 는 f32 범위를 제약 검사에서 강제하거나, "힌트일 뿐 min/max 를 따로 주라"고 문서화.

### A1-10 · Union 매칭이 중첩 깊이에 지수적
- `src/schema/union.luau:53-85`, `src/schema/json/object.luau:78-97`
- `Union(Object{tag="a", x=next}, Object{tag="b", x=next})` 를 중첩하면 타입 검사 호출 수가 깊이 8 → 1,531,
  12 → 24,571, 16 → 393,211. 깊이 16 의 제약 검사는 786,324 회. Object 는 값의 키를 해시 순서로 보므로 비싼 하위 트리를
  싼 `tag` 보다 먼저 검사할 수 있습니다. 클라이언트가 페이로드를 정하는 `tbox_remote` 에서 문제가 됩니다.
- 수정: Singleton/기본형 같은 싼 필드를 먼저 검사, 제약 단계가 타입 단계에서 고른 분기를 재사용.

### A2-03 · 메타테이블(`__iter`/`__len`)이 검증을 속임
- `src/schema/json/object.luau:78,113`, `array.luau:47,65,82`, `map.luau:44,65`
- 일반화 반복과 `#` 이 `__iter`/`__len` 을 따르므로, 메타테이블이 있는 입력이 내용을 거짓으로 보고하거나
  검증 중에 코드를 실행하거나 에러를 던질 수 있습니다 (`maxItems = 2` 를 `__len` 으로 우회, 필수 필드를 `__iter` 로 가장).
  Roblox 원격은 메타테이블을 제거하지만, 같은 프로세스의 다른 코드에서 온 값에는 해당합니다.
- 수정: `for k, v in next, value`, `rawlen`, `rawget` 을 쓰거나, Object/Array/Map 타입 검사에서 메타테이블 있는 테이블을 거부. 정책을 문서화.

### A2-05 · 정적 타입 계층이 자동으로 검사되지 않음
- `src/types.luau`, `test/schema/union.luau:8`, `test/schema/json/object.luau:41-46`
- `mise run test` 는 런타임만 검사합니다. `type unionTest = …` 주석이나 `useBox(...)` 호출은 단언처럼 보이지만 아무것도
  검사하지 않고, A1-09/A2-02/A4-01 이 지금까지 안 보였던 이유입니다. `useBox` 는 전역 함수입니다.
- 수정: `test/static/*.luau` 에 analyzer 전용 기대값을 두고, 알려진 노이즈 목록과 비교하는 `analyze` mise task 추가.

### A3-03 · 자기 참조 스키마에서 스택 오버플로
- `src/schema/json/object.luau:73`, `optional.luau`, `registry.luau` (모든 컨테이너)
- 변경으로 순환 스키마를 만들면(`props.child = Type.Optional(node)`) 유한한 값의 검사는 되지만 `format`/`luauBuild`,
  비테이블 값의 타입 에러 메시지(Object 메시지가 `formatter(schema)` 를 포함), 순환 값 검사가 모두 스택 오버플로.
- 수정: 미지원임을 `id`/`$ref` 메모 옆에 문서화. 선택적으로 `format`/`luauBuild` 에 방문 집합, Object 메시지에서 전체 format 제거.

### B1-05 · NumberRange span 경계가 float32 반올림 안 됨 (B2-01 과 같은 계열)
- `src/schema/roblox/numberRange.luau:68-79`
- `NumberRange.new(0, 0.1)` 은 `max = 0.1` 은 통과하지만 `maxSpan = 0.1` 은 실패합니다.

### B2-01 · float32 파생값 경계가 반올림 안 됨
- `vector2.luau:86,96`, `vector3.luau:94,104`, `cframe.luau:116,127`, `rect.luau:92-114`
- 축 정렬 벡터나 원점에 붙은 Rect 는 파생값이 정확히 `toFloat32(성분)` 이라, 반올림하지 않은 64비트 경계가 반대편에
  놓입니다: Rect `maxWidth = 0.1` 이 폭 0.1 을 거부, `minWidth = 2.3` 이 폭 2.3 을 거부, Vector2/3 `maxMagnitude = 0.1`,
  CFrame `maxPositionMagnitude = 0.1` 도 동일. 4절의 "파생값은 정확하지 않다"는 한계와 별개로, 반올림하면 단일 성분 경우는 정확해집니다.
- 수정: 이 옵션들도 `Util.toFloat32(bound)` 와 비교 (곱인 Region3 부피는 문서화된 한계로 둠).

### B1-03 · NaN 검사가 일부 타입에만 있음
- rect, region3, udim, udim2, numberRange, numberSequence(Keypoint), colorSequenceKeypoint; `color3.luau:54-61`
- `notNan` 은 Vector2/Vector3/Color3/CFrame 에만 있습니다. 나머지는 NaN 이면 모든 경계가 통과하고, Color3
  `clampedOnly`("0..1") 도 NaN 을 받습니다.
- 수정: 해당 스키마에 `notNan` 추가, 최소한 `clampedOnly` 는 `not (v >= 0 and v <= 1)` 로.

### B2-02 · Vector2/Vector3/CFrame 에 무한대 검사 없음
- `vector2.luau:6-21`, `vector3.luau:6-21`, `cframe.luau:9-28`
- `notNan` 을 켜도 ±inf 성분은 명시적 경계 외에 모든 검사를 통과합니다. TNumber 에는 `notInf`/`isFinite` 가 있습니다.
- 수정: 성분별 `notInf`/`isFinite` 추가(CFrame 은 12성분), 또는 `notNan` 을 "유한"으로 확장.

### B1-06 · `nameMatch` 패턴 오류가 검사 중 예외
- `src/schema/roblox/instance.luau:69`
- 잘못된 패턴이 에러 클로저가 아니라 예외로 터지고(`malformed pattern (missing ']')`), 팩토리에서 걸러지지 않습니다.
  매칭이 앵커 없는 Lua 패턴이라 `"Part"` 가 `"SpawnPartX"` 를 통과시키는 것도 문서에 없습니다.
- 수정: 팩토리에서 `pcall(string.match, "", p)` 로 확인, 앵커 없는 Lua 패턴임을 문서화.

### B2-03 · `Instance(className)` 가 검증 없이 luauBuild 에 삽입
- `src/schema/roblox/instance.luau:20-37`
- `Instance("")` → `""` (Object 안에서 `{ a:  }`), `"Foo Bar"`/`"typeof"` 파싱 불가, `"Model?"` 은 `Model?` 로 빌드되지만
  런타임은 필수, `"Part | number"` 는 union 타입을 내지만 런타임 `IsA` 는 항상 거짓.
- 수정: 팩토리에서 식별자 형식(`^[%a_][%w_]*$`)을 검사하고 아니면 에러.

### B3-01 · `orthonormalOnly` 가 각도만 보는 FuzzyEq 에 의존 — **Studio 확인 필요**
- `src/schema/roblox/cframe.luau:133-141`
- `rotation:FuzzyEq(rotation:Orthonormalize(), eps)` 는 회전 부분을 "각도 차이의 빠른 근사"로 비교한다고 문서화돼
  있습니다. 대각이 `(2, 0.5, 0.5)` 처럼 trace 를 보존하는 왜곡은 각도 기반 모델에서 통과할 수 있습니다. 기존 Studio
  테스트는 대각 성분 하나만 바꾼 경우뿐이라 이를 구별하지 못합니다.
- 확인 방법 (Studio, 인스턴스 생성 없음):
  `local r = CFrame.new(0,0,0, 2,0,0, 0,0.5,0, 0,0,0.5).Rotation; return r:FuzzyEq(r:Orthonormalize(), 1e-5)` — `true` 면 버그.
- 수정: FuzzyEq 대신 XVector/YVector/ZVector 의 Gram 행렬을 직접 검사 (`not (|d| <= eps)`), 위 경우를 Studio 테스트에 추가.

### C1-02 · tbox_squish Union pop 이 분기 번호를 검증 안 함
- `packages/tbox_squish/src/init.luau:130-136`
- 손상되었거나 신뢰할 수 없는 입력에서 `attempt to index nil with 'pop'` 이 납니다. 네트워크 페이로드용인 `tbox_remote` 에서 중요합니다.
- 수정: `branchCodecs[index]` 가 없으면 명확한 에러.

### C1-03 · tbox_squish 가 제약을 검사하지 않고, 그 계약도 문서에 없음
- `packages/tbox_squish/src/init.luau:96-100`, README/CLAUDE.md
- push/pop 어디서도 fixedLength/min/max 를 강제하지 않습니다(`fixedLength = 3` 에 2개를 push 하면 squish 내부에서
  `invalid argument #3 to 'writef64'`). 호출자가 push 전·pop 후에 `runtimeTypeCheck`+`runtimeConstraintCheck` 를 해야 한다는 계약이 없습니다.
- 수정: README/CLAUDE.md 에 계약을 명시, 선택적으로 compile 옵션으로 검사 추가.

---

## 3. API / 사용성

| ID | 위치 | 내용 | 제안 |
| --- | --- | --- | --- |
| A1-05 | number/string/array/map/vector 팩토리 | 옵션 검증 없음: `min > max`, `multipleOf = 0`(0 도 거부), `maxLength = -1`, 모순되는 fixedLength/minItems/maxItems 를 그대로 받음 | 팩토리에서 `error(..., 2)` |
| A1-07 | `string.luau:44-53` | 길이를 바이트로 세면서 메시지는 "characters" (`maxLength = 2` 에 `"한"` → "…2 characters") | "bytes" 로 표기하거나 `validUtf8Only` 일 때 코드포인트로 셈 |
| A1-08 | `unsafe.luau:17,29-35` | Unsafe 는 nil 을 받지만 `canBeNil` 기본값이 false — `Object({a = Unsafe({luauType="number?"})})` 는 luauBuild/Static 상 선택 필드인데 런타임은 필수 | 기본값을 true 로 하거나 문서화 |
| A1-11 | `singleton.luau:47-53` | 불일치 메시지가 값이 아니라 타입을 보고 (`"a" expected ..., but got string`), 숫자 싱글톤은 `unknown` 으로 표시 | 값을 이스케이프해 출력, 비문자열은 `tostring` |
| A1-14 | `merge.luau:59-63` | Merge 가 구성 요소의 `allowUnknownProps` 를 무시, 문서 없음 | 문서화 또는 "하나라도 허용하면 허용" |
| A2-04 | `src/init.luau` | 커스텀 타입 작성에 필요한 `TSchema`/`TypeDef`/`TypeNamespace` 타입과 `SchemaFactory`/`TypeDefFactory`/`newNamespace` 가 공개되지 않음. tbox_squish 가 `AnySchema` 를 재선언 중 | 재수출하거나 "커스텀 타입 미지원"을 문서화 |
| A3-02 | `object.luau:18`, `unsafe.luau:13` | luau 0.734 new solver 에서 `Type.Object(props, { ... })` 처럼 옵션을 테이블 리터럴로 주면 타입 에러 (저장소 테스트에서도 발생). Unsafe 를 `<<T>>` 없이 쓸 때도 | `Object<Props>(props: Props, options: TObjectOptions?)` 로 시그니처 변경 |
| A4-01 | `types.luau:130,144` | `Type.Tuple(…)` 의 마지막 인자가 함수 호출이면 Union/Merge 의 Static 이 풀리지 않음 (`unsupported type pack type`). 저장소의 모든 Union/Merge 테스트가 이 형태. `test-todo.md` 의 "노이즈" 설명은 틀림 | 마지막 인자를 괄호로 감싸거나 지역 변수로 — 문서화하고 테스트에 적용, 정적 회귀 테스트 추가 |
| A5-01 | `types.luau:7-56`, `merge.luau:14`, `array.luau:13`, `optional.luau:11` | Singleton 태그 필드나 `Unsafe<<(x: number) -> ()>>` 콜백 필드가 스키마 안에서 두 단계 이상 중첩되면, 올바른 페이로드 리터럴도 타입 에러 (`"buy"` 가 `string` 으로 넓혀짐, 람다 인자 타입 없음). `Object{body = Union(...)}`, `Array(Object{g = Singleton})`, `Optional(Object{...})`, 최상위 `Static<Merge>` 등 흔한 RPC 형태가 해당. 같은 모양을 손으로 쓴 Luau 타입은 통과하므로 타입 함수 출력에 특유한 문제 | Merge 는 `_tup` 을 직접 읽는 단일 `MergeStatic` 타입 함수로 일부 해결(프로토타입 있음), 일반적으로는 `:: "buy"` 캐스트 우회를 문서화, 정적 회귀 테스트에 리터럴 구성 사례 추가 |
| B1-07 | `enumItem.luau:16-22,52` | `enumType` 미검증: `EnumItem("Material")` 이 `Enum.Material` 로 빌드되지만 실제 값은 전부 거부, EnumItem 을 넘기면 `Enum.Enum.Material.Plastic`. CLI 테스트가 문자열 mock 을 써서 오용을 정상처럼 보이게 함 | 팩토리에서 `typeof(enumType) ~= "Enum"` 이면 에러 (전역 없이 가능) |
| B1-08 | `instance.luau:23-24,50-51` | `Instance(nil, { exactClassName = true })` 가 className 을 추상 `"Instance"` 로 두어 모든 값을 거부 | 그 조합을 팩토리에서 에러 |
| B1-09 | `numberSequenceKeypoint.luau:8-23` | `minEnvelope` 없음 — 음수 Envelope 키포인트는 통과하지만 `NumberSequence.new` 는 거부 | `minEnvelope` 추가 (toFloat32 반올림) |
| B2-04 | `numberSequence.luau:104-114`, `numberSequenceKeypoint.luau:68-78` | `minValue`/`maxValue` 가 Envelope 를 무시 (실제 분포는 Value±Envelope) | Value 만 본다고 문서화하거나 Value±Envelope 검사 옵션 |
| B2-06 | `enumItem.luau:63-75` | `allowedItems` 는 배열로 순회하는데 RobloxApi.md:253 은 "집합" 사용을 안내 — 집합 형태로 주면 모두 거부, 빈 `{}` 도 경고 없이 모두 거부 | 문서를 "배열"로 정정, 빈 목록은 팩토리에서 거부 |
| B3-02 | `udim2.luau:135-164`, `types.luau:91` | UDim2 에 UDim 식 이름(`minScale`/`maxOffset`…)을 주면 타입 에러도 없이 무시됨. `Types.Merge` 옵션 타입이 모르는 키를 허용(`Type.Number({ maxx = 1 })` 도 통과) | 공용 이름을 축별 기본값으로 쓰거나 모르는 키를 거부, 장기적으로 봉인된 옵션 타입 |
| B3-03 | `instance.luau:20,30-33`, `enumItem.luau` | 명시적 타입 인자를 빼면 Static 이 `unknown` 인데 luauBuild 는 정확한 타입을 냄. `enumType: any?`, `allowedItems: { any }?` 가 느슨함 | 타입 인자가 필요함을 문서화, `enumType: Enum?`, `allowedItems: { ItemType }?` |
| B4-01 | `colorSequence.luau:6-14`, `colorSequenceKeypoint.luau:8-13` | 키포인트의 Color3 값을 제약하는 옵션이 없음 (기능 공백) | Color3 하위 스키마 또는 `notNan`/`clampedOnly` 옵션 |
| C1-05 | `tbox_squish/src/init.luau:21-24`, README, pesde.toml | "Squash 바인딩"이라고 하지만 실제 squish 어댑터는 없음 — squish SerDes 는 `ser`/`des`(+`type`,`name`) 형태이고 `Squish.record`/`opt` 가 SerDes 식별·내성에 의존 | `tbox_squish/squish` 어댑터를 제공하거나 예시를 문서화, 설명 문구 정정 |

---

## 4. 문서

| ID | 위치 | 내용 |
| --- | --- | --- |
| A2-09 | `packages/tbox/README.md:1,41` | 첫 문장이 잘림, 사용법/API 절 없음, Merge 를 "합집합"으로 설명(교집합이 맞음), 개발 메모와 `<!-- 부분집합 Partial 필요 -->` 가 섞여 있음 (C1-07 합침) |
| B1-04 | `rect.luau:57`, `RobloxApi.md:176-178` | "Rect.new 는 Min <= Max 를 강제하지 않으므로" 주석이 4절과 반대. NaN 이어도 `normalizedOnly` 는 실패할 수 없음 |
| B2-05 | `instance.luau:75-83` | `requiredChildren` 이 이름만 봄 (Humanoid 라는 이름의 Folder 도 통과) — 문서에 없음 |
| C1-06 | 루트 `README.md:20-21` | tbox_squish 를 "스캐폴드"로 표기 (compile 은 구현됨), CLAUDE.md 안에서도 "구현 진행 중"/"실제 구현"이 엇갈림 |
| C1-08 | `packages/tbox/TODO.md:5-6,13-14` | 이미 구현된 "TMerge 구현", "Map 구현"이 미완료로 남음 |
| C1-09 | `RobloxApi.md:39,260` | UDim 을 "미존재"로 표기 (구현·등록돼 있음) |
| C1-10 | `RobloxApi.md` 2절 | 옵션 "후보" 이름이 실제 구현과 다름 (DateTime `min`/`max`/`notFuture` vs `minUnixTimestampMillis`/…, Vector `isFinite` 미구현 등) — 무엇이 실제로 있는지 알 수 없음 |
| C1-11 | 루트 `CLAUDE.md` "워크스페이스 구조" | 모든 패키지에 `test/`, `default.project.json` 이 있다고 하지만 tbox 에만 있음 |
| C2-02 | `tbox_squish/src/init.luau:43-63`, README | Codecs 계약에 와이어 포맷 요구가 빠짐: record 는 필드 순서를 결정적으로 정해야 함, Union 태그 = 1부터 세는 구성 요소 번호(분기 순서가 곧 와이어 포맷), 여러 최상위 값을 push 하면 역순으로 pop |
| C2-04 | 루트 `CLAUDE.md` pesde 절 | pesde 0.7.4 가 매번 출력하는 `not having a roblox_sync_config_generator script ... might cause issues with linking` 경고가 문서에 없음 |
| — | `packages/tbox/test-todo.md:87-89` | `StaticTuple ... unsupported type pack type` 을 fflag 노이즈로 설명 — A4-01 에 따라 틀림 (이전 세션의 판단 오류) |

---

## 5. 스타일 / 사소한 것

- **에러 메시지 문구 불일치** (A1-19, B1-10): `required object property 'b' not exist.`(문법, 마침표), Array `allowed length is 2`(맥락 없음),
  Map 이 키를 "index" 라 부르고 항목 수를 "length" 라 부름, 메시지에 키를 이스케이프 없이 삽입. Roblox 쪽은 형제 타입끼리 같은 조건의
  문구가 다르고(ColorSequence vs NumberSequence, nan 메시지 3종), 대문자로 시작하는 메시지(numberRange, numberSequence*, vector2/3
  magnitude, instance, enumItem)가 "소문자 시작" 규칙 위반.
- **영어 주석·죽은 코드** (A1-18): array/map 머리말 "Inner must not be nil"(사실도 아님), object.luau:118, union.luau 의 주석 처리된 이전 시그니처.
- **`local` 대신 `const`** (A1-17 `singleton.luau:25`, B1 `enumItem.luau:19-22`).
- **tbox_squish 에러 문자열** (C2-01): 한국어가 섞이고 접두사가 `tbox_squish.compile:` / `tbox_squish:` 로 다름.
- **옵션 이름** (B1-11): CFrame `positionMin`/`positionMax` 만 수식어가 앞에 옴 (`minPositionMagnitude`, `minSize` 등과 반대).
- A1-12 `Singleton(nil)` 은 nil 을 받지만 canBeNil 이 false · A3-06 `Singleton(nan)` 은 무엇과도 일치 안 함
- A1-13 Union/Merge 가 튜플 입력을 검증 안 함 (평범한 테이블, Object 가 아닌 Merge 멤버 → 나중에 내부 에러)
- A1-15 Merge 타입 에러가 스키마를 `TObject` 로 표시 · A1-16 `registerType` 이 `format`/`clone`/`_types` 같은 멤버를 덮어쓸 수 있음
- A2-06 `clone()`/`registerType()` 반환 타입이 평범한 `TypeNamespace` 라 복제본의 팩토리가 타입 없음
- A2-07 `format()` 이 옵션을 전혀 보여주지 않음, 빈 Object 가 `{  }` · A2-08 nil 가능 키 스키마 허용 (`Map(Nil())` → `{ [nil]: number }`)
- A3-04 Merge 는 생성 시 props 를 복사하지만 formatter 는 살아 있는 구성 요소를 따라감 — 생성 후 변경 시 불일치
- A3-05 TObjectPropsFlatten 이 Optional 필드를 `read b / write b` 로 쪼갬
- A5-02 경로는 잎까지 잘 보고하지만 **키 자체**가 잘못된 경우엔 그 키를 밝히지 않음 (`map key type check failed.`,
  `objects cannot have non-string keys`, `arrays cannot have non-numeric keys`) — A1-11 과 겹쳐 잘못된 키를 찾을 수 없음
- B3-04 `orthonormalEpsilon` 미검증, det = 0 을 "mirrored" 로 보고, UDim `scaleOnly`+`offsetOnly` 동시 지정 시 `UDim(0,0)` 만 통과
- B4-02 `min/maxKeypoints` 가 엔진 범위(2..20) 밖이어도 팩토리 경고 없음
- C1-13 tbox_squish/tbox_remote 에 테스트·`default.project.json` 없음, `mise run test` 는 tbox 만 실행
- C1-14 `tbox_remote/src/collect.luau` 가 0바이트 (require 하면 에러) · C1-15 패키지 버전/설명 불일치 (정보성)
- C1-16 `.gitignore` 의 맨 `luau` 패턴이 어디에 있든 `luau` 라는 이름을 무시 (`/luau` 의도로 보임)
- C2-03 tbox_squish 주석 맞춤법 ("알 필요가 자체가") · C2-05 우회 방법 참고 경로가 저장소 밖(`~/Projects/quad/...`)
- C1-12 `packages/tbox/core.603689` (20MB core dump) — 이전 세션에서 `pesde run test` 패닉으로 생긴 것으로, 이번 리뷰 중 삭제함

---

## 확인된 정상 동작 (리뷰어들이 점검했고 문제없던 것)

- `Util.escapeLuauString`/`indent`/`toFloat32`, `validUtf8Only`(overlong·surrogate·U+10FFFF 초과 거부), 에러 클로저 캡처
- `init.luau` 교차 타입 주석과 실제 등록 타입(31개 + Tuple) 일치, 17개 Roblox 팩토리의 옵션 복사·이름 일치
- Merge 의 키 충돌은 정적·런타임 모두 뒤쪽 구성 요소가 이김
- typeof 위조 불가, 모듈 로드 시 Roblox 전역 참조 없음, DateTime 상수·경계·음수 `%`, Enum vs Enums 구분
- tbox_squish 왕복 ~30종 (중첩 Optional, 숫자 키 Map, 구멍, Singleton false/nil, Union 속 Union, Merge 의 Merge, NUL 문자열 등), 필드 순서 독립성
- `pesde install --locked` 후 lockfile 불변, mise task 동작

## 결정 사항 (2026-10-06)

리뷰 후 논의에서 정한 수정 방향입니다. 나머지 항목은 아래 "제안하는 수정 순서" 와 각 항목의 수정 제안을 따릅니다.

1. **Union/Object (A2-01, C1-04)** — `allowUnknownProps` 가 꺼져 있으면 모르는 필드를 **타입 검사**에서 거부합니다.
   모르는 필드 허용 여부는 공변성을 허용하느냐의 문제이므로 제약이 아니라 타입의 일부로 봅니다. 확장 Object 를
   상위 타입으로 받으려면 `allowUnknownProps = true` 가 필요합니다 (breaking). Union 은 계속 타입 검사로만 분기를 고릅니다.
2. **Array 구멍 (A1-06)** — 키는 1..n 연속 양의 정수만 허용하고 구멍을 금지합니다. 내부 스키마가 nil 을 허용하면
   (`canBeNil`) 팩토리에서 에러를 냅니다. Luau 에 null 과 진짜 배열이 없어서 생기는 표현력 손실로 받아들입니다.
3. **메타테이블 입력 (A2-03)** — `next`/`rawget`/`rawlen` 으로 실제 필드만 검사합니다 (메타테이블은 무시).
4. **커스텀 타입 API (A2-04)** — `Type.Base`(`SchemaFactory`, `TypeDefFactory`)와 `TSchema`/`TypeDef`/`TypeNamespace` 타입을 공개합니다.
5. **Tuple API (A4-01)** — 정적 회귀 테스트(A2-05)를 먼저 만든 뒤, 배열 API(`Type.Union({ a, b })`)를 시험해보고 결정합니다.
   그때까지는 "마지막 인자를 괄호로" 우회법을 문서화합니다.
6. **팩토리 검증 정책** — 모순되거나 표현할 수 없는 옵션은 생성 시 `error(…, 2)` 로 거부합니다.
7. **NaN** — 경계가 설정돼 있으면 NaN 은 실패합니다 (`not (v <= max)` 형태). 경계가 없으면 기존처럼 통과합니다.

## 진행 상태 (2026-10-06)

`11148b5` 이후 커밋들로 처리했습니다. 각 커밋 본문 끝에 해당 리뷰 ID 가 적혀 있습니다 (`git log 11148b5..HEAD`).

- **처리함**: A1-01~A1-19, A2-01~A2-09, A3-01~A3-06, A5-01(우회법 문서화 + 정적 테스트 고정), A5-02, B1-01~B1-11,
  B2-01~B2-06, B3-01, B3-02, B3-04, B4-02, B4-03, C1-01~C1-04, C1-06~C1-12, C1-14, C1-16, C2-01~C2-04
- **결정됨**: A4-01 (Tuple 마지막 인자 — 정적 테스트에 고정). Pack + 괄호 규칙을 유지하고 배열 API 는 채택하지 않음
  (desk Q32, 근거는 `docs/union-array-api.md`). 업스트림 luau#2386 이 고쳐지면 정적 테스트가 알려 줌
- **2026-11-27 처리**: B4-01 (ColorSequence/ColorSequenceKeypoint 의 `color` 옵션: Color3 스키마를 받아 키포인트의 Value 를
  검사. desk Q33 에서 플래그 복사 대신 스키마 옵션으로 결정)
- **2026-11-23 처리**: B3-03 (`EnumItem` 의 `enumType: Enum?`, `allowedItems: { ItemType }?`, 타입 인자 없이도 `allowedItems`
  에서 추론. Instance 는 문서화 유지), C2-05 (저장소 밖 경로가 있던 `test-todo.md` 삭제), NEW-09 (Merge 는 Object/Merge 만
  받는 제한으로 README 에 문서화. 사용자 종류의 참여는 Q29 에서 설계하지 않기로 확정), C1-05 (`squishCodecs`), C1-13 (`test-squish`, `test-remote`)
- **Studio 재확인**: 2026-11-23 에 `cli-core`/`cli-roblox`/`studio` 세 파트를 다시 돌려 모두 OK, pending 0 (지연 실패 v2,
  EnumItem 타입 조임 이후). 청크 크기는 106~130KB 였고 Studio MCP 서버에 직접 보내면 받아들였습니다.

## Gemini(agy) 리뷰 — 1차 (roots)

`.claude/tools/agy-delegate.sh` 로 Gemini 3.8 Flash high 에게 "리뷰 항목들의 근본 원인 묶기 + 틀 밖에서 보기" 를 맡겼습니다.
아래 판정은 메인 세션이 직접 재현·검토한 결과입니다.

**근본 원인 묶음 (Gemini 제안, 메인 동의)** — 리뷰 항목들은 다섯 가지 뿌리로 묶입니다: ① 타입/제약 2단계 분리와 Union 의
첫 분기 고착, ② IEEE 754·float32·기하 수치 모델의 추상화 부재(NaN, float32, multipleOf, Region3), ③ 팬텀 타입 + 타입 함수
방식과 new solver 의 마찰(정적 항목 전부), ④ 팩토리 사전조건 검증 부재, ⑤ Lua 테이블 의미론(메타테이블, 구멍)과 스키마
모델의 격차. ②④⑤ 는 이번 수정에서 공통 헬퍼(`Util.toFloat32`/`checkCount`/`checkOrder`/`describeKey`, raw 접근)로
대부분 정리됐고, ①③ 은 설계 결정이 남아 있습니다.

| Gemini 주장 | 판정 | 메모 |
| --- | --- | --- |
| 신규1 커스텀 네임스페이스 타입을 컨테이너에 넣을 수 없음 | **확인 (기존 한계)** | 문서화된 한계(재귀는 기본 네임스페이스). Array/Map 팩토리의 `canBeNil` 검사 때문에 실패 시점이 생성으로 앞당겨졌을 뿐 되던 기능이 사라지진 않음. 근본 해결은 훅에 네임스페이스를 넘기는 리팩터 — **결정 필요** |
| 신규2 Map `maxItems` 를 넘어도 전체 순회 | **확인** | `maxItems = 2` 에 5만 항목: 내부 타입 검사 100,001회(7ms). 개수는 제약이라 타입 검사 뒤에만 보는 구조 — 원격 페이로드용으로 개수 상한을 먼저 볼지 **결정 필요** |
| 신규3 재귀 스키마 불가 | 확인 (문서화된 미지원) | 기능 제안 (`Type.Recursive`/`Ref`) |
| 신규4 깊은 페이로드로 스택 오버플로 DoS | **기각** | 프로브가 스키마 자체를 1만 단계로 만들었음. 재귀 없는 스키마에서는 검사 깊이가 스키마 깊이를 넘지 않아 페이로드로 유발 불가 |
| 신규5 `Array(Union(Optional(Number), String))` 거부는 과도함 | **기각** | 그 Union 은 실제로 nil 을 받으므로 원소가 nil 일 수 있음 — 결정 2(구멍 금지)대로의 정상 동작 |
| 신규6 구조화된 에러 경로 없음 | 확인 (설계) | `tbox_remote` 에서 필요할 수 있는 기능 제안 |
| 신규7 이종 튜플/가변 인자 스키마 없음 | 확인 (설계) | `tbox_remote` 설계 때 검토할 기능 제안 |
| 신규8 태그 Union 이 분기 수에 선형 | 확인 (성능) | 50번째 분기가 1번째보다 28배 느림. `DiscriminatedUnion` 기능 제안 |
| 신규9 Union 실패 시 클로저 할당 | 확인 (경미) | 실패 1회당 약 3.5µs. 우선순위 낮음 |
| 신규10 squish 가 제약만 다른 분기를 죽은 분기로 인코딩 | **부분 기각** | tbox 의 Union 자체가 같은 값을 거부함(첫 분기가 타입으로 선택된 뒤 제약 실패). squish 고유 문제가 아니라 "제약만 다른 분기는 쓸 수 없다" 는 Union 설계의 귀결 — 문서화 대상 |

## Gemini(agy) 리뷰 — 1차 (regress)

리뷰 이후의 수정 커밋들(`bd55380..f550c88`)을 Gemini 에게 검토시킨 결과입니다. 판정은 메인 세션이 현재 코드 기준으로
직접 재현·확인했습니다.

| Gemini 주장 | 판정 | 처리 |
| --- | --- | --- |
| BUG-1 multipleOf 허용 오차가 몫 5천억 이상에서 0.5 를 넘어 무엇이든 통과 | **확인 (이번 수정의 회귀)** | 비례 항을 `2e-15·|q|` 로 (`9209c02`) |
| BUG-2 strictKeypointOrder 가 중간 키포인트의 NaN Time 통과 | **확인** | 순서 검사에서 NaN Time 거부 (`1521f65`) |
| BUG-3 `Singleton(nil)` 이 Array 의 구멍 가드 우회 | 해당 없음 | 검토 시점 이후 `Singleton(nil)` 자체를 팩토리에서 거부함 (`dc355a8`) |
| RISK-1 multipleOfOffset 의 NaN/inf 미검증 | 확인 | 팩토리에서 거부 (`9209c02`) |
| RISK-2 네이티브 vector 에 float32 경계·notInf 누락 | 확인 (vector 성분도 float32 임을 실측) | `b4dc423` |
| RISK-3 Region3 경계 옵션의 음수 미검증 | 확인 | 팩토리에서 거부 + min ≤ max (`a09757b`) |
| RISK-4 StaticName 의 any 처리 누락으로 Merge 정적 검사 오류 | **재현 안 됨** | any 멤버가 있으면 튜플 전체가 any 가 되어 그 경로에 닿지 않음. 정적 테스트로 고정 (`5f0bc75`) |
| NIT-1 Map 테스트가 파싱만 해서 실패할 수 없음 | 확인 | 해당 단언 삭제 (`5f0bc75`) |
| NIT-2 float32 "한 칸 바깥" 실패 검사 누락 | 확인 | 네 파일에 추가 (`5f0bc75`) |

## Gemini(agy) 리뷰 — 2차 (regress2 · adversary2)

**regress2** — 1차 이후 수정(`f550c88..10d4e36`) 검토

| 주장 | 판정 | 처리 |
| --- | --- | --- |
| NEW-01 registerType 반환이 제네릭이 아니라 체이닝 뒤 팩토리 타입 유실 | 확인 | 제네릭으로 (`731ebb5`) |
| NEW-02 `Static<unknown>` 이 never | 확인 | unknown 반환 (`731ebb5`) |
| NEW-03/04 Roblox 팩토리 11곳에 min ≤ max 검증 없음 | 확인 | `Util.checkOrder` 적용 (`9b01d32`) |
| NEW-05 ColorSequence 순서 메시지에 실제 값 없음 | 확인 | NumberSequence 와 같게 (`091b7b9`) |
| NEW-06 NumberSequence 에 minEnvelope 없음 | 확인 | 추가 (`e45dbe9`) |
| NEW-07 잘못된 nameMatch 패턴 일부가 팩토리를 빠져나감 | 알고 있음 | 검사 시점에 실패 메시지로 처리·문서화됨. 빈 문자열 탐침의 한계 |
| NEW-08 allowedItems 집합 형태가 팩토리를 통과 | 확인 | 배열이 아니면 거부 (`2fa1fc1`) |
| NEW-09 Merge 가 Object/Merge 태그만 받음 | 설계 | 커스텀 객체형 스키마의 Merge 참여는 별도 설계 필요 (정적 검사도 이름으로 판별) |
| NEW-10 NaN 경계(`max = 0/0`)가 경계를 무력화 | 확인 | `Util.checkOrder` 가 NaN 경계 거부 (`731ebb5`) |
| NEW-11 모르는 필드가 여럿이면 보고 순서 비결정 | 확인 (경미) | 알려진 이슈에 포함 |
| NEW-12 `newNamespace` 로 만든 네임스페이스에 Tuple/Base 없음 | 경미 | `newNamespace` 는 공개 API 가 아님 |

**adversary2** — 공격자 시점과 처음 쓰는 사용자 시점

| 주장 | 판정 | 처리 |
| --- | --- | --- |
| A-1 공유 참조(DAG) 페이로드로 지수적 순회 | 확인 (원격 불가 추정) | 원격 직렬화는 참조를 펼쳐 보내므로 그 크기면 전송 불가. 프로세스 내부 값 검증에만 해당 — 순회 예산은 기능 제안 |
| A-2 `Number({ min = 0 })` 가 `math.huge` 를 통과 | 확인 | **결정 필요** (경계가 있으면 유한값만 받을지) |
| A-3 `-0` 이 `min = 0` 통과 | 확인 (수학적으로 정상) | README 주의 사항 (`2fe80dd`) |
| A-4 `allowUnknownProps` 로 받은 값에 추가 필드가 남음 | 확인 | README 주의 사항 (`2fe80dd`). 정리 유틸은 기능 제안 |
| A-5 NUL·바이너리 문자열 통과 | 확인 | README 주의 사항 (`2fe80dd`) |
| B-1 숫자 Singleton 의 Static 이 never | 확인 | number 로 (`651216d`) |
| B-2 Tuple 을 Object 필드에 넣으면 내부 에러 | 확인 | Object 팩토리가 비스키마 거부 (`26198ab`) |
| B-3 README 에 Roblox 타입·`<<T>>` 설명 없음 | 확인 | README 보강 (`2fe80dd`) |
| B-4 Partial 없음 | 기능 제안 | |
| B-5 빈 칸 인벤토리 표현 | 확인 | Map 패턴 README 안내 (`2fe80dd`) |
| B-6 태그 Union 실패 메시지가 모든 분기를 나열 | 확인 | DiscriminatedUnion 기능 제안과 함께 |

## 결정 사항 (2026-10-07)

8. **무한대 (agy A-2)** — 의도된 동작입니다. 숫자 스키마의 `min`/`max` 는 수학적 정의역 `min ≤ x ≤ max` 이고 `inf` 는
   `min = 0` 을 만족합니다. 유한값만 받으려면 `notInf`/`isFinite` 를 씁니다 (그래서 이 옵션들이 따로 있음). NaN 은 어떤
   정의역에도 속하지 않으므로 경계가 있으면 거부하는 기존 정책(결정 7)과 모순되지 않습니다.
9. **개수 상한 (agy roots 신규2)** — 타입 검사에 넣지 않습니다. Luau 타입(Static)과 luauBuild 로 표현할 수 없는 조건을
   타입 검사에 두면 비대칭이 됩니다. 대신 원격 검증용 별도 진입점(크기 상한을 깊은 검사보다 먼저 보는 `validate` 류)을
   둡니다 — 중첩 컨테이너까지 지키려면 단일 패스가 필요해서, 아래 10 의 재설계 위에서 만듭니다.
10. **네임스페이스 / 스키마 표현 (roots 신규1, A1 계열 다수)** — 사용자는 tag 디스패치 + 네임스페이스 구조 자체를 근본
    원인으로 봅니다. 스키마가 메서드를 가지는 구조(interface)로 가고, 선례(stl-luau 의 Trait, quad 의 Brand)를 조사해
    **시제품을 하나** 먼저 보기로 했습니다. 조사 결과는 `docs/redesign-precedents.md`.
    → 2026-10-07 시제품(브랜치 `proto/method-schemas`)을 보고 **이 방향으로 확정**. 직렬화된 스키마에 메타테이블을 다시
    붙이는 hydrate 입구를 원하되, 나중에 breaking change 가 나지 않도록 종이 설계를 먼저 했습니다
    (`docs/hydration-design.md`). → 같은 날 **보류**: 스키마 직렬화가 당장 필요한지 근거가 부족해 계획으로만 접고, 다시 꺼낼 때
    정할 것을 문서 머리에 정리했습니다. 이식은 그 요구사항 없이 API 정규화부터 진행합니다.
    → 2026-10-07 이식 완료: 네임스페이스(registry/base) 제거, 모든 스키마가 Kind 메서드를 가짐 (`docs/api-normalization.md`).
11. **다음 기능** — tbox_squish 테스트·어댑터, Partial, 구조화된 에러 경로. DiscriminatedUnion 과 Tuple 배열 API 는 TODO.
    (구조화 에러와 Partial 은 10 의 재설계와 얽혀 있어 그 뒤에 진행)

## 제안하는 수정 순서

1. **런타임 정확성** — NaN 계열(A1-01, B1-02, B1-03, B2-02), Array 키 검사(A1-06), Union 분기 재시도(A2-01, squish 포함),
   Map 싱글톤 키(A3-01), Region3 축 절댓값(B1-01), multipleOf(A1-02, A1-03). 대부분 국소 수정이고 테스트 추가가 쉽습니다.
2. **원격 페이로드 대비** — 메타테이블 정책(A2-03), Union 성능(A1-10), squish 분기 번호 검증(C1-02)과 계약 문서화(C1-03),
   `format` 범위 강제(A1-04). `tbox_remote` 착수 전에 필요합니다.
3. **정적 타입 계층** — 정적 회귀 테스트 기반(A2-05)을 먼저 만들고 A4-01, A5-01, A1-09, A2-02, A3-02 를 고칩니다.
   이 계열은 리뷰가 소진되지 않았으므로, 기반을 만든 뒤 한 번 더 집중 점검하는 것을 권합니다.
4. **팩토리 검증과 API 정리** — A1-05, B1-06~08, B2-03, B2-06, B3-02 등. 옵션 이름 변경(B1-11)은 첫 publish 전에.
5. **문서·스타일** — README 완성, RobloxApi.md 정리, 메시지 문구 통일(테스트 기대값도 함께 갱신).

## Gemini(agy) 리뷰 — 3차 (base `81c45c2`, 2026-10-06)

| ID | 판정 | 처리 |
| --- | --- | --- |
| BUG-01 단일 경계의 NaN 성분 | 확인 | `8a1abdc` 성분별 checkOrder 를 무조건 호출 |
| BUG-02 multipleOf 허용 오차 > 0.5 | 확인 | `e4441ae` 정수는 정확한 나머지, 소수는 오차 상한 0.01 |
| BUG-03 EnumItem allowedItems 구멍/0 키 | 확인 | `d5050c5` |
| BUG-04 Region3 NaN 부피 | 확인 | `8bf138c` |
| BUG-05 형제 타입 함수의 unknown | 확인 | `1caafc9` |
| RISK-01 음수 상한 | 확인 | `ee6f1f0` `Util.checkNonNegative` |
| API-01 registerType 새 팩토리 타입 | 확인 (한계) | `a4a6eb7` 문서화 + expect-error 고정. 결정 10 재설계에서 해소 예정 |
| API-02 컨테이너 비스키마 인자 | 확인 | `7968475` `Util.checkSchema` |
| RISK-02 DateTime NaN millis | 확인 | `8e2f200` |
| NIT-01 | 확인 | `f31d5cd` |

3차에서도 새 bug 가 나왔으므로(대부분 이전 수정의 형제 누락) 4차를 돌릴 가치가 있습니다.

## Gemini(agy) 리뷰 — 4차 (base `c9f90a4`, 2026-10-12, 메서드 기반 이식 검증)

| ID | 판정 | 처리 |
| --- | --- | --- |
| REG-01 Merge `children()` 이 구성 요소가 아니라 합친 필드를 돌려줌 | 이식 전과 같은 동작 (회귀 아님) | 의미를 문서화하고 테스트로 고정 (`d6ee746`). 구성 요소는 `schema.components` |
| REG-02 Merge 필드 실패 메시지가 "object property" | 기각 (Object 메서드를 재사용하는 의도된 결과) | 테스트 주석에 명시 |
| REG-03 Object 검사 순서가 내장 tag 목록에 고정 | 확인 | `d6ee746` `children()` 유무로 판단 |
| REG-04 `inspectInner` 반환 타입의 `?` | 확인 (nit) | `d6ee746` |
| HOLE-01 사용자 Kind 의 `checkType` 이 `false` 를 돌려주면 전부 통과 | 확인 (bug) | `d6ee746` `Type.Kind` 가 반환값 확인 |
| HOLE-02 메서드가 잘못된 타입을 돌려주면 엉뚱한 곳에서 크래시 | 확인 | `d6ee746` 같은 래퍼 |
| HOLE-03 `New` 에 얼린 data | 확인 | `d6ee746` 복사해서 사용 |
| HOLE-04 인스턴스가 얼려 있지 않음 | 확인 | `d6ee746` `New` 가 `table.freeze` |
| HOLE-05 `__metatable` 로 `isSchema` 위조 | 기각 | 신뢰 경계가 아님 (스키마는 원격 입력이 아니라 개발자 코드가 만든다). 인스턴스마다 등록하면 막을 수 있지만 생성 비용이 든다. CLAUDE.md 에 명시 |
| HOLE-06 내장 tag 로 사용자 Kind 생성 | 확인 | `d6ee746` 내장 tag 예약. 사용자 Kind 끼리의 중복은 허용 (레지스트리가 없음) |
| HOLE-07 다른 Kind 의 메서드에 스키마를 넘기면 크래시 | 기각 | 오용. `kind.methods` 는 내부 재사용용 |
| TEST-01 삭제된 base/registry 테스트가 지키던 성질 | 확인 | `d6ee746` 메타 전파, 선택 메서드 오버라이드, nil 을 받는 사용자 Kind 의 컨테이너 연동 |
| TEST-02 Union/Merge 메서드 단언 누락 | 확인 | `d6ee746` |
| OPT-01 문서에 남은 옛 이름 | 확인 | `d6ee746` (루트 CLAUDE.md 는 `5ae6d5f` 에서 이미 수정) |
| OPT-02 모르는 옵션이 조용히 무시됨 | 확인 (risk) | `d6ee746` 런타임에서 거부. 정적으로는 잡을 수 없음: new solver 가 테이블 리터럴의 남는 키를 검사하지 않는다 (Merge 결과·교집합·직접 쓴 테이블 타입 모두, 2026-11-19 정정). 런타임 거부가 유일한 방어 |
| TYPE-01 `New<<T>>` 의 T 미검증 | 기각 | Luau 에 제네릭 상한이 없음. 명시적 타입 인자의 한계 |
| TYPE-02 `children()` 을 `{ Schema<unknown> }` 로 | 기각 (불가능) | 시도 결과 "Recursive type being used with different parameters" |
| TYPE-03 `checkConstraints` 의 인자를 `T` 로 | 기각 | T 가 인자 위치에 들어가면 `Schema<T>` 의 공변성이 깨진다 (`Schema<number>` 를 `Schema<unknown>` 자리에 못 넘김) |
| tbox_squish 대조 | 문제 없음 | — |

런타임 결함(HOLE-01)이 하나 나왔고 나머지는 방어·테스트 보강입니다. 이식 자체의 동작 회귀는 발견되지 않았습니다.
OPT-02 의 정적 검사는 위 이유로 불가능해 과제에서 뺍니다 (2026-11-19).

## Gemini(agy) 리뷰 — 5차 (base `4380bb1`, 2026-11-23, 지연 실패 경로 버그 사냥)

qwreey-delegate 로 한 메커니즘(검사가 돌려주는 `LazyFailure` 와 컨테이너의 조립)만 공격시켰다. 원문과 메인의 검증은
`.claude/audit/agy/2026-11-23-lazy-failure-5.md`.

| ID | 판정 | 처리 |
| --- | --- | --- |
| LAZY-01 Map/Array/Object 의 키 거부 경로가 `Util.describeKey` 를 검사 시점에 불러 Union 분기 거부가 약 2배 느림 | 확인 (bug, 메인이 sonnet 리뷰 수정에서 만든 것) | `Util.describeKeyNow`: 테이블, userdata 키만 지금 표시를 만들고 원시 키는 함수 안에서. 0.63µs -> 0.32µs (실패 객체 전 0.28µs). 회귀 테스트 추가 |
| I2~I6 불변식 (중복 호출, 변이 후 호출, 중첩 Union 경로, Merge/Partial, 사용자 종류, squish) | 실측 통과 | 변경 없음 |
| lute 2000단계 중첩 메시지 OOM (`ulimit -v 4000000`) | 참고 | `indent` 의 O(깊이²) 문자열. 원격 입력은 크기 사전 검사의 `maxDepth` 가 막는다 (`docs/remote-design.md`) |
