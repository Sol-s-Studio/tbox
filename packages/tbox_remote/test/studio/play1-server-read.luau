-- Play 1차, Server DataModel 두 번째 호출: probe 를 읽고 모든 흔적(폴더, 트리, _G)을 지운다. 번들 없이 그대로 보낸다
local HttpService = game:GetService("HttpService")
local probe = _G.tboxProbe
local text = if probe then HttpService:JSONEncode(probe) else "NO PROBE"
if _G.tboxFolder then
    _G.tboxFolder:Destroy()
end
if _G.tboxTree then
    _G.tboxTree:Destroy()
end
_G.tboxProbe = nil
_G.tboxFolder = nil
_G.tboxTree = nil
local left = game:GetService("ReplicatedStorage"):FindFirstChild("tbox_test_remotes")
return "PROBE " .. text .. "\nLEFTOVER " .. tostring(left)
