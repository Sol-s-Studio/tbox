--!strict

-- 클라이언트 바인딩. 명세 런타임 없이 이름 목록만 받아 폴더 아래 인스턴스를 기다린다 (타입은 typeof(require(명세)) 캐스트로 받는다).
-- 검사는 하지 않는다 (클라이언트 쪽 검사는 겉모양일 뿐이다). Studio 에서만 실행할 수 있으므로 연결만 한다.

export type ClientOptions = {
    -- 엔드포인트 이름마다 요청의 코덱 (서버 명세의 codec 과 같은 것)
    codecs: { [string]: any }?,
    -- 엔드포인트 이름마다 응답의 코덱 (서버 명세의 returnsCodec 과 같은 것)
    returnsCodecs: { [string]: any }?,
}

const CLIENT_OPTIONS = table.freeze({ codecs = true, returnsCodecs = true })

const function EventEndpoint(remote: any, codec: any): any
    const endpoint = {}
    --- Fires the event to the server, which checks the values.
    ---
    --- Encodes the values with `options.codecs[name]` when given.
    function endpoint.fire(_self: any, ...: any)
        if codec then
            remote:FireServer(codec.encode(...))
        else
            remote:FireServer(...)
        end
    end
    --- Connects a handler for events from the server; the values are not checked.
    ---
    --- Decodes the values with `options.codecs[name]` when given. Each call adds another connection.
    function endpoint.on(_self: any, handler: (...any) -> ())
        remote.OnClientEvent:Connect(function(...)
            if codec then
                handler(codec.decode(...))
            else
                handler(...)
            end
        end)
    end
    return table.freeze(endpoint)
end

const function FunctionEndpoint(remote: any, codec: any, returnsCodec: any): any
    const endpoint = {}
    --- Invokes the server function and returns its response, yielding until it answers.
    ---
    --- Returns nil when the server rejects the request (a handler that returns nil looks the same).
    --- Encodes the arguments with `options.codecs[name]` and decodes a non-nil response with
    --- `options.returnsCodecs[name]`, when given.
    function endpoint.invoke(_self: any, ...: any): any
        const result = if codec then remote:InvokeServer(codec.encode(...)) else remote:InvokeServer(...)
        -- 서버가 거부하면 nil 이 온다. nil 은 디코드하지 않는다
        if returnsCodec and result ~= nil then
            return returnsCodec.decode(result)
        end
        return result
    end
    return table.freeze(endpoint)
end

const function checkOptions(options: any)
    if options == nil then
        return
    end
    if type(options) ~= "table" then
        error(`client options must be a table, but got {typeof(options)}`, 4)
    end
    for key in next, options do
        if type(key) ~= "string" or not (CLIENT_OPTIONS :: any)[key] then
            error(`unknown option '{tostring(key)}' for client`, 4)
        end
    end
end

--- Builds the frozen client endpoint map behind `Remote.client`.
---
--- Waits for each name under `folder` with `WaitForChild` (yielding until the server creates it) and
--- makes a `fire`/`on` endpoint for a RemoteEvent or an `invoke` endpoint for a RemoteFunction.
--- Errors on a name that is not a string, an unknown option, or a child of another class.
const function Client(names: { string }, folder: any, options: ClientOptions?): any
    if type(names) ~= "table" then
        error(`client names must be a table of strings, but got {typeof(names)}`, 3)
    end
    if typeof(folder) ~= "Instance" then
        error(`client folder must be an Instance, but got {typeof(folder)}`, 3)
    end
    checkOptions(options)
    const codecs = options and options.codecs or {}
    const returnsCodecs = options and options.returnsCodecs or {}

    const map = {}
    for _, name: any in names do
        if type(name) ~= "string" then
            error(`client names must be strings, but got {typeof(name)}`, 3)
        end
        -- 서버가 만들 때까지 기다린다. 클래스는 인스턴스에서 읽는다 (클라이언트는 명세의 kind 를 모른다)
        const remote = (folder :: any):WaitForChild(name)
        if remote:IsA("RemoteEvent") then
            map[name] = EventEndpoint(remote, codecs[name])
        elseif remote:IsA("RemoteFunction") then
            map[name] = FunctionEndpoint(remote, codecs[name], returnsCodecs[name])
        else
            error(`'{name}' is a {remote.ClassName}, but RemoteEvent or RemoteFunction expected`, 3)
        end
    end
    return table.freeze(map)
end

return Client
