# Union/Merge 배열 API 실험

상태: 실험 끝, 채택 여부는 desk Q32. `docs/code-review-2026-10-05.md` 결정 5("배열 API 를 시험해보고 결정")의 실험 기록입니다.

## 왜 실험했나

`Type.Union(Type.Pack(a, b))` 는 마지막 인자가 함수 호출이면 Static 이 풀리지 않아 `Type.Pack(a, (Type.String()))` 처럼
괄호로 감싸야 합니다 (A4-01). 마지막 인자가 호출이면 Luau 가 그 반환값을 펼쳐 타입 팩의 꼬리가 되고, 타입 함수가 꼬리를
읽지 못해서입니다. 배열 리터럴 `{ a, b }` 는 요소 타입이 하나의 union 이 되므로 이 문제가 없을 것이라는 가정을 확인했습니다.

## 방법

luau-lsp 1.70.1 (new solver, 저장소의 Roblox 정의)로 시제품을 분석했습니다. 시제품은 배열 타입의 요소 타입을 읽는 타입
함수 하나와 그것을 쓰는 스키마 타입입니다.

```luau
export type function ElementOf(arr: type): type
    if arr:is("table") then
        const indexer = arr:indexer()
        if indexer then
            return indexer.readresult
        end
    end
    return types.never
end
export type TUnionA<Members> = { components: Members } & Kind.Schema<Types.Static<ElementOf<Members>>> & Types.NamedType<"Union">
```

`Types.Static` 은 스키마 타입이 union 이면 멤버마다 Static 을 구해 합치므로(A1-09 수정), 요소 타입 union 에 그대로 쓰입니다.

## 결과

| 경우 | Pack 꼴 | 배열 꼴 |
| --- | --- | --- |
| `{ Type.Number(), Type.String() }` (마지막이 호출, 괄호 없음) | Static 안 풀림 (A4-01) | `number \| string` |
| 옵션 리터럴을 함께 (`{ id = "u" }`) | 정상 | 정상 (제네릭 추론이 옵션을 오염시키지 않음) |
| 태그 Object 두 개 | 정상 | 정상, 틀린 조합은 에러 |
| Object 안 / Array 안 / Union 안의 Union | 정상 | 정상 |
| 지역 변수에 담은 멤버 배열 | 정상 | 정상 |
| 사용자 종류(`Type.Kind`) 섞기 | 정상 | 정상 |
| Singleton 두 개에 리터럴 `"a"` 대입 | `string` 으로 넓혀져 에러 | 같음 (A5-01 계열, `"a" :: "a"` 로 우회) |
| 빈 배열 | (런타임 거부) | Static 이 never, 런타임은 지금처럼 거부하면 됨 |

**Merge 에는 쓸 수 없습니다.** 배열 요소 타입은 union 이라 순서를 보존하지 않습니다. 구성 요소마다 표식 필드를 두고 요소 union 의
순서를 읽으면 `{ a, b, c }` 는 `a, c, b`, `{ c, b, a }` 는 `c, a, b` 였고, `{ a, b, a }` 는 `a, b` 로 합쳐졌습니다. Merge 는
"같은 키는 뒤 구성 요소가 이김" 이라(런타임과 `MergeInner` 둘 다) 순서를 잃으면 정적 타입이 런타임과 어긋납니다. 같은 이유로
tbox_remote 의 인자 `Type.Pack(...)` (자리 순서가 의미)도 배열로 바꿀 수 없습니다.

이 실험 중에 README 의 patch 예시가 그 순서 때문에 틀렸던 것을 찾아 고쳤습니다 (`3509314`).

## 남는 선택 (Q32)

- 순서가 의미 없는 Union 만 배열로, 순서가 의미 있는 Merge 와 remote 인자는 Pack 으로 둡니다. 규칙은 "순서가 의미 있으면
  Pack, 집합이면 배열" 입니다. Union 에서 괄호 규칙이 사라지고, Pack 의 괄호 규칙은 Merge 와 remote 인자에만 남습니다.
- 런타임 구현은 작습니다: 팩토리가 배열을 받아 지금과 같은 `{ n, ... }` 모양으로 `components` 에 담으면 `union.luau` 의 나머지와
  tbox_squish(`schema.components.n`)는 그대로입니다. 멤버 검사는 1..n 연속 키인지(구멍) 확인을 더합니다.
