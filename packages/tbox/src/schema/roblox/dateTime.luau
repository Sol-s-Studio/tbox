--!strict

const Kind = require("../../kind")
const Types = require("../../types")
const Util = require("../../util")

-- Roblox 가 지원하는 DateTime 범위 (문서 명시, 대략 서기 1400 ~ 9999년)
const MIN_UNIX_TIMESTAMP = -17987443200
const MAX_UNIX_TIMESTAMP = 253402300799
const MIN_UNIX_TIMESTAMP_MILLIS = MIN_UNIX_TIMESTAMP * 1000
const MAX_UNIX_TIMESTAMP_MILLIS = (MAX_UNIX_TIMESTAMP + 1) * 1000 - 1

export type TDateTime = {
    minUnixTimestampMillis: number?,
    maxUnixTimestampMillis: number?,
    wholeSecondsOnly: boolean?,
    robloxRangeOnly: boolean?,
} & Kind.Schema<DateTime> & Types.NamedType<"DateTime">
export type TDateTimeOptions = Types.Merge<{
    minUnixTimestampMillis: number?,
    maxUnixTimestampMillis: number?,
    wholeSecondsOnly: boolean?,
    robloxRangeOnly: boolean?,
}, Kind.SchemaOptions>

const function luauBuilder(_schema: TDateTime): string
    return "DateTime"
end

const function formatter(_schema: TDateTime): string
    return "TDateTime"
end

const function runtimeTypeChecker(_schema: TDateTime, value: any): Kind.LazyFailure?
    const ty = typeof(value)
    if ty ~= "DateTime" then
        return function()
            return Kind.TypeFailure(`DateTime expected, but got {ty}`)
        end
    end
    return nil
end

-- 주의: notFuture / notPast 같은 "검사 시점(현재 시각)에 의존하는" 옵션은 의도적으로 넣지 않는다.
-- 스키마 검사는 동일한 입력에 대해 항상 동일한 결과를 내는 순수 함수여야 하는데,
-- 현재 시각과 비교하면 같은 값이 호출 시점에 따라 통과/실패가 뒤바뀌게 된다.
const function runtimeConstraintChecker(schema: TDateTime, value: DateTime): Kind.LazyFailure?
    const millis = value.UnixTimestampMillis
    -- NaN 은 모든 비교가 거짓이라 시간 경계를 그대로 통과한다. 경계를 하나라도 지정했다면 범위 안이라고 할 수 없으므로
    -- 거부한다 (number.luau 와 같은 정책)
    if (schema.minUnixTimestampMillis or schema.maxUnixTimestampMillis) and millis ~= millis then
        return function()
            return Kind.ConstraintFailure("unix timestamp millis must not be nan")
        end
    end

    if schema.maxUnixTimestampMillis and millis > schema.maxUnixTimestampMillis then
        return function()
            return Kind.ConstraintFailure(
                `datetime too far in the future. maximum allowed unix timestamp millis is {schema.maxUnixTimestampMillis}`
            )
        end
    end

    if schema.minUnixTimestampMillis and millis < schema.minUnixTimestampMillis then
        return function()
            return Kind.ConstraintFailure(
                `datetime too far in the past. minimum allowed unix timestamp millis is {schema.minUnixTimestampMillis}`
            )
        end
    end

    if schema.wholeSecondsOnly and millis % 1000 ~= 0 then
        return function()
            return Kind.ConstraintFailure(
                `datetime must not have sub-second precision, but got {millis} unix timestamp millis`
            )
        end
    end

    if schema.robloxRangeOnly then
        if millis > MAX_UNIX_TIMESTAMP_MILLIS or millis < MIN_UNIX_TIMESTAMP_MILLIS then
            return function()
                return Kind.ConstraintFailure(
                    `datetime out of roblox supported range ({MIN_UNIX_TIMESTAMP_MILLIS} ~ {MAX_UNIX_TIMESTAMP_MILLIS} unix timestamp millis)`
                )
            end
        end
    end

    return nil
end

const DateTimeKind = Kind.Kind("DateTime", {
    checkType = runtimeTypeChecker,
    checkConstraints = runtimeConstraintChecker,
    luau = luauBuilder,
    format = formatter,
}, { "maxUnixTimestampMillis", "minUnixTimestampMillis", "robloxRangeOnly", "wholeSecondsOnly" })

--- Creates a schema for a Roblox `DateTime`.
---
--- `minUnixTimestampMillis` and `maxUnixTimestampMillis` bound `UnixTimestampMillis`.
--- `wholeSecondsOnly` rejects sub-second precision. `robloxRangeOnly` requires the engine's supported
--- range (about years 1400 to 9999), which every real DateTime already satisfies. No option depends on
--- the current time, so a value always gets the same result.
--- Errors at construction when the bounds are out of order or NaN.
const function DateTimeType(options: TDateTimeOptions?): TDateTime
    options = options or ({} :: TDateTimeOptions)
    -- 모순된 경계는 모든 값을 거부하는 스키마가 되므로 만드는 시점에 거부한다 (checkOrder 참고)
    -- Ref: docs/code-review-2026-10-05.md A1-05
    Util.checkOrder(
        "minUnixTimestampMillis",
        options.minUnixTimestampMillis,
        "maxUnixTimestampMillis",
        options.maxUnixTimestampMillis
    )
    return Kind.New<<TDateTime>>(DateTimeKind, options, {
        minUnixTimestampMillis = options.minUnixTimestampMillis,
        maxUnixTimestampMillis = options.maxUnixTimestampMillis,
        wholeSecondsOnly = options.wholeSecondsOnly,
        robloxRangeOnly = options.robloxRangeOnly,
    })
end

return table.freeze({ factory = DateTimeType, kind = DateTimeKind })
