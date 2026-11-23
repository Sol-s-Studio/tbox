-- Play 2차, Client: 깊이 4 값, 연결 전 Late 두 번, 연결 전 LateFn invoke 는 기다리므로 별도 스레드로
local result = {}
local ok, err = pcall(function()
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local root = loadTree()
    local Remote = require(root.tbox_remote.src)
    local folder = ReplicatedStorage:WaitForChild("tbox_test_remotes", 10)
    local remotes = Remote.client({ "Deep", "Late", "LateFn" }, folder)
    remotes.Deep:fire({ a = { b = { c = { d = 1 } } } }) -- 테이블 깊이 4 > 3 -> size
    remotes.Deep:fire({ a = { b = { c = 1 } } }) -- 깊이 3 -> ok
    remotes.Late:fire(1)
    remotes.Late:fire(2)
    _G.tboxLateFn = { state = "waiting" }
    task.spawn(function()
        local started = os.clock()
        local value = remotes.LateFn:invoke(5)
        _G.tboxLateFn = { state = "done", value = value, seconds = os.clock() - started }
    end)
    task.wait(0.5)
    result.lateFn = _G.tboxLateFn.state
    root:Destroy()
end)
return if ok
    then "CLIENT2 OK " .. game:GetService("HttpService"):JSONEncode(result)
    else "CLIENT2 FAIL " .. tostring(err)
