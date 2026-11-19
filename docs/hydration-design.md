# 스키마 hydrate 설계 (종이 설계, 2026-10-07) — **보류**

> **상태: 보류 (2026-10-07 사용자 결정).** 데이터가 아니라 *스키마 자체*를 직렬화/역직렬화할 필요가 당장 있는지 근거가
> 부족하고 설계도 더 생각해야 해서, 계획으로만 접어둡니다. 메서드 기반 이식은 이 문서의 A 절을 **요구사항으로 삼지
> 않습니다.** 다만 이식 중 비용 없이 지킬 수 있는 것(아래 "이식 중 공짜로 지킬 것")은 지켜서 나중의 선택지를 남깁니다.
>
> ### 다시 꺼낼 때 정해야 할 것
>
> 1. **필요성** — 스키마를 직렬화할 실제 사용처가 있는가 (서버→클라이언트 스키마 배포, 스키마 저장, 에디터 도구 등).
>    없으면 이 문서 전체가 불필요합니다.
> 2. **검증 위치** — 옵션 검증과 기본값을 팩토리에서 Kind 의 `init(data): string?` 으로 옮길 것인가 (A2). hydrate 가
>    팩토리를 우회하므로 신뢰할 수 없는 스키마 입력이면 필수, 신뢰된 입력뿐이면 불필요.
> 3. **raw 필드 규칙** — 인스턴스 raw 필드를 직렬화 형태와 같게 강제할 것인가, 파생 데이터는 어디 둘 것인가 (A1).
> 4. **자식 선언** — `children(data, visit)` 같은 자식 순회 훅을 Kind 에 둘 것인가 (A3). 구조화 에러 경로나 크기 사전
>    검사도 쓸 수 있어서 hydrate 와 별개로 정해질 수도 있습니다.
> 5. **입구 API** — `Type.hydrate(kinds, input)` / `Type.KindSet` / `Type.dehydrate` 의 이름과 모양, 복사 vs 제자리 변경.
> 6. **그래프 정책** — 공유 노드(DAG) 유지, 순환 거부, 깊이 상한, 모르는 필드(`__index` 등) 처리.
> 7. **직렬화 불가 Kind** — EnumItem 의 `enumType`/`allowedItems` 를 이름으로 둘 것인가, 함수 값을 가진 사용자 Kind 처리.
> 8. **버전** — 직렬화 형식이 바뀔 때의 호환 (형식 버전 필드가 필요한가).
>
> ### 이식 중 공짜로 지킬 것
>
> - 필드 이름을 지금 것으로 유지 (`components`+`n`, `inner`, `props`) — tbox_squish 와도 맞음 (A4).
> - 파생 데이터를 새로 raw 필드에 추가하지 않기 (기존 Merge `props` 는 그대로 두고, 새로 만들 때 캐시를 우선).

메서드를 가진 스키마(브랜치 `proto/method-schemas`, 리뷰 문서 결정 10)로 옮기면, 직렬화했다가 되돌린 스키마는
메타테이블을 잃은 순수 테이블이 됩니다. SSR hydration 처럼 이 순수 테이블에 메타테이블을 다시 붙이고 자식까지
처리해주는 **입구**를 둡니다. 메서드가 아니라 유틸리티 함수이고, tag → Kind 목록은 사용자가 만듭니다.

이 문서의 목적은 **hydrate 자체는 나중에 추가 로직으로 붙이되, 그때 breaking change 가 나지 않도록 이식 단계에서
Kind 의 모양을 미리 고정하는 것**입니다. 그래서 아래를 "이식 전에 정할 것(A)"과 "나중에 붙일 것(B)"으로 나눴습니다.

## 사용 모습 (목표)

```luau
-- 사용자가 hydrate 에 쓸 Kind 목록을 만든다. 내장 Kind 묶음 + 자기 커스텀 Kind
const kinds = Type.KindSet(Type.builtinKinds, { EvenKind })

const plain = HttpService:JSONDecode(json)     -- 메타테이블 없는 순수 테이블
const schema = Type.hydrate(kinds, plain)      -- tag 로 Kind 를 찾아 재귀적으로 붙인다
schema:validate(value)

const json = HttpService:JSONEncode(Type.dehydrate(schema))   -- 반대 방향
```

- 모르는 tag 를 만나면 경로와 함께 에러: `unknown schema tag 'Even' at props.pairs.inner`.
- 사용자 사양에서는 `Schema:hydration(namespace, input)` 형태였는데, 입구가 스키마 인스턴스의 메서드가 아니라 라이브러리
  함수라는 뜻으로 받아 `Type.hydrate(kinds, input)` 로 적었습니다. 이름은 확정 전입니다.

## A. 이식 전에 고정할 것 — Kind 의 모양

hydrate 는 팩토리를 거치지 않고 데이터에서 바로 스키마를 만듭니다. 그러면 지금 **팩토리 안에 있는 일**(옵션 검증,
파생 데이터 계산)이 hydrate 경로에서는 빠집니다. 원격에서 받은 스키마라면 검증 우회가 되고, `Object` 의 정렬된 키
같은 파생 데이터가 없어 동작이 틀어집니다. 그러니 그 일들을 팩토리가 아니라 Kind 에 둬야 하고, 이것이 모든 Kind
정의의 모양을 바꾸므로 이식할 때 정해야 합니다.

### A1. 스키마의 raw 필드 = 직렬화 형태

- 인스턴스에 `rawset` 된 필드는 **정확히 직렬화될 내용**만 둡니다: `tag`, 공통 메타(`id`/`title`/`description`), 옵션,
  자식 스키마.
- 파생 데이터(Object 의 정렬된 키와 검사 순서, Merge 가 합친 props 등)는 raw 필드에 두지 않고 Kind 별 약한 키
  캐시(`setmetatable({}, { __mode = "k" })`)에 둡니다. 지금 `object.luau` 의 `checkOrderCache` 방식입니다.
- 그러면 dehydrate 는 "메타테이블을 떼고 자식을 재귀 복사"로 끝나고, 직렬화 형식이 Kind 마다 따로 정의될 필요가 없습니다.
- **현재 위반:** `merge.luau` 가 합친 `props` 를 raw 필드에 둡니다 → 이식할 때 캐시로 옮기거나 init 에서 계산합니다.
  시제품의 Object `keys` 도 같은 위반이므로 캐시로 옮깁니다.

### A2. `init(data): string?` — 검증과 파생 데이터의 단일 지점

```luau
Type.Kind("Array", {
    init = function(data): string?
        -- 옵션 검증. 실패하면 에러 메시지를 돌려준다 (던지지 않는다)
        return Util.countError("maxItems", data.maxItems) or ...
    end,
    ...
})
```

- 팩토리는 "옵션을 데이터로 옮기고 `New` 를 부르는" 얇은 함수가 되고, `New` 가 `init` 을 부릅니다. 팩토리에서는
  `error(message, 2)` 로 사용자 코드를 가리키고, hydrate 에서는 경로를 붙여 에러를 냅니다.
- 그래서 init 은 **던지지 않고 메시지를 돌려줍니다**. 던지면 두 경로가 서로 다른 에러 레벨과 경로 표시를 할 수 없습니다.
- 지금의 `Util.checkCount`/`checkOrder`/`checkNonNegative`/`checkSchema` (error level 3 으로 던짐)는
  `countError`/`orderError` 처럼 메시지를 돌려주는 형태가 필요합니다. 이식 때 함께 바꿉니다.
- 팩토리 쪽에만 남을 수 있는 것: 기본값 채우기(`className or "Instance"` 등). 이것도 init 에서 하면 hydrate 된 입력에서도
  같아지므로 init 쪽을 기본으로 합니다.

### A3. `children(data, visit)` — 자식 스키마가 어느 필드에 있는가

```luau
children = function(data, visit)
    data.inner = visit(data.inner, "inner")
end
-- Object: for key, prop in data.props do data.props[key] = visit(prop, `props.{key}`) end
-- Union : for i = 1, data.components.n do data.components[i] = visit(data.components[i], `components[{i}]`) end
```

- `visit(child, path)` 는 바꿔 끼울 값을 돌려줍니다. hydrate(순수 → 스키마), dehydrate(복사본에 대해 스키마 → 순수),
  지금의 `inspectInner`(돌려받은 그대로 두고 수집), 앞으로의 구조화 에러 경로·크기 사전 검사가 모두 이것 하나를 씁니다.
- 자식이 없는 Kind 는 생략합니다.
- 경로 문자열 표기는 구조화 에러 경로(결정 11)와 같은 규칙을 쓰게 맞춥니다.

### A4. 필드 이름은 지금 것을 유지

tbox_squish 와 직렬화된 데이터의 호환을 위해 시제품에서 바꿨던 이름(`members`, `element`)은 쓰지 않고 지금 이름
(`components` + `n`, `inner`, `props`)을 그대로 씁니다.

## B. 나중에 추가로 붙일 것 — hydrate/dehydrate 자체

A 가 고정되면 아래는 모두 기존 Kind 를 고치지 않는 추가 코드입니다.

- **`Type.KindSet(...)`**: tag → Kind 맵. 같은 tag 가 두 번 들어오면 만들 때 에러(커스텀 Kind 가 내장 tag 를 가리는 사고 방지).
  내장 묶음 `Type.builtinKinds` 를 공개합니다.
- **`Type.hydrate(kinds, input)`** 순서 (노드마다):
  1. 이미 Kind 메타테이블이 붙은 스키마면 그대로 둔다 (일부만 직렬화된 트리를 섞어도 된다).
  2. 테이블이 아니거나 `tag` 가 문자열이 아니면 에러 (경로 포함).
  3. `kinds` 에서 tag 를 찾고, 없으면 에러.
  4. 메타테이블을 붙이고, `children` 으로 자식을 먼저 hydrate 한 뒤 `init` 으로 검증한다 (init 이 자식의
     `isNilable` 같은 메서드를 물을 수 있도록 자식이 먼저).
- **입력을 바꿀지 복사할지**: 기본은 복사본을 만드는 쪽을 권장합니다. 입력 테이블을 제자리에서 바꾸면 실패했을 때
  반쯤 hydrate 된 테이블이 남습니다.
- **공유 노드와 순환**: 같은 테이블이 두 번 나오면 memo 로 한 번만 처리해 공유를 유지합니다(DAG). 순환은 지금 tbox 가
  재귀 스키마를 지원하지 않으므로 에러로 거부합니다 (Recursive/Ref 기능이 생기면 다시 봅니다). 깊이 상한도 둡니다.
- **신뢰할 수 없는 입력**: 원격에서 받은 스키마를 hydrate 할 수 있으므로, init 이 팩토리와 똑같은 검증을 하는 것(A2)이
  안전성의 핵심입니다. 모르는 필드(예: `__index`)는 무시하거나 거부하는데, 이는 B 단계에서 정해도 Kind 모양에 영향이 없습니다.
- **`Type.dehydrate(schema)`**: 메타테이블을 떼고 `children` 으로 재귀 복사합니다. A1 덕분에 Kind 별 코드가 필요 없습니다.

## 직렬화할 수 없는 Kind

모든 Kind 의 데이터가 JSON 으로 나가는 것은 아닙니다. Kind 정의를 바꿀 일은 아니지만 문서에 적어둡니다.

- `EnumItem`: `enumType` 이 Enum 객체, `allowedItems` 가 EnumItem 목록입니다. Roblox 안에서는 `enumName` 으로 init 에서
  다시 찾을 수 있지만(`Enum[enumName]`, 로드 시점이 아니라 hydrate 시점 참조라 CLI 규칙과 충돌하지 않음),
  allowedItems 는 이름 목록으로 바꿔 직렬화해야 합니다. **이식할 때 raw 필드를 이름(문자열)으로 둘지 정해야 하는 유일한
  내장 타입**입니다 — A1 원칙상 이름으로 두고 객체는 init 캐시로 가는 쪽을 권장합니다.
- `Unsafe`: `luauType`/`isNilable` 은 문자열과 불리언이라 문제없습니다.
- 사용자 Kind 가 함수 같은 값을 데이터에 두면 직렬화할 수 없습니다. 그건 그 Kind 의 선택입니다.

## 정리: 이식 단계에서 반드시 반영할 것

1. raw 필드 = 직렬화 형태, 파생 데이터는 약한 캐시 (A1) — Merge `props`, Object 정렬 키, EnumItem 객체.
2. 검증과 기본값은 `init(data): string?` 에 (A2). Util 검증 헬퍼를 메시지 반환형으로.
3. 자식은 `children(data, visit)` 로 선언 (A3). `inspectInner` 를 대체.
4. 필드 이름 유지 (A4).

hydrate/dehydrate/KindSet 는 이식이 끝난 뒤 별도 작업으로 붙입니다.
