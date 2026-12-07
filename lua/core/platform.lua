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

--- clangd 的 --query-driver 候选。只收集真实存在的编译器，
--- 避免在 macOS/Windows 上把 /usr/bin/gcc* 这类 Linux 路径传给 clangd。
---@param opts? table
---@return string[]
function M.clangd_drivers(opts)
    local drivers = {}
    for _, cmd in ipairs({
        "cc", "c++", "gcc", "g++", "clang", "clang++",
        "arm-none-eabi-gcc", "arm-none-eabi-g++",
    }) do
        local path = exepath(opts, cmd)
        if path ~= "" and not vim.list_contains(drivers, path) then
            drivers[#drivers + 1] = path
        end
    end
    return drivers
end

return M
