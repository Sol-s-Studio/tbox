--!strict

const Base = require("../base")
const Types = require("../types")

export type TUnsafe<T> =
    { luauType: string, canBeNil: boolean }
    & Base.TSchema
    & Types.InnerType<T>
    & Types.NamedType<"Unsafe">
export type TUnsafeOptions = Types.Merge<{ luauType: string?, canBeNil: boolean? }, Base.TSchemaOptions>

const function Unsafe<T>(options: TUnsafeOptions?): TUnsafe<T>
    options = options or ({} :: TUnsafeOptions)
    return Base.SchemaFactory<<TUnsafe<T>>>("Unsafe", options, {
        luauType = options.luauType or "unknown",
        -- 정적 타입 T 는 런타임에 알 수 없으므로 nil 허용 여부를 호출자가 맞춰야 한다. luauType 이 nil 을 허용하는 타입
        -- ("number?" 등)이면 canBeNil = true 도 줘야 Object 의 선택 필드로 취급된다 (리뷰 A1-08)
        canBeNil = options.canBeNil or false,
    })
end

const function luauBuilder(schema: TUnsafe<any>): string
    return schema.luauType
end

const function formatter(schema: TUnsafe<any>): string
    return `TUnsafe<{schema.luauType}>`
end

const function canBeNil(schema: TUnsafe<any>): boolean
    return schema.canBeNil
end

const function runtimeTypeChecker(schema: TUnsafe<any>, value: any): (() -> string)?
    return nil
end

return Base.TypeDefFactory("Unsafe", Unsafe, {
    runtimeTypeChecker = runtimeTypeChecker,
    luauBuilder = luauBuilder,
    formatter = formatter,
    canBeNil = canBeNil,
})
