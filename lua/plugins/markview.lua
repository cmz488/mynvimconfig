local mv = require("markview")

-- markview 在 wrap 打开时只对表格做"半渲染"：保留 | 与 |---| 分隔行，
-- 只额外补外框。关掉 markdown 窗口的换行才能画出完整表格边框。
-- 必须在 setup() 之前注册：markview 的 BufEnter/BufWinEnter 回调在 setup 时注册，
-- 注册晚了就会先按 wrap=true 渲染一遍。
vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter" }, {
    group = vim.api.nvim_create_augroup("MarkviewNoWrap", { clear = true }),
    pattern = "markdown",
    callback = function(ev)
        -- pi.nvim 聊天面板等 nofile 缓冲区需要换行
        if vim.bo[ev.buf].buftype ~= "" then
            return
        end
        vim.wo.wrap = false
    end,
    desc = "markdown 关闭换行，保证 markview 表格完整渲染",
})

mv.setup({
    preview = {
        -- 默认只在 normal/visual/command 模式渲染，插入模式退回原始文本。
        -- 把 i 加进来并启用 hybrid mode，编辑时也能看到渲染结果。
        modes = { "n", "i", "no", "c" },
        hybrid_modes = { "n", "i" },
        enable_hybrid_mode = true,
        -- 默认按“节点”清空：光标在表格里时整张表格退回原文。
        -- 改成按“行”清空，只有光标所在行显示原文，表格其余部分保持渲染。
        linewise_hybrid_mode = true,
        edit_range = { 0, 0 },
    },
})
