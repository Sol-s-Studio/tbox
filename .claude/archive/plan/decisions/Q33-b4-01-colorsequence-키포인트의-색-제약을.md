---
format: 1
title: "B4-01: ColorSequence/키포인트의 색 제약을 어떤 모양으로 둘까?"
description: "B4-01: ColorSequence/키포인트의 색 제약을 어떤 모양으로 둘까? 답 a) 스키마 옵션 `color`"
status: archived; answered a) 스키마 옵션 `color`
id: Q33
urgency: blocking
blocks: B4-01 구현
recommended: a
created: 2026-11-27T02:15:51.844Z
answered: 2026-11-27T03:20:50.120Z
answer: a
---

# Q33. B4-01: ColorSequence/키포인트의 색 제약을 어떤 모양으로 둘까?

## 맥락

지금은 키포인트 색(`Value`, Color3)을 제약할 방법이 없음 (리뷰 B4-01). `RobloxApi.md` 는 "내부 Color3 스키마 위임"을 후보로 적어 둠.

**a/b (스키마를 받는 옵션)** 예:
```luau
Type.ColorSequence({ color = Type.Color3({ clampedOnly = true }) })
Type.ColorSequenceKeypoint({ color = Type.Color3({ max = ... }) })
```
- `Kind.Schema<Color3>` 면 다 받음: Color3 옵션 전부, Union, 사용자 Kind.
- 시퀀스는 키포인트마다 검사. 실패는 `WrapFailure` 로 감쌈. 경로는 `{ 3, "Value" }` (키포인트 번호 + 프로퍼티 이름, Object/Array 와 같은 규칙).
- `children()` 에 자식으로 내놓음. 그래서 Object 의 검사 순서와 나중의 hydration 이 그대로 따라옴.
- a 와 b 는 이름만 다름. `color` 는 읽기 쉽고, `value` 는 프로퍼티 이름(`Value`)과 NumberSequence 의 `minValue` 를 따름.

**c (플래그 복사)**: `minColor`/`maxColor`/`clampedColorOnly`/`notNanColor` 를 두 타입에 복사.
- NumberSequence 와 비슷한 모양이지만 옵션이 4개씩 늘고, Color3 에 옵션이 생기면 또 복사해야 함.

엔진이 키포인트 색을 0~1 로 클램프하는지는 아직 못 쟀음. tbox-test 가 열려 있지 않음(지금은 devplorer 만). 어느 안이든 결정에는 영향이 없고, 구현할 때 재서 문서에 적을 것.

## 선택지

- a) 스키마 옵션 `color`
  Color3 스키마를 그대로 재사용하고 이름이 읽기 쉬움
- b) 스키마 옵션 `value`
  프로퍼티 이름 `Value` 와 NumberSequence 의 minValue 계열을 따름
- c) 플래그 복사 (minColor 등)
  자식 스키마 없이 평평함. 대신 옵션 중복

**권장 a) 스키마 옵션 `color`**
Color3 의 검사를 한 곳에 두고 Union/사용자 Kind 까지 받음. `value` 는 NumberSequence 의 숫자 Value 와 겹쳐 읽혀서 `color` 가 덜 헷갈림

## 답

a
