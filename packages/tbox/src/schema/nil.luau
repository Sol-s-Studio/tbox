--!strict

const Kind = require("../kind")
const Types = require("../types")

export type TNil = {} & Kind.Schema<nil> & Types.NamedType<"Nil">
export type TNilOptions = Types.Merge<{}, Kind.SchemaOptions>

const function luauBuilder(schema: TNil): string
    return "nil"
end

const function formatter(schema: TNil): string
    return "TNil"
end

const function canBeNil(_schema: TNil): boolean
    return true
end

const function runtimeTypeChecker(schema: TNil, value: any): (() -> string)?
    if value ~= nil then
        const ty = typeof(value)
        return function()
            return `nil expected, but got {ty}`
        end
    end
    return nil
end

const NilKind = Kind.Kind("Nil", {
    checkType = runtimeTypeChecker,
    luau = luauBuilder,
    format = formatter,
    canBeNil = canBeNil,
}, {})

const function Nil(options: TNilOptions?): TNil
    options = options or ({} :: TNilOptions)
    return Kind.New<<TNil>>(NilKind, options, {})
end

return table.freeze({ factory = Nil, kind = NilKind })
