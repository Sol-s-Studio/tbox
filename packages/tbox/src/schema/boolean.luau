--!strict

const Kind = require("../kind")
const Types = require("../types")

export type TBoolean = {} & Kind.Schema<boolean> & Types.NamedType<"Boolean">
export type TBooleanOptions = Types.Merge<{}, Kind.SchemaOptions>

const function luauBuilder(schema: TBoolean): string
    return "boolean"
end

const function formatter(schema: TBoolean): string
    return "TBoolean"
end

const function runtimeTypeChecker(schema: TBoolean, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "boolean" then
        return function()
            return Kind.TypeFailure(`boolean expected, but got {ty}`)
        end
    end
    return nil
end

const BooleanKind = Kind.Kind("Boolean", {
    checkType = runtimeTypeChecker,
    luau = luauBuilder,
    format = formatter,
}, {})

--- Creates a schema that accepts `true` and `false`.
const function Boolean(options: TBooleanOptions?): TBoolean
    options = options or ({} :: TBooleanOptions)
    return Kind.New<<TBoolean>>(BooleanKind, options, {})
end

return table.freeze({ factory = Boolean, kind = BooleanKind })
