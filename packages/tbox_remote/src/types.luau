--!strict

-- 명세 맵(Remote.define 의 결과)에서 서버/클라이언트 엔드포인트 타입을 뽑는 타입 함수 (docs/remote-design.md 2절).
-- 런타임 값은 없고 init.luau 가 ServerMap/ClientMap 으로 감싸 내보낸다.
--
-- 타입 함수는 바깥 지역(다른 모듈의 타입 함수와 타입 별칭 포함)을 볼 수 없다. 그래서 tbox 의 Static 을 여기 다시 두고,
-- Player 나 LazyFailure 같은 바깥 타입은 타입 인자로 넘겨받는다.

-- 스키마 타입에서 정적 값 타입(__inner)을 꺼낸다. tbox 의 Static 을 고치면 여기도 같이 고친다
-- @copy-of: packages/tbox/src/types.luau#Static
type function StaticOf(target: type): type
    if target:is("any") then
        return types.any
    end
    if target:is("unknown") then
        return types.unknown
    end
    if target:is("intersection") or target:is("union") then
        const results: { type } = {}
        for _, comp in target:components() do
            const recursive: type = StaticOf(comp)
            if not recursive:is("never") then
                table.insert(results, recursive)
            end
        end
        if #results == 1 then
            return results[1]
        elseif #results > 1 then
            return if target:is("union") then types.unionof(table.unpack(results)) else results[1]
        end
    elseif target:is("table") then
        return target:readproperty(types.singleton("__inner")) or types.never
    end
    return types.never
end

-- Pack<Components...> 테이블 타입에서 (Components...) -> () 함수 타입을 꺼낸다 (tbox 의 GetPackType 과 같음)
type function PackOf(args: type): type
    if not args:is("table") then
        return types.never
    end
    return args:readproperty(types.singleton("_tup")) or types.never
end

-- (first?, second?, ...Static(args)) -> rets. first 는 서버 핸들러의 player 나 메서드의 self, second 는 fireClient 의
-- player 다 (없으면 nil 싱글톤을 넘긴다). rets 가 nil 싱글톤이면 반환값이 없는 함수다
type function CallOf(args: type, first: type, second: type, rets: type): type
    const tup = PackOf(args)
    if not tup:is("function") then
        return types.never
    end
    const head: { type } = {}
    if not first:is("nil") then
        table.insert(head, first)
    end
    if not second:is("nil") then
        table.insert(head, second)
    end
    for _, inner in tup:parameters().head or {} do
        table.insert(head, StaticOf(inner))
    end
    const retHead: { type } = if rets:is("nil") then {} else { rets }
    return types.newfunction({ head = head }, { head = retHead })
end

type function SpecKind(spec: type): type
    if not spec:is("table") then
        return types.never
    end
    return spec:readproperty(types.singleton("kind")) or types.never
end

type function IsKind(spec: type, name: type): type
    const kind = SpecKind(spec)
    if kind:is("singleton") and name:is("singleton") and kind:value() == name:value() then
        return types.singleton(true)
    end
    return types.singleton(false)
end

-- 서버 맵: 명세마다 on/pre/post 를 가진 테이블. Event 에는 검사하지 않는 fireClient/fireAllClients 도 있다.
-- player 는 Player, preHook 은 (player, args) -> LazyFailure?, hookOptions 는 HookOptions?, failure 는 LazyFailure? 다
export type function ServerMapOf(defs: type, player: type, preHook: type, hookOptions: type, failure: type): type
    if defs:is("any") then
        return types.any
    end
    if not defs:is("table") then
        return types.never
    end
    const none = types.singleton(nil)
    const tbl = types.newtable()
    for key, prop in defs:properties() do
        const spec = prop.read
        if spec == nil or not spec:is("table") then
            continue
        end
        const args = spec:readproperty(types.singleton("args")) or types.never
        const endpoint = types.newtable()
        -- 핸들러가 돌려주는 값. Event 는 없음(nil), Function 은 returns 스키마의 Static
        local result: type
        if IsKind(spec, types.singleton("Event")):value() then
            result = none
            endpoint:setproperty(types.singleton("fireClient"), CallOf(args, types.any, player, none))
            endpoint:setproperty(types.singleton("fireAllClients"), CallOf(args, types.any, none, none))
        elseif IsKind(spec, types.singleton("Function")):value() then
            result = StaticOf(spec:readproperty(types.singleton("returns")) or types.never)
        else
            continue
        end
        const handler = CallOf(args, player, none, result)
        endpoint:setproperty(types.singleton("on"), types.newfunction({ head = { types.any, handler } }, { head = {} }))
        endpoint:setproperty(
            types.singleton("pre"),
            types.newfunction({ head = { types.any, preHook, hookOptions } }, { head = {} })
        )
        -- post 훅은 결과를 받아 (바꾼 결과, 거부) 를 돌려준다
        const postHook = types.newfunction({ head = { player, result } }, { head = { result, failure } })
        endpoint:setproperty(
            types.singleton("post"),
            types.newfunction({ head = { types.any, postHook, hookOptions } }, { head = {} })
        )
        tbl:setproperty(key, endpoint)
    end
    return tbl
end

-- 클라이언트 맵: Event 는 fire(...) 와 on(handler), Function 은 invoke(...) -> Static(returns)
export type function ClientMapOf(defs: type): type
    if defs:is("any") then
        return types.any
    end
    if not defs:is("table") then
        return types.never
    end
    const none = types.singleton(nil)
    const tbl = types.newtable()
    for key, prop in defs:properties() do
        const spec = prop.read
        if spec == nil or not spec:is("table") then
            continue
        end
        const args = spec:readproperty(types.singleton("args")) or types.never
        const endpoint = types.newtable()
        if IsKind(spec, types.singleton("Event")):value() then
            endpoint:setproperty(types.singleton("fire"), CallOf(args, types.any, none, none))
            -- 서버가 fireClient 로 보낸 것을 받는다. 클라이언트 쪽 검사는 없다 (서버가 신뢰 주체)
            const handler = CallOf(args, none, none, none)
            endpoint:setproperty(
                types.singleton("on"),
                types.newfunction({ head = { types.any, handler } }, { head = {} })
            )
        elseif IsKind(spec, types.singleton("Function")):value() then
            const returns = spec:readproperty(types.singleton("returns")) or types.never
            endpoint:setproperty(types.singleton("invoke"), CallOf(args, types.any, none, StaticOf(returns)))
        else
            continue
        end
        tbl:setproperty(key, endpoint)
    end
    return tbl
end

return nil
