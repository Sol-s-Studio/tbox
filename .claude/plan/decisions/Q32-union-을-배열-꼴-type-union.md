---
format: 1
title: "Union 을 배열 꼴 `Type.Union({ a, b })` 로 바꿀까? (실험 결과: Union 은 됨, Merge 는 순서 때문에 안 됨)"
description: "Union 을 배열 꼴 `Type.Union({ a, b })` 로 바꿀까? (실험 결과: Union 은 됨, Merge 는 순서 때문에 안 됨) 권장 array) Union 만 배열 꼴로 바꿈 (breaking)"
status: active
id: Q32
urgency: soon
blocks: Union 배열 꼴 구현 (팩토리, 타입, 테스트, README, squish/remote 사용처)
recommended: array
created: 2026-11-25T01:52:02.594Z
---

# Q32. Union 을 배열 꼴 `Type.Union({ a, b })` 로 바꿀까? (실험 결과: Union 은 됨, Merge 는 순서 때문에 안 됨)

## 맥락

실험 기록: `docs/union-array-api.md`.

- **Union 배열 꼴은 정적 타입이 잘 풀립니다.** 마지막 멤버가 호출이어도 괄호가 필요 없고(A4-01 미재현), 옵션, 중첩, 지역 변수 배열, 사용자 종류 모두 정상.
- **Merge 는 배열로 못 바꿉니다.** 배열 요소 타입은 union 이라 순서가 사라지는데(`{a,b,c}` 가 `a,c,b`), Merge 는 같은 키를 뒤가 이깁니다. tbox_remote 인자 Pack 도 자리 순서가 의미라 그대로여야 합니다.
- 런타임 변경은 작음: 팩토리가 배열을 받아 지금 모양(`{ n, ... }`)으로 담으면 squish 등은 그대로.
- 아직 publish 전이라 breaking 비용이 낮습니다.

## 선택지

- array) Union 만 배열 꼴로 바꿈 (breaking)
  규칙이 하나로 설명됨: 순서가 의미 있으면 Pack(Merge, remote 인자), 집합이면 배열(Union). 가장 흔한 Union 에서 괄호 규칙이 사라짐
- both) Union 이 두 꼴 모두 받음
  기존 코드 유지. 대신 같은 일을 하는 두 꼴이 계속 문서에 남고 타입 함수가 두 갈래
- keep) 지금대로 Pack + 괄호 규칙
  변경 없음. A4-01 우회를 계속 문서화

**권장 array) Union 만 배열 꼴로 바꿈 (breaking)**
publish 전이라 지금 바꾸는 비용이 가장 낮고, "순서가 의미 있으면 Pack" 이라는 한 줄 규칙으로 두 꼴이 공존하는 이유가 설명됩니다
