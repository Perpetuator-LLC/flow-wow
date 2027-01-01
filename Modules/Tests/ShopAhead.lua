-- Self-tests for what the steps ahead ask for (26.53.189, Nav/ShopAhead.lua). Same harness as Modules/Tests.lua. The quests, things
-- and places are made up; your bags, prices and money are stood in for by Flow's own functions.

local _, ns = ...

local function stand(list, fn)
    local was = {}
    for i = 1, #list, 3 do was[i] = rawget(list[i], list[i + 1]) list[i][list[i + 1]] = list[i + 2] end
    local ok, err = pcall(fn)
    for i = #list - 2, 1, -3 do list[i][list[i + 1]] = was[i] end
    if not ok then error(err, 0) end
end
local function nop() end

local COOK, EGG, CLAM, CHEESE, HERB = 900610, 900611, 900612, 900613, 900614
local NAMES = { [EGG] = "Test Egg", [CLAM] = "Test Clam", [CHEESE] = "Test Cheese", [HERB] = "Test Herb" }
local MAP = 990187
local function at(x, y, more)
    local pt = { cont = 1, map = MAP, x = 0.5, y = 0.5, wx = x, wy = y or 0 }
    for k, v in pairs(more or {}) do pt[k] = v end
    return pt
end
-- Two towns 12000 yards apart. You stand in the first, by its auction house; a flight leaves it for the second, where the cook is.
local HOUSE, FAR_HOUSE, COOK_AT = at(100, 0, { npc = "Test Auctioneer" }), at(12100, 0, { npc = "Test Auctioneer Two" }), at(12300, 0)
local function cook()
    return { key = "train:Cooking", kind = "accept", provider = "errands", title = "Artisan Cooking", text = "Somebody: accept \"A Test of Taste\"", npcs = { "Somebody" },
        points = { COOK_AT }, takesQuest = COOK, teaches = "Cooking" }
end
local ASKS = { name = "A Test of Taste", items = { { id = EGG, name = NAMES[EGG], want = 12 }, { id = CLAM, name = NAMES[CLAM], want = 10 }, { id = CHEESE, name = NAMES[CHEESE], want = 20 } } }
local function fly() return { key = "fly:Test A>Test B", kind = "flight", before = "train:Cooking", flightFor = "train:Cooking", points = { at(200, 0, { lands = at(12200, 0), flown = 600 }) } } end
local function step(key, x, more)
    local g = { key = key, points = { at(x, 0) }, provider = "questie", title = key }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end

-- What the game would say. o: { held = { [item] = { bags, bank, mail, coming } }, price = { [item] = copper }, vendor = { [item] = { each, points, trip, secs } },
--   spare, pay, houses (points), fast, on, rows (your log's), hands, me, asks = { [quest] = { name, items } }, how = { [quest] = ... } }
local function game(o, fn)
    local SA = ns.shopAhead
    for _, k in ipairs({ "asks", "how", "each", "groups", "last", "why", "way" }) do SA[k] = {} end
    SA.asks[COOK] = ASKS
    for id, a in pairs(o.asks or {}) do SA.asks[id] = a end
    for id, h in pairs(o.how or {}) do SA.how[id] = h end
    stand({ ns, "Paused", function() return false end, ns.nav, "PlayerPos", function() return o.me or at(0) end, ns.nav, "plan", nil, ns.nav, "StepKind", function() return "training" end, ns.nav, "TripSpeed", function() return 10 end,
        ns.nav, "hiddenGoals", {}, ns.db.nav, "hidden", o.hidden or {}, ns.db.nav, "shop", false, ns.questBuy, "On", function() return o.on ~= false end, ns.questBuy, "Rows", function() return o.rows or {}, o.hands or {} end,
        ns.profChoice, "IsFast", function() return o.fast ~= false end, ns.buyLog, "Held", function(id) return (o.held or {})[id] or {} end,
        ns.api, "Count", function(id) return ((o.held or {})[id] or {}).bags or 0 end,
        ns.trader, "DearOf", function() end, ns.rareDrops, "Spare", function() return o.spare or 100000 end, ns.rareDrops, "_pay", function() return o.pay end, ns.mounts, "Have", function() return 1000000 end,
        ns.skillPlan, "BankerPoints", function() return { at(60, 0, { npc = "Test Banker" }) }, { "Test Banker" } end, ns.buyWhere, "Houses", function() return o.over or {} end,
        ns.auction, "NeutralSpot", function() return false end, ns.buySteps, "Mailboxes", function() return { at(120, 0) } end, ns.questBags, "MapName", function() return "Testland" end,
        ns.quests, "IsCompleted", function(_, id) return o.done == id end,
        ns.buyWays, "Ask", function()
            local ask = { perHour = 20000, trips = {}, houses = {} }
            if #(o.houses or { HOUSE }) > 0 then
                ask.houses[1] = { points = o.houses or { HOUSE }, secs = 20, price = function(e) return (o.price or { [EGG] = 300, [CLAM] = 400, [CHEESE] = 100 })[e.id] end }
            end
            function ask.vendor(e)
                local v = (o.vendor or {})[e.id]
                if v then ask.trips[v.trip or 1] = v.secs or 20 end
                return v and { each = v.each, points = v.points, npcs = { "Test Seller" }, trip = v.trip or 1, place = "Testland", sure = true } or nil
            end
            return ask
        end }, fn)
end
local function shops(goals)
    local out = {}
    for _, g in ipairs(goals) do if g.shop then out[#out + 1] = g end end
    return out
end
local function apply(goals) ns.shopAhead.Apply(goals, nop) return shops(goals) end
local function planned(goals, opts, me)
    opts = opts or {}
    opts.areaFirst = false
    local plan, keys = ns.planner:Plan(me or at(0), goals, opts), {}
    for i, e in ipairs(plan or {}) do keys[i] = e.goal.shop and e.goal.shop or e.goal.key end
    return table.concat(keys, " "), plan
end
local function why(id) for _, n in ipairs(ns.shopAhead.looked) do if n.id == tostring(id) then return n.why, n end end end

ns:Register("test", "shop ahead: in a town with an auction house, what the cook over there asks for is bought before the flight", function(t)
    game({}, function()
        local goals = { fly(), cook() }
        t:eq(planned(goals), "fly:Test A>Test B train:Cooking", "before: fly, and come back for the things")
        local made = apply(goals)
        t:eq(#made, 1, "three things, one step")
        local g = made[1]
        t:ok(g and g.text:find("^Buy 3 things for A Test of Taste %(about "), "its words: " .. tostring(g and g.text))
        t:eq(g.cost, 12 * 300 + 10 * 400 + 20 * 100, "what it costs in all")
        t:eq(#g.parts, 3, "a part for each")
        t:eq(#g.details, 3, "and a line for each")
        t:ok(g.serves["train:Cooking"], "it's on the way to the cook: no promise is broken by it")
        local order, plan = planned(goals, { main = true })
        t:eq(order, "ah fly:Test A>Test B train:Cooking", "buy, fly, cook")
        t:eq(plan[1].point.wx, 100, "at the auctioneer here")
        t:ok(plan[1].goal.because.words:find("Somebody in Testland asks for these", 1, true) and plan[1].goal.because.words:find("no other auction house of yours on the way", 1, true),
            "why: " .. tostring(plan[1].goal.because.words))
        t:eq(ns.flightStep.Target(plan).goal.key, "train:Cooking", "the flight is still for the cook")
        t:ok(ns.routeWatch.WayTo(goals, g.key, "train:Cooking"), "a stop on the way, not another step first")
    end)
end)

ns:Register("test", "shop ahead: the shop you were on your way to stays first by the rule every first step has", function(t)
    local SA = ns.shopAhead
    local plan = {}
    for i, x in ipairs({ 1000, 5000, 12000 }) do plan[i] = { goal = { key = "s" .. i }, point = at(x) } end
    local asked
    local function place(o)
        o.far, o.most, o.keys = function(a, b) return math.abs(a.wx - b.wx) end, 3000, { s3 = true }
        local i, pt = SA.Place(plan, { at(-800), at(11900) }, 3, at(0), o)
        return i .. " " .. pt.wx
    end
    t:eq(place({}), "3 11900", "on the way, by what needs it")
    t:eq(place({ kept = true, stays = function(best, cost) asked = string.format("%d %d", best, cost) return true end }), "1 -800", "you were going to the first: it stays while the rule says so")
    t:eq(asked, "0 1600", "the yards it's asked about")
    t:eq(place({ kept = true, stays = function() return false end }), "3 11900", "and not when it doesn't")
end)

ns:Register("test", "shop ahead: Flow Auctions lists every thing of the step, and what's in your mail isn't bought again", function(t)
    game({ held = { [EGG] = { mail = 5 }, [CLAM] = { bags = 10 } } }, function()
        local goals = { cook() }
        local g = apply(goals)[1]
        t:eq(#g.parts, 2, "the clams are in your bags")
        local rows = ns.trader.RouteNeeds(g.parts, function(id) if id == EGG then return 5, { mail = 5 } end return 0, {} end)
        local by = {}
        for _, r in ipairs(rows) do by[r.id] = r.qty end
        t:ok(by[EGG] == 7 and by[CHEESE] == 20, "7 eggs and 20 cheese to buy")
        t:ok(not ns.buySteps.LooksBought(g), "the step says what it buys")
        t:ok(ns.buySteps.NoteLines(g) ~= nil, "and who buys it")
    end)
    -- All bought, and in the mailbox.
    game({ held = { [EGG] = { mail = 12 }, [CLAM] = { coming = 10 }, [CHEESE] = { bags = 20 } } }, function()
        local goals = { fly(), cook() }
        local g = apply(goals)[1]
        t:ok(g and g.mailbox and g.text == "Take 2 things out of your mailbox for A Test of Taste", "then they come out of your mailbox: " .. tostring(g and g.text))
        t:eq(planned(goals), "mail fly:Test A>Test B train:Cooking", "before you fly")
    end)
end)

ns:Register("test", "shop ahead: nothing to buy, half in the bank, too little gold", function(t)
    game({ held = { [EGG] = { bags = 12 }, [CLAM] = { bags = 30 }, [CHEESE] = { bags = 20 } } }, function()
        t:eq(#apply({ cook() }), 0, "you have it all: no step")
        t:eq(why(COOK), "have", "and it says so")
    end)
    game({ held = { [EGG] = { bags = 2, bank = 4 }, [CLAM] = { bags = 10 }, [CHEESE] = { bags = 20 } } }, function()
        local goals = { fly(), cook() }
        local made = apply(goals)
        t:eq(#made, 2, "six at the auction house, four in the bank")
        local by = {}
        for _, g in ipairs(made) do by[g.shop] = g end
        t:ok(by.bank and by.bank.fetch[EGG] == 4 and by.bank.text == "Take 4 Test Egg out of your bank: A Test of Taste", "the bank's four: " .. tostring(by.bank and by.bank.text))
        t:ok(by.ah and by.ah.parts[1].buys.need == 6, "six to buy")
        t:eq(planned(goals), "ah bank fly:Test A>Test B train:Cooking", "both before the flight")
    end)
    game({ spare = 5000 }, function()
        local goals = { fly(), cook() }
        t:eq(#apply(goals), 0, "more than you can spare: no step")
        t:eq(why(COOK), "dear", "why not")
        t:ok(ns:Get("stepNote", "shop ahead").now(goals[2]) ~= nil, "the cook's step says it")
    end)
    -- A lesson on the route is paid first.
    game({ spare = 5000, price = { [EGG] = 100, [CLAM] = 100, [CHEESE] = 100 } }, function()
        stand({ ns.mounts, "Have", function() return 5000 end }, function()
            t:eq(#apply({ cook(), step("train:class", 10, { cost = 2000 }) }), 0, "4200 of the 3000 left after the lesson")
        end)
    end)
end)

ns:Register("test", "shop ahead: the auction house comes after the flight, or there's none near enough", function(t)
    game({ houses = { FAR_HOUSE } }, function()
        local goals = { fly(), cook() }
        apply(goals)
        t:eq(planned(goals), "fly:Test A>Test B ah train:Cooking", "where you land: bought there")
    end)
    game({ houses = { HOUSE, FAR_HOUSE } }, function()
        local goals = { fly(), cook() }
        apply(goals)
        local _, plan = planned(goals, { main = true })
        t:eq(plan[1].point.wx, 100, "one in both towns, as near: here, first")
        t:ok(not plan[1].goal.because.words:find("no other auction house", 1, true), "and it doesn't say there's none over there")
    end)
    game({ houses = { at(-30000, 0) } }, function()
        local goals = { fly(), cook() }
        local g = apply(goals)[1]
        local order, plan = planned(goals)
        t:eq(order, "fly:Test A>Test B train:Cooking", "a very long way back: never")
        t:ok(plan.left[g.key] and ns.whyOff.Words(plan.left[g.key], {}) == ns.shopAhead.WHY.far, "and /flow nav why says it")
    end)
end)

ns:Register("test", "shop ahead: what a quest asks for is read from its data, a number only where its words have one", function(t)
    local SA = ns.shopAhead
    local raw = { Id = COOK, name = "A Test of Taste", ObjectiveData = { { Type = "item", Id = EGG }, { Type = "monster", Id = 5 }, { Type = "item", Id = CHEESE }, { Type = "item", Id = HERB } } }
    local items = SA.Items(raw, "Bring me 12 Test Eggs and twenty Test Cheese, and a herb.", function(id) return NAMES[id], id == EGG and "Your Egg" or nil end)
    t:ok(#items == 3 and items[1].want == 12 and items[1].name == "Your Egg" and items[2].want == 20, "two with their numbers, your game's name first")
    t:eq(items[3].want, nil, "nothing guessed for the herb")
    t:eq(#SA.Items(nil, nil, nop), 0, "no quest data: nothing")
    -- The quest of a profession you raise is bought for as far as it's known; another only when all of it is.
    game({ asks = { [COOK] = { name = raw.name, items = items }, [900621] = { name = "Test Stew", items = items } }, price = { [EGG] = 10, [CHEESE] = 10, [HERB] = 10 } }, function()
        local goals = { cook(), step("pickup:900621", 300) }
        local made = apply(goals)
        t:ok(#made == 1 and #made[1].parts == 2 and made[1].parts[1].buys.need == 12, "the eggs and the cheese")
        t:eq(why(900621), nil, "the other isn't looked at")
    end)
    game({ held = { [EGG] = { bags = 12 }, [CLAM] = { bags = 10 }, [CHEESE] = { bags = 20 } } }, function()
        t:eq(#apply({ cook() }), 0, "you have it all")
        t:eq(#SA.Wants(), 3, "and it's kept for the cook")
    end)
    game({ done = COOK, held = { [EGG] = { bags = 12 }, [CLAM] = { bags = 10 }, [CHEESE] = { bags = 20 } } }, function()
        apply({ cook() })
        t:eq(#SA.Wants(), 0, "until the quest is done")
    end)
end)

ns:Register("test", "shop ahead: two steps that want the same thing share what you have", function(t)
    local SA = ns.shopAhead
    local function need(id, n) return { id = id, items = { { id = EGG, want = n } } } end
    local list = SA.Share({ need("a", 5), need("b", 4) }, function() return { bags = 6, bank = 1, mail = 1 } end, function() return 1 end)
    local a, b = list[1].items[1], list[2].items[1]
    t:ok(a.bags == 5 and a.left == 0, "the first has five of the bags' six, one kept for another step")
    t:ok(b.bags == 0 and b.bank == 1 and b.mail == 1 and b.left == 2, "the second the bank's, the mail's, and two to buy")
    game({ price = { [EGG] = 10 }, asks = { [900620] = { name = "Test Omelette", items = { { id = EGG, name = NAMES[EGG], want = 4 } } } }, how = { [900620] = { items = {}, others = {} } },
        held = { [EGG] = { bags = 3 }, [CLAM] = { bags = 10 }, [CHEESE] = { bags = 20 } } }, function()
        local goals = { cook(), step("pickup:900620", 300) }
        local made = apply(goals)
        t:ok(#made == 1 and #made[1].parts == 1, "one step, one thing")
        t:eq(made[1].parts[1].buys.need, 13, "12 and 4 less the 3 in your bags")
        t:eq(made[1].text, ns.buyWays.HouseWords(13, NAMES[EGG], 130, ns.auction.Money) .. ": 2 quests", "for both")
    end)
end)

ns:Register("test", "shop ahead: a vendor that's cheaper is where it's bought", function(t)
    game({ vendor = { [CHEESE] = { each = 20, points = { at(150, 0) } } } }, function()
        local goals = { fly(), cook() }
        local by = {}
        for _, g in ipairs(apply(goals)) do by[g.shop] = g end
        t:ok(by.vendor and by.vendor.parts[1].item == CHEESE and by.vendor.parts[1].buys.from == "vendor", "the cheese from its vendor")
        t:ok(by.ah and #by.ah.parts == 2, "the rest at the auction house")
        t:eq(planned(goals), "ah vendor fly:Test A>Test B train:Cooking", "both on the way out")
    end)
    game({ houses = {} }, function()
        t:eq(#apply({ cook() }), 0, "no auction house known and no vendor: nothing")
        t:eq(why(COOK), "nowhere", "and why")
    end)
end)

-- A quest to pick up that wants 10 herbs. each: seconds one takes to get; spots: where
local PICK = 900630
local function pickup(each, spots, more)
    local o = { price = { [HERB] = 20 }, asks = { [PICK] = { name = "Test Herbs", items = { { id = HERB, name = NAMES[HERB], want = 10 } } } },
        how = { [PICK] = { items = { [HERB] = { secs = each, spots = spots } }, others = {} } } }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
end
ns:Register("test", "shop ahead: any other quest buys only what's cheaper than gathering it, and not what comes along anyway", function(t)
    local field = { at(2000, 3000), at(2050, 3050) }
    game(pickup(60, field), function()
        local goals = { step("pickup:" .. PICK, 300) }
        t:eq(#apply(goals), 1, "ten minutes of gathering against 2 silver: bought")
        t:eq(why(PICK), "quicker", "why")
    end)
    game(pickup(60, field, { price = { [HERB] = 2000 } }), function()
        t:eq(#apply({ step("pickup:" .. PICK, 300) }), 0, "2 gold for it: gathered")
        t:eq(why(PICK), "gather", "why not")
    end)
    game(pickup(60, field, { pay = 100 }), function()
        t:eq(#apply({ step("pickup:" .. PICK, 300) }), 0, "more than the quest gives")
        t:eq(why(PICK), "pay", "why not")
    end)
    game(pickup(60, field), function()
        t:eq(#apply({ step("pickup:" .. PICK, 300), { key = "900631:1", kind = "kill", points = field } }), 0, "you're sent to kill what drops it")
        t:eq(why(PICK), "along", "why not")
    end)
    ns.shopAhead.how[PICK] = nil
    game(pickup(60, field, { how = {} }), function()
        t:eq(#apply({ step("pickup:" .. PICK, 300) }), 0, "not known yet how it's got: nothing is said")
        t:eq(why(PICK), "looking", "it's being looked at")
    end)
    game(pickup(60, field, { how = { [PICK] = { items = {}, others = {} } } }), function()
        t:eq(#apply({ step("pickup:" .. PICK, 300) }), 1, "no way to get it known but buying it")
    end)
end)

ns:Register("test", "shop ahead: what a quest in your log still asks for, in place of its step at the auction house", function(t)
    local id = 900640
    local rows = { { id = id, title = "Test Cure", level = 30, objectives = { { i = 1, itemId = HERB, name = NAMES[HERB], left = 5 } } } }
    local spot = { key = id .. ":1", kind = "collect", item = HERB, points = { at(5000, 900) }, provider = "questie" }
    local function goals() return { spot, step(id .. ":done", 400), { key = "qbuy:" .. id .. ":1", item = HERB, optional = true, points = { HOUSE } } } end
    local function has(list, key) for _, g in ipairs(list) do if g.key == key then return true end end return false end
    game({ rows = rows, price = { [HERB] = 30 }, held = { [HERB] = { bags = 3 } } }, function()
        local list = goals()
        local made = apply(list)
        t:ok(#made == 1 and made[1].parts[1].buys.need == 5, "five to buy; the three in your bags count")
        t:ok(not has(list, "qbuy:" .. id .. ":1"), "one step for it, not two")
        t:ok(has(list, id .. ":1"), "where to collect it stays")
    end)
    game({ rows = rows, price = { [HERB] = 30000 } }, function()
        local list = goals()
        t:eq(#apply(list), 0, "far too much: not bought")
        t:ok(not has(list, "qbuy:" .. id .. ":1"), "nor offered")
    end)
    game({ rows = rows, price = { [HERB] = 30 } }, function()
        local list = { { key = "qbuy:" .. id .. ":1", item = HERB, optional = true, points = { HOUSE } } }
        t:eq(#apply(list), 0, "none of the quest's steps is on your route")
        t:eq(#list, 1, "the optional step stays as it was")
        list = goals()
        list[1].deps = { "qbuy:" .. id .. ":1" }
        t:eq(#apply(list), 0, "a step that waits for the buying one (a writ's)")
        t:ok(has(list, "qbuy:" .. id .. ":1"), "keeps it")
        list[1].deps = nil
    end)
    -- What a finished quest hands in isn't used for another.
    game({ hands = { [EGG] = 12 }, held = { [EGG] = { bags = 12 }, [CLAM] = { bags = 10 }, [CHEESE] = { bags = 20 } } }, function()
        local g = apply({ cook() })[1]
        t:ok(g and g.parts[1].buys.need == 12, "twelve more eggs: those in your bags are another quest's")
    end)
end)

ns:Register("test", "shop ahead: a profession with its buying off, and the switch off", function(t)
    game({ fast = false }, function()
        t:eq(#apply({ cook() }), 0, "its buying is off: nothing")
        t:eq(why(COOK), "off", "and why")
    end)
    game({ on = false }, function()
        local goals = { fly(), cook() }
        t:eq(#apply(goals), 0, "the switch is off: nothing for any step")
        t:eq(#goals, 2, "and the steps are as they were")
    end)
end)

ns:Register("test", "shop ahead: a step that has come up stays, and leaving without buying ends it there", function(t)
    local SA = ns.shopAhead
    local field = { at(2000, 3000) }
    game(pickup(60, field), function()
        local goals = { step("pickup:" .. PICK, 9000) }
        local key = apply(goals)[1].key
        planned(goals, { main = true })
        local offers = ns.db.nav.shop.offers
        t:ok(offers[key] and offers[key].first, "it was first on your route")
        local keep = SA.Wants()[1]
        t:ok(keep and keep.id == HERB and keep.count == 10, "what it buys is kept in your bags: " .. tostring(keep and keep.id) .. " x" .. tostring(keep and keep.count))
        -- The price goes up a little: now gathering would be cheaper.
        SA.how[PICK].items[HERB].secs = 1
        goals = { step("pickup:" .. PICK, 9000) }
        local again = apply(goals)
        t:ok(#again == 1 and again[1].key == key, "it stays, with the same name")
        t:eq(why(PICK), "offered", "why")
        SA.Track(at(0), 1000)
        t:ok(offers[key].near, "you're there")
        SA.Track(at(900), 1001)
        t:ok(offers[key], "not far yet")
        SA.Track(at(5000), 1002)
        t:ok(offers[key] == nil and ns.db.nav.shop.left[tostring(PICK)] ~= nil, "you left without buying")
        SA.how[PICK].items[HERB].secs = 60
        ns.db.nav.shop.left[tostring(PICK)].t = time()
        goals = { step("pickup:" .. PICK, 9000) }
        apply(goals)
        t:eq(planned(goals), "pickup:" .. PICK, "back in that town: not asked again")
    end)
    game(pickup(60, field, { houses = { HOUSE, FAR_HOUSE } }), function()
        ns.db.nav.shop = { left = { [tostring(PICK)] = { cont = 1, wx = 100, wy = 0, t = time() } } }
        local goals = { step("pickup:" .. PICK, 12300) }
        apply(goals)
        local order, plan = planned(goals)
        t:ok(order == "ah pickup:" .. PICK and plan[1].point.wx == 12100, "another town on the way: there")
    end)
end)

ns:Register("test", "shop ahead: a step you skipped stays away, for all it was for", function(t)
    local hidden = {}
    game({ hidden = hidden }, function()
        local goals = { fly(), cook() }
        local key = apply(goals)[1].key
        planned(goals, { main = true })
        hidden[key] = 1
        goals = { fly(), cook() }
        t:eq(#apply(goals), 0, "not on the route")
        t:ok(ns.nav.hiddenGoals[1] and ns.nav.hiddenGoals[1].key == key, "it's with the steps you skipped, to bring back")
        t:eq(why(COOK), "skipped", "why")
        hidden[key] = nil
        t:eq(#apply({ fly(), cook() }), 1, "brought back")
    end)
end)

ns:Register("test", "shop ahead: a step over the sea is bought for before the crossing, unless there's an auction house over there", function(t)
    local function goals()
        local c = cook()
        c.points = { { cont = 0, map = MAP, x = 0.5, y = 0.5, wx = 500, wy = 0 } }
        return { step("cross:0", 900, { provider = "crossing", toCont = 0, land = { cont = 0, wx = 0, wy = 0 } }), c }
    end
    game({}, function()
        local list = goals()
        apply(list)
        t:eq(planned(list), "ah cross:0", "before you board")
    end)
    game({ over = { { cont = 0, map = MAP, x = 0.5, y = 0.5, wx = 800, wy = 0 } } }, function()
        local list = goals()
        t:eq(#apply(list), 0, "one near where you land: later")
        t:eq(why(COOK), "later", "why")
    end)
end)

ns:Register("test", "shop ahead: it never goes before your own pick, nor stops what you're doing", function(t)
    game({}, function()
        local goals = { step("mine", 5000), cook() }
        apply(goals)
        t:eq(planned(goals, { first = "mine", picks = { mine = true } }):match("^%S+"), "mine", "your pick first")
        goals = { step("here", 20), cook() }
        apply(goals)
        t:eq(planned(goals), "here ah train:Cooking", "the step you stand at first")
    end)
end)

ns:Register("test", "shop ahead: an error in it leaves the route as it was", function(t)
    local SA = ns.shopAhead
    game({}, function()
        stand({ SA, "Share", function() error("on purpose", 0) end, ns.problems, "Note", nop }, function()
            ns.fallBack.OnPurpose(function()
                local goals = { fly(), cook(), { key = "qbuy:1:1", points = { HOUSE }, optional = true } }
                t:eq(#apply(goals), 0, "no step of its own")
                t:eq(#goals, 3, "every other step is there")
            end)
        end)
        local goals = { fly(), cook() }
        apply(goals)
        stand({ SA, "Place", function() error("on purpose", 0) end, ns.problems, "Note", nop }, function()
            ns.fallBack.OnPurpose(function() t:eq(planned(goals), "fly:Test A>Test B train:Cooking", "the route is planned without it") end)
        end)
    end)
end)

ns:Register("test", "shop ahead: the words of both factions' places come from the data, and the diagnostics say what was weighed", function(t)
    game({}, function()
        local c = cook()
        c.npcs = { "Someone Else" }
        local goals = { c }
        local g = apply(goals)[1]
        t:ok(g.because.words:find("^Someone Else in Testland asks for these"), "who asks is whoever your side's quest has")
        planned(goals, { main = true })
        local text = table.concat(ns.shopAhead.Lines(), "\n")
        t:ok(text:find("A Test of Taste", 1, true) and text:find("auction house", 1, true) and text:find(ns.shopAhead.WHY.must, 1, true), "what, where and why: " .. text)
    end)
end)

ns:Register("test", "click: Buy what my route needs, in the Flow Router's menu and Flow Settings", function(t)
    local QB, row = ns.questBuy, nil
    stand({ ns.db.nav, "questBuy", nil, ns.nav, "Ticked", nop, ns.profChoice, "Shown", nop }, function()
        for _, it in ipairs(ns.menu:RouteItems()) do if it.buyAhead then row = it end end
        t:ok(row and row.checked and row.text == QB.LABEL, "the row, ticked until you say otherwise")
        t:runs("a click", row.func)
        row.refresh(row)
        t:ok(not QB.On() and not row.checked, "off")
        t:runs("another", row.func)
        row.refresh(row)
        t:ok(QB.On() and row.checked, "on again")
        ns.db.nav.questBuy = false
        t:ok(not QB.On(), "one who had turned off \"Offer the auction house for a quest's materials\" has it off")
    end)
end)

ns:Register("test", "shop ahead: a profession's buying goes by the switch until you've chosen for it yourself", function(t)
    local PC, PF, pr = ns.profChoice, ns.profFocus, ns.db.prof
    local on = true
    stand({ ns.questBuy, "On", function() return on end, PF, "testing", true, pr, "focus", { on = true, picks = { Cooking = true } }, pr, "choice", {} }, function()
        t:ok(PF.Buying(), "professions mode, nothing chosen: bought")
        on = false
        t:ok(not PF.Buying(), "the switch off: not")
        on = true
        pr.choice.Cooking = PC.ASGO
        t:ok(not PF.Buying(), "you chose not to buy for it: that stays")
        on = false
        pr.choice.Cooking = PC.FAST
        t:ok(PF.Buying(), "you chose to: that stays too")
        pr.focus.buy = false
        t:ok(not PF.Buying(), "the mode's own tick is yours")
    end)
    stand({ pr, "choice", {} }, function() t:ok(not PC.IsFast("Cooking"), "not focused and nothing chosen: nothing is bought") end)
    -- An aim picked for a craft you've chosen nothing for.
    local set
    stand({ pr, "choice", {}, pr, "aimAt", {}, ns.db.crafting, "aim", {}, ns.questBuy, "On", function() return on end, PC, "CantGather", nop, PC, "Shown", nop, PC, "Refresh", nop,
        PC, "Set", function(_, m) set = m end, PC, "Mine", function() return pr.choice.Cooking or PC.NOTNOW end }, function()
        on = true
        PC.Aimed("Cooking", "pace")
        t:eq(set, PC.FAST, "raised now, with the switch on: its materials are bought")
        on = false
        PC.Aimed("Cooking", "pace")
        t:eq(set, PC.ASGO, "off: gathered")
        on, pr.choice.Cooking = true, PC.ASGO
        set = nil
        PC.Aimed("Cooking", "cap")
        t:eq(set, nil, "you had chosen not to buy: another aim doesn't change that")
    end)
end)

-------------------------------------------------------------------------------
-- What a step takes is kept (26.53.194)
-------------------------------------------------------------------------------
ns:Register("test", "shop ahead: what you bought by hand for a step ahead is kept: not sold, not banked, not eaten, not used up in a craft", function(t)
    local SA, RK, B = ns.shopAhead, ns.routeKeep, ns.banker
    local held = { [EGG] = { bags = 12 }, [CLAM] = { bags = 10 }, [CHEESE] = { bags = 25, bank = 5 } }
    local function look(o, fn) o.held = o.held or held game(o, function()
        stand({ ns.skillPlan, "BankCount", function(id) return (o.held[id] or {}).bank or 0 end, ns.quests, "InLog", function() return false end }, fn) end) end
    for _, o in ipairs({ {}, { on = false }, { fast = false } }) do
        look(o, function()
            t:eq(#apply({ cook() }), 0, "nothing to buy, nothing to fetch")
            local wants = RK.Merge({ SA.Wants() })
            t:ok(wants[EGG] and wants[EGG].n == 12 and wants[CLAM].n == 10 and wants[CHEESE].n == 20, "all three are kept, with buying on or off")
            t:eq(wants[EGG].reason, "for A Test of Taste, which you're about to take", "and why")
            local v = RK.Verdict({ id = EGG }, wants, true)
            t:ok(v.action == "keep", "the seller and the auction house leave them")
            -- The bank: a material a profession keeps for later goes in, one the route takes doesn't, and what's over does.
            local function row(rule, count, stacks) return { id = EGG, name = "Test Egg", action = "keep", rule = rule, reason = v.reason, kind = "Trade Goods: Meat", count = count, stacks = stacks } end
            t:eq(#B.Pick({ row("professionMaterial", 12, 1) }, {}, {}), 1, "before: kept for Cooking, so put away")
            t:eq(#B.Pick({ row("routeKeep", 12, 1) }, {}, {}), 0, "now: it stays with you")
            local list = B.Pick({ row("routeKeep", 12, 1), row("professionMaterial", 40, 2) }, {}, {})
            t:ok(#list == 1 and list[1].stacks == 2 and list[1].keepStacks == 1, "40 more of them: those go, one stack stays")
            t:ok(SA.Bags(EGG) == 0 and SA.Bags(CHEESE) == 5 and SA.Bank(CHEESE) == 5, "crafts and your food buttons see only what's over")
            t:eq(SA.Bags(HERB), 0, "a thing nobody asks for: as many as you have")
        end)
    end
    look({}, function()
        apply({ cook() })
        apply({ step("somewhere", 500) })
        t:eq(#SA.Wants(), 0, "the step is gone: the usual rules again")
    end)
    -- Two quests that want eggs: both are counted.
    look({ asks = { [900620] = { name = "Test Omelette", items = { { id = EGG, name = NAMES[EGG], want = 4 } } } }, how = { [900620] = { items = {}, others = {} } } }, function()
        apply({ cook(), step("pickup:900620", 300) })
        t:eq(RK.Merge({ SA.Wants() })[EGG].n, 16, "12 and 4")
    end)
end)

ns:Register("test", "shop ahead: Batch and the food buttons go by what's over", function(t)
    local SA = ns.shopAhead
    stand({ SA, "Bags", function(id) return id == EGG and 3 or 0 end }, function()
        local rows = ns.craftBatch.Rows({ ["Test Omelet"] = { reagents = { [EGG] = 1 } }, ["Test Soup"] = { reagents = { [CLAM] = 1 } } })
        t:ok(#rows == 1 and rows[1].count == 3, "three over: three omelets, and no soup of the cook's clams")
    end)
    local gen = SA.spokenGen
    game({ held = { [CHEESE] = { bags = 20 } } }, function()
        apply({ cook() })
        SA.Spoken()
        t:ok(SA.spokenGen > gen, "another list: the food is picked again")
    end)
end)

ns:Register("test", "shop ahead: what's in the bank comes out at the last bank before it's needed, buying on or off", function(t)
    local held = { [EGG] = { bank = 12 }, [CLAM] = { bags = 10 }, [CHEESE] = { bags = 20 } }
    game({ held = held, on = false }, function()
        local goals = { fly(), cook() }
        t:eq(#apply(goals), 1, "a step to take them out")
        t:eq(planned(goals), "bank fly:Test A>Test B train:Cooking", "the only bank is here: before you fly")
    end)
    game({ held = held }, function()
        stand({ ns.skillPlan, "BankerPoints", function() return { at(60, 0, { npc = "Test Banker" }), at(12250, 0, { npc = "Test Banker Two" }) }, { "Test Banker" } end }, function()
            local goals = { fly(), cook() }
            apply(goals)
            t:eq(planned(goals), "fly:Test A>Test B bank train:Cooking", "one beside the cook: there")
        end)
    end)
end)

ns:Register("test", "shop ahead: the whole trip: shop, bank, fly, and over there the cook first", function(t)
    local function errand() return { key = "bank", provider = "banker", optional = true, errand = true, points = { at(60), at(12260) } } end
    game({}, function()
        local goals = { fly(), cook(), errand() }
        apply(goals)
        t:eq(planned(goals, { main = true }), "ah bank fly:Test A>Test B train:Cooking", "in the first town, in one order from the start")
    end)
    -- Landed, the things in the bags (bought by hand: Flow never saw it).
    local held = { [EGG] = { bags = 12 }, [CLAM] = { bags = 10 }, [CHEESE] = { bags = 20 } }
    game({ held = held, me = at(12200) }, function()
        local goals = { cook(), errand() }
        t:eq(#apply(goals), 0, "nothing to buy or fetch")
        t:eq(planned(goals, { main = true }, at(12200)), "train:Cooking bank", "the cook, then the bank")
        t:eq(ns.shopAhead.Bags(EGG), 0, "and the eggs are spoken for")
    end)
end)
