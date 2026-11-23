--!strict

-- 원격 명세 (docs/remote-design.md 2절). 명세는 순수 데이터라 Instance 없이 만들고 검사할 수 있다.
-- 만드는 시점에 모양을 확인한다. 정적 타입은 옵션 테이블의 모르는 키를 잡지 못하므로(tbox 와 같음) 런타임 거부가 유일한 방어다.
-- error level 은 모두 명세를 만든 사용자 코드를 가리킨다 (Event/Function/define 이 부르는 헬퍼는 한 단계 더 깊다)

const Limits = require("./limits")
const Tbox = require("../roblox_packages/tbox")

-- 와이어 모양을 아는 유일한 곳. decode 는 디코드 전 상한(maxWireBytes)을 통과한 와이어 하나를 논리 인자로,
-- encode 는 논리 인자를 와이어 하나로 바꾼다. 없으면 인자를 그대로 보낸다
export type Codec = {
    maxWireBytes: number?,
    decode: (wire: any) -> ...any,
    encode: (...any) -> any,
}

export type EventOptions = {
    id: string?,
    title: string?,
    description: string?,
    limits: Limits.Limits?,
    codec: Codec?,
}

export type FunctionOptions = {
    id: string?,
    title: string?,
    description: string?,
    limits: Limits.Limits?,
    codec: Codec?,
    -- 이 엔드포인트만 응답도 항상 returns 로 검사한다 (서버는 신뢰 주체라 기본은 검사하지 않는다)
    checkReturns: boolean?,
    -- 응답의 와이어 모양. 서버가 encode 하고 클라이언트가 decode 한다 (요청의 codec 과 스키마가 다르므로 따로 둔다)
    returnsCodec: Codec?,
}

-- 명세는 얼린 테이블이라 필드가 read 다
export type Event<P> = { read kind: "Event", read args: P, read options: EventOptions? }
export type Function<P, R> = { read kind: "Function", read args: P, read returns: R, read options: FunctionOptions? }

-- 이 모듈이 만든 명세. 덕 타이핑(kind 필드) 대신 이것으로 판정한다 (tbox 의 isSchema 와 같은 이유)
const specs: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

const EVENT_OPTIONS = table.freeze({ id = true, title = true, description = true, limits = true, codec = true })
const FUNCTION_OPTIONS = table.freeze({
    id = true,
    title = true,
    description = true,
    limits = true,
    codec = true,
    checkReturns = true,
    returnsCodec = true,
})

const function checkCodec(name: string, codec: any)
    if type(codec) ~= "table" then
        error(`option '{name}' must be a codec table, but got {typeof(codec)}`, 4)
    end
    if type(codec.decode) ~= "function" or type(codec.encode) ~= "function" then
        error(`option '{name}' must have decode and encode functions`, 4)
    end
    const maximum = codec.maxWireBytes
    if maximum ~= nil and (type(maximum) ~= "number" or not (maximum >= 1)) then
        error(`codec maxWireBytes must be a number of at least 1, but got {tostring(maximum)}`, 4)
    end
end

const function checkOptions(kind: string, options: any, allowed: any)
    if options == nil then
        return
    end
    if type(options) ~= "table" then
        error(`{kind} options must be a table, but got {typeof(options)}`, 3)
    end

    for key, value in next, options do
        if type(key) ~= "string" or not allowed[key] then
            error(`unknown option '{tostring(key)}' for {kind}`, 3)
        end
        if (key == "id" or key == "title" or key == "description") and type(value) ~= "string" then
            error(`option '{key}' must be a string, but got {typeof(value)}`, 3)
        elseif key == "checkReturns" and type(value) ~= "boolean" then
            error(`option 'checkReturns' must be a boolean, but got {typeof(value)}`, 3)
        elseif key == "codec" or key == "returnsCodec" then
            checkCodec(key, value)
        end
    end

    -- 한도는 여기서 한 번 풀어 보아 잘못된 키를 만드는 시점에 거부한다 (서버가 엔드포인트를 만들 때 다시 푼다)
    Limits.resolve(Limits.DEFAULT_LIMITS, options.limits, 4)
end

-- args 는 Type.Pack(...) 이다. Pack 은 table.pack 의 결과라 n 과 자리마다의 스키마를 본다
const function checkArgs(kind: string, args: any)
    if type(args) ~= "table" or type(args.n) ~= "number" then
        error(`{kind} arguments must be a Type.Pack of schemas, but got {typeof(args)}`, 3)
    end
    for index = 1, args.n do
        if not Tbox.isSchema(args[index]) then
            error(`{kind} argument {index} must be a schema, but got {typeof(args[index])}`, 3)
        end
    end
end

--- Declares a RemoteEvent whose arguments the server checks against `args`.
---
--- `args` is `Type.Pack(...)`; wrap the last schema in parentheses so its static type is kept.
--- Options: `limits` (overrides the server limits), `codec` (wire format, see `Codec`), and
--- `id`/`title`/`description` (strings for documentation tools). Errors at construction on an
--- argument that is not a schema and on an unknown or malformed option. Returns a frozen spec with a
--- frozen copy of `options`.
const function Event<P>(args: P, options: EventOptions?): Event<P>
    checkArgs("Event", args)
    checkOptions("Event", options, EVENT_OPTIONS)
    -- 얼린 옵션 테이블은 필드가 read 라 EventOptions 와 맞지 않으므로 any 로 넘긴다
    const spec: Event<P> = table.freeze({
        kind = "Event" :: "Event",
        args = args,
        options = if options then table.freeze(table.clone(options)) else nil,
    }) :: any
    specs[spec] = true
    return spec
end

--- Declares a RemoteFunction whose arguments the server checks against `args`.
---
--- `returns` is the response schema, checked only when `checkReturns` is true (the server is trusted
--- by default). Takes the options of `Event` plus `checkReturns` and `returnsCodec` (the response wire
--- format, encoded by the server and decoded by the client). Errors at construction like `Event`, and
--- when `returns` is not a schema.
const function Function<P, R>(args: P, returns: R, options: FunctionOptions?): Function<P, R>
    checkArgs("Function", args)
    if not Tbox.isSchema(returns) then
        error(`Function returns must be a schema, but got {typeof(returns)}`, 2)
    end
    checkOptions("Function", options, FUNCTION_OPTIONS)
    const spec: Function<P, R> = table.freeze({
        kind = "Function" :: "Function",
        args = args,
        returns = returns,
        options = if options then table.freeze(table.clone(options)) else nil,
    }) :: any
    specs[spec] = true
    return spec
end

--- Returns true when `value` was made by `Event` or `Function` (not duck typing).
const function isSpec(value: unknown): boolean
    return specs[value] == true
end

-- 키는 RemoteEvent/RemoteFunction 의 Name 이 되므로 문자열만 받는다
--- Checks a map of remote names to specs and freezes it in place.
---
--- Returns the same table. Errors when a key is not a string or a value is not a `Remote.Event` or
--- `Remote.Function`. Pass the result to `Remote.server`; the client takes its type with `typeof`.
const function define<D>(defs: D): D
    if type(defs) ~= "table" then
        error(`remote definitions must be a table, but got {typeof(defs)}`, 2)
    end
    for name, spec in next, defs :: any do
        if type(name) ~= "string" then
            error(`remote definition name must be a string, but got {typeof(name)}`, 2)
        end
        if not isSpec(spec) then
            error(`remote definition '{name}' must be a Remote.Event or Remote.Function, but got {typeof(spec)}`, 2)
        end
    end
    return table.freeze(defs :: any)
end

-- 인자는 이름이 없으므로 타입만 적는다
--- Returns the handler signature of a spec as a Luau type string (for docs).
---
--- Example: `(player: Player, string, number) -> ()` for an Event; a Function has its `returns` type
--- in place of `()`. Errors when `spec` is not a `Remote.Event` or `Remote.Function`.
const function luau(spec: any): string
    if not isSpec(spec) then
        error(`expected a Remote.Event or Remote.Function, but got {typeof(spec)}`, 2)
    end

    const parts = { "player: Player" }
    for index = 1, spec.args.n do
        const text: string = spec.args[index]:luau()
        table.insert(parts, text)
    end
    -- `() -> string | number` 는 union 을 돌려주는 함수로 읽히므로 반환 타입을 괄호로 감싸지 않는다
    const returns = if spec.kind == "Function" then spec.returns:luau() else "()"
    return `({table.concat(parts, ", ")}) -> {returns}`
end

return table.freeze({
    Event = Event,
    Function = Function,
    define = define,
    isSpec = isSpec,
    luau = luau,
})
