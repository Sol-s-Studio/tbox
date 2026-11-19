---
format: 1
title: (Q9 재질문) 실패의 phase 를 어떻게 둘까?
description: (Q9 재질문) 실패의 phase 를 어떻게 둘까? 답 d) 잎이 phase 를 갖고 감싸기는 물려받음
status: archived; answered d) 잎이 phase 를 갖고 감싸기는 물려받음
id: Q16
urgency: blocking
blocks: S9 구현 착수
recommended: d
created: 2026-11-19T08:11:01.072Z
answered: 2026-11-19T08:20:28.838Z
answer: d
---

# Q16. (Q9 재질문) 실패의 phase 를 어떻게 둘까?

## 맥락

Q9 는 "a) root 에만" 으로 답했지만, 코멘트대로 검토해 보니 비균질 재귀라 안을 바꿨다. 경위는 Q9 스레드에 있다.
- 성능 이득은 사실상 없다
- 트리 안 phase 가 같은 건 내장 종류의 관례일 뿐이다

안:
- (d) 잎이 만들 때 phase 를 갖고 감싸기는 cause 의 phase 를 물려받음 → 모든 노드 균일, 실패를 얼릴 수 있음. Union 의 branches 노드는 "type"
- (e) phase 없음. 구분이 필요하면 checkType 과 checkConstraints 를 따로 부름
- (f) check() 가 (Failure?, phase) 를 함께 돌려줌 → `table.insert(t, s:check(v))` 가 인자 3개가 되는 함정

이름은 Q12

## 선택지

- d) 잎이 phase 를 갖고 감싸기는 물려받음
  균질 재귀, 감싸는 쪽 부담 0, 불변 객체
- e) phase 없음
  가장 단순. check() 하나로는 타입 실패와 제약 실패를 못 나눔
- f) check() 다중 반환
  Failure 는 균질. 가변 인자 함정

**권장 d) 잎이 phase 를 갖고 감싸기는 물려받음**
지적하신 비균질을 없애면서, 원격 입력 로그에서 잘못된 모양과 범위 초과를 check() 하나로 나눌 수 있다

## 답

d
