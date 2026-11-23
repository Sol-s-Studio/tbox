--!strict

-- 서버 요청 파이프라인 (docs/remote-design.md 2절). Instance 를 모르므로 luau CLI 에서 그대로 테스트한다.
-- player 는 여기서 불투명한 값이다 (바인딩이 OnServerEvent 의 Player 를 넘긴다).
--
--   [코덱: 와이어 1개, maxWireBytes, decode] -> 인자 개수 -> measure -> 스키마 검사 -> pre 훅 -> 핸들러 -> post 훅
--   -> [checkReturns] -> [returnsCodec: encode]
--
-- 어느 단계든 실패하면 나머지를 건너뛰고 onReject(player, name, fail, stage) 를 부른다. RemoteFunction 은 nil 을
-- 돌려준다 (실패 이유를 클라이언트에 알리지 않는다). onReject 가 없으면 조용히 버린다 (공격자가 로그를 채울 수 있다).

const Limits = require("./limits")
const Spec = require("./spec")
const Tbox = require("../roblox_packages/tbox")

-- 어느 단계에서 거부했나. 실패 객체의 phase("type" | "constraint")와 별개로 파이프라인의 자리를 알린다
export type Stage = "arguments" | "wire" | "size" | "schema" | "pre" | "post" | "returns"

-- 검사를 통과한 논리 인자. 얼려서 넘기므로 pre 훅은 거부만 할 수 있고 인자를 바꿀 수 없다
export type Args = { [number]: any, n: number }

export type HookOptions = { priority: number? }

export type ServerOptions = {
    onReject: ((player: any, name: string, fail: Tbox.LazyFailure, stage: Stage) -> ())?,
    limits: Limits.Limits?,
}

-- 서버 전체 설정을 한 번 풀어 둔 것
export type Settings = {
    read onReject: ((player: any, name: string, fail: Tbox.LazyFailure, stage: Stage) -> ())?,
    read limits: Limits.ResolvedLimits,
}

type Hook = { fn: (...any) -> ...any, priority: number, order: number }

export type Endpoint = {
    name: string,
    spec: any,
    on: (self: Endpoint, handler: (...any) -> ...any) -> (),
    pre: (self: Endpoint, hook: (player: any, args: Args) -> Tbox.LazyFailure?, options: HookOptions?) -> (),
    post: (self: Endpoint, hook: (player: any, result: any) -> (any, Tbox.LazyFailure?), options: HookOptions?) -> (),
    run: (self: Endpoint, player: any, ...any) -> ...any,
}

const SERVER_OPTIONS = table.freeze({ onReject = true, limits = true })
const HOOK_OPTIONS = table.freeze({ priority = true })

--- Validates `Remote.server` options and resolves limits over `Remote.Limits`.
---
--- Accepts `onReject` (a function) and `limits`. Raises an error at call stack `level` (the depth to
--- user code) on an unknown key, a wrong type, or a bad limit.
const function resolveServerOptions(options: ServerOptions?, level: number): Settings
    if options == nil then
        return table.freeze({ limits = Limits.DEFAULT_LIMITS })
    end
    if type(options) ~= "table" then
        error(`server options must be a table, but got {typeof(options)}`, level)
    end

    for key in next, options :: any do
        if type(key) ~= "string" or not (SERVER_OPTIONS :: any)[key] then
            error(`unknown option '{tostring(key)}' for server`, level)
        end
    end
    if options.onReject ~= nil and type(options.onReject) ~= "function" then
        error(`option 'onReject' must be a function, but got {typeof(options.onReject)}`, level)
    end

    return table.freeze({
        onReject = options.onReject,
        limits = Limits.resolve(Limits.DEFAULT_LIMITS, options.limits, level + 1),
    })
end

const methods = {}
const endpointMeta = { __index = methods }

-- priority 오름차순, 같으면 등록 순. table.sort 는 안정 정렬이 아니므로 등록 순서를 키로 함께 비교한다
const function hookBefore(a: Hook, b: Hook): boolean
    if a.priority ~= b.priority then
        return a.priority < b.priority
    end
    return a.order < b.order
end

const function addHook(self: any, list: { Hook }, kind: string, hook: any, options: HookOptions?)
    if type(hook) ~= "function" then
        error(`{kind} hook must be a function, but got {typeof(hook)}`, 3)
    end
    if options ~= nil then
        if type(options) ~= "table" then
            error(`hook options must be a table, but got {typeof(options)}`, 3)
        end
        for key in next, options :: any do
            if type(key) ~= "string" or not (HOOK_OPTIONS :: any)[key] then
                error(`unknown option '{tostring(key)}' for hook`, 3)
            end
        end
    end
    const priority = if options and options.priority ~= nil then options.priority else 0
    if type(priority) ~= "number" or priority ~= priority then
        error(`hook priority must be a number, but got {tostring(priority)}`, 3)
    end

    self._hookCount += 1
    table.insert(list, { fn = hook, priority = priority, order = self._hookCount })
    table.sort(list, hookBefore)
end

--- Sets the endpoint's handler, which runs after every argument check passes.
---
--- The handler gets `(player, ...args)` with the checked arguments. A Function's return value is the
--- response; an Event's is ignored. The first call connects the remote. Errors when `handler` is not
--- a function or the endpoint already has one.
function methods.on(self: any, handler: any)
    if type(handler) ~= "function" then
        error(`handler must be a function, but got {typeof(handler)}`, 2)
    end
    -- 핸들러가 둘이면 어느 쪽 결과를 돌려줄지 정할 수 없고, 바인딩은 첫 on 에서 한 번만 연결한다
    if self._handler then
        error(`remote '{self.name}' already has a handler`, 2)
    end
    self._handler = handler
    const bind: ((endpoint: any) -> ())? = self._bind
    if bind then
        bind(self)
    end
end

--- Adds a hook that runs before the handler and can reject the request.
---
--- The hook gets `(player, args)`, where `args` is the frozen, checked argument pack (`{ n, ... }`),
--- and returns nil to continue or a `LazyFailure` to reject at stage `"pre"`. Hooks run in ascending
--- `options.priority` (default 0), then in the order they were added. Errors on a hook that is not a
--- function or an unknown option; a hook that returns anything but nil or a function raises an error
--- when it runs.
function methods.pre(self: any, hook: any, options: HookOptions?)
    addHook(self, self._pre, "pre", hook, options)
end

--- Adds a hook that runs after the handler and can replace the result or reject.
---
--- The hook gets `(player, result)` (nil for an Event) and returns `(newResult, failure?)`. The first
--- value replaces the result, so return `result` to keep it; a `LazyFailure` as the second value
--- rejects at stage `"post"`. Ordering and errors are the same as for `pre`.
function methods.post(self: any, hook: any, options: HookOptions?)
    addHook(self, self._post, "post", hook, options)
end

-- 거부를 알리고 아무것도 돌려주지 않는다 (RemoteFunction 은 클라이언트에 nil 이 간다)
const function reject(self: any, player: any, fail: Tbox.LazyFailure, stage: Stage)
    const onReject: ((player: any, name: string, fail: Tbox.LazyFailure, stage: Stage) -> ())? = self._onReject
    if onReject then
        onReject(player, self.name, fail, stage)
    end
end

-- 와이어 하나를 디코드 전 상한으로 보고 논리 인자로 푼다. 실패하면 (nil, 실패)
const function decodeWire(codec: Spec.Codec, count: number, ...: any): (Args?, Tbox.LazyFailure?)
    -- 코덱이 있으면 와이어는 정확히 하나다
    if count ~= 1 then
        return nil,
            function()
                return Tbox.TypeFailure(`expected 1 encoded payload, but got {count} values`)
            end
    end
    const wire = ...

    -- 디코드 전 상한. 디코드 비용도 예산 안에 들게 와이어 모양의 싼 길이만 본다
    const maximum = codec.maxWireBytes
    if maximum then
        const ty = type(wire)
        const size = if ty == "buffer" then buffer.len(wire) elseif ty == "string" then #wire else nil
        if size == nil then
            return nil,
                function()
                    return Tbox.TypeFailure(`encoded payload must be a buffer or a string, but got {ty}`)
                end
        end
        if size > maximum then
            return nil,
                function()
                    return Tbox.TypeFailure(`encoded payload too large. maximum allowed size is {maximum} bytes`)
                end
        end
    end

    -- 디코더는 조작된 와이어에서 에러를 낼 수 있다. 에러 문자열은 와이어 내용을 담을 수 있어 실패에 넣지 않는다
    const decoded = table.pack(pcall(codec.decode, wire))
    if not decoded[1] then
        return nil, function()
            return Tbox.TypeFailure("encoded payload could not be decoded")
        end
    end
    const args = table.create(decoded.n - 1) :: Args
    for index = 2, decoded.n do
        args[index - 1] = decoded[index]
    end
    args.n = decoded.n - 1
    return args, nil
end

-- 인자 개수, 크기, 스키마. 통과하면 얼린 논리 인자를, 실패하면 (nil, 실패, 단계)
const function checkArgs(self: any, count: number, ...: any): (Args?, Tbox.LazyFailure?, Stage?)
    const schemas = self.spec.args

    -- 와이어
    local args: Args
    if self._codec then
        const decoded, wireFailure = decodeWire(self._codec, count, ...)
        if decoded == nil then
            return nil, wireFailure, "wire"
        end
        args = decoded
    else
        args = table.pack(...)
    end

    -- 개수: 가장 긴 필수 접두사 이상, 전체 길이 이하. 생략된 뒤쪽 Optional 은 nil 로 본다
    const total = schemas.n
    const given = args.n
    if given > total then
        return nil,
            function()
                return Tbox.TypeFailure(`too many arguments. expected at most {total}, but got {given}`, total + 1)
            end,
            "arguments"
    end
    const required = self._required
    if given < required then
        return nil,
            function()
                return Tbox.TypeFailure(`too few arguments. expected at least {required}, but got {given}`, given + 1)
            end,
            "arguments"
    end

    -- 크기: 요청 전체가 예산 하나를 나눈다. 자리 번호가 경로의 첫 키다
    const sizeFailure, at = Limits.measureMany(args, given, self._limits)
    if sizeFailure then
        const failed: Tbox.LazyFailure = sizeFailure
        return nil,
            function()
                return Tbox.WrapFailure(at, failed(), `argument {at} exceeded the size limit.`)
            end,
            "size"
    end

    -- 스키마: measure 를 통과한 값만 넣으므로 이 비용도 예산 안이다
    for index = 1, total do
        const schemaFailure = schemas[index]:check(args[index])
        if schemaFailure then
            const failed: Tbox.LazyFailure = schemaFailure
            return nil,
                function()
                    return Tbox.WrapFailure(index, failed(), `argument {index} check failed.`)
                end,
                "schema"
        end
    end

    args.n = total
    return table.freeze(args), nil, nil
end

-- 훅이 돌려준 실패가 함수인지 본다. false 나 문자열을 돌려주면 거부가 조용히 사라지거나 onReject 에서 터지므로 그 자리에서 알린다
const function checkHookFailure(kind: string, fail: any): Tbox.LazyFailure?
    if fail ~= nil and type(fail) ~= "function" then
        error(`{kind} hook must return a failure function or nil, but got {typeof(fail)}`, 3)
    end
    return fail
end

--- Runs one request through the pipeline; returns nothing when it is rejected.
---
--- Order: wire (with a `codec`: exactly one payload, `maxWireBytes`, `decode`), argument count, size,
--- schema, `pre` hooks, handler, `post` hooks, `checkReturns`, then `returnsCodec.encode`. The first
--- failure skips the rest and calls `onReject(player, name, fail, stage)` with stage `"wire"`,
--- `"arguments"`, `"size"`, `"schema"`, `"pre"`, `"post"` or `"returns"`; a RemoteFunction then
--- answers nil. A Function returns its (encoded) result and an Event returns nothing. Errors when no
--- handler is set. Errors from the handler, the hooks and `encode` are not caught (`decode` errors
--- become a `"wire"` rejection).
function methods.run(self: any, player: any, ...: any): ...any
    const handler: ((...any) -> ...any)? = self._handler
    if handler == nil then
        error(`remote '{self.name}' has no handler`, 2)
    end

    -- 인자 검사
    const args, argsFailure, stage = checkArgs(self, select("#", ...), ...)
    if args == nil then
        reject(self, player, argsFailure :: Tbox.LazyFailure, stage :: Stage)
        return
    end

    -- pre 훅: 거부만 한다
    for _, hook in self._pre do
        const fail = checkHookFailure("pre", hook.fn(player, args))
        if fail then
            reject(self, player, fail, "pre")
            return
        end
    end

    -- 핸들러와 post 훅: 결과를 바꾸거나 거부한다. Event 의 결과는 nil 이다
    local result = handler(player, table.unpack(args, 1, args.n))
    if self.spec.kind == "Event" then
        result = nil
    end
    for _, hook in self._post do
        const changed, fail = hook.fn(player, result)
        if checkHookFailure("post", fail) then
            reject(self, player, fail, "post")
            return
        end
        result = changed
    end
    if self.spec.kind == "Event" then
        return
    end

    -- 응답 검사: 켠 엔드포인트만
    if self._checkReturns then
        const returnsFailure = self.spec.returns:check(result)
        if returnsFailure then
            const failed: Tbox.LazyFailure = returnsFailure
            reject(self, player, function()
                return Tbox.WrapFailure(nil, failed(), "return value check failed.")
            end, "returns")
            return
        end
    end

    -- 응답 인코드
    const returnsCodec: any = self._returnsCodec
    if returnsCodec then
        return returnsCodec.encode(result)
    end
    return result
end

-- 뒤에서부터 nil 을 받지 않는 첫 자리까지가 필수 접두사다
const function requiredCount(schemas: any): number
    for index = schemas.n, 1, -1 do
        if not schemas[index]:isNilable() then
            return index
        end
    end
    return 0
end

-- 바인딩은 bind 가 불릴 때(첫 on) OnServerEvent 를 연결한다. 연결 전에 온 RemoteEvent 는 엔진이 쌓아 두었다가 첫 연결에
-- 전달하므로(Studio 실측, docs/remote-design.md "Studio 실측"), 핸들러 없이 먼저 연결하면 그 몫을 버리게 된다
--- Creates the endpoint for one spec; `bind` is called once, on the first `on`.
---
--- The endpoint's limits are `settings.limits` overlaid with the spec's `limits`. Errors when `spec`
--- is not a `Remote.Event` or `Remote.Function`.
const function Endpoint(name: string, spec: any, settings: Settings, bind: ((endpoint: any) -> ())?): Endpoint
    if not Spec.isSpec(spec) then
        error(`remote '{name}' is not a Remote.Event or Remote.Function`, 2)
    end
    const options = spec.options or {}
    return setmetatable({
        name = name,
        spec = spec,
        _handler = nil :: any,
        _bind = bind,
        _onReject = settings.onReject,
        _limits = Limits.resolve(settings.limits, options.limits, 2),
        _codec = options.codec,
        _returnsCodec = options.returnsCodec,
        _checkReturns = options.checkReturns == true,
        _required = requiredCount(spec.args),
        _pre = {},
        _post = {},
        _hookCount = 0,
    }, endpointMeta) :: any
end

return table.freeze({
    Endpoint = Endpoint,
    resolveServerOptions = resolveServerOptions,
})
