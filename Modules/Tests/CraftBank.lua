-- Self-tests for craft steps whose materials lie in the bank (26.51.28, Crafting/CraftBank.lua) and for the
-- XP-bonus food's worth-the-trip rule (Nav/XpBonuses.lua XB.Worth, Planner.lua goal.detour / goal.helps).
-- Same harness as Modules/Tests.lua. Everything here is pure: tables passed in, no game function stood in
-- for, no saved data changed.
--
-- The case: "Cook 1 Brilliant Smallfish (Well Fed ...)" was the route's first step, and the one Raw Brilliant
-- Smallfish was in the bank (0 in your bags, 1 in your bank). Nothing took it out.

local _, ns = ...

local FISH, SPICE = 6291, 2678
local NAMES = { [FISH] = "Raw Brilliant Smallfish", [SPICE] = "Mild Spices" }
local function nameOf(id) return NAMES[id] or ("item " .. id) end
local function counts(t) return function(id) return t[id] or 0 end end
local BANK = { points = { { map = 1456, x = 0.47, y = 0.58 } }, names = { "A Banker" }, note = "Your bank as Flow last saw it (open it to update)." }

local function cook(over)
    local g = { key = "xpbonus:cook:Brilliant Smallfish", kind = "craft", provider = "xpbonus", optional = true, weight = 0.5,
                reagents = { [FISH] = 1 }, makeCount = 1, planned = 1, recipe = "Brilliant Smallfish", title = "Well Fed",
                text = "Cook 1 Brilliant Smallfish (Well Fed: about +5% XP from kills)", details = {} }
    for k, v in pairs(over or {}) do g[k] = v end
    return g
end
local function has(list, x) for _, v in ipairs(list or {}) do if v == x then return true end end return false end

ns:Register("test", "craft bank: a craft whose material is only in your bank gets a bank step before it", function(t)
    local CB = ns.craftBank
    local g = cook()
    local list = { g }
    local added = CB.Plan(list, CB.Stock(counts({}), counts({ [FISH] = 1 })), BANK, nameOf)
    t:eq(#added, 1, "one bank step")
    local s = added[1]
    if not s then return end
    t:eq(s.key, "bank:xpbonus:cook:Brilliant Smallfish", "its key names the craft it's for")
    t:eq(s.text, "Bank: take out 1 Raw Brilliant Smallfish, then make 1 Brilliant Smallfish", "what it says")
    t:eq(s.fetch and s.fetch[FISH], 1, "the count Flow Banker's Withdraw reads")
    t:ok(has(g.deps, s.key), "the craft waits for it")
    t:eq(s.before, g.key, "and it's the way to the craft (a promise to the craft is kept by going to the bank first)")
    t:eq(s.helps, g.key, "weighed with the craft")
    t:eq(s.optional, true, "an optional craft's bank step is optional too")
    t:eq(s.provider, "xpbonus", "filed with the craft's own kind")
    t:eq(s.npcs and s.npcs[1], "A Banker", "at the bankers you've used")
    t:eq(ns.nav.KindOf(s, 30), ns.xpBonus.KIND, "under the craft's route choice")
    -- The existing bank machinery reads it as a bank step.
    t:eq(ns.serviceSwap.ServiceOf(s), "bank", "\"Not here: use another\" knows it's a bank")
    local fetched, n = ns.banker.FetchBy({ s })
    t:ok(fetched[FISH] ~= nil and n[FISH] == 1, "Flow Banker takes out 1, and won't put it back")
    t:eq(ns.banker.NeededBy({ s })[FISH], true, "and counts it as needed")
    -- A promise to the craft isn't broken by the bank going first.
    local RW = ns.routeWatch
    t:ok(RW.WayTo({ s, g }, s.key, g.key), "the bank step is the way to the craft")
    t:eq(RW.Broken({ onRoute = true, progress = 900, onTheWay = RW.WayTo({ s, g }, s.key, g.key) }), false, "going to the bank first breaks no promise")
    -- Applied twice (a second look at the same list): no second step.
    t:eq(#CB.Plan(list, CB.Stock(counts({}), counts({ [FISH] = 1 })), BANK, nameOf), 0, "already waits for its bank step: none added")
    -- The step a skill plan made itself, and one that's locked, are left be.
    t:eq(#CB.Plan({ cook({ deps = { "bank:Cooking" } }) }, CB.Stock(counts({}), counts({ [FISH] = 1 })), BANK, nameOf), 0, "waits for the skill plan's bank step: none")
    t:eq(#CB.Plan({ cook({ stocked = true }) }, CB.Stock(counts({}), counts({ [FISH] = 1 })), BANK, nameOf), 0, "a plan that set bags and bank against its steps: none")
    t:eq(#CB.Plan({ cook({ blockedBy = "needs a cooking fire" }) }, CB.Stock(counts({}), counts({ [FISH] = 1 })), BANK, nameOf), 0, "a locked craft: none")
end)

ns:Register("test", "craft bank: with the material in your bags, no bank step; shared and partial counts", function(t)
    local CB = ns.craftBank
    local g = cook()
    t:eq(#CB.Plan({ g }, CB.Stock(counts({ [FISH] = 1 }), counts({ [FISH] = 5 })), BANK, nameOf), 0, "in your bags: no bank step")
    t:eq(g.deps, nil, "and the craft waits for nothing")
    -- Part from the bags, part from the bank.
    local stew = cook({ key = "craft:x", reagents = { [FISH] = 2 }, makeCount = 2, recipe = "Fish Stew" })
    stew.optional = nil
    local added = CB.Plan({ stew }, CB.Stock(counts({ [FISH] = 1 }), counts({ [FISH] = 9 })), BANK, nameOf)
    t:eq(added[1] and added[1].fetch[FISH], 3, "needs 4, 1 in your bags: takes 3 out")
    t:eq(added[1] and added[1].optional, nil, "a craft on the route for good: its bank step too")
    -- Two crafts share the fish: the first gets the bags', the second the bank's.
    local a, b = cook({ key = "craft:a" }), cook({ key = "craft:b" })
    added = CB.Plan({ a, b }, CB.Stock(counts({ [FISH] = 1 }), counts({ [FISH] = 1 })), BANK, nameOf)
    t:eq(#added, 1, "one fish in the bags, one in the bank: one bank step")
    t:eq(added[1] and added[1].before, "craft:b", "for the craft the bags don't cover")
    -- What another step already takes out isn't there twice.
    local other = { key = "bank:Cooking", kind = "merchant", fetch = { [FISH] = 1 } }
    added = CB.Plan({ other, cook() }, CB.Stock(counts({}), counts({ [FISH] = 1 })), BANK, nameOf)
    t:eq(#added, 0, "the bank's one fish is already taken out by another step: nothing to fetch for this one")
    -- (26.53.107) But a profession plan's own bank step is the same visit, and takes nothing from this craft.
    other.craftFetch = true
    added = CB.Plan({ other, cook() }, CB.Stock(counts({}), counts({ [FISH] = 1 })), BANK, nameOf)
    t:eq(#added, 1, "a profession plan's bank step: this craft waits for the bank too")
    -- Nothing anywhere: not something to do.
    local none = cook()
    t:eq(#CB.Plan({ none }, CB.Stock(counts({}), counts({})), BANK, nameOf), 0, "in neither: no bank step")
    t:eq(none.blockedBy, "needs 1 more Raw Brilliant Smallfish", "and the craft is locked with what's missing")
    -- No banker known: both wait, and say why.
    local c = cook()
    added = CB.Plan({ c }, CB.Stock(counts({}), counts({ [FISH] = 1 })), { points = {} }, nameOf)
    t:ok(added[1] and added[1].blockedBy ~= nil, "no bank known: the bank step is locked")
    t:ok(c.blockedBy and c.blockedBy:find("bank first", 1, true), "and the craft says it needs the bank first: " .. tostring(c.blockedBy))
end)

ns:Register("test", "craft bank: a step says where its materials are, never 'now' when the bank comes first", function(t)
    local CB = ns.craftBank
    local rows = { { id = FISH, need = 1, bags = 0, bank = 1, short = 0 } }
    t:eq(CB.CanWords(1, rows, nameOf), "can make 1 (the Raw Brilliant Smallfish is in your bank)", "all of it in the bank")
    t:eq(CB.CanWords(1, { { id = FISH, need = 1, bags = 1, bank = 0, short = 0 } }, nameOf), "can make 1", "all in your bags: nothing added")
    t:eq(CB.Where({ { id = SPICE, need = 5, bags = 2, bank = 3, short = 0 } }, nameOf), "3 of the 5 Mild Spices are in your bank", "part of it")
    t:eq(CB.Where({ { id = FISH, need = 4, bags = 0, bank = 4, short = 0 } }, nameOf), "the 4 Raw Brilliant Smallfish are in your bank", "several, all banked")
    local g = cook()
    CB.Plan({ g }, CB.Stock(counts({}), counts({ [FISH] = 1 })), BANK, nameOf)
    local first = g.details[1] or ""
    t:eq(first, "You can make 1 (the Raw Brilliant Smallfish is in your bank): take it out at the bank first, the step before this one.", "the craft's first line")
    t:ok(not first:lower():find("now", 1, true), "no 'now' while the bank comes first")
    -- The XP-bonus cook's own line says it too.
    local B, XB = ns.boons, ns.xpBonus
    local choice = { kind = "cook", count = 1, have = 0, recipe = { name = "Brilliant Smallfish", can = 1, reagents = { [FISH] = 1 },
                     where = "the Raw Brilliant Smallfish is in your bank" } }
    local cg = XB.CookGoal(choice, B.Effect("wellFed", {}, nil, nil), { { map = 1, x = 0.5, y = 0.5 } }, false)
    t:ok(cg and table.concat(cg.details, " "):find("materials for 1 Brilliant Smallfish (the Raw Brilliant Smallfish is in your bank)", 1, true),
        "the cook step names where the fish is")
end)

ns:Register("test", "xp bonuses: the food's trip must be worth the buff (both ways)", function(t)
    local B, XB, P, CB = ns.boons, ns.xpBonus, ns.planner, ns.craftBank
    local e = { pct = 5, on = "kills", secs = 900 }
    t:eq(XB.WorthSecs(1, e), 45, "one dish: 15 min x 5% = 45 seconds of XP")
    t:eq(XB.WorthYards(1, e), 315, "= 315 yd at 7 yd a second")
    t:eq(XB.WorthYards(5, e), 1575, "five dishes: five times that")
    t:eq(XB.WorthYards(3, nil), 0, "nothing known of the buff: worth no detour")
    local choice = { kind = "cook", count = 1, have = 0, recipe = { name = "Brilliant Smallfish", can = 1, reagents = { [FISH] = 1 } } }
    local cg = XB.CookGoal(choice, B.Effect("wellFed", {}, nil, nil), { { map = 1, x = 0.5, y = 0.5 } }, false)
    t:eq(cg.optional, true, "the cook step is optional")
    t:eq(cg.detour, 315, "worth at most 315 yd out of your way")
    t:ok(table.concat(cg.details, " "):find("45 seconds", 1, true), "and says why")
    local bg = XB.BuyGoal({ kind = "buy", count = 4, cost = 40, buy = { id = 1, name = "Bread", price = 10, from = "vendor" } },
        B.Effect("wellFed", {}, nil, nil), { { map = 1, x = 0.4, y = 0.4 } }, nil)
    t:eq(bg and bg.detour, 1260, "buying: the same rule, four dishes")
    t:eq(P.DetourOf({}), P.DetourOf(nil), "a step without its own: the usual limit")
    t:eq(P.DetourOf({ detour = 315 }), 315, "a step with its own: that")
    -- Real plans. You at 0,0; your next step 1000 yd north.
    local here = { cont = 1, wx = 0, wy = 0 }
    local function plan(cookAt, bankAt)
        local c = cook({ key = "xb:cook", detour = 315, points = { { cont = 1, wx = cookAt[1], wy = cookAt[2] } } })
        local goals = { { key = "a", text = "a", points = { { cont = 1, wx = 0, wy = 1000 } } }, c }
        if bankAt then
            local s = CB.Step(c, { { id = FISH, need = 1, bags = 0, bank = 1, short = 0 } },
                { points = { { cont = 1, wx = bankAt[1], wy = bankAt[2] } } }, nameOf)
            c.deps = { s.key }
            goals[#goals + 1] = s
        end
        local ok, p = pcall(P.Plan, P, here, goals, {})
        local keys = {}
        for _, en in ipairs(ok and p or {}) do keys[en.goal.key] = true end
        return ok, keys
    end
    local ok, keys = plan({ 20, 500 })
    t:ok(ok and keys["xb:cook"], "a fire on your way: the cook stays on the route")
    ok, keys = plan({ 2500, 500 })
    t:ok(ok and not keys["xb:cook"], "a fire far off your way: off the route (the trip is worth more than 45 seconds of XP)")
    ok, keys = plan({ 20, 520 }, { 10, 480 })
    t:ok(ok and keys["xb:cook"] and keys["bank:xb:cook"], "bank and fire on your way: both on the route")
    ok, keys = plan({ 2500, 500 }, { 10, 480 })
    t:ok(ok and not keys["xb:cook"] and not keys["bank:xb:cook"], "fire far off, bank on the way: both go (no bank visit for a dropped craft)")
    ok, keys = plan({ 20, 520 }, { 2500, 480 })
    t:ok(ok and not keys["xb:cook"] and not keys["bank:xb:cook"], "fire on the way, bank far off: the bank counts in the trip, both go")
end)
