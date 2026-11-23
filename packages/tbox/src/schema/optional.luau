--!strict

const Kind = require("../kind")
const Types = require("../types")
const Util = require("../util")

export type TOptional<InnerSchema> =
    { inner: InnerSchema }
    & Kind.Schema<Types.Static<InnerSchema>?>
    & Types.NamedType<"Optional">
export type TOptionalOptions = Types.Merge<{}, Kind.SchemaOptions>

const function luauBuilder(schema: TOptional<any>): string
    return `({schema.inner:luau()})?`
end

const function formatter(schema: TOptional<any>): string
    return `TOptional<{schema.inner:format()}>`
end

const function isNilable(_schema: TOptional<any>): boolean
    return true
end

const function runtimeTypeChecker(schema: TOptional<any>, value: any): Kind.LazyFailure?
    if value == nil then
        return nil
    end

    const innerCheck = schema.inner:checkType(value)
    if not innerCheck then
        return nil
    end

    -- 자리가 없는 감싸기라 key 는 nil 이다 (경로에 단계를 더하지 않는다).
    -- 클로저 안에서는 위 if 의 좁히기가 풀리므로 타입을 적은 지역으로 받는다 (luau-kb unions-singletons)
    const failed: Kind.LazyFailure = innerCheck
    return function()
        return Kind.WrapFailure(nil, failed(), "optional value is not nil, but its inner type check failed.")
    end
end

const function runtimeConstraintChecker(schema: TOptional<any>, value: any): Kind.LazyFailure?
    if value == nil then
        return nil
    end
    return schema.inner:checkConstraints(value)
end

const function inspectInner(schema: TOptional<any>): { Kind.Schema<any> }
    return { schema.inner }
end

const OptionalKind = Kind.Kind("Optional", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
    isNilable = isNilable,
    children = inspectInner,
}, {})

--- Creates a schema that accepts `nil` or a value matching `target`.
---
--- As an Object field it makes the field optional. A failure of `target` is wrapped without adding
--- a path step. Errors at construction when `target` is not a schema.
const function Optional<InnerSchema>(target: InnerSchema, options: TOptionalOptions?): TOptional<InnerSchema>
    options = options or ({} :: TOptionalOptions)
    Util.checkSchema("optional inner", target)
    return Kind.New<<TOptional<InnerSchema>>>(OptionalKind, options, { inner = target })
end

return table.freeze({ factory = Optional, kind = OptionalKind })
