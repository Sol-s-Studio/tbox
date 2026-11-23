-- Play 1차, Server DataModel: 모듈 트리를 만들고 명세를 정의해 서버 엔드포인트를 띄운다. 결과는 _G.tboxProbe 에 쌓는다
local logs = {}
local connection = game:GetService("LogService").MessageOut:Connect(function(message, messageType)
    table.insert(logs, `[{messageType.Name}] {message}`)
end)
local ok, err = pcall(function()
    local HttpService = game:GetService("HttpService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local root = loadTree()
    _G.tboxTree = root
    local Type = require(root.tbox_remote.roblox_packages.tbox)
    local Remote = require(root.tbox_remote.src)

    local jsonCodec = {
        maxWireBytes = 64,
        decode = function(wire)
            local t = HttpService:JSONDecode(wire)
            return table.unpack(t, 1, t.n)
        end,
        encode = function(...)
            return HttpService:JSONEncode(table.pack(...))
        end,
    }

    local defs = Remote.define({
        Ping = Remote.Event(Type.Pack(Type.String({ maxBytes = 16 }), (Type.Number({ min = 1, max = 99 })))),
        Opt = Remote.Event(Type.Pack(Type.String(), (Type.Optional(Type.Number())))),
        Price = Remote.Function(Type.Pack((Type.String())), Type.Number()),
        BadReturn = Remote.Function(Type.Pack((Type.String())), Type.Number(), { checkReturns = true }),
        Coded = Remote.Event(Type.Pack(Type.String(), (Type.Number())), { codec = jsonCodec }),
        CodedFn = Remote.Function(
            Type.Pack((Type.String())),
            Type.String(),
            { codec = jsonCodec, returnsCodec = jsonCodec }
        ),
        Deep = Remote.Event(Type.Pack((Type.Any())), { limits = { maxDepth = 3 } }),
    })

    local folder = Instance.new("Folder")
    folder.Name = "tbox_test_remotes"
    folder.Parent = ReplicatedStorage
    _G.tboxFolder = folder

    local probe = { handled = {}, rejected = {}, pre = {} }
    _G.tboxProbe = probe

    local remotes = Remote.server(defs, folder, {
        onReject = function(player, name, fail, stage)
            table.insert(
                probe.rejected,
                { name = name, stage = stage, player = player.Name, message = fail():message(), path = fail():path() }
            )
        end,
    })
    remotes.Ping:on(function(player, text, amount)
        table.insert(probe.handled, { name = "Ping", player = player.Name, text = text, amount = amount })
        remotes.Ping:fireClient(player, "pong:" .. text, amount + 1)
    end)
    remotes.Ping:pre(function(player, args)
        table.insert(probe.pre, { n = args.n, first = args[1] })
        if args[1] == "blockme" then
            return function()
                return Type.TypeFailure("blocked by pre hook")
            end
        end
        return nil
    end)
    remotes.Opt:on(function(player, text, maybe)
        table.insert(probe.handled, { name = "Opt", text = text, maybe = maybe, maybeType = typeof(maybe) })
    end)
    remotes.Price:on(function(player, item)
        table.insert(probe.handled, { name = "Price", item = item })
        return #item * 10
    end)
    remotes.BadReturn:on(function(player, item)
        return "not a number"
    end)
    remotes.Coded:on(function(player, text, amount)
        table.insert(probe.handled, { name = "Coded", text = text, amount = amount })
    end)
    remotes.CodedFn:on(function(player, text)
        return "echo:" .. text
    end)
    remotes.Deep:on(function(player, value)
        table.insert(probe.handled, { name = "Deep", value = HttpService:JSONEncode(value) })
    end)
    local children = {}
    for _, child in folder:GetChildren() do
        table.insert(children, child.ClassName .. ":" .. child.Name)
    end
    table.sort(children)
    return children
end)
task.wait()
connection:Disconnect()
return (
    if ok
        then "SERVER SETUP OK " .. game:GetService("HttpService"):JSONEncode(err)
        else "SERVER SETUP FAIL " .. tostring(err)
)
    .. "\n"
    .. table.concat(logs, "\n")
