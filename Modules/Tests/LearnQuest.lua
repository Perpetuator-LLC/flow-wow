-- Self-tests for quests that ask you to learn something from a trainer (26.53.17, Modules/Quests/LearnQuest.lua).
-- "Learning to Ride" sent a player with 52.5g to a 90g lesson, twice over, as a mob to kill. The quest data, the prices
-- and your gold are stood in for.

local _, ns = ...
local with = ns.tests.With
local G = 10000   -- copper in a gold
local ID = 987654417
local TRAINER, VENDOR = 987654001, 987654002

-- One quest of the quest data: its objective is a creature, a trainer (as the riding quests are filed).
local function questDb(flags, said)
    return {
        GetQuest = function() return { name = "Test Lesson", level = 40, Description = { said or "" },
            ObjectiveData = { { Type = "monster", Id = TRAINER, Icon = 5 } }, Finisher = { NPC = { VENDOR } } } end,
        GetNPC = function(id)
            if id == TRAINER then return { name = "Test Trainer", npcFlags = flags or 17, minLevel = 45, maxLevel = 45, rank = 0, spawns = { [215] = { { 46.8, 62 } } } } end
            if id == VENDOR then return { name = "Test Vendor", npcFlags = 4, spawns = { [215] = { { 46.6, 62.1 } } } } end
        end,
        GetItem = function() end,
    }
end
-- What Flow has read: { riding, lessons, class, recipes, ride = you can ride, have = your gold in copper }. All of it is
-- stood in for: a player who has seen a riding trainer has the price in their own data (26.53.21: one failed there).
local function having(o, fn)
    local LQ = ns.learnQuest
    for _, s in ipairs({
        { ns.quests, "UiMapForArea", function() return 1412 end },
        { ns.mounts, "HasRiding", function() return o.ride or false end },
        { ns.mounts, "Have", function() return o.have or 0 end },
        { ns.db.mount, "riding", o.riding },
        { LQ, "asked", {} },   -- (what your quests ask for: the made-up lessons don't join it)
        { LQ, "Sources", function()
            return { riding = o.riding, ridingNames = LQ.RidingNames(), canRide = function() return o.ride or false end,
                lessons = o.lessons or {}, class = o.class or {}, classSet = {}, recipes = o.recipes or {}, tier = function() end }
        end },
    }) do
        local inner = fn
        fn = function() with(s[1], s[2], s[3], inner) end
    end
    fn()
end
-- The quest's steps: its objective's and its hand-in. obj: the log's, or its words
local function steps(o, obj, flags, said)
    if type(obj) == "string" then obj = { text = obj, type = "monster", finished = false } end
    local goals = {}
    having(o, function()
        ns.quests.QuestGoals(questDb(flags, said), { id = ID, title = "Test Lesson", complete = o.complete or false, objectives = { obj } }, goals,
            { level = o.level or 40, grouped = false, waypoint = function() return nil end })
    end)
    local by = {}
    for _, g in ipairs(goals) do by[g.key] = g end
    return by[ID .. ":1"], by[ID .. ":done"], goals
end
-- "Learn riding", as Mounts.lua makes it.
local function learnRiding(cost)
    return { key = "mount:riding", kind = "classtrainer", milestone = true, cost = cost, text = "Learn riding", details = {}, npcs = { "Test Trainer" },
        points = { { map = 1412, x = 0.468, y = 0.62 } } }
end
local function fold(list, have, o)
    o = o or {}
    return ns.learnQuest.Fold(list, { have = have, hidden = o.hidden or {}, own = function(key) return key == o.own end, gone = o.gone or function() end })
end
-- The cut by money and what hangs on it, as N:Collect does it. -> on the route, off it (by key)
local function cut(list, money)
    local kept, blocked, on, off = {}, {}, {}, {}
    for _, g in ipairs(list) do
        ns.nav.HoldForMoney(g, money)
        if g.blockedBy then blocked[#blocked + 1] = g else kept[#kept + 1] = g end
    end
    for _, g in ipairs(ns.nav.HoldTurnIns(kept, blocked)) do on[g.key] = g; on[#on + 1] = g.key end
    for _, g in ipairs(blocked) do off[g.key] = g end
    return on, off
end
local RIDE = "Learn: Apprentice Riding"
local READ = { cost = 90 * G, level = 40, npc = "Test Trainer" }

ns:Register("test", "learn quest: riding you can't pay for: one step, and the hand-in waits with it for the gold", function(t)
    local obj, done, goals = steps({ riding = READ, have = 52.5 * G }, RIDE)
    t:eq(obj and obj.cost, 90 * G, "the quest's own step carries the trainer's price")
    table.insert(goals, 1, learnRiding(90 * G))
    local gone = {}
    local list = fold(goals, 52.5 * G, { gone = function(g) gone[#gone + 1] = g.key end })
    t:eq(#list, 2, "Learn riding and the hand-in, no second step at the trainer")
    t:eq(table.concat(gone, " "), ID .. ":1", "the quest's own step is the one that went")
    t:eq(done.deps[1], "mount:riding", "the hand-in comes after Learn riding")
    t:ok(table.concat(list[1].details, " "):find("\"Test Lesson\" asks for it too", 1, true) ~= nil, "which says whose quest it's for")
    t:eq(list[1].learnsFor, ID, "Flow Quest Log counts it as the quest's")
    local on, off = cut(list, 52.5 * G)
    t:eq(#on, 0, "nothing of it on the route")
    t:eq(off["mount:riding"].blockedBy, "needs 90g (you have 52.5g)", "the lesson's reason")
    t:ok(off[ID .. ":done"].blockedBy:find("needs 90g (you have 52.5g)", 1, true) ~= nil, "the hand-in says the same: " .. tostring(off[ID .. ":done"].blockedBy))
    t:eq(ns.nav.ShortBlocked(off[ID .. ":done"]), "needs 90g", "and in short, as the lists show it")
    -- With Trainers unticked, or on a custom route, there's no "Learn riding": the quest's own step waits the same way.
    obj, done = steps({ riding = READ, have = 52.5 * G }, RIDE)
    on, off = cut(fold({ obj, done }, 52.5 * G), 52.5 * G)
    t:ok(#on == 0 and off[obj.key].blockedBy == "needs 90g (you have 52.5g)" and off[done.key].blockedShort == "needs 90g", "alone it's held too")
end)

ns:Register("test", "learn quest: with the gold it's one learning step, then the hand-in; learned, only the hand-in", function(t)
    local goals = select(3, steps({ riding = READ, have = 95 * G }, RIDE))
    goals[#goals + 1] = learnRiding(90 * G)
    local on, off = cut(fold(goals, 95 * G), 95 * G)
    t:ok(next(off) == nil and #on == 2, "both on the route, nothing held")
    t:eq(on[ID .. ":done"] and on[ID .. ":done"].deps[1], "mount:riding", "the hand-in after the learning")
    local obj, done
    obj, done, goals = steps({ riding = READ, have = 5 * G, ride = true, complete = true }, { text = RIDE, finished = true })
    t:ok(obj == nil and #goals == 1 and done.finished == true and done.blockedBy == nil, "learned: only the hand-in, and it waits for nothing")
    obj = steps({ riding = READ, have = 5 * G, ride = true }, RIDE)
    t:ok(obj and obj.cost == nil and table.concat(obj.details, " "):find("You know it already", 1, true), "known but not counted: no price to wait for")
end)

ns:Register("test", "learn quest: it's a trainer's step, not a mob to kill", function(t)
    local LQ, L = ns.learnQuest, ns.look
    local obj = steps({ riding = READ, have = 95 * G }, RIDE)
    t:eq(obj.kind, "classtrainer", "the icon and word Learn riding has")
    t:eq(obj.text, "Test Lesson: learn Apprentice Riding", "what to do")
    t:ok(obj.area == nil and obj.mobIds == nil and obj.droppers == nil and obj.left == nil, "no area to search, no mobs, no count")
    t:eq(obj.npcs and obj.npcs[1], "Test Trainer", "the arrow finds the trainer")
    t:eq(L.StepKey(obj), nil, "the look key takes no mob from the step")
    local db = questDb()
    local log = { { text = RIDE, type = "monster", finished = false, numFulfilled = 0, numRequired = 1 } }
    t:eq(L.SelectedSpec(ID, db.GetQuest(), log, db), nil, "nor from the quest you picked in the game")
    local other = steps({}, "Speak with Test Trainer")
    t:ok(other and other.kind == "talk" and other.cost == nil, "a trainer to speak to is no lesson: TalkSteps.lua")
    for _, words in ipairs({ "Report to Test Trainer", "Speak with Test Trainer", "Bring the Unstable Potion to Test Trainer", "Perform the Shattered Salute" }) do
        t:eq(LQ.Lesson({ text = words, type = "monster" }, { Type = "monster" }, { trainer = true, knows = function() return false end }), nil, words .. ": a trainer, but no lesson")
    end
    local env = { trainer = true, knows = function(n) return n == "Reiten" end, said = "Reiten" }
    t:eq(LQ.Lesson({ text = "Lernt: Reiten", type = "monster" }, { Type = "monster" }, env), "Reiten", "another language: by the lesson's name")
    t:eq(LQ.Lesson({ text = "Lernt: Kochen", type = "monster", objectiveType = 5 }, { Type = "monster" }, env), "Kochen", "or by the game's own kind")
    t:eq(LQ.Lesson({ text = "" }, { Type = "monster" }, env), "Reiten", "not in your log yet: by what the quest says")
    t:eq(LQ.Lesson({ text = "Learn: X" }, { Type = "item" }, env), nil, "an item to collect is no lesson")
    t:eq(LQ.Lesson({ text = "Cast Elune's Light", type = "spell" }, { Type = "spell" }, env), nil, "nor a spell to cast")
end)

ns:Register("test", "learn quest: no price seen: none made up, and the arrow goes there only when you're close by", function(t)
    local LQ = ns.learnQuest
    local obj, done = steps({ have = 5 }, "Learn: Test Tent")
    t:ok(obj and obj.cost == nil and obj.blockedBy == nil, "no price, and not held for one")
    t:eq(obj.optional, true, "only when it's on the way")
    local words = table.concat(obj.details, " ")
    t:ok(words:find("hasn't seen what it costs", 1, true) and words:find("window is free", 1, true), "it says so: " .. words)
    t:eq(done.deps[1], obj.key, "the hand-in still comes after it")
    -- A look at the trainer's window reads it.
    local store, asked = {}, { ["test tent"] = true }
    local window = { { name = "Test Tent", category = "available", level = 0, cost = 2 * G }, { name = "Bolt of Silk", category = "available", cost = 5 } }
    t:eq(LQ.Take(store, "Test Trainer", window, asked, LQ.RidingNames(), 1), true, "the price read")
    t:eq(LQ.Take(store, "Test Trainer", window, asked, LQ.RidingNames(), 2), false, "the same again: no news")
    t:eq(store["bolt of silk"], nil, "only what a quest asks for is kept")
    obj = steps({ lessons = store, have = 5 }, "Learn: Test Tent")
    t:ok(obj.cost == 2 * G and obj.optional == nil, "then it's a step with a price like any other")
    -- The first riding lesson always has one: the players' guides', until a trainer's is read.
    obj = steps({ have = 5 * G }, RIDE)
    t:eq(obj.cost, 100 * G, "riding, no trainer read: Flow's guess")
    t:ok(table.concat(obj.details, " "):find("The 100g is a guess. Right-click", 1, true) ~= nil, "called one, as Learn riding does")
    obj = steps({ riding = READ, have = 5 * G }, "Learn: Journeyman Riding")
    t:ok(obj.cost == nil and obj.optional, "the level 60 lesson never gets the first one's price")
    LQ.Take(store, "Test Trainer", { { name = "Journeyman Riding", category = "unavailable", level = 60, cost = 900 * G } }, {}, LQ.RidingNames(), 3)
    obj = steps({ lessons = store, have = 5 * G, level = 59 }, "Learn: Journeyman Riding")
    t:ok(obj.cost == 900 * G and obj.blockedShort == "at level 60", "seen at a riding trainer before its quest: its price and its level")
end)

ns:Register("test", "learn quest: a class spell and a recipe carry their trainers' prices and share Flow's own steps", function(t)
    local class = { { name = "Test Roar", category = "used", level = 10, cost = 1 }, { name = "Test Roar", category = "unavailable", level = 50, cost = 9 * G },
        { name = "Test Roar", category = "available", level = 30, cost = 3 * G } }
    local spell, done = steps({ class = class, have = 1 * G }, "Learn: Test Roar")
    t:ok(spell.kind == "classtrainer" and spell.cost == 3 * G, "the next rank's price")
    local all = { key = "train:class", kind = "classtrainer", details = {}, points = spell.points }
    local on, off = cut(fold({ all, spell, done }, 1 * G), 1 * G)
    t:ok(on["train:class"] and off[spell.key] and off[done.key].blockedShort == "needs 3g", "too dear: your other spells don't wait, it does")
    spell, done = steps({ class = class, have = 4 * G }, "Learn: Test Roar")
    on, off = cut(fold({ all, spell, done }, 4 * G), 4 * G)
    t:ok(next(off) == nil and #on == 2 and on[done.key].deps[1] == "train:class", "you can pay: the one step at your class trainer, then the hand-in")

    local recipes = { Tailoring = { rows = { { name = "Test Tent", state = "available", skill = 50, cost = 2 * G } } } }
    local learn = { key = "learn:Tailoring:Test Tent", kind = "proftrainer", details = {}, points = {}, blockedBy = "no known trainer" }
    local craft
    craft, done = steps({ recipes = recipes, have = 1 * G }, "Learn: Test Tent")
    t:ok(craft.kind == "proftrainer" and craft.cost == 2 * G, "a recipe: a profession trainer's step, at the price read")
    local list = fold({ learn, craft, done }, 1 * G)
    t:ok(#list == 2 and learn.cost == 2 * G and #learn.points == 1 and learn.blockedBy == nil, "one step: it takes the quest's price and place")
    on, off = cut(list, 1 * G)
    t:ok(#on == 0 and off[learn.key].blockedBy == "needs 2g (you have 1g)", "and waits for the gold")

    -- What you hid or put first yourself stays as you left it.
    craft, done = steps({ recipes = recipes, have = 5 * G }, "Learn: Test Tent")
    learn.blockedBy = nil
    t:eq(#fold({ learn, craft, done }, 5 * G, { hidden = { [craft.key] = true } }), 3, "hidden: nothing is folded into it")
    list = fold({ learn, craft, done }, 5 * G, { own = craft.key })
    t:ok(#list == 2 and list[1] == craft and done.deps[1] == craft.key, "you put the quest's own first: that one stays")
end)
