--!strict

const Kind = require("./kind")

const module = {}

const escapes = {
    ["\\"] = "\\\\",
    ['"'] = '\\"',
    ["\n"] = "\\n",
    ["\t"] = "\\t",
    ["\f"] = "\\f",
    ["\b"] = "\\b",
    ["\r"] = "\\r",
    ["\a"] = "\\a",
    ["\v"] = "\\v",
}

const reserved = {
    ["and"] = true,
    ["break"] = true,
    ["do"] = true,
    ["else"] = true,
    ["elseif"] = true,
    ["end"] = true,
    ["false"] = true,
    ["for"] = true,
    ["function"] = true,
    ["if"] = true,
    ["in"] = true,
    ["local"] = true,
    ["nil"] = true,
    ["not"] = true,
    ["or"] = true,
    ["repeat"] = true,
    ["return"] = true,
    ["then"] = true,
    ["true"] = true,
    ["until"] = true,
    ["while"] = true,
}

--- Returns true when `ident` is a bare Luau identifier and not a reserved word.
function module.isValidIdent(ident: string): boolean
    if string.match(ident, "^[%a_][%w_]*$") and not reserved[ident] then
        return true
    end
    return false
end

-- 제어문자를 그대로 두면 NUL 처럼 리터럴 자체가 깨지거나 사람이 읽을 수 없는 출력이 되므로 전부 이스케이프한다.
-- 0x80 이상 바이트는 그대로 두어도 리터럴로 안전하고, UTF-8 문자열을 읽기 좋게 유지하기 위해 건드리지 않는다.
--- Escapes `value` so that the result in double quotes is a Luau string literal.
---
--- Backslash, double quote and every control character are escaped; bytes 0x80 and above are kept.
function module.escapeLuauString(value: string): string
    return (
        string.gsub(value, '[%c\\"]', function(char: string): string
            -- 이름 있는 이스케이프가 없는 제어문자는 \ddd 로 바꾼다. 항상 세 자리로 채워야
            -- 뒤에 숫자가 이어져도("\0" .. "1" -> "\01") 다른 문자로 읽히지 않는다.
            return escapes[char] or string.format("\\%03d", string.byte(char))
        end)
    )
end

-- Roblox 는 NumberRange, 시퀀스 키포인트, UDim.Scale 같은 필드를 float32 로 저장해서
-- NumberRange.new(0, 0.1).Max 가 0.10000000149011612 가 된다 (Studio 에서 확인, RobloxApi.md 4절).
-- 사용자가 옵션으로 준 경계도 같은 표현으로 맞춰 비교해야 "0.1 까지 허용" 하는 스키마가 0.1 로 만든 값을 거부하지 않는다.
const float32Buffer = buffer.create(4)
--- Returns `value` rounded to float32, the way Roblox stores float32 fields.
function module.toFloat32(value: number): number
    buffer.writef32(float32Buffer, 0, value)
    return buffer.readf32(float32Buffer, 0)
end

-- 에러 메시지에 테이블 키를 보여주는 형식. 문자열은 이스케이프한 리터럴로(개행 등이 메시지 줄을 깨지 않도록),
-- 그 밖에는 값과 타입을 함께 쓴다. 키 자체가 틀린 경우에도 어떤 키인지 알 수 있어야 한다.
-- Ref: docs/code-review-2026-10-05.md A5-02
--- Formats a table key for a message: a quoted escaped string, or `value (type)`.
function module.describeKey(key: any): string
    if typeof(key) == "string" then
        return `"{module.escapeLuauString(key)}"`
    end
    return `{tostring(key)} ({typeof(key)})`
end

-- 실패 메시지의 키 표시 중 검사 시점에 고정해야 하는 것만 미리 만든다. 테이블과 userdata 는 tostring 이 나중에 바뀔 수 있어
-- (Instance 의 Name, __tostring) 지금 만들고, 문자열, 숫자, 불리언은 바뀌지 않으므로 nil 을 돌려주어 메시지를 만들 때
-- describeKey 로 만든다. Union 이 Map 이나 Array 분기를 키 때문에 거부하는 정상 흐름에서 이스케이프 비용을 내지 않기 위해서다
-- Ref: docs/code-review-2026-10-05.md agy 5차
--- Returns `describeKey(key)` for keys whose `tostring` can change, otherwise nil.
---
--- Call it at check time; for a nil result, call `describeKey` later when the message is built.
function module.describeKeyNow(key: any): string?
    const ty = type(key)
    if ty == "string" or ty == "number" or ty == "boolean" then
        return nil
    end
    return module.describeKey(key)
end

-- 스키마가 아닌 값(숫자, Type.Pack 같은 인자 묶음 등)은 만들 때는 통과했다가 검사할 때
-- "type schema 'nil' does not exist" 나 "attempt to index number" 같은 내부 에러로 터진다.
-- error level 3 은 팩토리를 부른 사용자 코드를 가리킨다.
-- Ref: docs/code-review-2026-10-05.md agy adversary B-2, agy regress3 API-02
--- Errors at the factory's caller when `value` is not a schema.
function module.checkSchema(name: string, value: any)
    if not Kind.isSchema(value) then
        error(`{name} is not a schema`, 3)
    end
end

-- 팩토리 옵션 검증. 모순되거나 표현할 수 없는 옵션은 검사 시점이 아니라 만드는 시점에 거부한다 - 그렇지 않으면
-- 모든 값을 거부하거나 아무것도 막지 못하는 스키마가 조용히 만들어진다. error level 3 은 이 함수를
-- 부른 팩토리가 아니라, 그 팩토리를 부른 사용자 코드를 가리킨다.
-- Ref: docs/code-review-2026-10-05.md A1-05
--- Errors at the factory's caller unless `value` is nil or a non-negative integer.
function module.checkCount(name: string, value: number?)
    if value ~= nil and not (value >= 0 and value % 1 == 0) then
        error(`{name} must be a non-negative integer, but got {value}`, 3)
    end
end

-- 음수 상한은 어떤 값도 통과시키지 못하는 스키마가 되고, 음수 하한은 아무것도 막지 못하므로 만드는 시점에 거부한다.
-- NaN 도 같은 이유로 함께 거부된다.
--- Errors at the factory's caller when the bound `value` is negative or NaN.
function module.checkNonNegative(name: string, value: number?)
    if value ~= nil and not (value >= 0) then
        error(`{name} must be non-negative, but got {value}`, 3)
    end
end

--- Errors at the factory's caller when a bound is NaN or `min > max`.
function module.checkOrder(minName: string, min: number?, maxName: string, max: number?)
    -- NaN 경계는 어떤 비교도 거짓이라 그 경계를 아무 의미 없게 만든다 (max = nan 이면 모든 값이 통과)
    if min ~= nil and min ~= min then
        error(`{minName} must not be nan`, 3)
    elseif max ~= nil and max ~= max then
        error(`{maxName} must not be nan`, 3)
    end
    if min ~= nil and max ~= nil and min > max then
        error(`{minName} must not be greater than {maxName}, but got {minName} = {min} and {maxName} = {max}`, 3)
    end
end

-- 실패 메시지를 렌더링하는 kind.luau 에 정의가 있다 (이 모듈이 kind 를 require 하므로 그쪽에 둠)
module.indent = Kind.indent

return module
