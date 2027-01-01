return {
    -- 自动切换输入法：离开插入模式时切回英文键盘，避免普通模式下中文输入法导致命令失效。
    -- 依赖命令行工具 macism（brew install macism；macOS 上插件默认即调用它）。
    {
        "keaising/im-select.nvim",
        -- VeryLazy 而不是 InsertEnter：启动后就要先切一次英文，见下面的 config。
        event = "VeryLazy",
        opts = {
            -- 普通模式默认使用的输入法（macOS 英文键盘）。
            default_im_select = "com.apple.keylayout.ABC",
            -- 离开插入模式自动切到 default_im_select，进入插入模式恢复之前的输入法。
            set_default_events = { "InsertLeave", "CmdlineLeave" },
            set_previous_events = { "InsertEnter" },
        },
        config = function(_, opts)
            require("im_select").setup(opts)
            -- 启动时如果停在中文输入法，普通模式的命令会全部失效，所以加载后马上切一次。
            -- 插件没有导出切换函数，也赶不上 VimEnter（懒加载时它已经过了），
            -- 这里借它自己注册的 InsertLeave 回调来做同一件事。
            pcall(vim.api.nvim_exec_autocmds, "InsertLeave", { group = "im-select" })
        end,
    },
}
