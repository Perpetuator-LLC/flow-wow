-------------------------------------------------------------------------------
-- Flow - TipRows.lua
-- A tooltip that fits: how many lines Flow may write, and what the last one says (26.53.2).
--
-- "this tooltip is too much": a troll dropped fifteen pages of one book, and Flow wrote a line for each. A tooltip
-- that writes a line for everything in a list grows with the list, so every such list goes through here:
--
--   TR.Short(heads)          without Ctrl: at most TR.SHORT lines, the "Hold Ctrl" one among them, which also says
--                            how many things aren't named ("and 4 more. Hold Ctrl for details")
--   TR.Blocks(blocks, max)   with Ctrl: every thing's own line first, then as much of what's under each as fits,
--                            the first one's before the others'
--   TR.Cut(rows, max, fmt)   one plain list: the first ones, then "and 4 more"
--
-- They only choose among rows: a row is whatever the caller writes (a text, or { text, r, g, b }). A caller whose rows
-- aren't texts gives row = fn(text) -> one of its rows, for "and 4 more".
-------------------------------------------------------------------------------

local _, ns = ...
local TR = {}
ns.tipRows = TR

TR.SHORT = 3    -- lines without Ctrl, the hint included
TR.LONG = 15    -- lines of one list with Ctrl
TR.TALL = 30    -- lines of a tooltip about several things (areas over each other, a camp's quests)
TR.HINT = "Hold Ctrl for details"

function TR.More(n) return string.format("and %d more", n) end

-- Pure: the first rows of a list, at most max lines with the one that says how many are left out.
-- fmt: that line's words, with %d. -> rows, how many are left out
function TR.Cut(rows, max, fmt, row)
    rows, max = rows or {}, math.max(2, max or TR.LONG)
    if #rows <= max then return rows, 0 end
    local out = {}
    for i = 1, max - 1 do out[i] = rows[i] end
    local left = #rows - (max - 1)
    local text = string.format(fmt or "and %d more", left)
    out[max] = row and row(text) or text
    return out, left
end

-- Pure: the lines without Ctrl. heads: one row a thing, the most useful first. -> rows (the last is the hint), or none
function TR.Short(heads, max)
    local out, n = {}, #(heads or {})
    if n == 0 then return out end
    local shown = math.min(n, (max or TR.SHORT) - 1)
    for i = 1, shown do out[i] = heads[i] end
    out[shown + 1] = n > shown and (TR.More(n - shown) .. ". " .. TR.HINT) or TR.HINT
    return out
end

-- Pure: the lines with Ctrl. blocks: { { head = row, lines = { rows } } }, the most useful first; max: lines in all;
-- gap: a row to put between two blocks. -> rows, how many blocks are left out
function TR.Blocks(blocks, max, gap, row)
    blocks, max = blocks or {}, max or TR.LONG
    local n, each = #blocks, gap and 2 or 1
    local function size(b) return #(b.lines or {}) end
    -- What's under the first may push out the last things, never the first few (four of them in 15 lines, seven in 30).
    local kept = 1 + math.min(n - 1, math.floor(max / 5))
    local room = max - (kept * each - (gap and 1 or 0)) - (n > kept and 1 or 0)
    local first = n > 0 and TR.Cut(blocks[1].lines, math.max(2, room), "  and %d more", row) or {}
    room = max - #first - (gap and -1 or 0)   -- (for the blocks' own lines)
    local shown = math.min(n, math.floor(room / each))
    if shown < n then shown = math.max(1, math.floor((room - 1) / each)) end
    room = room - shown * each - (shown < n and 1 or 0)
    local out = {}
    for i = 1, shown do
        local b = blocks[i]
        if gap and i > 1 then out[#out + 1] = gap end
        out[#out + 1] = b.head
        local lines = i == 1 and first or b.lines or {}
        if i > 1 and size(b) > room then lines = {} end
        for _, l in ipairs(lines) do out[#out + 1] = l end
        if i > 1 then room = room - #lines end
    end
    if shown < n then out[#out + 1] = row and row(TR.More(n - shown)) or TR.More(n - shown) end
    return out, n - shown
end
