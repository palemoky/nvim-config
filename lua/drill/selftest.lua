-- 题库自检：在完整配置下回放每道题的参考解法，断言它确实能通过判题。
--
--   nvim --headless "+lua require('drill.selftest').run()"
--
-- 只跑一部分：DRILL_ONLY=textobj nvim --headless ...（按 id 做 Lua 模式匹配）
-- 题目标了 verify = false 或 manual = true 的会跳过。
local M = {}

local function feed(keys)
    -- m：允许映射（要测的就是本配置下的行为）；t：当作真实键入（宏录制需要）；x：执行到输入耗尽
    vim.api.nvim_feedkeys(vim.keycode(keys), "mtx", false)
end

local function reset_editor()
    vim.cmd("silent! tabonly!")
    vim.cmd("silent! only!")
    vim.cmd("silent! nohlsearch")
    -- flash 的 f/t 在跳转后会保持「再按一次 f 就重复」的状态，靠 CursorMoved 事件清掉。
    -- 回放是同步的，中间没有事件循环，所以每题之间手动触发一次，免得上一题的状态串到下一题。
    pcall(vim.api.nvim_exec_autocmds, "CursorMoved", { modeline = false })
end

local function snapshot(buf)
    local cur = vim.api.nvim_win_get_cursor(0)
    return {
        lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false),
        cursor = { cur[1], cur[2] },
        mode = vim.api.nvim_get_mode().mode,
    }
end

---@return boolean ok, string? detail
local function run_one(drill, ex)
    reset_editor()
    local buf = drill.make_buffer(ex)
    vim.api.nvim_win_set_buf(0, buf)
    vim.api.nvim_win_set_cursor(0, { ex.cursor[1], ex.cursor[2] })
    local s = { buf = buf, tab = vim.api.nvim_get_current_tabpage(), ex = ex, state = {} }
    local ctx = drill.make_ctx(s)

    -- 真实练习里开局也会先判一次（有的 test 靠这一次记下初始状态）
    if drill.evaluate(ex, ctx) then
        return false, "起始状态就已经满足通过条件"
    end

    local chunks = type(ex.solution) == "table" and ex.solution or { ex.solution }
    local ok = false
    for _, chunk in ipairs(chunks) do
        local fed, err = pcall(feed, chunk)
        if not fed then
            return false, "回放出错：" .. tostring(err)
        end
        ok = drill.evaluate(ex, ctx)
    end
    local snap = snapshot(vim.api.nvim_get_current_buf() == buf and buf or vim.api.nvim_get_current_buf())
    if snap.mode ~= "n" then
        feed("<Esc>")
        return false, "解法结束时不在普通模式（" .. snap.mode .. "）"
    end
    if ok then
        return true
    end

    local detail = {}
    if ex.target then
        detail[#detail + 1] = "实际文本：" .. vim.inspect(vim.api.nvim_buf_get_lines(buf, 0, -1, false))
        detail[#detail + 1] = "目标文本：" .. vim.inspect(ex.target)
    end
    if ex.goal then
        detail[#detail + 1] = ("实际光标 {%d, %d}，目标 {%d, %d}"):format(
            snap.cursor[1],
            snap.cursor[2],
            ex.goal[1],
            ex.goal[2]
        )
    end
    if ex.reg then
        detail[#detail + 1] = ("寄存器 %s = %s，期望 %s"):format(
            ex.reg[1],
            vim.inspect(vim.fn.getreg(ex.reg[1])),
            vim.inspect(ex.reg[2])
        )
    end
    if ex.test then
        detail[#detail + 1] = "test 函数未通过，state = " .. vim.inspect(s.state)
    end
    return false, table.concat(detail, "\n    ")
end

local function lint(ex)
    local problems = {}
    for _, field in ipairs({ "title", "desc", "level" }) do
        if ex[field] == nil then
            problems[#problems + 1] = "缺少 " .. field
        end
    end
    if not (ex.manual or ex.target or ex.goal or ex.reg or ex.test) then
        problems[#problems + 1] = "没有任何判题条件（target / goal / reg / test / manual）"
    end
    if not ex.manual and not ex.solution then
        problems[#problems + 1] = "缺少 solution"
    end
    for _, n in ipairs(require("drill.book").refs(ex.ref)) do
        if type(n) ~= "number" or n < 1 or n > 123 then
            problems[#problems + 1] = "ref 超出范围：" .. tostring(n)
        end
    end
    return problems
end

local function execute()
    local out = {}
    local function say(line)
        out[#out + 1] = line
    end

    local loaded, drill = pcall(require, "drill")
    local exercises = loaded and select(2, pcall(drill.exercises)) or nil
    if type(exercises) ~= "table" then
        io.stdout:write("题库加载失败：" .. tostring(loaded and exercises or drill) .. "\n")
        vim.cmd("cquit 2")
    end

    local only = vim.env.DRILL_ONLY
    local passed, failed, skipped = 0, 0, {}

    local function finish()
        reset_editor()
        say(("通过 %d，失败 %d，跳过 %d（共 %d 题）"):format(passed, failed, #skipped, #exercises))
        if #skipped > 0 then
            say("跳过（手动题或 verify = false）：" .. table.concat(skipped, " "))
        end
        io.stdout:write(table.concat(out, "\n") .. "\n")
        vim.cmd(failed > 0 and "cquit 1" or "qall!")
    end

    local function check(ex)
        local problems = lint(ex)
        if #problems > 0 then
            failed = failed + 1
            say(("FAIL %s  %s"):format(ex.id, table.concat(problems, "；")))
        elseif ex.manual or ex.verify == false then
            skipped[#skipped + 1] = ex.id
        else
            local ok, res, detail = pcall(run_one, drill, ex)
            if ok and res then
                passed = passed + 1
            else
                failed = failed + 1
                say(("FAIL %s  %s"):format(ex.id, ex.title))
                say("    解法：" .. (type(ex.solution) == "table" and table.concat(ex.solution) or ex.solution))
                say("    " .. tostring(ok and detail or res))
            end
        end
    end

    -- 每题单独占一轮事件循环，让插件里 vim.schedule 出去的收尾工作在题与题之间跑完
    local i = 0
    local function step()
        i = i + 1
        local ex = exercises[i]
        if not ex then
            return finish()
        end
        if not only or ex.id:match(only) then
            local ok, err = pcall(check, ex)
            if not ok then
                failed = failed + 1
                say(("FAIL %s  自检出错：%s"):format(ex.id, tostring(err)))
            end
        end
        vim.defer_fn(step, 5)
    end
    step()
end

function M.run()
    -- 等启动流程走完再跑。无头模式没有 UI，lazy.nvim 不会自己触发 VeryLazy，
    -- 而 LazyVim 的键位、本配置的 keymaps.lua 都挂在这个事件上，所以手动补发。
    vim.defer_fn(function()
        if vim.fn.maparg("<leader>l", "n") == "" then
            vim.api.nvim_exec_autocmds("User", { pattern = "VeryLazy" })
        end
        vim.defer_fn(function()
            local ok, err = pcall(execute)
            if not ok then
                io.stdout:write("自检崩溃：" .. tostring(err) .. "\n")
                vim.cmd("cquit 3")
            end
        end, 300)
    end, 300)
end

return M
