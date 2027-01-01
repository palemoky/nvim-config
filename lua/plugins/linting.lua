-- nvim-lint 的全部定制都在这个文件里（格式化在 formatting.lua）。

-- snacks scratch 里的 go 文件落在 stdpath("data")/scratch 下，不属于任何 go module，
-- golangci-lint 一跑就 exit 3 报警告；那种零散片段也 lint 不出有意义的结果。
local scratch_dir = vim.fs.normalize(vim.fn.stdpath("data") .. "/scratch")

return {
    "mfussenegger/nvim-lint",
    -- 用函数而不是表：linters_by_ft 是深合并，写 markdown = {} 会被 LazyVim 的默认值
    -- 合并回来，必须在函数里显式赋值才能清空。
    opts = function(_, opts)
        opts.linters_by_ft = opts.linters_by_ft or {}
        opts.linters_by_ft.go = { "golangcilint" }
        opts.linters_by_ft.php = { "phpstan" }
        -- Python 的诊断来自 ruff LSP，Rust 的来自 rust-analyzer / clippy，不需要在这里配。
        -- 关闭 markdown 的 markdownlint 诊断（MD001/MD013/MD041 等 MD 开头的提示）。
        opts.linters_by_ft.markdown = {}
        opts.linters_by_ft["markdown.mdx"] = {}

        opts.linters = opts.linters or {}
        -- condition 是 LazyVim 对 nvim-lint 的扩展：返回 false 时跳过这个 linter
        opts.linters.golangcilint = vim.tbl_deep_extend("force", opts.linters.golangcilint or {}, {
            condition = function(ctx)
                return not vim.startswith(vim.fs.normalize(ctx.filename), scratch_dir)
            end,
        })
    end,
}
