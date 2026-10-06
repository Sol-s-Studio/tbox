--!strict

const Type = require("../../../src")
const Helper = require("../../helper")
const Def = require("../../../src/schema/roblox/dateTime")

Helper.expectFail(Type:runtimeTypeCheck(Type.DateTime(), 123), "DateTime expected, but got number")
Helper.expectEqual(Type:luauBuild(Type.DateTime()), "DateTime")
Helper.expectEqual(Type:format(Type.DateTime()), "TDateTime")

const schema = Type.DateTime({ minUnixTimestampMillis = 0, maxUnixTimestampMillis = 1000, wholeSecondsOnly = true })

Helper.expectOk(Def.runtimeConstraintChecker(schema, { UnixTimestampMillis = 0 }))
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { UnixTimestampMillis = 1500 }),
    "datetime too far in the future. maximum allowed unix timestamp millis is 1000"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(schema, { UnixTimestampMillis = -500 }),
    "datetime too far in the past. minimum allowed unix timestamp millis is 0"
)

const wholeSecondsSchema = Type.DateTime({ wholeSecondsOnly = true })
Helper.expectFail(
    Def.runtimeConstraintChecker(wholeSecondsSchema, { UnixTimestampMillis = 1234 }),
    "datetime must not have sub-second precision, but got 1234 unix timestamp millis"
)

-- Roblox 지원 범위 (대략 서기 1400 ~ 9999년) 밖은 withinRobloxRange 를 켰을 때만 걸러진다
const rangedSchema = Type.DateTime({ withinRobloxRange = true })
Helper.expectOk(Def.runtimeConstraintChecker(rangedSchema, { UnixTimestampMillis = 0 }))
Helper.expectFail(
    Def.runtimeConstraintChecker(rangedSchema, { UnixTimestampMillis = 300000000000000 }),
    "datetime out of roblox supported range (-17987443200000 ~ 253402300799999 unix timestamp millis)"
)

-- 모순된 경계 옵션은 만드는 시점에 거부한다 (agy regress2 NEW-03/04)
Helper.expectError(
    function()
        Type.DateTime({ minUnixTimestampMillis = 1000, maxUnixTimestampMillis = 0 })
    end,
    "minUnixTimestampMillis must not be greater than maxUnixTimestampMillis, but got minUnixTimestampMillis = 1000 and maxUnixTimestampMillis = 0"
)

-- 경계가 있으면 NaN 은 거부하고, 없으면 통과한다 (agy regress3 RISK-02)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.DateTime({ maxUnixTimestampMillis = 1000 }), { UnixTimestampMillis = 0 / 0 }),
    "unix timestamp millis must not be nan"
)
Helper.expectFail(
    Def.runtimeConstraintChecker(Type.DateTime({ minUnixTimestampMillis = 0 }), { UnixTimestampMillis = 0 / 0 }),
    "unix timestamp millis must not be nan"
)
Helper.expectOk(Def.runtimeConstraintChecker(Type.DateTime(), { UnixTimestampMillis = 0 / 0 }))

return true
