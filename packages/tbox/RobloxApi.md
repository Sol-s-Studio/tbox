# Roblox API 레퍼런스 (src/schema/roblox 구현용)

`src/schema/roblox/*.luau` 를 구현하기 위해 필요한 Roblox 데이터타입 정보만 추린 문서입니다.
출처: [Roblox/creator-docs](https://github.com/Roblox/creator-docs) `content/en-us/reference/engine/datatypes/*.yaml`
(2026-07-29 기준 main 브랜치에서 확인).

## 0. 환경 전제 (매우 중요)

- 이 저장소의 테스트는 **standalone `luau` CLI** 로 실행됩니다. 그 환경에는 `Vector3`, `CFrame`,
  `Color3` 등 **Roblox 전역이 존재하지 않습니다.** (확인함: `Vector3.new` → `attempt to index nil`)
- 따라서 roblox 스키마 모듈은 **모듈 최상위(load 시점)에서 Roblox 전역을 참조하면 안 됩니다.**
  `Color3.new(...)` 같은 호출을 상수로 캐싱하지 마세요. 요구 시점(생성자 인자로 들어온 값)만 사용합니다.
- 타입 어노테이션(`Kind.Schema<Vector3>`)은 런타임에 지워지므로 실행에는 문제가 없습니다.
  단, Roblox 타입 정의가 없는 환경의 정적 분석에서는 미해결 타입으로 보일 수 있습니다.
- 런타임 판별은 전부 `typeof(value) == "<타입명>"` 로 합니다. Roblox 밖에서는 절대 참이 되지 않으므로 안전합니다.
- `type()` 과 `typeof()` 는 다릅니다. Roblox 의 `Vector3` 는 네이티브 `vector` 로 표현되지만
  `typeof()` 는 `"Vector3"` 를 반환합니다. standalone 에서 `typeof(vector.create(1,2,3))` 는 `"vector"` 입니다
  (확인함). 기존 `src/schema/vector.luau` (네이티브 `vector`) 와 `roblox/vector3.luau` 는 별개 타입으로 다뤄야 합니다.
  **단, Roblox 안에서는 `typeof(vector.create(1,2,3))` 도 `"Vector3"` 입니다** (Studio 에서 확인). 즉 Roblox 에서는
  두 값이 구별되지 않으므로 `TVector` 는 `typeof` 가 `"vector"` 또는 `"Vector3"` 인 값을 모두 받습니다
  (아래 4절 참고).

## 1. typeof 문자열 표

| 스키마 파일 | `typeof()` 반환값 | luauBuild 출력 후보 |
| --- | --- | --- |
| `vector2.luau` | `"Vector2"` | `Vector2` |
| `vector3.luau` | `"Vector3"` | `Vector3` |
| `cframe.luau` | `"CFrame"` | `CFrame` |
| `color3.luau` | `"Color3"` | `Color3` |
| `colorSequence.luau` | `"ColorSequence"` | `ColorSequence` |
| `colorSequenceKeypoint.luau` | `"ColorSequenceKeypoint"` | `ColorSequenceKeypoint` |
| `numberRange.luau` | `"NumberRange"` | `NumberRange` |
| `numberSequence.luau` | `"NumberSequence"` | `NumberSequence` |
| `numberSequenceKeypoint.luau` | `"NumberSequenceKeypoint"` | `NumberSequenceKeypoint` |
| `rect.luau` | `"Rect"` | `Rect` |
| `region3.luau` | `"Region3"` | `Region3` |
| `udim2.luau` | `"UDim2"` | `UDim2` |
| `udim.luau` | `"UDim"` | `UDim` |
| `dateTime.luau` | `"DateTime"` | `DateTime` |
| `instance.luau` | `"Instance"` | 클래스명 (`Part`, `BasePart`, `Instance` …) |
| `enum.luau` | `"Enum"` | `Enum` |
| `enumItem.luau` | `"EnumItem"` | `Enum.<EnumName>` (예: `Enum.Material`) |

전역 `Enum` 컨테이너 자체는 `typeof(Enum) == "Enums"` 입니다 (별개 타입).

## 2. 데이터타입 상세

### 구현된 옵션 (src 기준)

아래 각 타입 절의 "제약 옵션 후보" 는 설계할 때의 후보 목록이라 실제 이름과 다를 수 있습니다 (예: DateTime 은 `min`/`max`
대신 `minUnixTimestampMillis`/`maxUnixTimestampMillis`). **실제로 있는 옵션은 이 표와 각 스키마의 `T<이름>Options` 타입이
기준입니다.** 이 표는 `src/schema/roblox/*.luau` 의 옵션 타입에서 뽑은 것이니, 옵션을 바꾸면 함께 갱신하세요.

| 스키마 | 첫 인자 | 옵션 |
| --- | --- | --- |
| `cframe.luau` | — | `minPosition`, `maxPosition`, `minPositionMagnitude`, `maxPositionMagnitude`, `notNan`, `notInf`, `orthonormalOnly`, `orthonormalEpsilon`, `rightHandedOnly` |
| `color3.luau` | — | `min`, `max`, `clampedOnly`, `notNan` |
| `colorSequence.luau` | — | `minKeypoints`, `maxKeypoints`, `sortedKeypointsOnly`, `color` (Color3 스키마) |
| `colorSequenceKeypoint.luau` | — | `minTime`, `maxTime`, `color` (Color3 스키마) |
| `dateTime.luau` | — | `minUnixTimestampMillis`, `maxUnixTimestampMillis`, `wholeSecondsOnly`, `robloxRangeOnly` |
| `enum.luau` | — | — |
| `enumItem.luau` | `enumType` | `allowedItems` |
| `instance.luau` | `className` | `exactClassOnly`, `namePattern`, `requiredChildren` |
| `numberRange.luau` | — | `min`, `max`, `minSpan`, `maxSpan`, `nonEmptyOnly` |
| `numberSequence.luau` | — | `minKeypoints`, `maxKeypoints`, `minValue`, `maxValue`, `minEnvelope`, `maxEnvelope`, `sortedKeypointsOnly` |
| `numberSequenceKeypoint.luau` | — | `minTime`, `maxTime`, `minValue`, `maxValue`, `minEnvelope`, `maxEnvelope`, `zeroEnvelopeOnly` |
| `rect.luau` | — | `min`, `max`, `minWidth`, `maxWidth`, `minHeight`, `maxHeight`, `normalizedOnly` |
| `region3.luau` | — | `minSize`, `maxSize`, `maxVolume` |
| `udim.luau` | — | `minScale`, `maxScale`, `minOffset`, `maxOffset`, `integerOffsetOnly`, `scaleOnly`, `offsetOnly` |
| `udim2.luau` | — | `minXScale`, `maxXScale`, `minXOffset`, `maxXOffset`, `minYScale`, `maxYScale`, `minYOffset`, `maxYOffset`, `minScale`, `maxScale`, `minOffset`, `maxOffset`, `integerOffsetOnly`, `scaleOnly`, `offsetOnly` |
| `vector2.luau` | — | `min`, `max`, `minMagnitude`, `maxMagnitude`, `integerOnly`, `notNan`, `notInf` |
| `vector3.luau` | — | `min`, `max`, `minMagnitude`, `maxMagnitude`, `integerOnly`, `notNan`, `notInf` |

### Vector2

- 생성자: `Vector2.new(x: number = 0, y: number = 0)`
- 상수: `Vector2.zero`, `.one`, `.xAxis`, `.yAxis`
- 프로퍼티: `X`, `Y` (number), `Magnitude` (number), `Unit` (Vector2)
- 메서드: `Cross`, `Abs`, `Ceil`, `Floor`, `Sign`, `Angle(other, isSigned)`, `Dot`, `Lerp`, `Max`, `Min`, `FuzzyEq`
- 제약 옵션 후보: `min`/`max` (Vector2 또는 성분별), `minMagnitude`/`maxMagnitude`, `integerOnly`,
  `notNan`/`notInf` (성분별 NaN/inf 검사)
- 참고: `src/schema/vector.luau` 의 magnitude/성분 min·max 검사 로직을 그대로 따라 하면 일관성이 유지됩니다.

### Vector3

- 생성자: `Vector3.new(x = 0, y = 0, z = 0)`, `Vector3.FromNormalId(normal: Enum.NormalId)`,
  `Vector3.FromAxis(axis: Enum.Axis)`
- 상수: `Vector3.zero`, `.one`, `.xAxis`, `.yAxis`, `.zAxis`
- 프로퍼티: `X`, `Y`, `Z`, `Magnitude`, `Unit`
- 메서드: `Abs`, `Ceil`, `Floor`, `Sign`, `Cross`, `Angle(other, axis?)`, `Dot`, `FuzzyEq(other, epsilon)`,
  `Lerp`, `Max(...)`, `Min(...)`
- 제약 옵션 후보: Vector2 와 동일 + z 성분

### CFrame

- 생성자 (오버로드 다수):
  `CFrame.new()`, `CFrame.new(pos: Vector3)`, `CFrame.new(pos, lookAt)`, `CFrame.new(x, y, z)`,
  `CFrame.new(x, y, z, qX, qY, qZ, qW)`, `CFrame.new(x, y, z, R00..R22)` (12 인자),
  `CFrame.lookAt(at, lookAt, up?)`, `CFrame.lookAlong(at, direction, up?)`,
  `CFrame.fromRotationBetweenVectors(from, to)`, `CFrame.fromEulerAngles(rx, ry, rz, order?)`,
  `CFrame.fromEulerAnglesXYZ`, `CFrame.fromEulerAnglesYXZ`, `CFrame.Angles`(= XYZ),
  `CFrame.fromOrientation`(= YXZ), `CFrame.fromAxisAngle(axis, rotation)`,
  `CFrame.fromMatrix(pos, vX, vY, vZ?)`
- 상수: `CFrame.identity`
- 프로퍼티: `Position`, `Rotation` (CFrame), `X`, `Y`, `Z`,
  `LookVector`, `RightVector`, `UpVector`, `XVector`, `YVector`, `ZVector`
- 메서드: `Inverse`, `Lerp`, `Orthonormalize`, `ToWorldSpace`, `ToObjectSpace`,
  `PointToWorldSpace`, `PointToObjectSpace`, `VectorToWorldSpace`, `VectorToObjectSpace`,
  `GetComponents`, `ToEulerAngles(order?)`, `ToEulerAnglesXYZ`, `ToEulerAnglesYXZ`, `ToOrientation`,
  `ToAxisAngle`, `FuzzyEq`, `AngleBetween`
- 제약 옵션: `minPosition`/`maxPosition`, `minPositionMagnitude`/`maxPositionMagnitude`, `notNan`,
  `orthonormalOnly` (+`orthonormalEpsilon`, 0 이상이어야 하고 `orthonormalOnly` 없이 주면 팩토리 에러), `rightHandedOnly`
- 주의: CFrame 은 성분이 12개라 formatter/에러 메시지는 `cf.Position` 정도만 노출하는 편이 읽기 좋습니다.

#### 회전 성분의 불변식 — `orthonormalOnly` 와 `rightHandedOnly` 를 나눈 이유

CFrame 의 회전 부분은 쿼터니언이 아니라 **9개 raw float(기저벡터 3개)** 이고, 일부 생성 경로는
이를 전혀 검증하지 않습니다. 검증 없이 통과하는 경로는 `CFrame.fromMatrix(pos, vX, vY, vZ)` (4인자)
와 12성분 `CFrame.new` 두 개뿐이며, 이것이 정확히 역직렬화 코드가 쓰는 경로입니다.
반대로 `CFrame.new(pos)`, `CFrame.Angles`, `lookAt`, 쿼터니언 생성자, 3인자 `fromMatrix`,
그리고 정상 CFrame 끼리의 곱은 항상 올바른 회전을 만듭니다.

| 옵션 | 검사 내용 | 겨냥하는 위협 |
| --- | --- | --- |
| `orthonormalOnly` | 기저벡터가 길이 1이고 서로 수직인가 (`XVector`/`YVector`/`ZVector` 의 내적이 단위행렬과 eps 이내인지 직접 검사. `FuzzyEq` 의 회전 비교는 각도 근사라 trace 를 보존하는 왜곡을 놓칠 수 있어 쓰지 않음) | 누적 부동소수 드리프트, 스케일/shear 혼입 |
| `rightHandedOnly` | 행렬식이 양수인가 (`XVector:Cross(YVector):Dot(ZVector) > 0`) | 조작·손상된 역직렬화 입력 |

둘을 합치지 않은 이유:

- 누적 오차는 행렬식을 1에서 조금 흔들 뿐 **부호를 뒤집지 못합니다.** 즉 드리프트 시나리오에서
  거울상은 나오지 않으므로, 내부 계산 결과를 검증할 때는 `orthonormalOnly` 만 켜면 충분합니다.
- 반대로 **`Orthonormalize()` 는 그람-슈미트라 손잡이를 보존하므로 거울상을 고치지 못합니다.**
  "들어온 값은 일단 정규직교화한다" 는 통상적 방어책이 유일하게 무력한 결함이라, 신뢰 경계에서는
  `rightHandedOnly` 를 따로 켜야 합니다.
- 왼손 좌표계(행렬식 -1)는 회전이 아니라 회전+거울반사입니다. 어떤 물리적 회전으로도 도달할 수 없어
  `Lerp` 중간에 납작해지고, 외적 부호가 전부 뒤집히며, `ToEulerAngles`/`ToAxisAngle`/쿼터니언 변환이
  순수 회전을 전제하므로 왕복 시 값이 조용히 바뀝니다. (단 `Inverse()` 는 직교행렬이면 부호와 무관하게
  전치와 같으므로 정상 동작합니다.)

참고로 **짐벌락은 이 두 옵션 중 어느 것으로도 잡히지 않으며, 잡을 대상도 아닙니다.** 짐벌락은
오일러각이라는 *표현법*의 특이점이지 CFrame 값의 결함이 아니고, 짐벌락 상태의 행렬도 정규직교이며
행렬식이 +1 입니다. 회전을 오일러각 3개로 저장하는 스키마를 쓰지 않는 것이 유일한 대응입니다.

### Color3

- 생성자: `Color3.new(r = 0, g = 0, b = 0)` — 성분은 0~1 부동소수,
  `Color3.fromRGB(r = 0, g = 0, b = 0)` — 0~255,
  `Color3.fromHSV(h, s, v)` — 0~1, `Color3.fromHex(hex: string)` — `"#FFFFFF"` / `"FFFFFF"` / 3자리 축약
- 프로퍼티: `R`, `G`, `B` (0~1 number)
- 메서드: `Lerp(goal, alpha)`, `ToHSV() -> (h, s, v)`, `ToHex() -> string`
- 제약 옵션 후보: `min`/`max` (Color3 또는 성분별 0~1), `clampedOnly` (성분이 0~1 밖으로 나가지 않았는지 —
  `Color3.new` 는 범위 밖 값도 그대로 저장합니다), `grayscaleOnly`, `allowedColors` 목록
- 주의: `Color3.fromRGB` 로 만든 값도 저장은 0~1 실수라 정확히 `n/255` 로 떨어지지 않습니다.
  RGB 정수 검사를 넣는다면 반올림 오차 허용치가 필요합니다.

### ColorSequenceKeypoint

- 생성자: `ColorSequenceKeypoint.new(time: number, color: Color3)`
- 프로퍼티: `Time` (0~1), `Value` (Color3)
- 제약 옵션: `minTime`/`maxTime`, `color` (Value 를 검사할 Color3 스키마, 실패 경로의 끝은 `"Value"`)

### ColorSequence

- 생성자: `ColorSequence.new(color: Color3)`, `ColorSequence.new(c0: Color3, c1: Color3)`,
  `ColorSequence.new(keypoints: {ColorSequenceKeypoint})`
- 프로퍼티: `Keypoints` — 읽기 전용 `{ColorSequenceKeypoint}`
- 엔진 강제 제약 (문서 명시):
  - 키포인트는 **최소 2개**
  - `Time` 은 **비내림차순**
  - 첫 키포인트 `Time == 0`, 마지막 키포인트 `Time == 1`
  - 최대 키포인트 개수 20 (Studio 에서 확인: 21개부터 `ColorSequence.new(): table is too long.` 에러).
    `NumberSequence` 도 같습니다
- 제약 옵션: `minKeypoints`/`maxKeypoints`, `color` (모든 키포인트의 Value 를 검사할 Color3 스키마, 실패 경로는
  `{ 키포인트 번호, "Value" }`).
  `minKeypoints`/`maxKeypoints` 는 구현됨 — 엔진 범위(2~20) 밖이거나 음수/소수, min > max 면 팩토리가 에러를 냅니다
  (`NumberSequence` 도 같음)

### NumberSequenceKeypoint

- 생성자: `NumberSequenceKeypoint.new(time, value)`, `NumberSequenceKeypoint.new(time, value, envelope)`
- 프로퍼티: `Time` (0~1), `Value` (number), `Envelope` (number, 값의 허용 변동폭)
- 제약 옵션 후보: `minValue`/`maxValue`, `minEnvelope`/`maxEnvelope`, `zeroEnvelopeOnly`.
  단독 키포인트는 음수 봉투도 저장하지만 `NumberSequence.new` 는 거부하므로(4절), 시퀀스에 넣을 키포인트라면
  `minEnvelope = 0` 으로 미리 거를 수 있습니다 (구현됨)

### NumberSequence

- 생성자: `NumberSequence.new(n: number)`, `NumberSequence.new(n0, n1)`,
  `NumberSequence.new(keypoints: {NumberSequenceKeypoint})`
- 프로퍼티: `Keypoints` — 읽기 전용 `{NumberSequenceKeypoint}`
- 제약: ColorSequence 와 동일 (최소 2개 / 비내림차순 / 0 시작 / 1 종료)
- `minValue`/`maxValue` 는 키포인트의 `Value` 만 비교하고 `Envelope` 는 보지 않습니다. ParticleEmitter 같은 소비자는
  `Value ± Envelope` 범위에서 값을 뽑으므로, 실제로 나오는 값의 범위를 제한하려면 `maxEnvelope` 를 함께 쓰거나
  경계에 여유를 두세요 (리뷰 B2-04)

### NumberRange

- 생성자: `NumberRange.new(value)` (min = max = value), `NumberRange.new(minimum, maximum)`
  — `minimum <= maximum` 이어야 하며 아니면 에러
- 프로퍼티: `Min`, `Max`
- 주의: Min/Max 는 **32비트 float** 로 저장됩니다. 아주 큰 정수는 정밀도가 손실됩니다.
- 제약 옵션 후보: `min`/`max` (전체 범위 한계), `maxSpan` (Max - Min 상한), `nonEmptyOnly` (Min == Max 금지)

### Rect

- 생성자: `Rect.new()`, `Rect.new(min: Vector2, max: Vector2)`, `Rect.new(minX, minY, maxX, maxY)`
- 프로퍼티: `Min` (Vector2), `Max` (Vector2), `Width` (number), `Height` (number)
- 제약 옵션 후보: `maxWidth`/`maxHeight`/`minWidth`/`minHeight`, `min`/`max` 경계 Vector2,
  `normalizedOnly` (Min <= Max 보장). **주의: 원래 "생성자는 이를 강제하지 않음" 으로 적었으나 틀렸습니다.**
  Studio 에서 확인한 결과 두 생성자 모두 모서리를 정규화해 저장합니다 (`Rect.new(5, 0, 0, 5)` → Min (0, 0),
  Max (5, 5)). 실제 Rect 로는 nan 성분 외에 `normalizedOnly` 에 걸리는 값을 만들 수 없습니다

### Region3

- 생성자: `Region3.new(min: Vector3, max: Vector3)`
- 프로퍼티: `CFrame` (중심), `Size` (Vector3)
- 메서드: `ExpandToGrid(resolution: number) -> Region3`
- 제약 옵션 후보: `maxSize`/`minSize` (Vector3), `maxVolume`, `alignedToGrid` (resolution 배수 여부)
- 주의: `Min`/`Max` 프로퍼티는 **없습니다.** `CFrame.Position ± Size/2` 로 계산해야 합니다.

### UDim / UDim2

- `UDim.new(scale = 0, offset = 0)` — 프로퍼티 `Scale`, `Offset`
- `UDim2.new()`, `UDim2.new(xScale, xOffset, yScale, yOffset)`, `UDim2.new(x: UDim, y: UDim)`,
  `UDim2.fromScale(xScale, yScale)`, `UDim2.fromOffset(xOffset, yOffset)`
- UDim2 프로퍼티: `X` (UDim), `Y` (UDim), `Width` (= X, UDim), `Height` (= Y, UDim)
- UDim2 메서드: `Lerp(goal, alpha)`
- 제약 옵션:
  - `UDim` — `minScale`/`maxScale`, `minOffset`/`maxOffset`, `integerOffsetOnly`,
    `scaleOnly`/`offsetOnly` (한쪽 성분이 0인지. 둘을 함께 켜면 0 값만 통과하는 모순이라 팩토리 에러, UDim2 도 같음)
  - `UDim2` — X 와 Y 는 서로 독립적인 UDim 이므로 **수치 범위 제약은 축별로 분리**되어 있습니다:
    `minXScale`/`maxXScale`/`minXOffset`/`maxXOffset`, `minYScale`/`maxYScale`/`minYOffset`/`maxYOffset`.
    UDim 과 같은 이름(`minScale`/`maxScale`/`minOffset`/`maxOffset`)도 받으며 두 축 모두의 기본값이 됩니다
    (예: `maxScale = 1` 은 `maxXScale = 1, maxYScale = 1` 과 같음). 축별 이름을 함께 주면 그 축은 축별 이름이 이깁니다.
    `integerOffsetOnly`, `scaleOnly`, `offsetOnly` 는 값 전체의 성격에 대한 제약이라 두 축에 공통 적용됩니다.
    에러 메시지에는 어느 축인지가 `x` / `y` 접두사로 붙습니다.

### DateTime

- 생성자: `DateTime.now()`, `DateTime.fromUnixTimestamp(unixTimestamp)`,
  `DateTime.fromUnixTimestampMillis(unixTimestampMillis)`,
  `DateTime.fromUniversalTime(year = 1970, month = 1, day = 1, hour = 0, minute = 0, second = 0, millisecond = 0)`,
  `DateTime.fromLocalTime(...)` (동일 시그니처),
  `DateTime.fromIsoDate(isoDate: string)` — **파싱 실패 시 `nil` 반환** (에러 아님)
- 프로퍼티: `UnixTimestamp` (초), `UnixTimestampMillis` (밀리초)
- 메서드: `ToUniversalTime() -> Dictionary`, `ToLocalTime() -> Dictionary`, `ToIsoDate() -> string`,
  `FormatUniversalTime(format, locale)`, `FormatLocalTime(format, locale)`
  - 시간 테이블 키: `Year`, `Month`, `Day`, `Hour`, `Minute`, `Second`, `Millisecond`
- 유효 범위 (문서 명시): `UnixTimestamp` 는 `-17,987,443,200` ~ `253,402,300,799`
  (밀리초는 `-17,987,443,200,000` ~ `253,402,300,799,999`) — 대략 서기 1400 ~ 9999년
- 제약 옵션 후보: `min`/`max` (DateTime 또는 unix timestamp), `notFuture`/`notPast`
  (단, 이런 옵션은 검사 시점 의존이라 순수하지 않음 — 넣을지 신중히 결정),
  `wholeSecondsOnly` (Millis % 1000 == 0)

### Instance

- 생성: `Instance.new(className: string, parent: Instance?)` — 생성 불가 클래스면 에러
- 검사에 쓰는 멤버:
  - `value.ClassName` — 정확한 클래스명 문자열
  - `value:IsA(className: string) -> boolean` — 상위 클래스 포함(공변) 검사. `IsA("Instance")` 는 항상 true
  - `value.Name`, `value.Parent`, `value:GetFullName()`, `value:IsDescendantOf(ancestor)`,
    `value:FindFirstChild(name, recursive?)`, `value:GetAttribute(name)`
- 제약 옵션 후보:
  - `className` — `IsA` 기반 (공변 허용, 기본 권장). luauBuild 결과에 그대로 들어가므로 팩토리는 평범한 식별자
    (`^[%a_][%w_]*$`, 예약어·`typeof` 제외)만 받습니다 (구현됨)
  - `exactClassOnly` — `ClassName ==` 기반. 클래스명을 생략하면 추상 클래스 `Instance` 라 모든 값을 거부하게 되므로
    명시적인 className 없이 켜면 팩토리가 에러를 냅니다 (구현됨)
  - `mustBeInDataModel` / `requireParent` — `value:IsDescendantOf(game)` 로 검사
  - `requiredChildren` (구현됨) — **이름만** 봅니다 (`FindFirstChild(name)`). 이름이 같으면 클래스가 달라도
    통과합니다 (예: `Humanoid` 라는 이름의 Folder). 클래스까지 확인하려면 직접 검사하세요 (리뷰 B2-05)
  - `requiredAttributes`
  - `namePattern` (구현됨) — `value.Name` 에 대한 **앵커 없는 Lua 패턴**입니다 (`string.match` 그대로). `"Part"` 는
    `"SpawnPartX"` 도 통과시키므로 이름 전체를 맞추려면 `"^Part$"` 처럼 `^`/`$` 를 직접 붙여야 합니다. 잘못된 패턴은
    팩토리가 빈 문자열로 한 번 돌려 보고 에러를 냅니다. 이 확인은 매칭이 멈추는 지점까지만 패턴을 읽으므로
    (`"a[b"` 는 빠져나감) 남은 오류는 검사 시점에 예외 대신 실패로 보고됩니다
- 주의:
  - 존재하지 않는 프로퍼티 인덱싱은 **에러를 던집니다.** 사용자 지정 프로퍼티를 읽을 땐 `pcall` 필수.
  - `luauBuilder` 는 클래스명을 그대로 Luau 타입으로 쓸 수 있습니다 (`Part`, `BasePart`, `Instance`).
    Roblox 타입 정의가 없는 환경에서는 미해결 타입이 되므로, `TUnsafe` 처럼 제네릭 인자로
    정적 타입을 받는 형태(`Type.Instance<<BasePart>>("BasePart")`)를 검토하세요.

### Enum / EnumItem / Enums

- 전역 `Enum` 은 `Enums` 타입의 컨테이너입니다: `typeof(Enum) == "Enums"`, `Enum:GetEnums() -> {Enum}`
- `Enum` (예: `Enum.Material`): `typeof(Enum.Material) == "Enum"`
  - `:GetEnumItems() -> {EnumItem}`
  - `:FromName(name: string) -> EnumItem?`
  - `:FromValue(value: number) -> EnumItem?`
  - `tostring(Enum.Material)` → `"Material"`
- `EnumItem` (예: `Enum.Material.Plastic`): `typeof(...) == "EnumItem"`
  - 프로퍼티: `Name` (string), `Value` (number), `EnumType` (Enum)
  - `tostring(Enum.Material.Plastic)` → `"Enum.Material.Plastic"`
- 스키마 설계 힌트:
  - `enum.luau` — 값이 Enum 컨테이너 자체인 경우 (드묾). `typeof == "Enum"` 만 확인.
  - `enumItem.luau` — 실사용 대상. 스키마에 사용자가 넘긴 Enum 객체(`Enum.Material`)를 저장하고
    `value.EnumType == schema.enumType` 으로 검사. `enumType` 은 `typeof(enumType) == "Enum"` 이어야 하며 아니면
    팩토리가 에러를 냅니다 (문자열이나 EnumItem 을 넘기면 빌드 결과와 실제 판별이 어긋나기 때문, 구현됨).
    특정 항목만 허용하려면 `allowedItems` **배열**(`{ Enum.Material.Plastic, Enum.Material.Wood }`)을 씁니다.
    값을 순회해 `==` 로 비교하므로, `{ [Enum.Material.Plastic] = true }` 같은 집합 형태나 빈 배열은
    모든 값을 거부하는 스키마가 되어 팩토리가 `allowedItems must be an array of enum items` /
    `allowedItems must not be empty` 에러로 거부합니다.
  - `luauBuilder` 는 `Enum.{tostring(schema.enumType)}` 로 만들면 Roblox 타입과 정확히 일치합니다.
  - `TODO.md` 의 열거 편의 팩토리 항목은 편의 문법 이야기입니다. 문자열 기반 열거는 지금도 `TSingleton` + `TUnion`
    조합으로 충분합니다.

## 3. 아직 파일이 없는, 추가 검토 가치가 있는 Roblox 데이터타입

(`UDim` 은 구현되어 이 목록에서 뺐습니다.)

`Ray`, `Axes`, `Faces`, `BrickColor`, `Font`, `TweenInfo`, `PhysicalProperties`,
`Vector2int16`, `Vector3int16`, `Region3int16`, `RaycastParams`, `RaycastResult`, `OverlapParams`,
`PathWaypoint`, `Random`, `Content`, `SharedTable`, `CatalogSearchParams`, `Secret`, `buffer`

이 중 실사용 빈도는 `BrickColor`, `Font`, `TweenInfo`, `Ray`, `Vector3int16` 순으로 높습니다.

## 4. Studio 에서 확인한 실제 동작 (2026-09-30, Studio Luau 0.740)

`test/studio/` 의 실제 값 테스트(`scripts/studio-bundle.luau` 로 묶어 Studio MCP 로 실행)를 만들면서 확인한 것들입니다.
mock 테스트(`test/schema/roblox/`)가 가정한 것과 다른 부분 위주로 적습니다.

- **32비트 float 저장**: `Vector2`/`Vector3`/`Color3` 성분, 키포인트 `Time`/`Value`/`Envelope`, `NumberRange.Min/Max`,
  `UDim.Scale` 은 float32 입니다. `Color3.new(0.9, 0, 0).R == 0.8999999761581421`,
  `NumberSequenceKeypoint.new(0, 0, 0.2).Envelope == 0.20000000298023224`. 그래서
  (1) 값을 그대로 보여주는 에러 메시지는 mock 버전과 문구가 달라지고,
  (2) 스키마 옵션을 64비트 숫자로 주면 경계값에서 어긋납니다: `ColorSequenceKeypoint.new(0.8, c).Time` 은
  `0.8` 보다 크고, `NumberRange.new(0, 0.1).Max` 는 `0.1` 보다 큽니다. 그래서 src 는 이런 필드(키포인트
  Time/Value/Envelope, NumberRange Min/Max, UDim/UDim2 Scale)를 숫자 옵션과 비교할 때 옵션을 `Util.toFloat32` 로
  반올림해서 비교합니다. Studio 에서 이 6개 필드 모두 저장값이 `toFloat32(경계)` 와 정확히 같음을 확인했습니다.
  (옵션을 같은 Roblox 타입으로 주는 `Vector3`/`Color3` 의 min/max 는 양쪽이 모두 float32 라 원래 어긋나지 않습니다.)
  span(`Max - Min`), magnitude(Vector2/Vector3, CFrame 위치), `Rect.Width/Height` 처럼 float32 값으로 계산한 파생값도
  경계를 `toFloat32` 로 반올림해 비교합니다. 성분 하나로 정해지는 경우(축에 평행한 벡터, 원점에 붙은 Rect, Min 이 0 인
  범위)는 이것으로 정확해집니다. **남은 한계**: 여러 성분이 섞인 파생값과 부피(곱)는 계산 과정의 오차 때문에 경계에
  딱 맞는다는 보장이 없습니다. 경계에 딱 맞는 값이 중요하면 여유를 두세요.
- **nan 은 그대로 저장**: `Vector2/Vector3/Color3/CFrame` 생성자 모두 nan 성분을 거부하지 않습니다. `Color3.new` 는
  0~1 밖 값도 그대로 저장합니다. 즉 `notNan`/`clampedOnly` 는 실제로 의미가 있습니다.
- **CFrame**: 12성분 `CFrame.new` 와 4인자 `CFrame.fromMatrix` 는 스케일/거울상 회전을 그대로 받습니다.
  거울상은 정규직교라 `orthonormalOnly` 를 통과하고 `rightHandedOnly` 에서만 걸리며, `Orthonormalize()` 뒤에도
  행렬식이 -1 로 남습니다 (2절 CFrame 의 주장이 실제로 맞음).
- **ColorSequence / NumberSequence**: 최소 2개, 첫 Time 0, 마지막 Time 1, 비내림차순, 최대 20개를 전부 생성 시점에
  에러로 강제합니다 (`ColorSequence: requires at least 2 keypoints`, `... must start at time=0.0`,
  `... must end at time=1.0`, `...: all keypoints must be ordered by time`). 같은 Time 이 연속되는 것은 허용됩니다.
  `NumberSequence` 는 음수 봉투도 거부합니다 (`NumberSequence: envelope must be non-negative`).
  따라서 실제 값으로는 `sortedKeypointsOnly` 의 실패 분기에 도달할 수 없습니다. 반면 시퀀스 밖에서 단독으로 만든
  키포인트는 Time 범위(예: 1.5)도, 음수 봉투도 막지 않습니다.
- **NumberRange**: `NumberRange.new(5, 1)` 은 `NumberRange: invalid range` 에러.
- **Region3**: `Rect` 와 달리 뒤집힌 모서리를 정규화하지 않고 음수 `Size` 로 저장합니다
  (`Region3.new((5,0,0), (0,5,5)).Size == (-5, 5, 5)`). 음수 축이 홀수 개면 `Size.X*Size.Y*Size.Z` 가 음수가 되므로
  `maxVolume` 은 부피의 절댓값으로, `maxSize`/`minSize` 는 축마다 절댓값으로 비교합니다 (예전에는 뒤집힌 영역이
  `maxVolume`/`maxSize` 를 항상 통과하고, 충분히 큰 뒤집힌 영역이 `minSize` 에서 거부됐습니다).
- **UDim / UDim2**: `Offset` 은 32비트 정수입니다. `UDim.new(0, 1.5).Offset == 1` (버림), `UDim.new(0, 3e9).Offset ==
  -2147483648` (오버플로). 따라서 `integerOffsetOnly` 는 실제 값에 대해 항상 통과합니다.
- **DateTime**: 지원 범위 밖은 생성 시점에 에러입니다 (`... UnixTimestampMillis should be between -17987443200000
  and 253402300799999.`). 즉 `robloxRangeOnly` 의 실패 분기는 실제 DateTime 으로 도달할 수 없습니다.
  `DateTime.fromUnixTimestamp(1.5)` 는 소수 초를 버려 `UnixTimestampMillis == 1000`, `fromUnixTimestampMillis(1.7)` 은 1.
  `DateTime.fromIsoDate` 는 실패 시 nil 을 돌려줍니다 (확인).
- **Instance**: 존재하지 않는 클래스명에 대한 `IsA("NotARealClass")` 는 에러 없이 false 입니다.
- **Enum / EnumItem**: `typeof(Enum) == "Enums"`, `typeof(Enum.Material) == "Enum"`, `tostring(Enum.Material) ==
  "Material"`, `tostring(Enum.Material.Plastic) == "Enum.Material.Plastic"`, EnumItem 과 Enum 은 `==` 로 비교됩니다
  (`Enum.Material:FromName("Wood") == Enum.Material.Wood`).
