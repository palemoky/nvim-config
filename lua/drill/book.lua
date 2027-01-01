-- 《Vim 实用技巧》（第 2 版）的章节与技巧编号范围，用于统计题库覆盖了哪些章节。
-- 编号按官方目录核对：https://media.pragprog.com/titles/dnvim2/TOC.pdf
local M = {}

M.chapters = {
    { 1, 6, "Vim 解决问题的方式" },
    { 7, 12, "普通模式" },
    { 13, 19, "插入模式" },
    { 20, 26, "可视模式" },
    { 27, 36, "命令行模式" },
    { 37, 41, "管理多个文件" },
    { 42, 46, "打开及保存文件" },
    { 47, 55, "用动作命令在文档中移动" },
    { 56, 59, "在文件间跳转" },
    { 60, 64, "复制与粘贴" },
    { 65, 72, "宏" },
    { 73, 79, "按模式匹配及按原义匹配" },
    { 80, 87, "查找" },
    { 88, 97, "替换" },
    { 98, 101, "global 命令" },
    { 102, 104, "用 ctags 建立索引并浏览源代码" },
    { 105, 108, "编译代码并通过 Quickfix 列表浏览错误" },
    { 109, 111, "用 grep、vimgrep 及其他工具做项目范围的查找" },
    { 112, 119, "自动补全" },
    { 120, 123, "拼写检查" },
}

--- 题目的 ref 可以是单个编号，也可以是编号列表
---@param ref number|number[]|nil
---@return number[]
function M.refs(ref)
    if ref == nil then
        return {}
    end
    return type(ref) == "table" and ref or { ref }
end

---@param ref number|number[]|nil
---@return string|nil
function M.label(ref)
    local refs = M.refs(ref)
    if #refs == 0 then
        return nil
    end
    return "《Vim 实用技巧》技巧 " .. table.concat(refs, "、")
end

--- 每章有多少道题引用了它
---@param exercises table[]
---@return { title: string, first: number, last: number, count: number }[]
function M.coverage(exercises)
    local out = {}
    for i, ch in ipairs(M.chapters) do
        out[i] = { first = ch[1], last = ch[2], title = ch[3], count = 0 }
    end
    for _, ex in ipairs(exercises) do
        local hit = {}
        for _, n in ipairs(M.refs(ex.ref)) do
            for i, ch in ipairs(M.chapters) do
                if n >= ch[1] and n <= ch[2] then
                    hit[i] = true
                end
            end
        end
        for i in pairs(hit) do
            out[i].count = out[i].count + 1
        end
    end
    return out
end

return M
