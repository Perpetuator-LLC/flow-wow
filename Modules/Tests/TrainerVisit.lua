-- Self-tests (26.53.204): a visit to a profession's trainer answers "ask about ...", read or not (RecipeSources.lua).
-- "Cooking trainer: see what you can learn" stayed first after the trainer had been talked to and a recipe learned.
-- The window's events are given to RS.Visit with a reader of the test's own: nothing of the game's is stood in for.

local _, ns = ...
local with = ns.tests.With

local PROF, NPC = "Cooking", "Test Butcher"

-- Runs fn with nothing of yours touched: the lists, the visits, the route, the chat, the log and the problems list.
-- o: { said, logs, jobs } as they come; rank, max: your Cooking
local function visit(fn, rank, max)
    local RS = ns.recipeSources
    local o = { said = {}, logs = {}, jobs = {}, rank = rank or 225, max = max or 225 }
    local was, last = RS.visit, RS.last
    RS.visit = nil
    local ok, err = pcall(function()
        with(ns.db, "recipeSources", {}, function() with(ns.db, "trainerVisits", {}, function()
        with(ns.api, "Skill", function(p) if p == PROF then return o.rank, o.max end end, function()
        with(ns.nav, "RequestCollect", function() o.asked = (o.asked or 0) + 1 end, function()
        with(ns.disposition, "Invalidate", function() end, function()
        with(ns.facts, "ProfTrainerRead", function() return 0 end, function()
        with(ns.problems, "Job", function(name, e) o.jobs[#o.jobs + 1] = name .. ": " .. tostring(e) end, function()
        with(ns.skillPlan, "lastStops", { { key = "trainerlist:" .. PROF, npcs = { NPC } } }, function()
        with(ns, "Log", function(_, cat, s) if cat == "trainer" then o.logs[#o.logs + 1] = s end end, function()
        with(ns, "Print", function(_, s) o.said[#o.said + 1] = s end, function() fn(RS, o) end)
        end) end) end) end) end) end) end) end) end)
    end)
    RS.visit, RS.last = was, last
    if not ok then error(err, 0) end
end
local function who() return { npc = NPC, known = ns.recipeSources.KnownFor(NPC, nil, ns.skillPlan.lastStops) } end
-- What the window says. more: fields of its own
local function window(more, lessons)
    local w = { npc = NPC, total = #(lessons or {}), services = lessons or {}, skills = { [PROF] = { rank = 225, max = 225 } } }
    for k, v in pairs(more or {}) do w[k] = v end
    w.title = w.fallback
    ns.recipeSources.Judge(w)
    return w
end
local function lesson(name, prof) return { name = name, category = "available", profession = prof, skill = 200, cost = 100 } end
local function stepStays() return ns.skillPlan.AskTrainer(3, nil, ns.recipeSources.Visited(PROF, 225, 225)) end

ns:Register("test", "trainer: a window is a profession's by the game's word, its title, its lessons or the trainer Flow knows", function(t)
    local J = ns.recipeSources.Judge
    local function judge(w) return J(w), w end
    t:ok(judge({ game = true, fallback = "Cooking" }), "the game says so")
    local ok, w = judge({ game = false, fallback = "Cooking", services = { { name = "A" } } })
    t:ok(ok and w.services[1].profession == "Cooking", "the game says no, its title Cooking Trainer: its lessons are Cooking's")
    ok, w = judge({ game = false, services = { { name = "A" }, { name = "B", profession = "Tailoring" } } })
    t:ok(ok and w.fallback == "Tailoring", "no title: by its lessons")
    ok, w = judge({ game = false, services = { { name = "A" } }, known = { "Cooking" } })
    t:ok(ok and w.fallback == "Cooking", "a butcher whose lessons say nothing: Flow knows he teaches Cooking")
    t:ok(not judge({ game = false, services = { { name = "A" } }, known = { "Cooking", "Fishing" } }), "known for two: not guessed")
    t:ok(not judge({ game = true, fallback = "class:DRUID" }), "a class trainer by its title, whatever the game says")
    t:ok(not judge({ game = false, class = true, services = { { name = "Wrath" } }, known = { "Cooking" } }), "one that teaches your class's spells")
    ok, w = judge({ game = false, fallback = "Riding", services = { { name = "Riding", profession = "Riding" } } })
    t:ok(not ok and w.how ~= nil, "a riding trainer, and it says why: " .. tostring(w.how))
    for _, prof in ipairs(ns.api.PROFESSION_NAMES) do t:ok(judge({ game = false, fallback = prof }), prof) end
end)

ns:Register("test", "trainer: the step goes as the window opens, and the list is filed though the game says it isn't a profession's", function(t)
    visit(function(RS, o)
        t:ok(stepStays(), "before: the route asks")
        local read = function() return window({ game = false, known = { PROF } }, { lesson("Breakfast Omelette"), lesson("Skywall Souffle") }) end
        RS.Visit("show", who(), read)
        t:ok(not stepStays() and (o.asked or 0) > 0, "the moment it's open: no more asked, and the route is told")
        t:eq(#o.logs, 0, "nothing said yet")
        RS.Visit("settled", nil, read)
        t:ok(ns.db.recipeSources[PROF] and #ns.db.recipeSources[PROF].rows == 2, "its two lessons are filed")
        t:ok(#o.logs == 1 and o.logs[1]:find("2 lesson(s) listed", 1, true) and o.logs[1]:find("step trainerlist:Cooking cleared", 1, true)
            and o.logs[1]:find("Flow knows this trainer", 1, true), "one line in the log, with how it was known: " .. tostring(o.logs[1]))
        RS.Visit("update", nil, read)
        t:eq(#o.logs, 1, "read again as you learn: the same line isn't said twice")
        RS.Visit("close")
        t:ok(#o.said == 0 and RS.visit == nil, "nothing to tell you, and the visit is over")
    end)
end)

ns:Register("test", "trainer: a window closed at once still answers the step, with what was seen", function(t)
    visit(function(RS, o)
        RS.Visit("show", who(), function() return window({ game = true, fallback = PROF }, { lesson("Breakfast Omelette", PROF) }) end)
        RS.Visit("close")
        t:eq(RS.ListState(ns.db.recipeSources[PROF]), "partial", "what was seen is filed, as a part of the list")
        t:ok(not stepStays() and #o.said == 0, "the step is gone")
    end)
    visit(function(RS, o)
        RS.Visit("show", who(), function() return window({ game = true, fallback = PROF }) end)
        t:eq(ns.db.recipeSources[PROF], nil, "an empty list as it opens isn't taken for its answer")
        RS.Visit("close")
        t:ok(not stepStays(), "closed before anything was listed: the step is gone all the same")
        t:ok(#o.said == 1 and o.said[1]:find("couldn't read what Test Butcher teaches", 1, true) and o.said[1]:find("Cooking is 250", 1, true),
            "said once, with when it asks again: " .. tostring(o.said[1]))
    end)
end)

ns:Register("test", "trainer: a read that breaks is on the problems list, and the step goes anyway", function(t)
    visit(function(RS, o)
        local function broken() error("a made-up error", 0) end
        RS.Visit("show", who(), broken)
        RS.Visit("settled", nil, broken)
        t:ok(#o.jobs >= 1 and o.jobs[1]:find("a made-up error", 1, true), "the error is told: " .. tostring(o.jobs[1]))
        t:ok(#o.logs == 1 and o.logs[1]:find("not filed: an error", 1, true), "the log says why nothing was filed: " .. tostring(o.logs[1]))
        t:ok(not stepStays(), "the step is gone")
        RS.Visit("close")
        t:eq(#o.said, 1, "you're told once")
        t:ok(RS.Visited(PROF, 249, 225) and not RS.Visited(PROF, 250, 225) and not RS.Visited(PROF, 226, 300), "asked again 25 points on, or when the cap rises")
    end)
    visit(function(RS, o)
        RS.Visit("show", { npc = "Kar", known = {} }, function() return window({ game = false, npc = "Kar", fallback = "Riding" }, { lesson("Riding", "Riding") }) end)
        RS.Visit("settled", nil, function() return window({ game = false, npc = "Kar", fallback = "Riding" }, { lesson("Riding", "Riding") }) end)
        RS.Visit("close")
        t:ok(stepStays() and next(ns.db.recipeSources) == nil and #o.said == 0, "a riding trainer answers no profession's step")
        t:ok(#o.logs == 1 and o.logs[1]:find("window of Kar", 1, true) and o.logs[1]:find("not filed", 1, true), "and is in the log too: " .. tostring(o.logs[1]))
    end)
end)

ns:Register("test", "trainer: the step names the recipes and the trainer, and the rest are in its tooltip", function(t)
    local RS, TS = ns.recipeSources, ns.trainStop
    t:eq(RS.AskWords({ "Breakfast Omelette", "Skywall Souffle", "Venomous Smoothie" }), "ask about Breakfast Omelette, Skywall Souffle, Venomous Smoothie", "three fit")
    t:eq(RS.AskWords({ "Aaaaaaaaaa", "Bbbbbbbbbb", "Cccccccccc" }, 22), "ask about Aaaaaaaaaa, Bbbbbbbbbb and 1 more", "one too many: counted")
    t:eq(RS.AskWords({ "A very long name indeed" }, 5), "ask about A very long name indeed", "one is always named")
    local g = { key = "trainerlist:Cooking", text = "Cooking trainer: ask about Breakfast Omelette", trainAsk = "ask about Breakfast Omelette", npcs = { "Slagg", "Aska" } }
    TS.Name(g, "Slagg")
    t:eq(g.text, "Slagg: ask about Breakfast Omelette", "the trainer in front")
    g.text = g.text .. " (High Level Area)"
    TS.Name(g, "Aska")
    t:eq(g.text, "Aska: ask about Breakfast Omelette (High Level Area)", "another trainer: only the name changes")
    t:ok(g.trainLine and g.trainLine:find("Slagg", 1, true), "the other is in its tooltip")
    t:ok(ns.sameSteps.WORDS.trainAsk, "what it says is no new route")
end)

-- The skill plan itself, for a character made up here. bags: { [itemID] = n }; known: your recipes; book: every recipe of it
local function planned(prof, rank, max, bags, known, book)
    local SP, A, P, out = ns.skillPlan, ns.api, ns.places, {}
    local me = ns.nav:PlayerPos() or {}
    with(ns.db, "recipeSources", {}, function() with(ns.db, "trainerVisits", ns.db.trainerVisits, function()
    with(A, "Skill", function() return rank, max, false end, function()
    with(A, "Count", function(id) return bags[id] or 0 end, function()
    with(ns.recipes, "Known", function() return known, nil end, function()
    with(SP, "BankCount", function() return 0 end, function()
    with(ns.heldMats, "RecipesOf", function() return book or {} end, function()
    with(P, "TrainersFor", function() return { NPC } end, function()
    with(P, "NearestFirst", function(_, names) return names, #names end, function()
    with(P, "Points", function() return { { map = me.map or 1, x = 0.5, y = 0.5, cont = me.cont, wx = me.wx or 0, wy = me.wy or 0 } } end, function()
        SP._plan(prof, { target = 300, optional = true }, out)
    end) end) end) end) end) end) end) end) end) end)
    local by = {}
    for _, g in ipairs(out) do by[g.key] = g end
    return by
end

ns:Register("test", "trainer: the plan's own step says who to ask about what, and is gone after the visit", function(t)
    local MEAT = 910021
    local book = { ["Breakfast Omelette"] = { item = 910022, reagents = { [MEAT] = 1 } }, ["Skywall Souffle"] = { item = 910023, reagents = { [MEAT] = 2 } } }
    with(ns.db, "trainerVisits", {}, function()
        local g = planned(PROF, 212, 225, { [MEAT] = 5 }, {}, book)["trainerlist:" .. PROF]
        t:eq(g and g.text, "Test Butcher: ask about Breakfast Omelette, Skywall Souffle", "the step")
        local tip = table.concat(g and g.details or {}, " ")
        t:ok(tip:find("whether you can learn Breakfast Omelette, Skywall Souffle, or", 1, true), "its tooltip names them too: " .. tip)
        ns.recipeSources.Mark(PROF, NPC, 212, 225, 1)
        t:eq(planned(PROF, 212, 225, { [MEAT] = 5 }, {}, book)["trainerlist:" .. PROF], nil, "you've been there: no step")
        t:ok(planned(PROF, 226, 300, { [MEAT] = 5 }, {}, book)["trainerlist:" .. PROF] ~= nil, "a new cap: asked again")
    end)
end)

ns:Register("test", "held materials: the plan has no step, and buys nothing, for a craft too small to give a point", function(t)
    local RAPTOR, SPICES, CLOTH = 12184, 2692, 4338
    local known = { ["Roast Raptor"] = { item = 12210, diff = "medium", reagents = { [RAPTOR] = 1, [SPICES] = 1 } } }
    with(ns.quests, "LogEntries", function() return {} end, function() with(ns.api, "ItemInfo", function() return "Roast Raptor" end, function()
        local by = planned(PROF, 225, 300, { [RAPTOR] = 1 }, known)
        t:eq(by["craft:Cooking:Roast Raptor"], nil, "one yellow craft: no step")
        t:ok(planned(PROF, 225, 300, { [RAPTOR] = 2 }, known)["craft:Cooking:Roast Raptor"] ~= nil, "two: a step")
        -- The levelling guide's own recipe goes by the same.
        local aid = { ["Mageweave Bandage"] = { item = 8544, diff = "medium", reagents = { [CLOTH] = 1 } } }
        t:ok(planned("First Aid", 212, 225, { [CLOTH] = 9 }, aid)["craft:First Aid:Mageweave Bandage"] ~= nil, "nine cloth: made")
        t:eq(planned("First Aid", 212, 225, { [CLOTH] = 1 }, aid)["craft:First Aid:Mageweave Bandage"], nil, "one: made with the rest, once it's there")
    end) end)
end)
