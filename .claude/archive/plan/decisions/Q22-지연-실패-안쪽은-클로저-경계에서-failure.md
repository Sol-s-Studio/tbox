---
format: 1
title: 지연 실패(안쪽은 클로저, 경계에서 Failure 객체)로 바꿀 때 공개 표면을 어떻게 할까?
description: "지연 실패(안쪽은 클로저, 경계에서 Failure 객체)로 바꿀 때 공개 표면을 어떻게 할까? 답 닫음: Q23 으로 해소됨. 두 벌 메서드는 두지 않고(사용자: 정본을 두 번 구현하게 됨) check/checkType/checkCons..."
status: "archived; answered 닫음: Q23 으로 해소됨. 두 벌 메서드는 두지 않고(사용자: 정본을 두 번 구현하게 됨) check/checkType/checkCons..."
id: Q22
urgency: blocking
blocks: 실패 경로 성능, S11 마무리
recommended: 1-lazy
created: 2026-11-22T09:19:46.143Z
answered: 2026-11-23T01:40:48.519Z
answer: "닫음: Q23 으로 해소됨. 두 벌 메서드는 두지 않고(사용자: 정본을 두 번 구현하게 됨) check/checkType/checkConstraints 하나가 LazyFailure 를 돌려줌"
---

# Q22. 지연 실패(안쪽은 클로저, 경계에서 Failure 객체)로 바꿀 때 공개 표면을 어떻게 할까?

## 맥락

사용자 제안: 실패는 "부르면 Failure 를 만드는 클로저"로 주고받고, 객체는 쓸 때만 만든다.
- 안쪽 경로: 단계마다 클로저 1개 = 예전 비용. Union 이 분기를 거부해도 객체를 안 만든다
- 경계(사용자가 받는 곳)에서 한 번 만든다. Failure 모양, 메시지, phase 규칙(잎이 갖고 감싸기가 물려받음)은 그대로
- describe 함수가 필요 없어짐: 클로저 안에서 만드니 생성자는 문자열만 받는다 → `TypeFailure("...")`

안:
- (1) 두 벌: 종류가 구현하는 `checkType`/`checkConstraints` 는 클로저를 돌려주고, 인스턴스에는 그것을 그대로 부르는 지연 메서드와, 클로저를 불러 `Failure?` 를 돌려주는 공개 `check`/`checkType`/`checkConstraints` 를 둔다. 컨테이너(사용자 컨테이너 포함)는 지연 메서드를 부른다. 공개 메서드 셋의 반환 타입이 같다. 지연 메서드 이름 후보: `lazyCheckType`/`lazyCheckConstraints`, `deferCheckType`/..., `checkTypeLazy`/...
- (2) 한 벌: `checkType`/`checkConstraints` 는 클로저를 돌려주고 `check` 만 Failure 를 돌려준다. 메서드는 적지만 반환 타입이 둘로 갈린다

어느 쪽이든 사용자 Kind 는 클로저를 돌려준다: `return function() return Type.TypeFailure("...") end`. 만들어진 실패의 phase 검사는 객체를 만들 때 한다.

## 선택지

- 1-lazy) (1) 두 벌, 지연 메서드는 lazyCheckType / lazyCheckConstraints
  공개 반환 타입이 하나, 지연인 것이 이름에 보임
- 1-defer) (1) 두 벌, deferCheckType / deferCheckConstraints
- 2) (2) 한 벌, check 만 Failure
  메서드 수가 적음. 반환 타입이 갈림

**권장 1-lazy) (1) 두 벌, 지연 메서드는 lazyCheckType / lazyCheckConstraints**
사용자가 부르는 세 메서드가 같은 Failure? 를 돌려주고, 컨테이너 작성자만 지연 메서드를 알면 된다

## 코멘트

- 2026-11-22T09:22:27.313Z user: 이럼 정본을 두번씩 구현해야하잖아. 구현자의 구현 충실도 부하가 늘어나는데. 할 거면 하나만 하는게 맞지 않나 싶음. 리턴을 함수로 두는 패턴이 극심히 희귀한것도 아니고 나름 흔한걸
- 2026-11-22T09:32:46.005Z agent: 동의합니다. 두 벌은 접습니다. v2 계획에서는 `check`/`checkType`/`checkConstraints` 셋 다 `(() -> Failure)?` 하나만 돌려주고, 종류 구현자도 그 함수 하나만 돌려줍니다. 지연 메서드 같은 건 없습니다. 생성자도 `describe` 함수 대신 문자열만 받게 되어 표면이 오히려 줄어듭니다.

## 답

닫음: Q23 으로 해소됨. 두 벌 메서드는 두지 않고(사용자: 정본을 두 번 구현하게 됨) check/checkType/checkConstraints 하나가 LazyFailure 를 돌려줌
