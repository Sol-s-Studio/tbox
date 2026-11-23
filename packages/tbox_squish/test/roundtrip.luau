--!strict

-- compile() 이 만든 Codec 으로 실제 값을 buffer 에 넣었다 빼서 같은 값이 나오는지 확인한다.
-- Codecs 는 squishCodecs(anexpia/squish) 로 만든다 - 어댑터와 compile 을 함께 검증한다.

const Squish = require("../roblox_packages/squish")
const Type = require("../roblox_packages/tbox")
const TboxSquish = require("../src")
const Helper = require("./helper")

const codecs = TboxSquish.squishCodecs(Squish :: any)

-- 값을 직렬화한 buffer 와, 그 buffer 에서 되읽은 값을 돌려준다. 되읽은 뒤 cursor 가 끝까지 소비됐는지도 본다
const function roundTrip(schema: any, value: any): (any, buffer)
    const codec = TboxSquish.compile(schema, codecs)
    const writer = Squish.cursor()
    codec.push(writer, value)
    const buf = Squish.tobuffer(writer)
    const reader = Squish.frombuffer(buf)
    const result = codec.pop(reader)
    Helper.expectEqual(reader.pos, 0, "bytes left unread")
    return result, buf
end

const function expectRoundTrip(schema: any, value: any, label: string)
    -- 왕복시키는 값은 스키마를 만족해야 한다 (tbox_squish 는 검증하지 않으므로 테스트가 대신 확인)
    const failure = schema:check(value)
    if failure then
        error(`{label}: test value does not satisfy the schema: {failure:message()}`, 2)
    end
    const result = roundTrip(schema, value)
    Helper.expectEqual(result, value, label)
end

-- ── 기본 타입 ────────────────────────────────────────────────────────────────────────────────────
for _, value in { 0, 1, -1, 255, 65536, -2147483648, 1.5, -0.1, 1e300, math.huge, -math.huge, 0 / 0 } do
    expectRoundTrip(Type.Number(), value, `number {value}`)
end
for _, value in { "", "a", "한글", "a\0b", string.rep("x", 1000) } do
    expectRoundTrip(Type.String(), value, `string of {#value} bytes`)
end
expectRoundTrip(Type.Boolean(), true, "true")
expectRoundTrip(Type.Boolean(), false, "false")

-- encoding 이 있으면 그 고정 폭으로 쓴다
const widths = { i8 = 1, u8 = 1, i16le = 2, u16le = 2, i32le = 4, u32le = 4, f32le = 4, f64le = 8 }
const samples = {
    i8 = -128,
    u8 = 255,
    i16le = -32768,
    u16le = 65535,
    i32le = -2147483648,
    u32le = 4294967295,
    f32le = 0.5,
    f64le = 0.1,
}
for encoding, width in widths do
    const schema = Type.Number({ encoding = encoding :: any })
    const result, buf = roundTrip(schema, samples[encoding])
    Helper.expectEqual(result, samples[encoding], `encoding {encoding}`)
    Helper.expectEqual(buffer.len(buf), width, `encoding {encoding} width`)
end

-- Singleton 은 값이 스키마에 고정돼 있어 buffer 에 아무것도 쓰지 않는다
do
    const result, buf = roundTrip(Type.Singleton("fixed" :: "fixed"), "fixed")
    Helper.expectEqual(result, "fixed")
    Helper.expectEqual(buffer.len(buf), 0, "singleton bytes")
end

-- ── 컨테이너 ─────────────────────────────────────────────────────────────────────────────────────
expectRoundTrip(Type.Optional(Type.String()), nil, "optional nil")
expectRoundTrip(Type.Optional(Type.String()), "x", "optional value")

expectRoundTrip(Type.Array(Type.Number()), {}, "empty array")
expectRoundTrip(Type.Array(Type.Number()), { 1, 2, 3 }, "array")
expectRoundTrip(Type.Array(Type.Array(Type.String())), { { "a" }, {}, { "b", "c" } }, "nested array")

-- exactItems 배열은 길이를 쓰지 않는다 (원소 3개 x u8 1바이트)
do
    const schema = Type.Array(Type.Number({ encoding = "u8" }), { exactItems = 3 })
    const result, buf = roundTrip(schema, { 1, 2, 3 })
    Helper.expectEqual(result, { 1, 2, 3 }, "exactItems array")
    Helper.expectEqual(buffer.len(buf), 3, "exactItems array bytes")
end

const Item = Type.Object({
    id = Type.Number({ encoding = "u16le" }),
    name = Type.String(),
    tags = Type.Optional(Type.Array(Type.String())),
})
expectRoundTrip(Item, { id = 7, name = "sword", tags = { "sharp" } }, "object")
expectRoundTrip(Item, { id = 7, name = "sword" }, "object with missing optional field")
expectRoundTrip(Type.Array(Item), { { id = 1, name = "a" }, { id = 2, name = "b", tags = {} } }, "array of objects")

-- Partial 의 결과는 Object 라서 그대로 컴파일된다
expectRoundTrip(Type.Partial(Item), { name = "sword" }, "partial")
expectRoundTrip(Type.Partial(Item), {}, "empty partial")

const Merged = Type.Merge(Type.Pack(Item, (Type.Object({ price = Type.Number() }))))
expectRoundTrip(Merged, { id = 1, name = "a", price = 9.5 }, "merge")

expectRoundTrip(Type.Map(Type.String(), Type.Number()), { a = 1, b = 2 }, "map")
expectRoundTrip(Type.Map(Type.String(), Type.Number()), {}, "empty map")
expectRoundTrip(
    Type.Map(Type.Number(), Type.Array(Type.Boolean())),
    { [1] = { true }, [5] = {} },
    "map with number keys"
)

-- ── Union ────────────────────────────────────────────────────────────────────────────────────────
const StringOrNumber = Type.Union(Type.Pack(Type.String(), (Type.Number())))
expectRoundTrip(StringOrNumber, "text", "union first branch")
expectRoundTrip(StringOrNumber, 42, "union second branch")

-- 태그 필드로 구분되는 Object 분기. 분기는 tbox 의 타입 검사와 같은 규칙(첫 일치)으로 고른다
const Event = Type.Union(
    Type.Pack(
        Type.Object({ kind = Type.Singleton("buy" :: "buy"), item = Type.String() }),
        (Type.Object({ kind = Type.Singleton("move" :: "move"), x = Type.Number(), y = Type.Number() }))
    )
)
expectRoundTrip(Event, { kind = "buy", item = "sword" }, "tagged union first branch")
expectRoundTrip(Event, { kind = "move", x = 1, y = -2 }, "tagged union second branch")
expectRoundTrip(Type.Array(Event), { { kind = "move", x = 0, y = 0 }, { kind = "buy", item = "a" } }, "array of unions")

-- 받은 buffer 의 분기 번호가 범위 밖이면 명확한 에러를 낸다 (buffer 는 신뢰할 수 없는 곳에서 올 수 있다)
do
    const codec = TboxSquish.compile(StringOrNumber, codecs)
    const writer = Squish.cursor()
    codecs.uint.push(writer, 9)
    const reader = Squish.frombuffer(Squish.tobuffer(writer))
    Helper.expectError(function()
        codec.pop(reader)
    end, "tbox_squish: invalid union branch index 9. expected 1 to 2")
end

return true
