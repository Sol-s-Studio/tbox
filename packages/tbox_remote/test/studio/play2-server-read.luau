-- Play 2차, Server 두 번째 호출: Late/LateFn 에 on 을 걸고 쌓여 있던 이벤트가 오는지 본 뒤 흔적을 지운다. 번들 없이 보낸다
local HttpService = game:GetService("HttpService")
local probe = _G.tboxProbe
local remotes = _G.tboxRemotes
local lateBefore = #probe.handled
remotes.Late:on(function(player, n)
    table.insert(probe.handled, { name = "Late", n = n })
end)
remotes.LateFn:on(function(player, n)
    return n * 2
end)
task.wait(1)
probe.lateDeliveredAfterConnect = #probe.handled - lateBefore
local text = HttpService:JSONEncode(probe)
_G.tboxFolder:Destroy()
_G.tboxTree:Destroy()
_G.tboxProbe = nil
_G.tboxFolder = nil
_G.tboxTree = nil
_G.tboxRemotes = nil
local left = game:GetService("ReplicatedStorage"):FindFirstChild("tbox_test_remotes")
return "PROBE " .. text .. "\nLEFTOVER " .. tostring(left)
