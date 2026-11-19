# 구조화된 에러 경로 설계 (종이 설계, 2026-10-12) — (b) 로 결정 (2026-11-19, 데스크 Q7)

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

## 결정과 구현 사양 (2026-11-19)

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
