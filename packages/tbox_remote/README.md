# tbox_remote

`tbox` 스키마로 Roblox `RemoteEvent`/`RemoteFunction` 이 받는 값을 검사하는 라이브러리입니다. 명세(`define` 맵)
하나에서 서버 핸들러와 클라이언트 호출의 정적 타입을 뽑고, 서버는 클라이언트가 보낸 인자를 크기 사전 검사 뒤 스키마로
검사합니다. 설계와 근거는 저장소의 `docs/remote-design.md` 에 있습니다.

## 사용

```luau
-- shared/remotes.luau : 명세. 서버와 편집기만 런타임으로 require 한다 (아래 "클라이언트 번들")
local Type = require(path.to.tbox)
local Remote = require(path.to.tbox_remote)

return Remote.define({
    -- 인자는 Type.Pack(...). 마지막 인자는 괄호로 감싼다 (tbox 의 Pack 규칙, 감싸지 않으면 정적 타입이 풀리지 않음)
    SendMoney = Remote.Event(Type.Pack(Type.String({ maxBytes = 32 }), (Type.Number({ min = 1, max = 99 }))), {
        limits = { maxDepth = 4 }, -- 선택. 서버 전역 한도 위에 덮어쓴다
        id = "economy.sendMoney",
        description = "다른 플레이어에게 돈을 보낸다",
    }),
    Price = Remote.Function(Type.Pack((Type.String())), Type.Number(), {
        checkReturns = true, -- 이 엔드포인트만 응답도 returns 로 검사한다
    }),
})
```

```luau
-- server
local remotes = Remote.server(require(shared.remotes), ReplicatedStorage.Remotes, {
    -- 기본 없음: 거부한 요청은 조용히 버린다 (공격자가 로그를 채울 수 있다)
    onReject = function(player, name, fail, stage)
        warn(name, stage, fail():message())
    end,
    limits = { maxEntries = 2048 }, -- 선택. Remote.Limits 위에 덮어쓴다
})
remotes.SendMoney:on(function(player: Player, to: string, amount: number) end)
remotes.Price:on(function(player: Player, itemId: string): number
    return 100
end)
remotes.SendMoney:pre(function(player, args)
    -- 거부하려면 tbox 의 실패를 만드는 함수를 돌려준다
    return nil
end, { priority = 10 })
remotes.SendMoney:fireClient(player, "bob", 10) -- 서버에서 보내는 쪽은 검사하지 않는다
```

```luau
-- client : 명세 런타임 없이 이름 목록만 들고, 타입은 캐스트로 받는다
local remotes = Remote.client({ "SendMoney", "Price" }, ReplicatedStorage.Remotes)
    :: Remote.Client<typeof(require(shared.remotes))>
remotes.SendMoney:fire("bob", 10)
local price = remotes.Price:invoke("sword") -- 서버가 거부하면 nil
```

## 클라이언트 번들: 명세 없이 타입만

타입 자리의 `typeof(require(shared.remotes))` 는 런타임 require 를 만들지 않습니다. 그래서 명세 모듈은 서버 번들에만 두고
(빌드 도구로 클라이언트 번들에서 빼는 것은 프로젝트의 몫), 클라이언트는 이름 목록과 캐스트만 씁니다. 편집기는 소스를 보므로
`fire`/`invoke` 의 인자와 반환 타입이 그대로 보입니다. 남는 노출은 엔드포인트 이름뿐이고, 이름은 인스턴스로 어차피 보입니다.

## 서버 요청 파이프라인

```
[codec: 와이어 1개, maxWireBytes, decode] -> 인자 개수 -> 크기 사전 검사 -> 스키마 검사 -> pre 훅 -> 핸들러 -> post 훅
-> [checkReturns] -> [returnsCodec: encode]
```

- 어느 단계든 실패하면 나머지를 건너뛰고 `onReject(player, name, fail, stage)` 를 부릅니다. `fail` 은 tbox 의
  `LazyFailure` (부르면 실패 객체, `message()`/`path()`), `stage` 는 `"arguments" | "wire" | "size" | "schema" | "pre" |
  "post" | "returns"` 입니다. RemoteFunction 은 클라이언트에 nil 을 돌려줍니다.
- 인자 개수: `args.n` 보다 많으면 거부, 적으면 생략된 뒤쪽 인자가 모두 nil 을 받을 때(`Type.Optional` 등)만 허용합니다.
- 실패 경로의 첫 키는 인자 자리 번호입니다 (`{ 2, "count" }`).
- pre 훅 `(player, args) -> LazyFailure?` 는 검사를 통과한 얼린 인자(`{ n, ... }`)를 받아 거부만 합니다. post 훅
  `(player, result) -> (result, LazyFailure?)` 는 결과를 바꾸거나 거부합니다 (Event 의 result 는 nil). 같은 자리의 훅은
  `priority` 오름차순, 같으면 등록 순으로 돕니다.
- 핸들러는 엔드포인트마다 하나이고, 서버는 첫 `on` 에서 `OnServerEvent`/`OnServerInvoke` 를 연결합니다 (연결 전에 온
  RemoteEvent 는 엔진이 쌓아 두었다가 첫 연결에 전달합니다. Studio 실측: 연결 전에 보낸 2건이 `on` 직후 모두 도착. 핸들러 없이
  먼저 연결하면 그 몫을 버리게 되어 이렇게 둡니다).
  그래서 `Remote.server` 는 폴더마다 한 번만 부르고(두 번 부르면 각각 연결됩니다), 모든 Function 의 `on` 을 시작할 때 걸어
  두세요 (`OnServerInvoke` 가 비어 있으면 클라이언트의 `invoke` 가 기다립니다). 클라이언트의 `Remote.client` 는 `WaitForChild`
  로 서버가 인스턴스를 만들 때까지 기다립니다.
- `onReject` 에서 `fail():path()` 를 그대로 로그에 쓰지 마세요. 경로에는 클라이언트가 고른 키가 원래 값 그대로 들어갑니다
  (`message()` 는 긴 키와 특수문자 키를 `<string of N bytes>` 로 가립니다).

## 크기 사전 검사

`Remote.measure(value, limits?)` 는 스키마와 무관하게 값을 `next` 로 한 번 훑으며 예산을 쓰고, 넘는 순간 멈춥니다. 그래서
비용이 `min(입력 크기, 예산)` 이고, 이것을 통과한 값만 스키마 검사에 들어가므로 스키마 검사 비용도 예산 안입니다. 성공은 nil,
실패는 `LazyFailure` (예: `payload too deep. maximum allowed depth is 16`, 경로는 넘은 자리까지)입니다. 파이프라인에서는
요청의 모든 인자가 예산 하나를 나눕니다.

| 한도 | 뜻 | 기본값 (`Remote.Limits`) |
| --- | --- | --- |
| `maxDepth` | 테이블 중첩 깊이 (최상위 값이 1, 순환도 이것이 막음) | 16 |
| `maxNodes` | 테이블 개수 | 1024 |
| `maxEntries` | 모든 테이블의 항목 수 합 (키도 잰다) | 8192 |
| `maxStringBytes` | 문자열 하나의 바이트 수 | 65536 |
| `maxTotalBytes` | 문자열과 buffer 바이트 수 합 | 262144 |

메타테이블은 따르지 않습니다. `math.huge` 는 그 한도를 끕니다.

## 코덱

와이어가 buffer 나 JSON 문자열이면 명세 옵션 `codec = { maxWireBytes?, decode(wire) -> ...args, encode(...args) -> wire }`
을 줍니다. 서버는 와이어 하나를 받아 `maxWireBytes`(`buffer.len`/`#string`)를 디코드 **전에** 보고, `decode` 의 에러는
`"wire"` 거부로 바꿉니다. 응답은 `returnsCodec` 이 따로 맡습니다 (요청과 응답의 스키마가 다르므로). 클라이언트는 명세가
없으므로 같은 코덱을 `Remote.client(names, folder, { codecs = { Name = codec }, returnsCodecs = { ... } })` 로 받습니다.
tbox_squish 를 쓴다면 인자를 하나의 Object 로 묶은 스키마를 `compile` 해 이 모양으로 감쌉니다.

## 일부러 없는 것

- 레이트 리밋, 재시도, 미들웨어 프레임워크 (레이트 리밋은 별도 계산기를 pre 훅으로 연결)
- `InvokeClient` (클라이언트가 답하지 않으면 서버 스레드가 묶인다)
- 클라이언트 쪽 검사 (겉모양일 뿐이다), 서버가 보내는 값(`fireClient`)의 검사
- 문서화 도구, 전역 `debug`(모든 응답 검사), `UnreliableRemoteEvent` 바인딩은 나중에 덧붙일 것으로 남겨 두었습니다.
  문서화 도구의 재료로 `Remote.luau(spec)` (핸들러 시그니처의 Luau 타입 문자열, 예 `(player: Player, string, number) -> ()`)
  과 명세 옵션의 `id`/`title`/`description` 이 있습니다.
