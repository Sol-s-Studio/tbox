---
format: 1
title: luau-lsp 플러그인이 tbox 에서 거짓 진단을 내는 문제를 어떻게 할까?
description: luau-lsp 플러그인이 tbox 에서 거짓 진단을 내는 문제를 어떻게 할까? 답 a) 핀을 1.70.1 로 올리고 Roblox 모드를 맞춘다
status: archived; answered a) 핀을 1.70.1 로 올리고 Roblox 모드를 맞춘다
id: Q2
urgency: soon
blocks: S5, .luau 편집 시 진단 신뢰
recommended: a
created: 2026-11-19T07:29:52.164Z
answered: 2026-11-19T07:37:05.169Z
answer: a
---

# Q2. luau-lsp 플러그인이 tbox 에서 거짓 진단을 내는 문제를 어떻게 할까?

## 맥락

실측(`packages/tbox/src`, luau-lsp 1.69.0):
- 플러그인은 1.69.0 을 `LuauDoNotExportBrokenTypeFunction=false` 없이 띄운다 → 거짓 TypeError 49건 (`merge.luau` 등)
- 표준 모드라 Roblox 정의 파일이 없다 → Roblox 모듈에서 `Unknown type 'NumberSequence'` 등 최대 196건
- `mise run analyze` 는 둘 다 넣어서 0건
- 인계 문서 말로는 1.70.1 에선 그 플래그가 필요 없다(미측정)

## 선택지

- a) 핀을 1.70.1 로 올리고 Roblox 모드를 맞춘다
  플래그 문제가 사라진다. Roblox 정의는 LUAU_LSP_PLATFORM 이나 감지 조건 확인이 필요. 툴체인 변경이라 analyze 전체 재측정
- b) 하네스에 저장소별 플래그·정의 지정 기능 요청
  tbox 를 안 바꾼다. 다른 저장소 변경이라 그쪽 세션 몫
- c) 당분간 세션 진단은 무시하고 mise run analyze 만 믿는다
  가장 싸다. CLAUDE.md 에 한 줄 적는다

**권장 a) 핀을 1.70.1 로 올리고 Roblox 모드를 맞춘다**
거짓 진단이 그대로면 매 편집마다 잡음이고, 인계 문서도 1.70.1 이전을 전제로 정리돼 있다. 올리기 전까지는 c 를 임시로 적어둔다

## 답

a
