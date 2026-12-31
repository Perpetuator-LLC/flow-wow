-------------------------------------------------------------------------------
-- Flow - Nav/PlanFind.lua
-- Flow Plan's search box (26.52.52): a dungeon or a zone by a part of its name, or a quest by anything in it, to tick.
--
-- "Allow the user to state their intent clearly and easily." The lists show what Flow can see: dungeons at your level,
-- zones with something of yours. What you type finds the rest: every dungeon, every zone with quests you haven't done,
-- every quest of the quest data. One that can't be done now is shown with why, and can't be ticked.
--
-- F.Match and F.Pick are pure. The quests are found by the search Flow Quest Log has too (Quests/QuestFind.lua, 26.53.117):
-- by anything in them, not only their names, and each says where it matched.
-------------------------------------------------------------------------------

local _, ns = ...
local FP = ns.flowPlan
local F = {}
ns.planFind = F

F.LETTERS = 2        -- typed before it looks
F.MOST = { runs = 8, zones = 6, quests = 12 }

F.Plain, F.Match = ns.questFind.Plain, ns.questFind.Match   -- (capitals and apostrophes don't matter)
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

-- (The window closed: a few thousand quests aren't kept for nothing.)
function F.Forget() ns.questFind.Leave("plan"); F.kept = nil end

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
-- Your quests that fit, and after them the quest data's: rows, how many more, "reading". A row that didn't match by its
-- name says where it did (where: "objective: Waylaid Crates delivered").
function F.Quests(typed)
    local QF = ns.questFind
    local found = QF.Search(typed, F.MOST.quests, F.MOST.quests)
    local out, more = {}, (found.moreMine or 0) + (found.more or 0)
    for _, list in ipairs({ found.mine or {}, found.others or {} }) do
        for _, hit in ipairs(list) do
            if #out < F.MOST.quests then
                local row = F.QuestRow(hit.id, hit.name)
                row.where = QF.Where(hit, found.typed)
                out[#out + 1] = row
            else more = more + 1 end
        end
    end
    return out, more, found.wait and "reading" or nil
end

-- Everything that fits what was typed: { short = true (type more), runs, zones, quests, more = { ... }, wait = true }.
function F.Find(typed, again)
    local text = F.Plain(typed):gsub("^%s+", ""):gsub("%s+$", "")
    if #text < F.LETTERS then return { short = true } end
    ns.questFind.Use("plan", again)
    local out = { more = {} }
    local runs, why = F.Runs()
    local zones, zw = F.Zones()
    out.runs, out.more.runs = F.Pick(runs, text, F.MOST.runs)
    out.zones, out.more.zones = F.Pick(zones, text, F.MOST.zones)
    out.quests, out.more.quests, out.wait = F.Quests(typed)
    out.wait = out.wait or why == "reading" or zw or nil
    out.none = why == "none" or nil
    return out
end
