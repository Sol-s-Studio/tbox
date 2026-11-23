--!strict

const Kind = require("../kind")
const Types = require("../types")
const Util = require("../util")

export type TString =
    { maxBytes: number?, minBytes: number?, validUtf8Only: boolean? }
    & Kind.Schema<string>
    & Types.NamedType<"String">
export type TStringOptions = Types.Merge<
    { maxBytes: number?, minBytes: number?, validUtf8Only: boolean? },
    Kind.SchemaOptions
>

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
    if schema.validUtf8Only then
        const utf8Len = utf8.len(value)
        if utf8Len == nil then
            return function()
                return Kind.ConstraintFailure("invalid UTF-8 string")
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
}, { "maxBytes", "minBytes", "validUtf8Only" })

--- Creates a schema for a string.
---
--- `minBytes` and `maxBytes` bound the length in bytes (`#value`), not in characters. Any byte,
--- including NUL, is accepted unless `validUtf8Only` requires valid UTF-8.
--- Errors at construction when a bound is not a non-negative integer or `minBytes > maxBytes`.
const function String(options: TStringOptions?): TString
    options = options or ({} :: TStringOptions)
    Util.checkCount("minBytes", options.minBytes)
    Util.checkCount("maxBytes", options.maxBytes)
    Util.checkOrder("minBytes", options.minBytes, "maxBytes", options.maxBytes)
    return Kind.New<<TString>>(StringKind, options, {
        maxBytes = options.maxBytes,
        minBytes = options.minBytes,
        validUtf8Only = options.validUtf8Only,
    })
end

return table.freeze({ factory = String, kind = StringKind })
