--!strict

const Kind = require("../kind")
const Types = require("../types")

export type TAny = {} & Kind.Schema<any> & Types.NamedType<"Any">
export type TAnyOptions = Types.Merge<{}, Kind.SchemaOptions>

const function luauBuilder(schema: TAny): string
    return "any"
end

const function formatter(schema: TAny): string
    return "TAny"
end

const function canBeNil(_schema: TAny): boolean
    return true
end

const function runtimeTypeChecker(schema: TAny, value: any): (() -> string)?
    return nil
end

const AnyKind = Kind.Kind("Any", {
    checkType = runtimeTypeChecker,
    luau = luauBuilder,
    format = formatter,
    canBeNil = canBeNil,
}, {})

const function Any(options: TAnyOptions?): TAny
    options = options or ({} :: TAnyOptions)
    return Kind.New<<TAny>>(AnyKind, options, {})
end

return table.freeze({ factory = Any, kind = AnyKind })
