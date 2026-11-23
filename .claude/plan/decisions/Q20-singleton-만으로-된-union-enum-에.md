---
format: 1
title: Singleton 만으로 된 Union(enum)에 값→분기 표를 둬서 O(1) 로 고를까?
description: Singleton 만으로 된 Union(enum)에 값→분기 표를 둬서 O(1) 로 고를까? 권장 apply) 적용 (순수 Singleton Union 만)
status: active; on hold until reopened on the desk
id: Q20
urgency: soon
blocks: 없음
recommended: apply
created: 2026-11-22T09:11:42.077Z
---

# Q20. Singleton 만으로 된 Union(enum)에 값→분기 표를 둬서 O(1) 로 고를까?

## 맥락

사용자 지적: Union 은 enum 경로에서 많이 쓰인다.

실측 (check 한 번, 마지막 값):

| 크기 | 실패 객체 전 | 지금 | 표 적용 시제품 |
| --- | --- | --- | --- |
| 4 | 0.50µs | 1.01µs | 0.13µs |
| 16 | 1.71µs | 4.22µs | 0.14µs |
| 64 | 6.46µs | 16.60µs | 0.14µs |

방식:
- Union 을 만들 때 모든 분기가 Singleton 이면 `값 → 분기 번호` 표를 얼려 둔다
- checkType·checkConstraints 는 표에서 바로 찾는다
- 못 찾으면 지금처럼 차례로 시도해서 분기별 실패와 같은 메시지를 만든다

범위·한계:
- 분기가 하나라도 Singleton 이 아니면 쓰지 않는다. 앞쪽 분기가 먼저 맞을 수 있는 순서 규칙을 지키려는 것
- NaN 값이 있으면 쓰지 않는다
- 공개 API 는 그대로다. 사용자 Kind 가 손해 보지는 않지만, 비슷한 사용자 종류가 이 표의 혜택을 받지도 않는다
- 태그 필드로 나뉘는 Object Union 도 같은 방식으로 빨라질 수 있다. 이건 DiscriminatedUnion(TODO) 과 묶어 따로 본다

## 선택지

- apply) 적용 (순수 Singleton Union 만)
  enum 성공 경로가 분기 수와 무관하게 0.14µs, 예전보다도 빠름. 메시지·경로 불변
- later) DiscriminatedUnion 때 같이
  표 방식을 한 번에 설계
- no) 하지 않음

**권장 apply) 적용 (순수 Singleton Union 만)**
enum 은 가장 흔한 Union 이고, 실패 객체와 상관없이 원래 분기 수에 비례하던 비용이 사라진다

## 코멘트

- 2026-11-22T09:17:35.434Z agent: 사용자 지적대로 접습니다. enum 은 Singleton 만이 아니라 Result = Ok | Err 처럼 필드가 있는 분기가 흔하고, 값→분기 표는 그 경우를 못 덮는 땜빵이며 Luau 타입 표현과도 맞지 않습니다. 근본 원인(Union 이 거부한 분기마다 실패 객체를 만듦)을 다루는 안을 Q21 로 올립니다.
- 2026-11-22T09:24:00.083Z user: 순수 싱글턴에 있어서는 편한게 맞음. Singleton<<...>>("...") 를 안 써도 되니까. 그런데 타입은 누가 해주게? 어떻게 하게? 여기서 좀 막히지 않나. 우린 luau 타입을 타입분석기에 맞출 수 있게 뿜어야하는데. 그게 가능한 구조냐는점.
- 2026-11-22T09:32:45.924Z agent: 제가 올린 것은 새 팩토리가 아니라 Union 안의 내부 표였습니다. 멤버는 여전히 `Singleton` 스키마라 정적 타입과 `luau()` 출력은 그대로였습니다. 다만 말씀대로 Singleton 끼리만 덮는 땜빵이라 접었습니다. 값만 나열하는 enum 팩토리(`Type.Enum("a", "b")`)는 편의가 있지만, 짚으신 대로 `T...` 로 받은 문자열이 리터럴 타입을 유지하는지가 정적 타입 쪽의 미해결 문제라 TODO 의 enum 항목으로만 둡니다. v2 계획에서도 범위 밖입니다.
