--!strict

-- 서버 바인딩. 폴더 아래 RemoteEvent/RemoteFunction 을 이름으로 찾거나 만들고 파이프라인에 연결한다.
-- Roblox 전역(Instance.new)은 함수 안에서만 읽는다: 이 모듈은 luau CLI 에서도 로드되어야 한다 (전역이 없음).
-- Studio 에서만 실행할 수 있으므로 판단은 모두 pipeline.luau 에 두고 여기는 연결만 한다.

const Pipeline = require("./pipeline")
const Spec = require("./spec")

const CLASS_NAMES: { [string]: string } = table.freeze({ Event = "RemoteEvent", Function = "RemoteFunction" }) :: any

-- 이름의 인스턴스를 찾고 없으면 만든다. 같은 이름의 다른 클래스가 있으면 잘못 연결하지 않도록 에러를 낸다
const function findOrCreate(folder: any, name: string, className: string): any
    const existing = folder:FindFirstChild(name)
    if existing then
        if not existing:IsA(className) then
            error(`'{name}' under {folder:GetFullName()} is a {existing.ClassName}, but {className} expected`, 4)
        end
        return existing
    end

    const remote = (Instance :: any).new(className)
    remote.Name = name
    remote.Parent = folder
    return remote
end

-- 클라이언트로 보내는 쪽. 검사하지 않는다 (서버가 신뢰 주체). 코덱이 있으면 같은 코덱으로 encode 한다
const function addFireMethods(endpoint: any, remote: any, codec: any)
    --- Fires the event to one player; the values are not checked (server is trusted).
    ---
    --- Encodes the values with the spec's `codec` when it has one.
    function endpoint.fireClient(_self: any, player: any, ...: any)
        if codec then
            remote:FireClient(player, codec.encode(...))
        else
            remote:FireClient(player, ...)
        end
    end
    --- Fires the event to all players; the values are not checked (server is trusted).
    ---
    --- Encodes the values with the spec's `codec` when it has one.
    function endpoint.fireAllClients(_self: any, ...: any)
        if codec then
            remote:FireAllClients(codec.encode(...))
        else
            remote:FireAllClients(...)
        end
    end
end

--- Builds the frozen server endpoint map behind `Remote.server`.
---
--- For each entry, finds or creates the RemoteEvent/RemoteFunction named by its key under `folder`
--- and makes a pipeline endpoint that connects `OnServerEvent`/`OnServerInvoke` on its first `on`.
--- Event endpoints also get `fireClient` and `fireAllClients`. Errors on an entry that is not a spec
--- before creating its remote, and when an existing child of that name has another class.
const function Server(defs: any, folder: any, options: Pipeline.ServerOptions?): any
    if type(defs) ~= "table" then
        error(`server definitions must be a table from Remote.define, but got {typeof(defs)}`, 3)
    end
    if typeof(folder) ~= "Instance" then
        error(`server folder must be an Instance, but got {typeof(folder)}`, 3)
    end
    const settings = Pipeline.resolveServerOptions(options, 4)

    const map = {}
    for name: any, spec: any in next, defs do
        -- 인스턴스를 만들기 전에 거부한다 (define 을 거치지 않은 맵이면 엉뚱한 이름의 인스턴스가 남는다)
        if type(name) ~= "string" or not Spec.isSpec(spec) then
            error(`server definition '{tostring(name)}' is not a Remote.Event or Remote.Function`, 3)
        end
        const remote = findOrCreate(folder, name, CLASS_NAMES[spec.kind])

        -- 첫 on 에서 연결한다 (pipeline.luau 의 Endpoint 머리말)
        const function bind(endpoint: any)
            if spec.kind == "Event" then
                remote.OnServerEvent:Connect(function(player, ...)
                    endpoint:run(player, ...)
                end)
            else
                remote.OnServerInvoke = function(player, ...)
                    return endpoint:run(player, ...)
                end
            end
        end

        const endpoint = Pipeline.Endpoint(name, spec, settings, bind)
        if spec.kind == "Event" then
            addFireMethods(endpoint, remote, spec.options and spec.options.codec)
        end
        map[name] = endpoint
    end
    return table.freeze(map)
end

return Server
