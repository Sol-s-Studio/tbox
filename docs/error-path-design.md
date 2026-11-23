# 구조화된 에러 경로 설계 (종이 설계, 2026-10-12) — (b) 로 결정 (2026-11-19), v2 끝까지 지연되는 실패로 구현 (2026-11-23)

리뷰 문서 결정 11 의 "구조화 에러 경로"입니다. 실패의 모양은 공개 API 라서 나중에 바꾸면 breaking 이므로,
구현 전에 안을 비교합니다. 아직 publish 전이라 지금이 바꾸기 가장 싼 시점입니다.

## 지금

검사 실패는 메시지를 만드는 클로저 `Failure = () -> string` 입니다. 컨테이너는 안쪽 실패를 감싼 새 클로저를 돌려주고,
부르면 들여쓰기된 문자열이 나옵니다.

```
object property 'items' constraint check failed.
  array element constraint check failed at index 2.
    object property 'price' constraint check failed.
      number too small. minimum allowed value is 0
```

사람이 읽기엔 좋지만 프로그램이 쓸 수 없습니다: 어느 필드가 틀렸는지(`items[2].price`)를 얻으려면 문자열을 파싱해야
합니다. 폼 검증(필드 옆에 에러 표시), 원격 요청 거부 사유의 구조화 로깅, 테스트의 "어디서 실패했나" 단언이 모두 막힙니다.

## 요구

1. 실패 위치를 경로(`{ "items", 2, "price" }`)로 얻는다.
2. 성공 경로의 비용은 그대로 0, 실패해도 **문자열은 요청할 때만** 만든다 (Union 이 분기를 시도하며 실패가 정상 흐름).
3. 지금의 사람이 읽는 메시지를 그대로 얻을 수 있다.
4. 사용자 정의 종류(`Type.Kind`)가 실패를 만들기 쉽다.

## 안

### (a) 클로저 유지 + 별도 진입점

`Failure` 는 그대로 두고 `schema:explain(value)` 가 `{ path, message }` 를 돌려준다.

- 장점: 기존 코드가 하나도 안 깨진다.
- 단점: 컨테이너마다 검사 로직이 두 벌(클로저용, 경로용)이 되거나, 결국 내부 표현을 구조화하고 클로저를 그 위의 껍데기로
  만들게 된다 — 그러면 (b) 를 숨겨서 하는 것과 같다. 사용자 정의 종류도 두 메서드를 구현해야 한다.

### (b) 실패를 구조화된 객체로 (권장)

```luau
export type Failure = {
    read key: (string | number)?,     -- 이 단계가 내려간 자리 (필드 이름, 배열 인덱스, Map 키). 잎이면 nil
    read cause: Failure?,             -- 안쪽 실패 (연결 리스트). 잎이면 nil
    read branches: { Failure }?,      -- Union: 분기별 실패
    read phase: "type" | "constraint",
    message: (self: any) -> string,   -- 지금과 같은 들여쓰기된 전체 메시지
    path: (self: any) -> { string | number },   -- 가장 안쪽 실패까지의 경로
    leaf: (self: any) -> Failure,     -- 가장 안쪽 실패 (leaf:message() 는 한 줄)
}
```

- 만드는 쪽: `Kind.fail(describe)` (잎, `describe` 는 문자열 또는 문자열을 만드는 함수), 컨테이너는
  `Kind.failAt(key, cause, describe)`. 테이블 하나를 만들 뿐 문자열은 만들지 않는다 (요구 2: 클로저 할당 1번 → 테이블
  할당 1번으로 비용이 비슷).
- 쓰는 쪽: `failure()` → `failure:message()`, 경로는 `failure:path()`. 메시지 문자열은 지금과 같게 유지할 수 있어
  테스트의 기대 문자열은 그대로 두고 호출부(`Helper.expectFail` 과 직접 호출하는 곳)만 바꾼다.
- Union 은 "어느 분기도 안 맞음"이라 경로가 하나로 정해지지 않는다. `path()` 는 Union 에서 멈추고 `branches` 로 분기별
  실패를 준다 (나중에 DiscriminatedUnion 이 생기면 맞는 분기의 경로를 그대로 이어줄 수 있다).
- 단점: `failure()` 를 부르던 모든 코드가 깨진다 (breaking). 사용자 정의 종류는 클로저 대신 `Type.fail(...)` 을 돌려줘야 한다.

### (c) 호출 가능한 테이블 (`__call`)

(b) 의 객체에 `__call` 을 달아 `failure()` 도 계속 동작하게 한다.

- 장점: 호환과 구조를 둘 다 얻는다.
- 단점: 같은 일을 하는 방법이 둘(`failure()` 와 `failure:message()`)이 된다. new solver 에서 `__call` 메타테이블 타입은
  `setmetatable<T, MT>` 로 써야 하고, 선례 조사(`docs/redesign-precedents.md`)가 경고한 "메타테이블 타입 + 교집합" 문제 영역이다.
  사용자가 평범한 클로저를 돌려주는 것도 받아주려면 Kind 가 모든 검사 호출을 한 번 감싸야 해서 성공 경로에 함수 호출이 하나 더 생긴다.

## 권장: (b)

- "일반적인 모양"입니다 (이슈 객체에 경로와 메시지가 있는 형태). API 정규화(`docs/api-normalization.md`)에서 메서드 기반으로
  통일한 방향과도 맞습니다 — `failure:message()`.
- (a) 는 결국 내부에서 (b) 를 하게 되고, (c) 는 호환을 위해 타입과 성능에 빚을 집니다. publish 전이라 호환이 살 것이 없습니다.

## 같이 정해야 할 것

1. **안 선택** — (a) / (b) / (c).
2. **경로 원소** — 문자열(Object 필드, Map 문자열 키)과 숫자(배열 인덱스, Map 숫자 키)를 그대로 둘지. Map 의 키가
   문자열·숫자가 아닐 때(예: Vector3 키)는 `tostring` 한 값을 넣을지 값 자체를 넣을지.
3. **Map 의 키 실패와 값 실패 구분** — "키가 틀림"과 "그 키의 값이 틀림"을 경로만으로는 구분할 수 없다. `phase` 처럼
   `target: "key" | "value"` 필드를 둘지.
4. **`phase` 를 실패마다 둘지** — 전체 검사(`check`)에서 타입 실패인지 제약 실패인지 알 수 있게.
5. **값 포함 여부** — 지금 메시지는 값을 일부 포함한다 (`but got 3`). 구조화 필드로 실패한 값 자체(`value`)까지 줄지는
   별개다. 원격 입력을 로그에 남길 때 값이 그대로 실리는 문제가 있어 기본은 넣지 않는 쪽을 권장.
6. **여러 실패 수집** — 지금은 첫 실패에서 멈춘다. 폼 검증은 모든 필드의 실패를 원하기도 한다. 이번 범위에서는 하지 않되,
   (b) 의 모양이 나중에 `check` 의 "전부 수집" 변형을 추가하는 것을 막지 않는지 확인 (막지 않는다: Failure 목록을 돌려주면 됨).

## 영향 범위 ((b) 로 갈 때)

- `src/kind.luau`: `Failure` 타입, `fail`/`failAt`, 렌더러(`message`), `path`/`leaf`.
- 모든 `src/schema/**`: `return function() return ... end` → `return Kind.fail(function() ... end)` (기계적), 컨테이너 6개는
  `failAt` 으로.
- 테스트: `Helper.expectFail` 과 `failure()` 직접 호출부. 기대 문자열은 유지. 경로 단언 테스트 추가.
- tbox_squish: 실패를 만들지 않으므로 영향 없음 (`checkType` 의 nil 여부만 본다).
- 결정 9 의 크기 사전 검사도 같은 Failure 를 쓰게 된다.

## 결정과 구현 사양 (2026-11-19) — v2 로 대체됨

> 이 절의 모양(필드, 메서드, phase 규칙, 메시지)은 v2 에서도 그대로입니다. 바뀐 것은 "실패 객체를 언제 만드나" 와 생성자 인자
> (문자열 + 선택 `key`) 뿐입니다 (아래 v2).

Q7 에서 (b) 와 위 "같이 정해야 할 것" 의 권장을 모두 골랐습니다: 키는 문자열·숫자 그대로, 그 밖의 Map 키는 `tostring`,
Map 은 `target` 으로 키·값 구분, 값은 넣지 않음, 여러 실패 수집은 범위 밖.

### 모양 (Q12, Q16 반영)

```luau
export type Phase = "type" | "constraint"
export type Failure = {
    read key: (string | number)?,     -- 이 단계가 내려간 자리. 잎, Optional 처럼 자리가 없는 감싸기는 nil
    read target: ("key" | "value")?,  -- Map 단계에서만: 키 자체가 틀렸나, 그 키의 값이 틀렸나
    read cause: Failure?,             -- 안쪽 실패. 잎이면 nil
    read branches: { Failure }?,      -- Union 타입 실패: 분기 순서대로의 실패
    read phase: Phase,                -- 모든 노드에 있다. 잎은 만들 때 정하고, 감싸기는 cause 의 것을 물려받는다
    message: (self: any) -> string,   -- 지금과 글자 하나까지 같은 들여쓰기된 전체 메시지
    path: (self: any) -> { string | number },  -- key 가 있는 단계만 바깥부터. Union 타입 실패에서 멈춘다
    leaf: (self: any) -> Failure,     -- cause 를 끝까지 따라간 실패 (Union 타입 실패면 그 노드 자신)
}
```

- 만들기 (공개, `Type.*` 와 `Kind.*` 같은 이름):
  - `TypeFailure(describe)` / `ConstraintFailure(describe)`: 잎. phase 가 이름으로 정해진다.
  - `WrapFailure(key, cause, describe, target?)`: 감싸기. phase 는 `cause.phase`. key 가 nil 이면 경로에 안 들어간다.
  - `isFailure(v)`: 판정 (isSchema 와 같은 메타테이블 방식).
  - Union 의 분기 실패 묶음은 내부 전용 생성자로 만든다 (phase "type").
  - `describe` 는 문자열 또는 문자열을 돌려주는 함수다. 값을 끼워 넣는 메시지는 함수로 넘겨, 성공 경로뿐 아니라 Union 의 정상
    실패에서도 문자열을 만들지 않는다.
- 실패는 얼린다 (만든 뒤 바뀌지 않으므로 공유해도 안전).
- Map 의 키가 문자열·숫자가 아니면 `key` 에 `tostring(key)` 를 넣는다. 값은 어떤 필드에도 넣지 않는다.
- 렌더링: 감싸기 단계의 `describe` 는 자기 머리말 한 줄(`object property 'a' type check failed.`)만 만들고, `message()` 가
  안쪽 메시지를 `Util.indent` 로 붙인다. Union 은 `branch i: <분기 메시지>` 를 줄마다 붙인다. 그래서 테스트의 기대 문자열은 그대로다.
- Union 의 경로 규칙: 타입 실패는 "어느 분기도 안 맞음"이라 Union 노드가 `branches` 를 들고 `path()` 가 거기서 멈춘다.
  제약 실패는 타입 검사로 분기가 이미 정해졌으므로 Union 노드 없이 그 분기의 실패를 그대로 돌려주고, 경로가 분기 안으로 이어진다
  (지금 `union.luau` 의 제약 검사와 같은 동작).
- `Type.Kind` 의 반환값 확인은 "nil 또는 함수" 에서 "nil 또는 Failure" 로 바뀐다. 평범한 클로저를 돌려주면 그 자리에서 에러.
- 비용: 지금은 실패마다 클로저 1개. 문자열 describe 면 테이블 1개, 함수 describe 면 테이블+클로저 2개다. 성공 경로는 0 그대로.

### 결정 경위

- Q9: 처음엔 `check()` 가 돌려준 맨 바깥에만 두기로 했다가, 같은 Failure 타입이 위치에 따라 phase 가 있고 없는 비균질 재귀라 Q16 에서
  "잎이 갖고 감싸기가 물려받음" 으로 바꿨다. 트리 안 phase 가 같은 건 내장 종류의 관례일 뿐이고 사용자 Kind 에선 섞일 수 있다.
- Q10 → Q12: 세 모델 계열 네이밍 검토(`.claude/audit/01-naming-api/summary.md`) 뒤 `TypeFailure`/`ConstraintFailure`/`WrapFailure`.

## v2: 끝까지 지연되는 실패 (2026-11-22 제안, 2026-11-23 Q23 에서 결정하고 구현)

### 왜 다시 하나

11-19 사양을 그대로 구현한 `8220d19` 는 메시지 문자열만 지연시키고, 실패 **구조**(테이블)는 실패하는 순간 단계마다 만듭니다.
그런데 Union 이 분기를 고르는 것은 정상 흐름이라, 거부한 분기마다 쓰이지도 않을 객체가 생깁니다. 요구 2("실패해도 문자열은 요청할
때만")를 문자열에만 적용한 것이 설계 결함이었습니다. 실측(luau 0.734, check 한 번):

| 경우 | 실패 객체 전 | `8220d19` |
| --- | --- | --- |
| 8분기 Object Union, 마지막 분기가 맞음 | 3.0µs | 6.4µs |
| 64개 Singleton Union(enum), 마지막 값 | 6.5µs | 16.6µs |
| 실패한 분기 하나당 | 0.37µs | 0.83µs |

중간에 올렸다 접은 땜빵: 내장 전용 빠른 생성자(안팎 불균형), Singleton 전용 값→분기 표(필드가 있는 enum 을 못 덮고 Luau 타입
표현과 무관), 지연 메서드와 즉시 메서드 두 벌(구현자가 정본을 두 번 구현).

### 원칙

1. **검사는 "부르면 실패 객체를 만드는 함수"를 돌려줍니다.** 실패 객체는 사용자가 그 함수를 부를 때 한 번 만듭니다. 반환을 함수로 두는
   것은 흔한 패턴이고, 실패 객체 도입 전의 `() -> string` 과 같은 모양입니다.
2. **구현은 한 벌, 안팎이 같습니다.** 내장 종류와 `Type.Kind` 로 만든 종류가 같은 규약, 같은 생성자를 씁니다. 컨테이너는 안쪽 스키마의
   함수를 자기 함수 안에서 부릅니다 (바닥 호출이 위로 타고 올라가는 클로저 조립).
3. **핫패스 비용은 실패 단계당 클로저 1개, 성공은 0.** 실패 객체 도입 전과 같습니다.
4. **실패 객체의 모양과 메시지는 11-19 사양 그대로입니다.** `phase`/`key`/`target`/`cause`/`branches`, `message()`/`path()`/`leaf()`,
   잎이 phase 를 갖고 감싸기가 물려받는 규칙, 글자 하나까지 같은 메시지.

### 모양

```luau
export type Phase = "type" | "constraint"
export type Failure = { ... }            -- 11-19 사양과 같음 (실패 객체)
export type LazyFailure = () -> Failure  -- 검사가 돌려주는 것. 부르면 실패 객체를 만든다

-- 스키마 메서드. 셋 다 같은 것을 돌려준다
check: (self, value) -> LazyFailure?
checkType: (self, value) -> LazyFailure?
checkConstraints: (self, value) -> LazyFailure?
is: (self, value) -> boolean
```

```luau
-- 사용하는 쪽
const fail = schema:check(value)
if fail then
    const failure = fail()
    warn(failure:message(), table.concat(failure:path(), "."))
end
```

생성자는 실패 객체를 만들 때(함수 안에서) 부르므로 `describe` 함수가 필요 없습니다. **문자열만 받습니다.**

```luau
Type.TypeFailure(message: string, key: (string | number)?): Failure
Type.ConstraintFailure(message: string, key: (string | number)?): Failure
Type.WrapFailure(key: (string | number)?, cause: Failure, header: string, target: ("key" | "value")?): Failure
Type.isFailure(v): boolean
```

### 규약 (종류를 구현하는 쪽, 내장과 사용자 공통)

```luau
-- 잎
const function runtimeTypeChecker(schema: TFoo, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "Foo" then
        return function()
            return Kind.TypeFailure(`Foo expected, but got {ty}`)
        end
    end
    return nil
end

-- 컨테이너: 안쪽 함수를 자기 함수 안에서 부른다
const inner = schema.inner:checkType(innerValue)
if inner then
    return function()
        return Kind.WrapFailure(key, inner(), `object property '{key}' type check failed.`)
    end
end
```

- 함수는 나중에 불리므로, 바뀔 수 있는 값(테이블 내용, Instance 의 `Name`, 배열의 빈 자리 번호)은 검사하는 시점에 지역 변수로 뽑아 둡니다.
  원시값과 Roblox 데이터타입은 그대로 읽어도 됩니다.
- 11-19 사양의 "`describe` 를 함수로 넘겨 지연" 규칙은 사라집니다. 지연은 바깥 함수가 맡습니다.

### 컨테이너별

| 종류 | 타입 검사 실패 | 제약 검사 실패 |
| --- | --- | --- |
| Object | 안쪽 실패: `WrapFailure(key, inner(), ...)`. 필수 필드 빠짐·허용되지 않은 필드·문자열 아닌 키: 잎 (`key` 는 아래 "경로") | 안쪽 실패를 감쌈 |
| Array | 원소: `WrapFailure(index, ...)`. 구멍: 잎, 빈 자리 번호는 검사 시점에 계산 | 원소를 감쌈. 개수 제한은 잎 |
| Map | 키 실패 `WrapFailure(k, inner(), ..., "key")`, 값 실패 `..., "value"`. 문자열·숫자가 아닌 키는 `tostring` | 같음. 개수 제한은 잎 |
| Optional | `WrapFailure(nil, inner(), ...)` (경로에 안 들어감) | 안쪽 것을 그대로 돌려줌 (지금과 같음) |
| Union | 거부한 분기의 함수를 모아 두고, 다 실패하면 `function() 각 함수를 불러 UnionFailure(branches, header) end`. 분기를 모으는 테이블은 첫 실패 때 만든다 (첫 분기가 맞으면 할당 0; 지금 코드는 매번 `table.create`) | 타입 검사로 고른 분기의 제약 실패를 그대로 돌려줌 (지금과 같음) |
| Merge, Partial | Object 의 메서드를 재사용하므로 따로 없음 | 같음 |

`UnionFailure` 는 내부 생성자로 둡니다. 사용자가 Union 류 종류를 만들 일이 생기면 그때 공개합니다.

### phase 와 규약 검사

- phase 는 생성자가 정합니다 (`TypeFailure` → "type", `ConstraintFailure` → "constraint", `WrapFailure` → `cause.phase`). 내장은 메서드마다 맞는
  생성자를 쓰므로 검사가 필요 없습니다.
- 사용자 종류(`Type.Kind`)는 지금처럼 반환값을 확인하는 래퍼를 거칩니다. 실패 시 반환값이 함수인지는 바로 보고(할당 없음), 만들어진 실패가
  `isFailure` 이고 phase 가 메서드와 맞는지는 **그 함수를 부를 때** 봅니다. 그래서 사용자 종류는 실패 단계당 래퍼 클로저 하나를 더 냅니다.
  이것은 내장에는 씌우지 않는 지금의 반환값 검사(`checkedMethod`, 4차 리뷰에서 받아들임)와 같은 종류의 비대칭이고, 성공 경로에는 없습니다.

### 경로 (Q18 을 여기서 정함)

`key` 의 뜻을 "이 실패가 가리키는 자리"로 둡니다. 감싸기에서는 내려간 자리, 잎에서는 그 실패가 말하는 멤버입니다.
- Object 가 직접 만드는 잎(필수 필드 빠짐, 허용되지 않은 필드)은 그 필드 이름을 `key` 로 갖습니다. 그래야 `{ user = { age = 1 } }` 의 경로가
  `user` 가 아니라 `user.name` 이 되어, 폼 검증에서 가장 흔한 실패가 필드를 가리킵니다. 메시지는 그대로입니다.
- Array 의 구멍은 빈 자리 번호를 `key` 로 갖습니다. Object 의 문자열이 아닌 키는 숫자면 `key`, 아니면 nil. Array 의 잘못된 키
  (문자열, 정수가 아닌 숫자 등)도 같은 규칙으로 문자열과 숫자만 `key` 에 남깁니다.
- 잎 생성자의 둘째 인자 `key` 가 이것입니다. 사용자 종류도 같은 방식으로 쓸 수 있습니다.

### 비용 모델과 목표

| 경로 | 실패 객체 전 | `8220d19` | v2 목표 |
| --- | --- | --- | --- |
| 성공 (중첩 Object) | 0 할당 | 0 할당 | 0 할당 |
| 실패 단계 하나 | 클로저 1 | 테이블 1 + 클로저 1, 얼리기, 인자 검사 | 클로저 1 |
| Union 이 분기 k 개를 거부 | 클로저 k + 테이블 1 | 테이블 k + 클로저 k + 테이블 1 | 클로저 k + 테이블 1 |
| 실패 객체를 만들 때 (`fail()`) | (없음, 문자열만) | 이미 만들어져 있음 | 단계마다 테이블 1 + 문자열 |

받아들이는 기준: 위 표 첫 두 행의 벤치(`/tmp/tbench` 의 세 경우와 enum 64, Result 꼴 Union)가 **실패 객체 전 수치의 잡음 범위 안**.
숫자는 적용 전후를 같은 스크립트로 재서 커밋 메시지에 남깁니다.

### 실측 (2026-11-23, luau 0.734 `-O2`, check 한 번, 7회 중 최선)

| 경우 | 실패 객체 전 | `8220d19` | v2 |
| --- | --- | --- | --- |
| 중첩 Object 성공 | 824k/s | 812k/s | 817k/s |
| 8분기 Object Union, 마지막 분기 | 3.01µs | 5.96µs | 3.06µs |
| 32분기 Object Union, 마지막 분기 | 11.42µs | 24.47µs | 11.29µs |
| 64개 Singleton Union(enum), 마지막 값 | 6.75µs | 15.40µs | 6.75µs |
| 64개 Singleton Union, 첫 값 | 0.27µs | 0.23µs | 0.14µs |
| Result 꼴(`Err \| Ok`, 필드 있는 분기), Ok | 1.20µs | 1.36µs | 1.20µs |
| 실패, 메시지 안 만듦 | 2.35M/s | 1.37M/s | 2.49M/s |

기준을 만족합니다. enum 첫 값이 더 빨라진 것은 거부한 분기를 모으는 테이블을 첫 실패 때 만들기 때문입니다 (전에는 매번 만들었음).
메시지는 46개 실패 입력에서 실패 객체 전 구현과 글자 하나까지 같았습니다 (테이블 주소만 다름).

### 바꾼 범위 (`ab85b2e` 기준)

- `src/kind.luau`: `LazyFailure` 타입, 메서드 반환 타입, 생성자에서 `describe` 제거(문자열 + 선택 `key`), `check`/`is` 는 모양 그대로,
  사용자 종류 래퍼는 "함수인지 즉시 + 객체는 부를 때" 검사.
- 컨테이너에서 안쪽 함수를 클로저 안에서 부를 때 new solver 가 `if inner then` 의 좁히기를 풀어 `LazyFailure?` 를 부른다고 보므로,
  `const failed: Kind.LazyFailure = inner` 로 받아 그것을 부릅니다 (luau-kb unions-singletons 의 "좁히기가 풀리는 자리").
- `src/schema/**` 28개: `Kind.TypeFailure(function() return ... end)` → `function() return Kind.TypeFailure(...) end` (기계적 치환, 컨테이너
  6개는 손으로). Union 의 분기 테이블을 첫 실패 때 만들도록.
- 테스트: `Helper.expectFail` 이 함수를 받아 `fail():message()` 로 비교. `test/failure.luau` 의 호출부. 기대 문자열은 그대로.
  새로 추가: 실패 객체가 `fail()` 전에는 만들어지지 않음(생성자 호출 횟수를 세는 사용자 종류), Union 첫 분기 성공 시 할당 0 은 벤치로.
- tbox_squish: `checkType` 의 nil 여부만 보므로 영향 없음.
- 문서: README "실패 다루기", `packages/tbox/CLAUDE.md` 의 규약과 새 타입 골격, 이 문서.

### 정한 것 (Q23, 기본값 그대로)

1. 함수 타입의 이름: `LazyFailure` (후보였던 `Fail`, `FailureThunk` 는 쓰지 않음).
2. 잎 생성자의 선택 `key` (위 "경로", Q18): 넣음.
3. 사용자 종류의 phase 검사를 함수를 부를 때 래퍼로 하는 것(실패 단계당 클로저 1개 추가, 사용자 종류만): 함.

### 범위 밖

- 값만 나열하는 enum 팩토리(`Type.Enum("a", "b")`): 편의는 있지만 정적 타입을 어떻게 뽑을지(`T...` 가 리터럴을 유지하는지)가 열려 있어
  `TODO.md` 의 enum 항목으로 둡니다. Q20 의 값→분기 표는 접었습니다.
- 여러 실패 수집, DiscriminatedUnion: 이 모양이 막지 않습니다 (Union 분기 선택을 태그로 바꾸면 거부한 분기의 함수도 생기지 않음).
