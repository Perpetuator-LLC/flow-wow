-- Self-tests for lasting bonuses (Modules/Boons.lua) and for the chain you're in the middle of staying on
-- your route (QuestData.lua Q.ContinuesChain, Goals.lua's pickups).
-- "I'd like to get a sleeping bag and a well-fed ... It'd be pretty sweet if Flow could guide me to get these."
-- Same harness as Modules/Tests.lua. Pure parts, and the lines read once: nothing saved is changed.

local _, ns = ...

ns:Register("test", "quests: the next part of a chain you're doing isn't a low-level quest", function(t)
    local Q, J = ns.quests, ns.journal
    local now, day = 1000000, 86400
    local raw = { preQuestSingle = { 79007, 79008 } }
    t:eq(Q.ContinuesChain(raw, { [79007] = true }, {}, now), 79007, "the part before is in your log: it continues your chain")
    t:eq(Q.ContinuesChain(raw, {}, { [79008] = now - day }, now), 79008, "handed in yesterday: still your chain")
    t:eq(Q.ContinuesChain(raw, {}, { [79007] = now - 10 * day }, now), nil, "handed in ten days ago: you left it, so it's a low-level quest again")
    t:eq(Q.ContinuesChain(raw, {}, {}, now), nil, "neither: an ordinary quest")
    t:eq(Q.ContinuesChain({ preQuestGroup = { 5, 6 } }, { [6] = true }, {}, now), 6, "a part of a group before it counts too")
    t:eq(Q.ContinuesChain({ preQuestSingle = 79192 }, { [79192] = true }, {}, now), 79192, "one part before, given as a number")
    t:eq(Q.ContinuesChain({}, { [1] = true }, {}, now), nil, "nothing before it: no chain")
    t:eq(Q.ContinuesChain(nil, {}, {}, now), nil, "no quest data: nothing")
    local at = J.HandedTimes({ { e = "a", q = 1, t = 5 }, { e = "d", q = 1, t = 7 }, { e = "d", q = 1, t = 6 }, { e = "d", q = 2, t = 9 }, { e = "l", t = 10 } })
    t:eq(at[1], 7, "the journal: when a quest was last handed in")
    t:eq(at[2], 9, "each quest its own")
    t:eq(at[3], nil, "one never handed in: nothing")
    -- The route's kinds: a chain's next part stays with "New quests", whatever its level.
    local lowKind, newKind = ns:Get("routeKind", "lowQuests"), ns:Get("routeKind", "newQuests")
    local plain = { key = "pickup:999999901", level = 24, text = "Accept: a test quest" }
    local chain = { key = "pickup:999999902", level = 24, text = "Accept: a test quest", chain = 79007 }
    t:eq(lowKind.match(plain, 34), true, "a level 24 quest at 34 is the low-level kind")
    t:eq(lowKind.match(chain, 34), false, "the next part of your chain isn't")
    t:eq(newKind.match(chain, 34), true, "it's a new quest, so it's on the route as they are")
end)

ns:Register("test", "boons: what a tooltip and a kill's line say", function(t)
    local B = ns.boons
    t:eq(B.SaysXP({ "Well Fed", "Experience gained from kills increased by 5%." }), "Experience gained from kills increased by 5%.", "a line that speaks of experience")
    t:eq(B.SaysXP({ "Well Fed", "Stamina increased by 6." }), nil, "one that doesn't")
    t:eq(B.SaysXP(nil), nil, "no tooltip: nothing")
    local xp, extra = B.ParseXP("Thistle Boar dies, you gain 120 experience. (+60 exp Rested bonus)")
    t:eq(xp, 120, "a kill's XP")
    t:eq(extra, "+60 exp Rested bonus", "and what the game's line added")
    xp, extra = B.ParseXP("Thistle Boar dies, you gain 1,250 experience.")
    t:eq(xp, 1250, "a thousands mark is read through")
    t:eq(extra, nil, "no brackets: nothing added")
    t:eq(B.ParseXP("You are now rested."), nil, "another line: nothing")
    t:eq(B.ParseXP(nil), nil, "a line the game hides: nothing")
    t:eq(B.BuffWord({}), "none", "no buffs")
    t:eq(B.BuffWord({ "Well-Rested x3", "Well Fed" }), "Well Fed + Well-Rested x3", "buffs in a steady order")
end)

ns:Register("test", "boons: kills are kept by creature level, your level and buffs, and compared", function(t)
    local B = ns.boons
    local store = {}
    B.AddKill(store, 33, 34, "none", 200, nil, 1)
    B.AddKill(store, 33, 34, "none", 200, nil, 2)
    B.AddKill(store, 33, 34, "Well Fed", 210, nil, 3)
    t:eq(store["33|34|none"].n, 2, "the same kind of kill counts up")
    t:eq(store["33|34|Well Fed"].max, 210, "a buffed kill is its own row")
    t:eq(B.AddKill(store, 33, 34, "none", 0, nil, 4), nil, "no XP: not kept")
    local lines = B.KillLines(store)
    t:eq(#lines, 1, "one line for one creature level at one level of yours")
    t:ok(lines[1]:find("200 XP with none (2 kills)", 1, true), "the plain kill first: " .. tostring(lines[1]))
    t:ok(lines[1]:find("210 XP with Well Fed (1 kill, +5.0%)", 1, true), "then the buffed one with what it added: " .. tostring(lines[1]))
    -- Full: the oldest kind makes room.
    local small = {}
    B.AddKill(small, 1, 1, "none", 10, nil, 1)
    B.AddKill(small, 2, 1, "none", 10, nil, 2)
    B.AddKill(small, 3, 1, "none", 10, nil, 3, 2)
    t:eq(small["1|1|none"], nil, "at the limit the oldest kind is dropped")
    t:ok(small["3|1|none"] ~= nil, "and the new one kept")
    B.AddKill(small, nil, 1, "none", 10, nil, 4, 5)
    t:ok(small["?|1|none"] ~= nil, "a creature whose level the game didn't say is kept under ?")
end)

ns:Register("test", "boons: a boon's quest chain, first part first, with where you are in it", function(t)
    local B = ns.boons
    local quests = {
        [6] = { name = "Last", raw = { preQuestSingle = { 5 } } },
        [5] = { name = "Middle", raw = { preQuestSingle = { 3, 4 } } },   -- one a faction
        [4] = { name = "Start (Alliance)", raw = {} },
        [3] = { name = "Start (Horde)", raw = {} },
    }
    local function get(id) return quests[id] end
    local chain = B.Chain(6, get, function(id) return id == 3 end, function(id) return id == 5 end)
    t:eq(#chain, 3, "three parts")
    t:eq(chain[1].ids[1], 3, "the first part is the one you did, not the other faction's")
    t:eq(#chain[1].ids, 1, "only that one")
    t:eq(chain[1].state, "done", "done")
    t:eq(chain[2].state, "log", "the middle one is in your log")
    t:eq(chain[3].state, "todo", "the last is still to take")
    local fresh = B.Chain(6, get, function() return false end, function() return false end)
    t:eq(#fresh[1].ids, 2, "with none begun, both starts are named")
    local lines = B.ChainLines(chain, function(id) return quests[id].name end)
    t:ok(lines[1]:find("1. Start (Horde) [3]: done", 1, true), "a line a part: " .. tostring(lines[1]))
    t:ok(lines[3]:find("Last [6]: to take", 1, true), "the last: " .. tostring(lines[3]))
    -- A loop in the data doesn't hang it.
    local loop = { [1] = { raw = { preQuestSingle = { 2 } } }, [2] = { raw = { preQuestSingle = { 1 } } } }
    local got = B.Chain(1, function(id) return loop[id] end, function() return false end, function() return false end)
    t:ok(#got <= 20, "a chain that loops ends")
end)

ns:Register("test", "boons: /flow boons runs and the registered boons are whole", function(t)
    local B = ns.boons
    local n = 0
    for key, b in ns:Each("boon") do
        n = n + 1
        t:ok(type(b.name) == "string" and b.name ~= "", key .. " has a name")
        t:ok(b.aura or b.item or b.quest, key .. " names a buff, an item or a quest to look for")
    end
    t:ok(n >= 2, "the sleeping bag and Well Fed are registered")
    local ok, lines = pcall(B.Lines)
    t:ok(ok, "the lines are made without an error: " .. tostring(lines))
    t:ok(ok and type(lines) == "table" and #lines >= 3, "and say something for each boon")
    t:ok(type(ns.commands.boons) == "function", "/flow boons exists")
end)
