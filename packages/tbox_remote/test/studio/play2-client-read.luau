-- Play 2차, Client 두 번째 호출: 연결 뒤 LateFn invoke 가 풀렸는지 읽고 전역을 지운다. 번들 없이 보낸다
local HttpService = game:GetService("HttpService")
local text = HttpService:JSONEncode(_G.tboxLateFn or { state = "missing" })
_G.tboxLateFn = nil
return "LATEFN " .. text
