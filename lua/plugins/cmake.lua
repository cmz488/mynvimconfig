vim.pack.add({
	{
		src = "https://github.com/nvim-lua/plenary.nvim"
	},
    {
        src = "https://github.com/Civitasv/cmake-tools.nvim"
    }
})

local cmake = require("cmake-tools")

cmake.setup({})

-- cmake-tools 用进程 cwd 找主 CMakeLists.txt。跳到系统头文件、或别处把 cwd
-- 切到非项目目录后，任何 CMake 命令都会报 “Cannot find CMakeLists.txt at cwd”。
-- 下面记住最近一次有效的项目根，并在常用命令执行前把 cwd 归位。

local CmakeMarkers = { "CMakeLists.txt", "compile_commands.json" }

local function hasCmakeLists(Dir)
    return type(Dir) == "string" and vim.fn.filereadable(Dir .. "/CMakeLists.txt") == 1
end

--- 当前缓冲区所属的 CMake 项目根；先看 CMake 标记，再看 git 根。
local function bufferProjectRoot()
    for _, Markers in ipairs({ CmakeMarkers, { ".git" } }) do
        local Root = vim.fs.root(0, Markers)
        if hasCmakeLists(Root) then
            return Root
        end
    end
    return nil
end

vim.api.nvim_create_autocmd("BufEnter", {
    group = vim.api.nvim_create_augroup("UserCmakeProjectRoot", { clear = true }),
    callback = function()
        local Root = bufferProjectRoot()
        if Root then
            vim.g.cmake_project_root = Root
        end
    end,
})

--- cwd 已是 CMake 项目则不动；否则归位到项目根，跨项目时不擅自切换。
local function ensureProjectCwd()
    if hasCmakeLists(vim.fn.getcwd()) then
        return true
    end

    local Root = bufferProjectRoot()
    if Root then
        vim.cmd.tcd(Root)
        return true
    end

    -- 缓冲区不属于任何项目（系统头文件等）：退回最近一次有效的项目根
    if vim.fs.root(0, { ".git" }) == nil and hasCmakeLists(vim.g.cmake_project_root) then
        vim.cmd.tcd(vim.g.cmake_project_root)
        return true
    end

    vim.notify("当前目录不是 CMake 项目，也找不到可归位的项目根", vim.log.levels.WARN)
    return false
end

-- plugin/cmake-tools.lua 在 init.lua 之后才把这些函数绑定到命令上，
-- 所以这里替换模块函数即可覆盖所有 CMake 命令的入口。
local function wrapWithProjectCwd(Fn)
    return function(...)
        if not ensureProjectCwd() then
            return
        end
        return Fn(...)
    end
end

for _, Name in ipairs({ "generate", "build", "run", "clean", "install" }) do
    if type(cmake[Name]) == "function" then
        cmake[Name] = wrapWithProjectCwd(cmake[Name])
    end
end
