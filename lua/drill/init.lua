-- VimDrill：在 Neovim 里做 Vim 练习题，自动判题，记录进度。
-- 用法见 docs/vim-drill.md。
local M = {}

local store = require("drill.store")
local ui = require("drill.ui")

--- 模块顺序也是 `:VimDrill` 菜单里的顺序
M.modules = {
    { name = "motions", title = "移动" },
    { name = "operators", title = "操作符" },
    { name = "textobjects", title = "文本对象" },
    { name = "dot", title = "点命令" },
    { name = "visual", title = "可视模式" },
    { name = "registers", title = "寄存器" },
    { name = "macros", title = "宏" },
    { name = "substitute", title = "查找替换" },
    { name = "ex", title = "Ex 命令" },
    { name = "insert", title = "插入模式" },
    { name = "marks", title = "标记与跳转" },
    { name = "plugins", title = "插件键位" },
    { name = "workflow", title = "窗口与 buffer" },
}

local SUBCOMMANDS = { "random", "weak", "module", "id", "stats", "next", "reset", "hint", "diff", "done", "quit" }

local function module_title(name)
    for _, mod in ipairs(M.modules) do
        if mod.name == name then
            return mod.title
        end
    end
    return name
end

local function notify(msg, level)
    vim.notify("VimDrill: " .. msg, level or vim.log.levels.INFO)
end

-- ---------------------------------------------------------------------------
-- 题库
-- ---------------------------------------------------------------------------

--- 解法里的按键数：<Esc>、<C-r> 这类记法算一个键，字面的 < 要写成 <lt>
function M.key_count(solution)
    local s = type(solution) == "table" and table.concat(solution) or solution
    return vim.fn.strchars((s:gsub("<%a[^<>%s]*>", "x")))
end

--- 位置可以写成 { 行, 列 }，也可以写成 { 行, "子串" }，后者取该子串在起始文本里首次出现的位置
local function resolve_pos(ex, pos, what)
    if not pos then
        return nil
    end
    local row, col = pos[1], pos[2]
    if type(col) == "string" then
        local line = ex.start[row]
        local idx = line and line:find(col, 1, true)
        assert(idx, ("%s: %s 里的子串 %q 在第 %d 行找不到"):format(ex.id, what, col, row))
        col = idx - 1
    end
    return { row, col }
end

local function normalize(ex)
    assert(type(ex.start) == "table", ex.id .. ": 缺少 start")
    ex.level = ex.level or 2
    ex.cursor = resolve_pos(ex, ex.cursor or { 1, 0 }, "cursor")
    ex.goal = resolve_pos(ex, ex.goal, "goal")
    if ex.solution and not ex.par and not ex.manual then
        ex.par = M.key_count(ex.solution)
    end
end

local cache

---@return table[] 所有题目，按模块顺序
function M.exercises()
    if cache then
        return cache
    end
    local list, seen = {}, {}
    for _, mod in ipairs(M.modules) do
        for _, ex in ipairs(require("drill.exercises." .. mod.name)) do
            assert(ex.id, mod.name .. ": 有题目缺少 id")
            assert(not seen[ex.id], "题目 id 重复：" .. ex.id)
            seen[ex.id] = true
            ex.module = mod.name
            normalize(ex)
            list[#list + 1] = ex
        end
    end
    cache = list
    return list
end

--- 建一个装着起始文本的 scratch buffer（自检也用它，保证和真实练习环境一致）
function M.make_buffer(ex)
    local buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "hide"
    -- 写入起始文本时不记撤销，否则按 u 会把题目本身撤掉
    vim.bo[buf].undolevels = -1
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, ex.start)
    vim.bo[buf].undolevels = vim.go.undolevels
    vim.b[buf].autoformat = false
    vim.b[buf].completion = false
    if ex.filetype then
        vim.bo[buf].filetype = ex.filetype
    end
    -- 缩进相关选项固定下来，题目的目标文本才是确定的（放在 filetype 之后，盖过 ftplugin）
    vim.bo[buf].shiftwidth = 2
    vim.bo[buf].tabstop = 2
    vim.bo[buf].softtabstop = 2
    vim.bo[buf].expandtab = true
    vim.bo[buf].textwidth = 0
    for name, value in pairs(ex.bo or {}) do
        vim.bo[buf][name] = value
    end
    vim.diagnostic.enable(false, { bufnr = buf })
    for name, value in pairs(ex.registers or {}) do
        vim.fn.setreg(name, value)
    end
    vim.bo[buf].modified = false
    return buf
end

local function lines_equal(a, b)
    if #a ~= #b then
        return false
    end
    for i = 1, #a do
        if a[i] ~= b[i] then
            return false
        end
    end
    return true
end

--- 判题。ctx 见 make_ctx。ex.test 每次都会被调用，因为它可能要累积状态。
function M.evaluate(ex, ctx)
    if ex.manual then
        return false
    end
    local ok = true
    if ex.test then
        ok = ex.test(ctx) and true or false
    end
    if ex.target and not lines_equal(vim.api.nvim_buf_get_lines(ctx.buf, 0, -1, false), ex.target) then
        ok = false
    end
    if ex.goal then
        local at_goal = false
        if vim.api.nvim_get_current_buf() == ctx.buf then
            local cur = vim.api.nvim_win_get_cursor(0)
            at_goal = cur[1] == ex.goal[1] and cur[2] == ex.goal[2]
        end
        ok = ok and at_goal
    end
    if ex.reg and vim.fn.getreg(ex.reg[1]) ~= ex.reg[2] then
        ok = false
    end
    return ok
end

--- 传给 ex.test 的上下文
---@param s { buf: number, tab: number, ex: table, state: table, info_win?: number, diff_win?: number }
function M.make_ctx(s)
    return {
        buf = s.buf,
        tab = s.tab,
        ex = s.ex,
        state = s.state,
        --- 练习 tab 里的普通窗口（不含说明窗）
        wins = function()
            return ui.work_wins(s)
        end,
    }
end

-- ---------------------------------------------------------------------------
-- 会话
-- ---------------------------------------------------------------------------

local S -- 当前会话；nil 表示没有在练习
local ns = vim.api.nvim_create_namespace("drill_keys")
local group_name = "drill_session"
local check_pending = false

-- ---------------------------------------------------------------------------
-- 按键计数
--
-- 光靠 vim.on_key 数不准，原因有两个（都在本配置下实测过）：
--   1. flash、mini.ai、mini.surround、which-key 用 getcharstr() 读的键不会触发 on_key；
--   2. which-key 会把读到的前缀键用 feedkeys(…, "mit") 重新喂回去，这些键会再以「键入」的身份出现一次。
-- 所以练习期间临时包一层 vim.fn.getcharstr / getchar 和 vim.api.nvim_feedkeys：
-- 前者补上漏掉的键，后者记下被重新喂回的键，等它们再次出现时不重复计数。
-- 退出练习时全部还原。
-- ---------------------------------------------------------------------------

-- 鼠标、滚轮、焦点这类事件不算按键
local NOT_KEYS = { "Mouse", "ScrollWheel", "Focus", "Drag", "Release", "Ignore", "Cmd", "SNR", "Plug" }

--- 调试用：`:let g:drill_debug = 1` 后，原始事件记到 require("drill")._log 里
M._log = {}
local function trace(...)
    if vim.g.drill_debug then
        M._log[#M._log + 1] = table.concat(vim.tbl_map(tostring, { ... }), " ")
    end
end

local fed = {} -- 被插件重新喂回、还没被消费的键
local wrapped = {} -- 被临时替换掉的原函数

--- 把一串按键拆成单个键的列表，<C-r> 这类特殊键算一个
local function tokens(keys)
    local out = {}
    local str = vim.fn.keytrans(keys)
    local i = 1
    while i <= #str do
        local tok = str:match("^<%a[^<>%s]*>", i) or vim.fn.strcharpart(str:sub(i), 0, 1)
        if tok == "" then
            break
        end
        out[#out + 1] = tok
        i = i + #tok
    end
    return out
end

local function is_key(tok)
    if tok:sub(1, 1) == "<" and #tok > 1 then
        for _, word in ipairs(NOT_KEYS) do
            if tok:find(word, 1, true) then
                return false
            end
        end
    end
    return true
end

local function counting()
    return S ~= nil and not S.passed
end

local function count_real(n)
    S.keys = S.keys + n
    S.started = S.started or vim.uv.hrtime()
end

--- 喂回来的键在 Neovim 下一次停下来等输入之前必然已经处理完。
--- vim.schedule 的回调正好在那个时刻执行，所以用它来清掉没对上号的残留
---（有的键被映射吃掉后不会再以任何形式出现）。
local fed_gen = 0
local function expire_fed_when_idle()
    fed_gen = fed_gen + 1
    local gen = fed_gen
    vim.schedule(function()
        if gen == fed_gen then
            fed = {}
        end
    end)
end

local function take_fed(tok)
    for i, t in ipairs(fed) do
        if t == tok then
            table.remove(fed, i)
            return true
        end
    end
    return false
end

-- mini.ai 的 i/a/in/an 是 expr 映射，求值过程中会自己 getcharstr 读下一个键。
-- 这会让触发映射的键丢掉「键入」标记：on_key 只看到一个 typed 为空的 <Cmd>。
-- 实测下来，这种事件出现时如果没有待对账的喂回键，就说明正好有一个用户按的键没被记到；
-- 有待对账的喂回键则说明那些键已经在 which-key 读取时记过了。
-- （已知的例外：d2in( 这种计数后直接跟两键前缀的写法会少记一个键。）
local read_since_key = false

local function on_key(key, typed)
    if not counting() then
        return
    end
    local candidate = read_since_key
    read_since_key = false
    trace("K", vim.fn.keytrans(key), "|", vim.fn.keytrans(typed or ""), "keys=" .. S.keys, "fed=" .. #fed)
    if typed and typed ~= "" then
        for _, tok in ipairs(tokens(typed)) do
            if is_key(tok) and not take_fed(tok) then
                count_real(1)
            end
        end
    elseif #fed > 0 then
        -- 操作符等待状态下，喂回来的键会以「非键入」的形式出现
        local toks = tokens(key)
        if #toks == 1 then
            take_fed(toks[1])
        end
    elseif candidate and vim.fn.keytrans(key) == "<Cmd>" then
        count_real(1)
    end
end

local function wrap_getchar(name)
    local orig = vim.fn[name]
    wrapped[name] = orig
    local wrapper
    wrapper = function(...)
        local arg = ...
        if not counting() or arg == 1 or arg == true then
            return orig(...) -- 只是探测有没有输入，不消费
        end
        -- 阻塞读取且没有待处理的输入：接下来读到的一定是用户刚按的键
        local waiting = (arg == nil or arg == -1) and wrapped.getcharstr(1) == ""
        local r = orig(...)
        local s = type(r) == "number" and (r > 0 and vim.fn.nr2char(r) or "") or r
        trace("G", name, "waiting=" .. tostring(waiting), vim.fn.keytrans(tostring(s)), "fed=" .. #fed)
        -- 宏回放时读到的字符来自寄存器，不是用户按的
        local replaying = vim.fn.reg_executing() ~= ""
        read_since_key = not replaying
        if type(s) == "string" and s ~= "" and counting() and not replaying then
            for _, tok in ipairs(tokens(s)) do
                if is_key(tok) then
                    if waiting then
                        fed = {}
                        count_real(1)
                    elseif not take_fed(tok) then
                        count_real(1)
                    end
                end
            end
        end
        return r
    end
    vim.fn[name] = wrapper
    wrapped[name .. ":wrapper"] = wrapper
end

local function install_key_tap()
    fed = {}
    vim.on_key(on_key, ns)
    wrap_getchar("getcharstr")
    wrap_getchar("getchar")
    local orig_feedkeys = vim.api.nvim_feedkeys
    wrapped.feedkeys = orig_feedkeys
    wrapped["feedkeys:wrapper"] = function(keys, flags, escape_ks)
        trace("F", vim.fn.keytrans(keys), flags)
        if counting() and type(flags) == "string" and flags:find("t", 1, true) then
            for _, tok in ipairs(tokens(keys)) do
                fed[#fed + 1] = tok
            end
            expire_fed_when_idle()
        end
        return orig_feedkeys(keys, flags, escape_ks)
    end
    vim.api.nvim_feedkeys = wrapped["feedkeys:wrapper"]
end

local function remove_key_tap()
    vim.on_key(nil, ns)
    -- 只在没人在我们之后再包一层的情况下还原，避免把别人的替换冲掉
    for _, name in ipairs({ "getcharstr", "getchar" }) do
        if wrapped[name] and vim.fn[name] == wrapped[name .. ":wrapper"] then
            vim.fn[name] = wrapped[name]
        end
    end
    if wrapped.feedkeys and vim.api.nvim_feedkeys == wrapped["feedkeys:wrapper"] then
        vim.api.nvim_feedkeys = wrapped.feedkeys
    end
    wrapped = {}
    fed = {}
end

--- buffer 内的 \h、\d 等键位本身不该算进按键数
local function uncount(n)
    if S and not S.passed then
        S.keys = math.max(0, S.keys - n)
    end
end

local function elapsed()
    return S.started and (vim.uv.hrtime() - S.started) / 1e9 or 0
end

local function finish_current(ok)
    local ex = S.ex
    local it = store.record(ex.id, { ok = ok, peek = S.peeked, keys = S.keys, time = elapsed() })
    local r = { id = ex.id, ok = ok, peek = S.peeked, keys = S.keys, time = elapsed(), par = ex.par }
    r.best_keys = it.best_keys
    S.results[#S.results + 1] = r
    S.recorded = true
    return r
end

local function pass()
    S.result = finish_current(true)
    S.passed = true
    ui.render(S)
end

local function check()
    check_pending = false
    if not S then
        return
    end
    if not vim.api.nvim_tabpage_is_valid(S.tab) then
        return M.stop({ silent = true })
    end
    -- 练习窗都被关掉了，只剩说明窗：当作退出
    if #ui.work_wins(S) == 0 then
        return M.stop()
    end
    if S.passed or S.ex.manual then
        return
    end
    local mode = vim.api.nvim_get_mode()
    if mode.mode ~= "n" or mode.blocking then
        return
    end
    if vim.fn.reg_recording() ~= "" or vim.fn.reg_executing() ~= "" then
        return
    end
    local ok = M.evaluate(S.ex, M.make_ctx(S))
    if ok and vim.api.nvim_get_current_tabpage() == S.tab then
        pass()
    end
end

local function schedule_check()
    if not check_pending then
        check_pending = true
        vim.schedule(check)
    end
end

local function actions()
    return {
        { "n", M.next, "下一题" },
        { "r", M.reset, "重置本题" },
        { "h", M.hint, "看参考解法" },
        { "d", M.diff, "对比目标文本" },
        { "y", M.done, "标记手动题完成" },
        { "q", M.stop, "退出练习" },
    }
end

local function show(idx)
    local ex = S.queue[idx]
    S.idx, S.ex = idx, ex
    S.module_title = module_title(ex.module)
    S.passed, S.peeked, S.recorded = false, false, false
    S.keys, S.started, S.state, S.result = 0, nil, {}, nil

    local old = S.buf
    S.buf = M.make_buffer(ex)
    ui.layout(S)
    if old and vim.api.nvim_buf_is_valid(old) then
        vim.api.nvim_buf_delete(old, { force = true })
    end
    pcall(vim.api.nvim_buf_set_name, S.buf, "drill://" .. ex.id)
    vim.api.nvim_win_set_cursor(0, { ex.cursor[1], ex.cursor[2] })
    ui.keymaps(S.buf, actions())
    ui.mark_goal(S)
    ui.render(S)
end

local function summary()
    local total, passed, clean, ratio_sum, ratio_n = #S.results, 0, 0, 0, 0
    for _, r in ipairs(S.results) do
        if r.ok then
            passed = passed + 1
            if not r.peek then
                clean = clean + 1
                if r.par and r.par > 0 then
                    ratio_sum, ratio_n = ratio_sum + r.keys / r.par, ratio_n + 1
                end
            end
        end
    end
    if total == 0 then
        return nil
    end
    local msg = ("本轮 %d 题：通过 %d（独立完成 %d），未通过 %d"):format(
        total,
        passed,
        clean,
        total - passed
    )
    if ratio_n > 0 then
        msg = msg .. ("，平均按键比 %.2f"):format(ratio_sum / ratio_n)
    end
    return msg
end

---@param queue table[] 题目列表
function M.start(queue)
    if #queue == 0 then
        return notify("没有符合条件的题目", vim.log.levels.WARN)
    end
    if S then
        M.stop({ silent = true })
    end
    S = { queue = queue, results = {} }
    -- 练习会反复 yank 和删除，结束时把系统剪贴板还原
    local ok, info = pcall(vim.fn.getreginfo, "+")
    S.saved_clipboard = ok and info or nil
    S.tab = ui.open_tab()

    install_key_tap()
    local group = vim.api.nvim_create_augroup(group_name, { clear = true })
    vim.api.nvim_create_autocmd({
        "SafeState",
        "TextChanged",
        "InsertLeave",
        "CursorMoved",
        "TextYankPost",
        "RecordingLeave",
        "WinNew",
        "WinClosed",
        "BufEnter",
        "TabEnter",
        "TabClosed",
    }, { group = group, callback = schedule_check })

    show(1)
end

function M.stop(opts)
    if not S then
        return
    end
    opts = opts or {}
    local s = S
    if not s.recorded and (s.keys > 0 or s.peeked) then
        finish_current(false)
    end
    local msg = summary()
    S = nil

    remove_key_tap()
    pcall(vim.api.nvim_del_augroup_by_name, group_name)
    if vim.api.nvim_tabpage_is_valid(s.tab) then
        if #vim.api.nvim_list_tabpages() > 1 then
            vim.cmd("silent! tabclose! " .. vim.api.nvim_tabpage_get_number(s.tab))
        else
            vim.api.nvim_set_current_tabpage(s.tab)
            vim.cmd("silent! only!")
            vim.cmd("enew")
        end
    end
    for _, buf in ipairs({ s.buf, s.info_buf, s.diff_buf }) do
        if buf and vim.api.nvim_buf_is_valid(buf) then
            vim.api.nvim_buf_delete(buf, { force = true })
        end
    end
    if s.saved_clipboard then
        pcall(vim.fn.setreg, "+", s.saved_clipboard)
    end
    if msg and not opts.silent then
        notify(msg)
    end
end

local function need_session()
    if not S then
        notify("当前没有在练习，先用 :VimDrill 开始", vim.log.levels.WARN)
        return false
    end
    return true
end

function M.next()
    if not need_session() then
        return
    end
    if not S.recorded then
        finish_current(false) -- 没通过就换题，记为跳过
    end
    if S.idx >= #S.queue then
        return M.stop()
    end
    show(S.idx + 1)
end

function M.reset()
    if not need_session() then
        return
    end
    local peeked = S.peeked
    show(S.idx)
    -- 看过答案这件事不因重置而清零；已经记过成绩的题，重做时再通过会另记一次
    S.peeked = peeked
    ui.render(S)
end

function M.hint()
    if not need_session() then
        return
    end
    uncount(2)
    if not S.passed then
        S.peeked = true
    end
    ui.render(S)
end

function M.diff()
    if not need_session() then
        return
    end
    uncount(2)
    ui.toggle_diff(S)
end

function M.done()
    if not need_session() then
        return
    end
    if not S.ex.manual then
        return notify("这道题会自动判定，不需要手动标记")
    end
    if not S.passed then
        vim.api.nvim_set_current_tabpage(S.tab)
        pass()
    end
end

--- 练习窗顶栏显示的实时状态
function M.winbar()
    if not S then
        return ""
    end
    local parts = { " VimDrill", S.ex.id }
    if S.ex.manual then
        parts[#parts + 1] = "自查题"
    else
        local keys = ("按键 %d"):format(S.passed and S.result and S.result.keys or S.keys)
        if S.ex.par then
            keys = keys .. (" / 参考 %d"):format(S.ex.par)
        end
        parts[#parts + 1] = keys
    end
    if S.passed then
        parts[#parts + 1] = "✓"
    elseif S.peeked then
        parts[#parts + 1] = "已看答案"
    end
    return (table.concat(parts, "  "):gsub("%%", "%%%%"))
end

--- 测试用：当前会话的只读快照
function M._state()
    if not S then
        return nil
    end
    return {
        id = S.ex.id,
        idx = S.idx,
        total = #S.queue,
        keys = S.keys,
        passed = S.passed,
        peeked = S.peeked,
        tab = S.tab,
        buf = S.buf,
    }
end

-- ---------------------------------------------------------------------------
-- 出题
-- ---------------------------------------------------------------------------

local seeded = false

--- 按权重不放回地抽 n 道
local function sample(pool, n)
    if not seeded then
        math.randomseed(os.time())
        seeded = true
    end
    local items = {}
    for _, ex in ipairs(pool) do
        items[#items + 1] = { ex = ex, w = store.weight(ex) }
    end
    local out = {}
    while #out < n and #items > 0 do
        local total = 0
        for _, it in ipairs(items) do
            total = total + it.w
        end
        local r, pick = math.random() * total, #items
        for i, it in ipairs(items) do
            r = r - it.w
            if r <= 0 then
                pick = i
                break
            end
        end
        out[#out + 1] = table.remove(items, pick).ex
    end
    return out
end

function M.random(n)
    M.start(sample(M.exercises(), n or 10))
end

function M.weak(n)
    local pool = vim.tbl_filter(store.is_weak, M.exercises())
    if #pool == 0 then
        return notify("还没有弱项记录，先做几轮随机练习")
    end
    M.start(sample(pool, n or 10))
end

---@param name string 模块名
---@param level? number 只做这个难度
function M.module(name, level)
    local pool = vim.tbl_filter(function(ex)
        return ex.module == name and (not level or ex.level == level)
    end, M.exercises())
    if #pool == 0 then
        return notify(
            ("没有模块 %s%s 的题目"):format(name, level and (" L" .. level) or ""),
            vim.log.levels.WARN
        )
    end
    M.start(pool)
end

function M.by_id(id)
    for _, ex in ipairs(M.exercises()) do
        if ex.id == id then
            return M.start({ ex })
        end
    end
    notify("没有这道题：" .. tostring(id), vim.log.levels.WARN)
end

-- ---------------------------------------------------------------------------
-- 统计与菜单
-- ---------------------------------------------------------------------------

local function module_progress(name)
    local total, passed, clean, ratio_sum, ratio_n = 0, 0, 0, 0, 0
    for _, ex in ipairs(M.exercises()) do
        if ex.module == name then
            total = total + 1
            local it = store.get(ex.id)
            if it and it.pass > 0 then
                passed = passed + 1
            end
            if it and it.clean > 0 then
                clean = clean + 1
            end
            local ratio = store.ratio(ex)
            if ratio then
                ratio_sum, ratio_n = ratio_sum + ratio, ratio_n + 1
            end
        end
    end
    return { total = total, passed = passed, clean = clean, ratio = ratio_n > 0 and ratio_sum / ratio_n or nil }
end

function M.stats_lines()
    local pad = ui.pad
    local L = { "", " " .. pad("模块", 26) .. pad("通过", 10) .. pad("独立完成", 12) .. "平均按键比", "" }
    local sum = { total = 0, passed = 0, clean = 0 }
    for _, mod in ipairs(M.modules) do
        local p = module_progress(mod.name)
        sum.total, sum.passed, sum.clean = sum.total + p.total, sum.passed + p.passed, sum.clean + p.clean
        L[#L + 1] = " "
            .. pad(mod.name .. " " .. mod.title, 26)
            .. pad(("%d/%d"):format(p.passed, p.total), 10)
            .. pad(tostring(p.clean), 12)
            .. (p.ratio and ("%.2f"):format(p.ratio) or "-")
    end
    L[#L + 1] = ""
    L[#L + 1] = " " .. pad("合计", 26) .. pad(("%d/%d"):format(sum.passed, sum.total), 10) .. tostring(sum.clean)

    local weak = vim.tbl_filter(store.is_weak, M.exercises())
    table.sort(weak, function(a, b)
        return store.weight(a) > store.weight(b)
    end)
    L[#L + 1] = ""
    L[#L + 1] = " 最弱的题（:VimDrill weak 专门练它们）"
    if #weak == 0 then
        L[#L + 1] = "   暂无"
    end
    for i = 1, math.min(10, #weak) do
        local ex = weak[i]
        local it = store.get(ex.id)
        local why
        if not it.last.ok then
            why = "上次未通过"
        elseif it.last.peek or it.clean == 0 then
            why = "看了答案"
        else
            why = ("按键比 %.1f"):format(store.ratio(ex) or 0)
        end
        L[#L + 1] = "   " .. pad(ex.id, 10) .. pad(ex.title, 34) .. why
    end

    L[#L + 1] = ""
    L[#L + 1] = " 《Vim 实用技巧》里还没有题目覆盖的章节"
    local ch_no = 0
    for _, ch in ipairs(require("drill.book").coverage(M.exercises())) do
        ch_no = ch_no + 1
        if ch.count == 0 then
            L[#L + 1] = ("   第 %d 章 %s（技巧 %d–%d）"):format(ch_no, ch.title, ch.first, ch.last)
        end
    end
    L[#L + 1] = ""
    return L
end

function M.stats()
    ui.float(M.stats_lines(), "VimDrill 统计")
end

function M.menu()
    local items = {
        { label = "随机 10 题（优先没做过的和弱项）", run = M.random },
        { label = "只练弱项", run = M.weak },
    }
    for _, mod in ipairs(M.modules) do
        local p = module_progress(mod.name)
        items[#items + 1] = {
            label = ("模块：%s %s（通过 %d/%d）"):format(mod.name, mod.title, p.passed, p.total),
            run = function()
                M.module(mod.name)
            end,
        }
    end
    items[#items + 1] = { label = "查看统计", run = M.stats }
    vim.ui.select(items, {
        prompt = "VimDrill",
        format_item = function(item)
            return item.label
        end,
    }, function(choice)
        if choice then
            choice.run()
        end
    end)
end

-- ---------------------------------------------------------------------------
-- :VimDrill 命令
-- ---------------------------------------------------------------------------

function M.command(opts)
    local args = opts.fargs
    local sub = args[1]
    if not sub then
        return M.menu()
    end
    if sub == "random" then
        M.random(tonumber(args[2]))
    elseif sub == "weak" then
        M.weak(tonumber(args[2]))
    elseif sub == "module" then
        if not args[2] then
            return notify("用法：:VimDrill module <模块> [难度 1-3]", vim.log.levels.WARN)
        end
        M.module(args[2], tonumber(args[3]))
    elseif sub == "id" then
        M.by_id(args[2])
    elseif sub == "stats" then
        M.stats()
    elseif sub == "next" then
        M.next()
    elseif sub == "reset" then
        M.reset()
    elseif sub == "hint" then
        M.hint()
    elseif sub == "diff" then
        M.diff()
    elseif sub == "done" then
        M.done()
    elseif sub == "quit" then
        M.stop()
    else
        notify(
            "未知子命令：" .. sub .. "（可用：" .. table.concat(SUBCOMMANDS, "、") .. "）",
            vim.log.levels.WARN
        )
    end
end

function M.complete(arglead, cmdline)
    local parts = vim.split(vim.trim(cmdline), "%s+")
    local n = #parts + (cmdline:match("%s$") and 1 or 0)
    local candidates = {}
    if n <= 2 then
        candidates = SUBCOMMANDS
    elseif n == 3 and parts[2] == "module" then
        for _, mod in ipairs(M.modules) do
            candidates[#candidates + 1] = mod.name
        end
    elseif n == 3 and parts[2] == "id" then
        for _, ex in ipairs(M.exercises()) do
            candidates[#candidates + 1] = ex.id
        end
    elseif n == 4 and parts[2] == "module" then
        candidates = { "1", "2", "3" }
    end
    return vim.tbl_filter(function(c)
        return vim.startswith(c, arglead)
    end, candidates)
end

return M
