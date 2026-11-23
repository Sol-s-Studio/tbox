# API 정규화안 (2026-10-07, 확정)

메서드 기반 스키마로 옮기면서(리뷰 문서 결정 10, 시제품 브랜치 `proto/method-schemas`) 공개 API 의 모양과 이름 규칙을
한 번에 정리합니다. 아직 publish 전이라 breaking 비용이 가장 싼 시점입니다. 스키마 hydrate 는 보류이므로
(`docs/hydration-design.md`) 여기서는 다루지 않습니다.

## 1. 스키마 인스턴스의 메서드

| 지금 | 제안 | 비고 |
| --- | --- | --- |
| `Type:runtimeTypeCheck(s, v)` | `s:checkType(v)` | Union 분기 선택에 쓰는 타입 검사 |
| `Type:runtimeConstraintCheck(s, v)` | `s:checkConstraints(v)` | 타입 검사를 통과한 값에만 의미 |
| (없음 — 두 호출을 직접 이어야 함) | `s:check(v)` | 타입 → 제약. **가장 흔한 용도라 가장 짧은 이름** (TypeBox `Value.Check` 와 같은 의미) |
| (없음) | `s:is(v): boolean` | `check` 의 불리언판. 메시지가 필요 없을 때 |
| `Type:luauBuild(s)` | `s:luau()` | Luau 타입 소스 문자열 |
| `Type:format(s)` | `s:format()` + `tostring(s)` | `__tostring` 메타메서드로도 같은 값 |
| `Type:canBeNil(s)` | `s:isNilable()` | 결정 6 에서 개명 |
| `Type:inspectInner(s)` | `s:children()` | 안쪽 스키마 목록 (없으면 빈 배열) |

- 실패 결과는 `Type.LazyFailure?` (`() -> Failure`) 입니다. 처음엔 메시지를 만드는 클로저 `(() -> string)?` 였고, 구조화 에러
  경로(결정 11)를 붙이면서 부르면 얼린 실패 객체(`message()`/`path()`/`leaf()`, phase)를 만드는 함수로 바뀌었습니다
  (`docs/error-path-design.md` "v2").
- 메서드의 `self` 는 `any` 로 선언합니다 (new solver 의 자기 참조 시그니처 문제, `docs/redesign-precedents.md`).

## 2. 라이브러리 표면 (`Type`)

- 팩토리: `Type.Number(options)` 등 지금과 같음. `Type.Union`/`Type.Merge` 의 `Type.Tuple(...)` 인자는 그대로 둡니다
  (배열 API 실험은 TODO, A4-01).
- 커스텀 타입: `Type.Kind(tag, methods, optionNames?)` 와 `Type.New<<T>>(kind, options, data)`, 스키마 판정 `Type.isSchema(v)`.
  내장 타입도 같은 함수로 만들어집니다.
- 정적 타입: `Type.Static<S>`, 모든 스키마의 공통 타입 `Type.Schema<T>` (`read __inner: T` 로 공변).
  타입별 이름 `Type.TNumber` 등과 옵션 타입 `Type.TNumberOptions` 는 유지합니다.
- **삭제**: `Type:clone`, `registerType`, `Type.Base`(`SchemaFactory`/`TypeDefFactory`), `TypeNamespace`, `TypeDef<F>`,
  `defaultUntypedNamespace`. 네임스페이스로 하던 일은 Kind 로 대체됩니다.
- `Type` 은 메서드를 가진 객체가 아니라 평범한 모듈 테이블이 됩니다 (`Type:` 호출이 사라짐).

## 3. 옵션 이름 규칙

### 3.1 수치 경계 — 이미 대부분 지켜짐, 규칙으로 명시만

- 값 자체의 경계는 `min`/`max`, 값에서 파생된 양의 경계는 `min<양>`/`max<양>` (`minBytes`, `minMagnitude`, `minTime`).
- 모두 **포함** 경계이고 수학적 정의역입니다 (결정 8: `inf` 는 `min = 0` 을 만족).
- 개수는 종류별 단위를 이름에 씁니다: 배열·Map 은 `Items`, 문자열은 `Bytes`(2026-11-19 에 `Length` 에서 바꿈)와 `utf8.len` 의 UTF-8 문자 수 `Utf8Chars`(`Chars` 만으로는 인코딩을 모르고, `Codepoints` 는 허용 범위처럼 읽혀 피함), 시퀀스는 `Keypoints`.

| 지금 | 제안 | 이유 |
| --- | --- | --- |
| Array `fixedLength` | `exactItems` | 같은 스키마의 `minItems`/`maxItems` 와 단위 이름을 맞춤 |

### 3.2 불리언 제약 — 지금 다섯 가지 문체가 섞여 있음

지금: `xOnly`(10개: `integerOnly`, `orthonormalOnly`, `validUtf8Only` …), `notX`(`notNan`, `notInf`), `isFinite`,
`disallowEmpty`, `envelopeMustBeZero`, `withinRobloxRange`, `strictKeypointOrder`, `exactClassName`, `allowUnknownProps`.

**제안 규칙**: 불리언 옵션은 기본값 `false` 이고, 켜면 값이 만족해야 할 성질을 `<성질>Only` 로 적습니다 (가장 많이 쓰인
문체). 예외는 **허용을 넓히는** 옵션으로 `allow<무엇>` 을 씁니다 (`allowUnknownProps` 하나).

| 지금 | 제안 | 비고 |
| --- | --- | --- |
| `notNan` (Number, Vector, Vector2/3, CFrame, Color3) | 그대로 (예외) | 4절 결정 2 |
| `notInf` | 그대로 (예외) | |
| Number `isFinite` | **삭제** | `true` 는 `notNan + notInf` 와 같고, `false`("유한하면 안 됨")는 쓸모가 없음 |
| NumberRange `disallowEmpty` | `nonEmptyOnly` | |
| NumberSequenceKeypoint `envelopeMustBeZero` | `zeroEnvelopeOnly` | |
| DateTime `withinRobloxRange` | `robloxRangeOnly` | |
| `strictKeypointOrder` (Number/ColorSequence) | `sortedKeypointsOnly` | |
| Instance `exactClassName` | `exactClassOnly` | 켜면 `IsA` 대신 `ClassName ==` |
| 나머지 `xOnly` 10개 | 그대로 | |

`notNan`/`notInf` 는 NaN·무한대를 따로 끄는 경우가 실제로 있어서(무한대는 허용하고 NaN 만 거부) 하나로 합치면 표현력이
줄어듭니다. 선택지는 아래 4절.

## 4. 결정 (2026-10-07)

1. 검사 메서드: `check`(타입 → 제약) / `checkType` / `checkConstraints` / `is` — 1절 그대로.
2. 불리언 문체: `<성질>Only` 로 통일하되 `notNan`/`notInf` 는 예외로 유지. `isFinite` 삭제. 3.2 표의 나머지 이름 변경 적용.
3. `__tostring` = `format()`.
4. 옵션 이름 변경은 타입별 이식 커밋에서 함께 합니다.
5. 이식 중 생긴 이름 (2026-10-07 사용자 확인): 메서드 이름과 겹치는 데이터 필드를 피하려고 Number `format` → `encoding`
   (`TNumberEncoding`, le/be 가 들어가는 바이너리 표현이라 인코딩), Unsafe `canBeNil` → `nilable`.

6. 공개 API 네이밍 검토 뒤 (2026-11-19, 데스크 Q11~Q15, `.claude/audit/01-naming-api/summary.md`): `canBeNil()` → `isNilable()`
   (Unsafe 옵션 `nilable` 과 어근 통일), Instance `nameMatch` → `namePattern`, String `minLength`/`maxLength` → `minBytes`/`maxBytes`
   (바이트 단위라서; 글자 수 제한은 나중에 다른 이름으로), `Type.Tuple` → `Type.Pack`. `id` 는 명세·문서화 도구의 참조 이름용 예약 필드로 유지.

## 4-1. 결정 전 질문 (기록용)

1. **검사 메서드 이름** — `check`(타입+제약) / `checkType` / `checkConstraints` / `is` 조합으로 갈지.
2. **불리언 문체** — `<성질>Only` 로 통일할지, 그리고 `notNan`/`notInf` 를 어떻게 부를지
   (`nanFreeOnly`/`finiteOnly` 같은 `Only` 형 / `notNan` 유지 예외 / `allowNan = false` 처럼 허용형).
3. **`__tostring`** — `tostring(schema)` 가 `format()` 결과를 돌려주게 할지.
4. **이름 바꾸기 범위** — 3.1/3.2 의 옵션 이름 변경을 메서드 이식과 같은 작업에서 할지(한 번에 breaking), 따로 할지.

## 5. 이식 순서 — 2026-10-07 완료 (`b73bdf5`, `bfa5f7b`, `8d8a9cb`, 컨테이너·registry 제거 커밋)

남은 것: Studio 스위트 재실행.

1. `src/kind.luau`(Kind/New/isSchema/공통 메서드)와 `Type.Schema<T>`.
2. Number/String/Boolean/Nil/Any/Singleton/Unsafe → Optional/Array/Map/Object/Merge/Union → Vector → Roblox 17개.
   각 단계에서 `test/schema/*` 와 `test/static/*` 를 새 API 로 옮기고 `mise run check` 를 통과시킨 뒤 커밋합니다.
3. 다 옮긴 뒤 registry/base 삭제, README·CLAUDE.md·RobloxApi.md·tbox_squish(`schema.tag`/필드 이름은 유지되므로 호출부만) 갱신,
   Studio 스위트 번들 갱신.
