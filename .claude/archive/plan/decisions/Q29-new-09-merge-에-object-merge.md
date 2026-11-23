---
format: 1
title: "NEW-09: Merge 에 Object/Merge 가 아닌 사용자 종류(객체형)를 넣을 수 있게 설계할까, 지금은 제한으로 문서화하고 닫을까?"
description: "NEW-09: Merge 에 Object/Merge 가 아닌 사용자 종류(객체형)를 넣을 수 있게 설계할까, 지금은 제한으로 문서화하고 닫을까? 답 doc) 제한으로 문서화하고 닫음"
status: archived; answered doc) 제한으로 문서화하고 닫음
id: Q29
urgency: later
blocks: 없음 (문서 한 줄은 되돌리기 쉬움)
recommended: doc
created: 2026-11-23T04:23:59.150Z
answered: 2026-11-23T04:28:20.545Z
answer: doc
---

# Q29. NEW-09: Merge 에 Object/Merge 가 아닌 사용자 종류(객체형)를 넣을 수 있게 설계할까, 지금은 제한으로 문서화하고 닫을까?

## 맥락

리뷰 NEW-09 (`docs/code-review-2026-10-05.md`): `Type.Merge` 는 tag 가 Object/Merge 인 멤버만 받습니다. 런타임은 `member.tag` 로, 정적으로는 `CheckMergeable` 이 `__name` 싱글톤으로 거부합니다. `Type.Kind` 로 만든 객체형 종류는 못 들어갑니다.

- 지금 되는 것: `Type.Partial` 은 결과 tag 가 Object 라 그대로 들어감. 사용자 종류가 필요하면 Object 를 만들고 그 위에 종류를 씌우는 대신, 합칠 필드를 Object 로 두고 Merge 뒤에 사용자 종류로 감싸면 됨.
- 열려면 필요한 것: 런타임 `props` 규약(합친 뒤 검사는 Object 의 메서드를 그대로 쓰므로 Object 의미여야 함) + 정적으로는 이름 목록이 아닌 팬텀 표시(`__mergeable`) 로 바꾸는 설계. 사용 사례는 아직 없음.

## 선택지

- doc) 제한으로 문서화하고 닫음
  사용 사례가 없고 Object 로 우회 가능. README 사용자 정의 타입 절에 한 줄
- design) 팬텀 표시 + props 규약 설계
  사용자 종류도 합칠 수 있지만 설계 문서와 정적 테스트가 필요한 별도 작업

**권장 doc) 제한으로 문서화하고 닫음**
S17 에서는 권장안(문서화)으로 진행합니다. design 을 고르면 그때 별도 항목으로 뺍니다

## 답

doc
