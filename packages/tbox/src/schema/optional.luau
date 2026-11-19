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

const function runtimeTypeChecker(schema: TOptional<any>, value: any): (() -> string)?
    if value == nil then
        return nil
    end

    const innerCheck = schema.inner:checkType(value)
    if not innerCheck then
        return nil
    end

    return function()
        return `optional value is not nil, but its inner type check failed.\n{Util.indent(
            (innerCheck :: Kind.Failure)()
        )}`
    end
end

const function runtimeConstraintChecker(schema: TOptional<any>, value: any): (() -> string)?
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

const function Optional<InnerSchema>(target: InnerSchema, options: TOptionalOptions?): TOptional<InnerSchema>
    options = options or ({} :: TOptionalOptions)
    Util.checkSchema("optional inner", target)
    return Kind.New<<TOptional<InnerSchema>>>(OptionalKind, options, { inner = target })
end

return table.freeze({ factory = Optional, kind = OptionalKind })
