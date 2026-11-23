---
format: 1
title: 원격 명세의 인자(args)를 Type.Pack 으로 받을까, 배열로 받을까?
description: 원격 명세의 인자(args)를 Type.Pack 으로 받을까, 배열로 받을까? 답 pack) Type.Pack
status: archived; answered pack) Type.Pack
id: Q26
urgency: soon
blocks: S15 명세 모양
recommended: pack
created: 2026-11-23T01:10:17.569Z
answered: 2026-11-23T01:39:31.791Z
answer: pack
---

# Q26. 원격 명세의 인자(args)를 Type.Pack 으로 받을까, 배열로 받을까?

## 맥락

`docs/remote-design.md` 2절 "인자". 핸들러의 정적 타입 `(player: Player, ...Static)` 을 뽑아야 한다.

- `args = Type.Pack(a, b, (c))`: Union, Merge 와 같은 규칙. `Types.StaticPack` 을 그대로 써서 타입 함수가 새로 필요 없음. 마지막 인자 괄호 우회법도 같음
- `args = { a, b, c }`: 보기엔 자연스럽지만 배열에서 pack 타입을 뽑는 타입 함수가 하나 더 필요하고, new solver 추론 부작용을 다시 겪을 수 있음

런타임은 어느 쪽이든 `select("#", ...)` 로 개수를 먼저 보고(초과, 부족 거부, 뒤쪽 Optional 인자 생략은 허용) 자리마다 크기, 스키마를 검사한다.

## 선택지

- pack) Type.Pack
  기존 규칙과 타입 함수 재사용. 일관성
- array) 배열
  읽기 쉬움. 타입 함수 추가와 추론 실험이 필요

**권장 pack) Type.Pack**
Union/Merge 가 이미 겪은 추론 문제를 다시 겪지 않는다

## 답

pack
