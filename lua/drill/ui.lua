-- 练习界面：独立的 tab，上方是说明窗，下方是练习 buffer。
local M = {}

local ns = vim.api.nvim_create_namespace("drill_ui")

local function setl(win, name, value)
    vim.api.nvim_set_option_value(name, value, { scope = "local", win = win })
end

local function valid_win(win)
    return win ~= nil and vim.api.nvim_win_is_valid(win)
end

local function valid_buf(buf)
    return buf ~= nil and vim.api.nvim_buf_is_valid(buf)
end

local function is_float(win)
    return vim.api.nvim_win_get_config(win).relative ~= ""
end

--- 按显示宽度右侧补空格（中文占两列）
function M.pad(text, width)
    local w = vim.fn.strdisplaywidth(text)
    return text .. string.rep(" ", math.max(0, width - w))
end

function M.open_tab()
    vim.cmd("tabnew")
    -- tabnew 带出来的空 buffer 在被练习 buffer 顶掉后自动清除
    vim.bo[vim.api.nvim_get_current_buf()].bufhidden = "wipe"
    return vim.api.nvim_get_current_tabpage()
end

--- 练习 tab 里除说明窗、对比窗和浮窗之外的窗口
function M.work_wins(S)
    local out = {}
    if not vim.api.nvim_tabpage_is_valid(S.tab) then
        return out
    end
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(S.tab)) do
        if win ~= S.info_win and win ~= S.diff_win and not is_float(win) then
            out[#out + 1] = win
        end
    end
    return out
end

--- 当前显示练习 buffer 的窗口（用户可能分过屏、关过窗，所以每次现找）
function M.work_win(S)
    local cur = vim.api.nvim_get_current_win()
    local wins = M.work_wins(S)
    for _, win in ipairs(wins) do
        if win == cur and vim.api.nvim_win_get_buf(win) == S.buf then
            return win
        end
    end
    for _, win in ipairs(wins) do
        if vim.api.nvim_win_get_buf(win) == S.buf then
            return win
        end
    end
    return wins[1]
end

local function ensure_info_buf(S)
    if not valid_buf(S.info_buf) then
        S.info_buf = vim.api.nvim_create_buf(false, true)
        vim.bo[S.info_buf].bufhidden = "hide"
        vim.bo[S.info_buf].modifiable = false
    end
end

--- 说明窗不在时重新建出来（做窗口类题目时它可能被 <C-w>o 关掉）
function M.ensure_info(S)
    ensure_info_buf(S)
    if valid_win(S.info_win) and vim.api.nvim_win_get_tabpage(S.info_win) == S.tab then
        return
    end
    local cur = vim.api.nvim_get_current_win()
    vim.api.nvim_set_current_tabpage(S.tab)
    S.info_win = vim.api.nvim_open_win(S.info_buf, false, { split = "above", win = -1 })
    local win = S.info_win
    setl(win, "number", false)
    setl(win, "relativenumber", false)
    setl(win, "signcolumn", "no")
    setl(win, "foldcolumn", "0")
    setl(win, "statuscolumn", "")
    setl(win, "cursorline", false)
    setl(win, "list", false)
    setl(win, "spell", false)
    setl(win, "wrap", true)
    setl(win, "winfixheight", true)
    setl(win, "winbar", "")
    if valid_win(cur) then
        vim.api.nvim_set_current_win(cur)
    end
end

--- 把练习 tab 还原成「说明窗 + 一个练习窗」，并在练习窗里显示 S.buf
function M.layout(S)
    vim.api.nvim_set_current_tabpage(S.tab)
    local keep = M.work_win(S) or vim.api.nvim_get_current_win()
    vim.api.nvim_set_current_win(keep)
    vim.cmd("silent! diffoff!")
    vim.cmd("silent! only!")
    S.info_win, S.diff_win = nil, nil
    if valid_buf(S.diff_buf) then
        vim.api.nvim_buf_delete(S.diff_buf, { force = true })
    end
    S.diff_buf = nil
    vim.api.nvim_win_set_buf(keep, S.buf)
    setl(keep, "winbar", "%{%v:lua.require'drill'.winbar()%}")
    setl(keep, "spell", false)
    setl(keep, "diff", false)
    setl(keep, "scrollbind", false)
    setl(keep, "cursorbind", false)
    setl(keep, "foldenable", false)
    M.ensure_info(S)
    vim.api.nvim_set_current_win(keep)
end

--- 高亮光标类题目的目标位置
function M.mark_goal(S)
    local goal = S.ex.goal
    if not goal or S.ex.target then
        return
    end
    local line = vim.api.nvim_buf_get_lines(S.buf, goal[1] - 1, goal[1], false)[1] or ""
    local ch = vim.fn.strcharpart(line:sub(goal[2] + 1), 0, 1)
    vim.api.nvim_buf_set_extmark(S.buf, ns, goal[1] - 1, goal[2], {
        end_col = goal[2] + math.max(1, #ch),
        hl_group = "IncSearch",
        priority = 250,
    })
end

local function as_lines(v)
    if v == nil then
        return {}
    end
    return type(v) == "table" and v or vim.split(v, "\n")
end

local function solution_text(sol)
    return type(sol) == "table" and table.concat(sol) or sol
end

local function info_lines(S)
    local ex = S.ex
    local L = {}
    local function add(text, hl)
        L[#L + 1] = { text or "", hl }
    end

    local head = (" [%d/%d] %s · L%d · %s"):format(S.idx, #S.queue, S.module_title, ex.level or 2, ex.id)
    local ref = require("drill.book").label(ex.ref)
    if ref then
        head = head .. " · " .. ref
    end
    add(head, "Comment")
    add(" " .. ex.title, "Title")
    for _, line in ipairs(as_lines(ex.desc)) do
        add(" " .. line)
    end

    if ex.target then
        add("")
        add(" 目标文本", "Comment")
        for _, line in ipairs(ex.target) do
            add(" ▏" .. line, "String")
        end
    end
    if ex.goal then
        add("")
        add(
            ex.target and " 并且光标要停在指定位置" or " 目标：把光标移到高亮的字符上",
            "Comment"
        )
    end
    if ex.reg then
        add("")
        add((" 目标：寄存器 %s 的内容是 %s"):format(ex.reg[1], vim.inspect(ex.reg[2])), "Comment")
    end

    if S.passed or S.peeked then
        add("")
        if S.passed then
            local r = S.result or {}
            if ex.manual then
                add(" ✓ 已标记完成", "DiagnosticOk")
            else
                local msg = (" ✓ 通过 · 用时 %.1fs · 按键 %d"):format(r.time or 0, r.keys or 0)
                if ex.par then
                    msg = msg .. ("（参考 %d）"):format(ex.par)
                end
                if r.peek then
                    msg = msg .. " · 看过答案，不计入最佳成绩"
                elseif r.best_keys then
                    msg = msg .. (" · 历史最佳 %d 键"):format(r.best_keys)
                end
                add(msg, "DiagnosticOk")
            end
        end
        if ex.solution then
            add(" 参考解法  " .. solution_text(ex.solution), "Special")
        end
        for _, alt in ipairs(as_lines(ex.alt)) do
            add(" 其它解法  " .. alt, "Special")
        end
        if S.passed then
            for _, tip in ipairs(as_lines(ex.tips)) do
                add(" · " .. tip)
            end
        end
    end

    add("")
    local ll = vim.g.maplocalleader or "\\"
    local help = { ll .. "n 下一题", ll .. "r 重置", ll .. "h 答案" }
    if ex.target then
        help[#help + 1] = ll .. "d 对比目标"
    end
    if ex.manual then
        help[#help + 1] = ll .. "y 标记完成"
    end
    help[#help + 1] = ll .. "q 退出"
    add(" " .. table.concat(help, "   "), "Comment")
    return L
end

function M.render(S)
    M.ensure_info(S)
    local L = info_lines(S)
    local buf = S.info_buf
    local text = {}
    for i, item in ipairs(L) do
        text[i] = item[1]
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, text)
    vim.bo[buf].modifiable = false
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for i, item in ipairs(L) do
        if item[2] and #item[1] > 0 then
            vim.api.nvim_buf_set_extmark(buf, ns, i - 1, 0, { end_col = #item[1], hl_group = item[2] })
        end
    end

    -- 说明窗高度跟着内容走，但至少给练习窗留 8 行
    local width = math.max(20, vim.api.nvim_win_get_width(S.info_win))
    local height = 0
    for _, line in ipairs(text) do
        height = height + math.max(1, math.ceil(vim.fn.strdisplaywidth(line) / width))
    end
    height = math.max(3, math.min(height, vim.o.lines - 12))
    pcall(vim.api.nvim_win_set_height, S.info_win, height)
    pcall(vim.api.nvim_win_set_cursor, S.info_win, { 1, 0 })
    vim.cmd("redrawstatus!")
end

--- 开关「当前文本 vs 目标文本」的 diff 视图
function M.toggle_diff(S)
    if valid_win(S.diff_win) then
        vim.api.nvim_win_close(S.diff_win, true)
        S.diff_win = nil
        local win = M.work_win(S)
        if win then
            vim.api.nvim_win_call(win, function()
                vim.cmd("diffoff")
            end)
        end
        return
    end
    if not S.ex.target then
        vim.notify("VimDrill: 这道题没有目标文本可以对比", vim.log.levels.INFO)
        return
    end
    local win = M.work_win(S)
    if not win then
        return
    end
    if not valid_buf(S.diff_buf) then
        S.diff_buf = vim.api.nvim_create_buf(false, true)
        vim.bo[S.diff_buf].bufhidden = "hide"
    end
    vim.bo[S.diff_buf].modifiable = true
    vim.api.nvim_buf_set_lines(S.diff_buf, 0, -1, false, S.ex.target)
    vim.bo[S.diff_buf].modifiable = false
    S.diff_win = vim.api.nvim_open_win(S.diff_buf, false, { split = "right", win = win })
    setl(S.diff_win, "winbar", " 目标文本")
    for _, w in ipairs({ win, S.diff_win }) do
        vim.api.nvim_win_call(w, function()
            vim.cmd("diffthis")
        end)
    end
end

function M.keymaps(buf, actions)
    for _, a in ipairs(actions) do
        vim.keymap.set("n", "<localleader>" .. a[1], a[2], { buffer = buf, desc = "VimDrill: " .. a[3], nowait = true })
    end
end

--- 居中浮窗显示只读文本，q 或 <Esc> 关闭
function M.float(lines, title)
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].bufhidden = "wipe"
    local width = 40
    for _, line in ipairs(lines) do
        width = math.max(width, vim.fn.strdisplaywidth(line) + 2)
    end
    width = math.min(width, vim.o.columns - 4)
    local height = math.min(#lines, vim.o.lines - 6)
    local win = vim.api.nvim_open_win(buf, true, {
        relative = "editor",
        width = width,
        height = height,
        row = math.floor((vim.o.lines - height) / 2) - 1,
        col = math.floor((vim.o.columns - width) / 2),
        style = "minimal",
        border = "rounded",
        title = " " .. title .. " ",
        title_pos = "center",
    })
    for _, key in ipairs({ "q", "<Esc>" }) do
        vim.keymap.set("n", key, function()
            if vim.api.nvim_win_is_valid(win) then
                vim.api.nvim_win_close(win, true)
            end
        end, { buffer = buf, nowait = true })
    end
    return buf, win
end

return M
