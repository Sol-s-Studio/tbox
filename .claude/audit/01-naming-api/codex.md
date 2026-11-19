---
format: 1
title: 공개 API 네이밍 검토 - codex (gpt-6-luna) 원문
description: codex 는 Tuple->SchemaList, minLength->minBytes, TypeFailure/ConstraintFailure, WrapFailure, tag->kind, id 제거를 제안
---
> Snapshot 2026-11-19. May differ from now; check current files and git log before relying on it.

질문지는 같은 폴더 `prompt.md`, 비교와 메인 확인은 `summary.md`.

## 바꿀 이름 — 중요도순

1. **`Type.Tuple(...)` → `Type.SchemaList(...)`** (대안: `Type.Pack(...)`)  
   실제 튜플 스키마를 만드는 것으로 오해하기 쉽지만, `Union`과 `Merge`에 스키마 여러 개를 넘기기 위한 래퍼입니다. **사용자를 적극적으로 오도할 수 있습니다.**

2. **`minLength` / `maxLength` → `minBytes` / `maxBytes`**  
   Luau 문자열의 바이트 수를 제한하므로, 보통 문자 수를 떠올리게 하는 `Length`는 잘못된 기대를 만들 수 있습니다. **적극적으로 오도할 수 있습니다.**

3. **`Type.Failure(...)` 생성자 → `Type.TypeFailure(...)` / `Type.ConstraintFailure(...)`**  
   이미 공개 타입 이름인 `Type.Failure`와 충돌합니다. 두 단계가 분리되어 있다는 점도 호출부에서 분명해집니다. **실제 API 충돌이므로 변경을 권합니다.** `Type.Failure("type", ...)`는 이름 충돌을 피하지 못합니다.

4. **`encoding` → `binaryEncoding`**  
   고정 폭 표현과 범위를 적용하는 옵션이므로, 단독 `encoding`은 문자열이나 직렬화 인코딩으로 읽힐 여지가 있습니다. **다소 오도할 수 있습니다.** 다만 사용자가 이미 숫자의 바이너리 표현을 기대한다면 현재 이름도 수용 가능합니다.

5. **`Type.FailureAt(key, cause, describe)` → `Type.WrapFailure(...)`**  
   이름만 보면 위치를 지정하거나 인덱싱하는 함수처럼 보입니다. 안쪽 실패를 감싸 경로를 추가하는 동작을 더 직접적으로 나타내면 좋겠습니다. **주로 선호 차이입니다.**

6. **`schema.tag` → `schema.kind`**  
   라이브러리에서 스키마 종류를 `Type.Kind`라고 부르므로 용어를 맞추는 편이 자연스럽습니다. `tag`는 태그된 유니온의 분기 필드로 오해될 수도 있습니다. **낮은 정도의 오해 가능성**이며, 태그 개념을 이미 널리 쓰고 있다면 유지해도 됩니다.

7. **`id` 필드 및 옵션**  
   현재 사용되지 않는다면 공개 API에서 이름만 노출하는 셈입니다. 실제 의미가 정해지기 전까지는 빼는 쪽을 권합니다. **이름의 문제가 아니라, 현재 제공되는 기능과 맞지 않는 점**이 문제입니다.

## 그룹 간 불일치

- 옵션 규칙상 문자열 길이 단위가 바이트인데 이름은 `Length`입니다. 단위 규칙을 따른다면 `Bytes`가 더 일관됩니다.
- `Type.Tuple`은 팩터리 네이밍 규칙을 따르지만, 반환값이 튜플 스키마가 아닌 인자 래퍼라는 점에서 다른 팩터리들과 의미가 다릅니다.
- 스키마 종류는 `Type.Kind`로 부르면서 인스턴스에는 `tag`를 쓰고 있습니다. 하나로 맞추면 사용자 입장에서 덜 헷갈립니다.
- 실패 API에서 타입 이름 `Failure`와 생성자 이름 후보 `Failure`가 겹칩니다. 타입과 값이 분리되더라도 Luau 사용자에게 혼동을 줄 수 있으니 구분하는 편이 낫습니다.

## 확인했고 유지할 이름

`check`, `checkType`, `checkConstraints`, `is`, `luau`, `format`, `canBeNil`, `children`, `Type.Kind`, `Type.New`, `Type.isSchema`, `Type.Static`, `Type.Schema`, `Optional`, `Singleton`, `Partial`, `allowUnknownProps`, `exactItems`, `notNan`, `notInf`, `failure:message()`, `failure:path()`, `failure:leaf()`, `Type.isFailure`.

`check`가 가장 흔한 호출이고, 타입 검사와 제약 검사를 나누는 이름도 동작을 잘 드러냅니다. 위 의견은 API 사용자의 관점에서 내린 판단이며, 특히 `encoding`과 `tag` 변경의 필요성은 확신이 낮습니다.