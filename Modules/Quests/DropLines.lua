-------------------------------------------------------------------------------
-- Flow - Quests/DropLines.lua
-- Questie's own line on a mob for a quest that starts from a rare drop (26.53.65).
--
-- "Crystal in the Mountains has been showing for like 10 levels and it is pretty annoying": the Pendant of Myzrael
-- drops from 287 kinds of mob, hardly ever. Flow's "!" went in 26.52.77 and Flow's line in 26.53.2; the one that
-- stayed is Questie's. Its option "Available Quests from Items" only hides the icons on the map: it still notes the
-- quest for the tooltip of every mob that can drop the item.
--
-- With that option off (Setup.lua, "questieDropIcons"), the notes for mobs not worth killing for it by the one rule
-- (DropChance.lua) are taken out of Questie's tooltip table, in memory, and kept here: with the option on, or once
-- your own looting says a mob is worth it, they go back as they were. Nothing else is touched: not Questie's list of
-- what it noted for which quest, not its saved data (its "hidden" list is the player's own), not the item's own
-- tooltip ("i_"), a giver, a vendor, an object or a quest in your log.
--
-- No polling: Questie notes them again as it redraws (a level, a quest handed in, a setting), always through one
-- function, and Flow listens there. A quest judged before is taken out at once, a new one is judged a little later, over frames.
-------------------------------------------------------------------------------

local _, ns = ...
local L = {}
ns.dropLines = L

L.MS = 2          -- ms of a frame the judging may take
L.WAIT = 2        -- seconds after a new one: Questie notes hundreds in one go
L.PERF = "Questie's lines for rare drops"
L.TYPE = "itemFromMonster"   -- Questie's word for "drops (or sells) the item that starts it"

L.rare = {}       -- { [quest id] = { [npc id] = true: not worth killing for it } or false: none of them }
L.hid = {}        -- { [quest id] = { [Questie's tooltip key] = { [its key there] = its note } } }: taken out, to put back
L.todo = {}       -- { [quest id] = true }: to be judged
L.loot = {}       -- { [quest id] = true }: your own looting can change what's said of it
L.spent = { quests = 0, ms = 0, frames = 0, longest = 0 }

local function module(name)
    if not (QuestieLoader and QuestieLoader.ImportModule) then return nil end
    local ok, m = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
    return ok and type(m) == "table" and m or nil
end
-- Questie's tooltip table, or nil (no Questie, or one that keeps it another way: then nothing happens).
function L.Tips()
    local T = module("QuestieTooltips")
    return T and type(T.lookupByKey) == "table" and type(T.lookupKeysByQuestId) == "table" and T or nil
end
-- Questie keeps the text for units the game hides, until it's told of a change.
function L.Tell()
    local C = module("SecretUnitTooltipCache")
    if C and type(C.Invalidate) == "function" then pcall(C.Invalidate) end
end
-- Is Questie's "!" for drops off?
function L.Hides()
    local ok, v = pcall(function() return Questie.db.profile.enableAvailableItems end)
    return ok and v == false
end

local function npcOf(key) return type(key) == "string" and tonumber(key:match("^m_(%d+)$")) or nil end

-- One mob's note for one quest, out. T: L.Tips(). -> taken?
function L.Out(T, id, key)
    local at, taken = T.lookupByKey[key], false
    if type(at) ~= "table" then return false end
    for k, e in pairs(at) do
        if type(e) == "table" and e.questId == id and e.type == L.TYPE then
            local mine = L.hid[id] or {}
            L.hid[id] = mine
            mine[key] = mine[key] or {}
            mine[key][k] = e
            at[k] = nil
            taken = true
        end
    end
    if taken and next(at) == nil then T.lookupByKey[key] = nil end   -- (as Questie does)
    return taken
end
-- And back, where it was. only(npc id): which of them; nil: all.
function L.Back(T, id, only)
    local mine = L.hid[id]
    if not mine then return end
    for key, notes in pairs(mine) do
        if not only or only(npcOf(key)) then
            local at = T.lookupByKey[key] or {}
            for k, e in pairs(notes) do if at[k] == nil then at[k] = e end end
            T.lookupByKey[key] = at
            mine[key] = nil
        end
    end
    if next(mine) == nil then L.hid[id] = nil end
end
function L.AllBack()
    local T = next(L.hid) and L.Tips()
    if not T then return end
    for id in pairs(L.hid) do L.Back(T, id) end
    L.Tell()
end

-- A quest's notes as its verdict has it.
function L.Sweep(T, id)
    local rare = L.rare[id] or {}
    L.Back(T, id, function(npc) return not rare[npc] end)
    for _, key in ipairs(T.lookupKeysByQuestId[id] or {}) do
        local npc = npcOf(key)
        if npc and rare[npc] then L.Out(T, id, key) end
    end
end

-- Which mobs aren't worth killing for a quest's item, by the one rule. -> { [npc id] = true } or false, can looting change it?
-- (Two kinds of one name: the better one speaks for both, as for the "!".)
function L.Judge(id, breathe)
    local Q, DC, DL = ns.quests, ns.dropChance, ns.dropLog
    local quest = Q:QuestieGet("GetQuest", id)
    local items = quest and quest.Starts and quest.Starts.Item
    local rare, worth, loot = {}, {}, false
    for i, item in ipairs(type(items) == "table" and items or {}) do
        local info = Q:DropInfo({ id = i == 1 and id or (id .. ":" .. item), dropItem = item }, breathe)
        loot = loot or (DL and DL.Counts and DL.Counts(item)) and true or false
        for _, m in ipairs(info and info.list or {}) do
            if DC.Of(info, m) then worth[m.name] = true else rare[m.id] = m.name end
            if breathe then breathe() end
        end
    end
    for npc, name in pairs(rare) do rare[npc] = not worth[name] or nil end
    return next(rare) ~= nil and rare, loot
end

-- Judge what waits, over frames; not in a fight (what's left goes on after it). later: the tests' own. -> the job, or nil
local waiting, job = false, nil
function L.Go(later)
    if job and not job.over then return job end
    if not (L.Tips() and L.Hides() and next(L.todo)) or ns.InFight() then return nil end
    job = ns.perf.Spread(L.PERF, function(breathe)
        while next(L.todo) and L.Hides() and not ns.InFight() do
            local id = next(L.todo)
            L.todo[id] = nil
            local rare, loot = L.Judge(id, breathe)
            L.rare[id], L.loot[id] = rare, loot or nil
            local T = L.Tips()
            if T and L.Hides() and not ns.quests:InLog(id) then L.Sweep(T, id); L.Tell() end
            L.spent.quests = L.spent.quests + 1
            breathe()
        end
    end, function(ok, err)
        local s = L.spent
        s.ms, s.frames, s.longest = s.ms + job.spent, s.frames + job.slices, math.max(s.longest, job.longest)
        if not ok then
            if not ns.problems.Caught(err) then ns:Log("marks", L.PERF .. ": " .. tostring(err)) end
            if next(L.todo) then L.Soon() end   -- (the one it failed on is off the list)
        end
    end, later)
    job.ms = L.MS
    return job
end
function L.Soon()
    if waiting then return end
    waiting = true
    ns.perf.After(L.WAIT, function() waiting = false; L.Go() end, "rest")
end
ns:On("PLAYER_REGEN_ENABLED", function() if next(L.todo) then L.Soon() end end)

-- Questie noted a quest for a tooltip.
function L.Noted(id, starter, key, kind)
    if kind ~= L.TYPE or not id or not npcOf(key) then return end
    if not L.Hides() then L.AllBack() return end
    if L.rare[id] == nil or ns.quests:InLog(id) then
        -- (In your log, or just out of it and Flow doesn't know yet: looked at again in a moment.)
        L.todo[id] = true
        L.Soon()
    elseif L.rare[id] and L.rare[id][tonumber(starter)] then
        local T = L.Tips()
        if T then L.Out(T, id, key) end
    end
end
-- Questie took all of a quest's notes out (accepted, done, out of your levels): nothing of it goes back.
function L.Gone(id) if id then L.hid[id] = nil end end

-- The option was switched, or Flow has just started: everything Questie has noted.
function L.Follow()
    local T = L.Tips()
    if not T then return end
    if not L.Hides() then L.AllBack() return end
    for id, keys in pairs(T.lookupKeysByQuestId) do
        for _, key in ipairs(type(keys) == "table" and keys or {}) do
            local found = false
            for _, e in pairs(npcOf(key) and T.lookupByKey[key] or {}) do
                if type(e) == "table" and e.questId == id and e.type == L.TYPE then found = true break end
            end
            if found then L.todo[id] = true break end
        end
    end
    if next(L.todo) then L.Soon() end
end
-- Your looting may have settled what the quest data couldn't (QuestMarks.lua, as it reads the marks again).
function L.Again()
    if not next(L.loot) or not L.Hides() then return end
    for id in pairs(L.loot) do L.todo[id] = true end
    L.Soon()
end

-- Listen. T, QQ: Questie's modules; hook: hooksecurefunc (the tests pass their own). -> listening?
function L.Listen(T, QQ, hook)
    if not (T and hook and type(T.RegisterQuestStartTooltip) == "function" and type(T.RemoveQuest) == "function") then return false end
    hook(T, "RegisterQuestStartTooltip", function(_, id, _, starter, key, kind) L.Noted(id, starter, key, kind) end)
    hook(T, "RemoveQuest", function(_, id) L.Gone(id) end)
    -- (Questie's own option page and Flow's setup row both end there.)
    if QQ and type(QQ.ToggleAvailableQuests) == "function" then hook(QQ, "ToggleAvailableQuests", function() L.Follow() end) end
    return true
end
ns:On("PLAYER_LOGIN", function()
    L.listens = L.Listen(L.Tips(), module("QuestieQuest"), hooksecurefunc)
    if L.listens then ns.startUp.Queue(L.PERF, "rest", L.Follow, 5) end
end)

-- For the diagnostics: is Questie's line for this quest hidden? Read from its table, not from what Flow thinks it did.
function L.Word(id)
    local T = L.Tips()
    if not T then return "no Questie tooltips" end
    local rare, on, off = L.rare[id], 0, 0
    for _ in pairs(L.hid[id] or {}) do off = off + 1 end
    local seen = {}
    for _, key in ipairs(T.lookupKeysByQuestId[id] or {}) do
        local npc = npcOf(key)
        if npc and not seen[key] and (not rare or rare[npc]) then
            seen[key] = true
            for _, e in pairs(T.lookupByKey[key] or {}) do
                if type(e) == "table" and e.questId == id and e.type == L.TYPE then on = on + 1 break end
            end
        end
    end
    if on == 0 and off == 0 then return "Questie has no line for it" end
    if on == 0 then return string.format("Questie's line: hidden on all %d", off) end
    local why = not L.Hides() and "its ! for drops is on" or not L.listens and "Flow can't listen to this Questie"
        or ns.quests:InLog(id) and "in your log" or L.rare[id] == nil and "not judged yet" or "it should be hidden"
    return string.format("Questie's line: SHOWS on %d, hidden on %d (%s)", on, off, why)
end
function L.Lines()
    if not L.Tips() then return {} end
    local quests, mobs, names = 0, 0, {}
    for id, keys in pairs(L.hid) do
        local n = 0
        for _ in pairs(keys) do n = n + 1 end
        quests, mobs = quests + 1, mobs + n
        local q = ns.quests:QuestieGet("GetQuest", id)
        names[#names + 1] = string.format("%s [%s] on %d", tostring(q and q.name), tostring(id), n)
    end
    table.sort(names)
    local left = 0
    for _ in pairs(L.todo) do left = left + 1 end
    local s = L.spent
    return { string.format("  Questie's lines for rare drops: %s, %s; %d quest(s) hidden, %d line(s)%s; judged %d in %.1f ms over %d frame(s), longest %.1f; %d to judge",
        L.Hides() and "hidden (its ! for drops is off)" or "left alone (its ! for drops isn't off)", L.listens and "listening" or "NOT listening", quests, mobs,
        #names > 0 and (": " .. table.concat(names, ", ", 1, math.min(#names, 15)) .. (#names > 15 and ", ..." or "")) or "", s.quests, s.ms, s.frames, s.longest, left) }
end
