---
format: 1
title: "tbox_remote 의 범위: 코어만, 코어 + 얇은 Roblox 바인딩, 네트워킹 라이브러리 중 어디까지?"
description: "tbox_remote 의 범위: 코어만, 코어 + 얇은 Roblox 바인딩, 네트워킹 라이브러리 중 어디까지? 답 core-bind) 코어 + 얇은 바인딩"
status: archived; answered core-bind) 코어 + 얇은 바인딩
id: Q25
urgency: soon
blocks: S15 tbox_remote 구현
recommended: core-bind
created: 2026-11-23T01:10:17.524Z
answered: 2026-11-23T01:39:31.791Z
answer: core-bind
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

## 코멘트

- 2026-11-23T01:34:52.863Z user: 음. 그런데 내가 처음 생각한건 약간 fastify 같은 느낌이면서도 약간 다른 느낌인데. 이래: Define어쩌고.. ({ SendMoney: Remove.Event(Schema) }) 넣으면, 적당히 매핑을 생성해서 .SendMoney 하면 타이핑 되어있는 On/Fire 들이 있는 식이였거든. 다만 거기에 있어서 ratelimit 이나 이런거는 바로 넣진 않을것 같아. ratelimit 은 별도로 두고, 어느 곳에 물려지더라도 구현 가능한 방식 - 그러니까 요청의 대상 key 를 받아서 timewindow 를 두고 retry 시간을 구하거나 하는, 벤더 중립적인 단순 계산기 패키지를 두고, 연결자를 만들 수 있는 식. 각 요청들은 훅을 넣어서, PreProcess, PostProcess 로 받은 요청과 돌려주는 요청을 검증할 수 있는 모양이 될것 같은 느낌. 모듈 자체는 client/server 둘 다 볼 수 있는 곳에 있고, 서버쪽에서만 Replicated 에 이벤트 처음 생성을 하는 식에, 각자 모듈들이 require 해서 구현을 집어넣는 식? 다만 생각해봐야할건, 이게 노출되면 리버싱이 어마무시하게 쉬워진다는거야. 백엔드가 뭘 받고 뭘 던져주는지 따로 분석 안 해도 다 알 수 있어서. lsp 나 roblox studio 에딧에서는 타입을 볼 수 있으면서도 실 배포에서는 단순히 비어있는 방식이 가능한지 모르겠어. require("./asdf" :: "@game") 같은 식이 가능한지 보고싶음. 런타임은 비어있는것으로 퉁 치고 타입만 가져오는것이 가능한가. 그래서 이건 생각보다 복잡한 일이야.
- 2026-11-23T01:35:45.081Z user: 아마 따로 Remote.validate 함수를 안 넣어도 되도록, 일반적인 Typebox/zod 를 쓸 때 라우팅 추가하는것 처럼 프레임워크 분위기가 나도 될것 같음. 다만 로블록스의 특수성을 잘 이해해야한다는 점?
- 2026-11-23T01:36:43.896Z user: 한가지 더 생각할 점이 있어. Pre/Post 에서 우선순위를 두고 여기서 tbox_squish 를 원하는 곳에서는 넣을 수 있게 하거나 하는 방법도 있어야하지 않을까 해. 그런데 그러면 클라이언트가 보내는 바디와 받는 바디의 모양을 결국 알아야하긴 함.
- 2026-11-23T01:41:03.788Z agent: 정리하면 모양이 바뀐다: `Remote.define({ SendMoney = Remote.Event(args) })` 가 엔드포인트 맵을 만들고 `.SendMoney:on(...)`/`:fire(...)` 가 타이핑된다. 검사는 서버 `on` 안에 내장(별도 validate 없음). 요청마다 훅 체인 `pre`/`post` (우선순위 있음)로 받은 값과 돌려주는 값을 다루고, 레이트 리밋은 벤더 중립 계산기 패키지(키 + 시간창 -> 허용/재시도 시각)를 따로 두고 pre 훅으로 연결한다. squish 는 훅이 아니라 **코덱 슬롯**(wire <-> 논리 인자)으로 두는 것을 권한다: 훅은 논리 인자만 보고, 와이어 모양은 코덱만 안다. 그래야 "보내는 바디와 받는 바디 모양" 을 훅마다 다시 알 필요가 없다.
  리버싱 문제는 실험으로 확인했다(/tmp/tyreq): 타입 자리의 `typeof(require("./defs"))` 는 바이트코드에 require 가 없고 defs 파일을 지워도 실행된다. 그래서 클라이언트 번들은 정의 모듈 없이 이름 목록만 들고 `Remote.client(names) :: Remote.Client<typeof(require("../defs"))>` 로 타입만 받을 수 있다. `require(x :: "@game")` 처럼 문자열을 캐스트하는 방식은 없다(require 는 리터럴만). 남는 노출은 이벤트 이름뿐(인스턴스로 어차피 보임). 설계 문서 2절을 이 모양으로 다시 쓰고, 코덱 vs 훅 분리는 Q28 로 묻는다.
- 2026-11-23T01:41:09.862Z agent: 코어 + 얇은 바인딩이되 모양은 define 맵: `Remote.define({ Name = Remote.Event(args) })` -> 타이핑된 `:on`/`:fire`. 검사는 on 에 내장. 요청별 pre/post 훅 체인(우선순위), 레이트 리밋은 별도 계산기 패키지 + 훅 연결. 클라이언트는 이름 목록 + `typeof(require(defs))` 타입 캐스트로 정의 모듈을 배포하지 않음. 코덱(squish) 자리는 Q28

## 답

core-bind
