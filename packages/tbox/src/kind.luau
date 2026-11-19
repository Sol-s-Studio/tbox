--!strict

-- 스키마 종류(Kind)와 인스턴스 (리뷰 문서 결정 10, docs/api-normalization.md).
--
-- 스키마 인스턴스는 tag 와 옵션을 데이터 필드로 가진 테이블이고, 동작은 종류마다 하나씩 있는 공유 메서드 테이블을
-- 메타테이블로 달아서 얻는다. 컨테이너는 안쪽 스키마의 메서드를 직접 부르므로 네임스페이스나 등록 절차가 없다.
-- tag 와 필드를 그대로 데이터로 두므로 tbox_squish 처럼 schema.tag 로 분기하는 쪽은 바뀌지 않는다.

-- 검사 실패. 메시지를 만드는 클로저라서 성공 경로(특히 Union 이 분기를 시도할 때)에서는 문자열을 만들지 않는다
export type Failure = () -> string

-- 모든 스키마가 따르는 인터페이스.
-- 메서드의 self 는 any 로 둔다: 자기 자신을 참조하는 메서드 시그니처는 new solver 에서 다른 불일치를 놓치게 만든다
-- (docs/redesign-precedents.md). __inner 는 정적 타입 전용이고 런타임에는 없다. read 라서 T 에 대해 공변이다.
export type Schema<T> = {
    read __inner: T,
    tag: string,
    -- 예약: 명세, 문서화 도구가 스키마를 참조 이름으로 쓰는 자리 ($id 처럼). tbox 는 검사에 쓰지 않는다
    id: string?,
    title: string?,
    description: string?,
    -- 타입 → 제약 순서의 전체 검사. 가장 흔한 용도
    check: (self: any, value: unknown) -> Failure?,
    -- 값이 이 타입인가. Union 은 이것만으로 분기를 고른다
    checkType: (self: any, value: unknown) -> Failure?,
    -- min/max 같은 제약. checkType 을 통과한 값에만 의미가 있다
    checkConstraints: (self: any, value: unknown) -> Failure?,
    -- check 의 불리언판
    is: (self: any, value: unknown) -> boolean,
    -- 실제 Luau 타입 소스 (`"{ a: string }"`)
    luau: (self: any) -> string,
    -- 사람이 읽는 표현 (`"TArray<TString>"`). tostring(schema) 도 같은 값이다
    format: (self: any) -> string,
    -- nil 을 받는가. Object 가 필수 필드를 판단할 때 쓴다
    isNilable: (self: any) -> boolean,
    -- 안쪽 스키마 목록. 없으면 빈 배열
    -- ({ Schema<unknown> } 로 쓰면 Luau 가 "recursive type being used with different parameters" 로 거부한다)
    children: (self: any) -> { any },
}
export type SchemaOptions = {
    id: string?,
    description: string?,
    title: string?,
}

-- 종류를 정의할 때 넘기는 메서드. checkType/luau/format 은 필수, 나머지는 기본값이 있다
export type KindMethods = {
    checkType: (self: any, value: any) -> Failure?,
    checkConstraints: ((self: any, value: any) -> Failure?)?,
    luau: (self: any) -> string,
    format: (self: any) -> string,
    isNilable: ((self: any) -> boolean)?,
    children: ((self: any) -> { any })?,
}
export type Kind = {
    read tag: string,
    -- 인스턴스에 다는 메타테이블
    read meta: any,
    -- 이 종류의 메서드 테이블. 다른 종류가 메서드를 재사용할 때 쓴다 (Merge 가 Object 의 검사를 그대로 씀)
    read methods: KindMethods,
    -- 팩토리가 받는 옵션 이름 집합 (공통 메타 포함). 있으면 New 가 모르는 옵션을 거부한다
    read options: { [string]: boolean }?,
}

-- 스키마 판정. 덕 타이핑(typeof(v.tag) == "string") 대신 Kind 가 만든 메타테이블인지 본다 (quad 의 Brand 방식).
-- 덕 타이핑은 tag 필드를 가진 아무 테이블이나 스키마로 오해해 검사 중에 내부 에러로 터졌다 (agy adversary B-2)
const kindMetas: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- 인스턴스의 데이터 필드는 __index 보다 먼저 보이므로, 메서드와 같은 이름의 필드가 있으면 그 메서드를 가린다
-- (예: Number 의 옛 옵션 format = "u8" 이 format() 을 가려 schema:format() 이 문자열을 호출하려다 터졌다)
const METHOD_NAMES = { "check", "checkType", "checkConstraints", "is", "luau", "format", "isNilable", "children" }

const function noConstraint(): Failure?
    return nil
end
const function cannotBeNil(): boolean
    return false
end
const function noChildren(): { any }
    return {}
end
const function check(self: any, value: unknown): Failure?
    const typeFailure = self:checkType(value)
    if typeFailure then
        return typeFailure
    end
    return self:checkConstraints(value)
end
const function is(self: any, value: unknown): boolean
    return self:check(value) == nil
end

-- 내장 종류의 tag. 사용자 정의 종류가 같은 tag 를 쓰면 tag 로 분기하는 쪽(tbox_squish 등)이 내장 타입으로 오해한다
const builtinTags: { [string]: boolean } = {}

const function define(tag: string, methods: KindMethods, optionNames: { string }?): Kind
    const index = table.freeze({
        check = check,
        checkType = methods.checkType,
        checkConstraints = methods.checkConstraints or noConstraint,
        is = is,
        luau = methods.luau,
        format = methods.format,
        isNilable = methods.isNilable or cannotBeNil,
        children = methods.children or noChildren,
    })
    const meta = table.freeze({
        __index = index,
        __tostring = methods.format,
    })
    kindMetas[meta] = true
    local options: { [string]: boolean }? = nil
    if optionNames then
        const allowed: { [string]: boolean } = { id = true, title = true, description = true }
        for _, name in optionNames do
            allowed[name] = true
        end
        options = table.freeze(allowed)
    end
    return table.freeze({ tag = tag, meta = meta, methods = index :: KindMethods, options = options })
end

-- 내장 종류를 정의한다 (src/schema/* 전용). optionNames 는 팩토리가 받는 옵션 이름 전부다: 오타나 사라진 옛 이름
-- (`isFinite`, `fixedLength` 등)을 조용히 무시하면 제약이 빠진 스키마가 만들어지므로 New 가 거부한다 (agy regress4 OPT-02)
const function Kind(tag: string, methods: KindMethods, optionNames: { string }): Kind
    builtinTags[tag] = true
    return define(tag, methods, optionNames)
end

-- 사용자 메서드의 반환값을 확인하는 래퍼. 규약을 어긴 값은 조용히 통과하거나(checkType 이 false 를 돌려주면 모든 값이
-- 통과한다) 한참 뒤 엉뚱한 곳에서 터지므로, 돌려준 자리에서 바로 알린다 (agy regress4 HOLE-01, HOLE-02).
-- 내장 종류에는 씌우지 않는다 (검사마다 함수 호출이 하나 더 생기므로).
const function checkedMethod(tag: string, name: string, method: any, expected: string, allowNil: boolean): any
    return function(self: any, value: any): any
        const result = method(self, value)
        if result == nil then
            if allowNil then
                return nil
            end
        elseif type(result) == expected then
            return result
        end
        const wanted = if allowNil then `nil or a {expected}` else `a {expected}`
        error(`kind '{tag}' method '{name}' must return {wanted}, but got {typeof(result)}`, 0)
    end
end

-- 사용자 정의 종류를 만든다 (Type.Kind). 내장 타입과 같은 구조지만 메서드의 반환값을 확인한다.
-- optionNames 를 주면 New 가 그 밖의 옵션을 거부한다 (주지 않으면 확인하지 않는다).
const function UserKind(tag: string, methods: KindMethods, optionNames: { string }?): Kind
    if type(tag) ~= "string" or tag == "" then
        error(`kind tag must be a non-empty string, but got {tag}`, 2)
    end
    if builtinTags[tag] then
        error(`kind tag '{tag}' is reserved for a built-in schema`, 2)
    end
    if type(methods) ~= "table" then
        error(`kind '{tag}' requires a table of methods`, 2)
    end
    for _, name in { "checkType", "luau", "format" } do
        if type((methods :: any)[name]) ~= "function" then
            error(`kind '{tag}' requires method '{name}'`, 2)
        end
    end
    for _, name in { "checkConstraints", "isNilable", "children" } do
        const method = (methods :: any)[name]
        if method ~= nil and type(method) ~= "function" then
            error(`kind '{tag}' method '{name}' must be a function`, 2)
        end
    end
    return define(tag, {
        checkType = checkedMethod(tag, "checkType", methods.checkType, "function", true),
        checkConstraints = if methods.checkConstraints
            then checkedMethod(tag, "checkConstraints", methods.checkConstraints, "function", true)
            else nil,
        luau = checkedMethod(tag, "luau", methods.luau, "string", false),
        format = checkedMethod(tag, "format", methods.format, "string", false),
        isNilable = if methods.isNilable
            then checkedMethod(tag, "isNilable", methods.isNilable, "boolean", false)
            else nil,
        children = if methods.children then checkedMethod(tag, "children", methods.children, "table", false) else nil,
    }, optionNames)
end

-- 종류와 데이터 필드로 스키마 인스턴스를 만든다. T 는 만들어질 스키마의 전체 타입이다 (New<<TNumber>>(...) 로 명시).
-- options 는 팩토리가 받은 옵션 테이블 그대로다: 공통 메타(id/title/description)를 옮겨 담고, 종류가 옵션 이름을
-- 선언했다면 모르는 옵션을 거부한다. 에러 레벨 3 은 팩토리를 부른 사용자 코드를 가리킨다.
-- 만든 인스턴스는 얼린다: 스키마는 만든 뒤 바꾸지 않는다는 전제(검사 순서 캐시 등)가 있고, 인스턴스에 메서드와 같은
-- 이름의 필드를 나중에 대입하면 그 메서드가 가려지기 때문이다 (agy regress4 HOLE-04)
const function New<T>(kind: Kind, options: SchemaOptions?, data: { [string]: any }): T
    const allowed = kind.options
    if options and allowed then
        for key in options :: any do
            if not allowed[key] then
                error(`unknown option '{tostring(key)}' for {kind.tag}`, 3)
            end
        end
    end
    -- 얼린 테이블을 받아도 동작하도록 복사한다 (아래에서 tag 등을 채운다)
    const fields: { [string]: any } = if table.isfrozen(data) then table.clone(data) else data
    for _, name in METHOD_NAMES do
        if fields[name] ~= nil then
            error(`schema field '{name}' of kind '{kind.tag}' shadows the method of the same name`, 2)
        end
    end
    fields.tag = kind.tag
    if options then
        fields.id = options.id
        fields.title = options.title
        fields.description = options.description
    end
    return table.freeze(setmetatable(fields, kind.meta)) :: any
end

const function isSchema(value: unknown): boolean
    return type(value) == "table" and kindMetas[getmetatable(value :: any)] == true
end

return {
    Kind = Kind,
    UserKind = UserKind,
    New = New,
    isSchema = isSchema,
}
