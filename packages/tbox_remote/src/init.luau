--!strict

-- tbox_remote 공개 모듈 (docs/remote-design.md). 코어 모듈(spec, pipeline, limits)은 Instance 를 모르고, 바인딩 모듈(server,
-- client)만 Roblox 인스턴스를 만진다. 바인딩도 Roblox 전역을 함수 안에서만 읽으므로 이 모듈은 luau CLI 에서 로드된다.

const Client = require("@self/client")
const Limits = require("@self/limits")
const Pipeline = require("@self/pipeline")
const Server = require("@self/server")
const Spec = require("@self/spec")
const Tbox = require("./roblox_packages/tbox")
const Types = require("@self/types")

export type Limits = Limits.Limits
export type Codec = Spec.Codec
export type EventOptions = Spec.EventOptions
export type FunctionOptions = Spec.FunctionOptions
export type Event<P> = Spec.Event<P>
export type Function<P, R> = Spec.Function<P, R>
export type Stage = Pipeline.Stage
export type Args = Pipeline.Args
export type HookOptions = Pipeline.HookOptions
export type ServerOptions = Pipeline.ServerOptions
export type ClientOptions = Client.ClientOptions
-- 훅이 돌려주는 거부. tbox 의 것을 그대로 다시 내보낸다 (훅을 쓰는 쪽이 tbox 타입을 따로 require 하지 않도록)
export type LazyFailure = Tbox.LazyFailure
export type Failure = Tbox.Failure

-- pre 훅의 모양. 타입 함수는 바깥 타입을 볼 수 없으므로 ServerMapOf 에 인자로 넘긴다
export type PreHook = (player: Player, args: Args) -> Tbox.LazyFailure?

-- 명세 맵에서 뽑은 서버/클라이언트 엔드포인트 타입
export type ServerMap<D> = Types.ServerMapOf<D, Player, PreHook, HookOptions?, Tbox.LazyFailure?>
export type ClientMap<D> = Types.ClientMapOf<D>
-- 설계 문서의 사용 예가 쓰는 이름 (`Remote.Client<typeof(require(shared.remotes))>`)
export type Server<D> = ServerMap<D>
export type Client<D> = ClientMap<D>

const Remote = {}

-- 명세 생성자는 spec.luau 의 함수를 그대로 쓴다. 감싸면 error level 이 한 단계 밀려 위치가 이 파일을 가리킨다.
-- Event(args, options?): args 는 Type.Pack(...) 이고 마지막 인자는 괄호로 감싼다 (tbox 의 Pack 규칙)
Remote.Event = Spec.Event
-- Function(args, returns, options?): returns 는 응답 스키마이고 checkReturns 를 켠 엔드포인트만 응답을 검사한다
Remote.Function = Spec.Function
-- define(defs): 명세 맵을 확인하고 얼려 그대로 돌려준다. 키는 RemoteEvent/RemoteFunction 의 이름이다
Remote.define = Spec.define
-- luau(spec): 핸들러 시그니처의 Luau 타입 문자열 (문서화용). 예: `(player: Player, string, number) -> ()`
Remote.luau = Spec.luau

--- Creates the server endpoint map for a `Remote.define` map under `folder`.
---
--- Finds each RemoteEvent/RemoteFunction by name under `folder` and creates it when missing. Each
--- endpoint connects to the checking pipeline on its first `:on(handler)`, so call this once per
--- folder and attach every handler at startup. `options.onReject(player, name, fail, stage)` hears
--- about every rejected request (without it they are dropped silently), and `options.limits`
--- overrides `Remote.Limits` for every endpoint. Errors on a bad map, folder or option, and when a
--- child with an endpoint's name has another class.
function Remote.server<D>(defs: D, folder: Instance, options: ServerOptions?): ServerMap<D>
    return Server(defs, folder, options)
end

--- Creates the client endpoint map for the remote names under `folder`.
---
--- Waits (`WaitForChild`) for each remote the server creates and gives it `fire`/`on` or `invoke`
--- by its class. Nothing is checked on the client. Cast the result to get types:
--- `Remote.client(names, folder) :: Remote.Client<typeof(require(path.to.remotes))>`.
--- `options.codecs` and `options.returnsCodecs` map endpoint names to the codecs of the server spec.
function Remote.client(names: { string }, folder: Instance, options: ClientOptions?): any
    return Client(names, folder, options)
end

--- Checks `value` against a size budget, without a schema.
---
--- Returns nil when it fits, otherwise a `LazyFailure` for the first exceeded limit (the walk stops
--- there, so the cost is at most the budget). `limits` overrides `Remote.Limits`; an unknown key or a
--- value below 1 raises an error, and `math.huge` turns a limit off. Metatables are not followed.
function Remote.measure(value: unknown, limits: Limits?): Tbox.LazyFailure?
    return Limits.measure(value, Limits.resolve(Limits.DEFAULT_LIMITS, limits, 3))
end

-- 크기 사전 검사의 기본값 (얼린 테이블)
Remote.Limits = Limits.DEFAULT_LIMITS

return table.freeze(Remote)
