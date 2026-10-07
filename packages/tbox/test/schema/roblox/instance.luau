--!strict

const Type = require("../../../src")
const Helper = require("../../helper")

-- 실사용 예: Type.Instance<<BasePart>>("BasePart"). 클래스 판별(IsA/ClassName)에 필요한
-- 메서드만 흉내낸 목(mock) Instance 를 사용해 확인한다.
const function mockInstance(className: string, name: string, isA: (className: string) -> boolean, children: { string }?)
    const instance = { ClassName = className, Name = name }
    function instance.IsA(_self, target: string): boolean
        return isA(target)
    end
    function instance.FindFirstChild(_self, childName: string): boolean
        for _, child in children or {} do
            if child == childName then
                return true
            end
        end
        return false
    end
    return instance
end

const schema = Type.Instance("BasePart")
Helper.expectFail(Type:runtimeTypeCheck(schema, 123), "Instance expected, but got number")
Helper.expectEqual(Type:luauBuild(schema), "BasePart")
Helper.expectEqual(Type:format(schema), "TInstance<BasePart>")

const exact = Type.Instance("Part", { exactClassOnly = true })
Helper.expectEqual(Type:luauBuild(exact), "Part")

-- 주의: IsA/ClassName 을 사용한 클래스 판별은 runtimeTypeChecker 안에서
-- typeof(value) == "Instance" 를 먼저 확인한 뒤에 이뤄진다. 목(mock) 테이블의 typeof 는 항상
-- "table" 이라 이 분기는 standalone luau 에서 재현할 수 없다 (repo CLAUDE.md 참고).
-- nameMatch/requiredChildren 은 runtimeConstraintChecker 에 있고 typeof 를 보지 않으므로
-- 여기서 직접 확인할 수 있다.
const constrained = Type.Instance("BasePart", { nameMatch = "^Part%d+$", requiredChildren = { "Highlight" } })
const isBasePart = function()
    return true
end
Helper.expectOk(Type:runtimeConstraintCheck(constrained, mockInstance("Part", "Part1", isBasePart, { "Highlight" })))
Helper.expectFail(
    Type:runtimeConstraintCheck(constrained, mockInstance("Part", "NotAPart", isBasePart, { "Highlight" })),
    "instance name 'NotAPart' does not match pattern '^Part%d+$'"
)
Helper.expectFail(
    Type:runtimeConstraintCheck(constrained, mockInstance("Part", "Part1", isBasePart, {})),
    "instance is missing required child 'Highlight'"
)

-- className 은 luauBuild 에 그대로 들어가므로 평범한 식별자만 받는다
for _, badName in { "", "Foo Bar", "Model?", "Part | number", "typeof", "end", "1Part" } do
    Helper.expectError(function()
        Type.Instance(badName)
    end, `className must be a plain identifier such as "BasePart", but got "{badName}"`)
end
Helper.expectEqual(Type:luauBuild(Type.Instance("_Custom1")), "_Custom1")

-- 클래스명을 생략하면 추상 클래스 "Instance" 라 exactClassOnly 와 함께 쓰면 모든 값을 거부하게 된다
Helper.expectError(function()
    Type.Instance(nil, { exactClassOnly = true })
end, "exactClassOnly requires an explicit className")
-- exactClassOnly = false 는 기본 동작과 같으므로 클래스명 없이도 허용된다
Helper.expectEqual(Type:luauBuild(Type.Instance(nil, { exactClassOnly = false })), "Instance")

-- nameMatch 는 앵커 없는 Lua 패턴이다. ^/$ 를 붙이지 않으면 이름의 일부만 맞아도 통과한다
const unanchored = Type.Instance("BasePart", { nameMatch = "Part" })
Helper.expectOk(Type:runtimeConstraintCheck(unanchored, mockInstance("Part", "SpawnPartX", isBasePart)))

-- 잘못된 패턴은 검사 중에 예외로 터지는 대신 만드는 시점에 거부된다
Helper.expectError(function()
    Type.Instance("BasePart", { nameMatch = "[a" })
end, "nameMatch is not a valid lua pattern: malformed pattern (missing ']')")
Helper.expectError(function()
    Type.Instance("BasePart", { nameMatch = "%" })
end, "nameMatch is not a valid lua pattern: malformed pattern (ends with '%')")
-- 빈 문자열에서는 앞의 'a' 에서 매칭이 멈춰 팩토리 확인을 빠져나가는 패턴도, 검사 때 예외 대신 실패로 보고된다
const lateError = Type.Instance("BasePart", { nameMatch = "a[b" })
Helper.expectFail(
    Type:runtimeConstraintCheck(lateError, mockInstance("Part", "ab", isBasePart)),
    "nameMatch is not a valid lua pattern: malformed pattern (missing ']')"
)

return true
