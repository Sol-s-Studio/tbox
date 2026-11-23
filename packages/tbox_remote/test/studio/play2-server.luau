-- Play 2차, Server: size 단계(깊이 4)와, on 을 걸기 전에 온 이벤트가 첫 on 에 전달되는지 본다
local ok, err = pcall(function()
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local HttpService = game:GetService("HttpService")
    local root = loadTree()
    _G.tboxTree = root
    local Type = require(root.tbox_remote.roblox_packages.tbox)
    local Remote = require(root.tbox_remote.src)
    local defs = Remote.define({
        Deep = Remote.Event(Type.Pack((Type.Any())), { limits = { maxDepth = 3 } }),
        Late = Remote.Event(Type.Pack((Type.Number()))),
        LateFn = Remote.Function(Type.Pack((Type.Number())), Type.Number()),
    })
    local folder = Instance.new("Folder")
    folder.Name = "tbox_test_remotes"
    folder.Parent = ReplicatedStorage
    _G.tboxFolder = folder
    local probe = { handled = {}, rejected = {} }
    _G.tboxProbe = probe
    local remotes = Remote.server(defs, folder, {
        onReject = function(player, name, fail, stage)
            table.insert(
                probe.rejected,
                { name = name, stage = stage, message = fail():message(), path = fail():path() }
            )
        end,
    })
    _G.tboxRemotes = remotes
    remotes.Deep:on(function(player, value)
        table.insert(probe.handled, { name = "Deep", value = HttpService:JSONEncode(value) })
    end)
    -- Late 와 LateFn 은 일부러 on 을 걸지 않는다 (클라이언트가 먼저 보낸 뒤 3차 호출에서 연결)
    return true
end)
return if ok then "SERVER2 OK" else "SERVER2 FAIL " .. tostring(err)
