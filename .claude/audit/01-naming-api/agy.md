---
format: 1
title: 공개 API 네이밍 검토 - agy (Gemini 3.8 flash) 원문
description: agy 는 Tuple->Pack, Singleton->Literal, TypeFailure/ConstraintFailure, canBeNil->isNilable, nameMatch->namePattern 을 제안
---
> Snapshot 2026-11-19. May differ from now; check current files and git log before relying on it.

질문지는 같은 폴더 `prompt.md`, 비교와 메인 확인은 `summary.md`.

Roblox Luau 환경과 TypeBox/Zod 생태계 관점에서 검토한 공개 API 네이밍 피드백입니다. 이 의견은 최종 결정을 돕기 위한 제안이며, 확신도가 낮은 항목은 별도로 표기했습니다.

---

### 1. 변경 제안 (중요도 순)

#### (1) `Type.Singleton(literal)` → `Type.Literal(literal)`
* **제안**: 1순위 `Type.Literal`, 2순위 `Type.Constant`
* **구분**: **오해 유발 (Actively misleading)**
* **이유**:
  1. TypeBox(`Type.Literal`), Zod(`z.literal`), TypeScript에 익숙한 개발자는 리터럴 값 검증 시 자연스럽게 `Literal`을 찾습니다.
  2. `Singleton`은 소프트웨어 공학에서 '싱글톤 패턴'으로 널리 알려져 있어, 단일 인스턴스 관리 객체로 오해하기 쉽습니다.

#### (2) `Type.Tuple(...)` (인자 래퍼) → `Type.Pack(...)`
* **제안**: 1순위 `Type.Pack`, 2순위 `Type.Group`, 3순위 `Type.Schemas`
* **구분**: **오해 유발 (Actively misleading)**
* **이유**:
  1. TypeBox/Zod에서 `Tuple`은 고정 길이 배열(`[T1, T2]`)을 정의하는 **스키마 팩토리**입니다. 현재 tbox의 `Type.Tuple`은 스키마가 아니라 `Union`/`Merge`의 타입 추론을 돕는 **인자 래퍼**이므로 사용자가 스키마로 착각하기 쉽습니다.
  2. Luau의 고유 개념인 '타입 팩(type pack)'과 용어가 정확히 부합하며, 추후 실제 튜플/배열 스키마 팩토리가 필요해질 때 이름 충돌을 예방합니다.

#### (3) 리프 실패 생성자 → `Type.TypeFailure` / `Type.ConstraintFailure`
* **제안**: 1순위 `Type.TypeFailure(desc)` & `Type.ConstraintFailure(desc)`, 2순위 `Type.LeafFailure(phase, desc)`
* **구분**: **오해 유발 및 충돌 방지 (Actively misleading / Collision)**
* **이유**:
  1. Luau 타입인 `Type.Failure`와 동일한 이름의 생성자 `Type.Failure(...)`를 두면 모듈 export 네임스페이스에서 타입/값 혼선이 발생합니다.
  2. 두 페이즈를 명시적인 함수로 분리하면 `"type"`/`"constraint"` 매직 스트링 오타를 방지하고 `Type.FailureAt(...)`과의 네이밍 대칭성을 유지할 수 있습니다.

#### (4) `failure:leaf()`의 반환 타입에 따른 명칭 정리
* **제안**: (문자열 반환 시) 1순위 `failure:leafMessage()`, 2순위 `failure:summary()` / (객체 반환 시) `failure:leaf()` 유지
* **구분**: **오해 유발 가능 (Actively misleading - 문자열 반환 시)**
* **이유**: *(확신도 보통)* 표 설명에 "one-line message"라고 명시되어 있습니다. 만약 Failure 객체가 아닌 포맷팅된 문자열을 반환한다면 `leaf()`라는 명칭은 노드 객체가 반환될 것이라는 기대를 깨뜨립니다.

#### (5) `schema:canBeNil()` → `schema:isNilable()`
* **제안**: 1순위 `schema:isNilable()`, 2순위 `schema:allowsNil()`
* **구분**: **선호도 및 일관성 (Preference)**
* **이유**:
  1. `Unsafe` 팩토리 옵션에서 이미 `nilable` 용어를 채택하고 있으므로 용어 통일이 필요합니다.
  2. 불리언 검사 메서드인 `schema:is()`와의 어조(`is-` 접두사)가 일치합니다.

#### (6) 소규모 옵션 명칭 정리 (그룹)
* **`Instance`의 `nameMatch` → `namePattern`** *(선호도)*: 단순 동등 비교가 아니라 Lua 패턴 문자열을 받으므로 `pattern`이 타입과 동작을 훨씬 명확히 전달합니다.
* **`Array`의 `exactItems`** *(선호도 / 확신도 낮음)*: `minItems == maxItems`의 편의 옵션인데, 동일한 단위 규칙을 공유하는 `String`(`exactLength`)이나 `Sequences`(`exactKeypoints`)에는 존재하지 않습니다. 규칙 일관성을 위해 다른 수량 옵션에도 `exact<Unit>`을 확장하거나, API 군더더기를 줄이기 위해 `min`/`max` 조합 사용을 권장하고 제거하는 방안을 고려해 볼 만합니다.

---

### 2. 그룹 간 비일관성

1. **`Unsafe({ nilable })` vs `schema:canBeNil()`**: 같은 개념(nil 수용 가능 여부)에 대해 옵션은 `nilable`, 메서드는 `canBeNil`을 사용하여 용어가 분열되어 있습니다.
2. **`Type.Tuple`의 팩토리 성격 불일치**: `Type.*` 네임스페이스의 모든 PascalCase 함수는 스키마를 반환하지만, `Type.Tuple`만 유일하게 인자 래퍼(비 스키마) 역할을 합니다.
3. **수량 옵션의 편의 속성 불일치**: `exactItems`가 `Array`에만 단독으로 존재하여 다른 수량 기반 타입(`String`, `Sequences`, `Map`)과 대칭을 이루지 않습니다.

---

### 3. 확인 후 유지할 이름 (Kept)

* **인스턴스 메서드**: `schema:check`, `schema:checkType`, `schema:checkConstraints`, `schema:is` (핵심 흐름이 직관적이며 간결함), `schema:luau`, `schema:format`, `schema:children`
* **라이브러리 표면**: `Type.Kind`, `Type.New`, `Type.isSchema`, `Type.Static`, `Type.Schema`
* **팩토리**: `String`, `Number`, `Boolean`, `Nil`, `Any`, `Optional`, `Unsafe`, `Array`, `Object`, `Map`, `Union`, `Merge`, `Partial`, Roblox 기본 데이터타입 전원 (`Vector`, `Vector3`, `CFrame`, `Instance`, `EnumItem` 등 Luau/Roblox 표준 타입명 준수)
* **옵션 및 규칙**: `<property>Only` 규칙 전원 (`validUtf8Only`, `integerOnly`, `orthonormalOnly`, `scaleOnly`, `exactClassOnly` 등), 예외 명칭인 `notNan`/`notInf`/`allowUnknownProps`, 수량 범위 접두사(`min`/`max`, `minLength`, `minItems` 등)
* **실패 구조체**: `failure:message()`, `failure:path()`, 필드명(`key`, `target`, `cause`, `branches`, `phase`), `Type.FailureAt`, `Type.isFailure`
