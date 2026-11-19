---
format: 1
title: 로컬 delegate-agy 사본을 지우고 qwreey-delegate 플러그인으로 일원화할까?
description: 로컬 delegate-agy 사본을 지우고 qwreey-delegate 플러그인으로 일원화할까? 답 a) 로컬 사본 삭제 + AGENTS.md 추가
status: archived; answered a) 로컬 사본 삭제 + AGENTS.md 추가
id: Q1
urgency: soon
blocks: S4, agy 5차 리뷰
recommended: a
created: 2026-11-19T07:29:45.314Z
answered: 2026-11-19T07:37:05.169Z
answer: a
---

# Q1. 로컬 delegate-agy 사본을 지우고 qwreey-delegate 플러그인으로 일원화할까?

## 맥락

- tbox 의 `.claude/skills/delegate-agy` + `.claude/tools/agy-delegate.sh` 는 quad 사본에서 온 것. 플러그인이 같은 일을 더 넓게 한다(codex 포함, 결과를 상태 폴더로 수거)
- 플러그인은 저장소 루트 `AGENTS.md` 가 필요한데 tbox 에 없다
- 바뀌는 규칙: agy 는 모든 저장소 합쳐 동시 1건. 결과는 14일 뒤 정리되므로 남길 보고서는 `.claude/audit/` 로 옮긴다
- 인계 문서는 이 중복을 언급하지 않았다

## 선택지

- a) 로컬 사본 삭제 + AGENTS.md 추가
  사본이 둘이면 갈라진다. 리뷰 문서의 agy 기록은 그대로 둔다
- b) 둘 다 유지
  당장 깨지는 것은 없다

**권장 a) 로컬 사본 삭제 + AGENTS.md 추가**
하네스로 합치려는 취지와 맞고, AGENTS.md 는 어차피 필요하다

## 답

a
