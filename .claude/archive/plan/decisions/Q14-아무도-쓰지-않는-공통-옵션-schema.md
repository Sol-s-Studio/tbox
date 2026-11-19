---
format: 1
title: 아무도 쓰지 않는 공통 옵션 schema.id 를 뺄까?
description: 아무도 쓰지 않는 공통 옵션 schema.id 를 뺄까? 답 keep) 유지하고 문서에 '예약' 이라고 적는다
status: archived; answered keep) 유지하고 문서에 '예약' 이라고 적는다
id: Q14
urgency: later
blocks: 없음
recommended: remove
created: 2026-11-19T08:10:37.005Z
answered: 2026-11-19T08:20:28.838Z
answer: keep
---

# Q14. 아무도 쓰지 않는 공통 옵션 schema.id 를 뺄까?

## 맥락

- codex·sonnet: 미사용 공개 필드는 사용자가 뜻을 추측해 의미가 굳는다(JSON Schema `$id` 처럼). 나중에 더하는 건 breaking 이 아니다
- 사실: 정의만 있고 아무도 안 씀(`packages/tbox/CLAUDE.md` 알려진 이슈). 보류된 hydration 설계가 직렬화 필드로 언급(`docs/hydration-design.md:59`)
- 원래 `$ref` 같은 기능을 염두에 둔 것이라면 유지할 이유가 됨

## 선택지

- remove) 뺀다
  다시 더하는 건 안 깨짐
- keep) 유지하고 문서에 '예약' 이라고 적는다
  의도한 자리를 지킴

**권장 remove) 뺀다**
빼기는 지금이 가장 싸고, 되돌리는 비용이 없다. 다만 의도를 아시는 건 사용자라 그쪽이 이기면 keep

## 코멘트

- 2026-11-19T08:20:18.504Z user: 이건 문서화 때문. API 에 대한 명세를 만드는 도구를 만들 예정임. Remote function 에 대한 명세를 적게 된다면 그것을 통해 문서화를 돕는 도구. 여기에서 $id가 없다면 모든게 inline 으로 쓰여져 보기가 어렵다.
- 2026-11-19T08:20:56.365Z agent: 이해했습니다. id 는 앞으로 만들 API 명세·문서화 도구(Remote function 명세)에서 `$id` 처럼 스키마를 이름으로 참조해, 모든 것이 inline 으로 펼쳐지지 않게 하는 자리군요. 그러면 유지가 맞습니다. 문서에는 "명세·문서화 도구가 스키마를 참조 이름으로 쓰기 위한 예약 필드. tbox 자체는 검사에 쓰지 않는다"로 적겠습니다 (packages/tbox/CLAUDE.md 알려진 이슈, README). 같은 id 를 두 스키마가 쓰면 어떻게 할지(고유성)는 그 도구를 설계할 때 정할 일로 남겨둡니다.

## 답

keep
