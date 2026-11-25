tbox 는 시리얼라이징이나 디시리얼라이징에 아무 영향을 미치지 않는 Luau 스키마 라이브러리입니다. 스키마 하나로
정적 타입(`Type.Static`), 런타임 타입 검사, 런타임 제약 검사, 타입 문자열화(`schema:luau()`/`schema:format()`)를 얻습니다.
값을 바꾸거나 기본값을 채우지 않으므로 입력과 출력의 타입이 항상 같습니다.

## 빠른 시작

```luau
local Type = require(path.to.tbox)

local Item = Type.Object({
    id = Type.Number({ min = 1, multipleOf = 1 }),
    name = Type.String({ minBytes = 1, maxBytes = 32 }),
    tags = Type.Optional(Type.Array(Type.String(), { maxItems = 8 })),
    -- Union/Merge 는 Type.Pack 로 멤버를 넘깁니다. 마지막 인자는 괄호로 감싸야 정적 타입이 풀립니다
    kind = Type.Union(Type.Pack(Type.Singleton("weapon" :: "weapon"), (Type.Singleton("armor" :: "armor")))),
})

type Item = Type.Static<typeof(Item)>

-- check 는 타입 검사 → 제약 검사 순서로 돌립니다. 실패하면 "부르면 실패 객체(Type.Failure)를 만드는 함수"가,
-- 성공하면 nil 이 돌아옵니다
local function validate(value: unknown): Item?
    local fail = Item:check(value)
    if fail then
        warn(fail():message())
        return nil
    end
    return value :: Item
end

validate({ id = 0, name = "sword", kind = "weapon" })
-- object property 'id' constraint check failed.
--   number too small. minimum allowed value is 1

print(Item:luau())
-- { id: number, kind: ("weapon") | ("armor"), name: string, tags: ({string})? }
```

- 모든 스키마는 같은 메서드를 가집니다: `check(v)` (타입 → 제약), `checkType(v)`, `checkConstraints(v)`, `is(v)` (불리언),
  `luau()`, `format()` (`tostring(schema)` 도 같음), `isNilable()`, `children()`.
- **타입 검사**(`checkType`)는 "이 값이 이 타입인가"(Union 이 분기를 고를 때도 이것만 씁니다), **제약 검사**
  (`checkConstraints`)는 min/max/길이처럼 타입이 맞은 뒤에 보는 조건입니다. 제약 검사만 따로 부를 땐 타입 검사를 통과한
  값에만 돌리세요. 보통은 둘을 순서대로 도는 `check` 를 쓰면 됩니다.
- Union 은 타입 검사만으로 분기를 고르므로, 타입이 같고 제약만 다른 분기(`Number({ max = 10 })` 와
  `Number({ min = 11 })`)는 뒤쪽이 선택되지 않습니다. 분기는 타입(예: Singleton 태그)으로 구별하세요.
- `Object` 는 기본적으로 모르는 필드를 거부합니다. 필드가 더 많은 객체도 받으려면 `allowUnknownProps = true` 를 줍니다.
- 모순된 옵션(`min > max` 등)과 모르는 옵션(오타 등)은 스키마를 만드는 시점에 에러가 납니다.
- 스키마는 만든 뒤 바꾸지 마세요. 자기 자신을 참조하는 재귀 스키마는 지원하지 않습니다.

### 실패 다루기

검사가 실패하면 `Type.LazyFailure` (`() -> Type.Failure`) 가 돌아옵니다. 부르면 실패 객체를 만듭니다. 검사 자체는 실패하는
단계마다 클로저 하나만 만들고 실패 객체는 만들지 않습니다: Union 이 분기를 시도하다 거부하는 것은 정상 흐름이라, 거기서 객체나
문자열을 만들면 성공하는 검사까지 비용을 내기 때문입니다. 실패 객체는 컨테이너를 한 단계 내려갈 때마다 노드가 하나씩 생기는
트리입니다.

```luau
local fail = Item:check({ id = 1, name = "sword", kind = "weapon", tags = { "a", 1 } })
if fail then
    local failure = fail()     -- 여기서 실패 객체를 만든다 (부를 때마다 새로)
    print(failure:message())   -- 들여쓰기된 전체 메시지 (tostring(failure) 도 같음)
    print(failure:path())      -- { "tags", 2 }: 실패한 자리까지 내려간 키, 바깥부터
    print(failure.phase)       -- "type" 또는 "constraint"
    print(failure:leaf():message()) -- string expected, but got number
end
```

- `path()` 의 키는 Object 필드 이름과 Array 인덱스, Map 의 키입니다. 잎도 자리를 가리킬 수 있어서, 빠진 필수 필드와 허용되지
  않은 필드는 그 필드 이름이, 배열의 빈 자리는 그 번호가 경로의 끝입니다 (`{ user = { age = 1 } }` 의 경로는 `{ "user", "name" }`).
  Map 키가 문자열, 숫자가 아니면 `tostring` 한 값이 들어가고, Map 단계에는 `target` (`"key"` 면 키 자체가, `"value"` 면 그 키의 값이
  틀림)이 있습니다. Optional 은 경로에 단계를 더하지 않습니다.
- Union 의 **타입 실패**는 "어느 분기도 맞지 않음"이라 경로가 거기서 멈추고, 그 노드의 `branches` 에 분기 순서대로의 실패가
  있습니다. **제약 실패**는 타입 검사로 이미 분기가 정해졌으므로 그 분기 안으로 경로가 이어집니다.
- `phase` 는 모든 노드에 있습니다. 잎은 만들 때 정해지고, 감싸는 단계는 안쪽 실패의 것을 물려받습니다.
- 검사한 값은 실패의 어떤 필드에도 들어가지 않습니다 (메시지 문자열에는 지금처럼 값이 보일 수 있습니다). 여러 실패를 한 번에
  모으지 않고, 처음 찾은 하나만 돌려줍니다.
- 실패 객체는 얼려 있습니다. 실패 객체인지는 `Type.isFailure(value)` 로 판별합니다 (검사가 돌려준 함수는 실패 객체가 아닙니다).

### Roblox 데이터타입

`Type.Vector3()`, `Type.CFrame()`, `Type.Color3()` 등 17개 Roblox 타입이 있습니다 (옵션 목록은 `RobloxApi.md` 의
"구현된 옵션"). `Instance` 와 `EnumItem` 은 정적 타입을 **명시적 타입 인자**로 받습니다. 빼면 런타임 검사는
되지만 `Type.Static` 이 `unknown` 이 됩니다 (`EnumItem` 은 `allowedItems` 를 주면 거기서 항목 타입이 추론됩니다).
`EnumItem` 의 첫 인자는 `Enum`, `allowedItems` 는 그 Enum 의 항목만 정적으로 받습니다.

```luau
local Target = Type.Instance<<BasePart>>("BasePart")
local Material = Type.EnumItem<<Enum.Material>>(Enum.Material, { allowedItems = { Enum.Material.Plastic, Enum.Material.Wood } })
```

### 자주 묻는 표현

- **빈 칸이 있는 인벤토리**: 배열은 구멍을 허용하지 않습니다 (`Array(Optional(X))` 는 만들 때 에러). 칸 번호를 키로 하는
  Map 을 쓰세요: `Type.Map(Type.Number({ min = 1, max = 10, multipleOf = 1 }), Item, { maxItems = 10 })`.
- **일부 필드만 보내는 수정 요청(patch)**: `Type.Partial(Item)` 은 Object/Merge 의 모든 필드를 선택으로 바꾼 새 Object 를
  만듭니다 (원본은 그대로). 꼭 필요한 필드와 합치려면 Partial 을 **앞에** 두세요: `Type.Merge(Type.Pack(Type.Partial(Item), (Type.Object({ id = ... }))))`.
  같은 키는 뒤 구성 요소가 이기므로, 순서를 바꾸면 Partial 의 선택 `id` 가 이겨 `id` 가 빠져도 통과합니다.
- **숫자 고정값**: `Type.Singleton(1)` 은 런타임에 정확히 1 만 받지만, Luau 에 숫자 리터럴 타입이 없어 정적 타입은 `number` 입니다.

### 원격(RemoteEvent) 페이로드를 검증할 때

- 숫자의 `min`/`max` 는 수학적 정의역이라 `Type.Number({ min = 0 })` 는 `math.huge` 도 받습니다. 유한한 수만 받으려면
  `notInf = true` 를 함께 주세요 (NaN 까지 막으려면 `notNan = true` 도). `-0` 도 받습니다 (`-0 == 0`).
- `allowUnknownProps = true` 인 Object 는 정의하지 않은 필드가 **값에 그대로 남은 채** 통과합니다 (정적 타입에는 없음).
  검증한 값을 그대로 다른 테이블에 병합하지 말고 필요한 필드만 꺼내 쓰세요.
- `Type.String()` 은 NUL 등 임의의 바이트를 받습니다. 사용자 텍스트라면 `validUtf8Only` 와 길이 제한을 함께 두세요. `minBytes`/
  `maxBytes` 는 바이트, `minUtf8Chars`/`maxUtf8Chars` 는 `utf8.len` 의 UTF-8 문자(코드포인트) 수(보이는 글자 수가 아니고 잘못된 UTF-8 은 거부)이고, `pattern` 은 앵커 없는 Lua
  패턴입니다 (`"^[%a_][%w_]*$"` 처럼 `^`/`$` 를 직접 붙이세요).
- 개수 제한(`maxItems`)은 제약 검사라서 타입 검사가 먼저 모든 항목을 봅니다. 아주 큰 테이블이 올 수 있으면 검사 전에
  크기를 확인하세요.

### 사용자 정의 타입

`Type.Kind` 로 종류를 정의하고 `Type.New<<T>>(kind, options, data)` 로 인스턴스를 만듭니다. 내장 타입도 같은 방법으로
만들어져 있고, 등록 절차 없이 Object/Array/Union 등 어떤 컨테이너 안에서도 그대로 동작합니다.

```luau
local EvenKind = Type.Kind("Even", {
    checkType = function(_self, value)
        if type(value) ~= "number" or value % 2 ~= 0 then
            -- 실패 객체를 만드는 함수를 돌려줍니다. 생성자는 그 함수 안에서 부릅니다
            return function()
                return Type.TypeFailure(`even number expected, but got {value}`)
            end
        end
        return nil
    end,
    luau = function()
        return "number"
    end,
    format = function()
        return "TEven"
    end,
    -- checkConstraints / isNilable / children 은 선택 (기본: 제약 없음, nil 불가, 자식 없음)
})

local function Even(options: Type.SchemaOptions?): Type.Schema<number>
    return Type.New<<Type.Schema<number>>>(EvenKind, options, {})
end

local Pair = Type.Array(Even(), { maxItems = 2 })
Pair:check({ 2, 3 }) -- array element type check failed at index 2. even number expected, but got 3
```

- 데이터 필드(`data`)에 메서드와 같은 이름(`check`, `format` 등)을 쓰면 그 메서드를 가리므로 `New` 가 거부합니다.
- 메서드가 규약과 다른 값을 돌려주면(`checkType` 이 `false` 나 실패 객체를 바로 돌려주는 등) 그 자리에서 에러가 납니다. 실패는
  반드시 **실패 객체를 만드는 함수**로, 성공은 `nil` 로 돌려주세요. 그 함수 안에서 `checkType` 은 `Type.TypeFailure(message, key?)`,
  `checkConstraints` 는 `Type.ConstraintFailure(message, key?)` 로 객체를 만듭니다. 메서드와 phase 가 맞는 실패를 만드는지는
  그 함수를 부를 때 확인됩니다. 함수는 나중에 불리므로 바뀔 수 있는 값(테이블 내용, Instance 의 `Name`)은 검사할 때 지역 변수로
  뽑아 두세요. `key` 는 그 실패가 말하는 멤버(빠진 필드 이름 등)로, 있으면 `path()` 에 들어갑니다.
- 안쪽 스키마를 가진 종류는 안쪽 스키마가 돌려준 함수를 **자기 함수 안에서 불러** `Type.WrapFailure(key, cause, header, target?)`
  로 감쌉니다. `key` 는 경로에 남을 자리(`nil` 이면 남지 않음), `header` 는 이 단계의 머리말 한 줄이고 `message()` 가 안쪽 메시지를
  들여 붙입니다. `phase` 는 `cause` 의 것을 물려받습니다.

  ```luau
  checkType = function(self, value)
      local inner = self.inner:checkType(value.content)
      if inner then
          return function()
              return Type.WrapFailure("content", inner(), "box content type check failed.")
          end
      end
      return nil
  end,
  ```
- `Type.Kind(tag, methods, { "옵션이름", ... })` 처럼 옵션 이름을 주면 `New` 가 그 밖의 옵션을 거부합니다.
  내장 타입의 tag(`"Number"` 등)는 쓸 수 없습니다.
- 스키마 인스턴스는 얼려 있습니다. 만든 뒤에는 바꿀 수 없습니다.
- 스키마인지는 `Type.isSchema(value)` 로 판별합니다. `tag` 필드를 가진 평범한 테이블은 스키마가 아닙니다.
- `Type.Merge` 는 Object/Merge(그리고 결과가 Object 인 `Partial`)만 합칩니다. 사용자 종류는 런타임도 정적 타입도 거부됩니다.
  합칠 필드는 Object 로 두고, 사용자 종류는 합친 결과를 안쪽 스키마로 감싸는 쪽에 두세요.

## Code styles

### 왜 타입 명에 TString 과 같이 T 를 접두사로 사용하나요?

이 라이브러리는 타입에 관한 라이브러리로써, 데이터 컨테이너 또는 타입클래스와는 연관이 없습니다. 허나 `Array`, `String` 과 같이 타입을 작명하게 될 경우, 일부 사용자 정의 함수 시그니처로써 이것이 타입에 관한 것인지 알 수 없게 됩니다. 따라서 모호함을 해결하고자 `TArray`, `TString` 과 같은 작명을 사용합니다.

### 일부 함수 명은 왜 파스칼 케이스입니까?

팩토리 함수와 생성자 함수에 대해서 파스칼 케이스를 사용합니다.

## Why x is not exist?

### Default 없는 이유?

따로 시리얼라이저를 강제하는 라이브러리가 아니기 때문에 input 타입과 output 타입이 달라질 수 없습니다. 따라서 `TDefault<TString>` 이 있다면 input 은 `string?` 의 루아 타입을 가지지만, output 은 `string` 의 타입을 가져 문제가 발생합니다. 또한 Default 내의 값은 항상 복사되지 않으면 부작용이 발생하는 등 많은 문제가 있으므로, default 는 구현하지 않습니다.

### Never 없는 이유?

말 그대로, 타입체킹이 불가능한 타입이므로 존재하지 않습니다. never 는 어떤 타입에 대해서도 타입체킹에 실패합니다. 런타임에서 never 타입을 만족하는 nil을 포함한 어떠한 값도 존재하지 않으므로 항상 타입체킹에 실패합니다. 이는 의도된 동작이 아니므로 구현되지 않습니다.

```typescript
const test: never = 1
```

### Intersect 없는 이유?

루아우의 교집합은 heterogeneous 한 primitive 에 또한 수행될 수 있으며 이는 의도되지 않은 문제를 발생시킵니다. Typescript 의 경우

```typescript
type a = number & string
// A is never
```

와 같이 존재 불가 타입을 처리하지만, luau 의 교집합은 처리 불가 타입에 대해 있는 그대로 Intersect 를 반환합니다.

이는 실제로 never 와 같으며 존재할 수 없는 타입이므로 TBox 에선 존재해선 안됩니다. 따라서 해당 문제를 해결하기 위해 오직 `TObject` 에 대해서만 합집합(필드의 합집합 — 값의 타입으로는 교집합) 생성을 가능케 합니다. `TMerge` 를 확인하세요.

