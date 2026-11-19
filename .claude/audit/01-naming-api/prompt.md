---
format: 1
title: 공개 API 네이밍 검토 질문지
description: agy, codex, sonnet 에 똑같이 보낸 tbox 공개 API 네이밍 검토 질문지 (메서드, 팩토리, 옵션, 실패 객체)
---
> Snapshot 2026-11-19. May differ from now; check current files and git log before relying on it.

# Naming review - tbox 공개 API 전체 (아직 publish 전)

You are reviewing public API names of a Luau schema library. Judge them from the point of view of the library's USERS: Roblox game developers writing Luau (strict mode, new type solver) who validate RemoteEvent payloads, config tables and saved data. Many of them know TypeScript tools such as TypeBox and Zod. Everything you need is below - do not look for files. Reply in Korean, concisely. Put your whole answer in one message.

The library has not been published, so renaming is cheap now and expensive later. Most names were chosen by one person over time; some were confirmed recently (marked [confirmed]). You may still challenge confirmed names, but say clearly why the cost of changing is worth it. "Keep as is" is a valid and useful verdict; do not invent problems.

## Context

- tbox is to Luau what TypeBox is to TypeScript. One schema value gives four things: a static Luau type (`Type.Static<typeof(schema)>`), a runtime type check, a runtime constraint check (min/max/length...), and stringification (Luau type source, human-readable form).
- It is NOT a serializer: it never transforms values or fills defaults. `Default`, `Never`, `Intersect` are deliberately absent (do not propose them).
- Usage: `local Type = require(tbox)`, then `Type.Number({ min = 0 })`, `Type.Object({ name = Type.String() })`, `schema:check(value)`.
- Repository conventions: factories and constructors are PascalCase (`Type.Number`, `Type.New`, `Type.Kind`), other functions camelCase. Schema types are prefixed with `T` (`TNumber`, `TObject<Props>`) so a function signature shows it is about a type description, not a data container. Option-table types are `TNumberOptions` etc.
- Type checking and constraint checking are separate on purpose: `Union` picks a branch with the type check only, so constraints never change which branch is chosen. Count limits (`maxItems`) are constraints, not type checks.
- Failure results are lazy: checks return nil on success, and on failure an object whose message string is built only when asked (Union tries branches and failures are normal flow there).

## 1. Schema instance methods

| name | behavior |
| --- | --- |
| `schema:check(v)` | type check, then constraint check. Returns `Failure?` (nil = ok). The most common call [confirmed] |
| `schema:checkType(v)` | type check only (is this value of this Luau type). `Failure?` [confirmed] |
| `schema:checkConstraints(v)` | constraint check only; assumes the type check passed. `Failure?` [confirmed] |
| `schema:is(v)` | boolean version of `check` [confirmed] |
| `schema:luau()` | Luau type source string, e.g. `"{ a: string }"` |
| `schema:format()` | human-readable form, e.g. `"TArray<TString>"`; `tostring(schema)` returns the same [confirmed] |
| `schema:canBeNil()` | whether nil is accepted (Object uses it to decide optional fields) |
| `schema:children()` | list of inner schemas the check descends into (empty for leaves) |
| fields `schema.tag`, `id`, `title`, `description` | `tag` is the kind name (`"Number"`); the rest is user metadata. `id` is currently unused |

## 2. Library surface

| name | behavior |
| --- | --- |
| `Type.Kind(tag, methods, optionNames?)` | define a user schema kind: a tag plus methods (`checkType`, `luau`, `format` required). Returns a Kind |
| `Type.New<<T>>(kind, options, data)` | create a schema instance of a kind (`T` = the schema's full static type, explicit type argument syntax) |
| `Type.isSchema(v)` | whether v was made by a Kind |
| `Type.Tuple(a, b, ...)` | wraps several schemas as one argument for `Union`/`Merge` (variadic packs poison inference of the following `options` argument in the new solver) |
| `Type.Static<S>` | the Luau type a schema describes |
| `Type.Schema<T>` | common type of all schemas |

## 3. Factories (all `Type.X`)

- JSON-like: `String`, `Number`, `Boolean`, `Nil`, `Any`, `Optional(inner)`, `Singleton(literal)` (exactly one value, like a literal type), `Unsafe<<T>>({ luauType, nilable })` (no runtime check at all; you declare the static type yourself), `Array(inner)`, `Object(props)`, `Map(keySchema, valueSchema)`, `Union(Type.Tuple(...))`, `Merge(Type.Tuple(obj1, obj2))` (object composition; later keys override), `Partial(object)` (every field optional, like TypeScript Partial).
- `Vector` = Luau native `vector` type; `Vector2`, `Vector3`, `CFrame`, `Color3`, `ColorSequence`, `ColorSequenceKeypoint`, `NumberRange`, `NumberSequence`, `NumberSequenceKeypoint`, `Rect`, `Region3`, `UDim`, `UDim2`, `DateTime` = Roblox datatypes of the same names. `Instance<<BasePart>>("BasePart")`, `Enum()`, `EnumItem<<Enum.Material>>(Enum.Material)`.

## 4. Option names

Rules [confirmed]: inclusive bounds are `min`/`max` for the value itself and `min<Quantity>`/`max<Quantity>` for derived quantities; counts use the unit name (`Items` for arrays/maps, `Length` for string bytes, `Keypoints` for sequences); boolean options default to false and name the property the value must have as `<property>Only`; exceptions `notNan`/`notInf` (kept so NaN and infinity can be rejected separately) and `allowUnknownProps` (widens acceptance). Common options on every factory: `id`, `title`, `description`.

- Number: `min`, `max`, `multipleOf`, `multipleOfOffset` (value - offset must be a multiple), `notNan`, `notInf`, `encoding` (`"u8"`, `"i16le"`, `"f32le"`...: fixed binary width, also enforced as a range) [confirmed]
- String: `minLength`, `maxLength` (bytes), `validUtf8Only`
- Array: `minItems`, `maxItems`, `exactItems` [confirmed]; Map: `minItems`, `maxItems`
- Object / Merge / Partial: `allowUnknownProps` (when off, extra keys fail the type check)
- Unsafe: `luauType` (string used by `luau()`), `nilable` [confirmed]
- Vector / Vector2 / Vector3: `min`, `max` (per component), `minMagnitude`, `maxMagnitude`, `integerOnly`, `notNan`, `notInf`
- CFrame: `minPosition`, `maxPosition`, `minPositionMagnitude`, `maxPositionMagnitude`, `orthonormalOnly`, `orthonormalEpsilon` (tolerance used by orthonormalOnly), `rightHandedOnly`, `notNan`, `notInf`
- Color3: `min`, `max`, `clampedOnly` (components in [0,1]), `notNan`
- UDim / UDim2: `minScale`, `maxScale`, `minOffset`, `maxOffset`, (UDim2 also `minXScale`, `maxYOffset` ... per axis), `scaleOnly` (offset must be 0), `offsetOnly` (scale must be 0), `integerOffsetOnly`
- NumberRange: `min`, `max`, `minSpan`, `maxSpan`, `nonEmptyOnly`
- Rect: `min`, `max`, `minWidth`, `maxWidth`, `minHeight`, `maxHeight`, `normalizedOnly` (Min <= Max on both axes)
- Region3: `minSize`, `maxSize`, `maxVolume`
- Sequences: `minKeypoints`, `maxKeypoints`, `sortedKeypointsOnly`; NumberSequence also `minValue`, `maxValue`, `minEnvelope`, `maxEnvelope`; keypoints `minTime`, `maxTime`, `zeroEnvelopeOnly`
- DateTime: `minUnixTimestampMillis`, `maxUnixTimestampMillis`, `robloxRangeOnly`, `wholeSecondsOnly`
- Instance: `exactClassOnly` (ClassName equality instead of IsA), `nameMatch` (Lua pattern on Name), `requiredChildren` (child names that must exist); EnumItem: `allowedItems`

## 5. New: structured failure (about to be implemented)

Checks will return a failure object instead of a message closure. A failure is a linked chain from the outermost container to the innermost cause.

| name | behavior |
| --- | --- |
| `failure:message()` | full indented multi-line message (built lazily) |
| `failure:path()` | keys from outside to inside, e.g. `{ "items", 2, "price" }`; stops at a Union |
| `failure:leaf()` | innermost failure (one-line message) |
| field `key` | the key this step descended into (field name, array index, map key); nil on leaves |
| field `target` | Map steps only: `"key"` (the key itself was wrong) or `"value"` (the value at that key was wrong) |
| field `cause` | inner failure; nil on leaves |
| field `branches` | Union: list of per-branch failures |
| field `phase` | `"type"` or `"constraint"` on every node. A leaf gets it when created; a wrapping step copies its cause's phase |
| leaf constructor | user kinds create a leaf failure; `describe` is a string or a function returning one. Being decided: two names, one per phase (e.g. `Type.TypeFailure(describe)` / `Type.ConstraintFailure(describe)`), or one name with a phase argument (e.g. `Type.Failure("type", describe)`). PascalCase because it is a constructor |
| `Type.FailureAt(key, cause, describe)` | wrap an inner failure one step down at `key` (nil key = a wrapper that adds no path step, like Optional) |
| `Type.isFailure(v)` | whether v is a failure object |

Note a collision to judge: the exported Luau type is `Type.Failure`; a constructor named `Type.Failure(...)` would share the name.

## What to answer

1. The names you would change, most important first. For each: current name, your proposal (ranked shortlist, you may give one of your own), one or two reasons, and whether it would actively mislead a user or is only a preference. Group small things together.
2. Inconsistencies between groups (for example a rule that one area breaks).
3. Names you specifically checked and would keep, in one short list (so silence is not mistaken for approval).
Keep the whole answer under about 1,200 words.
