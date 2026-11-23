--!strict

const Kind = require("../../kind")
const Types = require("../../types")
const Util = require("../../util")

export type TObjectProps = { props: { [string]: Kind.Schema<any> }, allowUnknownProps: boolean? }
export type TObject<Props> = TObjectProps & Kind.Schema<Types.TObjectPropsFlatten<Props>> & Types.NamedType<"Object">
export type TObjectOptions = Types.Merge<{
    allowUnknownProps: boolean?,
}, Kind.SchemaOptions>

-- props 의 키를 정렬해서 돌려준다. props 는 해시 테이블이라 순회 순서가 선언 순서와 무관하고, Luau 구현
-- (버전, Roblox 와 CLI)에 따라서도 달라질 수 있다. 그대로 순회하면 같은 스키마가 환경마다 다른 문자열을
-- 내므로, 문자열화할 때는 항상 이 순서를 쓴다. (테이블 생성자는 선언 순서를 남기지 않으므로 정렬뿐이다)
const function sortedKeys(props: { [string]: Kind.Schema<any> }): { string }
    const keys: { string } = {}
    for key in props do
        table.insert(keys, key)
    end
    -- 정적 타입은 문자열 키만 허용하지만 any 로 숫자 키가 섞여 들어올 수 있다. 기본 비교(<)는 문자열과 숫자를
    -- 비교하지 못해 에러를 던지는데, formatter 는 에러 메시지 클로저 안에서도 불리므로 여기서 터지면 안 된다
    table.sort(keys, function(a: any, b: any): boolean
        return tostring(a) < tostring(b)
    end)
    return keys
end

-- 타입 검사에서 프로퍼티를 볼 순서. 단순한 스키마(Singleton, 기본형 등)를 먼저, 컨테이너를 나중에 본다.
-- Union 은 분기마다 타입 검사를 돌려 고르는데, 판별용 필드(예: kind = Singleton("buy"))를 깊은 하위 트리보다 먼저
-- 보면 맞지 않는 분기가 바로 탈락한다. 입력값의 키 순서(해시 순서)를 따르면 깊은 하위 트리를 먼저 검사할
-- 수 있어서, 이런 Union 을 중첩하면 비용이 깊이에 대해 지수적으로 늘어난다. 같은 그룹 안에서는 키
-- 이름순이라, 여러 필드가 틀렸을 때 어느 것을 보고할지도 결정적이다.
-- 스키마는 만든 뒤 바꾸지 않는다는 전제로 props 테이블마다 한 번만 계산해 약한 참조 캐시에 둔다.
-- Ref: docs/code-review-2026-10-05.md A1-10
const checkOrderCache: { [any]: { string } } = setmetatable({}, { __mode = "k" }) :: any
const function checkOrder(props: { [string]: Kind.Schema<any> }): { string }
    const cached = checkOrderCache[props]
    if cached then
        return cached
    end
    const order: { string } = {}
    const nested: { string } = {}
    for _, key in sortedKeys(props) do
        -- 안쪽 스키마가 있는 것을 컨테이너로 본다. 내장 tag 목록으로 판단하면 사용자 정의 컨테이너가 단순한 필드로
        -- 분류되어 판별용 필드보다 먼저 검사된다
        -- Ref: docs/code-review-2026-10-05.md agy regress4 REG-03
        table.insert(if next(props[key]:children()) ~= nil then nested else order, key)
    end
    table.move(nested, 1, #nested, #order + 1, order)
    checkOrderCache[props] = order
    return order
end

const function luauBuilder(schema: TObject<any>): string
    const items: { string } = {}
    for _, key in sortedKeys(schema.props) do
        -- Luau 는 테이블 타입의 프로퍼티 이름에 NUL 을 허용하지 않는다 (이스케이프해도 거부되며, 값 테이블이나
        -- 문자열 싱글톤 타입에서는 허용된다). 표현할 방법이 없으므로 파싱되지 않는 타입을 내보내는 대신 알린다.
        if string.find(key, "\0", 1, true) then
            error(
                `object property name '{Util.escapeLuauString(key)}' contains a NUL character and cannot be expressed as a luau type`
            )
        end
        const ident = if Util.isValidIdent(key) then key else `["{Util.escapeLuauString(key)}"]`
        table.insert(items, `{ident}: {schema.props[key]:luau()}`)
    end

    if #items == 0 then
        return "{}"
    end
    return `\{ {table.concat(items, ", ")} }`
end

const function formatter(schema: TObject<any>): string
    const items: { string } = {}
    for _, key in sortedKeys(schema.props) do
        const ident = if Util.isValidIdent(key) then key else `["{Util.escapeLuauString(key)}"]`
        table.insert(items, `{ident}: {schema.props[key]:format()}`)
    end

    if #items == 0 then
        return "TObject<{}>"
    end
    return `TObject<\{ {table.concat(items, ", ")} }>`
end

const function runtimeTypeChecker(schema: TObject<any>, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "table" then
        return function()
            -- Merge 도 이 검사기를 그대로 쓰므로, 이 파일의 formatter(TObject<...>) 대신 스키마 자기 태그의 format 을 쓴다
            return Kind.TypeFailure(`table expected for {schema:format()}, but got {ty}`)
        end
    end

    -- 입력의 메타테이블(__iter/__len/__index)은 무시하고 실제 필드만 본다. 일반화 반복과 # 는 메타메서드를 따르므로,
    -- 메타테이블이 있는 테이블이 내용을 거짓으로 보고하거나 검증 중에 임의 코드를 실행할 수 있다.
    -- Ref: docs/code-review-2026-10-05.md A2-03

    -- 1) 입력의 키만 먼저 훑는다 (재귀 없음, 싸다)
    for key: any in next, value do
        if typeof(key) ~= "string" then
            -- 실패가 가리키는 자리는 그 키다. 숫자면 경로에 남기고, 그 밖(테이블 등)은 경로로 표현할 수 없어 nil 로 둔다.
            -- 테이블 같은 키의 표시는 tostring 이 바뀔 수 있어 검사 시점에 만든다 (원시 키는 함수 안에서)
            const pathKey = if typeof(key) == "number" then key else nil
            const shown = Util.describeKeyNow(key)
            return function()
                return Kind.TypeFailure(
                    `object keys must be strings, but got key {shown or Util.describeKey(key)}`,
                    pathKey
                )
            end
        end
        -- 모르는 필드를 허용하느냐는 "필드가 더 많은 객체도 이 타입으로 볼 것인가"(공변성)의 문제라서 제약이
        -- 아니라 타입의 일부다. 이것을 제약 단계에서 거부하면, Union 이 타입 검사로만 분기를 고르는 탓에
        -- 필드가 더 적은 앞쪽 Object 분기가 항상 선택되고 제약에서 실패해 뒤쪽의 맞는 분기에 닿지 못한다.
        -- 확장된 객체를 이 타입으로 받으려면 allowUnknownProps 를 켠다.
        if schema.props[key] == nil and not schema.allowUnknownProps then
            return function()
                return Kind.TypeFailure(`object property '{Util.escapeLuauString(key)}' is not allowed`, key)
            end
        end
    end

    -- 2) 스키마의 프로퍼티를 정해진 순서(단순한 것 먼저, checkOrder 참고)로 검사한다
    for _, key in checkOrder(schema.props) do
        const innerSchema = schema.props[key]
        const innerValue = rawget(value, key)
        if innerValue == nil then
            if not innerSchema:isNilable() then
                -- 빠진 필드는 잎이지만 그 필드를 가리키므로 key 를 둔다 (경로가 user 가 아니라 user.name 으로 끝난다)
                return function()
                    return Kind.TypeFailure(`required object property '{Util.escapeLuauString(key)}' is missing`, key)
                end
            end
        else
            const check = innerSchema:checkType(innerValue)
            if check then
                return function()
                    return Kind.WrapFailure(
                        key,
                        check(),
                        `object property '{Util.escapeLuauString(key)}' type check failed.`
                    )
                end
            end
        end
    end

    return nil
end

const function runtimeConstraintChecker(schema: TObject<any>, value: any): Kind.LazyFailure?
    for key: any, innerValue: any in next, value do
        const valueSchema = schema.props[key]
        if not valueSchema then
            -- 모르는 필드의 허용 여부는 타입 검사에서 이미 판단했다. 대응하는 스키마가 없으므로 제약 검사 대상도 아니다
            continue
        end

        const check = valueSchema:checkConstraints(innerValue)
        if check then
            return function()
                return Kind.WrapFailure(
                    key,
                    check(),
                    `object property '{Util.escapeLuauString(key)}' constraint check failed.`
                )
            end
        end
    end

    return nil
end

const function inspectInner(schema: TObject<any>): { Kind.Schema<any> }
    const innerSchemas: { Kind.Schema<any> } = {}

    for _, inner in schema.props do
        table.insert(innerSchemas, inner)
    end

    return innerSchemas
end

const ObjectKind = Kind.Kind("Object", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
    children = inspectInner,
}, { "allowUnknownProps" })

-- props 를 { [string]: TSchema } & Props 로 받으면 new solver 가 옵션 테이블 리터럴의 타입을 TObjectOptions 로
-- 맞추지 못해 `Type.Object(props, { allowUnknownProps = true })` 가 타입 에러가 된다. 그래서 Props 를
-- 그대로 받는다. 스키마가 아닌 값을 넣으면 그 필드의 Static 이 never 가 되어 사용하는 쪽에서 드러난다.
-- Ref: docs/code-review-2026-10-05.md A3-02
--- Creates a schema for a table with the given string-keyed fields.
---
--- `props` maps each field name to its schema; a field whose schema accepts nil (`Optional`) may be
--- absent. An unknown field is a type failure unless `allowUnknownProps = true`, which lets it through
--- untouched in the value. A missing required field or unknown field fails at that field's name.
--- `props` is kept by reference, so do not change it afterwards. Errors at construction when `props`
--- is not a table, has a non-string key, or has a value that is not a schema.
const function Object<Props>(props: Props, options: TObjectOptions?): TObject<Props>
    options = options or ({} :: TObjectOptions)
    -- 필드 값이 스키마가 아니면(예: Union/Merge 의 인자 묶음인 Type.Pack 을 튜플 스키마로 오해해 넣은 경우) 검사할 때
    -- "type schema 'nil' does not exist" 같은 내부 에러로 터지므로 만드는 시점에 알린다
    -- Ref: docs/code-review-2026-10-05.md agy adversary B-2
    if typeof(props) ~= "table" then
        error(`object props must be a table, but got {typeof(props)}`, 2)
    end
    for key, member in props :: any do
        -- 값의 키는 문자열만 허용되므로(타입 검사가 비문자열 키를 거부) 문자열이 아닌 키의 필드는 영원히 만족시킬 수 없다
        if typeof(key) ~= "string" then
            error(`object property keys must be strings, but got key {Util.describeKey(key)}`, 2)
        end
        if not Kind.isSchema(member) then
            error(`object property {Util.describeKey(key)} is not a schema`, 2)
        end
    end
    return Kind.New<<TObject<Props>>>(ObjectKind, options, {
        props = props,
        allowUnknownProps = options.allowUnknownProps,
    })
end

return table.freeze({ factory = Object, kind = ObjectKind })
