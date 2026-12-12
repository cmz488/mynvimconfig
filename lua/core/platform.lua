-- 平台能力探测：把「配置里写死的命令/路径」收敛成按存在性选择的候选表。
-- 每个函数都接受可选的 opts 注入探测函数（exepath/isdirectory），便于测试在不换机器的情况下
-- 验证 macOS/Windows 的候选顺序。
local M = {}

local function exepath(opts, cmd)
    local fn = opts and opts.exepath or vim.fn.exepath
    return fn(cmd)
end

local function isdirectory(opts, dir)
    local fn = opts and opts.isdirectory or vim.fn.isdirectory
    return fn(dir) == 1
end

local function glob(opts, pattern)
    local fn = opts and opts.glob or function(p) return vim.fn.glob(p, false, true) end
    return fn(pattern)
end

--- 返回候选列表里第一个存在的可执行文件的绝对路径。
---@param candidates string[]
---@param opts? table
---@return string|nil
function M.first_executable(candidates, opts)
    for _, candidate in ipairs(candidates) do
        local path = exepath(opts, candidate)
        if path ~= "" then
            return path
        end
    end
    return nil
end

--- fish 可用时返回 shell 配置；不可用时返回 nil，保持 Neovim 的默认 shell。
---@param opts? table
---@return { shell: string, flag: string }|nil
function M.shell(opts)
    local fish = exepath(opts, "fish")
    if fish == "" then
        return nil
    end
    return { shell = fish, flag = "-c" }
end

--- Qt 语言服务器（qmlls）及其 QML 导入目录。
--- 候选按「PATH → Arch/Debian → Homebrew → 常见手动安装」排列，命中第一个可用的。
---@param opts? table
---@return { cmd: string[], import_dirs: string[] }|nil
function M.qt(opts)
    local qmlls = M.first_executable({
        "qmlls",
        "/usr/lib/qt6/bin/qmlls",
        "/usr/lib/x86_64-linux-gnu/qt6/bin/qmlls",
        "/opt/homebrew/opt/qt/bin/qmlls",
        "/usr/local/opt/qt/bin/qmlls",
        "/opt/qt6/bin/qmlls",
    }, opts)
    if not qmlls then
        return nil
    end

    local import_dirs = {}
    for _, dir in ipairs({
        "/usr/lib/qt6/qml",
        "/usr/lib/x86_64-linux-gnu/qt6/qml",
        "/opt/homebrew/opt/qt/share/qt6/qml",
        "/usr/local/opt/qt/share/qt6/qml",
    }) do
        if isdirectory(opts, dir) then
            import_dirs[#import_dirs + 1] = dir
        end
    end

    return { cmd = { qmlls }, import_dirs = import_dirs }
end

--- clangd 的 --query-driver 候选。
--- 既给 PATH 里真实的编译器绝对路径，也保留常见工具链目录的通配，
--- 否则 g++-14、clang-23、交叉编译器这类带版本号的名字匹配不到，
--- clangd 会拿不到 compile_commands 里的编译参数，补全随之退化。
--- 通配只有目录里确实有匹配时才加入，避免把不存在的路径塞给 clangd。
---@param opts? table
---@return string[]
function M.clangd_drivers(opts)
    local drivers = {}
    local seen = {}

    local function add(driver)
        if driver == "" or seen[driver] then
            return
        end
        seen[driver] = true
        drivers[#drivers + 1] = driver
    end

    for _, cmd in ipairs({
        "cc", "c++", "gcc", "g++", "clang", "clang++",
        "arm-none-eabi-gcc", "arm-none-eabi-g++",
    }) do
        add(exepath(opts, cmd))
    end

    for _, pattern in ipairs({
        "/usr/bin/cc*", "/usr/bin/c++*",
        "/usr/bin/gcc*", "/usr/bin/g++*", "/usr/bin/clang*",
        "/usr/bin/arm-none-eabi-g*",
        "/opt/homebrew/bin/gcc*", "/opt/homebrew/bin/g++*", "/opt/homebrew/bin/clang*",
        "/opt/homebrew/bin/arm-none-eabi-g*",
        "/usr/local/bin/gcc*", "/usr/local/bin/g++*", "/usr/local/bin/clang*",
    }) do
        if #glob(opts, pattern) > 0 then
            add(pattern)
        end
    end

    return drivers
end

return M
