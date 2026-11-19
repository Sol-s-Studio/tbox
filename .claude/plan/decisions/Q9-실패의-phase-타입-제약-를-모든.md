---
format: 1
title: 실패의 phase(타입/제약)를 모든 실패 단계에 둘까, check() 가 돌려준 실패의 맨 바깥에만 둘까?
description: 실패의 phase(타입/제약)를 모든 실패 단계에 둘까, check() 가 돌려준 실패의 맨 바깥에만 둘까? 권장 a) check() 결과의 맨 바깥에만
status: active
id: Q9
urgency: blocking
blocks: S9 구현 착수
recommended: a
created: 2026-11-19T07:56:55.178Z
---

# Q9. 실패의 phase(타입/제약)를 모든 실패 단계에 둘까, check() 가 돌려준 실패의 맨 바깥에만 둘까?

## 맥락

Q7 권장은 "실패마다 phase" 였는데, 구현해 보면 한 실패 트리 안의 phase 는 항상 같다:
- 컨테이너의 `checkType` 은 안쪽 `checkType` 만, `checkConstraints` 는 안쪽 `checkConstraints` 만 부른다
- Union 의 제약 검사가 분기를 고르려고 `checkType` 을 부르지만, 돌려주는 실패는 제약 실패뿐

그래서 단계마다 두면 같은 값의 반복이고, 만드는 쪽(사용자 Kind 포함)이 매번 phase 를 넘겨야 한다.

- 맨 바깥만: `check()` 가 실패를 돌려주기 전에 `phase` 를 채운다. `checkType`/`checkConstraints` 를 직접 부르면 `phase` 는 nil (부른 쪽이 이미 앎)
- 단계마다: `fail("type", ...)` 처럼 만들 때 넘기거나, Kind 가 메서드를 감싸 채운다(성공 경로에 함수 호출 1개 추가)

## 선택지

- a) check() 결과의 맨 바깥에만
  생성 API 가 단순하고 비용 0. 정보는 같다
- b) 단계마다, 만들 때 넘김
  어느 노드를 들고 있어도 phase 가 보인다. 호출부 219곳에 인자가 늘고 사용자 Kind 도 넘겨야 함
- c) 단계마다, Kind 가 감싸서 채움
  만드는 쪽 부담 없음. 대신 모든 검사에 함수 호출 1개

**권장 a) check() 결과의 맨 바깥에만**
트리 안에서 값이 바뀌지 않으니 같은 정보를 비용 없이 준다
