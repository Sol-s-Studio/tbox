---
format: 1
title: 사용자 Kind 가 실패를 만드는 공개 함수 이름을 무엇으로 할까?
description: 사용자 Kind 가 실패를 만드는 공개 함수 이름을 무엇으로 할까? 답 b) Failure / FailureAt / isFailure
status: archived; answered b) Failure / FailureAt / isFailure
id: Q10
urgency: blocking
blocks: S9 구현 착수
recommended: b
created: 2026-11-19T07:57:02.856Z
answered: 2026-11-19T08:03:24.029Z
answer: b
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

## 코멘트

- 2026-11-19T08:00:31.972Z user: 그 모양은 충분히 괜찮도 동의하는 바이나. 나와 너만 보는 경우 그건 객관적이지 않을 수 있음. delegate 를 통해 전반적 네이밍에 대해서 더 생각해봐도 될것 같은 부분. 꼭 이것이 아니더라도 지금껏 나 혼자 만들면서 네이밍 되었거나 한 부분도 고려해볼만한 대상 아닐까 싶음. quad 나 stl-luau 에서 실제로 delegate 가 꽤나 괜찮았던 부분이 많았기에. 만일 별 다른 결과가 나오지 않더라도 확인해볼 가치는 있음.
- 2026-11-19T08:06:20.096Z agent: 동의합니다. 같은 질문지를 codex(gpt-6-luna), agy(Gemini flash), sonnet 서브에이전트 세 계열에 보냈습니다. 대상은 Failure 이름만이 아니라 공개 API 전체입니다: 메서드, Type.Kind/New/isSchema/Tuple, 팩토리, 옵션 이름, 새 실패 객체의 필드·메서드. 확정된 이름도 바꿀 가치가 있으면 반박하라고 했고, "그대로 둠"도 답으로 받게 했습니다. 셋을 한 표로 모아 수렴하는 것과 갈리는 것을 나눠 올리겠습니다. 그때까지 S9 사양은 고정하지 않습니다.

## 답

b
