---
format: 1
title: "tbox_remote 의 범위: 코어만, 코어 + 얇은 Roblox 바인딩, 네트워킹 라이브러리 중 어디까지?"
description: "tbox_remote 의 범위: 코어만, 코어 + 얇은 Roblox 바인딩, 네트워킹 라이브러리 중 어디까지? 권장 core-bind) 코어 + 얇은 바인딩"
status: active
id: Q25
urgency: soon
blocks: S15 tbox_remote 구현
recommended: core-bind
created: 2026-11-23T01:10:17.524Z
---

# Q25. tbox_remote 의 범위: 코어만, 코어 + 얇은 Roblox 바인딩, 네트워킹 라이브러리 중 어디까지?

## 맥락

`docs/remote-design.md` 2절 "층 나누기".

- 코어: 명세(`Remote.Event`, `Remote.Function`, 순수 데이터), `Remote.validate(spec, limits, ...)`, `Remote.luau(spec)`. Instance 없음, luau CLI 에서 테스트
- 바인딩: 폴더 아래 RemoteEvent/RemoteFunction 를 이름으로 찾거나 만들고 `OnServerEvent`/`OnServerInvoke` 를 코어에 연결. Studio 에서만 검증
- 네트워킹: 레이트 리밋, 미들웨어, 재시도 등

## 선택지

- core-bind) 코어 + 얇은 바인딩
  사용처마다 같은 glue 를 반복하지 않는다. 바인딩은 얇게, 훅은 onReject 만
- core) 코어만
  Studio 로만 검증할 코드를 패키지에 두지 않는다. 연결은 사용자 몫
- net) 네트워킹까지
  레이트 리밋 등 원격에 필요한 것을 한 곳에. 범위와 검증 부담이 크다

**권장 core-bind) 코어 + 얇은 바인딩**
검증 로직은 CLI 에서 다 테스트되고, 바인딩은 수십 줄이라 Studio 한 번으로 확인된다
