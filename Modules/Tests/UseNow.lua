-- The (o) in your bags: what to read or use now (26.53.109: Items/UseNow.lua).

local _, ns = ...
local with = ns.tests.With

local FISHING, COOKING, AID, RECIPE = 16083, 16072, 16084, 6325
local function standIn(stands, fn)
    local function go(i)
        if not stands[i] then return fn() end
        with(stands[i][1], stands[i][2], stands[i][3], function() go(i + 1) end)
    end
    go(1)
end
-- Your bags hold `held` ({ [itemID] = n }), and the route is what o says. ask(fn): each look is a new one, whatever the frame.
local function world(held, o, fn)
    local N, X, UN = ns.nav, ns.actions, ns.useNow
    local function on(id, v) UN.Forget() return UN.For(id, v) end
    standIn({ { N, "current", o.current and { goal = o.current } or nil }, { N, "Goals", function() return o.route or {} end },
              { N, "profGoals", o.beside or {} }, { N, "blockedGoals", o.locked or {} }, { X, "Learnables", function() return o.learn or {} end },
              { X, "AtStep", function(g) return g.here == true end }, { ns.bagIcons, "bankSet", o.banked or {} },
              { ns.api, "Count", function(id) return held[id] or 0 end } }, function() fn(on, UN) end)
    UN.Forget()
end
local KEEP = { action = "keep", reason = "for Fishing" }
local ELSEWHERE = { key = "quest:1", text = "Kill ten boars", points = {} }

ns:Register("test", "use now: the step that has you read a book names it, as a recipe's does", function(t)
    for prof, book in pairs({ Fishing = FISHING, Cooking = COOKING, ["First Aid"] = AID }) do
        local held = { [book] = 1 }
        standIn({ { ns.api, "Skill", function() return 150, 150, true end }, { ns.api, "Count", function(id) return held[id] or 0 end } }, function()
            local g = ns.skillPlan.TierGoal(prof, 42)
            t:ok(g and g.useItem == book, prof .. ": its book, " .. tostring(g and g.useItem))
            t:ok(g and g.icon ~= nil and g.anywhere == true, prof .. ": the bag on the arrow, done anywhere")
            held[book] = 0
            local buy = ns.skillPlan.TierGoal(prof, 42)
            t:ok(buy and buy.useItem == nil, prof .. ": to buy, there's nothing in your bags to use")
        end)
    end
end)

ns:Register("test", "use now: a book bought while another step is first is marked, and not once it's read", function(t)
    local read = { key = "train:Fishing", text = "Read Expert Fishing", anywhere = true, useItem = FISHING, points = {} }
    local held = { [FISHING] = 1 }
    for where, o in pairs({ route = { route = { ELSEWHERE, read } }, beside = { route = { ELSEWHERE }, beside = { read } } }) do
        held[FISHING] = 1
        o.current = ELSEWHERE
        world(held, o, function(on, UN)
            local e = on(FISHING, KEEP)
            t:ok(e and e.why == "route" and e.goal == read, where .. ": marked, for its step")
            local before = UN.Sig()
            held[FISHING] = 0
            t:eq(on(FISHING, KEEP), nil, where .. ": read, so gone")
            t:ok(UN.Sig() ~= before, where .. ": and the slots are painted again")
        end)
    end
    held[FISHING] = 1
    world(held, { current = read }, function(on) t:eq(on(FISHING, KEEP).why, "step", "the step you're on") end)
    world(held, { current = ELSEWHERE, learn = { { id = FISHING, name = "Expert Fishing" } } }, function(on)
        t:eq(on(FISHING, KEEP).why, "learn", "with no step for it at all: you can learn it")
        t:eq(on(COOKING, KEEP), nil, "what you don't have isn't")
    end)
end)

ns:Register("test", "use now: only a step that can be done where you stand", function(t)
    local function g(o) o.useItem, o.key, o.text = RECIPE, "use:1", "Use it" return o end
    local function marked(o, more)
        local got
        local lists = { route = { g(o) } }
        for k, v in pairs(more or {}) do lists[k] = v end
        world({ [RECIPE] = 1 }, lists, function(on) got = on(RECIPE, KEEP) ~= nil end)
        return got
    end
    t:eq(marked({ here = true }), true, "you're at it")
    t:eq(marked({}), false, "it's somewhere else")
    t:eq(marked({ anywhere = true }), true, "anywhere")
    t:eq(marked({ anywhere = true, blockedBy = "you're too low" }), false, "locked")
    t:eq(marked({ blockedBy = "no place on the map", inBags = true }), true, "locked only for having no place, and it's in your bags")
    t:eq(marked({ anywhere = true, deps = { "buy:2" } }), true, "what it waited for is done")
    t:eq(marked({ anywhere = true, deps = { "buy:2" } }, { beside = { { key = "buy:2", text = "Buy it", points = {} } } }), false, "it waits for another step")
end)

ns:Register("test", "use now: a recipe you know or can't learn yet isn't, nor one you chose to sell or bank", function(t)
    local X = ns.actions
    local function skill(prof) return prof == "Cooking" and 60 or nil end
    local function can(lines, red) return X.CanLearn(lines, red, 9, skill) end
    local known = ITEM_SPELL_KNOWN or "Already known"
    local function needs(n) return string.format(ITEM_MIN_SKILL or "Requires %s (%d)", "Cooking", n) end
    t:eq(can({ "Recipe: Brilliant Smallfish", needs(1) }), true, "yours to learn")
    t:eq((can({ "Recipe: Brilliant Smallfish", known })), false, "you know it")
    t:eq((can({ "Recipe: Mithril Head Trout", needs(175) })), false, "your skill is too low")
    t:eq((X.CanLearn({ "Linen Cloth", "Crafting Reagent" }, nil, 7, skill)), false, "cloth teaches nothing")
    t:eq(select(2, X.CanLearn({ "Linen Cloth" }, nil, 7, skill)), nil, "and needs no reason")
    local learn = { { id = RECIPE, name = "Recipe" } }
    world({ [RECIPE] = 1 }, { learn = learn }, function(on)
        t:ok(on(RECIPE, KEEP) ~= nil, "one to learn")
        t:eq(on(RECIPE, { action = "sell" }), nil, "yours to sell: it keeps the coin")
        t:eq(on(RECIPE, { action = "keep", destroy = true }), nil, "yours to destroy")
    end)
    world({ [RECIPE] = 1 }, { learn = learn, banked = { [RECIPE] = true } }, function(on) t:eq(on(RECIPE, KEEP), nil, "you chose the bank for it") end)
end)

ns:Register("test", "use now: Flow Banker leaves it in your bags, unless you chose the bank for it", function(t)
    local K, B = ns.banker, ns.bagIcons
    world({ [RECIPE] = 1, [FISHING] = 1 }, { learn = { { id = RECIPE, name = "Recipe" } },
        beside = { { key = "train:Fishing", text = "Read it", anywhere = true, useItem = FISHING, points = {} } } }, function(on, UN)
        UN.Forget()
        local needed = K.Needed()
        t:ok(needed[RECIPE] and needed[FISHING], "both stay with you")
        local row = { id = RECIPE, action = "keep" }
        local goes, why = K.Banks(row, needed, {})
        t:ok(goes == false and why == "you can learn what it teaches now", "and Flow Banker says why: " .. tostring(why))
        t:eq((K.Banks(row, needed, { [RECIPE] = "bank" })), true, "your own choice stands")
        t:eq(B.ToBank(FISHING, { [FISHING] = true }, on(FISHING, KEEP)), false, "no bank icon beside the (o)")
        t:eq(B.ToBank(FISHING, { [FISHING] = true }, nil), true, "without it, there is")
    end)
end)

ns:Register("test", "use now: the (o) in the corner, the tooltip's line and the diagnostics' line", function(t)
    local UN, B = ns.useNow, ns.bagIcons
    local step = ns:Get("bagMark", "step")
    t:ok(step.wants({ focus = true, v = KEEP }) and not step.wants({ focus = false, v = KEEP }), "the mark goes by it")
    t:eq(UN.TipWords(nil, "for Fishing"), nil, "no mark, no line")
    t:eq(UN.TipWords({ why = "learn" }, "for Fishing"), "Use it now: right-click it to learn what it teaches.", "something to learn")
    t:eq(UN.TipWords({ why = "route", goal = { text = "Read Expert Fishing" } }, "for Fishing"), "Use it now, for your step: Read Expert Fishing", "a step's")
    t:eq(UN.TipWords({ why = "learn" }, "learn it now (right-click it)"), nil, "Flow's own line says it already")
    with(B, "lastUse", nil, function()
        t:ok(B.UseChanged("1,2") and not B.UseChanged("1,2") and B.UseChanged("1"), "the slots are painted when the set changes, not each look")
    end)
    world({ [RECIPE] = 1, [COOKING] = 1 }, { learn = { { id = RECIPE, name = "Recipe" } } }, function()
        with(ns.actions, "notNow", { [COOKING] = "you know it already" }, function()
            with(ns.disposition, "DecideId", function() return KEEP end, function()
                UN.Forget()
                local l = UN.Lines()[1]
                t:ok(l:find("[" .. RECIPE .. "] (you can learn it now)", 1, true) ~= nil, "what has it, and why: " .. l)
                t:ok(l:find("[" .. COOKING .. "] (you know it already)", 1, true) ~= nil, "what hasn't, and why")
            end)
        end)
    end)
end)

ns:Register("test", "use now: the key offers a book no sooner than before, and never one the game won't let you read", function(t)
    local use, learn = ns:Get("action", "bag:use"), ns:Get("action", "bag:learn")
    t:ok(learn.order < use.order, "what you can learn was offered first already")
    with(ns.api, "Count", function() return 1 end, function()
        local recipe = use.get({ goal = { useItem = RECIPE, text = "Learn it" } })
        t:ok(recipe and recipe.item == "item:" .. RECIPE, "a recipe's step, as before")
        with(ns.api, "IsUsableItem", function() return false end, function()
            t:eq(use.get({ goal = { useItem = FISHING, reads = true, text = "Read it" } }), nil, "a book you can't read yet: nothing")
        end)
        with(ns.api, "IsUsableItem", function() return true end, function()
            t:ok(use.get({ goal = { useItem = FISHING, reads = true, text = "Read it" } }) ~= nil, "one you can: yes")
        end)
    end)
end)
