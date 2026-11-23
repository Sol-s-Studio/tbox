--!strict

-- tbox 와 tbox_remote 의 src 를 Roblox Studio 에서 그대로 require 할 수 있는 Luau 청크 하나로 묶어 stdout 으로 낸다.
-- 사용: (packages/tbox_remote 에서) lute run scripts/studio-bundle.luau test/studio/<시나리오>.luau > chunk.luau
--       또는 저장소 루트에서 mise run studio-bundle-remote -- test/studio/<시나리오>.luau
-- 만든 청크는 Studio MCP 의 execute_luau 에 그대로 넘긴다. 바인딩은 Play 모드의 Server/Client DataModel 이 필요하다
-- (절차는 CLAUDE.md "Studio 실측").
--
-- 청크는 `loadTree()` 함수를 먼저 정의한다. 부르면 부모가 nil 인 Folder 트리를 만들어 돌려주고, 그 아래
-- `tbox_remote/src`(ModuleScript) 와 `tbox_remote/roblox_packages/tbox` 가 있어 "./roblox_packages/tbox",
-- "@self/..." 같은 문자열 require 가 파일시스템과 같게 풀린다. pesde 의 링커 파일(roblox_packages/tbox.luau) 은
-- `.pesde/qwreey+tbox/0.1.0/...` 경로를 쓰는데 인스턴스 이름으로는 불안해서, tbox 의 src 를
-- `roblox_packages/tbox_pkg/src` 에 두고 링커를 `return require("./tbox_pkg/src")` 로 바꿔 넣는다.
-- 그 뒤에 시나리오 파일의 내용을 그대로 이어 붙인다. 시나리오는 loadTree() 로 트리를 만들고 결과를 return 하며,
-- 만든 Instance 와 _G 표식을 스스로 지운다 (플레이스에 흔적을 남기지 않는다).
--
-- 크기를 줄이려고 packages/tbox/scripts/studio-bundle.luau 와 같은 darklua 설정으로 주석/타입/공백을 지운다.

const fs = require("@std/fs")
const process = require("@std/process")

const scenarioPath = process.args[2] or error("usage: lute run scripts/studio-bundle.luau <scenario.luau>")
const workDir = "/tmp/tbox-remote-studio-bundle-" .. tostring(os.time())

const function run(command: { string })
    const result = process.run(command)
    if not result.ok then
        error(`{command[1]} failed:\n{result.stderr}`)
    end
end

const function isFile(path: string): boolean
    return fs.exists(path) and fs.type(path) == "file"
end

const function isDir(path: string): boolean
    return fs.exists(path) and fs.type(path) == "dir"
end

-- darklua 가 지운 자리의 빈 줄을 없앤다 (여러 줄 문자열 리터럴이 없다는 전제, tbox 의 스크립트와 같다)
const function stripBlankLines(source: string): string
    const kept = {}
    for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
        if string.find(line, "%S") then
            table.insert(kept, line)
        end
    end
    return table.concat(kept, "\n")
end

-- 소스를 담을 수 있는 가장 짧은 long bracket 을 고른다
const function longString(source: string): string
    source = stripBlankLines(source)
    local level = 0
    while string.find(source, "]" .. string.rep("=", level) .. "]", 1, true) do
        level += 1
    end
    const eq = string.rep("=", level)
    return `[{eq}[\n{source}]{eq}]`
end

const lines: { string } = {}
local nextId = 0

-- dir 디렉터리를 parentVar 아래에 재구성한다. init.luau 가 있으면 그 디렉터리가 곧 ModuleScript 다
const function emitDir(dir: string, name: string, parentVar: string): string
    nextId += 1
    const var = `n{nextId}`
    if isFile(dir .. "/init.luau") then
        table.insert(
            lines,
            `local {var} = node("ModuleScript", "{name}", {parentVar}, {longString(
                fs.readFileToString(dir .. "/init.luau")
            )})`
        )
    else
        table.insert(lines, `local {var} = node("Folder", "{name}", {parentVar}, nil)`)
    end

    const entries: { string } = {}
    for _, entry in fs.listDirectory(dir) do
        table.insert(entries, entry.name)
    end
    table.sort(entries)
    for _, entryName in entries do
        const child = dir .. "/" .. entryName
        if isDir(child) then
            emitDir(child, entryName, var)
        elseif entryName ~= "init.luau" and string.sub(entryName, -5) == ".luau" then
            const moduleName = string.sub(entryName, 1, -6)
            table.insert(lines, `node("ModuleScript", "{moduleName}", {var}, {longString(fs.readFileToString(child))})`)
        end
    end
    return var
end

-- darklua 로 두 패키지의 src 를 가공한다
fs.writeStringToFile(
    workDir .. ".json",
    '{ "rules": ["remove_comments", "remove_spaces", "remove_types", '
        .. '{ "rule": "rename_variables", "include_functions": true }, "remove_unused_variable"] }'
)
run({ "darklua", "process", "--config", workDir .. ".json", "src", `{workDir}/remote_src` })
run({ "darklua", "process", "--config", workDir .. ".json", "../tbox/src", `{workDir}/tbox_src` })

-- loadTree() 와 트리
table.insert(lines, "local function loadTree()")
table.insert(lines, "local function node(className, name, parent, source)")
table.insert(lines, "\tlocal instance = Instance.new(className)")
table.insert(lines, "\tinstance.Name = name")
table.insert(lines, "\tif source then instance.Source = source end")
table.insert(lines, "\tinstance.Parent = parent")
table.insert(lines, "\treturn instance")
table.insert(lines, "end")
table.insert(lines, 'local root = Instance.new("Folder")')
table.insert(lines, 'root.Name = "tbox_remote_studio_test"')
table.insert(lines, 'local pkg = node("Folder", "tbox_remote", root, nil)')
emitDir(`{workDir}/remote_src`, "src", "pkg")
table.insert(lines, 'local rp = node("Folder", "roblox_packages", pkg, nil)')
table.insert(lines, 'node("ModuleScript", "tbox", rp, [[return require("./tbox_pkg/src")]])')
table.insert(lines, 'local tp = node("Folder", "tbox_pkg", rp, nil)')
emitDir(`{workDir}/tbox_src`, "src", "tp")
table.insert(lines, "return root")
table.insert(lines, "end")

-- 시나리오
table.insert(lines, fs.readFileToString(scenarioPath))

fs.removeDirectory(workDir, { recursive = true })
fs.remove(workDir .. ".json")
print(table.concat(lines, "\n"))
