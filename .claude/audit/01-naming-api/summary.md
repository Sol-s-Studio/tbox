---
format: 1
title: 공개 API 네이밍 검토 - 세 계열 비교와 메인 확인
description: 세 계열 모두 Type.Tuple 개명과 잎 실패 생성자 두 이름(TypeFailure/ConstraintFailure 류)을 권함; WrapFailure, isNilable, namePattern, id 제거는 2/3
---
> Snapshot 2026-11-19. May differ from now; check current files and git log before relying on it.

같은 질문지(`prompt.md`)를 agy(Gemini 3.8 flash, empty 모드), codex(gpt-6-luna, empty 모드), sonnet 서브에이전트(다른 파일 읽기 금지)에
보냈다. 원문: `agy.md`, `codex.md`, sonnet 은 아래 요약(원문은 세션 기록 2026-11-19). 판정은 사용자 몫이며 데스크 결정으로 올렸다.

## 비교

| 대상 | agy | codex | sonnet | 메인 확인 |
| --- | --- | --- | --- | --- |
| `Type.Tuple` | `Pack` > `Group` > `Schemas` (오해 유발) | `SchemaList` > `Pack` (오해 유발) | `Members` > `List` > `Of` (나중에 비쌈) | 3/3 개명. 구현이 `table.pack` 그대로(`packages/tbox/src/types.luau:163-164`)라 `Pack` 이 동작과 맞음 |
| 잎 실패 생성자 | `TypeFailure` / `ConstraintFailure` | `TypeFailure` / `ConstraintFailure` | `TypeMismatch` / `ConstraintViolation` > `FailType` / `FailConstraint` | 3/3 이름 두 개, `Failure("type", ...)` 는 셋 다 비추천(타입 이름 충돌, 문자열 오타) |
| `FailureAt` | 유지 | `WrapFailure` | `WrapFailure` | 2/3 `WrapFailure` (위치 지정·잎 생성처럼 읽힘) |
| `canBeNil()` | `isNilable()` | 유지 | `isNilable()` | 2/3. Unsafe 옵션 `nilable` 과 어근이 다름은 사실 |
| `nameMatch` | `namePattern` | (언급 없음) | `namePattern` | 2/3. Lua 패턴(앵커 없음)이라는 점이 이름에 안 보임은 사실 |
| `schema.id` | (언급 없음) | 제거 | 제거 | 2/3. 미사용은 사실. `docs/hydration-design.md:59` 가 직렬화 필드로 언급 |
| `minLength`/`maxLength` | 유지 | `minBytes`/`maxBytes` (문자 수로 오해) | 유지 | codex 만. 바이트 단위가 맞음(`docs/api-normalization.md` 3.1) |
| `schema.tag` | 유지 | `kind` 로 (Type.Kind 와 용어 통일) | 유지, `kind` 는 Kind 객체와 겹침 | codex 만 |
| `encoding` | 유지 | `binaryEncoding` (확신 낮음) | 유지 | codex 만. 사용자 확정 이름 |
| `Singleton` | `Literal` (싱글톤 패턴과 혼동) | 유지 | 유지 | agy 만. Luau 공식 용어가 "singleton types" |
| `exactItems` | Array 에만 있어 비대칭 | 유지 | 유지 | agy 만. String/Map/시퀀스에 `exact*` 없음은 사실 |
| `failure:leaf()` | 문자열을 돌려주면 오해 | 유지 | 유지 | 기각: 사양상 Failure 객체. 질문지의 "(one-line message)" 표현이 모호했음 |
| Rect/NumberRange `min`/`max` | - | - | 의미가 이름에 안 보임, 문서 보강 | Rect 는 `Vector2` 성분별 경계, NumberRange 는 Min/Max 값 경계. 문서 문제 |
| Color3 `notInf` 없음 | - | - | 의도 확인 | 옵션 목록에 없음은 사실, 의도 여부 미확인 |

## sonnet 요약 (메인이 줄임)

1. `Failure` 생성자 충돌은 결정 필수. 이름 두 개, 단 `TypeFailure` 는 `T` 접두사(스키마 타입) 와 겹쳐 읽혀 `TypeMismatch`/`ConstraintViolation` 권장.
2. `Type.Tuple` 개명 (TypeBox 의 `Tuple` 은 고정 길이 배열 스키마). 1순위 `Members`.
3. `nameMatch` -> `namePattern`, `schema.id` 제거 검토 (미사용 공개 필드는 의미가 굳음, 나중에 추가는 breaking 아님).
4. `FailureAt` -> `WrapFailure`, `canBeNil` -> `isNilable` (취향).
유지 명시: check 계열, `luau`/`format`, `Kind`/`New`/`isSchema`, `Optional`/`Singleton`/`Unsafe`/`Partial`/`Merge`/`Map`/`Union`, Roblox 이름, 옵션 규칙, `T` 접두사.
