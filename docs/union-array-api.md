# Union/Merge 배열 API 실험

상태: 결정됨 (desk Q32, 2026-11-25): 지금대로 Pack + 괄호 규칙을 유지합니다. 배열 꼴은 채택하지 않고, 인자 수별 오버로드는 괄호가 실제로 불편해질 때 꺼낼 대안으로 둡니다. 근거는 아래 "2차 조사". `docs/code-review-2026-10-05.md` 결정 5("배열 API 를 시험해보고 결정")의 실험 기록입니다.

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

## 1차 권장 (2차 조사로 철회)

- 순서가 의미 없는 Union 만 배열로, 순서가 의미 있는 Merge 와 remote 인자는 Pack 으로 둡니다. 규칙은 "순서가 의미 있으면
  Pack, 집합이면 배열" 입니다. Union 에서 괄호 규칙이 사라지고, Pack 의 괄호 규칙은 Merge 와 remote 인자에만 남습니다.
- 런타임 구현은 작습니다: 팩토리가 배열을 받아 지금과 같은 `{ n, ... }` 모양으로 `components` 에 담으면 `union.luau` 의 나머지와
  tbox_squish(`schema.components.n`)는 그대로입니다. 멤버 검사는 1..n 연속 키인지(구멍) 확인을 더합니다.

## 2차 조사: 업스트림, 부작용, Pack 자체 수정

"배열꼴이 거기에만 있는것도 애매모호하고, 다른 부가 작용이 있지 않을지, luau 의 변동성 따라 나중에 break 되지 않을지" 라는
물음으로 다시 봤습니다. 서브에이전트 두 개가 조사하고 메인이 핵심 주장을 재현했습니다.

### A4-01 의 원인과 업스트림 상태

- 마지막 인자가 호출이면 `_tup` 매개변수 팩의 꼬리가 펼쳐지지 않은 구체 TypePack(호출의 반환 팩)으로 남습니다. 타입 함수
  런타임의 `pushTypePack` 은 꼬리로 Variadic/Generic 만 받아 `parameters()` 자체가 던집니다. 타입 함수 안의 `pcall` 로도
  head 를 얻을 수 없습니다.
- luau#2386 (열림, 같은 모양의 재현이 댓글에 있음). 수정 PR luau#2824 "Flatten nested type packs when serializing for
  user-defined type functions" 는 병합되지 않고 2026-09-08 에 닫혔습니다. Luau master 에도 같은 에러 문구가 그대로 있습니다
  (메인이 GitHub API 와 master 소스로 확인). 고쳐진 버전은 없습니다.
- 고쳐지면 지금 Pack 꼴은 아무것도 바꾸지 않아도 괄호 없이 풀립니다. 그때 `test/static/static.luau` 의 "알려진 문제" A4-01
  줄이 실패하므로 `mise run analyze` 가 알려 줍니다.

### 변동 위험

| 꼴 | 위험 | 근거 |
| --- | --- | --- |
| Pack | 낮음 | 명세된 ordered `parameters().head` 에 기대고 0.734 이후 바뀌지 않음 |
| 배열 | 중간 | `indexer().readresult` 는 RFC 에 명세됐지만, 이종 리터럴 `{ A, B }` 를 `{ A \| B }` 로 추론하는 것은 명세 없는 솔버 동작이고 제네릭/테이블 추론은 0.737~0.744 에 여러 번 바뀜. union 순서와 중복 제거도 구현 세부 |

### 배열 꼴의 부작용 (문서 앞부분에 없던 것)

- 멤버 배열을 `{ Type.Schema<any> }` 나 `{ any }` 로 주석하면 Static 이 조용히 any 가 됩니다 (Pack 에 `Schema<any>` 멤버를 넣은
  것과 같음).
- 지역 배열에 `table.insert(members, Type.String())` 로 멤버를 더하면 insert 줄이 타입 에러가 나고 Static 에는 첫 요소 타입만
  남습니다. 고치려고 주석을 달면 위의 any 로 떨어집니다.
- 가변 인자 전달 `UnionA({ ... })` 은 Static 이 never 가 됩니다.
- 에러 메시지는 두 꼴이 같고, 호버의 `components` 표시만 다릅니다. 검사 비용도 같습니다 (24멤버 태그 Union 에서 둘 다 약 0.4초).

### Pack 자체를 고치는 길: 인자 수별 오버로드

`Type.Pack` 의 타입을 0..32 인자 오버로드의 교집합으로 두면 각 인자가 고정 자리라 꼬리 팩이 생기지 않습니다.

```luau
type PK<T...> = Types.Pack<T...>
export type PackO = (() -> PK<>)
    & (<A>(a: A) -> PK<A>)
    & (<A, B>(a: A, b: B) -> PK<A, B>)
    -- ... 32개까지 (생성)
```

- 괄호 없이 Union, Merge(뒤가 이김 유지), tbox_remote 인자 모두 풀립니다. `UnionInner`/`MergeInner`/`StaticPack` 은 그대로입니다.
- 대가: 가변 인자 전달 `Pack(...)` 이 "None of the overloads for function that accept 0 arguments are compatible." 로 깨지고
  (저장소 안에는 쓰는 곳 없음), 가변 오버로드를 함께 두면 2인자 호출이 ambiguous 가 됩니다. 33개 이상은 거부되고 잘못 부르면
  오버로드 33개가 나열된 긴 메시지가 나옵니다. 분석 비용이 호출당 약 2.5ms 늡니다.
- 오버로드 해석이 인자 수로 고르는 동작에 기댑니다. A4-01 이 업스트림에서 고쳐지면 다시 단순한 제네릭 하나로 돌아갈 수 있습니다.

시제품과 탐침 파일은 저장소 밖 스크래치(`tbox-scratch/array-api/`)에 있어 인용 근거로 쓰지 않습니다. 메인이 재현한 것: 업스트림
이슈와 PR 상태, 오버로드 꼴로 괄호 없는 Union 과 Merge 순서, 가변 전달 에러 문구, 배열 꼴의 `table.insert` 에러, 0.4초 비교.
서브에이전트의 측정과 조사로만 남은 것: 호출당 2.5ms, 오버로드 목록 메시지, 0.746 재현, 0.737~0.744 추론 변경 이력.

