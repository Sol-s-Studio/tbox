--!strict

-- 스키마 종류(Kind)와 인스턴스 (docs/api-normalization.md).
--
-- 스키마 인스턴스는 tag 와 옵션을 데이터 필드로 가진 테이블이고, 동작은 종류마다 하나씩 있는 공유 메서드 테이블을
-- 메타테이블로 달아서 얻는다. 컨테이너는 안쪽 스키마의 메서드를 직접 부르므로 네임스페이스나 등록 절차가 없다.
-- tag 와 필드를 그대로 데이터로 두므로 tbox_squish 처럼 schema.tag 로 분기하는 쪽은 바뀌지 않는다.
-- Ref: docs/code-review-2026-10-05.md 결정 10

-- 검사 실패의 단계. 잎은 만들 때 정하고, 감싸는 실패는 안쪽(cause)의 것을 물려받는다 (docs/error-path-design.md).
-- 그래서 트리의 어느 노드를 보더라도 phase 가 있다 (맨 바깥에만 두면 같은 Failure 타입이 위치에 따라 모양이 달라진다)
export type Phase = "type" | "constraint"

-- 검사 실패 (docs/error-path-design.md "v2"). 실패한 자리까지 내려간 경로를 단계마다 한 노드로 남긴다.
-- 검사 메서드는 이 객체가 아니라 "부르면 이 객체를 만드는 함수"(LazyFailure)를 돌려준다. Union 이 분기를 시도하다
-- 실패하는 것은 정상 흐름이라, 거기서 객체나 문자열을 만들면 성공하는 검사도 비용을 낸다.
-- 검사한 값은 어떤 필드에도 넣지 않는다 (실패를 로그로 넘겨도 값이 새지 않도록)
export type Failure = {
    -- 이 실패가 가리키는 자리. 감싸기는 내려간 자리, 잎은 그 실패가 말하는 멤버(빠진 필드 이름, 배열의 빈 자리).
    -- 자리가 없으면 nil (Optional 의 감싸기, 기본형의 잎)
    read key: (string | number)?,
    -- Map 단계에서만: 키 자체가 틀렸나, 그 키의 값이 틀렸나
    read target: ("key" | "value")?,
    -- 안쪽 실패. 잎이면 nil
    read cause: Failure?,
    -- Union 타입 실패: 분기 순서대로의 실패
    read branches: { Failure }?,
    read phase: Phase,
    -- 각 스키마 테스트의 기대 문자열이 이 렌더링을 글자 단위로 고정한다
    --- Returns the full message: this step's header, inner messages indented below.
    ---
    --- `tostring(failure)` returns the same string. A Union type failure lists one `branch i:` line
    --- per member.
    message: (self: any) -> string,
    -- Union 타입 실패에서 멈추는 것은 어느 분기로 내려가야 할지 정할 수 없어서다
    --- Returns the keys from the outermost step down to the failed spot.
    ---
    --- For example `{ "tags", 2 }`. Only steps with a `key` add to it (Optional adds none).
    --- A missing required field or unknown field ends the path with its name. The path stops at a
    --- Union type failure.
    path: (self: any) -> { string | number },
    --- Returns the innermost failure, following `cause` to the end.
    ---
    --- A Union type failure has no `cause`, so it is its own leaf.
    leaf: (self: any) -> Failure,
}

-- 검사가 돌려주는 것. 부르면 실패 객체를 만든다 (부를 때마다 새로 만든다). 실패하는 단계마다 클로저 하나만 생기고,
-- 컨테이너는 안쪽 스키마의 함수를 자기 함수 안에서 부르므로 사용자가 부르기 전에는 어느 단계도 객체를 만들지 않는다
export type LazyFailure = () -> Failure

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
    --- Checks the type, then the constraints. This is the check to use in most code.
    ---
    --- Returns nil on success, otherwise a function that builds the `Failure` when called. Stops at the
    --- first failure found.
    check: (self: any, value: unknown) -> LazyFailure?,
    --- Checks only whether the value has this schema's type.
    ---
    --- Union picks its branch with this alone. Returns nil on success, otherwise a function that
    --- builds a `"type"` phase `Failure`.
    checkType: (self: any, value: unknown) -> LazyFailure?,
    --- Checks only the constraints (bounds, lengths, counts) of a value.
    ---
    --- The type is not checked again, so call it only on a value whose type check passed. Returns nil on
    --- success, otherwise a function that builds a `"constraint"` phase `Failure`.
    checkConstraints: (self: any, value: unknown) -> LazyFailure?,
    --- Returns true when `check(value)` succeeds.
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
    checkType: (self: any, value: any) -> LazyFailure?,
    checkConstraints: ((self: any, value: any) -> LazyFailure?)?,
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
-- 덕 타이핑은 tag 필드를 가진 아무 테이블이나 스키마로 오해해 검사 중에 내부 에러로 터진다
-- Ref: docs/code-review-2026-10-05.md agy adversary B-2
const kindMetas: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- 인스턴스의 데이터 필드는 __index 보다 먼저 보이므로, 메서드와 같은 이름의 필드가 있으면 그 메서드를 가린다
-- (예: Number 의 옛 옵션 format = "u8" 이 format() 을 가려 schema:format() 이 문자열을 호출하려다 터졌다)
const METHOD_NAMES = { "check", "checkType", "checkConstraints", "is", "luau", "format", "isNilable", "children" }

-- 들여쓰기. 감싸는 실패의 message() 가 안쪽 메시지를 이것으로 붙인다. util.luau 가 이 모듈을 require 하므로
-- 순환을 피해 여기 두고, Util.indent 는 이것을 그대로 가리킨다
--- Indents every line of `str` by two spaces.
const function indent(str: string): string
    return "  " .. string.gsub(str, "\n", "\n  ")
end

const failureMethods = {}
const failureMeta = table.freeze({
    __index = failureMethods,
    __tostring = function(self: any): string
        return self:message()
    end,
})

--- Returns true when `value` is a failure object.
---
--- The function a check returns is not a failure; call it to get one.
const function isFailure(value: unknown): boolean
    return type(value) == "table" and getmetatable(value :: any) == failureMeta
end

--- Returns the header with the inner messages indented below (`Failure.message`).
function failureMethods.message(self: any): string
    const header = self.text
    const cause = self.cause
    if cause then
        return `{header}\n{indent(cause:message())}`
    end
    const branches = self.branches
    if branches then
        const lines = table.create(#branches) :: { string }
        for index, branch in branches do
            lines[index] = `branch {index}: {branch:message()}`
        end
        return `{header}\n{indent(table.concat(lines, "\n"))}`
    end
    return header
end

--- Returns the keys from the outermost step to the failed spot (see `Failure.path`).
function failureMethods.path(self: any): { string | number }
    const result: { string | number } = {}
    local node = self
    -- Union 타입 실패(branches)는 어느 분기도 맞지 않았다는 뜻이라 그 아래로 이어지는 경로가 없다
    while node and node.branches == nil do
        if node.key ~= nil then
            table.insert(result, node.key)
        end
        node = node.cause
    end
    return result
end

--- Returns the innermost failure, following `cause` to the end (see `Failure.leaf`).
function failureMethods.leaf(self: any): Failure
    local node = self
    while node.cause do
        node = node.cause
    end
    return node
end

-- 생성자의 인자 확인. 생성자는 실패를 만드는 함수 안에서만 불리므로 이 비용은 핫패스(검사)에 없다.
-- error level 3 은 이 함수를 부른 생성자가 아니라 그 생성자를 부른 코드를 가리킨다
const function checkText(text: any)
    if type(text) ~= "string" then
        error(`failure message must be a string, but got {typeof(text)}`, 3)
    end
end
const function checkKey(key: any)
    const keyType = type(key)
    if key ~= nil and keyType ~= "string" and keyType ~= "number" then
        error(`failure key must be a string, a number or nil, but got {typeof(key)}`, 3)
    end
end

--- Creates a leaf failure of the `"type"` phase.
---
--- Call it inside the function that `checkType` returns, not in `checkType` itself. `message` is the
--- whole message. `key` is the member the failure is about (a missing field name, for example); when
--- given, it ends `path()`. Errors when `message` is not a string or `key` is not a string, number or nil.
const function TypeFailure(message: string, key: (string | number)?): Failure
    checkText(message)
    checkKey(key)
    return table.freeze(setmetatable({ phase = "type", text = message, key = key }, failureMeta)) :: any
end

--- Creates a leaf failure of the `"constraint"` phase.
---
--- Call it inside the function that `checkConstraints` returns. `message` and `key` work as in
--- `TypeFailure`, and the same argument errors apply.
const function ConstraintFailure(message: string, key: (string | number)?): Failure
    checkText(message)
    checkKey(key)
    return table.freeze(setmetatable({ phase = "constraint", text = message, key = key }, failureMeta)) :: any
end

--- Wraps an inner schema's failure as one step of a container's failure.
---
--- `key` is this step's path key (nil adds no step, as Optional does). `cause` is the inner failure:
--- call the inner check's function inside the function you return (`inner()`). `header` is this step's
--- one-line heading; `message()` appends the inner message indented below it, so do not concatenate it
--- yourself. The phase is inherited from `cause`. `target` (`"key"` or `"value"`) marks whether a map
--- key or its value failed. Errors when `cause` is not a failure or another argument has the wrong type.
const function WrapFailure(key: (string | number)?, cause: Failure, header: string, target: ("key" | "value")?): Failure
    if not isFailure(cause) then
        error(`wrapped failure cause must be a failure, but got {typeof(cause)}`, 2)
    end
    checkKey(key)
    if target ~= nil and target ~= "key" and target ~= "value" then
        error(`failure target must be "key", "value" or nil, but got {tostring(target)}`, 2)
    end
    checkText(header)

    return table.freeze(setmetatable({
        key = key,
        target = target,
        cause = cause,
        phase = cause.phase,
        text = header,
    }, failureMeta)) :: any
end

-- 제약 실패는 이것으로 감싸지 않는다: 타입 검사로 분기가 이미 정해졌으므로 그 분기의 실패를 그대로 돌려준다
--- Creates a Union type failure with one failure per member, in order (internal).
const function UnionFailure(branches: { Failure }, header: string): Failure
    return table.freeze(setmetatable({
        branches = table.freeze(branches),
        phase = "type",
        text = header,
    }, failureMeta)) :: any
end

const function noConstraint(): LazyFailure?
    return nil
end
const function cannotBeNil(): boolean
    return false
end
const function noChildren(): { any }
    return {}
end
-- 실패하는 쪽의 함수를 그대로 돌려주므로 이 단계에서 생기는 것은 없다
--- Runs `checkType`, then `checkConstraints`; returns nil or the first failure.
const function check(self: any, value: unknown): LazyFailure?
    const typeFailure = self:checkType(value)
    if typeFailure then
        return typeFailure
    end
    return self:checkConstraints(value)
end
--- Returns true when `check(value)` returns nil.
const function is(self: any, value: unknown): boolean
    return self:check(value) == nil
end

-- 내장 종류의 tag. 사용자 정의 종류가 같은 tag 를 쓰면 tag 로 분기하는 쪽(tbox_squish 등)이 내장 타입으로 오해한다
const builtinTags: { [string]: boolean } = {}

--- Builds a kind's method table and metatable; shared by `Kind` and `UserKind`.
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

-- optionNames 는 팩토리가 받는 옵션 이름 전부다: 오타나 사라진 옛 이름(`isFinite`, `fixedLength` 등)을 조용히
-- 무시하면 제약이 빠진 스키마가 만들어지므로 New 가 거부한다
-- Ref: docs/code-review-2026-10-05.md agy regress4 OPT-02
--- Defines a built-in kind (for `src/schema/*` only) and reserves its tag.
---
--- `optionNames` lists every option the factory accepts; `New` rejects any other option.
const function Kind(tag: string, methods: KindMethods, optionNames: { string }): Kind
    builtinTags[tag] = true
    return define(tag, methods, optionNames)
end

-- 사용자 메서드의 반환값을 확인하는 래퍼. 규약을 어긴 값은 조용히 통과하거나(checkType 이 false 를 돌려주면 모든 값이
-- 통과한다) 한참 뒤 엉뚱한 곳에서 터지므로, 돌려준 자리에서 바로 알린다.
-- 내장 종류에는 씌우지 않는다 (검사마다 함수 호출이 하나 더 생기므로).
-- Ref: docs/code-review-2026-10-05.md agy regress4 HOLE-01, HOLE-02
const function checkedMethod(tag: string, name: string, method: any, expected: string): any
    return function(self: any, value: any): any
        const result = method(self, value)
        if type(result) == expected then
            return result
        end
        error(`kind '{tag}' method '{name}' must return a {expected}, but got {typeof(result)}`, 0)
    end
end

-- 검사 메서드용. 반환값이 함수인지는 돌려준 자리에서 바로 보고(할당 없음), 그 함수가 실제로 실패 객체를 만드는지와
-- phase 가 메서드와 맞는지는 사용자가 그 함수를 부를 때 본다 (그래서 사용자 종류는 실패 단계당 클로저가 하나 더 생긴다).
-- phase 도 메서드와 맞아야 한다: checkType 이 ConstraintFailure 를 만들면 check() 결과의 phase 가 실제로 실패한 단계와
-- 달라진다. 내장 종류는 메서드마다 맞는 생성자를 쓰지만, 사용자 종류는 그것을 강제할 곳이 여기뿐이다
const function checkedFailureMethod(tag: string, name: string, method: any, phase: Phase): any
    return function(self: any, value: any): any
        const result = method(self, value)
        if result == nil then
            return nil
        end
        if type(result) ~= "function" then
            error(`kind '{tag}' method '{name}' must return nil or a failure function, but got {typeof(result)}`, 0)
        end
        -- 클로저 안에서는 위 좁히기가 풀리므로 좁혀진 지역으로 받는다 (luau-kb unions-singletons)
        const make: () -> any = result
        return function(): Failure
            const failure = make()
            if not isFailure(failure) then
                error(
                    `kind '{tag}' method '{name}' failure function must return a failure, but got {typeof(failure)}`,
                    0
                )
            end
            if failure.phase ~= phase then
                error(
                    `kind '{tag}' method '{name}' must return a {phase} failure, but got a {tostring(failure.phase)} failure`,
                    0
                )
            end
            return failure
        end
    end
end

--- Defines a custom schema kind; create schemas of it with `Type.New`.
---
--- `methods` must have `checkType`, `luau` and `format`. `checkConstraints`, `isNilable` and `children`
--- are optional (defaults: no constraints, does not accept nil, no inner schemas). A check method
--- returns nil on success, otherwise a function that builds the failure with `Type.TypeFailure`
--- (in `checkType`) or `Type.ConstraintFailure` (in `checkConstraints`). A method that breaks this
--- contract errors where it returns; a failure of the wrong phase errors when its function is called.
--- With `optionNames`, `Type.New` rejects any other option besides `id`, `title` and `description`.
--- Errors when `tag` is empty or belongs to a built-in schema, or a method is missing or not a function.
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
        checkType = checkedFailureMethod(tag, "checkType", methods.checkType, "type"),
        checkConstraints = if methods.checkConstraints
            then checkedFailureMethod(tag, "checkConstraints", methods.checkConstraints, "constraint")
            else nil,
        luau = checkedMethod(tag, "luau", methods.luau, "string"),
        format = checkedMethod(tag, "format", methods.format, "string"),
        isNilable = if methods.isNilable then checkedMethod(tag, "isNilable", methods.isNilable, "boolean") else nil,
        children = if methods.children then checkedMethod(tag, "children", methods.children, "table") else nil,
    }, optionNames)
end

-- 모르는 옵션의 에러 레벨 3 은 팩토리를 부른 사용자 코드를 가리킨다.
-- 만든 인스턴스는 얼린다: 스키마는 만든 뒤 바꾸지 않는다는 전제(검사 순서 캐시 등)가 있고, 인스턴스에 메서드와 같은
-- 이름의 필드를 나중에 대입하면 그 메서드가 가려지기 때문이다
-- Ref: docs/code-review-2026-10-05.md agy regress4 HOLE-04
--- Creates a frozen schema instance of `kind` from its data fields.
---
--- Pass the full schema type as the explicit type argument (for example `Type.Schema<number>`).
--- `options` is the options table your factory received: `id`, `title` and `description` are copied
--- onto the schema, and when the kind declared option names any other key is an error reported at your
--- factory's caller. `data` itself becomes the schema (a frozen `data` is copied first). Errors when a
--- data field has a method's name (`check`, `format` and the like), since it would hide that method.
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

--- Returns true when `value` is a schema instance created through a kind.
---
--- A plain table with a `tag` field is not a schema.
const function isSchema(value: unknown): boolean
    return type(value) == "table" and kindMetas[getmetatable(value :: any)] == true
end

return {
    Kind = Kind,
    UserKind = UserKind,
    New = New,
    isSchema = isSchema,
    TypeFailure = TypeFailure,
    ConstraintFailure = ConstraintFailure,
    WrapFailure = WrapFailure,
    UnionFailure = UnionFailure,
    isFailure = isFailure,
    indent = indent,
}
