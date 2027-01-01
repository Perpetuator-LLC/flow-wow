-------------------------------------------------------------------------------
-- Flow - BuffOrder.lua
-- (26.53.247) In what order Flow Buffs lists them. "We should put the shortest duration ones at the top ... then the bottom ones stay there
-- without moving around. We keep shoving the new ones in at the bottom, and so it pops up and then down."
--
-- The first of the list stands at the end of the bar that's fixed, the last at the end that grows, whichever way that is. So with what lasts
-- longest first, a heal over time comes and goes at the far end and nothing else moves. It goes by how long a buff lasts in full, never by
-- what's left: two rows never change places while they run down.
--
--   O.Mark(marks, rows, peaks)   after a read: each row gets len (how long in full), seq (which came first) and new (it has just come)
--   O.Sort(rows, way)            in place
--   O.Skip(n, shown, way)        where only some may show: how many are left out at the start of the list
--
-- How long in full: the game's own word (row.lasts), else the longest it was seen with. Known once, it stays for as long as the buff is on you:
-- cast again, or hidden by the game, it keeps its place.
-------------------------------------------------------------------------------

local _, ns = ...
local O = {}
ns.buffOrder = O

O.WAYS = {
    { "still", "Short ones at the moving end", "What lasts longest stands still; short ones come and go at the end that grows. By how long each lasts in full, so nothing changes places while it runs down." },
    { "soonest", "Soonest to run out first", "By the time that's left. Rows change places as they run down." },
    { "game", "As the game gives them", "In the game's own order." },
}

local HUGE = math.huge
local count = 0
function O.New() return { of = {}, seen = {} } end

-- marks: one list's memory (O.New), from read to read. rows: a fresh read, never rows kept from before. peaks: the longest each was seen
-- with (B.Peaks).
function O.Mark(marks, rows, peaks)
    local of, seen, first = marks.of, marks.seen, not marks.read
    marks.read = true
    for k in pairs(seen) do seen[k] = nil end
    for _, r in ipairs(rows) do
        local name = r.key or r.name
        local k, n = name, 1
        while seen[k] do n = n + 1; k = name .. "#" .. n end       -- (the same one from somebody else)
        seen[k] = true
        local m = of[k]
        r.new = nil
        if not m then
            count = count + 1
            m = { seq = count }
            of[k] = m
            r.new = not first or nil
        end
        if r.at == HUGE then m.len, m.sure = HUGE, nil
        elseif not m.sure then
            if r.lasts then m.len, m.sure = r.lasts, true
            elseif not m.len or m.len == HUGE then m.len = peaks and peaks[name] or 0 end
        end
        r.len, r.seq = m.len, m.seq
    end
    for k in pairs(of) do if not seen[k] then of[k] = nil end end
    return marks
end

-- The longest first; as long as each other: the one that came first.
local function still(a, b)
    local x, y = a.len or 0, b.len or 0
    if x ~= y then return x > y end
    return (a.seq or 0) < (b.seq or 0)
end
-- Soonest to run out first; the ones with no end last, by name.
local function soonest(a, b)
    if a.at ~= b.at then return a.at < b.at end
    return a.name < b.name
end
function O.Sort(rows, way)
    if way == "still" then table.sort(rows, still) elseif way == "soonest" then table.sort(rows, soonest) end
    return rows
end
-- (The short ones are what you want to see come: the longest make room for them.)
function O.Skip(n, shown, way) return way == "still" and math.max(0, n - shown) or 0 end
