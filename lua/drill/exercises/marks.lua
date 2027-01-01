-- 标记与跳转：这些题看的是「去过哪里、又回到哪里」，所以用 test 函数累积状态来判定
local function cursor()
    return vim.api.nvim_win_get_cursor(0)
end

return {
    {
        id = "mk-01",
        title = "`` 跳回上一次跳转前的位置",
        level = 2,
        ref = 54,
        desc = "先跳到文件第一行看一眼，再回到现在的位置（行和列都要对上）。",
        start = {
            "# config",
            "name: demo",
            "port: 8080",
            "",
            "hosts: alpha, anchor, omega",
            "retries: 3",
            "timeout: 30",
            "debug: false",
        },
        cursor = { 5, "anchor" },
        test = function(ctx)
            local cur = cursor()
            if vim.api.nvim_get_current_buf() ~= ctx.buf then
                return false
            end
            if cur[1] == 1 then
                ctx.state.visited = true
            end
            return ctx.state.visited and cur[1] == ctx.ex.cursor[1] and cur[2] == ctx.ex.cursor[2]
        end,
        solution = { "gg", "``" },
        tips = {
            "gg、G、/、n、%、{ } 这类「大跳」会自动记下出发点，`` 精确跳回去，'' 跳回那一行的行首。",
            "需要长期记住的位置用 m{字母} 打标记，`{字母} 跳回。",
        },
    },
    {
        id = "mk-02",
        title = "<C-o> 沿跳转列表往回走",
        level = 2,
        ref = 56,
        desc = "用搜索依次跳到两处 needle，然后回到第 1 行。",
        start = {
            "start here",
            "hay",
            "needle one",
            "hay",
            "hay",
            "needle two",
            "hay",
        },
        test = function(ctx)
            local cur = cursor()
            if vim.api.nvim_get_current_buf() ~= ctx.buf then
                return false
            end
            if cur[1] == 6 then
                ctx.state.far = true
            end
            return ctx.state.far and cur[1] == 1
        end,
        solution = { "/needle<CR>n", "<C-o><C-o>" },
        tips = {
            "每次跳转都会进入跳转列表，<C-o> 后退、<C-i> 前进，可以跨文件。:jumps 查看列表。",
            "`` 只能在最近的两个位置之间来回，<C-o> 可以一直往回退。",
        },
    },
    {
        id = "mk-03",
        title = "g; 回到上一次修改的位置",
        level = 2,
        ref = 57,
        desc = "在第 1 行末尾加一个感叹号，跳到最后一行，再回到刚才修改的地方。",
        start = { "deploy", "step one", "step two", "step three", "done" },
        target = { "deploy!", "step one", "step two", "step three", "done" },
        test = function(ctx)
            local cur = cursor()
            if vim.api.nvim_get_current_buf() ~= ctx.buf then
                return false
            end
            local first = vim.api.nvim_buf_get_lines(ctx.buf, 0, 1, false)[1]
            if first == "deploy!" and cur[1] == vim.api.nvim_buf_line_count(ctx.buf) then
                ctx.state.far = true
            end
            return ctx.state.far and cur[1] == 1
        end,
        solution = { "A!<Esc>G", "g;" },
        tips = {
            "g; 和 g, 在改动列表里前后移动，:changes 查看。",
            "gi 更进一步：回到上次退出插入模式的位置并直接进入插入模式。`. 是最近一次改动的位置。",
        },
    },
}
