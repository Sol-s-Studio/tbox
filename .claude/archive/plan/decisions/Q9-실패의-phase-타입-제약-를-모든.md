---
format: 1
title: 실패의 phase 를 어떻게 둘까? (root 만 두는 안은 비균질이라 재검토)
description: 실패의 phase 를 어떻게 둘까? (root 만 두는 안은 비균질이라 재검토) 답 a
status: archived; answered a
id: Q9
urgency: blocking
blocks: S9 구현 착수
recommended: d
created: 2026-11-19T07:56:55.178Z
answered: 2026-11-19T08:03:24.029Z
answer: a
---

# Q9. 실패의 phase 를 어떻게 둘까? (root 만 두는 안은 비균질이라 재검토)

## 맥락

사용자 지적과 검토 결과:
- root 에만 두면 같은 Failure 타입이 위치에 따라 phase 가 있고 없음 = 비균질
- 성능 이득은 사실상 없음
- 트리 안 phase 가 같은 건 내장 종류의 관례일 뿐, 사용자 Kind 에선 섞일 수 있음

안:
- (d) 잎이 만들 때 phase 를 갖고, FailureAt 은 cause 의 phase 를 물려받음 → 모든 노드 균일, 실패를 얼릴 수 있음. Union 의 branches 노드는 "type"
- (e) phase 를 없앰. 구분이 필요하면 checkType 뒤 checkConstraints 를 따로 부름
- (f) check() 가 (Failure?, phase) 를 함께 돌려줌 → `table.insert(t, s:check(v))` 함정

잎 생성자 이름(두 개 vs 인자 하나)은 Q10 네이밍 검토 결과를 보고 정함

## 선택지

- d) 잎이 phase 를 갖고 감싸기는 물려받음
  균질 재귀, 감싸는 쪽 부담 0, 불변 객체
- e) phase 없음
  가장 단순. check() 하나로는 타입/제약 실패를 못 나눔
- f) check() 다중 반환
  Failure 는 균질. 가변 인자 함정

**권장 d) 잎이 phase 를 갖고 감싸기는 물려받음**
지적하신 비균질을 없애면서, 원격 입력 로그에서 "잘못된 모양"과 "범위 초과"를 check() 하나로 나눌 수 있다

## 코멘트

- 2026-11-19T08:03:11.193Z user: advisor 한번만 사용해보고 검토해보자. 다만 이런 경우 함수가 분리되어야하지 않는가. 어떤 방식으로든 재귀인지 확인하거나, 비균질 재귀가 되거나. 작은 최적화 처럼 보이는데 어떻게 이로운가를 잘 모르겠음. 네 생각으로 근거가 있다면 알려줘
- 2026-11-19T08:06:02.703Z agent: 맞는 지적입니다. inherit-advisor 로 검토하고 코드를 다시 봤습니다.
  - 이득: 성능 이득은 사실상 없습니다(실패 테이블마다 문자열 필드 1개). 제가 든 진짜 근거는 "만드는 쪽이 phase 를 넘기는 부담"뿐이었습니다.
  - 균일성: 내장 종류는 관례상 트리 안 phase 가 같지만 불변식은 아닙니다. 사용자 Kind 가 checkConstraints 안에서 inner:checkType 을 부르면 섞입니다.
  - 그래서 (a) 는 말씀대로 같은 Failure 타입이 위치에 따라 phase 가 있고 없는 비균질 재귀가 됩니다. check() 가 만든 뒤 고쳐 써야 해서 실패를 얼릴 수도 없습니다.
  - 대안: 잎을 만들 때 phase 를 정하고 FailureAt 이 cause 의 phase 를 물려받게 하면 모든 노드가 같은 모양이 됩니다. 감싸는 쪽은 부담이 없고, 잎은 어느 메서드 안인지 이미 알고 있습니다.
  - 다중 반환 check() → (Failure?, phase) 도 봤지만 table.insert(t, s:check(v)) 가 인자 3개가 되는 함정이 있어 권하지 않습니다.
  결정을 고쳐 올립니다. 잎 생성자 이름(TypeFailure/ConstraintFailure 냐 Failure(phase, ...) 냐)은 Q10 네이밍 검토에 함께 넣었습니다.
- 2026-11-19T08:06:02.874Z agent: 결정을 다듬음: 질문 고침, 배경 고침, 선택지 d, e, f 추가, 선택지 a, b, c 뺌, 권장 a → d, 권장 이유 고침

## 답

a
