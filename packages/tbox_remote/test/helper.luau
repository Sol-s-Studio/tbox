--!strict

-- tbox_remote 테스트 보조 함수. 실패하면 error() 로 바로 멈춘다 (정식 테스트 프레임워크는 두지 않는다, 저장소 루트 CLAUDE.md).
-- 이 스위트는 저장소에서 직접 실행하지 못하고(워크스페이스 의존성이 심볼릭 링크라 luau/lute 가 따라가지 못함) 링크를
-- 실제 파일로 풀어 복사한 임시 디렉터리에서 돈다: 저장소 루트의 mise run test-remote.

-- src 를 require 하지 않고 필요한 모양만 적는다 (packages/tbox/test/helper.luau 와 같은 모양)
type Failure = { message: (self: any) -> string, path: (self: any) -> { string | number } }
type LazyFailure = () -> Failure

const Helper = {}

-- 실패(실패를 만드는 함수)를 돌려받았고, 그 함수로 만든 실패의 message() 가 정확히 expected 와 같은지 확인한다
function Helper.expectFail(fail: LazyFailure?, expected: string)
    if not fail then
        error(`expected a failure (message: "{expected}"), but the check passed`, 2)
    end
    const message = fail():message()
    if message ~= expected then
        error(`expected failure message:\n  {expected}\nbut got:\n  {message}`, 2)
    end
end

-- 실패의 path() 가 expected 와 같은지 확인한다
function Helper.expectPath(fail: LazyFailure?, expected: { string | number })
    if not fail then
        error("expected a failure, but the check passed", 2)
    end
    const path = fail():path()
    const shown = table.concat(table.clone(path :: any) :: any, ", ")
    if #path ~= #expected then
        error(`expected path \{ {table.concat(expected :: any, ", ")} }, but got \{ {shown} }`, 2)
    end
    for index, key in expected do
        if path[index] ~= key then
            error(`expected path \{ {table.concat(expected :: any, ", ")} }, but got \{ {shown} }`, 2)
        end
    end
end

function Helper.expectOk(fail: LazyFailure?)
    if fail then
        error(`expected success, but the check failed with: {fail():message()}`, 2)
    end
end

-- fn 이 에러를 던지고 그 메시지가 expected 로 끝나는지 확인한다 (앞의 파일:줄 위치는 비교하지 않는다)
function Helper.expectError(fn: () -> (), expected: string)
    const ok, err = pcall(fn)
    if ok then
        error(`expected an error (message: "{expected}"), but it succeeded`, 2)
    end
    const message = tostring(err)
    if string.sub(message, -#expected) ~= expected then
        error(`expected error message ending with:\n  {expected}\nbut got:\n  {message}`, 2)
    end
end

function Helper.expectEqual(actual: any, expected: any)
    if actual ~= expected then
        error(`expected:\n  {tostring(expected)}\nbut got:\n  {tostring(actual)}`, 2)
    end
end

function Helper.expectTrue(condition: boolean, message: string)
    if not condition then
        error(message, 2)
    end
end

-- 소스 문자열을 컴파일해 본다. Lute 에는 전역 loadstring 이 없어서 @lute/luau 로 대신한다 (packages/tbox/test/helper.luau 와 같음)
const function loadChunk(source: string): ((...any) -> ...any, string?)
    const globalLoadstring: any = (_G :: any).loadstring or (loadstring :: any)
    if globalLoadstring then
        return (globalLoadstring :: any)(source)
    end
    const luau = (require :: any)("@lute/luau")
    const ok, result = pcall(luau.load, luau.compile(source), "chunk")
    if not ok then
        return nil :: any, tostring(result)
    end
    return result, nil
end

-- Remote.luau 결과가 Luau 타입 문법으로 파싱되는지 확인한다 (이름 해석은 하지 않으므로 Player 가 없어도 된다)
function Helper.expectParsableType(source: string)
    const chunk, err = loadChunk(`type T = {source}\nreturn nil`)
    if not chunk then
        error(`generated luau type does not parse:\n  {source}\n  {err}`, 2)
    end
end

return Helper
