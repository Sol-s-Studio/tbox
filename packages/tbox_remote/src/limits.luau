--!strict

-- 크기 사전 검사 (docs/remote-design.md 1절). 스키마와 무관하게 값을 한 번 훑으며 예산을 소모하고, 넘는 순간 멈춘다.
-- 그래서 비용은 min(입력 크기, 예산) 이고, 이것을 통과한 값만 schema:check 에 넣으면 스키마 검사의 비용도 예산 안에 든다.
-- maxItems 같은 스키마 제약은 타입 검사가 먼저 모든 항목을 보므로 이 역할을 할 수 없다.
-- Ref: docs/code-review-2026-10-05.md 결정 9

const Tbox = require("../roblox_packages/tbox")

export type Limits = {
    maxDepth: number?,
    maxNodes: number?,
    maxEntries: number?,
    maxStringBytes: number?,
    maxTotalBytes: number?,
}

-- 모든 한도가 채워진 것. 파이프라인은 엔드포인트를 만들 때 한 번 풀어 둔다
export type ResolvedLimits = {
    read maxDepth: number,
    read maxNodes: number,
    read maxEntries: number,
    read maxStringBytes: number,
    read maxTotalBytes: number,
}

const DEFAULT_LIMITS: ResolvedLimits = table.freeze({
    -- 테이블 중첩 깊이 (최상위 값이 1). 순환도 이것이 막는다
    maxDepth = 16,
    -- 테이블 개수
    maxNodes = 1024,
    -- 모든 테이블의 항목 수 합
    maxEntries = 8192,
    -- 문자열 하나의 바이트 수
    maxStringBytes = 65536,
    -- 문자열과 buffer 바이트 수 합
    maxTotalBytes = 262144,
})

-- 모르는 키를 거부하는 것은 오타가 조용히 기본값으로 돌아가면 그 한도가 없는 것과 같기 때문이다.
-- level 을 인자로 받는 것은 부르는 공개 함수마다 사용자 코드까지의 깊이가 다르기 때문이다
--- Overlays `overrides` on `base` and returns a frozen, complete limits table.
---
--- Returns `base` itself when `overrides` is nil. Raises an error at call stack `level` when
--- `overrides` is not a table, has an unknown key, or has a value that is not a number of at least 1
--- (`math.huge` turns a limit off).
const function resolve(base: ResolvedLimits, overrides: Limits?, level: number): ResolvedLimits
    if overrides == nil then
        return base
    end
    if type(overrides) ~= "table" then
        error(`limits must be a table, but got {typeof(overrides)}`, level)
    end

    const result = table.clone(base) :: any
    for key, value in next, overrides :: any do
        if type(key) ~= "string" or (DEFAULT_LIMITS :: any)[key] == nil then
            error(`unknown limit '{tostring(key)}'`, level)
        end
        -- math.huge 는 그 한도를 끄는 값으로 허용한다. 0 이하나 NaN 은 모든 값을 거부하므로 실수로 본다
        if type(value) ~= "number" or not (value >= 1) then
            error(`limit '{key}' must be a number of at least 1, but got {tostring(value)}`, level)
        end
        result[key] = value
    end

    return table.freeze(result)
end

-- 순회 중의 예산. measure 는 사용자 코드를 부르지 않고(next 는 메타메서드를 따르지 않음) 양보하지 않으므로 재진입이 없다.
-- 그래서 호출마다 상태 테이블을 만들지 않고 모듈 지역에 둔다
local limits: ResolvedLimits = DEFAULT_LIMITS
local nodes = 0
local entries = 0
local totalBytes = 0

-- 경로에 넣을 키. 문자열과 숫자가 아닌 키는 tostring 한다 (tbox 의 Map 과 같은 규칙). 테이블이나 Instance 의 tostring 은
-- 나중에 바뀔 수 있으므로 실패를 만드는 함수 밖, 검사 시점에 부른다
const function pathKey(key: any): string | number
    const ty = type(key)
    if ty == "string" or ty == "number" then
        return key
    end
    return tostring(key)
end

-- 메시지에 보일 키. 키는 클라이언트가 고른 문자열이라 줄바꿈이나 64KB 짜리 키가 로그에 그대로 찍히지 않도록, 짧은
-- 식별자 모양만 그대로 보이고 나머지는 길이만 적는다 (경로의 키는 원래 값 그대로다)
const function showKey(at: string | number): string
    if type(at) == "number" then
        return tostring(at)
    end
    if #at <= 64 and string.match(at, "^[%w_]+$") then
        return `"{at}"`
    end
    return `<string of {#at} bytes>`
end

const function walk(value: any, depth: number): Tbox.LazyFailure?
    const ty = type(value)

    -- 문자열과 buffer 는 바이트를 센다
    if ty == "string" or ty == "buffer" then
        const size = if ty == "string" then #value else buffer.len(value)
        if ty == "string" and size > limits.maxStringBytes then
            const maximum = limits.maxStringBytes
            return function()
                return Tbox.TypeFailure(`string too long. maximum allowed size is {maximum} bytes`)
            end
        end
        totalBytes += size
        if totalBytes > limits.maxTotalBytes then
            const maximum = limits.maxTotalBytes
            return function()
                return Tbox.TypeFailure(`payload too large. maximum allowed total size is {maximum} bytes`)
            end
        end
        return nil
    end

    -- 숫자, 불리언, Roblox 데이터타입 등은 크기 1 로 본다 (담은 테이블의 항목 수로 이미 셌다)
    if ty ~= "table" then
        return nil
    end

    -- 테이블 하나
    if depth > limits.maxDepth then
        const maximum = limits.maxDepth
        return function()
            return Tbox.TypeFailure(`payload too deep. maximum allowed depth is {maximum}`)
        end
    end
    nodes += 1
    if nodes > limits.maxNodes then
        const maximum = limits.maxNodes
        return function()
            return Tbox.TypeFailure(`payload has too many tables. maximum allowed count is {maximum}`)
        end
    end

    -- 항목마다 키와 값
    -- 메타테이블(__iter/__index)은 무시하고 실제 필드만 본다 (tbox 와 같은 정책)
    for key: any, inner: any in next, value do
        entries += 1
        if entries > limits.maxEntries then
            const maximum = limits.maxEntries
            const at = pathKey(key)
            return function()
                return Tbox.TypeFailure(`payload has too many entries. maximum allowed count is {maximum}`, at)
            end
        end

        -- 키도 값이라 문자열 키의 바이트와 테이블 키의 내용도 예산에서 뺀다
        const keyFailure = walk(key, depth + 1)
        if keyFailure then
            const failed: Tbox.LazyFailure = keyFailure
            const at = pathKey(key)
            return function()
                return Tbox.WrapFailure(at, failed(), `payload key {showKey(at)} exceeded the size limit.`, "key")
            end
        end

        const valueFailure = walk(inner, depth + 1)
        if valueFailure then
            const failed: Tbox.LazyFailure = valueFailure
            const at = pathKey(key)
            return function()
                return Tbox.WrapFailure(
                    at,
                    failed(),
                    `payload value at key {showKey(at)} exceeded the size limit.`,
                    "value"
                )
            end
        end
    end
    return nil
end

-- 원격 인자는 자리마다 따로 재면 인자 수만큼 예산이 늘어나므로 요청 전체가 예산을 나눈다
--- Measures several values against one shared size budget.
---
--- Walks `values[1]` to `values[count]` in order and stops at the first exceeded budget. Returns
--- `(nil, nil)` when all fit, otherwise the `LazyFailure` and the 1-based index of the value that went
--- over (the pipeline wraps the failure with that index as the first path key).
const function measureMany(
    values: { [number]: any },
    count: number,
    resolved: ResolvedLimits
): (Tbox.LazyFailure?, number?)
    limits = resolved
    nodes = 0
    entries = 0
    totalBytes = 0
    for index = 1, count do
        const failure = walk(values[index], 1)
        if failure then
            return failure, index
        end
    end
    return nil, nil
end

--- Measures one value against a size budget; returns nil when it fits.
---
--- The walk stops at the first exceeded budget, so the cost is at most min(input size, budget). It
--- counts table depth, the number of tables, the entries of all tables (keys are walked too), the
--- bytes of each string, and the total bytes of strings and buffers. Metatables are ignored. On
--- failure it returns a `LazyFailure` whose path leads to the place that went over.
const function measure(value: unknown, resolved: ResolvedLimits): Tbox.LazyFailure?
    limits = resolved
    nodes = 0
    entries = 0
    totalBytes = 0
    return walk(value, 1)
end

return table.freeze({
    DEFAULT_LIMITS = DEFAULT_LIMITS,
    resolve = resolve,
    measure = measure,
    measureMany = measureMany,
})
