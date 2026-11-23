--!strict

const Kind = require("../kind")
const Types = require("../types")
const Util = require("../util")

export type TString = {
    maxBytes: number?,
    minBytes: number?,
    maxUtf8Chars: number?,
    minUtf8Chars: number?,
    pattern: string?,
    validUtf8Only: boolean?,
} & Kind.Schema<string> & Types.NamedType<"String">
export type TStringOptions = Types.Merge<{
    maxBytes: number?,
    minBytes: number?,
    maxUtf8Chars: number?,
    minUtf8Chars: number?,
    pattern: string?,
    validUtf8Only: boolean?,
}, Kind.SchemaOptions>

const function luauBuilder(schema: TString): string
    return "string"
end

const function formatter(schema: TString): string
    return "TString"
end

const function runtimeTypeChecker(schema: TString, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "string" then
        return function()
            return Kind.TypeFailure(`string expected, but got {ty}`)
        end
    end
    return nil
end

-- 검사 순서는 바이트 -> UTF-8/글자 수 -> 패턴이다. 바이트 길이가 가장 싸고, utf8.len 과 string.match 는 입력 길이에
-- 비례하므로 길이 제한이 그 상한을 정한다.
-- Utf8Chars 는 utf8.len 이 세는 "UTF-8 characters"(코드포인트) 수다. Utf8 을 이름에 둔 것은 인코딩을 드러내기 위해서고,
-- Codepoints 는 허용 코드포인트 범위처럼 읽혀 피했다. 조합형 자모나 ZWJ 이모지는 보이는 한 글자가 여러 코드포인트다.
-- 잘못된 UTF-8 은 셀 수 없으므로 validUtf8Only 와 같은 메시지로 거부한다.
-- 패턴 실패 메시지에 값을 넣지 않는다: 사용자 입력은 길고 임의의 바이트일 수 있다.
const function runtimeConstraintChecker(schema: TString, value: string): Kind.LazyFailure?
    const len = #value
    -- 길이는 바이트 단위(#)다. Roblox 의 문자열 제한(DataStore, 원격 등)도 바이트 기준이라 그대로 두고, 메시지에
    -- "characters" 가 아니라 "bytes" 라고 쓴다 - 한글 한 글자는 3바이트라 글자 수와 다르다
    -- Ref: docs/code-review-2026-10-05.md A1-07
    if schema.maxBytes and len > schema.maxBytes then
        return function()
            return Kind.ConstraintFailure(`string too long. maximum allowed length is {schema.maxBytes} bytes`)
        end
    end
    if schema.minBytes and len < schema.minBytes then
        return function()
            return Kind.ConstraintFailure(`string too short. minimum allowed length is {schema.minBytes} bytes`)
        end
    end

    -- UTF-8 and character count
    if schema.validUtf8Only or schema.maxUtf8Chars or schema.minUtf8Chars then
        const utf8Len = utf8.len(value)
        if utf8Len == nil then
            return function()
                return Kind.ConstraintFailure("invalid UTF-8 string")
            end
        end
        if schema.maxUtf8Chars and utf8Len > schema.maxUtf8Chars then
            return function()
                return Kind.ConstraintFailure(
                    `string too long. maximum allowed length is {schema.maxUtf8Chars} UTF-8 characters`
                )
            end
        end
        if schema.minUtf8Chars and utf8Len < schema.minUtf8Chars then
            return function()
                return Kind.ConstraintFailure(
                    `string too short. minimum allowed length is {schema.minUtf8Chars} UTF-8 characters`
                )
            end
        end
    end

    -- Pattern
    const pattern = schema.pattern
    if pattern then
        -- 팩토리의 빈 문자열 확인을 빠져나간 잘못된 패턴은 실제 값에서 터질 수 있다 (Instance 의 namePattern 과 같다)
        -- init 인자(1)는 기본값과 같지만, 생략하면 new solver 가 인자 개수 불일치로 본다
        const ok, matched = pcall(string.match, value, pattern, 1)
        if not ok then
            return function()
                return Kind.ConstraintFailure(`pattern is not a valid lua pattern: {matched}`)
            end
        end
        if not matched then
            return function()
                return Kind.ConstraintFailure(`string does not match pattern '{pattern}'`)
            end
        end
    end
    return nil
end

const StringKind = Kind.Kind("String", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "maxBytes", "minBytes", "maxUtf8Chars", "minUtf8Chars", "pattern", "validUtf8Only" })

-- pattern 은 앵커 없는 Lua 패턴이다. 잘못된 패턴은 검사 중에 예외로 터지므로 만드는 시점에 빈 문자열로 한 번 돌려 걸러낸다.
-- string.match 는 매칭이 실패하면 멈추므로 이 확인이 모든 오류를 잡지는 못하고("abc%" 는 'a' 에서 멈춘다), 남은 경우는
-- 제약 검사의 pcall 이 맡는다 (Instance 의 namePattern 과 같은 규칙)
--- Creates a schema for a string.
---
--- `minBytes` and `maxBytes` bound the length in bytes (`#value`); `minUtf8Chars` and `maxUtf8Chars`
--- bound it in UTF-8 code points (`utf8.len`, so a combining sequence or a ZWJ emoji counts as several) and
--- reject a string that is not valid UTF-8. Any byte, including NUL, is accepted unless
--- `validUtf8Only` or a character bound requires valid UTF-8. `pattern` is an unanchored Lua pattern
--- matched with `string.match` (add `^` and `$` to match the whole string); the failure message
--- names the pattern, not the value. Errors at construction when a bound is not a non-negative
--- integer, a min is greater than its max, or `pattern` is not a valid Lua pattern.
const function String(options: TStringOptions?): TString
    options = options or ({} :: TStringOptions)
    Util.checkCount("minBytes", options.minBytes)
    Util.checkCount("maxBytes", options.maxBytes)
    Util.checkOrder("minBytes", options.minBytes, "maxBytes", options.maxBytes)
    Util.checkCount("minUtf8Chars", options.minUtf8Chars)
    Util.checkCount("maxUtf8Chars", options.maxUtf8Chars)
    Util.checkOrder("minUtf8Chars", options.minUtf8Chars, "maxUtf8Chars", options.maxUtf8Chars)

    -- Reject a malformed pattern early
    const pattern = options.pattern
    if pattern ~= nil then
        if typeof(pattern) ~= "string" then
            error(`pattern must be a string, but got {typeof(pattern)}`, 2)
        end
        -- init 인자(1)는 기본값과 같지만, 생략하면 new solver 가 인자 개수 불일치로 본다
        const ok, err = pcall(string.match, "", pattern, 1)
        if not ok then
            error(`pattern is not a valid lua pattern: {err}`, 2)
        end
    end

    return Kind.New<<TString>>(StringKind, options, {
        maxBytes = options.maxBytes,
        minBytes = options.minBytes,
        maxUtf8Chars = options.maxUtf8Chars,
        minUtf8Chars = options.minUtf8Chars,
        pattern = options.pattern,
        validUtf8Only = options.validUtf8Only,
    })
end

return table.freeze({ factory = String, kind = StringKind })
