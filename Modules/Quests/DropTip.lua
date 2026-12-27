-------------------------------------------------------------------------------
-- Flow - Quests/DropTip.lua
-- A mob's tooltip says what it drops for your quests, and how often (0.35.754).
--
-- "I'm also doing the Hardened Shells. And I've killed quite a few of these turtles, and it's still 0 of
-- 9. So if I hold Ctrl while hovering over one of them and targeting them, I'd expect it to show me the
-- drop rate based off a level and mob name."
--
-- Pointing at a mob that drops an item a quest in your log still needs, its tooltip gets a line:
--     Flow: Hardened Tortoise Shell (Hardened Shells, 0 -> 9): 18% from it
-- (the quest data's chance for this very mob). Holding Ctrl (Flow's key for more) adds what your own
-- looting has shown ("Your looting: 5 of them, none dropped it yet") and which other mobs drop the
-- item, each with its chance, your time a kill and so how long one takes from it (26.52.92, KillCost.lua).
-- Pressing or letting go of Ctrl over it redraws it (Modules/UnitTip.lua, the one hook).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local DT = {}
ns.dropTip = DT

DT.OTHERS = 4   -- other droppers named under Ctrl

-- Pure: the mob's number from its GUID ("Creature-0-4372-1-30-4143-0000123456" -> 4143), or nil.
function DT.NpcId(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
    return nil
end
-- Pure: the steps this mob drops something for. goals: the route's goals (Goals.lua: item, npcs = names,
-- text, title); name: the mob's. -> { goal }
function DT.StepsFor(goals, name)
    local out = {}
    if type(name) ~= "string" then return out end
    for _, g in ipairs(goals or {}) do
        if g.item and type(g.npcs) == "table" then
            for _, n in ipairs(g.npcs) do
                if n == name then out[#out + 1] = g; break end
            end
        end
    end
    return out
end
-- Pure: a chance in words ("18%", "2.5%", "not known").
function DT.Pct(rate)
    if type(rate) ~= "number" then return "chance not known" end
    return rate >= 10 and string.format("%d%%", math.floor(rate + 0.5)) or string.format("%.1f%%", rate)
end
-- Pure: a step's words without its quest's name in front ("Hardened Shells: 0 -> 9 Hardened Tortoise Shell" -> "0 -> 9").
function DT.Progress(g)
    local text = tostring(g.text or "")
    return text:match("(%d+ %-> %d+)") or text:match("(%d+/%d+)")
end
-- Pure (0.35.758): one line for each mob that drops it:
-- "  Highland Strider (30-31): 40%, your 8 of 20, 14 s a kill, about 35 s each (fastest for you, best chance)".
-- list: K.Rank's (KillCost.lua): the quickest first where the times are known, then the best chance, then the lowest level.
-- The chance is the quest data's, moved toward your own looting as that grows. (26.52.92) "Fastest for you" stands
-- beside the other two marks, and only when the numbers tell; a mark every line would have isn't written.
function DT.ListLines(list)
    local K = ns.killCost
    if #list == 0 then return {} end
    local lowest, best, levels, chances = nil, nil, {}, {}
    local nLevels, nChances = 0, 0
    for _, m in ipairs(list) do
        if m.min and (not lowest or m.min < lowest) then lowest = m.min end
        if m.chance and (not best or m.chance > best) then best = m.chance end
        if m.min and not levels[m.min] then levels[m.min] = true; nLevels = nLevels + 1 end
        local c = m.chance or 0
        if not chances[c] then chances[c] = true; nChances = nChances + 1 end
    end
    local verdict = K.Verdict(list)
    local out = { list[1].each and "  Dropped by, quickest first:" or "  Dropped by, best chance first:" }
    for i, m in ipairs(list) do
        if i > DT.OTHERS + 2 then out[#out + 1] = string.format("  and %d more", #list - i + 1); break end
        local lv = m.min and ((m.max and m.max > m.min) and string.format(" (%d-%d)", m.min, m.max) or string.format(" (%d)", m.min)) or ""
        local marks = {}
        if i == 1 and verdict == "win" then marks[#marks + 1] = "fastest for you" end
        if nChances > 1 and m.chance and m.chance == best then marks[#marks + 1] = "best chance" end
        if nLevels > 1 and m.min == lowest then marks[#marks + 1] = "lowest level" end
        local t = m.tally
        out[#out + 1] = string.format("    %s%s: %s%s%s%s", m.name, lv, DT.Pct(m.chance and math.min(100, m.chance * 100)),
            t and string.format(", your %d of %d", t.got, t.looted) or "", K.Words(m), #marks > 0 and (" (" .. table.concat(marks, ", ") .. ")") or "")
    end
    for _, l in ipairs(K.Under(list, verdict)) do out[#out + 1] = "  " .. l end
    return out
end
-- droppers: { { name, min, max, rate } } (Goals.lua); tallyOf(name) -> { looted, got } or nil; killOf(m) -> K.Kill's
-- or nil (no times: in a fight).
function DT.DropperLines(droppers, tallyOf, killOf)
    return DT.ListLines(ns.killCost.Rank(droppers, { tally = tallyOf, kill = killOf }))
end
-- Pure: the rows. steps: DT.StepsFor's; rateOf(itemId, npcId); npcId: this mob's; full: Ctrl held;
-- tally(itemId, droppers) -> { looted, got } or nil (your looting); nameOf(itemId); killOf(m): DT.DropperLines'.
function DT.Rows(steps, rateOf, npcId, full, tally, nameOf, killOf)
    local rows = {}
    for _, g in ipairs(steps or {}) do
        local item = (nameOf and nameOf(g.item)) or g.target or ("item " .. tostring(g.item))
        local prog = DT.Progress(g)
        rows[#rows + 1] = string.format("Flow: %s (%s%s): %s from it", tostring(item), tostring(g.title or "your quest"),
            prog and (", " .. prog) or "", DT.Pct(npcId and rateOf(g.item, npcId) or nil))
        if full then
            local t = tally and tally(g.item, g.npcs)
            if t then
                rows[#rows + 1] = t.got > 0 and string.format("  Your looting: %d of %d dropped it (about 1 in %d)", t.got, t.looted, math.max(1, math.floor(t.looted / t.got + 0.5)))
                    or string.format("  Your looting: %d of them, none dropped it yet", t.looted)
            end
            -- (0.35.758) Every mob that drops it, with its levels and its chance, the best chance first, and
            -- what your looting of each has shown: "the different levels of those mobs probably have
            -- different drop rates. If it doesn't matter, I want to pick the lowest. If it does, the one
            -- that gives me the highest drop rate."
            for _, line in ipairs(DT.DropperLines(g.droppers, tally and function(name) return tally(g.item, { name }) end or nil, killOf)) do
                rows[#rows + 1] = line
            end
            if not g.droppers then
                local others = {}
                for _, n in ipairs(g.npcs or {}) do others[#others + 1] = n end
                if #others > 1 then
                    rows[#rows + 1] = "  Also from: " .. table.concat(others, ", ", 1, math.min(#others, DT.OTHERS)) .. (#others > DT.OTHERS and string.format(" and %d more", #others - DT.OTHERS) or "")
                end
            end
        end
    end
    if #rows > 0 and not full then rows[#rows + 1] = "Hold Ctrl for details" end
    return rows
end

local function questieDB()
    local Q = ns.quests
    local f = Q and Q.QuestieDB
    if type(f) == "function" then local ok, db = pcall(f); return ok and db or nil end
    return f
end
local function rateOf(itemId, npcId) return ns.quests and ns.quests.DropRate and ns.quests.DropRate(questieDB(), itemId, npcId) or nil end
local function tally(itemId, droppers)
    local DL = ns.dropLog
    return DL and DL.Tally and ns.db and ns.db.dropLog and DL.Tally(ns.db.dropLog, itemId, droppers, not DL.Counts(itemId)) or nil
end
DT.Tally = tally   -- (KillCost.lua)
local function nameOf(id) return A.ItemInfo and (A.ItemInfo(id)) or nil end

-- (26.52.92) What a profession's plan has you loot from this mob (SkillPlan.lua's farm steps): with Ctrl, the same list of
-- who drops it, once there's anything to say of any. goals: lists of steps; listOf(goal) -> K.Rank's or nil. -> rows
function DT.FarmRows(goals, name, listOf)
    local rows, seen = {}, {}
    for _, of in ipairs(goals) do
        for _, g in ipairs(of) do
            local mine = false
            for _, n in ipairs(g.farm and not seen[g.key] and g.npcs or {}) do if n == name then mine = true end end
            local list = mine and listOf(g) or nil
            if list and list[1] and list[1].chance then
                seen[g.key] = true
                rows[#rows + 1] = string.format("Flow: %s (%s%s)", tostring(g.loot), tostring(g.prof or "your plan"),
                    g.need and string.format(", %d/%d", g.have or 0, g.need) or "")
                for _, l in ipairs(DT.ListLines(list)) do rows[#rows + 1] = l end
            end
        end
    end
    return rows
end

local unitOf = ns.TipUnit
function DT.Add(tt)
    local unit = unitOf(tt)
    if not unit or A.Safe(UnitIsPlayer(unit)) then return false end
    local name = A.Safe(UnitName(unit))
    local npcId = DT.NpcId(A.Safe(UnitGUID(unit)))
    local goals = ns.nav and ns.nav.Goals and ns.nav:Goals() or {}
    local steps = DT.StepsFor(goals, name)
    local full, K = IsControlKeyDown and IsControlKeyDown() or false, ns.killCost
    local now = full and not K.Busy()   -- (the times: never in a fight)
    local rows = DT.Rows(steps, rateOf, npcId, full, tally, nameOf, now and K.Killer() or nil)
    if now then for _, r in ipairs(DT.FarmRows({ goals, ns.nav and ns.nav.alongGoals or {} }, name, K.ListFor)) do rows[#rows + 1] = r end end
    if #rows == 0 then return false end
    for i, r in ipairs(rows) do
        if i == 1 or r:find("^Flow:") then tt:AddLine(r, 1, 0.82, 0.25) else tt:AddLine(r, 0.75, 0.75, 0.75) end
    end
    tt:Show()
    return true
end
ns:Register("unitTipPart", "questDrops", { order = 40, write = function(tt) return DT.Add(tt) end })   -- (UnitTip.lua)
