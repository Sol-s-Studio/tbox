--!strict

const Kind = require("../kind")
const Types = require("../types")
const Util = require("../util")

export type TSingleton<ConstType> =
    { value: ConstType, valueType: string }
    & Kind.Schema<ConstType>
    & Types.NamedType<"Singleton">
export type TSingletonOptions = Types.Merge<{}, Kind.SchemaOptions>

type function CheckIsSingleton(ty: type): type
    -- Luau 에는 숫자 리터럴 타입이 없어 `1 :: 1` 같은 캐스트를 쓸 수 없다. 숫자 싱글톤은 정적 타입을 number 로 넓히고
    -- 정확한 값은 런타임 검사에 맡긴다 (never 로 두면 해결할 수 없는 타입 에러가 난다)
    -- Ref: docs/code-review-2026-10-05.md agy adversary B-1
    if ty:is("number") then
        return types.number
    end
    if not ty:is("singleton") then
        print(
            'Singleton<T>(T, ...): singleton typebox target \'T\' must be singleton type.\nNote: You must cast runtime value to singleton type. try Singleton("test" :: "test")'
        )
        return types.never
    end
    return ty
end

const function luauBuilder(schema: TSingleton<any>): string
    if schema.valueType == "string" then
        return `"{Util.escapeLuauString(schema.value :: string)}"`
    elseif schema.valueType == "boolean" then
        return tostring(schema.value)
    elseif schema.valueType == "number" then
        -- 숫자 리터럴 타입이 없으므로 가장 가까운 Luau 타입은 number 다 (정확한 값은 런타임 검사가 본다)
        return "number"
    end

    return "unknown"
end

-- 사람이 읽는 값 표현. 문자열은 이스케이프한 리터럴, 숫자/불리언은 값 그대로, 그 밖에는 타입 이름을 쓴다.
-- (luauBuild 는 Luau 타입이어야 해서 숫자 싱글톤을 number 로 낼 수밖에 없지만, 메시지와 format 에는 값을 보여준다)
const function describe(value: any): string
    const ty = typeof(value)
    if ty == "string" then
        return `"{Util.escapeLuauString(value)}"`
    elseif ty == "number" or ty == "boolean" then
        return tostring(value)
    end
    return ty
end

const function formatter(schema: TSingleton<any>): string
    return `TSingleton<{describe(schema.value)}>`
end

const function runtimeTypeChecker(schema: TSingleton<any>, value: any): Kind.LazyFailure?
    if schema.value ~= value then
        -- 받은 값의 타입만 보여주면 "string 을 기대했는데 string 을 받음" 처럼 무엇이 틀렸는지 알 수 없다
        -- Ref: docs/code-review-2026-10-05.md A1-11
        return function()
            return Kind.TypeFailure(`{describe(schema.value)} expected, but got {describe(value)}`)
        end
    end

    return nil
end

const SingletonKind = Kind.Kind("Singleton", {
    checkType = runtimeTypeChecker,
    luau = luauBuilder,
    format = formatter,
}, {})

--- Creates a schema that accepts exactly one value, compared with `==`.
---
--- Cast a string literal so the static type stays a literal: `Type.Singleton("buy" :: "buy")`.
--- A number singleton checks the exact value at runtime but its static type is `number`, because Luau
--- has no number literal types. Errors at construction when the value is nil (use `Type.Nil()`) or NaN.
const function Singleton<ConstType>(singleton: ConstType, options: TSingletonOptions?): TSingleton<CheckIsSingleton<ConstType>>
    -- nil 싱글톤은 Object 필드에서 만족시킬 수 없고(isNilable 이 거짓) luauBuild 도 unknown 이 된다. NaN 은 자기 자신과도
    -- 같지 않아 어떤 값과도 일치하지 않는다. 둘 다 의미 있는 스키마가 아니므로 만드는 시점에 거부한다
    -- Ref: docs/code-review-2026-10-05.md A1-12, A3-06
    if singleton == nil then
        error("singleton value must not be nil. use Type.Nil() instead", 2)
    elseif singleton ~= singleton then
        error("singleton value must not be nan, because nan never equals anything", 2)
    end
    const valueType = typeof(singleton)
    options = options or ({} :: TSingletonOptions)
    return Kind.New<<TSingleton<ConstType>>>(SingletonKind, options, {
        value = singleton,
        valueType = valueType,
    })
end

return table.freeze({ factory = Singleton, kind = SingletonKind })
