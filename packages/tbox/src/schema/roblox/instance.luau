--!strict

-- Instance 는 Roblox 클래스 계층을 그대로 반영하는 값이므로, 정적 타입은
-- src/schema/unsafe.luau 의 TUnsafe<T> 패턴처럼 제네릭 인자로 받는다.
-- 예: Type.Instance<<BasePart>>("BasePart")
const Kind = require("../../kind")
const Types = require("../../types")
const Util = require("../../util")

export type TInstance<InstanceType> = {
    className: string,
    exactClassOnly: boolean?,
    namePattern: string?,
    requiredChildren: { string }?,
} & Kind.Schema<InstanceType> & Types.NamedType<"Instance">
export type TInstanceOptions = Types.Merge<
    { exactClassOnly: boolean?, namePattern: string?, requiredChildren: { string }? },
    Kind.SchemaOptions
>

const function luauBuilder(schema: TInstance<any>): string
    -- Roblox 에서는 클래스명이 곧 Luau 타입 이름이다 (Part, BasePart, Instance ...)
    return schema.className
end

const function formatter(schema: TInstance<any>): string
    return `TInstance<{schema.className}>`
end

const function runtimeTypeChecker(schema: TInstance<any>, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "Instance" then
        return function()
            return Kind.TypeFailure(`Instance expected, but got {ty}`)
        end
    end

    -- 클래스 판별은 유니온 분기 선택에도 쓰이므로 타입 검사 단계에 둔다.
    -- ClassName / IsA 는 모든 Instance 에 존재가 보장된 멤버이므로 그대로 접근해도 안전하다.
    -- (임의의 사용자 정의 프로퍼티는 존재하지 않으면 인덱싱 자체가 에러를 던지므로 접근하지 않는다.)
    if schema.exactClassOnly then
        if value.ClassName ~= schema.className then
            return function()
                return Kind.TypeFailure(`Instance of class '{schema.className}' expected, but got '{value.ClassName}'`)
            end
        end
    else
        if not value:IsA(schema.className) then
            return function()
                return Kind.TypeFailure(
                    `Instance of class '{schema.className}' (or subclass) expected, but got '{value.ClassName}'`
                )
            end
        end
    end

    return nil
end

const function runtimeConstraintChecker(schema: TInstance<any>, value: any): Kind.LazyFailure?
    -- value 는 이미 타입 검사를 통과했다고 가정한다
    const namePattern = schema.namePattern
    if namePattern then
        -- 팩토리의 빈 문자열 확인을 빠져나간 잘못된 패턴("a[b" 등)이 실제 이름에서 터질 수 있으므로 pcall 로 감싼다
        const ok, matched = pcall(string.match, value.Name, namePattern)
        if not ok then
            return function()
                return Kind.ConstraintFailure(`namePattern is not a valid lua pattern: {matched}`)
            end
        end
        if not matched then
            -- Name 은 바뀔 수 있으므로 검사한 시점의 이름을 담는다 (message() 는 나중에 불릴 수 있다)
            const name = value.Name
            return function()
                return Kind.ConstraintFailure(`instance name '{name}' does not match pattern '{namePattern}'`)
            end
        end
    end

    if schema.requiredChildren then
        for _, name in schema.requiredChildren do
            if not value:FindFirstChild(name) then
                return function()
                    return Kind.ConstraintFailure(`instance is missing required child '{name}'`)
                end
            end
        end
    end

    return nil
end

const InstanceKind = Kind.Kind("Instance", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "exactClassOnly", "namePattern", "requiredChildren" })

--- Creates a schema for a Roblox `Instance` of class `className` or a subclass.
---
--- Pass the static type as the explicit type argument, or `Type.Static` gives `unknown`. `className`
--- (default `"Instance"`) must be a plain identifier and is what `luau()` returns. The class test is
--- part of the type check, so a Union can pick a branch by class. `exactClassOnly` compares
--- `ClassName` instead of using `IsA`. `namePattern` is an unanchored Lua pattern matched against
--- `Name` (add `^` and `$` to match the whole name). `requiredChildren` lists child names that must
--- exist; only names are checked, not classes. Errors at construction when `className` is not a plain
--- identifier, `exactClassOnly` is set without `className`, or `namePattern` is not a valid pattern.
const function Instance<InstanceType>(className: string?, options: TInstanceOptions?): TInstance<InstanceType>
    options = options or ({} :: TInstanceOptions)
    -- className 은 luauBuild/format 결과에 그대로 들어가므로 Luau 타입 이름으로 쓸 수 있는 평범한 식별자만 받는다.
    -- 그렇지 않으면 "" 가 { a:  } 같은 깨진 타입을, "Model?" 이 런타임(필수)과 어긋난 선택 타입을,
    -- "Part | number" 가 런타임 IsA 로는 절대 맞지 않는 유니온 타입을 조용히 만든다. 예약어와 typeof 는 식별자
    -- 형태라도 타입 위치에서 파싱되지 않으므로 함께 거부한다. Roblox 클래스명은 모두 이 형태다.
    if className ~= nil and (not Util.isValidIdent(className) or className == "typeof") then
        error(`className must be a plain identifier such as "BasePart", but got "{className}"`, 2)
    end
    -- 클래스명을 생략하면 추상 클래스인 "Instance" 가 되는데, ClassName 이 정확히 "Instance" 인 값은 없으므로
    -- exactClassOnly 와 함께 쓰면 모든 값을 거부하는 스키마가 된다
    if options.exactClassOnly and className == nil then
        error("exactClassOnly requires an explicit className", 2)
    end
    -- namePattern 는 앵커 없는 Lua 패턴이다 (string.match 그대로). "Part" 는 "SpawnPartX" 도 통과시키므로
    -- 이름 전체를 맞추려면 사용자가 직접 "^Part$" 처럼 ^/$ 를 붙여야 한다. 잘못된 패턴은 검사 중에 예외로
    -- 터지므로 만드는 시점에 빈 문자열로 한 번 돌려 걸러낸다. 단 string.match 는 패턴을 앞에서부터 읽다가
    -- 매칭이 실패하면 멈추므로("a[b" 는 빈 문자열에서 'a' 에서 멈춘다) 이 확인이 모든 오류를 잡지는 못한다.
    -- 남은 경우는 제약 검사에서 pcall 로 감싸 에러 클로저로 돌려준다.
    const namePattern = options.namePattern
    if namePattern ~= nil then
        -- 클로저로 감싸면 에러 메시지에 이 파일의 위치가 붙으므로 string.match 를 직접 pcall 한다.
        -- init 인자(1)는 기본값과 같지만, 생략하면 new solver 가 인자 개수 불일치로 본다
        const ok, err = pcall(string.match, "", namePattern, 1)
        if not ok then
            error(`namePattern is not a valid lua pattern: {err}`, 2)
        end
    end
    return Kind.New<<TInstance<InstanceType>>>(InstanceKind, options, {
        className = className or "Instance",
        exactClassOnly = options.exactClassOnly,
        namePattern = options.namePattern,
        requiredChildren = options.requiredChildren,
    })
end

return table.freeze({ factory = Instance, kind = InstanceKind })
