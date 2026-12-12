-- 跨平台检查。运行：
--   nvim --headless -u init.lua -c 'luafile tests/cross-platform.lua' -c 'qa!'
-- 只断言「配置在当前机器上不会指向不存在的命令/函数」，
-- 这样同一份脚本在 Linux / macOS / Windows 上都应该通过。
local failures = {}

local function expect(condition, message)
    if not condition then
        failures[#failures + 1] = message
    end
end

-- 1. 剪贴板：不应硬编码 provider（wl-clipboard 只在 Wayland 存在）。
--    交给 Neovim 内置 provider 自动选择 wl-copy / xclip / xsel / pbcopy / win32yank。
expect(vim.g.clipboard == nil, "不应硬编码 g:clipboard，会绑定 wl-clipboard")

-- 2. shell：显式指定的 shell 必须能启动。
expect(
    vim.o.shell ~= "" and vim.fn.executable(vim.o.shell) == 1,
    ("shell 指向不存在的命令：%s"):format(vim.o.shell)
)

-- 3. foldexpr：被设置的表达式必须能直接求值。
if vim.o.foldexpr ~= "" then
    local ok, result = pcall(vim.api.nvim_eval, vim.o.foldexpr)
    expect(ok, ("foldexpr 无法求值：%s（%s）"):format(vim.o.foldexpr, tostring(result)))
end

-- 4. LSP：每个启用的 server，其 cmd 第一项必须可执行。
--    cmd 是函数时跳过（运行时才决定，无法静态检查）。
for name, config in pairs(vim.lsp.config) do
    local command = type(config) == "table" and config.cmd or nil
    if type(command) == "table" and type(command[1]) == "string" then
        expect(
            vim.fn.executable(command[1]) == 1 or vim.fn.filereadable(command[1]) == 1,
            ("LSP %s 指向不存在的命令：%s"):format(name, command[1])
        )
    end
end

-- 5. clangd 的 --query-driver：每一条都必须是存在的路径或合法通配。
local clangd = vim.lsp.config.clangd
if type(clangd) == "table" and type(clangd.cmd) == "table" then
    for _, arg in ipairs(clangd.cmd) do
        local drivers = arg:match("^%-%-query%-driver=(.*)$")
        if drivers then
            for driver in drivers:gmatch("[^,]+") do
                if driver:find("*", 1, true) then
                    expect(
                        #vim.fn.glob(driver, false, true) > 0,
                        ("clangd query-driver 通配无匹配：%s"):format(driver)
                    )
                else
                    expect(
                        vim.fn.executable(driver) == 1,
                        ("clangd query-driver 指向不存在的命令：%s"):format(driver)
                    )
                end
            end
        end
    end
end

-- 6. 平台抽象层：用注入的探测函数模拟 macOS / Windows / 无 fish 环境。
local platform = require("core.platform")

local function fake_exepath(existing)
    return function(cmd)
        for _, name in ipairs(existing) do
            if cmd == name then
                return "/fake/bin/" .. cmd
            end
        end
        return ""
    end
end

-- 6.1 没有 fish 时不应覆写 shell。
expect(platform.shell({ exepath = fake_exepath({}) }) == nil, "没有 fish 时不应设置 shell")
-- 6.2 有 fish 时返回 fish 与 -c。
local fish = platform.shell({ exepath = fake_exepath({ "fish" }) })
expect(fish ~= nil and fish.flag == "-c", "有 fish 时应返回 fish 与 -c")

-- 6.3 qmlls 不存在时应返回 nil（Windows 没装 Qt 的情况）。
local qt_missing = platform.qt({
    exepath = fake_exepath({}),
    isdirectory = function() return 0 end,
})
expect(qt_missing == nil, "qmlls 不存在时应返回 nil")

-- 6.4 只有 Homebrew 路径存在时选它（macOS）。
local qt_homebrew = platform.qt({
    exepath = function(cmd)
        if cmd == "/opt/homebrew/opt/qt/bin/qmlls" then
            return cmd
        end
        return ""
    end,
    isdirectory = function(dir)
        return dir == "/opt/homebrew/opt/qt/share/qt6/qml" and 1 or 0
    end,
})
expect(
    qt_homebrew ~= nil and qt_homebrew.cmd[1] == "/opt/homebrew/opt/qt/bin/qmlls",
    "应选中 Homebrew 的 qmlls"
)
expect(
    qt_homebrew ~= nil and qt_homebrew.import_dirs[1] == "/opt/homebrew/opt/qt/share/qt6/qml",
    "应带上 Homebrew 的 QML 导入目录"
)

-- 6.5 clangd 驱动只包含存在的命令；测试时关掉真实 glob，只验证 PATH 部分。
local drivers = platform.clangd_drivers({
    exepath = fake_exepath({ "clang", "gcc" }),
    glob = function() return {} end,
})
expect(#drivers == 2, "clangd 驱动应只包含存在的两条，实际 " .. #drivers)

if #failures == 0 then
    print("PASS: cross-platform checks")
    vim.cmd("qa!")
else
    for _, failure in ipairs(failures) do
        io.stderr:write("FAIL: " .. failure .. "\n")
    end
    vim.cmd("cq!")
end
