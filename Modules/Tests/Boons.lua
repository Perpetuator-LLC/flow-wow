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

-------------------------------------------------------------------------------
-- "Get my XP bonuses" (0.35.1030, Nav/XpBonuses.lua)
-------------------------------------------------------------------------------

ns:Register("test", "xp bonuses: the chain is let past the low-level filter only with the choice on", function(t)
    local XB, B = ns.xpBonus, ns.boons
    local set = B.ChainSet({ sleepingBag = { { ids = { 79007 }, state = "done" }, { ids = { 79192 }, state = "todo" }, { ids = { 79980 }, state = "log" } } })
    t:eq(set[79192], "sleepingBag", "a part still to do is in the set")
    t:eq(set[79980], "sleepingBag", "one in your log too")
    t:eq(set[79007], nil, "a part done isn't")
    t:eq(XB.AllowsIn(true, set, 79192), "sleepingBag", "choice on: let past the filter")
    t:eq(XB.AllowsIn(false, set, 79192), nil, "choice off: not")
    t:eq(XB.AllowsIn(true, set, 12345), nil, "never another low quest")
    -- The route's kinds: a step of the chain belongs to Get my XP bonuses, not to Low-level quests.
    local kind, lowKind = ns:Get("routeKind", XB.KIND), ns:Get("routeKind", "lowQuests")
    local g = { key = "pickup:79192", level = 24, text = "Accept: Stepping Stones" }
    XB.Decorate(g, "sleepingBag", 40)
    t:eq(g.boon, "sleepingBag", "decorated as the bag's")
    t:ok(g.milestone, "a milestone: never dropped as too far")
    t:eq(kind.match(g, 34), true, "the XP bonuses kind claims it")
    t:eq(lowKind.match(g, 34), false, "not the low-level kind")
    t:eq(ns.nav.KindOf(g, 34), XB.KIND, "and it's the kind the route files it under")
    t:ok(table.concat(g.details, " "):find("Cozy Sleeping Bag", 1, true), "its line says what it's for")
    t:ok(not kind.default, "off as it comes")
    t:eq(XB.LandLine(40, "Horde"), "Alliance land: its guards attack you (guides advise level 30 or more for the bag's legs there).", "Westfall for a Horde player")
    t:eq(XB.LandLine(40, "Alliance"), nil, "your own land: nothing")
    t:eq(XB.LandLine(406, "Horde"), nil, "shared land: nothing")
end)

ns:Register("test", "xp bonuses: what a buff gives, read from its text or from guides", function(t)
    local B = ns.boons
    local e = B.ReadEffect({ "Well Fed", "Experience gained from killing monsters increased by 5%." }, 900)
    t:eq(e and e.pct, 5, "the percent")
    t:eq(e and e.on, "kills", "from kills")
    t:eq(e and e.secs, 900, "its time")
    t:eq(B.ReadEffect("Well-Rested | Experience gained increased by 3%.", nil).on, "all", "a joined text, on everything")
    t:eq(B.ReadEffect({ "Well Fed", "Stamina increased by 6." }), nil, "no word of experience: nothing")
    local guide = B.Effect("wellFed", {}, nil, nil)
    t:eq(guide.read, false, "nothing read: the guides'")
    t:eq(guide.pct, 5, "guides: 5%")
    t:ok(B.EffectText(guide):find("^about %+5%% XP from kills"), "and the text says about: " .. B.EffectText(guide))
    local seen = { [123] = { name = "Well Fed", text = "Well Fed | Experience from kills increased by 4%.", dur = 1800 } }
    local read = B.Effect("wellFed", seen, nil, nil)
    t:eq(read.read and read.pct, 4, "read here: the game's 4%")
    t:eq(read.secs, 1800, "and its time")
    t:ok(not B.EffectText(read):find("about", 1, true), "no about once read")
    t:eq(B.Effect("wellFed", {}, { xpBuffs = { wellFed = { pct = 6, on = "kills", secs = 900 } } }).from, "shared", "shared by a player")
    t:eq(B.Effect("sleepingBag", {}, nil, { sleepingBag = 1800 }).cd, 1800, "the bag's wait as the game said it")
    t:eq(B.ShareLines(seen)[1], "X|wellFed|4|kills|1800", "a share line for what was read")
    t:eq(#B.ShareLines({}), 0, "nothing read: nothing shared")
    local into = {}
    B.SharedInto(into, { xpBuffs = { wellFed = { pct = 4, on = "kills", secs = 900 }, bogus = { pct = 1 } } })
    t:eq(into.xpBuffs.wellFed.pct, 4, "shared data read in")
    t:eq(into.xpBuffs.bogus, nil, "a boon Flow doesn't know is left out")
end)

ns:Register("test", "xp bonuses: which Well Fed food, and the cooking step", function(t)
    local B, XB = ns.boons, ns.xpBonus
    t:eq(B.FoodChoice({ level = 60, max = 60 }).kind, "max", "at the top level: no XP to gain")
    t:eq(B.FoodChoice({ level = 30, max = 60, foods = { { id = 1, name = "Dish", n = 8 } } }).kind, "have", "enough in your bags")
    local recipes = { { name = "Plain Bread", can = 9, fed = false }, { name = "Smoked Sagefish", can = 4, fed = true },
                      { name = "Big Bear Steak", can = 7, fed = true }, { name = "Unknown Stew", can = 30, fed = nil } }
    local c = B.FoodChoice({ level = 30, max = 60, foods = { { id = 1, n = 2 } }, recipes = recipes })
    t:eq(c.kind, "cook", "low on food, materials held: cook")
    t:eq(c.recipe.name, "Big Bear Steak", "the Well Fed recipe you can make most of (not plain food, not one whose tooltip isn't read)")
    t:eq(c.count, 7, "as many as the materials make")
    t:eq(B.FoodChoice({ level = 30, max = 60, recipes = { { name = "X", can = 50, fed = true } } }).count, B.COOK_MAX, "at most COOK_MAX")
    t:eq(B.FoodChoice({ level = 30, max = 60, recipes = { { name = "X", can = 0, fed = true } } }).kind, "none", "no materials: none")
    local g = XB.CookGoal(c, B.Effect("wellFed", {}, nil, nil), { { map = 1, x = 0.5, y = 0.5 } }, false)
    t:ok(g and g.text:find("Cook 7 Big Bear Steak", 1, true), "the step: " .. tostring(g and g.text))
    t:ok(g and g.text:find("about", 1, true), "says about until read")
    t:eq(g and g.provider, nil, "the route sets its source")
    g.provider = "xpbonus"
    t:eq(ns.nav.KindOf(g, 30), XB.KIND, "filed under Get my XP bonuses")
    t:ok(XB.CookGoal(c, nil, {}, false).blockedBy ~= nil, "no fire known: it waits, and says why")
    t:eq(XB.CookGoal({ kind = "have" }), nil, "enough food: no step")
end)

ns:Register("test", "xp bonuses: the sleeping bag only when lying down costs nothing", function(t)
    local B = ns.boons
    t:eq(B.BagMoment({ own = true, left = 0, ready = 0, resting = true }), true, "in a city, no buff, bag ready: yes")
    t:eq(B.BagMoment({ own = true, left = 0, ready = 0, still = true }), true, "on a flight: yes")
    t:eq(B.BagMoment({ own = true, left = 0, ready = 0 }), false, "out questing: never nags")
    t:eq(B.BagMoment({ own = true, left = 3000, ready = 0, resting = true }), false, "plenty left: no")
    t:eq(B.BagMoment({ own = true, left = 0, ready = 120, resting = true }), false, "bag not ready: no")
    t:eq(B.BagMoment({ own = true, left = 0, ready = 0, resting = true, fighting = true }), false, "in a fight: no")
    t:eq(B.BagMoment({ own = false, resting = true }), false, "no bag: no")
end)

ns:Register("test", "click: Get my XP bonuses in the route menu turns the choice on and off", function(t)
    local XB, nav = ns.xpBonus, ns.nav
    local was = ns.db.nav.kinds and ns.db.nav.kinds[XB.KIND]
    local okI, items = pcall(ns.menu.KindItems)
    t:ok(okI, "the route menu builds: " .. tostring(items))
    local item
    for _, it in ipairs(okI and items or {}) do if it.kind == XB.KIND then item = it end end
    t:ok(item ~= nil, "it has the Get my XP bonuses tick")
    if item then
        local says = item.text .. " " .. table.concat(item.tipLines or {}, " ") .. " " .. tostring(item.tip)
        t:ok(says:find("not checked in game yet", 1, true), "marked not checked in game yet: " .. says)
        local before = nav:Includes(XB.KIND)
        local ok, err = pcall(item.func)
        t:ok(ok, "the click runs: " .. tostring(err))
        t:eq(nav:Includes(XB.KIND), not before, "and flips the choice")
        pcall(item.func)
        t:eq(nav:Includes(XB.KIND), before, "a second click puts it back")
    end
    ns.db.nav.kinds = ns.db.nav.kinds or {}
    ns.db.nav.kinds[XB.KIND] = was
    local okL, lines = pcall(XB.Lines)
    t:ok(okL and #lines >= 3, "its diagnostics lines are made: " .. tostring(okL and #lines or lines))
end)

ns:Register("test", "xp bonuses: buying Well Fed food when there's nothing to cook", function(t)
    local B, XB = ns.boons, ns.xpBonus
    local buys = { { id = 3, name = "AH Steak", price = 50, from = "ah" }, { id = 2, name = "Vendor Bread", price = 80, from = "vendor" },
                   { id = 1, name = "Big Vendor Fish", price = 40, from = "vendor", level = 45 }, { id = 4, name = "Free", price = 0, from = "vendor" } }
    local c = B.FoodChoice({ level = 30, max = 60, foods = { { id = 9, n = 2 } }, recipes = {}, buys = buys })
    t:eq(c.kind, "buy", "nothing to cook: buy")
    t:eq(c.buy.name, "Vendor Bread", "a vendor before the auction house, and not food above your level or with no price")
    t:eq(c.count, B.BUY_TO - 2, "enough to have BUY_TO")
    t:eq(c.cost, (B.BUY_TO - 2) * 80, "and what it costs")
    local ah = B.FoodChoice({ level = 30, max = 60, buys = { buys[1] } })
    t:eq(ah.buy.from, "ah", "only the auction house has some: from there")
    local cook = B.FoodChoice({ level = 30, max = 60, recipes = { { name = "X", can = 3, fed = true } }, buys = buys })
    t:eq(cook.kind, "cook", "cooking what you hold comes before buying")
    local e = B.Effect("wellFed", {}, nil, nil)
    local g = XB.BuyGoal(c, e, { { map = 1, x = 0.4, y = 0.4 } }, { "A Baker" })
    t:ok(g and g.text:find("Buy 8 Vendor Bread", 1, true), "the step: " .. tostring(g and g.text))
    t:eq(g and g.cost, c.cost, "it carries its price, so the route waits until you can pay")
    t:eq(g and g.kind, "buy", "a vendor's step")
    t:ok(table.concat(g.details, " "):find("A Baker", 1, true), "it names who sells it")
    local ga = XB.BuyGoal(ah, e, {}, nil)
    t:ok(ga.blockedBy ~= nil, "no auctioneer known: it waits, and says why")
    t:eq(XB.BuyGoal(cook, e, {}, nil), nil, "a cook choice: no buying step")
    g.provider = "xpbonus"
    t:eq(ns.nav.KindOf(g, 30), XB.KIND, "filed under Get my XP bonuses")
end)

ns:Register("test", "xp bonuses: the diagnostics say how a chain quest is placed", function(t)
    local XB = ns.xpBonus
    t:ok(XB.PlaceText({ starter = { name = "Giver", spawns = {} } }):find("from Giver", 1, true), "an NPC giver")
    t:ok(XB.PlaceText({ objectStarter = { id = 7, name = "A Note", spawns = { [40] = { { 1, 2 }, { 3, 4 } } } } }):find("A Note [7], 2 spot", 1, true), "an object, with its spots")
    t:ok(XB.PlaceText({ raw = { Starts = { GameObject = { 7 } } } }):find("no place", 1, true), "an object the data can't place says so")
    t:ok(XB.PlaceText(nil):find("doesn't have", 1, true), "no quest: says so")
    local okL, lines = pcall(XB.Lines)
    t:ok(okL, "the lines are made: " .. tostring(lines))
end)
