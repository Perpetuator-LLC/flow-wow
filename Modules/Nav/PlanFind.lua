-------------------------------------------------------------------------------
-- Flow - Nav/PlanFind.lua
-- Flow Plan's search box (26.52.52): a dungeon, a zone or a quest by a part of its name, to tick.
--
-- "Allow the user to state their intent clearly and easily." The lists show what Flow can see: dungeons at your level,
-- zones with something of yours. What you type finds the rest: every dungeon, every zone with quests you haven't done,
-- every quest of the quest data. One that can't be done now is shown with why, and can't be ticked.
--
-- F.Match and F.Pick are pure. The quests' names are read once, a piece a frame, when you first type.
-------------------------------------------------------------------------------

local _, ns = ...
local FP = ns.flowPlan
local F = {}
ns.planFind = F

F.LETTERS = 2        -- typed before it looks
F.MOST = { runs = 8, zones = 6, quests = 12 }
F.CHUNK = 40         -- names read between two looks at the clock
F.SLICE_MS = 3

-- Pure: how well a name fits what was typed: 1 it begins with it, 2 one of its words does, 3 it's somewhere in it, or nil.
-- Capitals and apostrophes don't matter.
function F.Plain(s) return (tostring(s or ""):lower():gsub("['`\226\128\153]", "")) end
function F.Match(plain, text)
    local at = plain:find(text, 1, true)
    if not at then return nil end
    if at == 1 then return 1 end
    if plain:find(" " .. text, 1, true) then return 2 end
    return 3
end
-- Pure: the best fits of a list, best first, then A to Z. rows: { { name, plain (F.Plain of it, or nil) } }.
-- -> { row }, and how many more fit
function F.Pick(rows, text, most)
    local fits = {}
    for _, r in ipairs(rows or {}) do
        local how = F.Match(r.plain or F.Plain(r.name), text)
        if how then fits[#fits + 1] = { r = r, how = how } end
    end
    table.sort(fits, function(a, b)
        if a.how ~= b.how then return a.how < b.how end
        if a.r.name ~= b.r.name then return a.r.name < b.r.name end
        return tostring(a.r.id or a.r.key or a.r.zone) < tostring(b.r.id or b.r.key or b.r.zone)
    end)
    local out = {}
    for i = 1, math.min(#fits, most) do out[i] = fits[i].r end
    return out, #fits - #out
end

-------------------------------------------------------------------------------
-- What there is to find
-------------------------------------------------------------------------------
-- Every dungeon and wing Flow has read the quests of, and the names of those it hasn't for your level.
function F.Runs()
    local D = ns.dungeons
    if not (D and D.Available and D:Available()) then return {}, "none" end
    if not D:Runs() then return {}, "reading" end
    local out, seen, have = {}, {}, {}
    for _, list in ipairs({ D:AtLevel(), D:LowRuns() or {}, D.finished or {}, D.lowFinished or {}, D.lowEmpty or {} }) do
        for _, run in ipairs(list) do
            if not seen[run.key] then
                seen[run.key], have[tostring(run.dungeon)] = true, true
                out[#out + 1] = FP.RunRow(run)
            end
        end
    end
    for _, name in ipairs(D:AllNames()) do
        local _, key = D.AreasOf(name)
        if not have[tostring(key or name)] then out[#out + 1] = { name = name, no = "not at your level" } end
    end
    return out
end
-- The zones: yours as the list has them, then every other with quests you haven't done.
function F.Zones()
    local N, W = ns.nav, ns.whereNext
    local out, seen = {}, {}
    for _, z in ipairs(FP.Zones()) do seen[z.zone] = true; out[#out + 1] = z end
    if W and #(W.every or {}) == 0 then pcall(W.Scan, true, true) end
    for _, r in ipairs(N.NotCities(W and W.every or {}, N.IsCity)) do
        if r.zone and not seen[r.zone] then
            seen[r.zone] = true
            out[#out + 1] = { zone = r.zone, name = tostring(r.name), on = FP.Want().zones[r.zone] ~= nil, take = FP.ToTake(r.zone),
                words = r.min and r.max and string.format("levels %d to %d", r.min, r.max) or FP.ZoneWords(0, FP.ToTake(r.zone)) }
        end
    end
    return out, W and W.scanning and "reading" or nil
end

-- The quests' names: F.names = { { id, name, plain } }, or nil while they're read (F.Read begins it).
F.names, F.reading = nil, false
function F.Read(after)
    if F.names or F.reading then return end
    local src = ns.quests and ns.quests.Source and ns.quests:Source()
    if not (src and src.allIds) then return end
    F.reading = true
    local step = ns.nav.Sliced(function(pause)
        local out = {}
        for i, id in ipairs(src.allIds()) do
            local name = src.name and src.name(id)
            if not src.name then local q = src.get(id); name = q and q.name end
            if type(name) == "string" and name ~= "" then out[#out + 1] = { id = id, name = name, plain = F.Plain(name) } end
            if i % F.CHUNK == 0 then pause() end
        end
        return out
    end, F.SLICE_MS)
    local timed = ns.perf and ns.perf.Wrap and ns.perf.Wrap("Flow Plan: the quests' names", function() return step() end) or step
    local function go()
        local ok, fin, names = pcall(timed)
        if not ok then
            F.reading, F.names = false, {}
            ns:Log("plan", "the quests' names: " .. tostring(fin))
        elseif fin then F.reading, F.names = false, names
        else ns.perf.Later(0, go) return end
        if after then after() end
    end
    ns.perf.Later(0, go)
end
-- (The window closed: a few thousand names aren't kept for nothing.)
function F.Forget() if not F.reading then F.names = nil end; F.kept = nil end

-- A quest found, as a row: { id, name, on, words, no (why it can't be ticked) }.
function F.QuestRow(id, name)
    local Q = ns.quests
    local row = { id = id, name = name, on = FP.Want().quests[id] ~= nil }
    if Q:InLog(id) then row.words = "in your log" return row end
    if Q:IsCompleted(id) then row.no = "done already" return row end
    local raw = Q.QuestieGet and Q:QuestieGet("GetQuest", id)
    if type(raw) ~= "table" then row.no = "nothing known about it" return row end
    local ok, code, arg = pcall(Q.WhyNot, Q, raw)
    if ok and code then
        row.no = Q.WhyText(code, arg, UnitLevel("player"), ns.questReview.QuestName) or "not offered to you now"
        return row
    end
    local lv = tonumber(raw.level or raw.questLevel)
    row.words = lv and lv > 0 and ("level " .. lv .. ", to pick up") or "to pick up"
    return row
end
-- Your log's quests, and the quest data's that fit: rows, how many more, "reading".
function F.Quests(text)
    local mine, seen = {}, {}
    for _, q in ipairs(ns.quests.LogEntries and ns.quests.LogEntries() or {}) do
        local name = q.title or q.name or ns.questReview.QuestName(q.id)
        if q.id and name then seen[q.id] = true; mine[#mine + 1] = { id = q.id, name = name } end
    end
    local found, more = F.Pick(mine, text, F.MOST.quests)
    local rest = {}
    for _, r in ipairs(F.names or {}) do if not seen[r.id] then rest[#rest + 1] = r end end
    local others, m = F.Pick(rest, text, F.MOST.quests - #found)
    for _, r in ipairs(others) do found[#found + 1] = r end
    local out = {}
    for i, r in ipairs(found) do out[i] = F.QuestRow(r.id, r.name) end
    return out, more + m, F.reading and "reading" or nil
end

-- Everything that fits what was typed: { short = true (type more), runs, zones, quests, more = { ... }, wait = true }.
function F.Find(typed, again)
    local text = F.Plain(typed):gsub("^%s+", ""):gsub("%s+$", "")
    if #text < F.LETTERS then return { short = true } end
    F.Read(again)
    local out = { more = {} }
    local runs, why = F.Runs()
    local zones, zw = F.Zones()
    out.runs, out.more.runs = F.Pick(runs, text, F.MOST.runs)
    out.zones, out.more.zones = F.Pick(zones, text, F.MOST.zones)
    out.quests, out.more.quests, out.wait = F.Quests(text)
    out.wait = out.wait or why == "reading" or zw or nil
    out.none = why == "none" or nil
    return out
end
