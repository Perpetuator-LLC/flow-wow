-- What comes first for a craft, and the one bank visit for all of them (Crafting/CraftFirst.lua, CraftBank.lua), 26.53.107.
--
-- "Flow's telling me to cook 3 goblin deviled clams, but they're in my bank. But most of my quests are telling me go down
-- to Booty Bay, so it should just tell me to go to Booty Bay, get them out of the bank, and then do it."
local _, ns = ...
local function with(...) return ns.tests.With(...) end

local CLAM, EGG, CLOTH, BAR, STONE = 5504, 3685, 4338, 3575, 2838
local NAMES = { [CLAM] = "Tangy Clam Meat", [EGG] = "Raptor Egg", [CLOTH] = "Mageweave Cloth", [BAR] = "Iron Bar", [STONE] = "Heavy Stone" }
local CONT = 987
local function at(x, y) return { cont = CONT, wx = x, wy = y } end

-- A made-up character: what its bags and bank hold, and where the banks are ({ point... }). The bank visit starts and ends
-- with none planned; yours is put aside for the whole test and put back after it (CraftBank.lua's testAside).
local function as(o, fn)
    local CB = ns.craftBank
    local bank = { points = o.banks or { at(0, 5000) }, names = { "A Banker" }, town = o.town or "Testport" }
    with(CB, "BagsOf", function(id) return (o.bags or {})[id] or 0 end, function()
        with(CB, "BankOf", function(id) return (o.bank or {})[id] or 0 end, function()
            with(CB, "ItemName", function(id) return NAMES[id] end, function()
                with(CB, "Bank", function() return bank end, function()
                    with(CB, "Ask", function()
                        return { bank = CB.BankOf, bags = CB.BagsOf, nameOf = CB.ItemName, stack = function() return 20 end, free = o.free or 10 }
                    end, function()
                        with(ns.craftFirst, "TownAt", function(pt) return pt and (pt.town or bank.town) end, fn)
                    end)
                end)
            end)
        end)
    end)
    CB.step, CB.town, CB.planned, CB.short = nil, nil, nil, {}
end
-- The cook for Well Fed, on the route by its own tick, at a campfire where you stand.
local function wellFed(over)
    local g = { key = "xpbonus:cook:Goblin Deviled Clams", kind = "craft", provider = "xpbonus", routeKind = "xpBonuses", prof = "Cooking", optional = true, weight = 0.5,
        detour = 945, station = "fire", anywhere = true, points = { at(0, 0) }, reagents = { [CLAM] = 1 }, makeCount = 3, planned = 3,
        recipe = "Goblin Deviled Clams", text = "Cook 3 Goblin Deviled Clams (Well Fed)" }
    for k, v in pairs(over or {}) do g[k] = v end
    return g
end
-- A craft of the skill plan, with what it takes out of the bank.
local function planned(recipe, id, n, over)
    local g = { key = "craft:Cooking:" .. recipe, kind = "craft", provider = "skillplan", routeKind = "professions", prof = "Cooking", optional = true, weight = 0.5,
        station = "fire", anywhere = true, points = { at(0, 0) }, reagents = { [id] = 1 }, makeCount = n, planned = n, recipe = recipe, stocked = true,
        text = "Make " .. n .. " x " .. recipe, bankTakes = { [id] = n }, deps = { "bank:Cooking" } }
    for k, v in pairs(over or {}) do g[k] = v end
    return g
end
local function planBank(fetch)
    return { key = "bank:Cooking", kind = "merchant", provider = "skillplan", routeKind = "professions", optional = true, weight = 0.5, fetch = fetch, craftFetch = true,
        points = { at(0, 5000) }, text = "Get from your bank" }
end
local function find(list, key) for i, g in ipairs(list) do if g.key == key then return g, i end end end
local function planOf(goals, from)
    local p = ns.planner:Plan(from or at(0, 0), goals, {})
    local keys = {}
    for i, s in ipairs(p or {}) do keys[i] = s.goal.key end
    return table.concat(keys, " "), p
end
local BANK, COOK, OMELET = "bank:crafts", "xpbonus:cook:Goblin Deviled Clams", "craft:Cooking:Curiously Tasty Omelet"

ns:Register("test", "craft first: made now, or what comes first, in one way for every craft", function(t)
    local CF = ns.craftFirst
    local function words(g, bags, bank)
        local st = CF.Of(g, function(id) return bags[id] or 0 end, function(id) return bank[id] or 0 end)
        return st.state, st.now, st.state ~= "now" and CF.FirstWords(g, st, "Booty Bay", function(id) return NAMES[id] end) or nil
    end
    local clams = wellFed()
    local state, now, said = words(clams, {}, { [CLAM] = 3 })
    t:ok(state == "bank" and now == 0, "the clams in the bank: the bank first")
    t:eq(said, "Bank in Booty Bay: take out 3 Tangy Clam Meat, then cook 3 Goblin Deviled Clams", "said so")
    state, now = words(clams, { [CLAM] = 3 }, { [CLAM] = 9 })
    t:ok(state == "now" and now == 3, "in your bags: now")
    state, now, said = words(clams, { [CLAM] = 1 }, { [CLAM] = 8 })
    t:ok(state == "bank" and now == 1, "one in your bags: one can be made")
    t:eq(said, "Bank in Booty Bay: take out 2 Tangy Clam Meat, then cook 3 Goblin Deviled Clams", "and the other two come out")
    state, now, said = words(clams, {}, { [CLAM] = 1 })
    t:ok(state == "get" and now == 0, "not enough anywhere")
    t:eq(said, "Get 2 Tangy Clam Meat first, then cook 3 Goblin Deviled Clams", "what's missing")
    -- At an anvil, two materials.
    local axe = { kind = "craft", recipe = "Big Iron Axe", station = "anvil", makeCount = 2, reagents = { [BAR] = 4, [STONE] = 1 } }
    state, now, said = words(axe, { [BAR] = 8 }, { [STONE] = 5 })
    t:ok(state == "bank" and now == 0, "the bars are in your bags, the stone isn't")
    t:eq(said, "Bank in Booty Bay: take out 2 Heavy Stone, then make 2 Big Iron Axe", "an anvil's craft is made")
    t:eq(CF.Do({ recipe = "Smelt Copper", makeCount = 6 }), "smelt 6 Copper", "ore is smelted")
    t:eq(CF.BankWords(nil, { "1 a", "2 b", "3 c" }, { "cook 1 x", "make 2 y", "make 3 z" }), "Bank: take out 1 a, 2 b and 1 more, then cook 1 x, make 2 y and 1 more", "many: two named")
    t:eq(CF.Of({ kind = "craft", recipe = "x" }), nil, "materials not known: no answer")
end)

ns:Register("test", "craft first: the clams the Cooking plan takes out too are one bank visit, before both cooks", function(t)
    local CB = ns.craftBank
    as({ bank = { [CLAM] = 3, [EGG] = 40 } }, function()
        local cook, clams, omelet = wellFed(), planned("Goblin Deviled Clams", CLAM, 3), planned("Curiously Tasty Omelet", EGG, 32)
        local list = { clams, omelet, planBank({ [CLAM] = 3, [EGG] = 32 }), cook }
        t:eq(CB.Apply(list), 1, "one bank step")
        t:eq(find(list, "bank:Cooking"), nil, "in place of the plan's own")
        local s = find(list, BANK)
        t:ok(s.fetch[CLAM] == 3 and s.fetch[EGG] == 32, "3 clams, not 6, and the 32 eggs")
        t:eq(s.text, "Bank in Testport: take out 3 Tangy Clam Meat and 32 Raptor Egg, then cook 3 Goblin Deviled Clams and 32 Curiously Tasty Omelet", "what it says")
        for _, g in ipairs({ cook, clams, omelet }) do
            t:ok(#g.deps == 1 and g.deps[1] == BANK, g.key .. " waits for it")
            t:ok(not g.anywhere and g.points[1].wy == 5000, "and is cooked there, not back where you stand")
        end
        t:eq(ns.craftFirst.Text(cook):sub(1, 47), "Bank in Testport: take out 3 Tangy Clam Meat, t", "the cook says the bank first")
        -- Flow Banker's Withdraw is that list.
        local prof = CB.ForBanker(ns.banker.ProfFetchBy({ clams, omelet, planBank({ [CLAM] = 3, [EGG] = 32 }) }))
        t:ok(prof[CLAM].n == 3 and prof[EGG].n == 32, "Withdraw lists the same")
        -- The same steps handed back at the next look: the same answer.
        t:eq(CB.Apply(list), 1, "looked at again: one step")
        t:ok(#cook.deps == 1 and s.fetch[CLAM] == 3, "and nothing twice")
        for i = #list, 1, -1 do if list[i].key == BANK then table.remove(list, i) end end
    end)
    -- Once you hold them.
    as({ bags = { [CLAM] = 3 } }, function()
        local cook = wellFed()
        local list = { cook }
        t:eq(CB.Apply(list), 0, "in your bags: no bank step")
        t:ok(cook.anywhere and not cook.deps and ns.craftFirst.Text(cook) == cook.text, "cook it where you are")
    end)
end)

ns:Register("test", "craft first: a bank you pass is used with professions beside the route, and never leads it there", function(t)
    local CB, N = ns.craftBank, ns.nav
    local function route(hand, banks, beside)
        local out, steps, said
        as({ bank = { [EGG] = 40 }, banks = banks }, function()
            local list = { { key = "9001:done", text = "Hand in", points = { hand } }, { key = "9002:1", text = "Kill", points = { at(0, 600) } }, planned("Curiously Tasty Omelet", EGG, 32) }
            CB.Apply(list)
            CB.Settled(list)
            local quest, prof = N.SplitProfessions(list, beside ~= false)
            if #prof > 0 then CB.Split(quest, prof, false) end
            out, steps = planOf(quest)
            CB.AfterPlan(steps)
            said = find(quest, BANK)
            if beside ~= false then
                t:ok(find(prof, BANK) and find(prof, OMELET) and not find(quest, OMELET), "beside the route: the bank, then the omelet")
                t:eq((planOf(prof)), BANK .. " " .. OMELET, "in that order")
            end
        end)
        return out, said
    end
    local far = at(9000, 9000)
    far.town = "Elsewhere"
    local near = at(40, 5000)
    near.town = "Booty Bay"
    local keys, s = route(at(0, 5000), { far, near })
    t:ok(keys == "9002:1 9001:done " .. BANK or keys == "9002:1 " .. BANK .. " 9001:done", "hand in where a bank is: one step there: " .. keys)
    t:ok(s.text:find("Bank in Booty Bay: take out 32 Raptor Egg", 1, true), "and it's that town's bank: " .. s.text)
    t:eq(route(at(0, 5000), { far, at(1500, 5000) }), "9002:1 9001:done", "a bank out of the way: not for this")
    t:eq(ns.whyOff.Words({ code = "detour", yards = 250 }, { bank = true }), "it waits for the next town you pass with a bank (now more than 250 yd out of your way)", "and it says so")
    keys = route(at(0, 5000), { near }, false)
    t:ok(keys:find(BANK .. ".*" .. OMELET), "profession steps on the route: the bank, and the omelet after it: " .. keys)
end)

ns:Register("test", "craft first: a craft never stands on the route without the bank it waits for", function(t)
    local CB = ns.craftBank
    as({ bank = { [CLAM] = 3 }, banks = { at(0, 9000) } }, function()
        local cook = wellFed({ station = "fire", anywhere = false, points = { at(0, 300) }, detour = 945 })
        local list = { { key = "9001:done", text = "Hand in", points = { at(0, 1000) } }, cook }
        CB.Apply(list)
        t:eq((planOf(list)), "9001:done", "the bank is far off: neither")
        cook.anywhere = true
        CB.Apply(list)
        t:eq((planOf(list)), "9001:done", "nor with the fire beside the bank: the cook doesn't make the bank look free")
        -- A step that has to be done keeps its bank.
        cook.optional = nil
        t:eq(CB.Apply(list), 1, "looked at again")
        find(list, BANK).optional = true
        t:ok((planOf(list)):find(BANK .. " " .. COOK, 1, true), "one you have to do brings its bank, however far")
    end)
    -- The one craft left off (hidden, another kind) takes its things off the list; with none left, no visit.
    as({ bank = { [CLAM] = 3, [EGG] = 40 } }, function()
        local list = { wellFed(), planned("Curiously Tasty Omelet", EGG, 32) }
        CB.Apply(list)
        table.remove(list, 1)
        CB.Settled(list)
        local s = find(list, BANK)
        t:ok(s.fetch[CLAM] == nil and s.fetch[EGG] == 32 and not s.text:find("Clam", 1, true), "the clams stay in: " .. s.text)
        table.remove(list, 1)
        CB.Settled(list)
        t:ok(#list == 0 and CB.step == nil, "no craft left: no bank step")
    end)
    as({ bank = {} }, function()
        local cook = wellFed()
        t:eq(CB.Apply({ cook }), 0, "nothing in the bank either")
        t:eq(cook.blockedBy, "needs 3 more Tangy Clam Meat", "locked, not named as something to cook")
    end)
end)

ns:Register("test", "craft first: only what you can use comes out, and what your bags have room for", function(t)
    local CB = ns.craftBank
    local function visit(o, list)
        local s
        as(o, function() CB.Apply(list); s = find(list, BANK) end)
        return s
    end
    local function bandage(over)
        local g = planned("Mageweave Bandage", CLOTH, 7, { prof = "First Aid", key = "craft:First Aid:Mageweave Bandage", station = false })
        for k, v in pairs(over or {}) do g[k] = v end
        return g
    end
    local book = { key = "buy:16113", kind = "merchant", text = "Buy the manual", points = { at(0, 5000) } }
    local bank = { [CLOTH] = 9, [EGG] = 40, [CLAM] = 3 }
    t:eq(visit({ bank = bank }, { bandage({ blockedBy = "buy the manual first" }) }), nil, "the manual not learned: the cloth stays in")
    local s = visit({ bank = bank }, { book, bandage({ blockedBy = "buy the manual first", byTrip = book.key }) })
    t:eq(s and s.fetch[CLOTH], 7, "the manual is bought on the same trip: the cloth comes out")
    book.blockedBy = "Flow doesn't know who sells it"
    t:eq(visit({ bank = bank }, { book, bandage({ blockedBy = "buy the manual first", byTrip = book.key }) }), nil, "nobody known to sell it: it stays in")
    -- Room.
    s = visit({ bank = bank, free = 2 }, { planned("Goblin Deviled Clams", CLAM, 3), planned("Curiously Tasty Omelet", EGG, 32) })
    t:ok(s.fetch[CLAM] == 3 and s.fetch[EGG] == 20 and s.noRoom[EGG] == 12, "two free slots: the clams and one stack of eggs")
    t:ok(table.concat(s.details, " "):find("12 Raptor Egg more stay there", 1, true), "and it says what stays")
    t:ok(s.text:find("20 Raptor Egg, then cook 3 Goblin Deviled Clams and 20 Curiously Tasty Omelet", 1, true), "and as many as that makes: " .. s.text)
    s = visit({ bank = bank, free = 0, bags = { [EGG] = 15 } }, { planned("Curiously Tasty Omelet", EGG, 32) })
    t:eq(s.fetch[EGG], 5, "full bags: what a stack you carry still takes")
    s = visit({ bank = bank, free = 0 }, { planned("Curiously Tasty Omelet", EGG, 32) })
    t:ok(s.blockedBy and s.blockedBy:find("bags are full", 1, true), "no room at all: locked, and says so")
end)

ns:Register("test", "craft first: two dishes that want the same few clams: the first cooks them, the other isn't a step", function(t)
    local CB = ns.craftBank
    local STEW = "Clam Stew"
    as({ bank = { [CLAM] = 3 } }, function()
        local list = { planned(STEW, CLAM, 3), planBank({ [CLAM] = 3 }), wellFed() }
        local cook = list[3]
        CB.Apply(list)
        t:eq(find(list, BANK).text, "Bank in Testport: take out 3 Tangy Clam Meat, then cook 3 Clam Stew", "the stew's")
        t:eq(cook.blockedBy, "your Tangy Clam Meat goes to Clam Stew", "the other waits, and says why")
        t:ok(not find(list, BANK).serves[cook.key], "the visit isn't for it")
        CB.Apply(list)
        t:eq(cook.blockedBy, "your Tangy Clam Meat goes to Clam Stew", "the same at the next look")
    end)
    as({ bank = { [CLAM] = 5 } }, function()
        local list = { planned(STEW, CLAM, 3), wellFed() }
        CB.Apply(list)
        t:eq(find(list, BANK).text, "Bank in Testport: take out 5 Tangy Clam Meat, then cook 3 Clam Stew and 2 Goblin Deviled Clams", "enough for some of it: that many")
    end)
    -- The same dish wanted by two, one of them more of it: the larger count, once.
    as({ bank = { [EGG] = 44 } }, function()
        local list = { planned("Curiously Tasty Omelet", EGG, 32), planBank({ [EGG] = 32 }),
            wellFed({ key = "xpbonus:cook:Curiously Tasty Omelet", recipe = "Curiously Tasty Omelet", reagents = { [EGG] = 1 }, makeCount = 44 }) }
        CB.Apply(list)
        t:eq(find(list, BANK).text, "Bank in Testport: take out 44 Raptor Egg, then cook 44 Curiously Tasty Omelet", "44 eggs of 44")
    end)
end)

ns:Register("test", "craft first: the Well Fed cook that led the route goes behind its bank, though it was the step you were on", function(t)
    as({ bank = { [CLAM] = 3 }, banks = { at(0, 5000) } }, function()
        -- As in the save of 30 Dec: the plan's bank step takes the same 3 clams, the fire is 86 yd off, the cook was first.
        local list = { { key = "9001:done", text = "Hand in", points = { at(30, 5000) } }, { key = "9002:1", text = "Kill", points = { at(0, 900) } },
            planned("Goblin Deviled Clams", CLAM, 3), planBank({ [CLAM] = 3 }), wellFed({ anywhere = false, points = { at(0, 86) } }) }
        ns.craftBank.Apply(list)
        ns.craftBank.Settled(list)
        local quest, prof = ns.nav.SplitProfessions(list, true)
        ns.craftBank.Split(quest, prof, false)
        local p = ns.planner:Plan(at(0, 0), quest, { keep = COOK })
        local keys, where = {}, {}
        for i, s in ipairs(p) do keys[i] = s.goal.key; where[s.goal.key] = i end
        local said = table.concat(keys, " ")
        t:eq(keys[1], "9002:1", "the quests on the way first: " .. said)
        t:ok(not where[COOK] or where[BANK] and where[BANK] < where[COOK], "the cook never before the bank: " .. said)
    end)
end)

ns:Register("test", "craft first: a name the game hadn't loaded is said once it has, on the step and on a pick of it", function(t)
    local SP, F, id = ns.skillPlan, ns.focus, 99991234
    local name, asked
    with(ns.api, "ItemInfo", function() return name end, function()
        with(ns.nav, "RequestCollect", function(why) asked = why end, function()
            t:eq(SP.ItemName(id), "item " .. id, "not loaded yet: its number")
            SP.ItemInfoArrived(id, true)
            t:eq(asked, "an item's info loaded (skill plan)", "it came: the steps are gathered again")
            name = "Raptor Egg"
            t:eq(SP.ItemName(id), "Raptor Egg", "with the name")
        end)
    end)
    SP._pendingItems[id] = nil
    local step = { key = BANK, text = "Bank: take out 12 item 3685" }
    with(ns.nav, "Goals", function() return { step } end, function()
        local pick = { key = BANK, title = step.text }
        with(ns.picks, "List", function() return { pick } end, function()
            step.text = "Bank: take out 12 Raptor Egg"
            t:eq(ns.picks.Titles()[1], step.text, "the pick is called what the step says now")
        end)
        t:eq(F.SaysNow(BANK), step.text, "and so is a line of your custom route")
        t:eq(F.SaysNow("bank:gone"), nil, "one that isn't there keeps its name")
    end)
end)

-- The skill plan itself: First Aid at 212 with the cloth in the bank, the manual known or not.
ns:Register("test", "craft first: the skill plan leaves the cloth in the bank until the bandage can be learned", function(t)
    local SP, A = ns.skillPlan, ns.api
    local at_ = { map = 1434, cont = CONT, wx = 0, wy = 0 }
    local function cloth(known, seller)
        local out = {}
        with(A, "Skill", function() return 212, 225, false end, function()
        with(A, "Count", function() return 0 end, function()
        with(ns.recipes, "Known", function() return known, nil end, function()
        with(SP, "BankCount", function(id) return id == CLOTH and 9 or 0 end, function()
        with(SP, "BankerPoints", function() return { at_ }, { "A Banker" } end, function()
        with(SP, "SameTrip", function(goal) return seller and goal ~= nil and goal.key == "buy:16113" end, function()
            SP._plan("First Aid", { target = 225, optional = true }, out)
        end) end) end) end) end) end)
        local g = find(out, "craft:First Aid:Mageweave Bandage")
        return g, find(out, "bank:First Aid")
    end
    local g, bank = cloth({ ["Mageweave Bandage"] = { diff = "medium", reagents = { [CLOTH] = 1 } } })
    t:ok(g and g.bankTakes and g.bankTakes[CLOTH] == 9 and bank and bank.craftFetch, "you know it: the 9 cloth come out")
    g, bank = cloth({})
    t:ok(not (g and g.bankTakes) and bank == nil, "you don't: they stay in, and there's no bank step")
    g = cloth({}, true)
    t:ok(g and g.byTrip == "buy:16113" and g.bankTakes and g.bankTakes[CLOTH] == 9, "its manual is sold beside the bank: they come out on that trip")
end)

ns:Register("test", "craft first: the bank step appearing doesn't turn you from the step you're walking to", function(t)
    local CB, RW = ns.craftBank, ns.routeWatch
    as({ bank = { [EGG] = 40 }, banks = { at(0, -120) } }, function()
        local a, b = { key = "9001:1", text = "Kill", points = { at(0, 700) } }, { key = "9002:1", text = "Loot", points = { at(300, 900) } }
        local prof = { planned("Curiously Tasty Omelet", EGG, 32) }
        CB.Apply(prof)
        local quest = { a, b, table.remove(prof, (select(2, find(prof, BANK)))) }
        CB.Split(quest, prof, false)
        local p = ns.planner:Plan(at(0, 400), quest, { keep = a.key })
        t:eq(p[1].goal.key, a.key, "the bank is behind you: on to the step you were going to")
    end)
    local s = { key = BANK, before = COOK, serves = { [COOK] = true, [OMELET] = true } }
    t:ok(RW.WayTo({ s }, BANK, OMELET) and RW.WayTo({ s }, BANK, COOK) and not RW.WayTo({ s }, BANK, "9001:1"), "but for a craft it's for it is the way there")
end)

ns:Register("test", "click: craft first: the professions' line, its menu, the tab and the key name the bank, never the cook", function(t)
    local N, CF, X = ns.nav, ns.craftFirst, ns.actions
    as({ bank = { [CLAM] = 3 } }, function()
        local cook = wellFed()
        ns.craftBank.Apply({ cook })
        ns.craftBank.town = "Testport"
        local WORDS = "Bank in Testport: take out 3 Tangy Clam Meat, then cook 3 Goblin Deviled Clams"
        t:eq(CF.Text(cook), WORDS, "the words")
        t:ok(ns.routeTracker.ProfLine({ goal = cook, d = 10 }):find(WORDS, 1, true), "the Flow Tracker's line")
        t:eq(ns.stepSay.At(cook, cook.points[1], "x"), WORDS, "the arrow at the fire")
        local got
        with(ns.menu, "Open", function(_, _, items) got = items or got end, function()
            t:eq(ns.stepMenu.Items(cook, {})[1].text, WORDS, "its menu's title")
        end)
        with(ns.profDrawer, "StepTarget", function() return { goal = cook, kind = "stop" } end, function()
            t:eq(ns.profDrawer.Tabs()[1].name, WORDS, "the drawer's tab")
        end)
        local here = { goal = wellFed({ blockedBy = nil }), at = true }
        for _, key in ipairs({ "craft:fire", "craft:open", "craft:make" }) do
            t:eq(ns:Get("action", key).get(here), nil, key .. ": the key offers nothing to cook with")
        end
        t:eq(ns.craftHint.FirstWords(cook, 3, { { id = CLAM, take = { bank = 3, short = 0, smelt = 0 } } }, "Booty Bay"),
            "Bank in Booty Bay: take out 3 " .. ns.craftHint._itemName(CLAM) .. ", then cook 3 Goblin Deviled Clams", "beside the Cooking window")
    end)
    t:ok(N and X, "loaded")
end)

ns:Register("test", "places: a bank and an auctioneer opened on one visit both stand there", function(t)
    local SW = ns.serviceSwap
    local function e(at_, s, n) return { t = at_, s = s, n = n } end
    t:ok(SW.Together({ e(1000, "bank", "Viz"), e(1060, "auction", "Grix") }, "Viz"), "a minute apart: side by side")
    t:ok(not SW.Together({ e(1000, "bank", "Viz"), e(9000, "auction", "Grix") }, "Viz"), "hours apart: one or the other")
    t:ok(not SW.Together({ e(1000, "bank", "Swap"), e(1060, "auction", "Swap") }, "Swap"), "one NPC that's both by turns: not")
    local store = { [SW.SpotKey(1, 0.5, 0.5)] = { e(1, "bank", "a") }, [SW.SpotKey(1, 0.505, 0.5)] = { e(2, "auction", "b") }, [SW.SpotKey(1, 0.9, 0.9)] = { e(3, "bank", "c") } }
    t:eq(#SW.LogNear(store, 1, 0.5, 0.5), 2, "what opened round the spot, not across the town")
end)
