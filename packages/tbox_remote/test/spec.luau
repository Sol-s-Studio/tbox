--!strict

-- 명세 생성자 (src/spec.luau) 의 모양 확인과 Remote.luau 의 시그니처 문자열

const Helper = require("./helper")
const Remote = require("../src")
const Type = require("../roblox_packages/tbox")

const codec = {
    decode = function(wire: any): ...any
        return wire
    end,
    encode = function(...: any): any
        return ...
    end,
}

-- Event 는 모양을 데이터로 남기고 메타데이터를 그대로 둔다
do
    const args = Type.Pack(Type.String(), (Type.Number()))
    const spec = Remote.Event(args, { id = "economy.sendMoney", title = "Send money", description = "moves money" })
    Helper.expectEqual(spec.kind, "Event")
    Helper.expectEqual(spec.args, args)
    Helper.expectEqual((spec.options :: any).id, "economy.sendMoney")
    Helper.expectEqual((spec.options :: any).title, "Send money")
    Helper.expectEqual((spec.options :: any).description, "moves money")
    Helper.expectTrue(table.isfrozen(spec), "spec must be frozen")
    Helper.expectTrue(table.isfrozen(spec.options :: any), "spec options must be frozen")
    -- 옵션 없이도 된다
    Helper.expectEqual(Remote.Event(Type.Pack()).options, nil)
end

-- Function 은 returns 와 응답 옵션을 받는다
do
    const spec = Remote.Function(Type.Pack((Type.String())), Type.Number(), {
        checkReturns = true,
        codec = codec,
        returnsCodec = codec,
        limits = { maxDepth = 4 },
    })
    Helper.expectEqual(spec.kind, "Function")
    Helper.expectEqual((spec.options :: any).checkReturns, true)
end

-- args 는 스키마의 Type.Pack 이어야 한다
Helper.expectError(function()
    Remote.Event(Type.String() :: any)
end, "Event arguments must be a Type.Pack of schemas, but got table")
Helper.expectError(function()
    Remote.Event({ Type.String() } :: any)
end, "Event arguments must be a Type.Pack of schemas, but got table")
Helper.expectError(function()
    Remote.Event(Type.Pack(Type.String(), 5 :: any))
end, "Event argument 2 must be a schema, but got number")
Helper.expectError(function()
    Remote.Function(5 :: any, Type.Number())
end, "Function arguments must be a Type.Pack of schemas, but got number")
Helper.expectError(function()
    Remote.Function(Type.Pack(), "number" :: any)
end, "Function returns must be a schema, but got string")

-- 옵션 검증
Helper.expectError(function()
    Remote.Event(Type.Pack(), { checkReturns = true } :: any)
end, "unknown option 'checkReturns' for Event")
Helper.expectError(function()
    Remote.Function(Type.Pack(), Type.Number(), { rateLimit = 5 } :: any)
end, "unknown option 'rateLimit' for Function")
Helper.expectError(function()
    Remote.Event(Type.Pack(), 5 :: any)
end, "Event options must be a table, but got number")
Helper.expectError(function()
    Remote.Event(Type.Pack(), { id = 5 } :: any)
end, "option 'id' must be a string, but got number")
Helper.expectError(function()
    Remote.Function(Type.Pack(), Type.Number(), { checkReturns = "yes" } :: any)
end, "option 'checkReturns' must be a boolean, but got string")
Helper.expectError(function()
    Remote.Event(Type.Pack(), { limits = { maxItems = 1 } } :: any)
end, "unknown limit 'maxItems'")
Helper.expectError(function()
    Remote.Event(Type.Pack(), { codec = { decode = codec.decode } } :: any)
end, "option 'codec' must have decode and encode functions")
Helper.expectError(function()
    Remote.Function(Type.Pack(), Type.Number(), { returnsCodec = 5 } :: any)
end, "option 'returnsCodec' must be a codec table, but got number")
Helper.expectError(function()
    Remote.Event(Type.Pack(), { codec = { decode = codec.decode, encode = codec.encode, maxWireBytes = 0 } })
end, "codec maxWireBytes must be a number of at least 1, but got 0")

-- define 은 명세 맵을 얼려 그대로 돌려준다
do
    const defs = {
        Ping = Remote.Event(Type.Pack()),
        Price = Remote.Function(Type.Pack((Type.String())), Type.Number()),
    }
    const defined = Remote.define(defs)
    Helper.expectEqual(defined, defs)
    Helper.expectTrue(table.isfrozen(defined), "define must freeze the map")
end
Helper.expectError(function()
    Remote.define({ [1] = Remote.Event(Type.Pack()) } :: any)
end, "remote definition name must be a string, but got number")
-- kind 필드를 흉내 낸 테이블은 명세가 아니다
Helper.expectError(function()
    Remote.define({ Fake = { kind = "Event", args = Type.Pack() } } :: any)
end, "remote definition 'Fake' must be a Remote.Event or Remote.Function, but got table")
Helper.expectError(function()
    Remote.define(5 :: any)
end, "remote definitions must be a table, but got number")

-- luau: 핸들러 시그니처 (문서화용). 생성된 문자열이 Luau 타입으로 쓰일 수 있는 모양인지는 아래 문자열로 고정한다
Helper.expectEqual(
    Remote.luau(Remote.Event(Type.Pack(Type.String({ maxBytes = 32 }), (Type.Number({ min = 1 }))))),
    "(player: Player, string, number) -> ()"
)
Helper.expectEqual(Remote.luau(Remote.Event(Type.Pack())), "(player: Player) -> ()")
Helper.expectEqual(
    Remote.luau(Remote.Function(Type.Pack(Type.String(), (Type.Optional(Type.Number()))), Type.Boolean())),
    "(player: Player, string, (number)?) -> boolean"
)
Helper.expectEqual(
    Remote.luau(Remote.Function(Type.Pack(), Type.Union(Type.Pack(Type.String(), (Type.Number()))))),
    "(player: Player) -> (string) | (number)"
)
-- 위 문자열이 실제로 함수 타입으로 파싱된다
Helper.expectParsableType("(player: Player, string, number) -> ()")
Helper.expectParsableType("(player: Player, string, (number)?) -> boolean")
Helper.expectParsableType("(player: Player) -> (string) | (number)")
Helper.expectError(function()
    Remote.luau({ kind = "Event" })
end, "expected a Remote.Event or Remote.Function, but got table")

return true
