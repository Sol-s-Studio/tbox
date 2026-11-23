-- Play 1차, Client DataModel: 클라이언트 맵을 만들고 모든 거부 단계와 성공 경로를 한 번씩 보낸 뒤 invoke 결과를 돌려준다
local logs = {}
local connection = game:GetService("LogService").MessageOut:Connect(function(message, messageType)
    table.insert(logs, `[{messageType.Name}] {message}`)
end)
local result = {}
local ok, err = pcall(function()
    local HttpService = game:GetService("HttpService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local root = loadTree()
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
    local folder = ReplicatedStorage:WaitForChild("tbox_test_remotes", 10)
    result.folderFound = folder ~= nil
    local remotes = Remote.client({ "Ping", "Opt", "Price", "BadReturn", "Coded", "CodedFn", "Deep" }, folder, {
        codecs = { Coded = jsonCodec, CodedFn = jsonCodec },
        returnsCodecs = { CodedFn = jsonCodec },
    })
    local pongs = {}
    remotes.Ping:on(function(text, amount)
        table.insert(pongs, { text = text, amount = amount })
    end)

    -- Event cases
    remotes.Ping:fire("hello", 5) -- ok
    remotes.Ping:fire("hello", "five") -- schema (position 2)
    remotes.Ping:fire("hello", 5, "extra") -- arguments
    remotes.Ping:fire("blockme", 5) -- pre
    remotes.Ping:fire("this string is longer than 16 bytes", 5) -- schema (position 1)
    remotes.Opt:fire("only") -- ok, trailing nil omitted
    remotes.Opt:fire("with", 3) -- ok
    remotes.Opt:fire() -- arguments (required first)
    remotes.Coded:fire("c", 7) -- ok through codec
    remotes.Coded:fire(string.rep("x", 80), 7) -- wire (maxWireBytes 64)
    remotes.Deep:fire({ a = { b = { c = 1 } } }) -- size (depth 4 > 3)
    remotes.Deep:fire({ a = { b = 1 } }) -- ok (depth 3)

    -- Function cases
    result.price = remotes.Price:invoke("sword")
    result.priceBad = remotes.Price:invoke(42)
    result.badReturn = remotes.BadReturn:invoke("x")
    result.codedFn = remotes.CodedFn:invoke("hi")
    result.codedFnBad = remotes.CodedFn:invoke(1)

    task.wait(1)
    result.pongs = pongs
    root:Destroy()
end)
task.wait()
connection:Disconnect()
return (
    if ok then "CLIENT OK " .. game:GetService("HttpService"):JSONEncode(result) else "CLIENT FAIL " .. tostring(err)
)
    .. "\n"
    .. table.concat(logs, "\n")
