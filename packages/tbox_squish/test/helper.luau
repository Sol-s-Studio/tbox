--!strict

-- tbox_squish 테스트 보조 함수. 이 스위트는 저장소에서 직접 실행하지 못하고(워크스페이스 의존성이 심볼릭 링크라
-- luau/lute 가 따라가지 못함) 링크를 실제 파일로 풀어 복사한 임시 디렉터리에서 돈다: 저장소 루트의 mise run test-squish.

const Helper = {}

const function deepEqual(a: any, b: any): boolean
    if a == b then
        return true
    end
    -- NaN 은 자기 자신과도 같지 않지만 왕복 결과로는 같은 값이다
    if a ~= a and b ~= b then
        return true
    end
    if type(a) ~= "table" or type(b) ~= "table" then
        return false
    end
    for key, value in a do
        if not deepEqual(value, b[key]) then
            return false
        end
    end
    for key in b do
        if a[key] == nil then
            return false
        end
    end
    return true
end
Helper.deepEqual = deepEqual

const function show(value: any): string
    if type(value) ~= "table" then
        return if type(value) == "string" then string.format("%q", value) else tostring(value)
    end
    const keys = {}
    for key in value do
        table.insert(keys, key)
    end
    table.sort(keys, function(x, y)
        return tostring(x) < tostring(y)
    end)
    const parts = {}
    for _, key in keys do
        table.insert(parts, `[{show(key)}] = {show(value[key])}`)
    end
    return `\{ {table.concat(parts, ", ")} }`
end
Helper.show = show

function Helper.expectEqual(actual: any, expected: any, label: string?)
    if not deepEqual(actual, expected) then
        error(`{label or "value"}: expected {show(expected)}, but got {show(actual)}`, 2)
    end
end

function Helper.expectTrue(condition: boolean, message: string)
    if not condition then
        error(message, 2)
    end
end

-- body 가 에러를 내고 그 메시지가 expected 로 끝나는지 확인한다 (앞의 파일:줄 위치는 환경마다 다르다)
function Helper.expectError(body: () -> (), expected: string)
    const ok, err = pcall(body)
    if ok then
        error(`expected an error ending with "{expected}", but no error was raised`, 2)
    end
    const message = tostring(err)
    if string.sub(message, -#expected) ~= expected then
        error(`expected an error ending with "{expected}", but got "{message}"`, 2)
    end
end

return Helper
