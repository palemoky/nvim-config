-- Explicit formatter setup for the languages I use (linters live in linting.lua).
-- The LazyVim lang extras already pull in most of these tools; this file makes
-- the choices explicit and fills the gaps (e.g. PHP has no formatter by default).
return {
    -- Formatters (conform.nvim)
    {
        "stevearc/conform.nvim",
        opts = {
            formatters_by_ft = {
                -- Python: ruff handles both import sorting and formatting.
                python = { "ruff_organize_imports", "ruff_format" },
                -- Go: goimports (adds/sorts imports) then gofumpt (stricter gofmt).
                go = { "goimports", "gofumpt" },
                -- PHP: not configured by LazyVim out of the box.
                php = { "php_cs_fixer" },
                -- Rust uses rustfmt via rustaceanvim, no conform entry needed.
                -- Markdown: mkdocs docs need 4-space nested-list indentation, which
                -- prettier collapses to 2. Use mdformat (+ mdformat-mkdocs) for files
                -- under a mkdocs docs tree; everywhere else keep prettier.
                -- A docs tree is either `<project>/docs/` where the project root has a
                -- mkdocs.yml, or one of the explicit roots below (relative to $HOME)
                -- for projects without that marker.
                markdown = function(bufnr)
                    local path = vim.fs.normalize(vim.api.nvim_buf_get_name(bufnr))
                    local roots = {}
                    local project = vim.fs.root(bufnr, { "mkdocs.yml", "mkdocs.yaml" })
                    if project then
                        roots[#roots + 1] = project .. "/docs/"
                    end
                    for _, rel in ipairs({ "Workspace/leetcode/docs", "Workspace/readings/docs" }) do
                        roots[#roots + 1] = vim.fs.normalize("~/" .. rel) .. "/" -- normalize drops the trailing slash
                    end
                    for _, root in ipairs(roots) do
                        if vim.startswith(path, root) then
                            return { "mdformat", "autocorrect" }
                        end
                    end
                    -- markdownlint-cli2 is left out on purpose: LazyVim only runs it when
                    -- there are markdownlint diagnostics, and that linter is disabled here.
                    return { "prettier", "markdown-toc", "autocorrect" }
                end,
            },
            formatters = {
                -- mdformat normalises every ordered-list marker to "1." by default;
                -- --number keeps the manual 1. 2. 3. consecutive numbering instead.
                mdformat = {
                    prepend_args = { "--number" },
                },
                -- autocorrect: 在中英文/数字之间加「盘古之白」并规范标点。
                -- 放在格式化链最后定稿。--stdin 从 STDIN 读、纠正后写回 STDOUT（必须显式
                -- 给 --type，stdin 模式下无法从扩展名推断）；切勿加 --fix，那会往 stdout
                -- 混入 "AutoCorrect spend time..." 计时行污染 buffer。brew 安装，走 PATH。
                autocorrect = {
                    command = "autocorrect",
                    args = { "--stdin", "--type", "markdown" },
                },
            },
        },
    },

    -- Make sure the external tools are installed via Mason.
    {
        "mason-org/mason.nvim",
        opts = {
            ensure_installed = {
                "gofumpt",
                "goimports",
                "golangci-lint",
                "php-cs-fixer",
                "phpstan",
                -- 非 mkdocs 目录下的 markdown 格式化用它（LazyVim 的 prettier extra 未启用）
                "prettier",
            },
        },
    },
}
