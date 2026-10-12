--!strict

const Kind = require("../kind")
const Types = require("../types")
const Util = require("../util")

export type TString =
    { maxLength: number?, minLength: number?, validUtf8Only: boolean? }
    & Kind.Schema<string>
    & Types.NamedType<"String">
export type TStringOptions = Types.Merge<
    { maxLength: number?, minLength: number?, validUtf8Only: boolean? },
    Kind.SchemaOptions
>

const function luauBuilder(schema: TString): string
    return "string"
end

const function formatter(schema: TString): string
    return "TString"
end

const function runtimeTypeChecker(schema: TString, value: any): (() -> string)?
    const ty = typeof(value)
    if ty ~= "string" then
        return function()
            return `string expected, but got {ty}`
        end
    end
    return nil
end

const function runtimeConstraintChecker(schema: TString, value: string): (() -> string)?
    const len = #value
    -- 길이는 바이트 단위(#)다. Roblox 의 문자열 제한(DataStore, 원격 등)도 바이트 기준이라 그대로 두고, 메시지에
    -- "characters" 라고 쓰던 것을 바로잡는다 — 한글 한 글자는 3바이트라 글자 수와 다르다 (리뷰 A1-07)
    if schema.maxLength and len > schema.maxLength then
        return function()
            return `string too long. maximum allowed length is {schema.maxLength} bytes`
        end
    end
    if schema.minLength and len < schema.minLength then
        return function()
            return `string too short. minimum allowed length is {schema.minLength} bytes`
        end
    end
    if schema.validUtf8Only then
        const utf8Len = utf8.len(value)
        if utf8Len == nil then
            return function()
                return `invalid UTF-8 string`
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
}, { "maxLength", "minLength", "validUtf8Only" })

const function String(options: TStringOptions?): TString
    options = options or ({} :: TStringOptions)
    Util.checkCount("minLength", options.minLength)
    Util.checkCount("maxLength", options.maxLength)
    Util.checkOrder("minLength", options.minLength, "maxLength", options.maxLength)
    return Kind.New<<TString>>(StringKind, options, {
        maxLength = options.maxLength,
        minLength = options.minLength,
        validUtf8Only = options.validUtf8Only,
    })
end

return table.freeze({ factory = String, kind = StringKind })
