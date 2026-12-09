vim.pack.add({
    'https://github.com/nvim-mini/mini.nvim',
})


--- @mini.git config

local function is_git_repo()
    -- 传入 0 代表当前 buffer，'.git' 为要查找的标记
    local root = vim.fs.root(0, '.git')
    return root ~= nil
end

-- mini.git 与键位只需初始化一次；每进入一个缓冲区就重复 setup 会
-- 反复覆盖同名映射，也会重复扫描仓库。
local git_setup_done = false

local function setup_git_once()
    if git_setup_done then
        return
    end
    git_setup_done = true

    require("mini.git").setup()
    vim.keymap.set("n", "<leader>ga", function()
        vim.cmd("Git add %")
        vim.notify("已经追踪当前文件", vim.log.levels.INFO)
    end, { desc = "git add 当前缓冲区" })

    vim.keymap.set("n", "<leader>gA", function()
        vim.cmd("Git add .")
        vim.notify("已经追踪当前项目所有文件", vim.log.levels.INFO)
    end, { desc = "追踪当前项目所有文件" })

    vim.keymap.set("n", "<leader>gc", function()
        vim.ui.input({ prompt = "Commit msg: " }, function(msg)
            if not msg or msg == "" then
                vim.notify("Commit 已取消或消息为空", vim.log.levels.WARN)
                return
            end
            vim.cmd("Git commit -m " .. msg)
        end)
    end, { desc = "git commit" })
end

-- 只有当进入有git仓库的目录才使能mini.git
vim.api.nvim_create_autocmd("BufEnter", {
    group = vim.api.nvim_create_augroup("GitProjectOnly", { clear = true }),
    callback = function()
        -- 排除特殊 buffer（如终端、dashboard）
        if vim.bo.buftype ~= "" then return end

        -- 检查是否有 .git 目录
        if is_git_repo() then
            setup_git_once() 
        end
    end,
})

--- @mini.surround config
require('mini.surround').setup()

--- @mini.move config
--- 移动文字
require('mini.move').setup()


--- @mini.move config
require("mini.ai").setup()


--- @mini.trailspace config
require("mini.trailspace").setup()

