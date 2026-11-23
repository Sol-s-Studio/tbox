--!strict
const Types = require("@self/types")

const String = require("@self/schema/string")
const Object = require("@self/schema/json/object")
const Merge = require("@self/schema/json/merge")
const Partial = require("@self/schema/json/partial")
const Number = require("@self/schema/number")
const Boolean = require("@self/schema/boolean")
const Unsafe = require("@self/schema/unsafe")
const Nil = require("@self/schema/nil")
const Any = require("@self/schema/any")

const Optional = require("@self/schema/optional")
const Singleton = require("@self/schema/singleton")

const Array = require("@self/schema/json/array")
const Union = require("@self/schema/union")
const Map = require("@self/schema/map")
const Vector = require("@self/schema/vector")

-- Roblox 데이터타입. 이 모듈들은 Roblox 전역을 값으로 참조하지 않으므로
-- 전역이 없는 standalone luau 에서도 안전하게 로드됩니다.
const Vector2 = require("@self/schema/roblox/vector2")
const Vector3 = require("@self/schema/roblox/vector3")
const CFrame = require("@self/schema/roblox/cframe")
const Color3 = require("@self/schema/roblox/color3")
const ColorSequence = require("@self/schema/roblox/colorSequence")
const ColorSequenceKeypoint = require("@self/schema/roblox/colorSequenceKeypoint")
const NumberRange = require("@self/schema/roblox/numberRange")
const NumberSequence = require("@self/schema/roblox/numberSequence")
const NumberSequenceKeypoint = require("@self/schema/roblox/numberSequenceKeypoint")
const Rect = require("@self/schema/roblox/rect")
const Region3 = require("@self/schema/roblox/region3")
const UDim = require("@self/schema/roblox/udim")
const UDim2 = require("@self/schema/roblox/udim2")
const DateTime = require("@self/schema/roblox/dateTime")
const Instance = require("@self/schema/roblox/instance")
const Enum = require("@self/schema/roblox/enum")
const EnumItem = require("@self/schema/roblox/enumItem")

export type Static<T> = Types.Static<T>
export type Pack<Components...> = Types.Pack<Components...>

-- 스키마 공통 타입과 사용자 정의 종류 (docs/api-normalization.md). 커스텀 타입은 Type.Kind 로 종류를 정의하고
-- Type.New<<T>>(kind, options, data) 로 인스턴스를 만든다. 등록 절차가 없고 컨테이너 안에서도 그대로 동작한다
const Kind = require("@self/kind")
export type Schema<T> = Kind.Schema<T>
export type SchemaOptions = Kind.SchemaOptions
export type Failure = Kind.Failure
export type LazyFailure = Kind.LazyFailure
export type Phase = Kind.Phase
export type Kind = Kind.Kind
export type KindMethods = Kind.KindMethods

export type TString = String.TString
export type TStringOptions = String.TStringOptions
export type TObject<Props> = Object.TObject<Props>
export type TObjectOptions = Object.TObjectOptions
export type TObjectProps = Object.TObjectProps
export type TMerge<Pack> = Merge.TMerge<Pack>
export type TMergeOptions = Merge.TMergeOptions
export type TPartial<Schema> = Partial.TPartial<Schema>
export type TNumber = Number.TNumber
export type TNumberOptions = Number.TNumberOptions
export type TNumberEncoding = Number.TNumberEncoding
export type TBoolean = Boolean.TBoolean
export type TBooleanOptions = Boolean.TBooleanOptions
export type TUnsafe<T> = Unsafe.TUnsafe<T>
export type TUnsafeOptions = Unsafe.TUnsafeOptions
export type TNil = Nil.TNil
export type TNilOptions = Nil.TNilOptions
export type TAny = Any.TAny
export type TAnyOptions = Any.TAnyOptions

export type TOptional<InnerSchema> = Optional.TOptional<InnerSchema>
export type TOptionalOptions = Optional.TOptionalOptions
export type TSingleton<ConstType> = Singleton.TSingleton<ConstType>
export type TSingletonOptions = Singleton.TSingletonOptions

export type TArray<InnerSchema> = Array.TArray<InnerSchema>
export type TArrayOptions = Array.TArrayOptions
export type TUnion<Tup> = Union.TUnion<Tup>
export type TUnionOptions = Union.TUnionOptions
export type TMap<Key, Value> = Map.TMap<Key, Value>
export type TMapOptions = Map.TMapOptions
export type TVector = Vector.TVector
export type TVectorOptions = Vector.TVectorOptions

export type TVector2 = Vector2.TVector2
export type TVector2Options = Vector2.TVector2Options
export type TVector3 = Vector3.TVector3
export type TVector3Options = Vector3.TVector3Options
export type TCFrame = CFrame.TCFrame
export type TCFrameOptions = CFrame.TCFrameOptions
export type TColor3 = Color3.TColor3
export type TColor3Options = Color3.TColor3Options
export type TColorSequence = ColorSequence.TColorSequence
export type TColorSequenceOptions = ColorSequence.TColorSequenceOptions
export type TColorSequenceKeypoint = ColorSequenceKeypoint.TColorSequenceKeypoint
export type TColorSequenceKeypointOptions = ColorSequenceKeypoint.TColorSequenceKeypointOptions
export type TNumberRange = NumberRange.TNumberRange
export type TNumberRangeOptions = NumberRange.TNumberRangeOptions
export type TNumberSequence = NumberSequence.TNumberSequence
export type TNumberSequenceOptions = NumberSequence.TNumberSequenceOptions
export type TNumberSequenceKeypoint = NumberSequenceKeypoint.TNumberSequenceKeypoint
export type TNumberSequenceKeypointOptions = NumberSequenceKeypoint.TNumberSequenceKeypointOptions
export type TRect = Rect.TRect
export type TRectOptions = Rect.TRectOptions
export type TRegion3 = Region3.TRegion3
export type TRegion3Options = Region3.TRegion3Options
export type TUDim = UDim.TUDim
export type TUDimOptions = UDim.TUDimOptions
export type TUDim2 = UDim2.TUDim2
export type TUDim2Options = UDim2.TUDim2Options
export type TDateTime = DateTime.TDateTime
export type TDateTimeOptions = DateTime.TDateTimeOptions
export type TInstance<InstanceType> = Instance.TInstance<InstanceType>
export type TInstanceOptions = Instance.TInstanceOptions
export type TEnum = Enum.TEnum
export type TEnumOptions = Enum.TEnumOptions
export type TEnumItem<ItemType> = EnumItem.TEnumItem<ItemType>
export type TEnumItemOptions<ItemType> = EnumItem.TEnumItemOptions<ItemType>

const Type = {
    String = String.factory,
    Object = Object.factory,
    Merge = Merge.factory,
    Partial = Partial.factory,
    Number = Number.factory,
    Boolean = Boolean.factory,
    Unsafe = Unsafe.factory,
    Nil = Nil.factory,
    Any = Any.factory,
    Optional = Optional.factory,
    Singleton = Singleton.factory,
    Array = Array.factory,
    Union = Union.factory,
    Map = Map.factory,
    Vector = Vector.factory,
    Vector2 = Vector2.factory,
    Vector3 = Vector3.factory,
    CFrame = CFrame.factory,
    Color3 = Color3.factory,
    ColorSequence = ColorSequence.factory,
    ColorSequenceKeypoint = ColorSequenceKeypoint.factory,
    NumberRange = NumberRange.factory,
    NumberSequence = NumberSequence.factory,
    NumberSequenceKeypoint = NumberSequenceKeypoint.factory,
    Rect = Rect.factory,
    Region3 = Region3.factory,
    UDim = UDim.factory,
    UDim2 = UDim2.factory,
    DateTime = DateTime.factory,
    Instance = Instance.factory,
    Enum = Enum.factory,
    EnumItem = EnumItem.factory,
    Pack = Types.Pack,
    Kind = Kind.UserKind,
    New = Kind.New,
    isSchema = Kind.isSchema,
    -- 검사 실패 (docs/error-path-design.md). 사용자 정의 종류의 checkType/checkConstraints 가 이것으로 실패를 만든다
    TypeFailure = Kind.TypeFailure,
    ConstraintFailure = Kind.ConstraintFailure,
    WrapFailure = Kind.WrapFailure,
    isFailure = Kind.isFailure,
}

return table.freeze(Type)
