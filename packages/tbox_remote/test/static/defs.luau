--!strict

-- static.luau 가 쓰는 명세 모듈. 서버와 클라이언트가 같은 명세 타입을 보는지 확인하려고 따로 둔다
const Remote = require("../../src")
const Type = require("../../roblox_packages/tbox")

return Remote.define({
    -- 옵션 테이블 리터럴이 명세의 정적 타입을 흐리지 않는지도 함께 본다
    SendMoney = Remote.Event(Type.Pack(Type.String({ maxBytes = 32 }), (Type.Number({ min = 1 }))), {
        limits = { maxDepth = 4 },
        id = "economy.sendMoney",
    }),
    Price = Remote.Function(Type.Pack((Type.String())), Type.Number(), { checkReturns = true }),
    Ping = Remote.Event(Type.Pack()),
})
