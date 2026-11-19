---
format: 1
title: 사용자 Kind 가 실패를 만드는 공개 함수 이름을 무엇으로 할까?
description: 사용자 Kind 가 실패를 만드는 공개 함수 이름을 무엇으로 할까? 권장 b) Failure / FailureAt / isFailure
status: active
id: Q10
urgency: blocking
blocks: S9 구현 착수
recommended: b
created: 2026-11-19T07:57:02.856Z
---

# Q10. 사용자 Kind 가 실패를 만드는 공개 함수 이름을 무엇으로 할까?

## 맥락

사용자 정의 종류는 클로저 대신 이것으로 실패를 돌려준다 (breaking).
```luau
-- 잎
return Type.fail(function() return `foo expected, but got {ty}` end)
-- 안쪽 실패를 감쌈 (key 가 경로가 됨)
return Type.failAt(key, inner, "box content type check failed.")
-- 판정
Type.isFailure(x)
```
- 내부(`Kind`)도 같은 이름을 쓴다
- Union 용 `failBranches` 는 내부 전용으로 두고 공개하지 않는다

## 선택지

- a) fail / failAt / isFailure
  짧고 Failure 타입 이름과 짝이 맞는다. isSchema 와 나란히
- b) Failure / FailureAt / isFailure
  생성자는 파스칼 케이스라는 저장소 규칙(Type.New, Type.Kind)과 맞음
- c) Fail / FailAt / isFailure
  파스칼 + 동사

**권장 b) Failure / FailureAt / isFailure**
CLAUDE.md 가 팩토리·생성자를 파스칼 케이스로 정했고, 이건 Failure 를 만드는 생성자다
