-- A vendor or the auction house, the way included (Nav/BuyWays.lua), 26.53.129.
--
-- "Flow is suggesting that I buy the Mageweave bandage. Manual? ... isn't that something I can buy at a vendor? or no? can
-- we go get the heavy silk bandage?" In Thunder Bluff, First Aid 201: Heavy Silk 22s at a vendor in Dustwallow Marsh and
-- 23.9s at the auction house, Mageweave 50s and 46.9s.
local _, ns = ...
local function with(...) return ns.tests.With(...) end

local SILK, WEAVE, THREAD = 16112, 16113, 2321
local HOUSE, MARSH = { { map = 1456, x = 0.4, y = 0.5 } }, { { map = 1445, x = 0.36, y = 0.3 } }
local function coin(c) return string.format("%.4gs", c / 100) end
local FA = { "First Aid" }

-- The two plans' own steps, as they make them.
local function vendorStep(id, name, price, learn, n)
    return { key = "buy:" .. id, provider = "skillplan", kind = "merchant", points = MARSH, npcs = { "Balai Lok'Wein" }, cost = price * (n or 1), text = "Buy " .. name,
             buys = { item = id, name = name, need = n or 1, price = price, from = "vendor", profs = FA, learn = learn } }
end
local function houseStep(id, name, price, learn, n)
    return ns.craftPlan.BuyGoals({ { id = id, need = n or 1, price = price, cost = price * (n or 1), profs = FA, learn = learn } }, HOUSE, function() return name end, coin, true)[1]
end
local function both()
    return { vendorStep(SILK, "Manual: Heavy Silk Bandage", 2200, 180), vendorStep(WEAVE, "Manual: Mageweave Bandage", 5000, 210),
             houseStep(WEAVE, "Manual: Mageweave Bandage", 4690, 210), { key = "craft:First Aid:Mageweave Bandage", deps = { "craftbuy:" .. WEAVE } } }
end
-- o: prices = { [id] = copper at the auction house }, house, vendor = seconds there and back, was, limited, each
local function ask(o)
    local a = { trips = { marsh = o.vendor or 1200 }, perHour = o.perHour or 10000, money = coin, was = o.was, picked = o.picked, hidden = o.hidden }
    a.mail = function(e) return o.mail and o.mail[e.id] or 0 end
    a.houses = { { points = HOUSE, secs = o.house or 20, price = function(e) return o.prices and o.prices[e.id] end } }
    a.vendor = function(e)
        return { each = (o.each or { [SILK] = 2200, [WEAVE] = 5000, [THREAD] = 100 })[e.id], limited = o.limited, place = "Dustwallow Marsh", points = MARSH, npcs = { "Balai Lok'Wein" }, trip = "marsh" }
    end
    return a
end
local TODAY = { [SILK] = 2390, [WEAVE] = 4690 }
local function byKey(list) local out = {} for _, g in ipairs(list) do out[g.key] = g end return out end

ns:Register("test", "buy ways: beside the auction house both manuals are bought there, one step each, Heavy Silk first", function(t)
    local BW = ns.buyWays
    local list = both()
    local mine = list[1]
    BW.Plan(list, ask({ prices = TODAY }))
    local at = byKey(list)
    t:eq(#list, 3, "two to buy and the craft")
    t:eq(at["craftbuy:" .. WEAVE], nil, "never two steps for one manual")
    local silk, weave = at["buy:" .. SILK], at["buy:" .. WEAVE]
    t:eq(silk.text, "Buy Manual: Heavy Silk Bandage at the auction house (about 24s)", "the step")
    t:eq(silk.otherWay, "A vendor in Dustwallow Marsh has it for about 22s: not worth the way there.", "and the other way")
    t:eq(weave.text, "Buy Manual: Mageweave Bandage at the auction house (about 47s)", "the other one")
    t:eq(weave.otherWay, "A vendor in Dustwallow Marsh has it for about 50s.", "that's dearer: no more to say")
    t:eq(silk.points, HOUSE, "at the auctioneer")
    t:ok(silk.npcs == nil and silk.cost == 2390 and silk.buys.from == "ah", "and not at the vendor")
    t:eq(weave.deps and weave.deps[1], silk.key, "what makes the plan start comes first")
    t:eq(at["craft:First Aid:Mageweave Bandage"].deps[1], weave.key, "what waited for the step that's gone waits for this one")
    t:ok(weave.keeps ~= nil, "what the crafting plan buys is still kept for it")
    t:eq(mine.text, "Buy Manual: Heavy Silk Bandage", "the maker's own step isn't changed")
    local rows = ns.trader.RouteNeeds(list, function() return 0 end)
    t:ok(#rows == 2 and rows[1].id == SILK and rows[2].id == WEAVE, "Flow Auctions lists the same two")
end)

ns:Register("test", "buy ways: the vendor when you pass it anyway, or have no price, or the auction house asks far too much", function(t)
    local BW = ns.buyWays
    local function at(o)
        local list = both()
        BW.Plan(list, ask(o))
        local k = byKey(list)
        return k["buy:" .. SILK], k["buy:" .. WEAVE], list
    end
    local silk, weave, list = at({ prices = TODAY, vendor = 40, house = 1200 })
    t:ok(silk.buys.from == "vendor" and weave.buys.from == "vendor", "beside the vendor, the auction house far off: both there, one trip")
    t:eq(silk.text, "Buy Manual: Heavy Silk Bandage from a vendor in Dustwallow Marsh (about 22s)", "the step")
    t:eq(silk.otherWay, "The auction house had it for about 24s.", "and the other way")
    t:eq(weave.otherWay, "The auction house had it for about 47s: not worth the way there.", "3 silver less isn't worth 20 minutes")
    t:eq(#ns.trader.RouteNeeds(list, function() return 0 end), 0, "nothing on Flow Auctions' list")
    silk, weave = at({ prices = { [SILK] = 9500, [WEAVE] = 18000 } })
    t:ok(silk.buys.from == "vendor" and weave.buys.from == "vendor", "95s for a 22s manual: never")
    t:eq(silk.otherWay, "The auction house had it for about 95s: far too much.", "and why")
    silk, weave, list = at({ prices = {} })
    t:ok(silk.buys.from == "vendor" and silk.otherWay == nil and weave.buys.from == "vendor", "no price seen: the vendor, and nothing to compare")
    t:eq(#list, 3, "one step each all the same")
end)

ns:Register("test", "buy ways: a trip of its own is for real money, shared by what one vendor sells", function(t)
    local BW = ns.buyWays
    local function thing(id, v, a, was, limited) return { id = id, need = 1, was = was, vendor = { each = v, trip = "m", limited = limited }, ah = { each = a } } end
    local far = { perHour = 10000, trips = { m = 600 }, ahSecs = 0 }   -- (ten minutes: 16.7s)
    t:eq(BW.Choose({ thing(1, 10000, 11000) }, far)[1], "ah", "10s saved: not worth ten minutes")
    t:eq(BW.Choose({ thing(1, 10000, 12000) }, far)[1], "vendor", "20s saved: worth it")
    local two = BW.Choose({ thing(1, 10000, 11000), thing(2, 10000, 11000) }, far)
    t:ok(two[1] == "vendor" and two[2] == "vendor", "two things at 10s saved each: one trip, worth it")
    t:eq(BW.Choose({ thing(1, 10000, 12000, nil, true) }, far)[1], "ah", "it may be sold out: the trip counts twice")
    t:eq(BW.Choose({ thing(1, 100000, 105000) }, { perHour = 100, trips = { m = 600 }, ahSecs = 0 })[1], "ah", "5% saved: no trip of its own, however little your time brings")
    t:eq(BW.Choose({ thing(1, 10000, 11700) }, far)[1], "vendor", "just better")
    t:eq(BW.Choose({ thing(1, 10000, 11700, "ah") }, far)[1], "ah", "chosen already: a hair better doesn't change it")
    t:eq(BW.Choose({ thing(1, 10000, 14900, "ah") }, far)[1], "vendor", "clearly better does")
    t:eq(BW.Choose({ { id = 1, need = 1, was = "ah", vendor = { each = 2200, trip = "m" } } }, far)[1], "vendor", "no price any more: not kept")
end)

ns:Register("test", "buy ways: a profession that only uses what it finds never sends you to the auction house", function(t)
    local BW, PC = ns.buyWays, ns.profChoice
    local fast = false
    with(PC, "AnyFast", function() return fast end, function()
        with(ns.craftPlan, "HousePoints", function() return { { cont = 1, wx = 0, wy = 0, map = 1456 } } end, function()
            with(ns.auction, "PriceAt", function(_, _, neutral) return not neutral and 2390 or nil end, function()
                local a = BW.Ask({})
                local e = { id = SILK, profs = FA, steps = { { buys = { from = "vendor" }, points = { { cont = 1, wx = 9000, wy = 0, map = 1445 } } } } }
                t:eq(a.houses[1].price(e), nil, "as you go: no auction price is looked at")
                fast = true
                t:eq(a.houses[1].price(e), 2390, "buying allowed: your own side's price")
                local v = a.vendor(e)
                t:ok(v.each and a.trips[v.trip] and a.trips[v.trip] > 0, "the vendor's price, and how far it is")
            end)
        end)
    end)
end)

ns:Register("test", "buy ways: many of one thing, a step you put first, a step you skipped", function(t)
    local BW = ns.buyWays
    local list = { vendorStep(THREAD, "Fine Thread", 100, nil, 4), houseStep(THREAD, "Fine Thread", 60, nil, 30) }
    BW.Plan(list, ask({ prices = { [THREAD] = 60 } }))
    t:ok(#list == 1 and list[1].buys.need == 30, "the auction house: all the plan needs")
    t:eq(list[1].text, "Buy 30 Fine Thread at the auction house (about 18s)", "in words")
    list = { vendorStep(THREAD, "Fine Thread", 100, nil, 4), houseStep(THREAD, "Fine Thread", 60, nil, 30) }
    BW.Plan(list, ask({ prices = { [THREAD] = 60 }, vendor = 0, house = 3600 }))
    t:ok(#list == 1 and list[1].buys.from == "vendor" and list[1].buys.need == 4, "the vendor: only for what you can make now")
    list = both()
    BW.Plan(list, ask({ prices = TODAY, picked = { ["craftbuy:" .. WEAVE] = 1 } }))
    t:ok(byKey(list)["craftbuy:" .. WEAVE] and not byKey(list)["buy:" .. WEAVE], "the one you put first is the one that stays")
    list = both()
    BW.Plan(list, ask({ prices = TODAY, hidden = { ["buy:" .. SILK] = true } }))
    t:eq(list[1].text, "Buy Manual: Heavy Silk Bandage", "one you skipped is left as it is")
end)

-- 31 Dec, 16:23: the manual came by mail and lay in the bags for First Aid 210; Flow went on sending the player to buy it.
ns:Register("test", "buy ways: a recipe you hold is never bought, wherever it lies and whatever it costs", function(t)
    local CP, SP, BL, HC = ns.craftPlan, ns.skillPlan, ns.buyLog, ns.haveCount
    local step = { recipe = "Flow Test Bandage", recipeItem = 990001, learn = 210, yellow = 220, green = 230, grey = 240, mats = { [990002] = 1 } }
    local has = { bags = 0, bank = 0, mail = 0, coming = 0 }
    local function wants(price)
        local st = CP.Stages({ step }, { [step] = 5 }, {}, { [990002] = 5 }, function() return false end, CP.HoldsRecipe)
        local rows = CP.Shopping({ { prof = "First Aid", stages = st } }, function() return price end, function() return true end)
        return #rows, st[1]
    end
    with(HC, "Counts", function() return has.bags, has.bank end, function()
        with(BL, "MailCount", function() return has.mail end, function()
            with(BL, "Coming", function() return has.coming end, function()
                t:eq(wants(4690), 1, "not held: on the shopping list")
                for where in pairs({ bags = 1, bank = 1, mail = 1, coming = 1 }) do
                    has[where] = 1
                    t:eq(wants(4690), 0, "held (" .. where .. "), skill too low: not on it")
                    t:eq(wants(10), 0, "nor when a house has it for next to nothing (" .. where .. ")")
                    has[where] = 0
                end
                has.bags = 1
                local _, st = wants(4690)
                t:ok(CP.StageLine(st, tostring, "you have the recipe"):find("you have the recipe", 1, true), "the plan says you have it")
                local plan = ns.profChoice.FastPlanOf({ prof = "First Aid", stages = { st } }, function() return 4690 end, nil, nil, tostring, coin)
                t:ok(plan.total == 0 and plan.lines[1]:find("you have the recipe", 1, true), "and what it all costs leaves it out")
                has.bags = 0
                t:eq(SP._recipeStop("First Aid", step, {}, 150, 0), nil, "not held, skill far too low: not yet")
                has.mail = 1
                local g = SP._recipeStop("First Aid", step, {}, 150, 0)
                t:ok(g and g.key == "buy:990001", "in the mail: a step, whatever your skill ...")
                t:eq(SP.RecipeWait(false, false, false, "the manual", "First Aid", 210, 201, true), "take the manual out of your mailbox first", "... and what the craft waits for")
            end)
        end)
    end)
end)

ns:Register("test", "buy ways: what's in your mail is taken out, not bought again", function(t)
    local BW, BS = ns.buyWays, ns.buySteps
    -- (as BS.Apply does it: the two ways first, then the mail)
    local function route(list, o)
        BW.Plan(list, ask(o))
        local swap = BS.Plan(list, function(id) return o.mail[id] or 0, { mail = o.mail[id] } end, nil, function() return HOUSE end)
        for i, g in pairs(swap) do list[i] = g end
        return byKey(list), list
    end
    -- At the vendor, at the auction house, and where no house has a price: always the mailbox.
    for _, o in ipairs({ { prices = TODAY, vendor = 0, house = 1200 }, { prices = TODAY }, { prices = {} } }) do
        o.mail = { [WEAVE] = 1 }
        local at, list = route(both(), o)
        local g = at["buy:" .. WEAVE]
        t:ok(g and g.mailbox and g.text == "Take 1 Manual: Mageweave Bandage out of your mailbox", "the manual waits in the mail: " .. tostring(g and g.text))
        t:eq(#list, 3, "and no second step for it")
        t:ok(not at["buy:" .. SILK].mailbox, "the other one is still bought")
        for _, r in ipairs(ns.trader.RouteNeeds(list, function(id) return o.mail[id] or 0, { mail = o.mail[id] } end)) do t:ok(r.id ~= WEAVE, "not on Flow Auctions' list") end
    end
    local list = { vendorStep(THREAD, "Fine Thread", 100, nil, 30), houseStep(THREAD, "Fine Thread", 60, nil, 30) }
    local at = route(list, { prices = { [THREAD] = 60 }, mail = { [THREAD] = 10 } })
    t:eq(at["buy:" .. THREAD].text, "Buy 20 Fine Thread at the auction house (about 12s)", "10 of 30 in the mail: 20 more")
    list = { vendorStep(THREAD, "Fine Thread", 100, nil, 30) }
    at = route(list, { prices = { [THREAD] = 190 }, vendor = 0, house = 3600, mail = { [THREAD] = 10 } })
    t:eq(at["buy:" .. THREAD].text, "Buy 20 Fine Thread from a vendor in Dustwallow Marsh (about 20s)", "at the vendor too")
end)

-- 31 Dec, 15:59: Heavy Silk at 25.9s in Thunder Bluff, about 22s at Balai Lok'Wein. The route goes to Dustwallow Marsh for
-- Razzeric's Tweaking anyway: about 1,330 yards from the vendor.
ns:Register("test", "buy ways: Heavy Silk at the auctioneer you stand at, unless your route passes the vendor", function(t)
    local BW = ns.buyWays
    local vendor = { cont = 1, wx = 0, wy = 0 }
    local function at(quest, house)
        local _, secs = BW.Detour({ vendor }, { { cont = 1, wx = 9000, wy = 0 }, quest }, 11)
        local list = { vendorStep(SILK, "Manual: Heavy Silk Bandage", 2200, 180) }
        BW.Plan(list, ask({ prices = { [SILK] = 2590 }, vendor = secs, house = house, perHour = 23000 }))
        return list[1]
    end
    local g = at({ cont = 1, wx = 1330, wy = 0 }, 0)
    t:eq(g.text, "Buy Manual: Heavy Silk Bandage at the auction house (about 26s)", "4 minutes out of the way for 4 silver: bought where you stand")
    t:eq(#ns.trader.RouteNeeds({ g }, function() return 0 end), 1, "and Flow Auctions offers it")
    g = at({ cont = 1, wx = 150, wy = 0 }, 0)
    t:eq(g.buys.from, "vendor", "a quest beside the vendor: there")
    t:eq(g.otherWay, "The auction house had it for about 26s.", "and it says so")
    g = at({ cont = 1, wx = 1330, wy = 0 }, 1200)
    t:eq(g.buys.from, "vendor", "away from any auction house: the vendor, near a quest of yours")
end)

ns:Register("test", "buy ways: how far, and what your time brings", function(t)
    local BW = ns.buyWays
    t:near(BW.Secs(700, 7), 100, 0.1, "a short way on foot")
    t:near(BW.Secs(9000, 7), 120 + 300, 0.1, "a long one flown")
    local i, secs = BW.Detour({ false, { cont = 1, wx = 7000, wy = 0 }, { cont = 0, wx = 0, wy = 0 } }, { { cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 6930, wy = 0 } }, 7)
    t:ok(i == 2 and math.abs(secs - 20) < 0.1, "from a step you go to anyway: 70 yards there and back")
    t:eq(select(2, BW.Detour({ { cont = 0, wx = 0, wy = 0 } }, { { cont = 1, wx = 0, wy = 0 } }, 7)), 2 * BW.SEA, "across the sea")
    t:eq(BW.Detour({}, {}, 7), nil, "nowhere")
    t:near(BW.RateOf({ { items = {}, total = 20000, secs = 3600 }, { items = {}, total = 0, secs = 3600 } }, function(_, total) return total end), 10000, 0.1, "an hour over all your zones")
    t:eq(BW.RateOf({ { items = {}, total = 20000, secs = 600 } }, function(_, total) return total end), nil, "ten minutes say nothing")
end)

ns:Register("test", "buy ways: the next recipe comes along when the same vendor has it and you can learn it soon", function(t)
    local SP = ns.skillPlan
    t:eq(SP.RecipeDue(225, 201, SP.BUY_ALONG), true, "24 points off: along")
    t:eq(SP.RecipeDue(230, 201, SP.BUY_ALONG), false, "29: not yet")
    t:ok(SP.SameSeller({ npcs = { "Balai Lok'Wein" } }, { npcs = { "Another", "Balai Lok'Wein" } }), "one vendor for both")
    t:ok(not SP.SameSeller({ npcs = { "Balai Lok'Wein" } }, { npcs = { "Another" } }), "two vendors")
end)
