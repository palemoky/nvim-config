-- 窗口与 buffer 工作流。
-- 前几道题通过观察窗口、标签页、buffer 的变化自动判定；
-- 后面的是自查题（manual = true）：照着清单做一遍，做完按 \y 标记。

--- 练习 tab 里正在显示练习 buffer 的窗口
local function buf_wins(ctx)
    return vim.tbl_filter(function(win)
        return vim.api.nvim_win_get_buf(win) == ctx.buf
    end, ctx.wins())
end

local function pos(win)
    local p = vim.api.nvim_win_get_position(win)
    return p[1], p[2]
end

local sandbox = { "这是一个用来练习窗口操作的 buffer。", "", "alpha", "beta", "gamma" }

return {
    {
        id = "wf-01",
        title = "垂直分屏",
        level = 1,
        ref = 40,
        desc = "把当前窗口左右分成两个。",
        start = sandbox,
        test = function(ctx)
            local wins = buf_wins(ctx)
            if #wins ~= 2 then
                return false
            end
            local _, c1 = pos(wins[1])
            local _, c2 = pos(wins[2])
            return c1 ~= c2
        end,
        solution = "<C-w>v",
        tips = {
            "<C-w>v 左右分，<C-w>s 上下分，对应的命令是 :vsplit 和 :split，后面可以直接跟文件名。",
            "本配置用 <C-h/j/k/l> 在窗口之间移动。",
        },
    },
    {
        id = "wf-02",
        title = "只保留当前窗口",
        level = 2,
        ref = 40,
        desc = "先分出至少三个窗口，然后一步关掉其它所有窗口。（上面的说明窗也会被关掉，通过后会自动恢复。）",
        start = sandbox,
        test = function(ctx)
            local n = #ctx.wins()
            ctx.state.max = math.max(ctx.state.max or 0, n)
            return ctx.state.max >= 3 and n == 1
        end,
        solution = { "<C-w>v<C-w>s", "<C-w>o" },
        tips = {
            "<C-w>o（:only）只留当前窗口；<C-w>c 或 <C-w>q 关闭当前窗口。buffer 不会被关掉，只是不显示了。",
        },
    },
    {
        id = "wf-03",
        title = "把上下布局改成左右布局",
        level = 2,
        ref = 40,
        desc = "先上下分屏，再把当前窗口移到最左边，变成左右排列。",
        start = sandbox,
        test = function(ctx)
            local wins = buf_wins(ctx)
            if #wins ~= 2 then
                return false
            end
            local _, c1 = pos(wins[1])
            local _, c2 = pos(wins[2])
            if c1 == c2 then
                ctx.state.stacked = true
                return false
            end
            return ctx.state.stacked == true
        end,
        solution = { "<C-w>s", "<C-w>H" },
        tips = {
            "<C-w> 加大写的 H、J、K、L 把当前窗口移到最左、最下、最上、最右，并占满那一边。",
            "<C-w>x 交换相邻的两个窗口，<C-w>r 轮转，<C-w>= 让所有窗口等宽等高。",
        },
    },
    {
        id = "wf-04",
        title = "新建并关闭标签页",
        level = 2,
        ref = 41,
        desc = "新开一个标签页，然后关掉它，回到这个练习页。",
        start = sandbox,
        test = function(ctx)
            local n = #vim.api.nvim_list_tabpages()
            ctx.state.base = ctx.state.base or n
            if n > ctx.state.base then
                ctx.state.opened = true
            end
            return ctx.state.opened == true and n == ctx.state.base and vim.api.nvim_get_current_tabpage() == ctx.tab
        end,
        solution = { ":tabnew<CR>", ":tabclose<CR>" },
        tips = {
            "gt 和 gT 切换标签页，{数字}gt 跳到第几个。LazyVim 里还有 <leader><tab><tab> 新建、<leader><tab>d 关闭。",
            "本配置里每个标签页有自己的工作目录和 buffer 列表（见 docs/lazyvim.md 的多项目工作流）。",
        },
    },
    {
        id = "wf-05",
        title = "<C-^> 在两个 buffer 之间来回",
        level = 2,
        ref = 37,
        desc = "在这个窗口里打开另一个 buffer（比如 :enew），再一键切回练习 buffer。",
        start = sandbox,
        test = function(ctx)
            local cur = vim.api.nvim_get_current_buf()
            if vim.api.nvim_get_current_tabpage() == ctx.tab and cur ~= ctx.buf then
                ctx.state.left = true
            end
            return ctx.state.left == true and cur == ctx.buf
        end,
        solution = { ":enew<CR>", "<C-^>" },
        tips = {
            "<C-^>（也就是 Ctrl-6）切到「轮换 buffer」，即上一个编辑的 buffer，:b# 是它的命令形式。",
            "在两个文件之间来回对照时，这是最快的办法。",
        },
    },
    {
        id = "wf-06",
        title = "调整窗口大小",
        level = 2,
        ref = 40,
        manual = true,
        desc = {
            "1. <C-w>v 再 <C-w>s，分出三个窗口",
            "2. <C-w>_ 把当前窗口高度拉到最大，<C-w>| 把宽度拉到最大",
            "3. <C-w>= 恢复均分",
            "4. 用 <C-Up>、<C-Down>、<C-Left>、<C-Right> 微调大小（LazyVim 的键位）",
            "5. <C-w>o 收尾",
        },
        start = sandbox,
        tips = { "原生键位是 {数字}<C-w>_ 和 {数字}<C-w>|，可以指定具体的行数和列数。" },
    },
    {
        id = "wf-07",
        title = "在 buffer 之间切换",
        level = 2,
        ref = { 37, 39 },
        manual = true,
        desc = {
            "在另一个标签页或练习结束后，打开三四个文件，然后：",
            "1. 用 H 和 L（Shift+h、Shift+l）切到上一个、下一个 buffer",
            "2. 用 <leader>, 打开 buffer 列表，输入几个字母筛选后回车",
            "3. 用 <C-^> 在最近两个 buffer 之间来回",
            "4. 用 <leader>bd 关掉当前 buffer，用 <leader>bo 关掉其它所有 buffer",
            "5. :ls 看一眼列表里的标记：% 是当前，# 是轮换，+ 是有未保存的修改",
        },
        start = sandbox,
        tips = {
            "因为 H 和 L 被用来切 buffer，原生的 H、L（跳到屏幕顶部和底部）在本配置里不可用，M 还在。",
        },
    },
    {
        id = "wf-08",
        title = "查找并打开文件",
        level = 2,
        ref = { 42, 58 },
        manual = true,
        desc = {
            "1. <leader><space> 按文件名查找，打开本仓库的 lua/config/keymaps.lua",
            "2. <leader>/ 在项目里搜索 maplocalleader，跳到结果",
            "3. <leader>fr 打开最近用过的文件",
            "4. 把光标放在一个文件路径上按 gf 打开它，再 <C-o> 回来",
            "5. :e %:h<Tab> 体会一下 %:h 展开成当前文件所在目录",
        },
        start = { "把光标放在下面的路径上试试 gf：", "", "~/.config/nvim/init.lua" },
        tips = { "gf 打开光标下的文件名，<C-w>f 在新窗口里打开，<C-w>gf 在新标签页里打开。" },
    },
    {
        id = "wf-09",
        title = "用全局标记在文件之间跳转",
        level = 3,
        ref = 59,
        manual = true,
        desc = {
            "1. 打开一个常用文件，在关键位置按 mA 打一个全局标记",
            "2. 打开另一个文件，换几个位置编辑",
            "3. 按 'A，直接回到第一个文件的标记处",
            "4. 再用 <C-o> 回到刚才的位置",
            "5. :marks 查看所有标记",
        },
        start = sandbox,
        tips = {
            "小写标记只在当前 buffer 内有效，大写标记是全局的，可以跨文件跳。",
            "做项目范围的查找或批量修改之前，先打一个全局标记，之后一键回到出发点。",
        },
    },
    {
        id = "wf-10",
        title = "quickfix：搜索结果逐个处理",
        level = 3,
        ref = { 97, 106 },
        manual = true,
        desc = {
            "1. <leader>/ 搜索一个在项目里出现多次的词",
            "2. 在结果列表里按 <C-q>，把全部结果送进 quickfix 列表",
            "3. 用 ]q 和 [q 在结果之间前后跳",
            "4. <leader>xq 打开或关闭 quickfix 窗口",
            "5. 了解 :cdo s/旧/新/ | update：对列表里的每一处执行替换并保存（先别真的执行）",
        },
        start = sandbox,
        tips = {
            ":cdo 对 quickfix 里的每一条执行命令，:cfdo 对每个文件执行一次。",
            "日常的项目级替换用 <leader>sr（grug-far）更直观，:cdo 适合需要精确控制的情况。",
        },
    },
}
