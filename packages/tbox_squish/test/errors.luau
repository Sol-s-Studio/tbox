--!strict

-- compile() 이 지원하지 않는 입력을 만드는 시점에 거부하는지 확인한다.

const Squish = require("../roblox_packages/squish")
const Type = require("../roblox_packages/tbox")
const TboxSquish = require("../src")
const Helper = require("./helper")

const codecs = TboxSquish.squishCodecs(Squish :: any)

-- 아직 지원하지 않는 내장 타입
for tag, schema in
    {
        Any = Type.Any(),
        Nil = Type.Nil(),
        Unsafe = Type.Unsafe<<number>>({ luauType = "number" }),
        Vector = Type.Vector(),
        Vector3 = Type.Vector3(),
    } :: { [string]: any }
do
    Helper.expectError(function()
        TboxSquish.compile(schema, codecs)
    end, `tbox_squish: unsupported schema tag '{tag}' in compile`)
end

-- 컨테이너 안쪽의 미지원 타입도 compile 시점에 드러난다
Helper.expectError(function()
    TboxSquish.compile(Type.Object({ list = Type.Array(Type.Vector()) }), codecs)
end, "tbox_squish: unsupported schema tag 'Vector' in compile")

-- 사용자 정의 종류는 codec 을 알 수 없으므로 거부한다
const EvenKind = Type.Kind("Even", {
    checkType = function(_self, _value)
        return nil
    end,
    luau = function()
        return "number"
    end,
    format = function()
        return "TEven"
    end,
})
Helper.expectError(function()
    TboxSquish.compile(Type.New<<Type.Schema<number>>>(EvenKind, nil, {}), codecs)
end, "tbox_squish: unsupported schema tag 'Even' in compile")

-- tag 만 흉내 낸 테이블은 스키마가 아니다
Helper.expectError(function()
    TboxSquish.compile({ tag = "Number" } :: any, codecs)
end, "tbox_squish: compile expects a tbox schema")

-- 어느 분기에도 맞지 않는 값을 push 하면 에러를 낸다
do
    const codec = TboxSquish.compile(Type.Union(Type.Tuple(Type.String(), (Type.Number()))), codecs)
    Helper.expectError(function()
        codec.push(Squish.cursor(), true :: any)
    end, "tbox_squish: value did not match any union branch")
end

return true
