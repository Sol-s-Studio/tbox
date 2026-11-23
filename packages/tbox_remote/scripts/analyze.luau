--!strict

-- tbox_remote 의 src/ 와 test/static/ 을 luau-lsp 로 정적 분석하고, 결과를 기대값과 비교한다 (packages/tbox/scripts/analyze.luau 와 같은 규칙).
-- 사용: (packages/tbox_remote 에서) lute run scripts/analyze.luau  또는 저장소 루트에서 mise run analyze-remote
--
-- 규칙:
--   * src/ 에서는 어떤 타입 에러도 나면 안 된다.
--   * test/static/*.luau 는 define 맵에서 뽑은 엔드포인트 타입의 회귀 테스트다. 타입 에러가 나야 하는 줄은 줄 끝에
--     `--! expect-error` 를 붙인다. 표시한 줄에 에러가 없거나, 표시하지 않은 줄에 에러가 나면 실패한다.
--     알려진 문제를 고정할 때도 같은 표시를 쓰고, 주석으로 리뷰 항목을 적는다. 문제가 고쳐지면 이 표시가
--     실패로 알려주므로 그때 표시를 지운다.
--
-- runtime 테스트(test/*.luau)는 여기서 분석하지 않는다. 정적 타입을 일부러 우회하는 코드가 많아서, 정적 계약은
-- test/static 에 따로 모은다. analyzer 가 Roblox 타입을 알도록 저장소 루트 typedefs/ 의 정의를 넘긴다
-- (typedefs/README.md 참고). luau-lsp 플래그는 .vscode/settings.json 의 에디터 설정과 맞춘다.
--
-- luau/lute 와 달리 luau-lsp 는 pesde 의 심볼릭 링크(roblox_packages/tbox -> packages/tbox/src)를 따라가므로 테스트처럼
-- 임시 디렉터리에 복사하지 않고 제자리에서 분석한다 (링크가 안 풀리면 Remote 의 타입이 모두 무너져 static.luau 의 기대
-- 에러가 사라지므로 이 스크립트가 실패로 알린다). roblox_packages/ 가 없으면 저장소 루트에서 pesde install 을 먼저 실행한다.

const fs = require("@std/fs")
const process = require("@std/process")

const DEFINITIONS = "../../typedefs/roblox/globalTypes.None.d.luau"
const STATIC_DIR = "test/static"
const EXPECT_MARKER = "--! expect-error"

const result = process.run({
    "luau-lsp",
    "analyze",
    `--definitions={DEFINITIONS}`,
    "--flag:LuauSolverV2=true",
    "src",
    STATIC_DIR,
})

-- "path(line,col): Kind: message" 형식의 줄만 진단으로 본다 ([INFO] 등 나머지는 무시)
type Diagnostic = { path: string, line: number, text: string }
const diagnostics: { Diagnostic } = {}
for line in string.gmatch(result.stdout .. "\n" .. result.stderr, "[^\n]+") do
    const path, lineNumber = string.match(line, "^(.-)%((%d+),%d+%): %w+: ")
    if path then
        table.insert(diagnostics, { path = path, line = tonumber(lineNumber) :: number, text = line })
    end
end

-- test/static 의 기대값 표시를 모은다: { [path]: { [line]: true } }
const expected: { [string]: { [number]: boolean } } = {}
for _, entry in fs.listDirectory(STATIC_DIR) do
    if entry.type == "file" and string.sub(entry.name, -5) == ".luau" then
        const path = `{STATIC_DIR}/{entry.name}`
        const lines: { [number]: boolean } = {}
        local lineNumber = 0
        for text in string.gmatch(fs.readFileToString(path) .. "\n", "([^\n]*)\n") do
            lineNumber += 1
            -- 표시는 코드 뒤 줄 끝에 있을 때만 인정한다 (주석 줄에서 표시를 설명하는 문장은 표시가 아니다)
            const isComment = string.match(text, "^%s*%-%-") ~= nil
            if not isComment and string.sub(text, -#EXPECT_MARKER) == EXPECT_MARKER then
                lines[lineNumber] = true
            end
        end
        expected[path] = lines
    end
end

const failures: { string } = {}
const satisfied: { [string]: { [number]: boolean } } = {}
for _, diagnostic in diagnostics do
    const marks = expected[diagnostic.path]
    if marks and marks[diagnostic.line] then
        satisfied[diagnostic.path] = satisfied[diagnostic.path] or {}
        satisfied[diagnostic.path][diagnostic.line] = true
    else
        table.insert(failures, `unexpected: {diagnostic.text}`)
    end
end
for path, marks in expected do
    for lineNumber in marks do
        if not (satisfied[path] and satisfied[path][lineNumber]) then
            table.insert(failures, `expected a type error but got none: {path}({lineNumber})`)
        end
    end
end

if #failures > 0 then
    table.sort(failures)
    for _, failure in failures do
        print(failure)
    end
    print(`static analysis failed: {#failures} problem(s)`)
    process.exit(1)
end
print("static analysis passed.")
