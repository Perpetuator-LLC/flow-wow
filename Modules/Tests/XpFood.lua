-- Food that gives XP is kept while you level (Items/XpFood.lua, 26.53.190). Flow's own functions are stood in for, never
-- the game's; the foods are of the test's own, with the words their tooltips have in the game.
--
-- The case: 44 Roast Raptor and 39 Curiously Tasty Omelet sold at level 43: "one food is enough".
local _, ns = ...

local RAPTOR = "Use: Restores 664 health over 24 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 5 Intellect for 15 min. Additionally, experience gained from kills is increased by 5%. (1 |4Sec:Sec; Cooldown)"
local CLAM = "Use: Restores 1,673 health over 30 sec.  Must remain seated while eating.  If you spend at least 10 seconds eating you will become well fed and gain 12 Stamina and Spirit for 15 min."
local R, O, C, S = 912210, 903665, 916971, 903771   -- (raptor, omelet, clamlette, shank)
local function foods()
    local gives = ns.xpFood.Read({ RAPTOR })
    return {
        { id = S, name = "Shank", kind = "food", group = "food", stack = 20, power = 1054, level = 25, count = 10 },
        { id = C, name = "Clamlette", kind = "food", group = "food", stack = 20, power = 1673, level = 40, count = 20, fed = true, gain = { Stamina = 12 }, score = 24 },
        { id = R, name = "Raptor", kind = "food", group = "food", stack = 20, power = 664, level = 15, count = 44, fed = true, gain = { Intellect = 5 }, score = 0, gives = gives },
        { id = O, name = "Omelet", kind = "food", group = "food", stack = 20, power = 664, level = 15, count = 39, fed = true, gain = { Stamina = 5 }, score = 7.5, gives = gives },
    }
end
-- fn with those foods known to Flow, and you levelling or not.
local function with(levelling, fn)
    local BS, XF, D = ns.bagSweep, ns.xpFood, ns.disposition
    local static, lev, groups, decide = BS.Static, XF.Levelling, BS.Groups, D.DecideId
    local byId = {}
    for _, e in ipairs(foods()) do byId[e.id] = e end
    BS.Static = function(id) return byId[id] end
    BS.Groups = function() return { food = foods() }, byId end
    XF.Levelling = function() return levelling end
    local ok, err = pcall(fn, byId)
    BS.Static, XF.Levelling, BS.Groups, D.DecideId = static, lev, groups, decide
    if not ok then error(err, 0) end
end
local function id(e) return e and e.id end

ns:Register("test", "xp food: what its tooltip says of experience is read, and nothing else counts", function(t)
    local XF = ns.xpFood
    local g = XF.Read({ "Roast Raptor", RAPTOR })
    t:ok(g and g.pct == 5 and g.on == "kills" and g.secs == 900, "5% from kills for 15 min")
    t:eq(g and XF.Words(g), "gives +5% XP from kills for 15 min", "the reason's words")
    t:eq(XF.Read({ { left = CLAM } }), nil, "Well Fed without a word of experience: not one")
    t:eq(XF.Read({ "An experienced cook made 50% of this." }), nil, "the word alone isn't enough")
    t:eq(XF.Read({}), nil, "no tooltip: not one")
    g = XF.Read({ { left = "Use: Restores 4% of your health per second for 20 sec. Grants 2.5% more experience for 1 |4hour:hours;." } })
    t:ok(g and g.pct == 2.5 and g.on == "all" and g.secs == 3600, "another wording: the share of experience, not of health")
    g = XF.Read({ "You become well fed for 30 min.", "Experience from quests increased by 10%." })
    t:ok(g and g.pct == 10 and g.on == "quests" and g.secs == nil, "on a line of its own")
end)

ns:Register("test", "xp food: kept while you level, all of it, before every rule that lets food go", function(t)
    local XF = ns.xpFood
    local function order(key) return ns:Get("disposition", key).order end
    for _, key in ipairs({ "junk", "bestTier", "outgrownConsumable", "weakConsumable", "consumablePurpose" }) do
        t:ok(order("xpFood") < order(key), "before " .. key)
    end
    for _, key in ipairs({ "yourChoice", "neverSell", "questNeeds", "boughtToResell" }) do
        t:ok(order(key) < order("xpFood"), key .. " comes first")
    end
    with(true, function()
        local v = XF.Check({ classID = 0, id = R })
        t:ok(v and v.action == "keep" and v.reason == "gives +5% XP from kills for 15 min", "kept, and why")
        t:ok(v and v.keepCount == nil and not v.bankOver, "no amount: none of it is over")
        v.whys = { { rule = "routeKeep", action = "keep", keepCount = 20 }, { rule = "xpFood", action = "keep", reason = v.reason } }
        t:eq(ns.disposition.KeepTotal(v), nil, "also beside a rule that keeps a stack")
        t:eq(XF.Check({ classID = 0, id = C }), nil, "Well Fed food without XP: the usual rules")
        t:eq(XF.Check({ classID = 0, id = -5 }), nil, "not a food Flow knows")
        t:eq(ns.bagSweep.Check({ classID = 0, id = R }), nil, "one food has nothing to say of it")
    end)
    with(false, function()
        t:eq(XF.Check({ classID = 0, id = R }), nil, "at the top level: a food like any other")
    end)
    t:ok(XF.LevellingAt(59, 60) and not XF.LevellingAt(60, 60), "59 levels, 60 doesn't")
    t:ok(XF.LevellingAt(nil, 60), "your level not known: nothing let go for it")
    t:eq(XF.Verdict(nil, true).action, "keep", "its tooltip not here yet: kept till it's read")
    t:eq(XF.Verdict(nil, nil), nil, "read, and no XP: not this rule's")
end)

ns:Register("test", "xp food: the healing food is picked beside it, and neither goes for the other", function(t)
    local OF = ns.oneFood
    local f, o = foods(), { level = 43, xp = true }
    local c = OF.Choose(f, o)
    t:eq(id(c.pick), C, "the healing food as before")
    t:eq(OF.Say(f[1], c, o), "go", "the weaker plain food goes, as before")
    for i = 3, 4 do
        local what, why = OF.Say(f[i], c, o)
        t:ok(what == "keep" and why == "gives +5% XP from kills for 15 min", f[i].name .. " stays")
    end
    o.dish = true
    c = OF.Choose({ f[1], f[3], f[4] }, o)
    t:ok(id(c.pick) == S and not c.dish, "Get my XP bonuses on: no other dish beside it")
    f[1].power = 700
    t:eq(id(OF.Choose({ f[1], f[3] }, { level = 43, xp = true }).pick), S, "it heals as much as the plain food: that one is still the one to heal with")
    t:eq(id(OF.Choose({ f[4] }, o).pick), O, "no other food: it's the one to heal with too")
    o = { level = 60, xp = false }
    c = OF.Choose(foods(), o)
    t:eq(OF.Say(f[3], c, o), "go", "at the top level it goes as any weaker food does")
end)

ns:Register("test", "xp food: a stack of the one that suits your spec stays with you, the rest is for the bank", function(t)
    local XF, B, BI = ns.xpFood, ns.banker, ns.buffItems
    local for5, was = ns.xpFood.Read({ RAPTOR }), BI.FoodFor
    local r = { id = R, name = "Raptor", gives = for5, score = 0, level = 15, bags = 44 }
    local m = { id = O, name = "Omelet", gives = for5, score = 7.5, level = 15, bags = 39 }
    local stay, best = XF.Stay({ r, m }, 43)
    t:ok(id(best) == O and stay[O] and not stay[R], "the better bonus for the spec stays")
    m.bags = 2
    stay = XF.Stay({ r, m }, 43)
    t:ok(stay[O] and stay[R], "two bites left of it: the other stays too")
    m.bags, m.level = 39, 45
    stay, best = XF.Stay({ r, m }, 43)
    t:ok(id(best) == R and not stay[O], "one you can't eat yet waits in the bank")
    local function row(i, name, n, stacks, rule) return { id = i, name = name, action = "keep", kind = "Consumable: Food & Drink", count = n, stacks = stacks, rule = rule or "xpFood" } end
    BI.FoodFor = function() return "WARRIOR", "dps" end
    local ok, err = pcall(with, true, function()
        local rows = { row(R, "Raptor", 44, 3), row(O, "Omelet", 39, 2), row(C, "Clamlette", 40, 2, "bestTier") }
        local list = {}
        local put = B.Pick(rows, {}, {})
        for _, x in ipairs(put) do list[x.id] = x end
        t:ok(list[R] and list[R].stacks == 3 and list[R].keepStacks == 0, "all the Raptor goes in")
        t:ok(list[R] and list[R].reason:find("Omelet stays with you", 1, true), "and it says what stays: " .. tostring(list[R] and list[R].reason))
        t:ok(list[O] and list[O].stacks == 1 and list[O].keepStacks == 1, "of the Omelet one stack stays")
        t:ok(B.Stacks(put) == 5 and B.TripStacks(put) == 1, "no trip for them: only the other food's spare stack counts for one")
        put = B.Pick({ row(R, "Raptor", 44, 3, "yourChoice"), row(O, "Omelet", 39, 2) }, {}, {})
        for _, x in ipairs(put) do list[x.id] = x end
        t:eq(list[R].keepStacks, 1, "one you chose to keep yourself: a stack of it stays too")
        t:eq(#B.Pick({ row(R, "Raptor", 44, 3) }, {}, { [R] = "carry" }), 0, "you chose to carry it: it all stays")
    end)
    BI.FoodFor = was
    if not ok then error(err, 0) end
end)

ns:Register("test", "xp food: offered when Well Fed is off, and the last one eaten only to heal", function(t)
    local BI = ns.buffItems
    local for5 = ns.xpFood.Read({ RAPTOR })
    local bag = { { id = C, sub = 5, name = "Clamlette", score = 24, rank = 45 }, { id = R, sub = 5, name = "Raptor", score = 0, rank = 20, gives = for5, gain = {} },
        { id = 1, sub = 2, name = "Elixir", spell = "Agility" } }
    local on = {}
    local function active(s) return on[s] or false end
    local function ask(used, now) return id((BI.Suggest(bag, used or {}, now or 10000, active, 7, false))) end
    with(true, function()
        BI.Rescore(bag)
        t:ok(bag[2].xp, "marked while you level")
        t:eq(ask(), R, "before a food that only gives stats, whatever those are worth to you")
        t:eq(ask({ [C] = 9000 }), R, "also when the other was eaten last, to heal")
        on.Agility = true
        t:eq(ask({ [1] = 9000 }), R, "and with the elixir you used last still on")
        on[BI.WELL_FED] = true
        t:eq(ask({ [1] = 9000 }), nil, "Well Fed: nothing asked")
        local heal = { { id = S, kind = "food", rank = 30 }, { id = C, kind = "food", buff = true, rank = 10, score = 24 }, { id = R, kind = "food", buff = true, rank = 20, score = 0, gives = for5 } }
        BI.Rescore(heal)
        t:eq(id(BI.PickFood(heal, true)), S, "to heal: the plain food")
        t:eq(id(BI.PickFood({ heal[2], heal[3] }, true)), C, "then the one without XP")
        t:eq(id(BI.PickFood({ heal[3] }, true)), R, "only with nothing else")
        t:eq(id(BI.PickFood(heal, true, nil, true)), R, "a fight near and not Well Fed: one meal does both")
        t:ok(BI.FoodWhyText(bag, "DRUID", "dps", false):find("gives +5% XP from kills", 1, true), "/flow rot why says so")
    end)
    on = {}
    with(false, function()
        BI.Rescore(bag)
        t:eq(ask(), C, "at the top level: the stats decide again")
    end)
end)

ns:Register("test", "xp food: the diagnostics name each, how many, where, and why", function(t)
    local XF = ns.xpFood
    local D = ns.disposition
    with(true, function(byId)
        D.DecideId = function(_, i) local v = i == O and { action = "sell", reason = "you chose to sell it" } or XF.Check({ classID = 0, id = i }); v.rule = i == O and "yourChoice" or "xpFood"; return v end
        local text = table.concat(XF.Lines(), "\n")
        t:ok(text:find("2 kind(s); kept while you level", 1, true), "how many kinds")
        t:ok(text:find("Raptor [" .. R .. "]: +5% XP from kills for 15 min; 0 in your bags, 44 in your bank; KEEP: gives", 1, true), "how many, where, why: " .. text)
        t:ok(text:find("SELL: you chose to sell it {yourChoice}", 1, true), "your own sell choice stands, and is named")
        byId[R], byId[O] = nil, nil
        t:ok(table.concat(XF.Lines(), "\n"):find("none held", 1, true), "none: said so")
    end)
    local words = ns.xpBonus.FoodWords({ { id = R, name = "Raptor", n = 44, fed = true, xp = true }, { id = C, name = "Clamlette", n = 3, fed = true },
        { id = 1, name = "Elixir", n = 1, xp = true } }, function(i) return i == C end)
    t:eq(words, "44 x Raptor (its tooltip says XP), 3 x Clamlette (on its way out: one food is enough)", "Well Fed food in your bags is never \"none\" while it's there")
    t:eq(ns.xpBonus.FoodWords({}, function() end), "none", "none held")
end)
