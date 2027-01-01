-- 练习进度：每题的尝试次数、通过次数、最佳成绩，以及据此算出的抽题权重。
-- 存在 stdpath("data")/vim-drill/progress.json，不进 git。
local M = {}

local data

local function path()
    -- VIM_DRILL_PROGRESS 用来在测试时指向临时文件，避免污染真实进度
    return vim.env.VIM_DRILL_PROGRESS or (vim.fn.stdpath("data") .. "/vim-drill/progress.json")
end

function M.load()
    if data then
        return data
    end
    data = { version = 1, items = {} }
    local f = io.open(path(), "r")
    if f then
        local ok, decoded = pcall(vim.json.decode, f:read("*a"))
        f:close()
        if ok and type(decoded) == "table" and type(decoded.items) == "table" then
            data = decoded
        end
    end
    return data
end

function M.save()
    local p = path()
    vim.fn.mkdir(vim.fs.dirname(p), "p")
    local f, err = io.open(p, "w")
    if not f then
        vim.notify("VimDrill: 无法写入进度文件：" .. tostring(err), vim.log.levels.WARN)
        return
    end
    f:write(vim.json.encode(M.load()))
    f:close()
end

---@param id string
function M.get(id)
    return M.load().items[id]
end

--- 记录一次练习结果
---@param id string
---@param r { ok: boolean, peek: boolean, keys: number, time: number }
function M.record(id, r)
    local items = M.load().items
    local it = items[id] or { seen = 0, pass = 0, clean = 0, skip = 0 }
    it.seen = it.seen + 1
    if r.ok then
        it.pass = it.pass + 1
        if not r.peek then
            -- 只有没看答案的通过才算进最佳成绩
            it.clean = it.clean + 1
            it.best_keys = math.min(it.best_keys or math.huge, r.keys)
            it.best_time = math.min(it.best_time or math.huge, r.time)
        end
    else
        it.skip = it.skip + 1
    end
    it.last = { ok = r.ok, peek = r.peek or false, keys = r.keys, time = r.time, ts = os.time() }
    items[id] = it
    M.save()
    return it
end

--- 最近一次通过时的按键数与参考按键数之比；没有可比数据时返回 nil
function M.ratio(ex)
    local it = M.get(ex.id)
    if it and it.last and it.last.ok and ex.par and ex.par > 0 and not ex.manual then
        return it.last.keys / ex.par
    end
end

--- 是否算弱项：做过，但上次跳过、看了答案，或按键数明显多于参考
function M.is_weak(ex)
    local it = M.get(ex.id)
    if not it or not it.last then
        return false
    end
    if not it.last.ok or it.last.peek or it.clean == 0 then
        return true
    end
    local ratio = M.ratio(ex)
    return ratio ~= nil and ratio > 1.5
end

--- 抽题权重：没做过的最高，弱项其次，近期做得好的最低，久未练习的会慢慢回升
function M.weight(ex)
    local it = M.get(ex.id)
    if not it or not it.last then
        return 10
    end
    local w = 1
    if not it.last.ok or it.last.peek then
        w = w + 6
    end
    local ratio = M.ratio(ex)
    if ratio and ratio > 1 then
        w = w + math.min(4, (ratio - 1) * 4)
    end
    local days = (os.time() - (it.last.ts or 0)) / 86400
    w = w + math.min(3, days * 0.5)
    if it.clean >= 3 and (ratio or 1) <= 1.2 then
        w = w * 0.3
    end
    return w
end

return M
