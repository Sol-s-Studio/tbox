# 스키마 표현 재설계 — 선례 조사 (2026-10-07)

`docs/code-review-2026-10-05.md` 결정 10 의 근거 자료입니다. 지금 tbox 는 스키마가 `{ tag = "...", ... }` 순수 데이터이고
동작은 `TypeNamespace` 에 tag 로 등록된 TypeDef 에 있습니다. 컨테이너는 `defaultUntypedNamespace` 로 재귀하므로 복제한
네임스페이스의 커스텀 타입은 컨테이너 안에서 쓸 수 없습니다. 사용자는 이 구조 자체를 근본 문제로 보고, 스키마가 자기
메서드로 재귀하는 interface 구조를 원합니다. 아래는 `~/Projects` 의 선례 조사(읽기 전용) 요약입니다.

## stl-luau 의 Trait — 지금의 tbox 와 사실상 같은 구조

- 값은 `{ __type = token }` 순수 테이블, 동작은 `Trait.Impl(trait, token, impl)` 로 등록한 전역 레지스트리에 있다
  (`stl-luau/src/Trait.luau`, `.claude/papers/06-traits.md`). tag 문자열 대신 테이블 토큰이라 이름 충돌이 없다.
- 메서드/메타테이블을 **의도적으로** 버렸다 (`.claude/base/architecture.md` M0). 이유는 배열 중심 컨테이너의 성능
  (배열부 테이블에 메타테이블을 달면 인덱싱 1.59배 느림, `perf-measurements.md` §1)과 "메서드를 가질 수 없는 값에도
  인터페이스를 구현"하기 위해서다. 두 이유 모두 tbox 스키마(직접 만드는 소수의 해시 테이블)에는 약하다.
- 장점: 제3자가 바깥에서 기존 토큰에 새 trait 을 붙일 수 있다 (예: tbox_squish 가 tbox 모르게 codec 을 붙임).
- 비용: 역직렬화된 값은 토큰 정체성을 잃고, 라이브러리 사본 두 개는 서로의 값을 모른다. 타입 마커와 실제 등록이
  어긋나도 컴파일러가 잡지 못한다. 마커는 `read __type: Token<any>` 를 반드시 요구해야 한다(없으면 토큰 없는 테이블이
  타입 검사를 통과하고 런타임에 죽음).

## quad 의 Brand — 디스패치가 아니라 소속 판정

- `Brand()` 는 약한 키 집합 `Register`/`Is` 뿐이다 (`quad/quad-types/src/init.luau`, `.claude/base/brand-plan.md`).
  목적은 "데이터 타입에 부작용 없이 명시적 런타임 타이핑" — 덕 타이핑의 오탐과 Roblox userdata 인덱싱 예외를 피하려고.
- 컨테이너가 내부 스키마로 재귀하게 만들 수 없다. tbox 에서는 기껏해야 팩토리의 `isSchema` 덕 체크
  (`typeof(member.tag) == "string"`, `Util.checkSchema`) 대체 용도다.

## rbvm

Instance/signal/require 를 감싸는 프록시 계층이라 무관하다.

## tbox 에 적용한다면 (권장: 메서드 보유 스키마를 먼저 시제품으로)

- 타입별로 공유 메서드 테이블 하나를 두고 `setmetatable` 로 단다 (인스턴스마다 클로저를 복사하면 메모리 22배·생성
  20배, stl 실측). `tag` 문자열은 **데이터로 유지**한다 — tbox_squish 의 `tag` 분기, 직렬화, 필요하면 `revive(tag)` 경로를 보존.
- 컨테이너는 `inner:check(value)` 처럼 자기 메서드로 재귀한다. 네임스페이스·`clone`·`registerType` 은 디스패치
  수단으로서는 사라지고, luauBuild 대상 같은 문맥 차이는 인자(`schema:luau(ctx)`)로 옮긴다.
- 커스텀 타입은 같은 메서드를 가진 테이블이면 어디에나 들어갈 수 있다 (기본값을 채워주는 헬퍼 하나).
- 타이핑 주의 (quad `typing-limits.md` §8, stl `typing-limits.md`):
  - 메서드의 `self` 는 `any` 로 둔다. 자기 참조 메서드 시그니처를 union 안에 두면 new solver 가 다른 불일치를 무시한다.
  - 인스턴스 타입은 `Data & Iface` 교차가 아니라 `setmetatable<Data, { __index: Iface }>` 로 만든다.
  - 마커 필드는 `read` 로 둔다 (공변). 지금 `InnerType<T> = { __inner: T }` 는 `read` 가 아니라 T 에 대해 불변이다 —
    재설계와 무관하게 확인해볼 값싼 개선 후보.
  - 진단 0 개가 타입이 풀렸다는 뜻은 아니다. `--annotate` 와 음성 대조(`--! expect-error`)로 확인한다.
- Trait 는 경쟁안이 아니라 2층으로 보류한다: tbox_squish/tbox_remote 가 바깥에서 동작을 붙여야 할 때 `tag` 를 키로
  `Trait.Impl(Codec, ...)` 방식을 더한다.
- 시제품 순서: `Schema<T>` 인터페이스 타입과 Number/String/Union/Object 이식 → `test/static` 으로 `Static` 확인 →
  타입 함수의 교차 순회가 여전히 풀리는지 확인 → 나머지 이식.
