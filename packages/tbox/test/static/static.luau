--!strict

-- 정적 타입 계층(Type.Static<>)의 회귀 테스트. 실행하지 않고 scripts/analyze.luau 가 luau-lsp 로 분석만 한다.
-- 각 단락은 "맞는 값은 통과" 와 "틀린 값은 에러" 를 짝으로 쓴다. 에러가 나야 하는 줄은 줄 끝에 `--! expect-error`
-- 를 붙인다 (표시한 줄에서 에러가 나지 않거나, 표시하지 않은 줄에서 에러가 나면 analyze 가 실패한다).
-- "알려진 문제" 표시는 아직 고치지 않은 정적 타입 결함을 고정한 것이다 - 고치면 그 줄이 실패하므로 표시를 지운다.
-- 미사용 지역 변수 경고를 피하려고 이름 앞에 _ 를 붙인다.

const Type = require("../../src")

-- 기본형 ------------------------------------------------------------------------------------------

const number = Type.Number()
const _numberOk: Type.Static<typeof(number)> = 1
const _numberBad: Type.Static<typeof(number)> = "x" --! expect-error

const string = Type.String()
const _stringOk: Type.Static<typeof(string)> = "x"
const _stringBad: Type.Static<typeof(string)> = 1 --! expect-error

const boolean = Type.Boolean()
const _booleanOk: Type.Static<typeof(boolean)> = true
const _booleanBad: Type.Static<typeof(boolean)> = 1 --! expect-error

const singleton = Type.Singleton("x" :: "x")
const _singletonOk: Type.Static<typeof(singleton)> = "x"
const _singletonBad: Type.Static<typeof(singleton)> = "y" --! expect-error

-- 숫자 싱글톤은 숫자 리터럴 타입이 없어 정적으로는 number 다 (정확한 값은 런타임에서 검사)
const numberSingleton = Type.Singleton(5)
const _numberSingletonOk: Type.Static<typeof(numberSingleton)> = 5
const _numberSingletonBad: Type.Static<typeof(numberSingleton)> = "5" --! expect-error

-- 컨테이너 ----------------------------------------------------------------------------------------

const optional = Type.Optional(Type.Number())
const _optionalNil: Type.Static<typeof(optional)> = nil
const _optionalOk: Type.Static<typeof(optional)> = 1
const _optionalBad: Type.Static<typeof(optional)> = "x" --! expect-error

const array = Type.Array(Type.Number())
const _arrayOk: Type.Static<typeof(array)> = { 1, 2 }
const _arrayBad: Type.Static<typeof(array)> = { "x" } --! expect-error

const map = Type.Map(Type.String(), Type.Number())
const _mapOk: Type.Static<typeof(map)> = { a = 1 }
const _mapBad: Type.Static<typeof(map)> = { a = "x" } --! expect-error

const object = Type.Object({ a = Type.Number(), b = Type.Optional(Type.String()) })
const _objectOk: Type.Static<typeof(object)> = { a = 1 }
const _objectFull: Type.Static<typeof(object)> = { a = 1, b = "x" }
const _objectBad: Type.Static<typeof(object)> = { a = "x" } --! expect-error
const _objectMissing: Type.Static<typeof(object)> = { b = "x" } --! expect-error

-- 옵션을 테이블 리터럴로 넘겨도 타입 에러가 나지 않는다
-- Ref: docs/code-review-2026-10-05.md A3-02
const withOptions = Type.Object({ a = Type.Number() }, { allowUnknownProps = true })
const _withOptionsOk: Type.Static<typeof(withOptions)> = { a = 1 }
const _withOptionsBad: Type.Static<typeof(withOptions)> = { a = "x" } --! expect-error

-- Union/Merge 의 Pack 은 마지막 인자를 괄호로 감싸야 Static 이 풀린다 (아래 "알려진 문제" A4-01 참고)
const union = Type.Union(Type.Pack(Type.Number(), (Type.String())))
const _unionNumber: Type.Static<typeof(union)> = 1
const _unionString: Type.Static<typeof(union)> = "x"
const _unionBad: Type.Static<typeof(union)> = true --! expect-error

const merge = Type.Merge(Type.Pack(Type.Object({ a = Type.Number() }), (Type.Object({ b = Type.String() }))))
const _mergeOk: Type.Static<typeof(merge)> = { a = 1, b = "x" }
const _mergeBad: Type.Static<typeof(merge)> = { a = 1, b = 2 } --! expect-error

-- 스키마 타입 자체가 union 이면 각 멤버의 Static 을 합친다 (첫 멤버만 돌려주면 나머지 멤버의 값이 거부된다)
-- Ref: docs/code-review-2026-10-05.md A1-09
const function pick(flag: boolean)
    return if flag then Type.String() else Type.Number()
end
const picked = pick(true)
const _pickedString: Type.Static<typeof(picked)> = "x"
const _pickedNumber: Type.Static<typeof(picked)> = 1
const _pickedBad: Type.Static<typeof(picked)> = true --! expect-error

-- 타입이 any 인 스키마의 Static 은 any 다 (never 가 되면 컨테이너로 번진다)
-- Ref: docs/code-review-2026-10-05.md A2-02
const dynamic: any = Type.Number()
const _dynamicAny: Type.Static<typeof(dynamic)> = "anything"
const dynamicArray = Type.Array(dynamic)
const _dynamicArray: Type.Static<typeof(dynamicArray)> = { "anything", 1 }

-- 인덱서만 있는 props 테이블도 인덱서를 보존한다 (버리면 봉인된 {} 가 된다)
-- Ref: docs/code-review-2026-10-05.md A2-02
const indexedProps: { [string]: typeof(Type.Number()) } = {}
const indexed = Type.Object(indexedProps)
const indexedValue: Type.Static<typeof(indexed)> = { a = 1 }
const _indexedRead: number = indexedValue.foo
const _indexedBad: Type.Static<typeof(indexed)> = { a = "x" } --! expect-error

-- 타입이 any 인 스키마도 Merge 에 넣을 수 있다 (Merge 의 정적 검사가 any 를 거부하면 안 된다)
-- Ref: docs/code-review-2026-10-05.md agy regress RISK-4
const dynamicObject: any = Type.Object({ b = Type.String() })
const mergedDynamic = Type.Merge(Type.Pack(Type.Object({ a = Type.Number() }), dynamicObject))
const _mergedDynamic: Type.Static<typeof(mergedDynamic)> = { a = 1 }

-- Unsafe 는 정적 타입을 <<T>> 로 반드시 받는다. 생략하면 옵션 리터럴에서 타입 에러가 나는데, 생략한 Static 은 어차피
-- 의미가 없으므로 결함이 아니라 사용 규칙이다 (README/CLAUDE.md 의 Unsafe 설명 참고)
const unsafe = Type.Unsafe<<number>>({ luauType = "number" })
const _unsafeOk: Type.Static<typeof(unsafe)> = 1
const _unsafeBad: Type.Static<typeof(unsafe)> = "x" --! expect-error
const _unsafeWithoutType = Type.Unsafe({ luauType = "number" }) --! expect-error

-- 모든 스키마의 공통 타입. __inner 가 read 라서 T 에 대해 공변이다 (docs/api-normalization.md)
const _schemaAsAny: Type.Schema<unknown> = Type.Number()
const _schemaWidened: Type.Schema<number?> = Type.Number()
const _schemaNarrowed: Type.Schema<string> = Type.Number() --! expect-error
const _notASchema: Type.Schema<unknown> = 1 --! expect-error

-- 메서드 호출의 타입
const methodSchema = Type.Number()
const _fail: Type.LazyFailure? = methodSchema:check(1)
const _checkTypeFail: Type.LazyFailure? = methodSchema:checkType(1)
const _notAFailure: Type.Failure? = methodSchema:check(1) --! expect-error
const _notAMessageClosure: (() -> string)? = methodSchema:check(1) --! expect-error
const _madeFailure: Type.Failure = (methodSchema:check(1) :: Type.LazyFailure)()

-- 검사 실패: 공개 생성자와 필드, 메서드의 타입
const leafFailure: Type.Failure = Type.TypeFailure("x")
const _keyedFailure: Type.Failure = Type.ConstraintFailure("x", "key")
const _badMessage = Type.TypeFailure(1) --! expect-error
const _badDescribe = Type.ConstraintFailure(function() --! expect-error
    return "x"
end)
const _badKey = Type.TypeFailure("x", true) --! expect-error
const wrappedFailure: Type.Failure = Type.WrapFailure("a", leafFailure, "a.", "value")
const _badTarget = Type.WrapFailure("a", leafFailure, "a.", "index") --! expect-error
const _phase: Type.Phase = wrappedFailure.phase
const _badPhase: Type.Phase = "other" --! expect-error
const _message: string = wrappedFailure:message()
const _path: { string | number } = wrappedFailure:path()
const _leaf: Type.Failure = wrappedFailure:leaf()
const _isFailure: boolean = Type.isFailure(wrappedFailure)
const _isResult: boolean = methodSchema:is(1)
const _luauText: string = methodSchema:luau()
const _badLuauText: number = methodSchema:luau() --! expect-error

-- 사용자 정의 종류: 등록 없이 정적 타입을 갖고, 컨테이너 안에서도 Static 이 풀린다
const EvenKind = Type.Kind("StaticEven", {
    checkType = function(_self, value)
        if value % 2 ~= 0 then
            return function()
                return Type.TypeFailure("even number expected")
            end
        end
        return nil
    end,
    luau = function()
        return "number"
    end,
    format = function()
        return "TStaticEven"
    end,
})
const function Even(): Type.Schema<number>
    return Type.New<<Type.Schema<number>>>(EvenKind, nil, {})
end
const evens = Type.Array(Even())
const _evensOk: Type.Static<typeof(evens)> = { 2, 4 }
const _evensBad: Type.Static<typeof(evens)> = { "2" } --! expect-error
const evenField = Type.Object({ value = Even() })
const _evenFieldOk: Type.Static<typeof(evenField)> = { value = 2 }
const _evenFieldBad: Type.Static<typeof(evenField)> = { value = "2" } --! expect-error

-- Partial: 모든 필드가 T? 가 된다. 값이 있으면 원래 타입을 따라야 한다
const partialSource = Type.Object({ id = Type.Number(), name = Type.String(), note = Type.Optional(Type.String()) })
const partialSchema = Type.Partial(partialSource)
type PartialValue = Type.Static<typeof(partialSchema)>
const _partialEmpty: PartialValue = {}
const _partialSome: PartialValue = { id = 1, note = "n" }
const _partialBad: PartialValue = { id = "x" } --! expect-error
const _sourceNeedsAll: Type.Static<typeof(partialSource)> = {} --! expect-error
-- Partial 의 결과는 Object 이므로 Merge 의 멤버가 될 수 있다
const partialMerged = Type.Merge(Type.Pack(Type.Object({ key = Type.String() }), partialSchema))
type PartialMerged = Type.Static<typeof(partialMerged)>
const _partialMergedOk: PartialMerged = { key = "k" }
const _partialMergedFull: PartialMerged = { key = "k", id = 1 }
const _partialMergedBad: PartialMerged = { id = 1 } --! expect-error
const _partialMergedBadField: PartialMerged = { key = "k", id = "x" } --! expect-error
-- 같은 키는 정적으로도 뒤 구성 요소가 이긴다: Partial 을 앞에 두면 id 가 다시 필수가 된다 (런타임과 같다)
const idRequired = Type.Merge(Type.Pack(partialSchema, (Type.Object({ id = Type.Number() }))))
type IdRequired = Type.Static<typeof(idRequired)>
const _idRequiredOk: IdRequired = { id = 1 }
const _idRequiredMissing: IdRequired = { name = "x" } --! expect-error

-- unknown 인 스키마의 Static 은 unknown 이다 (never 면 어떤 값도 대입할 수 없다)
-- Ref: docs/code-review-2026-10-05.md agy regress2 NEW-02
const _unknownStatic: Type.Static<unknown> = "anything"
-- 다른 타입 함수들도 unknown 을 분해하려다 죽지 않는다
-- Ref: docs/code-review-2026-10-05.md agy regress3 BUG-05
const unknownProps: unknown = {}
const unknownObject = Type.Object(unknownProps)
const _unknownObject: Type.Static<typeof(unknownObject)> = "anything"

-- Roblox 데이터타입 -------------------------------------------------------------------------------

const vector3 = Type.Vector3()
const _vector3Ok: Type.Static<typeof(vector3)> = Vector3.new(1, 2, 3)
const _vector3Bad: Type.Static<typeof(vector3)> = 1 --! expect-error

const basePart = Type.Instance<<BasePart>>("BasePart")
const _instanceBad: Type.Static<typeof(basePart)> = 1 --! expect-error

-- EnumItem: enumType 은 Enum 만, allowedItems 는 ItemType 의 항목만 받는다
-- Ref: docs/code-review-2026-10-05.md B3-03
const material = Type.EnumItem<<Enum.Material>>(Enum.Material, { allowedItems = { Enum.Material.Plastic } })
const _materialOk: Type.Static<typeof(material)> = Enum.Material.Wood
const _materialBad: Type.Static<typeof(material)> = Enum.Font.Arial --! expect-error
const _enumTypeBad = Type.EnumItem<<Enum.Material>>("Material") --! expect-error
const _enumTypeItem = Type.EnumItem<<Enum.Material>>(Enum.Material.Plastic) --! expect-error
const _allowedBad = Type.EnumItem<<Enum.Material>>(Enum.Material, { allowedItems = { Enum.Font.Arial } }) --! expect-error
-- 타입 인자를 빼도 allowedItems 에서 ItemType 이 추론된다
const inferred = Type.EnumItem(Enum.Material, { allowedItems = { Enum.Material.Plastic } })
const _inferredOk: Type.Static<typeof(inferred)> = Enum.Material.Wood
const _inferredBad: Type.Static<typeof(inferred)> = Enum.Font.Arial --! expect-error

-- ColorSequence/ColorSequenceKeypoint 의 color 는 Color3 를 다루는 스키마만 받는다
const _sequenceColor = Type.ColorSequence({ color = Type.Color3({ clampedOnly = true }) })
const _keypointColor = Type.ColorSequenceKeypoint({ color = Type.Color3() })
const _sequenceColorBad = Type.ColorSequence({ color = Type.String() }) --! expect-error
const _keypointColorBad = Type.ColorSequenceKeypoint({ color = Type.Vector3() }) --! expect-error

-- 알려진 문제 -------------------------------------------------------------------------------------
-- 아래는 아직 고치지 않은 정적 타입 결함이다. 고치면 해당 줄이 실패한다.
-- Ref: docs/code-review-2026-10-05.md

-- A4-01: Pack 의 마지막 인자가 함수 호출이면 Static 이 풀리지 않는다 (맞는 값도 에러)
const unparenthesized = Type.Union(Type.Pack(Type.Number(), Type.String())) --! expect-error
const _unparenthesized: Type.Static<typeof(unparenthesized)> = 1 --! expect-error

-- A5-01: Singleton 필드가 스키마 안에서 두 단계 이상 중첩되면, 타입을 붙인 지역 변수에 넣는 리터럴의 "buy" 가
-- string 으로 넓혀져 올바른 값도 에러가 난다. 타입 함수(Static)의 결과가 리터럴의 양방향 추론에 두 단계 이상 전달되지
-- 않는 solver 의 한계로 보인다. 우회: 리터럴에 캐스트를 붙인다 (`"buy" :: "buy"`).
const tag = Type.Singleton("buy" :: "buy")
const tagged = Type.Array(Type.Object({ kind = tag }))
const _taggedLiteral: Type.Static<typeof(tagged)> = { { kind = "buy" } } --! expect-error
const _taggedCast: Type.Static<typeof(tagged)> = { { kind = "buy" :: "buy" } }

return nil
