-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- LazyVim 默认对 markdown 等开启 spell，会把中文及夹杂的英文词都画上波浪线。
-- 重建该组：保留 wrap，但对 markdown 关闭 spell（其他文本类型仍保留拼写检查）。
-- pcall：LazyVim 哪天改名或删掉这个组时，不至于让本文件后面的内容都不执行。
pcall(vim.api.nvim_del_augroup_by_name, "lazyvim_wrap_spell")
vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("wrap_spell", { clear = true }),
    pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
    callback = function(ev)
        vim.opt_local.wrap = true
        vim.opt_local.spell = ev.match ~= "markdown"
    end,
})

-- Vim 练习器：`:VimDrill` 打开菜单，也可以直接 `:VimDrill random`、`:VimDrill module textobjects` 等。
-- 实现在 lua/drill/，用到时才加载。用法见 docs/vim-drill.md。
vim.api.nvim_create_user_command("VimDrill", function(opts)
    require("drill").command(opts)
end, {
    nargs = "*",
    desc = "Vim 练习题",
    complete = function(arglead, cmdline)
        return require("drill").complete(arglead, cmdline)
    end,
})
