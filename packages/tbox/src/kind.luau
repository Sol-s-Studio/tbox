--!strict

-- 스키마 종류(Kind)와 인스턴스 (리뷰 문서 결정 10, docs/api-normalization.md).
--
-- 스키마 인스턴스는 tag 와 옵션을 데이터 필드로 가진 테이블이고, 동작은 종류마다 하나씩 있는 공유 메서드 테이블을
-- 메타테이블로 달아서 얻는다. 컨테이너는 안쪽 스키마의 메서드를 직접 부르므로 네임스페이스나 등록 절차가 없다.
-- tag 와 필드를 그대로 데이터로 두므로 tbox_squish 처럼 schema.tag 로 분기하는 쪽은 바뀌지 않는다.

const Base = require("./base")

-- 검사 실패. 메시지를 만드는 클로저라서 성공 경로(특히 Union 이 분기를 시도할 때)에서는 문자열을 만들지 않는다
export type Failure = () -> string

-- 모든 스키마가 따르는 인터페이스.
-- 메서드의 self 는 any 로 둔다: 자기 자신을 참조하는 메서드 시그니처는 new solver 에서 다른 불일치를 놓치게 만든다
-- (docs/redesign-precedents.md). __inner 는 정적 타입 전용이고 런타임에는 없다. read 라서 T 에 대해 공변이다.
export type Schema<T> = {
    read __inner: T,
    tag: string,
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
    canBeNil: (self: any) -> boolean,
    -- 안쪽 스키마 목록. 없으면 빈 배열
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
    canBeNil: ((self: any) -> boolean)?,
    children: ((self: any) -> { any })?,
}
export type Kind = {
    read tag: string,
    read meta: any,
}

-- 스키마 판정. 덕 타이핑(typeof(v.tag) == "string") 대신 Kind 가 만든 메타테이블인지 본다 (quad 의 Brand 방식).
-- 덕 타이핑은 tag 필드를 가진 아무 테이블이나 스키마로 오해해 검사 중에 내부 에러로 터졌다 (agy adversary B-2)
const kindMetas: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- 인스턴스의 데이터 필드는 __index 보다 먼저 보이므로, 메서드와 같은 이름의 필드가 있으면 그 메서드를 가린다
-- (예: Number 의 옛 옵션 format = "u8" 이 format() 을 가려 schema:format() 이 문자열을 호출하려다 터졌다)
const METHOD_NAMES = { "check", "checkType", "checkConstraints", "is", "luau", "format", "canBeNil", "children" }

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

-- 새 종류를 정의한다. 내장 타입도 사용자 정의 타입도 이 함수 하나로 만든다
const function Kind(tag: string, methods: KindMethods): Kind
    if type(tag) ~= "string" or tag == "" then
        error(`kind tag must be a non-empty string, but got {tag}`, 2)
    end
    for _, name in { "checkType", "luau", "format" } do
        if type((methods :: any)[name]) ~= "function" then
            error(`kind '{tag}' requires method '{name}'`, 2)
        end
    end
    const index = table.freeze({
        check = check,
        checkType = methods.checkType,
        checkConstraints = methods.checkConstraints or noConstraint,
        is = is,
        luau = methods.luau,
        format = methods.format,
        canBeNil = methods.canBeNil or cannotBeNil,
        children = methods.children or noChildren,
    })
    const meta = table.freeze({
        __index = index,
        __tostring = methods.format,
    })
    kindMetas[meta] = true
    return table.freeze({ tag = tag, meta = meta })
end

-- 종류와 데이터 필드로 스키마 인스턴스를 만든다. T 는 만들어질 스키마의 전체 타입이다 (New<<TNumber>>(...) 로 명시).
-- options 의 공통 메타(id/title/description)를 옮겨 담는다
const function New<T>(kind: Kind, options: SchemaOptions?, data: { [string]: any }): T
    for _, name in METHOD_NAMES do
        if data[name] ~= nil then
            error(`schema field '{name}' of kind '{kind.tag}' shadows the method of the same name`, 2)
        end
    end
    data.tag = kind.tag
    if options then
        data.id = options.id
        data.title = options.title
        data.description = options.description
    end
    return setmetatable(data, kind.meta) :: any
end

const function isSchema(value: unknown): boolean
    return type(value) == "table" and kindMetas[getmetatable(value :: any)] == true
end

-- 이식 기간 전용: 아직 네임스페이스(registry)로 재귀하는 컨테이너가 메서드를 가진 스키마를 처리할 수 있도록, Kind 를
-- TypeDef 모양으로 감싼다. 컨테이너가 모두 메서드 구조로 옮겨지면 registry, base 와 함께 지운다
const function toTypeDef<FactoryFunction>(kind: Kind, factory: FactoryFunction): Base.TypeDef<FactoryFunction>
    return Base.TypeDefFactory(kind.tag, factory, {
        runtimeTypeChecker = function(schema: any, value: any)
            return schema:checkType(value)
        end,
        runtimeConstraintChecker = function(schema: any, value: any)
            return schema:checkConstraints(value)
        end,
        luauBuilder = function(schema: any)
            return schema:luau()
        end,
        formatter = function(schema: any)
            return schema:format()
        end,
        canBeNil = function(schema: any)
            return schema:canBeNil()
        end,
        inspectInner = function(schema: any)
            const children = schema:children()
            return if #children > 0 then children else nil
        end,
    })
end

return {
    Kind = Kind,
    New = New,
    isSchema = isSchema,
    toTypeDef = toTypeDef,
}
