-- Self-tests for what the route had you make or buy being kept (26.52.4, Items/RouteKeep.lua). Same harness as
-- Modules/Tests.lua. Everything here is pure: bags, steps and choices passed in, no game function stood in for,
-- no saved data changed (the remembered steps are a table of the test's own).
--
-- The case: "flow seller just sold my brilliant smallfish it told me to build for the XP bonus!?" Get my XP
-- bonuses had a level 36 druid cook a Brilliant Smallfish (food for level 5) for Well Fed, the Eat button
-- offered it, and the rule for food too weak for your level (weakConsumable) sold it.

local _, ns = ...

local DISH, RAW = 6290, 6291
local EFFECT = { pct = 5, secs = 900, on = "kills" }

local function orderOf(key)
    local r = ns:Get("disposition", key)
    return r and r.order
end

-- The first verdict, rules taken in their registered order: your choice, the route's keep, the weak-food rule
-- (the three that met in the report), each given the facts it would read.
local function firstVerdict(i, f)
    local rules = {
        { order = orderOf("yourChoice"), check = function() return ns.disposition.ChoiceVerdict(f.choice, 5, 1) end },
        { order = orderOf("routeKeep"), check = function() return ns.routeKeep.Verdict(i, f.wants, f.covered, f.bags) end },
        { order = orderOf("weakConsumable"), check = function()
            local why = ns.disposition.WeakConsumable(5, 36, 61, nil, "DRUID", "food")
            return why and { action = "sell", reason = ns.disposition.WeakText(why, "food", 5, 36, 61, nil) } or nil
        end },
    }
    table.sort(rules, function(a, b) return (a.order or 99) < (b.order or 99) end)
    for _, r in ipairs(rules) do
        local v = r.check()
        if v then return v end
    end
    return nil
end

local function cookChoice() return { kind = "cook", recipe = { name = "Brilliant Smallfish", item = DISH, can = 1, reagents = { [RAW] = 1 } }, count = 1, have = 0 } end

ns:Register("test", "route keep: the Well Fed dish Flow picked is kept, not sold for being food below your level", function(t)
    local RK, XB = ns.routeKeep, ns.xpBonus
    t:ok(orderOf("yourChoice") < orderOf("routeKeep"), "your own choice comes first")
    t:ok(orderOf("routeKeep") < orderOf("weakConsumable") and orderOf("routeKeep") < orderOf("outgrownConsumable")
        and orderOf("routeKeep") < orderOf("professionMaterial"), "before every rule that sells food")
    -- The weak-food rule on its own still sells it (what happened).
    t:eq(firstVerdict({ id = DISH }, { wants = {} }).action, "sell", "with nothing kept for the route, it was sold")
    -- The XP-bonus food keeps the dish it has you cook, and the one you have, up to a stack.
    local wants = XB.KeepWants(cookChoice(), EFFECT, RK.FOOD)
    t:eq(#wants, 1, "one dish: the one to cook")
    t:eq(wants[1] and wants[1].id, DISH, "Brilliant Smallfish")
    t:eq(wants[1] and wants[1].count, RK.FOOD, "up to a stack")
    t:ok(wants[1] and wants[1].reason:find("Well Fed food Flow picked for you", 1, true), "the reason says why")
    local have = XB.KeepWants({ kind = "have", food = { id = DISH, n = 6 }, count = 6 }, EFFECT, RK.FOOD)
    t:eq(have[1] and have[1].id, DISH, "the dish you already have is kept too")
    t:eq(#XB.KeepWants({ kind = "max" }, EFFECT, RK.FOOD), 0, "at the top level, nothing is kept for the XP")
    local v = firstVerdict({ id = DISH }, { wants = RK.Merge({ wants }), covered = RK.Covers({ 1 }, 1, RK.FOOD) })
    t:eq(v and v.action, "keep", "kept")
    t:ok(v and v.reason:find("+5% XP", 1, true), "and the reason names the XP it keeps: " .. tostring(v and v.reason))
    -- Two parts of Flow asking for the same dish ask for one stack, the larger.
    local m = RK.Merge({ { { id = DISH, count = 5, reason = "a" } }, { { id = DISH, count = 20, reason = "b" } } })
    t:eq(m[DISH] and m[DISH].n, 20, "the larger count")
    t:eq(m[DISH] and m[DISH].reason, "b", "with its reason")
end)

ns:Register("test", "route keep: more than the kept amount follows the usual rules (a stack is never split)", function(t)
    local RK = ns.routeKeep
    local wants = RK.Merge({ { { id = DISH, count = 20, reason = "Well Fed food Flow picked for you" } } })
    t:eq(RK.Covers({ 20, 5 }, 1, 20), true, "the first stack of 20 is kept")
    t:eq(RK.Covers({ 20, 5 }, 2, 20), false, "the 5 over it aren't")
    t:eq(firstVerdict({ id = DISH }, { wants = wants, covered = RK.Covers({ 20, 5 }, 2, 20) }).action, "sell",
        "and the usual rules decide them")
    t:eq(RK.Covers({ 15, 10 }, 2, 20), true, "a stack that crosses the count stays whole")
    t:eq(RK.Covers({ 15, 10, 5 }, 3, 20), false, "the one after it is over")
    t:eq(RK.Covers({ 1 }, nil, 20), nil, "a slot not found: can't tell")
    t:eq(RK.Verdict({ id = DISH }, wants, nil).action, "keep", "can't tell: kept")
    t:eq(RK.Verdict({ id = 1234 }, wants, true), nil, "an item nobody asked for: nothing said")
    -- In your bank: kept while your bags hold fewer than wanted (the food is wanted on you).
    t:eq(RK.Verdict({ id = DISH, away = true }, wants, nil, 3).action, "keep", "bank copies kept while the bags are short")
    t:eq(RK.Verdict({ id = DISH, away = true }, wants, nil, 20), nil, "not once the bags hold enough")
end)

ns:Register("test", "route keep: what a cook step made is kept after the step is done", function(t)
    local RK, XB = ns.routeKeep, ns.xpBonus
    local g = XB.CookGoal(cookChoice(), EFFECT, { { map = 1456, x = 0.4, y = 0.6 } }, false)
    t:ok(g and g.keeps and g.keeps.id == DISH and g.keeps.count == 1, "the cook step says what it makes")
    local buy = XB.BuyGoal({ kind = "buy", buy = { id = 13930, name = "A Food", from = "vendor" }, count = 10, cost = 100, have = 0 }, EFFECT, {}, {})
    t:ok(buy and buy.keeps and buy.keeps.id == 13930 and buy.keeps.count == 10, "so does the buying step")
    local q = ns.questBuy and ns.questBuy.Steps({ { id = 7, title = "A Quest", objectives = { { i = 1, itemId = 5000, name = "Thing", left = 4 } } } },
        function() return 100 end, { { map = 1, x = 0.5, y = 0.5 } }, function(n, name) return n .. " " .. name end, tostring)
    if q then t:ok(q[1] and q[1].keeps and q[1].keeps.id == 5000 and q[1].keeps.count == 4, "and a quest's buying step") end
    local made, bags = {}, { [DISH] = 1 }
    local function count(id) return bags[id] or 0 end
    RK.Remember(made, { g }, 1000, count)
    t:eq(made[DISH] and made[DISH].n, 1, "on the route: remembered")
    RK.Remember(made, {}, 1060, count)
    t:eq(made[DISH] and made[DISH].n, 1, "a minute after the step is done: still kept")
    local wants = RK.Merge({ RK.MadeWants(made) })
    local v = firstVerdict({ id = DISH }, { wants = wants, covered = RK.Covers({ 1 }, 1, 1) })
    t:eq(v and v.action, "keep", "Flow Seller doesn't sell it")
    t:ok(v and v.reason:find("Well Fed food Flow picked for you", 1, true), "the step's own reason")
    RK.Remember(made, {}, 1000 + RK.HOLD, count)
    t:eq(made[DISH], nil, "forgotten once the time is up")
    RK.Remember(made, { g }, 2000, count)
    bags[DISH] = 0
    RK.Remember(made, {}, 2010, count)
    t:eq(made[DISH], nil, "forgotten once none is left (eaten)")
    -- A step back on the route with a smaller count keeps the larger one it had.
    RK.Remember(made, { { keeps = { id = DISH, count = 5 } } }, 3000, count)
    RK.Remember(made, { { keeps = { id = DISH, count = 2 } } }, 3010, count)
    t:eq(made[DISH] and made[DISH].n, 5, "the larger count stays while it's fresh")
end)

ns:Register("test", "route keep: your own sell choice still wins", function(t)
    local RK = ns.routeKeep
    local wants = RK.Merge({ { { id = DISH, count = 20, reason = "Well Fed food Flow picked for you" } } })
    local v = firstVerdict({ id = DISH }, { wants = wants, covered = true, choice = "sell" })
    t:eq(v and v.action, "sell", "you chose to sell it: sold")
    t:eq(v and v.reason, "you chose to sell it", "said as your choice")
    local k = firstVerdict({ id = DISH }, { wants = wants, covered = true, choice = "keep" })
    t:eq(k and k.reason, "you chose to keep it", "a keep choice is yours too")
end)
