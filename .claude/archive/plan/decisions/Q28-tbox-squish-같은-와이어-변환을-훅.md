---
format: 1
title: tbox_squish 같은 와이어 변환을 훅(pre/post)으로 둘까, 별도 코덱 슬롯으로 둘까?
description: tbox_squish 같은 와이어 변환을 훅(pre/post)으로 둘까, 별도 코덱 슬롯으로 둘까? 답 codec) 별도 코덱 슬롯
status: archived; answered codec) 별도 코덱 슬롯
id: Q28
urgency: soon
blocks: S15 엔드포인트 파이프라인 모양
recommended: codec
created: 2026-11-23T01:41:28.980Z
answered: 2026-11-23T01:42:32.190Z
answer: codec
---

# Q28. tbox_squish 같은 와이어 변환을 훅(pre/post)으로 둘까, 별도 코덱 슬롯으로 둘까?

## 맥락

Q25 코멘트의 "Pre/Post 에 우선순위를 두고 squish 를 원하는 곳에 넣는다" 에 대한 갈림길. 문제는 squish 가 끼면 와이어 바디(buffer 하나)와 논리 인자(`Type.Pack` 의 여러 값)의 모양이 달라져, 훅마다 어느 모양을 보는지 알아야 한다는 점.

- 코덱 슬롯: 엔드포인트에 `codec` 하나(기본은 항등: 인자 그대로). 서버는 "코덱의 디코드 전 상한 검사 -> decode -> measure -> 스키마 검사 -> pre 훅 -> 핸들러 -> post 훅 -> encode". 훅은 항상 논리 인자만 본다
- 훅으로: pre/post 가 우선순위로 정렬되고 squish 디코드가 가장 앞 pre, 인코드가 가장 뒤 post. 유연하지만 훅이 와이어 모양을 알아야 하고 스키마 검사가 어느 훅 사이에 들어가는지 규칙이 필요

## 선택지

- codec) 별도 코덱 슬롯
  훅은 논리 인자만 본다. 와이어 모양은 코덱 하나만 알고, 디코드 전 상한도 코덱이 가져온다
- hook) 우선순위 훅으로
  개념이 하나(훅)로 줄어든다. 대신 훅마다 보는 모양이 달라 규약이 복잡

**권장 codec) 별도 코덱 슬롯**
"클라이언트가 보내는 바디와 받는 바디의 모양을 결국 알아야 한다" 는 문제를 코덱 한 곳에 가둔다

## 답

codec
