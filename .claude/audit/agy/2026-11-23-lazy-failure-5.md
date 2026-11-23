---
format: 1
title: agy 5차 - 지연 실패(LazyFailure) 메커니즘 버그 사냥
description: Gemini 가 4380bb1 의 지연 실패 경로를 공격함. 발견 1건(원시 키의 표시를 검사 시점에 만들어 Union 분기 거부가 2배 느림)을 메인이 재현하고 고침, 나머지 불변식은 실측으로 통과
---
> Snapshot 2026-11-23. May differ from now; check current files and git log before relying on it.

# 메인 세션의 검증 (먼저 읽을 것)

실행: `qwreey-delegate` agy(`gemini-3.8-flash-high`), worktree 모드, base `4380bb1`, 과제 B(좁은 버그 사냥). 보고서는 계약된 JSON 블록 없이
끝났지만 발견에 file:line 과 재현 명령이 있어 메인이 직접 재현했다.

| 항목 | agy 주장 | 메인 확인 |
| --- | --- | --- |
| I1 위반: Map 4곳, Array, Object 의 키 거부 경로가 `Util.describeKey(key)` 를 검사 시점에 부름 | 원시 키에도 문자열 이스케이프를 즉시 수행, Union 거부 약 2배 느림 | **재현.** `/tmp/tbench/k_*.luau` (luau 0.734 `-O2`, 5회 중 최선): `Map\|Map` 문자열 키 거부 0.28µs(실패 객체 전) / 0.63µs(4380bb1), `Array\|Object` 0.24 / 0.56. 원인은 sonnet 리뷰 발견(Instance 키의 `Name` 이 바뀌는 문제)을 모든 키에 적용한 메인의 수정. 고침: `Util.describeKeyNow` 가 테이블, userdata 키만 지금 만들고 원시 키는 함수 안에서 만든다. 고친 뒤 0.32 / 0.27 / 0.25µs(Object\|Map 숫자 키), 46개 실패 입력 메시지 동일, 회귀 테스트(`__tostring` 이 바뀌는 테이블 키) 추가 |
| I2~I6 (중복 호출, 변이 후 호출, 중첩 Union/Optional 경로, Merge/Partial, 사용자 종류 반환 검사, squish 호환) | 실측 통과 | agy 의 프로브(`diff.patch` 의 `test/probe_agy.luau`)를 읽어 확인. 저장소에는 넣지 않음 (test/failure.luau 가 같은 성질을 덮는다) |
| lute 에서 2000단계 중첩 메시지가 `ulimit -v 4000000` 아래 OOM | 참고 | 결함 아님. `indent` 가 단계마다 안쪽 메시지를 복사해 O(깊이²) 문자열. 2000단계 실패 메시지는 비현실적이라 두되, 크기 사전 검사(`docs/remote-design.md`)의 `maxDepth` 가 원격 입력에서 이 깊이를 막는다 |
| `checkConstraints` 를 타입 검사 없이 직접 부르면 런타임 에러 | 참고 | 문서화된 호출 규약(호출자 책임). 변경 없음 |

guard: exit 0, 작업 트리 변경은 프로브 파일 하나. 메인 저장소의 HEAD 변화(4380bb1 -> 3c5da71)는 메인 세션이 그 사이 설계 문서를 커밋한 것.

---

# agy 보고서 원문

# TBox 지연 실패(LazyFailure) 메커니즘 결함 점검 보고서

- **기준 커밋**: `4380bb1cf9120b66288692a658684291cbcc1846` (`4380bb1`)
- **점검 범위**: `packages/tbox/src/kind.luau`, `packages/tbox/src/schema/json/{object,array,merge,partial}.luau`, `packages/tbox/src/schema/{map,optional,union,string}.luau`, `packages/tbox/src/schema/roblox/instance.luau`, 및 `packages/tbox_squish/src/init.luau` (I6 확인)
- **계약 기준**: `packages/tbox/CLAUDE.md` ("검사 실패 (Failure)"), `docs/error-path-design.md` ("v2: 끝까지 지연되는 실패"), `packages/tbox/README.md` ("실패 다루기")

---

## 요약

대부분의 지연 실패 불변식(I2~I6, 중복 호출 시 새 얼린 객체 생성, 테이블/mock Instance 변경 후 검사 시점 상태 보존, `Union`/`Optional`/`Merge`/`Partial` 경로 및 phase 전파, `UserKind` 반환값·phase 검사, 500/1000단계 중첩, `tbox_squish` 호환)은 실측으로 정상 동작함을 확인했습니다.

다만 **불변식 I1** ("검사는 실패 단계당 최대 클로저 1개만 할당하고, 사용자가 함수를 부르기 전에는 실패 객체나 포맷된 문자열을 만들지 않는다")과 관련해, `Map`의 모든 실패 경로(4곳) 및 `Array`/`Object`의 잘못된 키 경로에서 **원시 불변 키(`string`, `number`, `boolean`)에 대해서도 검사 시점에 `Util.describeKey(key)` (및 `pathKey(key)`)를 즉시 호출하여 문자열 포맷과 `string.gsub` 이스케이프를 수행하는 결함**을 확인했습니다. 특히 `Union`이 `Map` 또는 `Array` 분기를 거부하는 정상 핫패스에서 `fail()`이 한 번도 불리지 않는데도 거부 비용이 약 2배로 증가함을 실측했습니다.

---

## 발견된 결함

### 1. [I1 위반] `Map` (및 `Array`/`Object` 비정상 키 경로)에서 `LazyFailure` 호출 전에 `Util.describeKey(key)` 로 포맷된 문자열을 즉시 생성함

- **위치**:
  - `packages/tbox/src/schema/map.luau:53-57` (`runtimeTypeChecker` 키 실패)
  - `packages/tbox/src/schema/map.luau:63-67` (`runtimeTypeChecker` 값 실패)
  - `packages/tbox/src/schema/map.luau:80-84` (`runtimeConstraintChecker` 키 실패)
  - `packages/tbox/src/schema/map.luau:90-94` (`runtimeConstraintChecker` 값 실패)
  - `packages/tbox/src/schema/json/array.luau:44-48` (`runtimeTypeChecker` 잘못된 키)
  - `packages/tbox/src/schema/json/object.luau:103-107` (`runtimeTypeChecker` 문자열이 아닌 키)
- **근거 코드 인용**:

`packages/tbox/src/schema/map.luau:51-68`:
```luau
            -- 키의 tostring 은 Instance 의 Name 처럼 바뀌는 값을 읽을 수 있으므로 경로 키와 표시 문자열은 검사 시점에 만든다
            const failed: Kind.LazyFailure = keyCheck
            const at = pathKey(key)
            const shown = Util.describeKey(key)
            return function()
                return Kind.WrapFailure(at, failed(), `map key {shown} type check failed.`, "key")
            end
        end

        const valueCheck = schema.value:checkType(innerValue)
        if valueCheck then
            const failed: Kind.LazyFailure = valueCheck
            const at = pathKey(key)
            const shown = Util.describeKey(key)
            return function()
                return Kind.WrapFailure(at, failed(), `map value type check failed at key {shown}.`, "value")
            end
        end
```

`packages/tbox/src/schema/json/array.luau:41-49`:
```luau
        if typeof(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            -- 실패가 가리키는 자리는 그 키다. 경로에 넣을 수 있는 문자열과 숫자만 남기고, 그 밖은 nil 로 둔다
            const keyType = typeof(key)
            const pathKey = if keyType == "string" or keyType == "number" then key else nil
            const shown = Util.describeKey(key)
            return function()
                return Kind.TypeFailure(`array keys must be positive integers, but got key {shown}`, pathKey)
            end
        end
```

`packages/tbox/src/util.luau:75-80`:
```luau
function module.describeKey(key: any): string
    if typeof(key) == "string" then
        return `"{module.escapeLuauString(key)}"`
    end
    return `{tostring(key)} ({typeof(key)})`
end
```

- **문제 설명 (실측)**:
  - `docs/error-path-design.md:24` ("실패해도 **문자열은 요청할 때만** 만든다") 및 `packages/tbox/CLAUDE.md:149-150` ("검사는 실패하는 단계마다 클로저 하나만 만들고 실패 객체는 만들지 않습니다")와 달리, `Map` 은 키가 `string`/`number`/`boolean` 같은 불변 원시값인 경우에도 검사 시점에 `Util.describeKey(key)` 를 즉시 호출합니다.
  - 특히 `string` 키에서는 `Util.escapeLuauString` (`string.gsub`)과 문자열 보간이 `checkType`/`checkConstraints` 도중 즉시 실행됩니다. (`Object` 의 문자열 키 실패 경로인 `object.luau:115, 128, 138, 162` 가 `Util.escapeLuauString(key)` 를 클로저 내부로 지연시킨 것과 대조됩니다.)
  - `Array` (`array.luau:45`) 역시 `Union(Pack(Array(Number()), Object({ ... })))` 처럼 JSON 배열|객체 유니온에 객체가 들어와 `Array` 분기가 문자열 키로 거부될 때마다 `Util.describeKey(key)` 를 즉시 실행합니다.
  - `table` 이나 `Instance` 처럼 `tostring(key)` 가 이후 변할 수 있는 비원시 키만 검사 시점에 `pathKey`/`Util.describeKey` 를 캡처하면 되며, 불변 원시 키(`string`, `number`, `boolean`)까지 검사 시점에 포맷할 필요가 없습니다.

- **실측 벤치마크 (`luau -O2 packages/tbox/test/probe_agy.luau`)**:
  - 수정 전 (현재 코드):
    - `mapUnion 200k best: 0.1198s (0.599us/call)` (`Union(Pack(Map(String, Number), Map(String, String)))` 에 `{ some_long_map_key = "text" }`)
    - `arrUnion(bad string key) 200k best: 0.1116s (0.558us/call)` (`Union(Pack(Array(Number), Object({ some_long_map_key = String })))` 에 같은 입력)
  - 실험 수정 후 (원시 키 `string`/`number`/`boolean` 은 클로저 안으로 지연, 비원시 키만 검사 시점 캡처 — 측정 후 원복함):
    - `mapUnion 200k best: 0.0600s (0.300us/call)` (약 **2.0배** 단축)
    - `arrUnion(bad string key) 200k best: 0.0519s (0.259us/call)` (약 **2.15배** 단축)

- **권장 수정 방향 (제안)**:
  - `map.luau` (타입/제약 4곳), `array.luau:45`, `object.luau:104` 에서 `type(key)` 가 `"string"`, `"number"`, `"boolean"` 인 불변 키는 원시 키 값만 캡처하고 `Util.describeKey(key)` (및 `boolean` 의 `tostring` 인 `pathKey(key)`) 호출을 `return function() ... end` 내부로 옮기는 것을 제안합니다.

---

## 검증 결과 (항목별 정리)

### 1. 전체 스위트 및 정적 분석 (실측)
- `( ulimit -v 4000000; timeout 600 luau packages/tbox/test/run.luau )` → exit code `0`, `all schema tests passed.`
- `( ulimit -v 4000000; timeout 600 bash -c 'cd packages/tbox && lute run test/run.luau' )` → exit code `0`, `all schema tests passed.`
- `( ulimit -v 4000000; timeout 600 bash -c 'cd packages/tbox && lute run scripts/analyze.luau' )` → exit code `0`, `static analysis passed.`
- `( ulimit -v 4000000; timeout 600 stylua --check packages )` → exit code `0`

### 2. 프로브 테스트 (`packages/tbox/test/probe_agy.luau`) 실측 항목
- **중복 호출 및 불변성 (I2)**: `Object` + `Optional` + `Union` + `Map` + `Array` 및 `String` 제약 실패에서 `LazyFailure` 를 2회 호출했을 때 바깥 노드·Union 노드·`branches` 배열·각 분기 `Failure` 가 매번 새 얼린 테이블로 생성되고 메시지가 동일함 (`[PASS] double_call_freshness_and_frozen`, `[PASS] string_constraint_lazy`).
- **검사 후 입력 변이 (I2)**: `Object` 필드 값 수정/누락 필드 추가/미허용 필드 제거, `Map` 테이블 키 내부 수정, mock `Instance` 의 `Name` 및 `FindFirstChild` 결과 변경 후 `LazyFailure()` 호출 시 모두 검사 시점의 상태를 보고함 (`[PASS] mutation_after_check`, `[PASS] instance_mock_mutation`).
  - **미완/추정**: `luau` CLI 에 Roblox `Instance` 전역이 없으므로 실제 Roblox `Instance` 에 대한 `Instance.checkType` (`ClassName`/`IsA`) 분기는 CLI 에서 실행하지 못함 (`packages/tbox/src/schema/roblox/instance.luau:31-58` 코드상 `ClassName` 은 불변 프로퍼티이므로 안전할 것으로 **추정**).
- **`Union` 중첩 및 `Optional` 조합 (I3, I4)**: `Object -> Optional -> Union -> Union -> Object` 에서 타입 실패 시 `path()` 가 `{ "item" }` 에서 멈추고 `phase == "type"`, 제약 실패 시 선택된 분기를 통과해 `{ "item", "x" }` 와 `phase == "constraint"` 를 유지함. `tostring(failure)` 와 `Failure:message()` 의 다단 들여쓰기도 일관됨 (`[PASS] union_in_union_and_optional_paths`).
- **`Union` 분기의 잘못된 `UserKind` 함수 및 phase 혼합 (I4, I5)**:
  - `checkType` 이 문자열을 돌려주는 함수를 반환한 `UserKind` 가 `Union` 첫 분기일 때, 두 번째 분기가 맞으면 오류가 나지 않고, 둘 다 틀려도 `is()` 는 `false` 만 반환하며, 반환된 `LazyFailure()` 를 부를 때 `kind '...' method 'checkType' failure function must return a failure, but got string` 으로 거부됨 (`[PASS] user_kind_bad_fn_and_phase_mix`).
  - `UserKind.checkType` 안에서 `self.inner:check(v)` 를 호출해 `WrapFailure` 에 `ConstraintFailure` 를 감싼 경우에도 `WrapFailure` 가 `cause.phase` 를 물려받고 `checkedFailureMethod` 가 `failure.phase ~= "type"` 를 잡아 거부함 (`[PASS] user_kind_bad_fn_and_phase_mix`).
- **`Merge` 및 `Partial` (I3, I4)**: `Merge` 와 `Partial(Merge(...))` 는 `Object.kind.methods` 를 공유하며 비테이블 실패 시 자기 `schema:format()` (`TMerge<...>` / `TObject<...>`) 을 출력하고 `path()` / `phase` 가 동일하게 동작함을 확인 (`[PASS] merge_and_partial`).
- **깊은 중첩 (500/1000/2000 단계)**: `luau` 에서 500, 1000, 2000단계 `Object` 중첩의 `check()` → `lazy()` → `path()` → `tostring()` 이 스택 오버플로 없이 통과 (`luau` VM 호출 깊이 한계 내). 단 `lute` 에서는 `ulimit -v 4000000` 환경에서 2000단계 `indent` 문자열 누적(메시지 길이 ~4MB, 단계별 재귀 누적) 시 `not enough memory` 발생 (500/1000단계는 통과).
- **`checkConstraints` 직접 호출 (규약 외 입력)**: `String:checkConstraints(123)` 은 `#value` 에서 런타임 에러, `Union:checkConstraints(true)` 는 맞는 분기가 없어 `nil` 반환, `Array:checkConstraints({ [1] = "abcd", [true] = "x" })` 는 클로저를 반환하고 호출 시 `WrapFailure` 의 `checkKey` 에서 `failure key must be a string, a number or nil, but got boolean` 에러 발생 (문서상 호출자 책임 영역).
- **에러 레벨 (`error(..., 2|3)`)**: `TypeFailure`, `ConstraintFailure`, `WrapFailure` 의 인자 검증 오류는 모두 `error(..., 2|3)` 으로 호출 지점을 정확히 가리킴. (참고: 지연 실패 메커니즘 자체는 아니나 `Type.Partial(Obj, { bad = 1 })` 의 옵션 오류는 `Kind.New` 의 `error(..., 3)` 이 `partial.luau:59` 를 가리킴을 코드상 확인 — 범위 외 참고 사항.)
- **`tbox_squish` 호환 (I6, 실측)**: `packages/tbox_squish/src/init.luau:128` 은 `schema.components[index]:checkType(value)` 의 `nil` 여부만 확인합니다.

---

## 작업 중 복사 및 변경한 파일

- **임시 복사 후 삭제한 파일** (I6 `tbox_squish` 검증용):
  - `/code/Projects/tbox/packages/tbox_squish/roblox_packages/{squish.luau,tbox.luau,.pesde/anexpia+squish}` 를 작업 트리 내 임시 디렉터리 `.scratch_squish/roblox_packages/` 로 복사하고 `tbox` 는 현재 작업 트리의 `packages/tbox/src` 를 복사해 `luau` 및 `lute` 로 `tbox_squish` 스위트를 실행한 뒤 `.scratch_squish/` 를 삭제했습니다 (둘 다 `all tbox_squish tests passed.` exit code `0`).
- **작업 트리에 생성·남긴 파일**:
  - `packages/tbox/test/probe_agy.luau`: 지연 실패 엣지 케이스 검증 및 `Map`/`Array` 벤치마크용 프로브 스크립트.
  - `REPORT.md`: 본 점검 보고서.
- **실험 후 원복한 파일**:
  - `packages/tbox/src/schema/map.luau`, `packages/tbox/src/schema/json/array.luau`: I1 개선 효과 측정을 위해 임시 수정 후 벤치마크하고 즉시 원래 코드로 되돌렸습니다 (`git diff` 비어 있음).
