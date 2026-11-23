--!strict

export type NamedType<T> = { __name: T }

-- Schema 의 __inner: T 를 얻습니다
export type function Static(target: type): type
    -- 타입을 알 수 없는 스키마(any)는 Static 도 any 다. never 를 돌려주면 그것을 담은 컨테이너까지 never 로 번진다
    if target:is("any") then
        return types.any
    end
    -- 타입이 unknown 인 스키마의 값도 알 수 없다 (never 로 떨어지면 어떤 값도 대입할 수 없게 된다)
    if target:is("unknown") then
        return types.unknown
    end
    -- 스키마 타입은 Kind.Schema<T>(read __inner: T)를 포함한 교집합이므로, __inner 를 가진 구성 요소를 찾는다
    if target:is("intersection") then
        for _, comp in target:components() do
            const recursive: type = Static(comp)
            if not recursive:is("never") then
                return recursive
            end
        end
    -- 스키마 타입 자체가 union 이면(예: typeof(if c then String() else Number())) 값도 그 중 하나이므로 각 멤버의
    -- Static 을 합친다. 첫 멤버만 돌려주면 나머지 멤버의 값이 거부된다
    -- Ref: docs/code-review-2026-10-05.md A1-09
    elseif target:is("union") then
        const results: { type } = {}
        for _, comp in target:components() do
            const recursive: type = Static(comp)
            if not recursive:is("never") then
                table.insert(results, recursive)
            end
        end
        if #results == 1 then
            return results[1]
        elseif #results > 1 then
            return types.unionof(table.unpack(results))
        end
    elseif target:is("table") then
        return target:readproperty(types.singleton("__inner")) or types.never
    end

    return types.never
end

-- Schema 의 __name: T 를 얻습니다
export type function StaticName(target: type): type
    if target:is("intersection") or target:is("union") then
        for _, comp in target:components() do
            const recursive: type = StaticName(comp)
            if not recursive:is("never") then
                return recursive
            end
        end
    elseif target:is("table") then
        return target:readproperty(types.singleton("__name")) or types.never
    end

    return types.never
end

-- Object props 부분을 받아 내부 요소에 대해 Static 을 가한
-- props 를 얻습니다.
export type function TObjectPropsFlatten(inner: type): type
    -- props 의 타입을 알 수 없으면 객체 타입도 알 수 없다. 빈 테이블을 돌려주면 모든 필드 접근이 에러가 된다
    if inner:is("any") then
        return types.any
    end
    -- 알 수 없는 타입은 그대로 알 수 없다 (분해하려 하면 타입 함수가 런타임 에러로 죽는다)
    -- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-05
    if inner:is("unknown") then
        return types.unknown
    end

    const propList: { [type]: { read: type?, write: type? } } = {}
    for key, value in inner:properties() do
        const prop: { read: type?, write: type? } = {}
        -- 읽기/쓰기 타입이 같으면 Static 을 한 번만 계산해 같은 타입 객체를 쓴다. 따로 계산하면 Optional 필드처럼
        -- 새로 만든 union 이 서로 다른 객체가 되어 `read b: string?, write b: string?` 로 쪼개진다
        -- Ref: docs/code-review-2026-10-05.md A3-05
        if value.read and value.read == value.write then
            const static = Static(value.read)
            prop.read = static
            prop.write = static
        else
            if value.read then
                prop.read = Static(value.read)
            end
            if value.write then
                prop.write = Static(value.write)
            end
        end
        propList[key] = prop
    end
    -- { [string]: TSchema } 처럼 인덱서로 받은 props 는 인덱서의 값 타입에 Static 을 적용해 보존한다.
    -- 버리면 봉인된 {} 가 되어 어떤 필드도 읽을 수 없다
    -- Ref: docs/code-review-2026-10-05.md A2-02
    const indexer = inner:indexer()
    if indexer then
        return types.newtable(propList, {
            index = indexer.index,
            readresult = Static(indexer.readresult),
            writeresult = Static(indexer.writeresult),
        })
    end
    return types.newtable(propList)
end

-- 여러 테이블 타입을 테이블 하나로 합칩니다 (같은 키는 뒤의 것이 이깁니다). TMerge 의 Static 이 이 덮어쓰기에 기댑니다.
-- 옵션 타입에도 쓰지만 거기서는 교집합(`A & B`)과 진단이 같습니다. `(A & B)?` 가 깨지는 경우는 재현되지 않습니다.
export type function MergeInner(tupty: type): type
    if tupty:is("any") then
        return types.any
    end
    -- 알 수 없는 타입은 그대로 알 수 없다 (분해하려 하면 타입 함수가 런타임 에러로 죽는다)
    -- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-05
    if tupty:is("unknown") then
        return types.unknown
    end

    const head: { type } = tupty:parameters().head or {}
    const tbl = types.newtable()

    for _, param in head do
        if not param:is("table") then
            print(`{param.tag} cannot be merged`)
            continue
        end

        for key, prop in param:properties() do
            if prop.read and prop.write and prop.read == prop.write then
                tbl:setproperty(key, prop.read)
            else
                if prop.read then
                    tbl:setreadproperty(key, prop.read)
                end
                if prop.write then
                    tbl:setwriteproperty(key, prop.write)
                end
            end
        end
    end

    return tbl
end
export type Merge<T...> = MergeInner<PackType<T...>>

-- 타입 요소들을 받아 유니온으로 반환합니다
export type function UnionInner(tupty: type): type
    if tupty:is("any") then
        return types.any
    end
    -- 알 수 없는 타입은 그대로 알 수 없다 (분해하려 하면 타입 함수가 런타임 에러로 죽는다)
    -- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-05
    if tupty:is("unknown") then
        return types.unknown
    end

    const head: { type } = tupty:parameters().head or {}
    return types.unionof(table.unpack(head))
end
export type Union<T...> = UnionInner<PackType<T...>>

-- 함수나 union 등에서 여러 타입을 받기 위한 pack 구조 (Luau 타입 팩 T... 과 그 값을 table.pack 으로 함께 담습니다)
-- 내부에 타입을 PackType 으로 보존하면서, 받은 런타임 인자를
-- [number]: any 에 저장합니다.
export type PackType<Components...> = (Components...) -> ()
export type Pack<Components...> = { [number]: any, n: number, _tup: PackType<Components...> }
--- Bundles schemas for `Type.Union` and `Type.Merge`, keeping their static types.
---
--- Wrap the last member in parentheses when it is a call, or the static type is not resolved:
--- `Type.Pack(a, (Type.String()))`.
const function Pack<Components...>(...: Components...): Pack<Components...>
    return table.pack<<any>>(...) :: Pack<Components...>
end
export type function GetPackType(tup: type): type
    if tup:is("any") then
        return types.any
    end
    -- 알 수 없는 타입은 그대로 알 수 없다 (분해하려 하면 타입 함수가 런타임 에러로 죽는다)
    -- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-05
    if tup:is("unknown") then
        return types.unknown
    end
    const inner = tup:readproperty(types.singleton("_tup"))
    if not inner then
        print("GetPackType: tup is not a pack")
        return types.never
    end
    return inner
end

-- PackType 내부 요소를 Schema 라고 가정 후 __inner: T 를 얻어 새로운
-- PackType<T...> 를 생성합니다
export type function StaticPack(tupty: type): type
    if tupty:is("any") then
        return types.any
    end
    -- 알 수 없는 타입은 그대로 알 수 없다 (분해하려 하면 타입 함수가 런타임 에러로 죽는다)
    -- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-05
    if tupty:is("unknown") then
        return types.unknown
    end
    const head: { type } = tupty:parameters().head or {}
    const staticHead = table.create(#head) :: { type }
    for _, innerType in head do
        table.insert(staticHead, Static(innerType) :: type)
    end
    return types.newfunction({ head = staticHead })
end

-- PackType 내부 요소를 Schema 라고 가정 후 __name: T 를 얻어 새로운
-- PackType<T...> 를 생성합니다
export type function StaticNamePack(tupty: type): type
    if tupty:is("any") then
        return types.any
    end
    -- 알 수 없는 타입은 그대로 알 수 없다 (분해하려 하면 타입 함수가 런타임 에러로 죽는다)
    -- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-05
    if tupty:is("unknown") then
        return types.unknown
    end
    const head: { type } = tupty:parameters().head or {}
    const staticHead = table.create(#head) :: { type }
    for _, innerType in head do
        table.insert(staticHead, StaticName(innerType) :: type)
    end
    return types.newfunction({ head = staticHead })
end

return { Pack = Pack }
