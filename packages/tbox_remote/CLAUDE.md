# CLAUDE.md (packages/tbox_remote)

`packages/tbox_remote` (pesde 이름 `qwreey/tbox_remote`) 에서 작업하는 에이전트를 위한 안내입니다.
워크스페이스 공통 규칙은 저장소 루트 `CLAUDE.md` 를, tbox 스키마와 실패(`LazyFailure`) 규약은 `packages/tbox/CLAUDE.md` 를
보세요. 설계는 `docs/remote-design.md` 이고 사용법은 `README.md` 입니다.

## 구조

코어는 Instance 를 모르고 luau CLI 에서 테스트합니다. 바인딩만 Roblox 인스턴스를 만지며 Studio 에서만 실행됩니다.

```
src/
  init.luau      공개 모듈 Remote (define/Event/Function/server/client/measure/luau/Limits) + 공개 타입
  spec.luau      명세 생성자와 모양 검사, define, luau(spec). 명세 판정은 약한 키 집합(isSpec, 덕 타이핑 아님)
  limits.luau    크기 사전 검사 (budgeted walk). 기본값, 한도 병합(resolve), measure/measureMany
  pipeline.luau  서버 요청 파이프라인 (Endpoint: on/pre/post/run, resolveServerOptions). Instance 없음
  types.luau     ServerMapOf/ClientMapOf 타입 함수 (런타임 값 없음)
  server.luau    바인딩: 인스턴스 찾기/만들기, 첫 on 에서 OnServerEvent/OnServerInvoke 연결, fireClient/fireAllClients
  client.luau    바인딩: WaitForChild, fire/on/invoke, 클라이언트 쪽 코덱
test/            run.luau(진입점), helper.luau, limits.luau, spec.luau, pipeline.luau, static/(정적 회귀), studio/(Play 모드 시나리오)
scripts/         analyze.luau (luau-lsp 정적 분석), studio-bundle.luau (Studio 에 보낼 청크 생성)
```

- tbox 는 `init.luau` 에서 `require("./roblox_packages/tbox")`, 그 밖의 `src/*.luau` 에서 `require("../roblox_packages/tbox")`
  입니다 (둘 다 같은 파일, 루트 CLAUDE.md 의 require 경로 규칙).
- 거부는 `onReject(player, name, fail, stage)` 하나로 알립니다. 실패는 항상 tbox 의 `LazyFailure` 이고(크기, 개수, 코덱 실패도
  `Tbox.TypeFailure`/`Tbox.WrapFailure` 로 만듦), 인자 실패는 자리 번호를 첫 키로 감쌉니다. 실패 함수 안에서 읽는 값은 검사
  시점에 지역으로 뽑아 둡니다 (tbox 와 같은 규약). 와이어나 디코더 에러 문자열 같은 입력 내용은 실패에 넣지 않습니다.
- `limits.luau` 의 순회 상태는 모듈 지역입니다. `next` 는 메타메서드를 따르지 않고 순회가 양보하지 않아 재진입이 없기
  때문입니다. 순회 안에서 사용자 코드를 부르게 바꾸면 이 전제가 깨집니다.
- 바인딩(`server.luau`, `client.luau`)은 Roblox 전역(`Instance.new`)을 함수 안에서만 읽습니다. 모듈 로드 시점에 읽으면
  luau CLI 에서 `require("../src")` 가 깨집니다. 판단 로직은 바인딩에 두지 말고 `pipeline.luau` 에 둡니다 (거기서만 테스트됨).

## 타입 함수 (types.luau)

- 타입 함수는 바깥 지역(다른 모듈의 타입 함수, 타입 별칭)을 볼 수 없습니다. 그래서 tbox 의 `Static` 을 `StaticOf` 로 다시
  두었고(`@copy-of: packages/tbox/src/types.luau#Static` 표시), `Player`, pre 훅 타입, `HookOptions?`, `LazyFailure?` 는
  `init.luau` 의 `ServerMap<D>` 가 타입 인자로 넘깁니다. **tbox 의 `Static` 을 바꾸면 `StaticOf` 도 같이 고치세요.**
- 엔드포인트 메서드를 추가하면 `ServerMapOf`/`ClientMapOf` 와 `test/static/static.luau` 를 함께 고칩니다.
- 명세 타입(`Event<P>`, `Function<P, R>`)은 얼린 테이블이라 필드가 `read` 입니다. 타입 함수는 `prop.read` 를 읽습니다.

## 실행 / 검증

```bash
mise run test-remote      # 링크를 풀어(cp -rL) 복사한 임시 디렉터리에서 luau 와 lute 로 test/run.luau
mise run analyze-remote   # luau-lsp: src 무에러 + test/static 의 --! expect-error 표시
```

- 테스트는 `require("../roblox_packages/tbox")`, `require("../src")`, 내부 모듈은 `require("../src/pipeline")` 로 가져옵니다.
  luau/lute 는 pesde 의 심볼릭 링크를 못 따라가므로 제자리에서 `luau test/run.luau` 는 실패합니다 (`packages/tbox_squish/CLAUDE.md`
  "알려진 이슈"). luau-lsp 는 링크를 따라가서 `analyze-remote` 는 제자리에서 돕니다.
- `roblox_packages/` 가 없거나 오래됐으면(tbox 의 새 공개 타입이 안 보이면) 저장소 루트에서 `pesde install` 을 실행합니다.
- pipeline 테스트는 player 자리에 아무 테이블을 넘기고, 코덱은 문자열을 쓰는 가짜 코덱입니다.
- 바인딩은 CLI 에서 실행되지 않습니다. 고치면 아래 "Studio 실측" 을 다시 돌리세요.

## Studio 실측

바인딩(`server.luau`, `client.luau`)은 Play 모드의 Server/Client DataModel 에서 `test/studio/` 시나리오로 확인합니다
(결과 표와 실측 날짜는 `docs/remote-design.md` "Studio 실측"). 테스트 전용 플레이스에서만 돌리고 플레이스에
아무것도 남기지 않습니다 (시나리오가 만든 폴더, 트리, `_G` 표식은 시나리오 자신이 지웁니다).

1. `mise run studio-bundle-remote -- test/studio/play1-server.luau > /tmp/s.luau` 처럼 `-server`/`-client` 시나리오를 청크로
   만듭니다. 청크는 두 패키지의 src 를 부모 nil 인 ModuleScript 트리로 재구성하는 `loadTree()` 뒤에 시나리오를 이어 붙인 것입니다
   (약 90KB). `-read` 시나리오는 트리가 필요 없어 그대로 보냅니다.
2. Studio MCP `start_stop_play`(is_start) 로 Play 를 시작하고 `get_studio_state` 에 Server/Client 가 보일 때까지 기다립니다.
3. `execute_luau` 를 순서대로: Server 에 `play1-server`, Client 에 `play1-client`, Server 에 `play1-server-read`. 각 호출의 반환
   문자열(`SERVER SETUP OK ...`, `CLIENT OK {...}`, `PROBE {...} / LEFTOVER nil`)을 읽습니다. `play2-*` 도 같은 순서이고 마지막에
   Client 에 `play2-client-read` 를 보냅니다.
4. `start_stop_play`(stop) 으로 Edit 로 돌아옵니다. `LEFTOVER nil` 이 아니면 플레이스에 폴더가 남은 것이니 지웁니다.
