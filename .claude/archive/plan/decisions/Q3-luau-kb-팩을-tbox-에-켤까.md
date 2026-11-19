---
format: 1
title: luau-kb 팩을 tbox 에 켤까?
description: luau-kb 팩을 tbox 에 켤까? 답 a) 규칙 + 스킬 (coderag.toml + adapt)
status: archived; answered a) 규칙 + 스킬 (coderag.toml + adapt)
id: Q3
urgency: later
blocks: S6
recommended: a
created: 2026-11-19T07:29:56.166Z
answered: 2026-11-19T07:37:05.169Z
answer: a
---

# Q3. luau-kb 팩을 tbox 에 켤까?

## 맥락

- `coderag.toml` 에 `[[packs]] name = "luau-kb"` 를 넣으면 `.luau` 를 만질 때 luau 규칙이 실린다
- 스킬까지 쓰려면 `coderag adapt --harness claude` 가 `.claude/settings.json` 에 플러그인을 켠다. 지금 사용자 설정에선 `luau-kb@qwreey-harness` 가 꺼져 있음
- adapt 가 `.coderag/` 를 만들면 `.gitignore` 에 넣는다

## 선택지

- a) 규칙 + 스킬 (coderag.toml + adapt)
  이번 정정들의 근거가 이 팩에 있다
- b) 규칙만 (coderag.toml)
  플러그인 설치는 나중에
- c) 안 켠다

**권장 a) 규칙 + 스킬 (coderag.toml + adapt)**
stl-luau 등과 공유하는 Luau 지식을 한곳에서 받으려는 취지

## 답

a
