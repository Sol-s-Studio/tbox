--!strict

-- define 맵에서 뽑은 엔드포인트 타입의 회귀 테스트. 실행하지 않고 scripts/analyze.luau 가 luau-lsp 로 분석만 한다.
-- 에러가 나야 하는 줄은 줄 끝에 `--! expect-error` 를 붙인다 (packages/tbox/test/static/static.luau 와 같은 규칙).
-- game 은 정의 파일이 주는 전역이다. 이 파일은 실행되지 않으므로 Roblox 전역을 써도 된다.

const Remote = require("../../src")
const defs = require("./defs")

-- 서버: 핸들러의 인자와 반환 타입 ------------------------------------------------------------------

const server = Remote.server(defs, game)
server.SendMoney:on(function(player: Player, to: string, amount: number) end)
server.SendMoney:on(function(player: Player, to: number, amount: number) end) --! expect-error
server.SendMoney:on(function(player: Player, to: string) end) -- 인자를 덜 받는 것은 Luau 에서 허용
server.Price:on(function(player: Player, item: string): number
    return 1
end)
server.Price:on(function(player: Player, item: string): string --! expect-error
    return "x"
end)
server.Ping:on(function(player: Player) end)
server.Missing:on(function() end) --! expect-error

-- 서버: 훅 ---------------------------------------------------------------------------------------

server.SendMoney:pre(function(player: Player, args: Remote.Args)
    return nil
end, { priority = 10 })
server.SendMoney:pre(function(player: Player, args: Remote.Args): string --! expect-error
    return "denied"
end)
server.SendMoney:pre(function(player: Player, args: Remote.Args)
    return function()
        return nil :: any
    end
end)
server.SendMoney:pre(function(player: Player, args: Remote.Args) end, { priority = "high" }) --! expect-error
server.Price:post(function(player: Player, result: number): (number, Remote.LazyFailure?)
    return result + 1, nil
end)
server.Price:post(function(player: Player, result: string): (string, Remote.LazyFailure?) --! expect-error
    return result, nil
end)

-- 서버: 클라이언트로 보내기 (검사하지 않음) ---------------------------------------------------------

const somePlayer: Player = nil :: any
server.SendMoney:fireClient(somePlayer, "bob", 10)
server.SendMoney:fireClient(somePlayer, 10, "bob") --! expect-error
server.SendMoney:fireAllClients("bob", 10)
server.Price:fireAllClients("sword") --! expect-error

-- 클라이언트: 명세 런타임 없이 타입만 -----------------------------------------------------------------

type Defs = typeof(require("./defs"))
const client = Remote.client({ "SendMoney", "Price", "Ping" }, game) :: Remote.Client<Defs>
client.SendMoney:fire("bob", 10)
client.SendMoney:fire(10, "bob") --! expect-error
client.SendMoney:fire("bob") --! expect-error
client.SendMoney:on(function(to: string, amount: number) end)
client.SendMoney:on(function(to: number) end) --! expect-error
const _price: number = client.Price:invoke("sword")
const _bad: string = client.Price:invoke("sword") --! expect-error
client.Ping:fire()
client.Ping:invoke() --! expect-error

-- 크기 사전 검사 ---------------------------------------------------------------------------------

const _measured: Remote.LazyFailure? = Remote.measure({ 1, 2 }, { maxDepth = 4 })
const _measuredBad: Remote.LazyFailure? = Remote.measure({}, { maxDepth = "4" }) --! expect-error
const _signature: string = Remote.luau(defs.Price)
