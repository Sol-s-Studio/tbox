# tbox_remote 와 크기 사전 검사 설계 (종이 설계, 2026-11-23, 결정 전)

리뷰 문서 결정 9("개수 상한은 타입 검사에 넣지 않고 원격 검증용 별도 진입점에 둔다")와 `packages/tbox_remote` 스캐폴드를
실제 모양으로 옮기기 위한 설계입니다. 공개 API 라서 나중에 바꾸면 breaking 이므로, 구현 전에 모양을 정합니다.
구조화 에러 경로처럼 "지금 정해야 하는 것"과 "나중에 덧붙일 것"을 나눕니다.

## 요구

1. 서버가 클라이언트에게서 받은 값(RemoteEvent 인자, RemoteFunction 인자)을 tbox 스키마로 검사한다. 클라이언트가 보낸 것은
   모두 의심한다 (luau-kb roblox-net 1절).
2. 검사 비용이 입력 크기에 비례해 무한히 늘지 않는다. `maxItems` 같은 개수 제한은 제약 검사라서 타입 검사가 먼저 모든 항목을
   보므로(결정 9), **깊은 검사 전에** 크기를 자른다. 비용은 거절 경로에서도 상한 안이어야 한다 (roblox-net 6절 "일을 하기 전에 청구").
3. tbox 본체는 가볍게 유지한다 (스키마 정의, 검사, 문자열화만). Roblox Instance 를 만지는 코드는 tbox_remote 에만 둔다.
4. luau CLI 에는 Roblox 전역이 없으므로, 검증 로직은 Instance 없이 테스트할 수 있어야 한다 (Roblox 바인딩은 Studio 에서만).
5. 명세는 문서화 도구의 입력이 된다 (Q14: `id`, `title`, `description` 을 원격 명세에서 참조 이름으로 쓴다).

## 1. 크기 사전 검사

### 무엇을 재나

스키마와 무관하게 값을 한 번 훑으며 예산을 소모한다. 예산을 넘는 순간 멈추므로 비용은 `min(입력 크기, 예산)` 이다.

| 한도 | 뜻 | 기본값(안) |
| --- | --- | --- |
| `maxDepth` | 테이블 중첩 깊이 (최상위 값이 1) | 16 |
| `maxNodes` | 테이블 개수 | 1024 |
| `maxEntries` | 모든 테이블의 항목 수 합 | 8192 |
| `maxStringBytes` | 문자열 하나의 바이트 수 | 65536 |
| `maxTotalBytes` | 문자열 바이트 수 합 | 262144 |

- 순회는 `next` 로 실제 필드만 본다 (메타테이블 무시, tbox 와 같은 정책). 원격을 건넌 테이블은 엔진이 만든 사본이라 메타테이블이
  없지만, 같은 함수를 다른 입력(DataStore 등)에도 쓸 수 있도록 정책을 같게 둔다.
- 순환은 `maxDepth` 가 막는다 (원격 사본에는 순환이 없고, 있어도 깊이에서 걸린다).
- 숫자, 불리언, Roblox 데이터타입은 크기 1 로 본다. 문자열만 바이트를 센다. buffer 는 `buffer.len` 을 바이트로 센다.
- 결과는 tbox 의 검사와 같은 모양으로 돌려준다: 성공 nil, 실패는 `LazyFailure` (메시지 예 `payload too deep. maximum allowed depth
  is 16`, 경로는 넘은 자리까지). 그래서 호출하는 쪽은 크기 실패와 스키마 실패를 같은 코드로 다룬다.

### 어디에 두나 (정할 것 1)

- (a) **tbox_remote 안의 독립 모듈** (`src/limits.luau`, 공개 `Remote.Limits`, `Remote.measure(value, limits)`): 결정 9 의 "원격
  검증용 별도 진입점" 그대로. tbox 는 바뀌지 않는다. 원격이 아닌 입력에 쓰려면 tbox_remote 를 require 한다. **권장.**
- (b) tbox 본체에 `Type.measure(value, limits)`: 어디서나 쓸 수 있지만, tbox 가 "검사" 범위를 넘어 입력 위생까지 떠안는다.
- (c) 예산을 `checkType` 에 꿰어 단일 패스: 모든 종류(사용자 종류 포함)의 시그니처가 바뀌고 Union 분기 시도가 예산을 어떻게 나눌지가
  열린다. 값을 두 번 훑는 비용(한 번은 예산 안에서)보다 복잡도가 크다. 결정 9 의 "단일 패스" 언급은 이 안을 뜻했지만, 스키마 독립
  사전 순회가 같은 보장(비용 상한)을 더 단순하게 준다.

### 스키마 검사와의 순서

`measure` 를 통과한 값만 `schema:check` 에 넣는다. 그래서 스키마 검사의 비용도 예산 안이다. `maxItems` 같은 스키마 제약은
그대로 제약 검사에서 본다 (두 검사는 역할이 다르다: 하나는 "서버가 감당할 크기인가", 하나는 "이 타입의 값인가").

## 2. tbox_remote

### 모양 (목표)

```luau
const Remote = require(path.to.tbox_remote)

-- 명세는 순수 데이터다 (Instance 없음). 문서화 도구와 정적 타입이 여기서 나온다
const Buy = Remote.Event("Buy", {
    args = { Type.String({ maxBytes = 32 }), Type.Number({ min = 1, max = 99, multipleOf = 1 }) },
    limits = { maxDepth = 4 },            -- 선택. 전역 기본값 위에 덮어쓴다
    id = "shop.buy", description = "...", -- 문서화용 메타 (Q14 의 id)
})
const Price = Remote.Function("Price", {
    args = { Type.String() },
    returns = Type.Number(),
})

-- 서버: 인자 개수, 크기, 스키마를 차례로 검사하고 통과한 호출만 handler 에 넘긴다
const server = Remote.server(ReplicatedStorage.Remotes, { onReject = function(player, spec, fail) ... end })
server:on(Buy, function(player: Player, itemId: string, count: number) ... end)
server:on(Price, function(player: Player, itemId: string): number ... end)

-- 클라이언트: 정적 타입만 받고 검사는 하지 않는다 (클라이언트 검사는 겉모양이다)
const client = Remote.client(ReplicatedStorage.Remotes)
client:fire(Buy, "sword", 1)
const price = client:invoke(Price, "sword")
```

### 층 나누기 (정할 것 2)

- **코어 (`src/spec.luau`, `src/validate.luau`)**: 명세 생성, `Remote.validate(spec, limits, ...args)` (인자 개수, 크기, 스키마
  순서로 검사해 `LazyFailure?` 반환), `Remote.luau(spec)` (핸들러 시그니처의 Luau 타입 문자열, 문서화용). Instance 없음.
  luau CLI 에서 `mise run test-remote`(test-squish 와 같은 방식)로 테스트한다.
- **바인딩 (`src/server.luau`, `src/client.luau`)**: 폴더 아래 `RemoteEvent`/`RemoteFunction` 를 이름으로 찾거나(서버는 없으면 만듦)
  `OnServerEvent`/`OnServerInvoke` 를 코어에 연결한다. Studio 에서만 돌릴 수 있으므로 얇게 둔다.
- 대안: 바인딩 없이 코어만 두고 연결은 사용자가 한다. 사용처마다 같은 glue 를 다시 쓰게 되므로 바인딩을 넣되 얇게 두는 쪽을 권장한다.
  레이트 리밋, 미들웨어, 재시도 같은 네트워킹 기능은 범위 밖이다 (훅 `onReject` 만 둔다).

### 인자 (정할 것 3)

- `args` 는 스키마 배열이다. 런타임은 `select("#", ...)` 로 개수를 먼저 보고(초과·부족 모두 거부, nil 자리도 개수에 들어감),
  자리마다 `measure` 뒤 `check` 를 돌린다. 실패 경로는 자리 번호가 첫 키다 (`{ 2, "count" }`).
- 선택 인자는 `Type.Optional(...)` 로 적는다. 뒤쪽 선택 인자가 빠진 호출(`fire(Buy, "sword")`)은 개수 부족이 아니라 nil 로 본다
  (개수 검사는 "가장 긴 필수 접두사 이상, 전체 길이 이하").
- 정적 타입: 핸들러는 `(player: Player, ...Static)` 이어야 한다. `Types.StaticPack` 이 `Type.Pack` 에 대해 이미 하는 일이므로,
  `args` 를 `Type.Pack(...)` 으로 받으면 바로 쓸 수 있다. 배열(`{ ... }`)로 받으면 타입 함수가 하나 더 필요하다.
  **권장: `args = Type.Pack(...)`** (Union, Merge 와 같은 규칙, 마지막 인자 괄호 우회법도 같음).

### 거부 처리 (정할 것 4)

- 검사에 실패한 호출은 **조용히 버리고** `onReject(player, spec, fail)` 를 부른다 (기본 훅은 없음). 핸들러 안에서 `error` 를 내면
  Roblox 가 로그만 남기고 다음 이벤트를 계속 처리하지만, 공격자가 로그를 채울 수 있으므로 기본으로는 아무것도 출력하지 않는다.
- RemoteFunction 은 거부 시 `nil` 을 돌려준다 (클라이언트에 실패 이유를 알리지 않는다). 디버그용으로 `onReject` 에서 판단한다.
- 대안: `warn` 기본 출력. 개발 중 편하지만 운영에서 끄는 것을 잊기 쉽다.

### RemoteFunction 의 응답 (정할 것 5)

- `returns` 스키마는 **문서화와 클라이언트 정적 타입**을 위한 것이고, 서버가 자기 응답을 런타임 검사하지는 않는다 (서버는 신뢰 주체).
  `debug = true` 옵션으로 응답 검사를 켤 수 있게 하는 것은 나중 추가다.
- 서버가 클라이언트를 부르는 `InvokeClient` 는 지원하지 않는다 (클라이언트가 답하지 않으면 서버 스레드가 묶인다, roblox-net 6절).
  클라이언트로 보내는 이벤트(`FireClient`)는 바인딩에 두되 검사하지 않는다.

## 3. 나중에 덧붙일 것

- 문서화 도구: 명세 목록에서 `id`, `title`, `description` 과 `Remote.luau(spec)` 을 모아 마크다운/타입 정의를 낸다.
- tbox_squish 연동: `args` 를 하나의 Object 로 묶어 buffer 로 보내는 모드. 명세 모양이 바뀌지 않도록 `args` 와 별개의
  `payload = schema` 옵션으로 둔다.
- 레이트 리밋 훅: `onReject` 와 같은 자리에 `before(player, spec)` 훅을 두면 된다. 지금은 두지 않는다.

## 범위 밖

- 클라이언트 쪽 검사 (겉모양일 뿐이다).
- UnreliableRemoteEvent (1000바이트 상한과 유실 정책이 다르다. 명세는 같게 쓸 수 있으므로 바인딩만 나중에 추가).
