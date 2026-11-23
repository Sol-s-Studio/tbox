--!strict

const Kind = require("../kind")
const Types = require("../types")

export type TUnsafe<T> = { luauType: string, nilable: boolean } & Kind.Schema<T> & Types.NamedType<"Unsafe">
export type TUnsafeOptions = Types.Merge<{ luauType: string?, nilable: boolean? }, Kind.SchemaOptions>

const function luauBuilder(schema: TUnsafe<any>): string
    return schema.luauType
end

const function formatter(schema: TUnsafe<any>): string
    return `TUnsafe<{schema.luauType}>`
end

const function isNilable(schema: TUnsafe<any>): boolean
    return schema.nilable
end

const function runtimeTypeChecker(schema: TUnsafe<any>, value: any): Kind.LazyFailure?
    return nil
end

const UnsafeKind = Kind.Kind("Unsafe", {
    checkType = runtimeTypeChecker,
    luau = luauBuilder,
    format = formatter,
    isNilable = isNilable,
}, { "luauType", "nilable" })

--- Creates a schema that accepts every value unchecked, with the static type `T`.
---
--- Pass `T` as the explicit type argument. `luauType` is the string `luau()` returns (default
--- `"unknown"`). Set `nilable = true` when `T` accepts nil, so that an Object treats the field as
--- optional; nothing checks that these options agree with `T`.
const function Unsafe<T>(options: TUnsafeOptions?): TUnsafe<T>
    options = options or ({} :: TUnsafeOptions)
    return Kind.New<<TUnsafe<T>>>(UnsafeKind, options, {
        luauType = options.luauType or "unknown",
        -- 정적 타입 T 는 런타임에 알 수 없으므로 nil 허용 여부를 호출자가 맞춰야 한다. luauType 이 nil 을 허용하는 타입
        -- ("number?" 등)이면 nilable = true 도 줘야 Object 의 선택 필드로 취급된다
        -- 옵션 이름이 isNilable 이면 데이터 필드가 isNilable() 메서드를 가리므로 nilable 로 둔다
        -- Ref: docs/code-review-2026-10-05.md A1-08
        nilable = options.nilable or false,
    })
end

return table.freeze({ factory = Unsafe, kind = UnsafeKind })
