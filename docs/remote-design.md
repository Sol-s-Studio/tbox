# tbox_remote 와 크기 사전 검사 설계 (종이 설계, 2026-11-23, Q24~Q28 반영, 같은 날 구현)

리뷰 문서 결정 9("개수 상한은 타입 검사에 넣지 않고 원격 검증용 별도 진입점에 둔다")와 `packages/tbox_remote` 스캐폴드를
실제 모양으로 옮기기 위한 설계입니다. 공개 API 라서 나중에 바꾸면 breaking 이므로, 구현 전에 모양을 정합니다.
구조화 에러 경로처럼 "지금 정해야 하는 것"과 "나중에 덧붙일 것"을 나눕니다.

## 요구

1. 서버가 클라이언트에게서 받은 값(RemoteEvent 인자, RemoteFunction 인자)을 tbox 스키마로 검사한다. 클라이언트가 보낸 것은
   모두 의심한다 (luau-kb roblox-net 1절).
2. 검사 비용이 입력 크기에 비례해 무한히 늘지 않는다. `maxItems` 같은 개수 제한은 제약 검사라서 타입 검사가 먼저 모든 항목을
   보므로(결정 9), **깊은 검사 전에** 크기를 자른다. 비용은 거절 경로에서도 상한 안이어야 한다 (roblox-net 6절 "일을 하기 전에 청구").
3. tbox 본체는 가볍게 유지한다 (스키마 정의, 검사, 문자열화만). tbox 는 값이 어떤 형태로 저장, 전송되는지(buffer, JSON 문자열)
   모른다. Roblox Instance 를 만지는 코드는 tbox_remote 에만 둔다.
4. luau CLI 에는 Roblox 전역이 없으므로, 검증과 파이프라인 로직은 Instance 없이 테스트할 수 있어야 한다 (바인딩은 Studio 에서만).
5. 명세는 문서화 도구의 입력이 된다 (Q14: `id`, `title`, `description` 을 원격 명세에서 참조 이름으로 쓴다).
6. 명세가 클라이언트에 배포되면 백엔드가 무엇을 받고 돌려주는지 그대로 드러난다. 편집기에서는 타입이 보이되 배포 번들에는
   명세 런타임이 없어야 한다.

## 1. 크기 사전 검사 (Q24: tbox_remote 의 독립 모듈)

### 무엇을 재나

스키마와 무관하게 Luau 값을 한 번 훑으며 예산을 소모한다. 예산을 넘는 순간 멈추므로 비용은 `min(입력 크기, 예산)` 이다.

| 한도 | 뜻 | 기본값(안) |
| --- | --- | --- |
| `maxDepth` | 테이블 중첩 깊이 (최상위 값이 1) | 16 |
| `maxNodes` | 테이블 개수 | 1024 |
| `maxEntries` | 모든 테이블의 항목 수 합 | 8192 |
| `maxStringBytes` | 문자열 하나의 바이트 수 | 65536 |
| `maxTotalBytes` | 문자열과 buffer 바이트 수 합 | 262144 |

- 순회는 `next` 로 실제 필드만 본다 (메타테이블 무시, tbox 와 같은 정책). 원격을 건넌 테이블은 엔진이 만든 사본이라 메타테이블이
  없지만, 같은 함수를 다른 입력(DataStore 등)에도 쓸 수 있도록 정책을 같게 둔다.
- 순환은 `maxDepth` 가 막는다. 깊이 상한은 실패 메시지의 `indent` 가 깊이의 제곱으로 커지는 것도 함께 막는다 (agy 5차 참고).
- 숫자, 불리언, Roblox 데이터타입은 크기 1 로 본다. 문자열은 바이트를, buffer 는 `buffer.len` 을 센다.
- 결과는 tbox 의 검사와 같은 모양으로 돌려준다: 성공 nil, 실패는 `LazyFailure` (메시지 예 `payload too deep. maximum allowed depth
  is 16`, 경로는 넘은 자리까지). 그래서 호출하는 쪽은 크기 실패와 스키마 실패를 같은 코드로 다룬다.
- 공개 이름: `Remote.measure(value, limits)`, `Remote.Limits` (기본값 테이블). 모듈은 `src/limits.luau`.

### 전송 형태별 사전 검사는 코덱이 가져온다

`measure` 는 디코드된 Luau 값만 안다. 와이어가 buffer(squish)나 JSON 문자열이면 **디코드 전에** 그 형태의 싼 상한(`buffer.len`,
`#string`)을 먼저 봐야 디코드 비용도 예산 안에 든다. 그 검사는 와이어 모양을 아는 코덱(2절)이 `maxWireBytes` 로 선언하고, 디코드
뒤에 공통 `measure` 가 한 번 더 본다. 기본 코덱(인자 그대로)은 디코드 전 검사가 없다.

### 스키마 검사와의 순서

`measure` 를 통과한 값만 `schema:check` 에 넣는다. 그래서 스키마 검사의 비용도 예산 안이다. `maxItems` 같은 스키마 제약은
그대로 제약 검사에서 본다 (두 검사는 역할이 다르다: 하나는 "서버가 감당할 크기인가", 하나는 "이 타입의 값인가").

### 두지 않은 안

tbox 본체의 `Type.measure` (tbox 가 입력 위생까지 떠안고 전송 형태를 모른다), `checkType` 에 예산을 꿰는 단일 패스 (모든 종류의
규약이 바뀌고 Union 분기가 예산을 나누는 규칙이 필요. 스키마 독립 사전 순회가 같은 보장을 더 단순하게 준다).

## 2. tbox_remote (Q25: 코어 + 얇은 바인딩, define 맵 모양)

### 모양 (목표)

```luau
-- shared/remotes.luau : 명세. 서버와 편집기만 런타임으로 require 한다 (아래 "클라이언트 번들")
const Remote = require(path.to.tbox_remote)
return Remote.define({
    SendMoney = Remote.Event(Type.Pack(Type.String({ maxBytes = 32 }), (Type.Number({ min = 1, max = 99, multipleOf = 1 }))), {
        limits = { maxDepth = 4 },             -- 선택. 전역 기본값 위에 덮어쓴다
        id = "economy.sendMoney", description = "...",
    }),
    Price = Remote.Function(Type.Pack((Type.String())), Type.Number(), {
        checkReturns = true,                   -- 이 엔드포인트만 응답도 항상 검사 (Q27)
    }),
})

-- server : 폴더 아래 인스턴스를 만들고(없으면) 핸들러를 건다. 검사는 on 안에 들어 있다 (별도 validate 없음)
const remotes = Remote.server(require(shared.remotes), ReplicatedStorage.Remotes, {
    onReject = function(player, name, fail) ... end,   -- 기본 없음, 조용히 버린다 (Q27)
})
remotes.SendMoney:on(function(player: Player, to: string, amount: number) ... end)
remotes.Price:on(function(player: Player, itemId: string): number ... end)
remotes.SendMoney:pre(rateLimitHook, { priority = 10 })  -- 요청별 훅 체인 (아래)

-- client : 명세 런타임 없이 이름 목록만 들고, 타입은 typeof(require(...)) 로 받는다
const remotes = Remote.client({ "SendMoney", "Price" }, ReplicatedStorage.Remotes)
    :: Remote.Client<typeof(require(shared.remotes))>
remotes.SendMoney:fire("bob", 10)
const price = remotes.Price:invoke("sword")
```

### 층 나누기

- **코어 (`src/spec.luau`, `src/pipeline.luau`, `src/limits.luau`)**: `define`/`Event`/`Function` (명세는 순수 데이터),
  요청 파이프라인(아래), `measure`, `Remote.luau(spec)` (핸들러 시그니처의 Luau 타입 문자열, 문서화용). Instance 없음.
  luau CLI 에서 `mise run test-remote`(test-squish 와 같은 방식)로 테스트한다.
- **바인딩 (`src/server.luau`, `src/client.luau`)**: 폴더 아래 `RemoteEvent`/`RemoteFunction` 를 이름으로 찾거나(서버는 없으면 만듦)
  `OnServerEvent`/`OnServerInvoke` 를 파이프라인에 연결한다. Studio 에서만 돌릴 수 있으므로 얇게 둔다.
- **범위 밖 (별도 패키지)**: 레이트 리밋은 벤더 중립 계산기(요청 키와 시간창을 받아 허용 여부와 재시도 시각을 돌려줌)로 따로 두고
  pre 훅으로 연결한다. 재시도, 미들웨어 프레임워크는 두지 않는다.

### 요청 파이프라인 (서버)

```
인자 개수 -> [코덱: 디코드 전 상한, decode] -> measure -> 스키마 검사 -> pre 훅들 -> 핸들러 -> post 훅들 -> [응답 검사] -> [코덱: encode]
```

- 어느 단계든 실패하면 나머지를 건너뛰고 `onReject(player, name, fail)` 를 부른다. RemoteFunction 은 nil 을 돌려준다 (실패 이유를
  클라이언트에 알리지 않는다). 기본으로 아무것도 출력하지 않는다 (공격자가 로그를 채울 수 있다).
- **훅은 논리 인자만 본다.** `pre(player, args) -> LazyFailure?` 는 검사를 통과한 인자를 받아 거부할 수 있고(레이트 리밋, 권한),
  `post(player, result) -> result` 는 핸들러의 결과를 바꾸거나 거부한다. 같은 자리의 훅은 `priority` 오름차순(같으면 등록 순)으로 돈다.
- **코덱은 와이어 모양만 안다** (Q28): `codec = { maxWireBytes, decode(wire) -> ...args, encode(...) -> wire }`. 기본은 항등
  (인자 그대로). tbox_squish 코덱은 `args` 를 하나의 Object 로 묶은 스키마로 `compile` 한 것이고, 클라이언트 `fire` 가 같은 코덱으로
  `encode` 한다. 훅이 와이어를 볼 일이 없으므로 "보내는 바디와 받는 바디의 모양"을 아는 곳은 코덱 하나다.
- 응답 검사: 기본 없음(서버는 신뢰 주체). 엔드포인트 옵션 `checkReturns = true` 면 `returns` 스키마로 항상 검사하고, 실패는
  `onReject` 에 phase 와 함께 알리며 클라이언트에는 nil 을 돌려준다. 전역 `debug = true` (모든 엔드포인트의 응답 검사)는 나중 추가.

### 인자 (Q26: `Type.Pack`)

- `args` 는 `Type.Pack(...)` 이다 (Union, Merge 와 같은 규칙, 마지막 인자 괄호 우회법도 같음). 정적 타입은 `Types.StaticPack` 으로
  핸들러 `(player: Player, ...Static)` 과 `fire(...Static)` 을 뽑는다.
- 런타임은 `select("#", ...)` 로 개수를 먼저 본다: 초과는 거부, 뒤쪽 `Type.Optional` 인자의 생략은 nil 로 본다 (개수 검사는 "가장 긴
  필수 접두사 이상, 전체 길이 이하"). 자리마다 `measure` 뒤 `check` 를 돌리고, 실패 경로는 자리 번호가 첫 키다 (`{ 2, "count" }`).

### 클라이언트 번들: 명세 런타임 없이 타입만

타입 자리의 `typeof(require("./remotes"))` 는 런타임 require 를 만들지 않는다. 실험(2026-11-23, luau 0.734): `type Defs =
typeof(require("./defs"))` 만 있는 파일은 바이트코드에 require 가 없고 `defs.luau` 를 지워도 실행되며, 타입 검사기는 `Defs` 의
필드 타입 불일치를 잡는다. 그래서:

- 명세 모듈(`shared/remotes.luau`)은 **서버 번들에만** 둔다. 편집기(luau-lsp, Studio)는 소스를 보므로 타입이 보인다.
- 클라이언트는 `Remote.client(names, folder) :: Remote.Client<typeof(require(shared.remotes))>` 로 이름 목록만 런타임에 들고
  타입만 캐스트로 받는다. `Remote.Client<Defs>` 는 명세 타입에서 `fire`/`invoke` 시그니처를 뽑는 타입이다.
- 남는 노출은 엔드포인트 이름뿐이고, 이름은 RemoteEvent 인스턴스로 어차피 클라이언트에 보인다.
- `require(x :: "@game")` 처럼 경로를 캐스트하는 방식은 없다 (require 는 문자열 리터럴만 받고, 캐스트는 런타임 require 를 없애지
  않는다). 빌드 도구(darklua, Rojo 프로젝트 분리)로 명세 파일을 클라이언트 번들에서 빼는 것은 사용자 프로젝트의 몫이고, 이 설계는
  빼도 타입이 깨지지 않게 하는 데까지다.

### 두지 않은 안

- 코어만 (연결 glue 를 사용처마다 다시 쓴다), 네트워킹 라이브러리 (범위와 검증 부담).
- `InvokeClient` (클라이언트가 답하지 않으면 서버 스레드가 묶인다, roblox-net 6절). 클라이언트로 보내는 `FireClient` 는 바인딩에
  두되 검사하지 않는다.
- 클라이언트 쪽 검사 (겉모양일 뿐이다).

## 3. 나중에 덧붙일 것

- 문서화 도구: 명세 목록에서 `id`, `title`, `description` 과 `Remote.luau(spec)` 을 모아 마크다운/타입 정의를 낸다.
- 전역 `debug` (모든 엔드포인트 응답 검사), UnreliableRemoteEvent 바인딩 (1000바이트 상한과 유실 정책이 다르다).
- 레이트 리밋 계산기 패키지와 그 pre 훅 연결자.

## 타입 수준 검증 (2026-11-23, luau-lsp 1.70.1 new solver)

시제품(`/code/Projects/tbox-scratch/remote-proto/`, 저장소 밖)으로 define 맵의 정적 타입이 나오는 것을 확인했다. 모양:

- 명세 타입 `Event<P> = { kind: "Event", args: P, options }`, `Function<P, R> = { kind: "Function", args: P, returns: R, options }`.
  `define<D>(defs: D): D` 는 타입 항등이고 런타임은 모양만 확인한다.
- 타입 함수 `ServerMapOf(defs, player)` 와 `ClientMapOf(defs)` 가 명세 테이블의 프로퍼티를 돌며 `kind` 싱글톤으로 Event/Function 을
  가르고, `args` 의 `_tup`(`Type.Pack` 이 보존하는 `(Components...) -> ()`)에서 인자 타입을 꺼내 `on: (self, (Player, ...Static) -> R)`,
  `fire: (self, ...Static) -> ()`, `invoke: (self, ...Static) -> Static<R>` 를 `types.newfunction` 으로 만든다.
- 타입 함수는 바깥 지역(다른 모듈의 타입 함수 포함)을 볼 수 없으므로 `Static`(`__inner` 읽기)을 tbox_remote 안에 다시 둔다
  (`@copy-of: packages/tbox/src/types.luau#Static` 표시).
- 확인된 진단: 핸들러 인자 타입 불일치, 반환 타입 불일치, 없는 엔드포인트, `fire` 인자 순서와 개수, `invoke` 반환 타입, Event 에
  `invoke` 호출이 모두 에러이고 올바른 사용은 에러가 없다. `type Defs = typeof(require("./defs"))` 로 받은 클라이언트 타입도 같다.

## 구현에서 넓힌 것 (2026-11-23)

설계에 없던 것 중 구현하며 필요해서 넣은 것. 사용법은 `packages/tbox_remote/README.md`.

- `returnsCodec`: 요청과 응답은 스키마가 달라 코덱 하나로 둘 다 인코드할 수 없다. Function 에 응답 코덱을 따로 둔다.
- `Remote.client(names, folder, { codecs, returnsCodecs })`: 클라이언트는 명세 런타임이 없어 코덱을 받을 길이 없으므로 옵션으로 받는다.
- `onReject(player, name, fail, stage)`: "phase 와 함께 알린다" 를 거부 단계 이름(`arguments`, `wire`, `size`, `schema`, `pre`, `post`,
  `returns`)으로 구현했다. 실패 객체의 phase(type/constraint)는 `fail()` 에서 따로 읽는다.
- 서버 `fireClient`/`fireAllClients` 와 클라이언트 `on`: 보내는 쪽만 있으면 쓸모가 없어 받는 쪽도 두었다. 둘 다 검사하지 않는다.
- post 훅은 `(player, result) -> (result, LazyFailure?)`, 크기 예산은 요청의 인자 전체가 나눈다, 핸들러와 훅의 에러는 잡지 않는다.

바인딩(`server.luau`, `client.luau`)은 타입 검사와 읽기로만 확인했고 Studio 에서 돌리지 않았다 (S16 Studio 스위트에서).

## 정한 것

- Q24 (a) tbox_remote 독립 모듈, Q25 코어 + 얇은 바인딩(define 맵), Q26 `Type.Pack`, Q27 조용히 버림 + onReject + `checkReturns`,
  Q28 코덱 슬롯.

## Studio 실측 (2026-11-23)

tbox-test 플레이스, Play 모드, Server/Client DataModel 에 `packages/tbox_remote/test/studio/` 시나리오를 `execute_luau` 로 보내
확인했습니다 (절차는 `packages/tbox_remote/CLAUDE.md` "Studio 실측"). 플레이스에는 아무것도 남기지 않았습니다.

| 관찰 | 결과 | 영향 |
| --- | --- | --- |
| `Remote.server` 가 폴더 아래에 RemoteEvent 4개, RemoteFunction 3개를 만듦 | 이름, 클래스 모두 명세대로 | 인스턴스 생성 경로 확인 |
| 클라이언트 `Remote.client` 의 `WaitForChild` | 폴더와 7개 모두 찾음 | 바인딩 순서(서버 먼저) 가정 확인 |
| Event 정상 인자 (`"hello", 5`) | 핸들러가 Player 와 인자를 받음, pre 훅이 얼린 `{ n = 2 }` 를 받음 | |
| 자리 2 타입 틀림, 자리 1 길이 초과 | `schema`, 경로 `{2}` / `{1}` | 자리 번호가 첫 키 |
| 인자 3개 (명세 2개) | `arguments`, 메시지 `too many arguments. expected at most 2, but got 3` | |
| Optional 뒤 인자 생략 / 필수 인자 생략 | 생략은 통과(핸들러에 nil), 필수 누락은 `arguments` | 뒤쪽 nil 규칙 확인 |
| pre 훅이 실패를 돌려줌 | `pre`, 핸들러 안 불림 | |
| JSON 코덱 (`maxWireBytes = 64`) 정상 / 80바이트 | 정상은 decode 뒤 핸들러 도달, 초과는 `wire` | 코덱 경로 확인 |
| Function 정상 / 인자 틀림 / `checkReturns` 로 틀린 반환 | 50 / nil(`schema`) / nil(`returns`) | invoke 는 거부 시 nil |
| `returnsCodec` 있는 Function | 서버 encode, 클라이언트 decode 로 `"echo:hi"` 왕복 | |
| 서버 `fireClient` | 클라이언트 `on` 이 `"pong:hello", 6` 수신 | |
| 엔드포인트 `limits = { maxDepth = 3 }` 에 깊이 4 값 | `size`, 경로 `{1, "a", "b", "c"}` | 엔드포인트 한도 덮어쓰기 확인 |
| 서버가 `on` 을 걸기 전에 클라이언트가 보낸 Event 2건 | `on` 직후 2건 모두 핸들러 도달 | 첫 `on` 에서 연결하는 설계 근거 확인 |
| `OnServerInvoke` 가 없을 때 클라이언트 `invoke` | 서버가 `on` 을 걸 때까지 기다렸다 응답(0.64초, 값 10) | README 의 "모든 Function 의 on 을 시작할 때" 안내 근거 |

아직 안 잰 것: `fireAllClients`(fireClient 와 같은 경로), 플레이어 여러 명, `UnreliableRemoteEvent`(바인딩 없음).
