-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
vim.g.lazyvim_rust_diagnostics = "rust-analyzer"

-- 不用 python / perl / ruby 写的远程插件，关掉 provider 省去启动探测
vim.g.loaded_python3_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0

-- 剪贴板：本地沿用 LazyVim 默认（unnamedplus + pbcopy）；SSH 下改走 OSC 52，
-- 让 yank 的内容进入「本地终端」的剪贴板，而不是远端机器的。
-- 需显式指定：远端是 macOS 时 Neovim 会优先选中 pbcopy，不会自动启用 OSC 52。
if vim.env.SSH_CONNECTION or vim.env.SSH_TTY then
    local osc52 = require("vim.ui.clipboard.osc52")
    local cache = {}

    local function copy(reg)
        local send = osc52.copy(reg)
        return function(lines, regtype)
            cache[reg] = { lines, regtype }
            send(lines)
        end
    end

    -- 粘贴只取 Neovim 内最近一次复制的内容，不向终端查询：多数终端禁止或会弹窗确认
    -- OSC 52 读取，查询会卡住。要粘贴本地剪贴板，用终端自带的粘贴（Cmd+V）。
    local function paste(reg)
        return function()
            return cache[reg] or { { "" }, "v" }
        end
    end

    vim.g.clipboard = {
        name = "OSC 52 (copy only)",
        copy = { ["+"] = copy("+"), ["*"] = copy("*") },
        paste = { ["+"] = paste("+"), ["*"] = paste("*") },
    }
    vim.opt.clipboard = "unnamedplus" -- LazyVim 在 SSH 下会置空，这里恢复
end

-- 显式用 snacks 作为搜索选择器（<leader><space> 等）。
-- 本配置 lazyvim.json 的 install_version=7，LazyVim 会沿用旧默认 picker=fzf；
-- 而 fzf-lua 从 Snacks dashboard 打开文件时不会清掉 dashboard 底层那个空窗，
-- 会残留一个 [No Name] 窗口。snacks picker 与 dashboard 同源、能干净处理。
-- 注意：只改 picker，不动 explorer，保持 neo-tree 作为文件树。
vim.g.lazyvim_picker = "snacks"

-- 让 Neovim 接管终端标题（否则一直显示启动命令，如 "nvim ."）
vim.opt.title = true
-- 标题格式：项目目录名 • 当前文件名（无文件时只显示项目名）
vim.opt.titlestring = "%{fnamemodify(getcwd(), ':t')}%( • %t%)"
