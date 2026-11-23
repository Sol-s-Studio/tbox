--!strict

-- 서버 요청 파이프라인 (src/pipeline.luau). Instance 없이 엔드포인트를 만들고 run 으로 요청을 흘려 본다.
-- player 는 파이프라인에게 불투명한 값이라 아무 테이블이나 쓴다.

const Helper = require("./helper")
const Pipeline = require("../src/pipeline")
const Remote = require("../src")
const Type = require("../roblox_packages/tbox")

const PLAYER = table.freeze({ fake = "player" })

type Rejection = { player: any, name: string, fail: Type.LazyFailure, stage: string }
local rejections: { Rejection } = {}

const settings = Pipeline.resolveServerOptions({
    onReject = function(player: any, name: string, fail: Type.LazyFailure, stage: any)
        table.insert(rejections, { player = player, name = name, fail = fail, stage = stage })
    end,
}, 2)

const function Endpoint(spec: any, endpointSettings: any?): any
    rejections = {}
    return Pipeline.Endpoint("Test", spec, endpointSettings or settings)
end

-- 거부 하나를 꺼내며 단계를 확인한다. 꺼낸 뒤 목록을 비우므로 다음 expectNoRejection 은 그 뒤의 요청만 본다
const function lastRejection(stage: string): Rejection
    const rejection = rejections[#rejections]
    if #rejections > 1 then
        error(`expected one rejection, but got {#rejections}`, 2)
    end
    rejections = {}
    if rejection == nil then
        error(`expected a rejection at stage '{stage}', but nothing was rejected`, 2)
    end
    if rejection.stage ~= stage then
        error(`expected a rejection at stage '{stage}', but got '{rejection.stage}'`, 2)
    end
    return rejection
end

const function expectNoRejection()
    if #rejections > 0 then
        const last = rejections[#rejections]
        error(`expected no rejection, but got '{last.stage}': {last.fail():message()}`, 2)
    end
end

-- 핸들러는 player 와 검사를 통과한 인자를 받는다
do
    local received: { any } = {}
    const endpoint = Endpoint(Remote.Event(Type.Pack(Type.String(), (Type.Number()))))
    endpoint:on(function(player: any, to: string, amount: number)
        received = { player, to, amount }
    end)
    endpoint:run(PLAYER, "bob", 10)
    expectNoRejection()
    Helper.expectEqual(received[1], PLAYER)
    Helper.expectEqual(received[2], "bob")
    Helper.expectEqual(received[3], 10)
end

-- onReject 는 player, 이름, LazyFailure, 단계를 받는다
do
    const endpoint = Endpoint(Remote.Event(Type.Pack((Type.Number()))))
    endpoint:on(function() end)
    endpoint:run(PLAYER, "x")
    const rejection = lastRejection("schema")
    Helper.expectEqual(rejection.player, PLAYER)
    Helper.expectEqual(rejection.name, "Test")
    Helper.expectEqual(type(rejection.fail), "function")
    Helper.expectTrue(Type.isFailure(rejection.fail()), "onReject must receive a function that builds a tbox failure")
end

-- 개수: 초과는 거부, 경로는 첫 초과 자리
do
    local calls = 0
    const endpoint = Endpoint(Remote.Event(Type.Pack(Type.String(), (Type.Number()))))
    endpoint:on(function()
        calls += 1
    end)
    endpoint:run(PLAYER, "bob", 10, true)
    const fail = lastRejection("arguments").fail
    Helper.expectFail(fail, "too many arguments. expected at most 2, but got 3")
    Helper.expectPath(fail, { 3 })

    endpoint:run(PLAYER, "bob")
    const fewFail = lastRejection("arguments").fail
    Helper.expectFail(fewFail, "too few arguments. expected at least 2, but got 1")
    Helper.expectPath(fewFail, { 2 })
    Helper.expectEqual(calls, 0)
end

-- 개수: 뒤쪽 Optional 은 생략할 수 있고 nil 로 받는다. 필수 인자 앞의 Optional 은 생략할 수 없다
do
    local received: { any } = {}
    const endpoint = Endpoint(Remote.Event(Type.Pack(Type.String(), (Type.Optional(Type.Number())))))
    endpoint:on(function(_player: any, ...: any)
        received = table.pack(...)
    end)
    endpoint:run(PLAYER, "bob")
    expectNoRejection()
    Helper.expectEqual(received.n, 2)
    Helper.expectEqual(received[1], "bob")
    Helper.expectEqual(received[2], nil)

    const middle = Endpoint(Remote.Event(Type.Pack(Type.Optional(Type.String()), (Type.Number()))))
    middle:on(function() end)
    middle:run(PLAYER)
    Helper.expectFail(lastRejection("arguments").fail, "too few arguments. expected at least 2, but got 0")
    -- 자리를 nil 로 채워 보내면 개수는 맞는다
    middle:run(PLAYER, nil, 1)
    expectNoRejection()
end

-- 크기 검사는 스키마 검사 전에 돌고, 넘으면 스키마는 값을 보지 않는다
do
    local schemaCalls = 0
    const CountedKind = Type.Kind("Counted", {
        checkType = function(_self: any, _value: any): Type.LazyFailure?
            schemaCalls += 1
            return nil
        end,
        luau = function(): string
            return "any"
        end,
        format = function(): string
            return "Counted"
        end,
    })
    const counted = Type.New<<any>>(CountedKind, nil, {})
    const endpoint = Endpoint(Remote.Event(Type.Pack(counted)))
    endpoint:on(function() end)

    const deep = { { { { { { { { { { { { { { { { { {} } } } } } } } } } } } } } } } } }
    endpoint:run(PLAYER, deep)
    const fail = lastRejection("size").fail
    Helper.expectEqual(schemaCalls, 0)
    Helper.expectEqual(fail():message():match("^[^\n]*"), "argument 1 exceeded the size limit.")
    Helper.expectEqual(fail():path()[1], 1)
    Helper.expectEqual(fail():leaf():message(), "payload too deep. maximum allowed depth is 16")

    endpoint:run(PLAYER, { 1 })
    expectNoRejection()
    Helper.expectEqual(schemaCalls, 1)
end

-- 크기 예산은 요청 전체가 나눈다 (자리마다 따로 재지 않는다)
do
    const endpoint =
        Endpoint(Remote.Event(Type.Pack(Type.String(), (Type.String())), { limits = { maxTotalBytes = 5 } }))
    endpoint:on(function() end)
    endpoint:run(PLAYER, "abc", "def")
    const fail = lastRejection("size").fail
    Helper.expectFail(
        fail,
        "argument 2 exceeded the size limit.\n" .. "  payload too large. maximum allowed total size is 5 bytes"
    )
    Helper.expectPath(fail, { 2 })
end

-- 한도: 엔드포인트의 limits 가 서버의 limits 위에 덮어쓴다
do
    const serverSettings = Pipeline.resolveServerOptions({
        limits = { maxDepth = 4 },
        onReject = settings.onReject,
    }, 2)
    const loose = Endpoint(Remote.Event(Type.Pack((Type.Any()))), serverSettings)
    loose:on(function() end)
    loose:run(PLAYER, { { {} } })
    expectNoRejection()
    loose:run(PLAYER, { { { { {} } } } })
    Helper.expectEqual(lastRejection("size").fail():leaf():message(), "payload too deep. maximum allowed depth is 4")

    const tight = Endpoint(Remote.Event(Type.Pack((Type.Any())), { limits = { maxDepth = 2 } }), serverSettings)
    tight:on(function() end)
    tight:run(PLAYER, { { {} } })
    Helper.expectEqual(lastRejection("size").fail():leaf():message(), "payload too deep. maximum allowed depth is 2")
end

-- 스키마 실패: 경로의 첫 키는 인자 자리이고, 안쪽 메시지는 tbox 의 것 그대로다
do
    const object = Type.Object({ count = Type.Number() })
    const endpoint = Endpoint(Remote.Event(Type.Pack(Type.String(), object)))
    endpoint:on(function() end)
    const value = { count = "x" }
    endpoint:run(PLAYER, "bob", value)
    const fail = lastRejection("schema").fail
    Helper.expectPath(fail, { 2, "count" })
    const inner = (object:check(value) :: any)():message()
    Helper.expectFail(fail, "argument 2 check failed.\n  " .. string.gsub(inner, "\n", "\n  "))
    Helper.expectEqual(fail().phase, "type")

    -- 제약 실패도 같은 자리 번호로 감싼다
    const bounded = Endpoint(Remote.Event(Type.Pack((Type.Number({ max = 10 })))))
    bounded:on(function() end)
    bounded:run(PLAYER, 11)
    const constraintFail = lastRejection("schema").fail
    Helper.expectPath(constraintFail, { 1 })
    Helper.expectEqual(constraintFail().phase, "constraint")
end

-- pre 훅: priority 오름차순, 같으면 등록 순. 핸들러보다 먼저 돈다
do
    const log: { string } = {}
    const endpoint = Endpoint(Remote.Event(Type.Pack((Type.Number()))))
    endpoint:on(function()
        table.insert(log, "handler")
    end)
    endpoint:pre(function()
        table.insert(log, "a10")
        return nil
    end, { priority = 10 })
    endpoint:pre(function()
        table.insert(log, "b0")
        return nil
    end)
    endpoint:pre(function()
        table.insert(log, "c10")
        return nil
    end, { priority = 10 })
    endpoint:pre(function()
        table.insert(log, "d-5")
        return nil
    end, { priority = -5 })
    endpoint:run(PLAYER, 1)
    expectNoRejection()
    Helper.expectEqual(table.concat(log, " "), "d-5 b0 a10 c10 handler")
end

-- pre 훅은 검사를 통과한 얼린 인자를 받고, 실패를 돌려주면 나머지 훅과 핸들러를 건너뛴다
do
    const log: { string } = {}
    local seen: any = nil
    const endpoint = Endpoint(Remote.Event(Type.Pack(Type.String(), (Type.Optional(Type.Number())))))
    endpoint:on(function()
        table.insert(log, "handler")
    end)
    endpoint:pre(function(player: any, args: any)
        seen = args
        Helper.expectEqual(player, PLAYER)
        return function()
            return Type.TypeFailure("rate limited")
        end
    end)
    endpoint:pre(function()
        table.insert(log, "second")
        return nil
    end)
    endpoint:run(PLAYER, "bob")
    Helper.expectFail(lastRejection("pre").fail, "rate limited")
    Helper.expectEqual(#log, 0)
    -- 생략된 뒤쪽 인자도 n 에 든다
    Helper.expectEqual(seen.n, 2)
    Helper.expectEqual(seen[1], "bob")
    Helper.expectTrue(table.isfrozen(seen), "pre hook args must be frozen")
end

-- 훅이 실패 함수가 아닌 것을 돌려주면 그 자리에서 에러다 (false 가 거부를 조용히 삼키지 않도록)
do
    const endpoint = Endpoint(Remote.Event(Type.Pack()))
    endpoint:on(function() end)
    endpoint:pre(function(): any
        return "denied"
    end)
    Helper.expectError(function()
        endpoint:run(PLAYER)
    end, "pre hook must return a failure function or nil, but got string")
end

-- post 훅: 결과를 순서대로 바꾼다
do
    const endpoint = Endpoint(Remote.Function(Type.Pack((Type.Number())), Type.Number()))
    endpoint:on(function(_player: any, value: number): number
        return value
    end)
    endpoint:post(function(_player: any, result: number): (number, Type.LazyFailure?)
        return result * 10, nil
    end, { priority = 1 })
    endpoint:post(function(_player: any, result: number): (number, Type.LazyFailure?)
        return result + 1, nil
    end)
    -- (2 + 1) * 10: priority 0 이 먼저
    Helper.expectEqual(endpoint:run(PLAYER, 2), 30)
    expectNoRejection()
end

-- post 훅의 거부: Function 은 nil 을 돌려준다
do
    const endpoint = Endpoint(Remote.Function(Type.Pack(), Type.Number()))
    endpoint:on(function(): number
        return 1
    end)
    endpoint:post(function(_player: any, result: number): (number, Type.LazyFailure?)
        return result, function()
            return Type.TypeFailure("result hidden")
        end
    end)
    Helper.expectEqual(select("#", endpoint:run(PLAYER)), 0)
    Helper.expectFail(lastRejection("post").fail, "result hidden")
end

-- Event 의 핸들러 반환값은 버리고 post 훅은 nil 을 받는다
do
    local seen: any = "unset"
    const endpoint = Endpoint(Remote.Event(Type.Pack()))
    endpoint:on(function(): any
        return "ignored"
    end)
    endpoint:post(function(_player: any, result: any): (any, Type.LazyFailure?)
        seen = result
        return result, nil
    end)
    Helper.expectEqual(select("#", endpoint:run(PLAYER)), 0)
    Helper.expectEqual(seen, nil)
end

-- Function 은 인자 거부에서도 nil 을 돌려준다 (실패 이유를 클라이언트에 알리지 않는다)
do
    local calls = 0
    const endpoint = Endpoint(Remote.Function(Type.Pack((Type.String())), Type.Number()))
    endpoint:on(function(): number
        calls += 1
        return 1
    end)
    Helper.expectEqual(endpoint:run(PLAYER, "sword"), 1)
    Helper.expectEqual(select("#", endpoint:run(PLAYER, 5)), 0)
    lastRejection("schema")
    Helper.expectEqual(calls, 1)
end

-- checkReturns: 켜면 응답을 returns 로 검사하고, 끄면(기본) 서버를 믿고 그대로 돌려준다
do
    const checked = Endpoint(Remote.Function(Type.Pack(), Type.Number(), { checkReturns = true }))
    checked:on(function(): any
        return "oops"
    end)
    Helper.expectEqual(checked:run(PLAYER), nil)
    const fail = lastRejection("returns").fail
    Helper.expectFail(fail, "return value check failed.\n  " .. (Type.Number():check("oops") :: any)():message())
    Helper.expectEqual(#fail():path(), 0)

    const unchecked = Endpoint(Remote.Function(Type.Pack(), Type.Number()))
    unchecked:on(function(): any
        return "oops"
    end)
    Helper.expectEqual(unchecked:run(PLAYER), "oops")
    expectNoRejection()

    const passing = Endpoint(Remote.Function(Type.Pack(), Type.Number(), { checkReturns = true }))
    passing:on(function(): number
        return 3
    end)
    Helper.expectEqual(passing:run(PLAYER), 3)
    expectNoRejection()
end

-- 코덱: 와이어 하나를 maxWireBytes 로 먼저 보고 decode 한 뒤 같은 검사를 돈다. 응답은 returnsCodec 이 encode 한다
do
    local decodeCalls = 0
    const codec = {
        maxWireBytes = 8,
        decode = function(wire: any): ...any
            decodeCalls += 1
            if wire == "bad" then
                error("malformed wire 'bad'")
            end
            return string.match(wire, "^([^,]*),(.*)$")
        end,
        encode = function(a: any, b: any): any
            return `{a},{b}`
        end,
    }
    const returnsCodec = {
        decode = function(wire: any): ...any
            return tonumber(wire)
        end,
        encode = function(result: any): any
            return `#{result}`
        end,
    }
    local received: { any } = {}
    const endpoint = Endpoint(Remote.Function(Type.Pack(Type.String(), (Type.String())), Type.Number(), {
        codec = codec,
        returnsCodec = returnsCodec,
    }))
    endpoint:on(function(_player: any, a: string, b: string): number
        received = { a, b }
        return #a + #b
    end)

    Helper.expectEqual(endpoint:run(PLAYER, codec.encode("ab", "cde")), "#5")
    expectNoRejection()
    Helper.expectEqual(received[1], "ab")
    Helper.expectEqual(received[2], "cde")

    -- 디코드 전 상한: decode 를 부르지 않는다
    decodeCalls = 0
    Helper.expectEqual(endpoint:run(PLAYER, "abcd,efghi"), nil)
    Helper.expectFail(lastRejection("wire").fail, "encoded payload too large. maximum allowed size is 8 bytes")
    Helper.expectEqual(decodeCalls, 0)

    -- 상한이 있으면 와이어는 buffer 나 문자열이어야 한다
    endpoint:run(PLAYER, { "ab", "cd" })
    Helper.expectFail(lastRejection("wire").fail, "encoded payload must be a buffer or a string, but got table")

    -- 와이어는 정확히 하나
    endpoint:run(PLAYER, "a,b", "c,d")
    Helper.expectFail(lastRejection("wire").fail, "expected 1 encoded payload, but got 2 values")

    -- 디코더의 에러는 거부가 되고, 에러 문자열(와이어 내용을 담을 수 있음)은 실패에 넣지 않는다
    endpoint:run(PLAYER, "bad")
    Helper.expectFail(lastRejection("wire").fail, "encoded payload could not be decoded")

    -- 디코드한 논리 인자도 스키마 검사를 받는다 (경로는 인자 자리부터)
    const loose = Endpoint(Remote.Event(Type.Pack((Type.Number())), {
        codec = {
            decode = function(wire: any): ...any
                return wire, wire
            end,
            encode = function(...: any): any
                return ...
            end,
        },
    }))
    loose:on(function() end)
    loose:run(PLAYER, 1)
    Helper.expectFail(lastRejection("arguments").fail, "too many arguments. expected at most 1, but got 2")
end

-- onReject 가 없으면 조용히 버린다
do
    const quiet = Pipeline.Endpoint(
        "Quiet",
        Remote.Function(Type.Pack((Type.Number())), Type.Number()),
        Pipeline.resolveServerOptions(nil, 2)
    )
    quiet:on(function(): number
        return 1
    end)
    Helper.expectEqual(quiet:run(PLAYER, "x"), nil)
end

-- 핸들러 규칙: 하나만, 첫 on 에서 bind 가 한 번 불린다, 핸들러 없이 run 하면 에러
do
    local binds = 0
    const endpoint = Pipeline.Endpoint("Bound", Remote.Event(Type.Pack()), settings, function()
        binds += 1
    end)
    Helper.expectError(function()
        endpoint:run(PLAYER)
    end, "remote 'Bound' has no handler")
    endpoint:on(function() end)
    Helper.expectEqual(binds, 1)
    Helper.expectError(function()
        endpoint:on(function() end)
    end, "remote 'Bound' already has a handler")
    Helper.expectEqual(binds, 1)
    Helper.expectError(function()
        endpoint:on(5 :: any)
    end, "handler must be a function, but got number")
end

-- 훅과 서버 옵션 검증
do
    const endpoint = Endpoint(Remote.Event(Type.Pack()))
    Helper.expectError(function()
        endpoint:pre(5 :: any)
    end, "pre hook must be a function, but got number")
    Helper.expectError(function()
        endpoint:post(function() end, { order = 1 } :: any)
    end, "unknown option 'order' for hook")
    Helper.expectError(function()
        endpoint:pre(function() end, { priority = "high" } :: any)
    end, "hook priority must be a number, but got high")
    Helper.expectError(function()
        Pipeline.resolveServerOptions({ onReject = 5 } :: any, 2)
    end, "option 'onReject' must be a function, but got number")
    Helper.expectError(function()
        Pipeline.resolveServerOptions({ debug = true } :: any, 2)
    end, "unknown option 'debug' for server")
    Helper.expectError(function()
        Pipeline.resolveServerOptions({ limits = { maxDepth = -1 } }, 2)
    end, "limit 'maxDepth' must be a number of at least 1, but got -1")
    Helper.expectError(function()
        Pipeline.Endpoint("Fake", { kind = "Event", args = Type.Pack() }, settings)
    end, "remote 'Fake' is not a Remote.Event or Remote.Function")
end

return true
