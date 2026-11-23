--!strict

-- 크기 사전 검사 (src/limits.luau, Remote.measure). 메시지와 경로를 고정한다.

const Helper = require("./helper")
const Remote = require("../src")
const Tbox = require("../roblox_packages/tbox")

-- 기본값은 설계 문서 1절의 표와 같고 얼려 있다
Helper.expectEqual(Remote.Limits.maxDepth, 16)
Helper.expectEqual(Remote.Limits.maxNodes, 1024)
Helper.expectEqual(Remote.Limits.maxEntries, 8192)
Helper.expectEqual(Remote.Limits.maxStringBytes, 65536)
Helper.expectEqual(Remote.Limits.maxTotalBytes, 262144)
Helper.expectTrue(table.isfrozen(Remote.Limits), "Remote.Limits must be frozen")

-- 작은 값과 원시값은 통과한다
Helper.expectOk(Remote.measure(nil))
Helper.expectOk(Remote.measure(1))
Helper.expectOk(Remote.measure("hello"))
Helper.expectOk(Remote.measure({ a = { 1, 2, 3 }, b = "x" }))

-- 깊이: 최상위 테이블이 1. 넘은 자리까지의 경로를 남긴다
do
    const fail = Remote.measure({ a = { b = {} } }, { maxDepth = 2 })
    Helper.expectFail(
        fail,
        'payload value at key "a" exceeded the size limit.\n'
            .. '  payload value at key "b" exceeded the size limit.\n'
            .. "    payload too deep. maximum allowed depth is 2"
    )
    Helper.expectPath(fail, { "a", "b" })
    Helper.expectOk(Remote.measure({ a = {} }, { maxDepth = 2 }))
end

-- 순환은 깊이 상한이 막는다
do
    const cyclic: any = {}
    cyclic.self = cyclic
    const fail = Remote.measure(cyclic)
    Helper.expectTrue(fail ~= nil, "a cyclic table must be rejected")
    Helper.expectEqual((fail :: any)():leaf():message(), "payload too deep. maximum allowed depth is 16")
    Helper.expectEqual(#(fail :: any)():path(), 16)
end

-- 실패는 tbox 의 실패 객체다 (스키마 실패와 같은 코드로 다룬다)
do
    const fail = Remote.measure({ {} }, { maxDepth = 1 })
    Helper.expectTrue(fail ~= nil and Tbox.isFailure((fail :: any)()), "measure must return a tbox LazyFailure")
    Helper.expectEqual((fail :: any)().phase, "type")
end

-- 테이블 개수: 세 번째 테이블에서 멈춘다
do
    const fail = Remote.measure({ {}, {} }, { maxNodes = 2 })
    Helper.expectFail(
        fail,
        "payload value at key 2 exceeded the size limit.\n"
            .. "  payload has too many tables. maximum allowed count is 2"
    )
    Helper.expectPath(fail, { 2 })
end

-- 항목 수: 모든 테이블의 합. 넘은 항목의 키가 경로에 들어간다
do
    Helper.expectOk(Remote.measure({ 1, 2, 3 }, { maxEntries = 3 }))
    const fail = Remote.measure({ 1, 2, 3, 4 }, { maxEntries = 3 })
    Helper.expectFail(fail, "payload has too many entries. maximum allowed count is 3")
    Helper.expectPath(fail, { 4 })
    -- 안쪽 테이블의 항목도 합에 들어간다 (바깥 2 + 안쪽 2)
    Helper.expectTrue(Remote.measure({ { 1, 2 } }, { maxEntries = 2 }) ~= nil, "nested entries must count")
end

-- 문자열 하나의 바이트
do
    Helper.expectOk(Remote.measure("abcd", { maxStringBytes = 4 }))
    Helper.expectFail(
        Remote.measure("abcde", { maxStringBytes = 4 }),
        "string too long. maximum allowed size is 4 bytes"
    )
end

-- 문자열과 buffer 의 바이트 합
do
    const fail = Remote.measure({ "abc", "def" }, { maxTotalBytes = 5 })
    Helper.expectFail(
        fail,
        "payload value at key 2 exceeded the size limit.\n"
            .. "  payload too large. maximum allowed total size is 5 bytes"
    )
    Helper.expectPath(fail, { 2 })
    Helper.expectFail(
        Remote.measure(buffer.create(10), { maxTotalBytes = 8 }),
        "payload too large. maximum allowed total size is 8 bytes"
    )
    -- buffer 는 문자열 하나의 상한을 받지 않는다 (합에만 든다)
    Helper.expectOk(Remote.measure(buffer.create(10), { maxStringBytes = 4 }))
end

-- 키도 잰다. 키의 실패는 target 이 "key" 이고, 식별자 모양이 아닌 키는 메시지에 길이만 보인다
do
    const longKey = string.rep("k", 10)
    const fail = Remote.measure({ [longKey] = 1 }, { maxStringBytes = 4 })
    Helper.expectFail(
        fail,
        'payload key "kkkkkkkkkk" exceeded the size limit.\n' .. "  string too long. maximum allowed size is 4 bytes"
    )
    Helper.expectEqual((fail :: any)().target, "key")
    Helper.expectPath(fail, { longKey })

    const oddKey = "line\nbreak"
    const oddFail = Remote.measure({ [oddKey] = { {} } }, { maxDepth = 2 })
    Helper.expectFail(
        oddFail,
        "payload value at key <string of 10 bytes> exceeded the size limit.\n"
            .. "  payload value at key 1 exceeded the size limit.\n"
            .. "    payload too deep. maximum allowed depth is 2"
    )
    Helper.expectPath(oddFail, { oddKey, 1 })
end

-- 메타테이블은 따르지 않는다 (__iter 가 불리면 에러가 난다)
do
    const proxy = setmetatable({ 1 }, {
        __iter = function(): any
            error("__iter must not be called")
        end,
        __index = function(): any
            error("__index must not be called")
        end,
    })
    Helper.expectOk(Remote.measure(proxy))
end

-- 실패 함수를 늦게 불러도 검사 시점의 경로가 남는다 (바뀔 수 있는 값은 미리 뽑아 둔다)
do
    const value: any = { a = { {} } }
    const fail = Remote.measure(value, { maxDepth = 2 })
    value.a = nil
    Helper.expectPath(fail, { "a", 1 })
end

-- 한도 옵션 검증
Helper.expectError(function()
    Remote.measure(1, { maxItems = 3 } :: any)
end, "unknown limit 'maxItems'")
Helper.expectError(function()
    Remote.measure(1, { maxDepth = 0 })
end, "limit 'maxDepth' must be a number of at least 1, but got 0")
Helper.expectError(function()
    Remote.measure(1, 5 :: any)
end, "limits must be a table, but got number")
-- math.huge 는 그 한도를 끈다
Helper.expectOk(Remote.measure(string.rep("x", 70000), { maxStringBytes = math.huge }))

return true
