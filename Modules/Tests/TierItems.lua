-- Self-tests for what a profession's training quest asks for (26.53.186, Crafting/TierItems.lua). Same harness as
-- Modules/Tests.lua. The quest and its things are made up; the quest data and your bags are stood in for by Flow's own functions.

local _, ns = ...

local function stand(list, fn)
    local was = {}
    for i = 1, #list, 3 do was[i] = rawget(list[i], list[i + 1]) list[i][list[i + 1]] = list[i + 2] end
    local ok, err = pcall(fn)
    for i = #list - 2, 1, -3 do list[i][list[i + 1]] = was[i] end
    if not ok then error(err, 0) end
end

local EGG, CHEESE, HERB = 900001, 900002, 900003
local NAMES = { [EGG] = "Flow Test Egg", [CHEESE] = "Flow Test Cheese", [HERB] = "Flow Test Herb" }
local RAW = { Id = 900001, name = "A Test of Taste", objectivesText = { "Bring 12 Flow Test Eggs and twenty or so Flow Test Herb, with 20 Flow Test Cheese." },
    ObjectiveData = { { Type = "item", Id = EGG }, { Type = "monster", Id = 5 }, { Type = "item", Id = CHEESE }, { Type = "item", Id = HERB } } }
local PLACE = { { map = 1456, x = 0.4, y = 0.5 } }
local function of(t) return function(id) return t[id] or 0 end end
local function items()
    return ns.tierItems.Items(RAW, ns.questGivers.Text(RAW), function(id) return NAMES[id], NAMES[id] end)
end

ns:Register("test", "training quest: what it asks for is read from its data, a number only where its words have one", function(t)
    local TI = ns.tierItems
    local list = items()
    t:eq(#list, 3, "three things; the mob isn't one")
    t:eq(list[1].want, 12, "12 eggs, though the words say \"eggs\" and the thing is an egg")
    t:eq(list[2].want, 20, "20 cheese")
    t:eq(list[3].want, nil, "\"twenty or so\": not known, and not made up")
    t:eq(TI.Line(list), "Bring: 12 x Flow Test Egg, 20 x Flow Test Cheese, Flow Test Herb.", "in a line")
    t:eq(TI.Line({}), nil, "nothing to bring: no line")
    t:eq(#TI.Items(nil, "", function() end), 0, "no quest data: nothing said")
    local lines = TI.Lines(list, of({ [EGG] = 3 }), of({ [EGG] = 4, [CHEESE] = 30 }))
    t:eq(lines[1], "Flow Test Egg: you have 7 of 12, 4 of them in your bank: take them along", "what you have, and where")
    t:eq(lines[2], "Flow Test Cheese: you have 20 of 20, 20 of them in your bank: take them along", "no more than it asks for")
    t:eq(lines[3], "Flow Test Herb: you have 0", "no number known: what you have")
    local miss = TI.Missing(list, of({ [EGG] = 3 }), of({ [EGG] = 4, [CHEESE] = 30 }))
    t:ok(#miss == 1 and miss[1].id == EGG and miss[1].n == 5, "5 eggs to get, and nothing guessed for the herb")
    -- The same reading as a quest's needed things.
    t:eq(ns.needsFirst.Number("collect the eggs", "eggs"), nil, "no number: none")
    t:eq(ns.needsFirst.Want("collect the eggs", "eggs"), 1, "and one, where one is what it takes")
end)

ns:Register("test", "training quest: what you lack is bought first, from a vendor or at the auction house, and only orders the trip", function(t)
    local TI = ns.tierItems
    local o = { prof = "Cooking", title = "Artisan Cooking", money = function(c) return c .. "c" end, house = PLACE,
        price = function(id) return id ~= HERB and 50 or nil end,
        vendor = function(id) if id == CHEESE then return PLACE, { "A Cheesemonger" }, 10 end return {}, {} end }
    local buys = TI.BuyGoals({ { id = EGG, name = "Flow Test Egg", n = 5 }, { id = CHEESE, name = "Flow Test Cheese", n = 20 }, { id = HERB, name = "Flow Test Herb", n = 1 } }, o)
    t:eq(#buys, 2, "the herb: nobody known sells it, no price seen: no step")
    t:ok(buys[1].kind == "buy" and buys[1].cost == 250 and buys[1].buys.from == "ah" and buys[1].buys.need == 5, "5 eggs at the auction house, about 250c")
    t:ok(buys[2].kind == "merchant" and buys[2].cost == 200 and buys[2].npcs[1] == "A Cheesemonger", "the cheese from its vendor")
    for _, b in ipairs(buys) do
        t:ok(b.buys.profs and b.buys.profs[1] == "Cooking" and not ns.buySteps.LooksBought(b), b.text .. ": weighed and listed as every other buy")
        b.provider = "tierbuy"
        t:eq(ns.nav.KindOf(b, 43), "training", "it goes with the training step's tick")
        t:ok(ns.profFocus.Keep({ routeKind = "training", key = b.key, prof = "Cooking" }, function(p) return p == "Cooking" end), "and is on the route in professions mode")
    end
    local goal = TI.After({ key = "train:Cooking" }, buys, {})
    t:eq(#goal.deps, 2, "the quest comes after both")
    t:ok(goal.softDeps[buys[1].key] and goal.softDeps[buys[2].key], "in order only: one you can't pay doesn't hold it")
    goal = TI.After({ key = "train:Cooking" }, buys, { [buys[1].key] = true })
    t:ok(#goal.deps == 1 and goal.deps[1] == buys[2].key, "one you skipped is not waited for")
    t:eq(TI.After({ key = "train:Cooking" }, {}, {}).deps, nil, "nothing to buy: nothing before it")
end)

ns:Register("test", "training quest: its step says to bring things, and buys only with the tick on", function(t)
    local TI = ns.tierItems
    local fast = false
    stand({ ns.quests, "QuestieGet", function(_, kind, id) return kind == "GetItem" and { name = NAMES[id] } or nil end,
        ns.skillPlan, "ItemName", function(id) return NAMES[id] end,
        ns.skillPlan, "VendorPoints", function() return {}, false, {}, {} end,
        ns.profChoice, "IsFast", function() return fast end,
        ns.buyWays, "Prices", function() return function() return 50 end end,
        ns.craftPlan, "HousePoints", function() return PLACE end,
        TI, "Bags", of({ [EGG] = 2 }), TI, "Bank", of({}), TI, "seen", {}, TI, "made", {} }, function()
        local function step() return TI.Add({ key = "train:Cooking", title = "Artisan Cooking", text = "Somebody: accept \"A Test of Taste\" (Artisan Cooking)" }, "Cooking", RAW) end
        local g = step()
        t:eq(g.text, "Somebody: accept \"A Test of Taste\" (Artisan Cooking), bring 3 things", "said on the step")
        t:eq(g.deps, nil, "buying off: nothing is bought")
        local note = ns:Get("stepNote", "brings")
        t:eq(note.now(g), TI.Line(items()), "its tooltip lists them")
        t:eq(#note.lines(g), 4, "with Ctrl: what you have of each")
        t:eq(note.now({ key = "x" }), nil, "any other step: nothing")
        fast = true
        g = step()
        t:eq(#(g.deps or {}), 2, "buying on: the eggs and the cheese first")
        local keep = {}
        for _, w in ipairs(TI.Wants()) do keep[w.id] = w.count end
        t:ok(keep[EGG] == 12 and keep[CHEESE] == 20 and keep[HERB] == nil, "what it asks for isn't sold meanwhile")
        t:ok(TI.DiagLines()[1]:find("buying on", 1, true), "the diagnostics say what was read")
        -- A quest that asks for nothing (First Aid's).
        g = TI.Add({ key = "train:First Aid", title = "Artisan First Aid", text = "Somebody: accept \"X\"" }, "First Aid", { Id = 900002, ObjectiveData = {} })
        t:ok(g.text == "Somebody: accept \"X\"" and g.brings == nil, "nothing to bring: the step as it was")
    end)
end)

ns:Register("test", "training quest: an error in reading it leaves the step that takes it", function(t)
    local SP, A = ns.skillPlan, ns.api
    local noted
    stand({ ns.problems, "Note", function() noted = true end,
        ns.tierItems, "Add", function() error("on purpose", 0) end,
        ns.quests, "QuestieGet", function(_, kind) return kind == "GetQuest" and { name = "A Test of Taste", Starts = { NPC = { 900001 } } } or { name = "Somebody", spawns = {} } end,
        ns.quests, "IsCompleted", function() return false end, ns.quests, "InLog", function() return false end,
        ns.dungeons, "Eligible", function() return true end,
        A, "Skill", function() return 225, 225 end }, function()
        ns.fallBack.OnPurpose(function()
            local g, tier = SP.TierGoal("Cooking", 43)
            t:ok(g and g.kind == "accept" and g.key == "train:Cooking" and tier and tier.ready, "the step is there all the same")
        end)
    end)
    t:ok(noted, "and the error is noted")
end)
