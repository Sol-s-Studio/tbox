--!strict

-- test/schema/roblox/colorSequence.luau 의 mock 시나리오를 실제 ColorSequence 로 다시 돌린다
const Type = require("../../../src")
const Helper = require("../../helper")
const Common = require("../common")

const black = Color3.new(0, 0, 0)
const white = Color3.new(1, 1, 1)

const function keypoints(times: { number }): { ColorSequenceKeypoint }
    const result = {}
    for _, time in times do
        table.insert(result, ColorSequenceKeypoint.new(time, white))
    end
    return result
end

Helper.expectOk(Type.ColorSequence():checkType(ColorSequence.new(white)))
Helper.expectFail(Type.ColorSequence():checkType(123), "ColorSequence expected, but got number")
Helper.expectFail(
    Type.ColorSequence():checkType(NumberSequence.new(1)),
    "ColorSequence expected, but got NumberSequence"
)
Helper.expectFail(Type.ColorSequence():checkType(white), "ColorSequence expected, but got Color3")

const schema = Type.ColorSequence({ minKeypoints = 2, maxKeypoints = 3 })
Helper.expectOk(Common.check(schema, ColorSequence.new(black, white)))
-- 단색 생성자도 키포인트 2개(0, 1)로 펼쳐진다
Helper.expectEqual(#ColorSequence.new(white).Keypoints, 2)
Helper.expectOk(Common.check(schema, ColorSequence.new(white)))
Helper.expectFail(
    Common.check(schema, ColorSequence.new(keypoints({ 0, 0.25, 0.5, 1 }))),
    "too many keypoints. maximum allowed keypoint count is 3"
)

-- mock 의 "키포인트 1개" 시나리오는 실제로 만들 수 없다. 엔진이 생성 시점에 거부한다.
-- 대신 minKeypoints 를 3 으로 올려 같은 분기를 실제 값으로 태운다.
Helper.expectError(function()
    ColorSequence.new(keypoints({ 0 }))
end, "ColorSequence: requires at least 2 keypoints")
Helper.expectFail(
    Common.check(Type.ColorSequence({ minKeypoints = 3 }), ColorSequence.new(black, white)),
    "too few keypoints. minimum allowed keypoint count is 3"
)

-- RobloxApi.md 에서 "미확인" 으로 남겨둔 최대 키포인트 20개 제한은 실제로 존재한다 (21개부터 생성 에러)
const twenty = {}
for index = 0, 19 do
    table.insert(twenty, index / 19)
end
Helper.expectEqual(#ColorSequence.new(keypoints(twenty)).Keypoints, 20)
const twentyOne = {}
for index = 0, 20 do
    table.insert(twentyOne, index / 20)
end
Helper.expectError(function()
    ColorSequence.new(keypoints(twentyOne))
end, "ColorSequence.new(): table is too long.")

-- sortedKeypointsOnly 가 잡으려는 규칙(첫 Time 0 / 마지막 Time 1 / 비내림차순 / 최소 2개)은 전부 엔진이
-- 생성 시점에 이미 강제한다. 즉 실제 ColorSequence 값으로는 strict 검사의 실패 분기에 도달할 수 없고,
-- mock 시나리오 대신 엔진이 같은 입력을 거부한다는 것을 확인한다.
const strict = Type.ColorSequence({ sortedKeypointsOnly = true })
Helper.expectOk(Common.check(strict, ColorSequence.new(black, white)))
-- 같은 Time 이 연속되는 것(비내림차순)은 엔진도 허용하고 strict 도 통과해야 한다
Helper.expectOk(Common.check(strict, ColorSequence.new(keypoints({ 0, 0.5, 0.5, 1 }))))
Helper.expectError(function()
    ColorSequence.new(keypoints({ 0.1, 1 }))
end, "ColorSequence must start at time=0.0")
Helper.expectError(function()
    ColorSequence.new(keypoints({ 0, 0.9 }))
end, "ColorSequence must end at time=1.0")
Helper.expectError(function()
    ColorSequence.new(keypoints({ 0, 0.6, 0.3, 1 }))
end, "ColorSequence: all keypoints must be ordered by time")

-- color: 실제 값으로는 타입 단계도 태울 수 있다. 빨강을 타입 검사에서 거부하는 사용자 종류로 확인한다
const red = Color3.new(1, 0, 0)
const NotRed = Type.Kind("StudioNotRed", {
    checkType = function(_self, value)
        if typeof(value) ~= "Color3" or value == red then
            return function()
                return Type.TypeFailure("a color other than red expected")
            end
        end
        return nil
    end,
    luau = function()
        return "Color3"
    end,
    format = function()
        return "TStudioNotRed"
    end,
}, {})
const notRed = Type.ColorSequence({ color = Type.New<<Type.Schema<Color3>>>(NotRed, nil, {}) })
Helper.expectOk(notRed:checkType(ColorSequence.new(black, white)))
const redFailure = notRed:checkType(ColorSequence.new(black, red))
Helper.expectFail(
    redFailure,
    "color sequence keypoint type check failed at index 2.\n  keypoint color type check failed.\n    a color other than red expected"
)
const redPath = (redFailure :: Type.LazyFailure)():path()
Helper.expectEqual(#redPath, 2)
Helper.expectEqual(redPath[1], 2)
Helper.expectEqual(redPath[2], "Value")

-- 제약 단계: 실제 키포인트의 Value 가 Color3 스키마의 경계로 검사된다
const darkOnly = Type.ColorSequence({ color = Type.Color3({ max = Color3.new(0.5, 0.5, 0.5) }) })
Helper.expectOk(Common.check(darkOnly, ColorSequence.new(black, Color3.new(0.5, 0.5, 0.5))))
Helper.expectFail(
    Common.check(darkOnly, ColorSequence.new(black, white)),
    "color sequence keypoint constraint check failed at index 2.\n  keypoint color constraint check failed.\n    r value too big. maximum allowed r value is 0.5"
)

return true
