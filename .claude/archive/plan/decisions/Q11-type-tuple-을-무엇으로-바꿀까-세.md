---
format: 1
title: Type.Tuple 을 무엇으로 바꿀까? (세 계열 모두 개명 권장)
description: Type.Tuple 을 무엇으로 바꿀까? (세 계열 모두 개명 권장) 답 pack) Type.Pack
status: archived; answered pack) Type.Pack
id: Q11
urgency: later
blocks: 개명 커밋 (S9 와 별개)
recommended: pack
created: 2026-11-19T08:10:15.555Z
answered: 2026-11-19T08:21:22.027Z
answer: pack
---

# Q11. Type.Tuple 을 무엇으로 바꿀까? (세 계열 모두 개명 권장)

## 맥락

- 이유: TypeBox·Zod 의 `Tuple` 은 고정 길이 배열 **스키마**인데, tbox 의 것은 Union/Merge 에 넘기는 인자 묶음이다. 나중에 진짜 튜플 스키마를 만들면 이름이 이미 쓰여 있다
- 구현은 `table.pack` 그대로다 (`types.luau:163-164`)
- 후보: agy `Pack`, codex `SchemaList`(차선 `Pack`), sonnet `Members`
- Tuple 배열 API 실험(A4-01, TODO)과 겹친다. 이름만 먼저 바꿔도 되고 그 실험 때 같이 해도 된다
- 기록: `.claude/audit/01-naming-api/summary.md`

## 선택지

- pack) Type.Pack
  동작(table.pack)과 Luau '타입 팩' 용어에 맞음. 2/3 가 후보에 올림
- members) Type.Members
  Union(Type.Members(a, b)) 가 문장처럼 읽힘
- schemalist) Type.SchemaList
  무엇을 담는지 가장 직접적
- keep) 유지
  바꾸지 않음

**권장 pack) Type.Pack**
구현과 Luau 용어 둘 다와 맞고, 두 계열이 후보로 냈다

## 코멘트

- 2026-11-19T08:15:00.085Z user: Luau 타입 용어 중에 Type pack 도 존재함. 이건 어떻게 보는지? varlen 제네릭이 존재하는데. 이것과의 네임 연관성을 확인하자
- 2026-11-19T08:20:53.223Z agent: 확인했습니다. 연관성은 이름이 아니라 구조에서 이미 있습니다.
  - `Type.Tuple` 은 가변 길이 제네릭(타입 팩) `Components...` 를 받는 함수입니다: `Tuple<Components...>(...: Components...)` (`types.luau:163`)
  - 그 팩을 `_tup: TupleType<Components...>` 에 담는데, `TupleType<C...> = (C...) -> ()` 는 타입 팩을 함수 타입에 넣어 보존하는 꼴입니다 (`types.luau:161-162`)
  - 런타임은 `table.pack(...)` 그대로입니다
  즉 "값 수준의 가변 인자 + 타입 수준의 타입 팩을 한 덩어리로 묶는 것"이라, Luau 의 타입 팩(T...)과 같은 개념을 가리킵니다. `Pack` 은 그 관계를 그대로 드러내는 이름이고 `table.pack` 과도 맞습니다.

  헷갈릴 수 있는 점:
  - 사용자가 `Type.Pack` 을 "타입 팩 그 자체"로 읽을 수 있습니다. 실제로는 팩을 담은 값입니다. 다만 Union/Merge 인자 자리에만 쓰여서 오용될 곳이 거의 없습니다.

  바꾸면 내부 타입도 맞춥니다: `Tuple<T...>`/`TupleType<T...>`/`GetTupleType`/`StaticTuple` 등 → `Pack<T...>`/`PackType<T...>`/... (src 6곳 + types.luau). 권장은 그대로 `Pack` 입니다.

## 답

pack
