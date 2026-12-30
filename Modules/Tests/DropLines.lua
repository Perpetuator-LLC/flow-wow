-- Self-tests for Questie's own lines on mobs for quests that start from a rare drop (Modules/Quests/DropLines.lua, 26.53.65).
-- "Crystal in the Mountains has been showing for like 10 levels and it is pretty annoying."
-- Same harness as Modules/Tests.lua. Questie, its table, the quests and the mobs are made up; Flow's own functions stand in.

local _, ns = ...
local with = ns.tests.With
local L, Q = ns.dropLines, ns.quests

local RARE, NEAR, MIXED, HELD = 999821, 999822, 999823, 999824            -- quests
local PENDANT, DEED, NECKLACE, CLAW = 999831, 999832, 999833, 999834      -- what starts them
local ITEM = { [RARE] = PENDANT, [NEAR] = DEED, [MIXED] = NECKLACE, [HELD] = CLAW }

-- A Questie with the two functions Flow listens to, noting what the real one notes.
local function questie()
    local T, QQ = { lookupByKey = {}, lookupKeysByQuestId = {} }, {}
    function T:RegisterQuestStartTooltip(id, name, starter, key, kind)
        self.lookupByKey[key] = self.lookupByKey[key] or {}
        self.lookupKeysByQuestId[id] = self.lookupKeysByQuestId[id] or {}
        self.lookupByKey[key][id .. " " .. name .. " " .. starter] = { questId = id, name = name, starterId = starter, type = kind }
        table.insert(self.lookupKeysByQuestId[id], key)
        return name
    end
    function T:RemoveQuest(id)
        for _, key in ipairs(self.lookupKeysByQuestId[id] or {}) do
            for k, e in pairs(self.lookupByKey[key] or {}) do if e.questId == id then self.lookupByKey[key][k] = nil end end
        end
        self.lookupKeysByQuestId[id] = nil
    end
    function QQ.ToggleAvailableQuests() end
    -- (All it draws for what you can take now.)
    function T.Draw()
        for i = 1, 30 do T:RegisterQuestStartTooltip(RARE, "Mob " .. i, 1000 + i, "m_" .. (1000 + i), "itemFromMonster") end
        T:RegisterQuestStartTooltip(RARE, "A Vendor", 1900, "m_1900", "itemFromMonster")
        T:RegisterQuestStartTooltip(RARE, "A Crate", 77, "o_77", "itemFromObject")
        T:RegisterQuestStartTooltip(NEAR, "Mob 1", 1001, "m_1001", "itemFromMonster")
        T:RegisterQuestStartTooltip(NEAR, "Mob 40", 2001, "m_2001", "itemFromMonster")
        T:RegisterQuestStartTooltip(MIXED, "Mob 50", 3001, "m_3001", "itemFromMonster")
        T:RegisterQuestStartTooltip(MIXED, "Mob 51", 3002, "m_3002", "itemFromMonster")
        T:RegisterQuestStartTooltip(999899, "Mob 1", 1001, "m_1001", "NPC")   -- (gives a quest by itself)
    end
    return T, QQ
end
local function has(T, key, id)
    for _, e in pairs(T.lookupByKey[key] or {}) do if e.questId == id then return true end end
    return false
end
local function hook(tbl, name, fn)
    local old = tbl[name]
    tbl[name] = function(...) local r = old(...); fn(...); return r end
end

-- fn(T, QQ, o, work): o.off = Questie's "!" for drops is off; o.log = quests in your log; work() does what waits.
local function stand(fn)
    local T, QQ = questie()
    local o = { off = true, log = {}, soon = 0, told = 0 }
    local function get(_, what, id)
        if what == "GetQuest" and ITEM[id] then return { name = "Quest " .. id, Starts = { Item = { ITEM[id] } } }
        elseif what == "GetItem" then
            local l = {}
            if id == PENDANT or id == CLAW then for i = 1, 30 do l[i] = 1000 + i end
            elseif id == DEED then l = { 1001, 2001 } elseif id == NECKLACE then l = { 3001, 3002 } end
            return { name = "Item " .. id, npcDrops = l }
        elseif what == "GetNPC" then return { name = "Mob " .. id, spawns = { [36 + id % 3] = { { 50, 50 } } } } end
    end
    local function work()
        local job = L.Go(function() end)
        if job then job.Rush() end
        return job
    end
    with(Q, "QuestieGet", get, function()
    with(Q, "DropRate", function(_, item, npc) if item == NECKLACE then return npc == 3001 and 14 or 0.4 end end, function()
    with(Q, "TooManySources", function() return false end, function()
    with(Q, "InLog", function(_, id) return o.log[id] == true end, function()
    with(ns, "InFight", function() return o.fight == true end, function()
    with(ns.db, "dropLog", {}, function()
    with(L, "Tips", function() return T end, function()
    with(L, "Tell", function() o.told = o.told + 1 end, function()
    with(L, "Hides", function() return o.off end, function()
    with(L, "Soon", function() o.soon = o.soon + 1 end, function()
    with(L, "rare", {}, function() with(L, "hid", {}, function() with(L, "todo", {}, function() with(L, "loot", {}, function()
    with(L, "spent", { quests = 0, ms = 0, frames = 0, longest = 0 }, function()
    with(L, "listens", true, function()
        fn(T, QQ, o, work)
    end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end)
end

ns:Register("test", "drop lines: Questie's line for a rare drop leaves the mobs, everything else stays", function(t)
    stand(function(T, QQ, o, work)
        t:ok(L.Listen(T, QQ, hook), "it listens")
        t:eq(T:RegisterQuestStartTooltip(NEAR, "Mob 40", 2001, "m_2001", "itemFromMonster"), "Mob 40", "Questie gets its own answer back")
        T.Draw()
        t:ok(has(T, "m_1001", RARE) and o.soon > 0, "nothing at once: it's judged a little later")
        work()
        local left = 0
        for i = 1, 30 do if has(T, "m_" .. (1000 + i), RARE) then left = left + 1 end end
        t:eq(left, 0, "gone from all 30 kinds of mob")
        t:eq(T.lookupByKey["m_1002"], nil, "a mob with nothing left has no entry, as Questie leaves it")
        t:ok(has(T, "m_1001", NEAR) and has(T, "m_2001", NEAR), "one worth killing for keeps its line, on a mob that lost the other too")
        t:ok(has(T, "m_3001", MIXED) and not has(T, "m_3002", MIXED), "14% keeps it, 0.4% of the same item doesn't")
        t:ok(has(T, "m_1001", 999899), "a giver keeps his quest")
        t:ok(has(T, "m_1900", RARE), "a vendor who sells the item keeps it")
        t:ok(has(T, "o_77", RARE), "and an object that holds it")
        T:RegisterQuestStartTooltip(RARE, "The Pendant", PENDANT, "i_" .. PENDANT, "itemFromMonster")
        work()
        t:ok(has(T, "i_" .. PENDANT, RARE), "the item's own tooltip says what it starts")
        t:ok(o.told > 0, "Questie's kept text for hidden units is dropped")
        t:eq(#T.lookupKeysByQuestId[RARE], 33, "Questie's own list of what it noted is as it was")
    end)
end)

ns:Register("test", "drop lines: a redraw takes them out again at once; an accepted quest is let go", function(t)
    stand(function(T, QQ, o, work)
        L.Listen(T, QQ, hook)
        T.Draw(); work()
        o.soon = 0
        T:RemoveQuest(RARE)
        t:eq(L.hid[RARE], nil, "Questie took the quest out: nothing kept to put back")
        T.Draw()
        t:ok(not has(T, "m_1001", RARE) and has(T, "m_1001", NEAR), "noted again: out at once, no wait")
        t:eq(o.soon, 0, "and nothing to judge again")
        -- Accepted: its objectives are noted, and it's never put back.
        T:RemoveQuest(RARE)
        o.log[RARE] = true
        T.lookupByKey["m_1001"][RARE .. " 1"] = { questId = RARE, objective = { Index = 1 } }
        T.lookupKeysByQuestId[RARE] = { "m_1001" }
        L.Follow(); work()
        t:ok(has(T, "m_1001", RARE), "a quest in your log keeps its objective's line")
        o.off = false
        L.Follow()
        local n = 0
        for _, e in pairs(T.lookupByKey["m_1001"]) do if e.questId == RARE then n = n + 1 end end
        t:eq(n, 1, "and with the setting on it gets no second one")
    end)
end)

ns:Register("test", "drop lines: a quest in your log keeps all of its lines", function(t)
    stand(function(T, QQ, o, work)
        L.Listen(T, QQ, hook)
        o.log[HELD] = true   -- (a failed one: Questie offers it again while it's in the log)
        T:RegisterQuestStartTooltip(HELD, "Mob 1", 1001, "m_1001", "itemFromMonster")
        work()
        t:ok(has(T, "m_1001", HELD), "in your log: it stays")
        o.log[HELD] = nil
        T:RegisterQuestStartTooltip(HELD, "Mob 1", 1001, "m_1001", "itemFromMonster")
        t:ok(not has(T, "m_1001", HELD), "out of it: gone")
    end)
end)

ns:Register("test", "drop lines: with Questie's ! for drops on, all is as it came", function(t)
    stand(function(T, QQ, o, work)
        L.Listen(T, QQ, hook)
        o.off = false
        T.Draw()
        t:eq(work(), nil, "on: nothing to do")
        local before = T.lookupByKey["m_1001"][RARE .. " Mob 1 1001"]
        t:ok(before ~= nil and next(L.hid) == nil, "on: nothing taken out")
        o.off = true
        QQ.ToggleAvailableQuests()   -- (what Questie's option page and Flow's setup row both call)
        work()
        t:ok(not has(T, "m_1001", RARE) and not has(T, "m_1030", RARE), "switched off: out")
        o.off = false
        QQ.ToggleAvailableQuests()
        local back = 0
        for i = 1, 30 do if has(T, "m_" .. (1000 + i), RARE) then back = back + 1 end end
        t:eq(back, 30, "switched on: all back")
        t:ok(has(T, "m_3002", MIXED), "the other quest's too")
        t:eq(T.lookupByKey["m_1001"][RARE .. " Mob 1 1001"], before, "the very same note")
        t:eq(next(L.hid), nil, "and nothing kept")
    end)
end)

ns:Register("test", "drop lines: not in a fight, and your own looting can bring one back", function(t)
    stand(function(T, QQ, o, work)
        L.Listen(T, QQ, hook)
        o.fight = true
        T.Draw()
        t:eq(work(), nil, "in a fight: later")
        t:ok(next(L.todo) ~= nil, "and not forgotten")
        o.fight = false
        work()
        t:ok(not has(T, "m_1001", RARE), "after it: done")
        L.loot[RARE] = true
        with(ns.dropChance, "Of", function(_, m) return m.id == 1001 end, function() L.Again(); work() end)
        t:ok(has(T, "m_1001", RARE) and not has(T, "m_1002", RARE), "the mob that turned out worth it has its line again, the others not")
    end)
end)

ns:Register("test", "drop lines: no Questie, or another one: nothing happens", function(t)
    stand(function(T, QQ, _, work)
        t:ok(not L.Listen(nil, nil, hook), "no Questie: not listening")
        t:ok(not L.Listen({ lookupByKey = {}, lookupKeysByQuestId = {} }, QQ, hook), "one without those functions: not either")
        T.Draw()
        L.todo[RARE] = true
        with(L, "Tips", function() return nil end, function()
            t:runs("following", L.Follow)
            t:eq(work(), nil, "nothing to work on")
            t:runs("a note", L.Noted, RARE, 1001, "m_1001", "itemFromMonster")
            t:runs("all back", L.AllBack)
            t:eq(L.Word(RARE), "no Questie tooltips", "the diagnostics say so")
            t:eq(#L.Lines(), 0, "and no more than that")
        end)
        t:runs("a note without its kind", L.Noted, RARE, 1001, "m_1001")
        t:runs("a note of nothing", L.Noted)
        t:ok(has(T, "m_1001", RARE), "all of it left alone")
    end)
end)

ns:Register("test", "drop lines: the diagnostics say whether each rare one's line is hidden", function(t)
    stand(function(T, QQ, o, work)
        L.Listen(T, QQ, hook)
        t:eq(L.Word(RARE), "Questie has no line for it", "before Questie noted it")
        T.Draw()
        t:ok(L.Word(RARE):find("SHOWS on 31, hidden on 0 (not judged yet)", 1, true), "not judged yet (" .. L.Word(RARE) .. ")")
        work()
        t:eq(L.Word(RARE), "Questie's line: hidden on all 30", "hidden")
        t:eq(L.Word(MIXED), "Questie's line: hidden on all 1", "of the mixed one, the rare mob's")
        local text = L.Lines()[1]
        t:ok(text:find("2 quest(s) hidden, 31 line(s)", 1, true) and text:find("Quest " .. RARE .. " [" .. RARE .. "] on 30", 1, true), "how many (" .. text .. ")")
        o.off = false
        L.Follow()
        t:ok(L.Word(RARE):find("SHOWS on 30, hidden on 0 (its ! for drops is on)", 1, true), "switched on (" .. L.Word(RARE) .. ")")
    end)
end)
