-- Self-tests for where a thing is bought: where the route goes (26.53.198, Nav/BuyWhere.lua). Same harness as Modules/Tests.lua.
--
-- In Gadgetzan, just learned Artisan Cooking; the route: hand in, hearthstone to Grom'gol, fly to Hammerfall; 15 Tender Wolf Meat to buy.
-- "Thunder Bluff" was its place.

local _, ns = ...

local function stand(list, fn)
    local was = {}
    for i = 1, #list, 3 do was[i] = rawget(list[i], list[i + 1]) list[i][list[i + 1]] = list[i + 2] end
    local ok, err = pcall(fn)
    for i = #list - 2, 1, -3 do list[i][list[i + 1]] = was[i] end
    if not ok then error(err, 0) end
end
-- Yards, about where they are: continent 1 and 0.
local function at(cont, x, y, zone, more)
    local pt = { cont = cont, wx = x, wy = y, map = 990200, zone = zone }
    for k, v in pairs(more or {}) do pt[k] = v end
    return pt
end
local GADGET, BLUFF = at(1, -7150, -3800, "Tanaris"), at(1, -1200, 50, "Thunder Bluff")
local GROM, HAMMER, UNDER = at(0, -12400, 200, "Stranglethorn Vale"), at(0, -950, -3530, "Arathi Highlands"), at(0, 1600, 240, "Undercity")
local WOLF = "need:12208"

local function meat(more)
    local g = { key = WOLF, provider = "skillplan", kind = "buy", points = { BLUFF }, text = "Buy 15 Tender Wolf Meat at the auction house (about 24s)",
        buys = ns.skillPlan.AuctionBuys(12208, "Tender Wolf Meat", 15, 160, nil, "Cooking") }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function craft() return { key = "craft:Cooking:Tender Wolf Steak", kind = "craft", anywhere = true, points = { GADGET }, deps = { WOLF }, text = "Make 15 Tender Wolf Steak" } end
local function step(key, pt, text) return { key = key, provider = "questie", points = { pt }, text = text or key } end
local HAND, HEARTH = step("900631:done", GADGET, "Turn in: Test Errand"), { key = "cross:0", toCont = 0, text = "Hearthstone to Grom'gol", points = { at(1, -7150, -3800, nil, { lands = GROM }) } }
local FLY = { key = "fly:Grom'gol>Hammerfall", before = "900632:1", text = "Fly to Hammerfall", points = { at(0, -12420, 150, nil, { lands = HAMMER }) } }
local FIELD = step("900632:1", at(0, -1000, -3300, "Arathi Highlands"), "Kill Test Ogres")
local CITY = step("900633:done", at(0, 1650, 300, "Undercity"), "Turn in: Test Letter")
local function row(g) return { goal = g, point = g.points[1] } end
local function plan(list) local out = {} for i, g in ipairs(list) do out[i] = row(g) end return out end

-- the route's steps and what's to buy -> WH.Plan's answers. o: { secs, speed, beside, free, was, plan, me }
local function look(route, more, o)
    o = o or {}
    local steps = {}
    for _, g in ipairs(route) do steps[#steps + 1] = g end
    for _, g in ipairs(more) do steps[#steps + 1] = g end
    local speed = 10
    return ns.buyWhere.Plan(steps, { me = o.me or GADGET, plan = o.plan or plan(route), was = o.was or {}, leads = ns.planner.LeadsTo,
        far = function(a, b)
            a = a.lands or a
            return a.cont == b.cont and ns.buyWays.Secs(math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2), speed) * speed or math.huge
        end,
        most = function() return (o.secs or ns.shopAhead.SECS) * speed end,
        free = function(g) return o.free == g.key end,
        houses = function() return o.houses or { BLUFF, UNDER } end, points = function(g) return g.points end,
        place = function(pt) return pt.zone end, beside = function() return o.beside or false end })
end
local function find(list, key) for _, g in ipairs(list) do if g.key == key then return g end end end

ns:Register("test", "buy where: in Gadgetzan, bound for Grom'gol and Hammerfall, no step pulls you to Thunder Bluff", function(t)
    local route = { HAND, HEARTH, FLY, FIELD }
    local mine = meat()
    local steps, held = look(route, { mine, craft() })
    t:eq(find(steps, WOLF), nil, "no auction house on that way: it's not on the route")
    t:eq(held[1] and held[1].blockedBy, "it waits until your route passes an auction house (the nearest to it is in Undercity)", "and says why")
    t:ok(mine.blockedBy == nil and mine.points[1] == BLUFF, "the maker's own step isn't changed")
    local kept, waiting = ns.nav.HoldForDropped(steps, { [WOLF] = held[1] })
    t:ok(#kept == 4 and waiting[1].blockedBy:find("^first: Buy 15 Tender Wolf Meat"), "what needs it waits with it")
    -- The same with a quest to hand in at the Undercity after it: there.
    steps, held = look({ HAND, HEARTH, FLY, FIELD, CITY }, { meat(), craft() })
    local g = find(steps, WOLF)
    t:ok(#held == 0 and g and #g.points == 1 and g.points[1] == UNDER, "the auction house the route comes to, over the sea")
    t:eq(g.text, "Buy 15 Tender Wolf Meat at the auction house in Undercity (about 24s)", "the step names it")
    t:eq(g.buys.words(5, 800):find("in Undercity", 1, true) ~= nil, true, "also when it's for fewer")
    t:ok(g.whereWords:find("Your route passes there: after \"Kill Test Ogres\"", 1, true) or g.whereWords:find("after \"Turn in: Test Letter\"", 1, true), "and when: " .. tostring(g.whereWords))
end)

ns:Register("test", "buy where: in a town with one, beside the auction house, it's bought there and then", function(t)
    local near = at(1, -1250, 100, "Thunder Bluff")
    local steps, held, rows = look({ step("900631:done", at(1, -1300, 200)), step("field", at(1, -2500, -1900)) }, { meat() }, { me = near })
    t:ok(#held == 0 and find(steps, WOLF).points[1] == BLUFF and rows[1].at <= 2, "here, first or second")
    local stone = { key = "cross:0", toCont = 0, text = "Hearthstone", points = { at(1, -1250, 100, nil, { lands = GROM }) } }
    steps, held = look({ stone, FIELD }, { meat() }, { me = near })
    t:ok(#held == 0 and find(steps, WOLF).points[1] == BLUFF, "the rest over the sea: here, before you cross")
end)

ns:Register("test", "buy where: where the crossing or your hearthstone puts you down counts", function(t)
    local boat = { key = "cross:0", toCont = 0, text = "Zeppelin to Undercity", land = at(0, 1500, 300, "Undercity"), points = { at(1, -7150, -3800) } }
    local steps, held, rows = look({ HAND, boat, step("north", at(0, 2900, 900)) }, { meat() })
    t:ok(#held == 0 and find(steps, WOLF).points[1] == UNDER and rows[1].at == 3, "there, before you go on")
    t:eq(boat.points[1].lands, nil, "the crossing's own step isn't changed")
end)

ns:Register("test", "buy where: nothing else to do, put first, or on your way to it: a step like any other", function(t)
    local steps, held = look({}, { meat(), craft() })
    t:ok(#held == 0 and find(steps, WOLF).points[1] == BLUFF and #steps == 2, "nothing else: go and buy it")
    steps, held = look({ { key = "bank", optional = true, points = { GADGET } }, HEARTH }, { meat(), craft() })
    t:ok(#held == 0 and #steps == 4, "the bank and a hearthstone aren't something else to do")
    steps, held = look({ HAND, FIELD }, { meat() }, { free = WOLF })
    t:ok(#held == 0 and find(steps, WOLF).points[1] == BLUFF, "your own pick, or on your way")
    local WH, LP, g = ns.buyWhere, ns.loginPromise, meat()
    stand({ ns.nav, "trip", nil, LP, "Pending", function() return nil, false end }, function()
        t:ok(not WH.Going(g, "900631:done") and WH.Going(g, WOLF), "on your way: it leads the route")
        ns.nav.trip = { key = WOLF, why = "flight" }
        t:ok(WH.Going(g, "900631:done"), "a flight was taken for it")
        ns.nav.trip = nil
        LP.Pending = function(present) return present[WOLF] and WOLF end
        t:ok(WH.Going(g, nil), "it led when you logged out")
    end)
end)

ns:Register("test", "buy where: a profession that professions mode raises may take you further out of the way", function(t)
    local route = { HEARTH, FLY, FIELD }
    t:eq(#select(2, look(route, { meat() })), 1, "usually: no")
    local steps, held = look(route, { meat() }, { secs = ns.shopAhead.MUST_SECS })
    t:ok(#held == 0 and find(steps, WOLF).points[1] == UNDER, "raising Cooking: Hammerfall, then the Undercity")
end)

ns:Register("test", "buy where: with a pointer of their own your professions don't go there before your route does", function(t)
    local _, held = look({ HAND, HEARTH, FLY, FIELD, CITY }, { meat() }, { beside = true })
    t:ok(held[1] and held[1].blockedBy:find("^at the auction house in Undercity, when your route is there: after \"") ~= nil, tostring(held[1] and held[1].blockedBy))
    local steps = look({ CITY }, { meat() }, { beside = true, me = at(0, 1560, 200) })
    t:ok(find(steps, WOLF) ~= nil, "once you're there, it does")
end)

ns:Register("test", "buy where: the place stays while another is hardly nearer", function(t)
    local a, b = at(1, 0, 100, "A"), at(1, 3000, 100, "B")
    local route = { step("one", at(1, 0, 0)), step("two", at(1, 3000, 0)) }
    local function place(was) return find(look(route, { meat() }, { me = at(1, -500, 0), houses = { a, b }, was = was }), WOLF).points[1].zone end
    t:ok(place() == "A" and place({ [WOLF] = b }) == "B" and place({ [WOLF] = a }) == "A", "both on the way: the one it was")
end)

ns:Register("test", "buy where: a vendor's goods where you pass one, else they wait", function(t)
    local spice = { key = "buy:2692", kind = "merchant", points = { at(1, -7100, -3700, "Tanaris"), BLUFF }, text = "Buy 3 Hot Spices", buys = ns.skillPlan.VendorBuys(2692, "Hot Spices", 3, "Cooking") }
    local steps, held = look({ HAND, HEARTH }, { spice })
    t:ok(#held == 0 and #find(steps, "buy:2692").points == 1, "the one in this town")
    _, held = look({ HAND, HEARTH }, { { key = "buy:2692", points = { BLUFF }, text = "Buy 3 Hot Spices", buys = spice.buys } })
    t:ok(held[1] and held[1].blockedBy:find("passes a vendor of it", 1, true), "none near: it waits")
    t:eq(#select(2, look({ HAND, HEARTH }, { { key = "xpbonus:buy:1", points = { BLUFF }, buys = { item = 1, need = 1, from = "ah" } } })), 0, "a step that isn't a profession's is left alone")
end)

ns:Register("test", "buy where: from the game: what waits is listed, Flow Auctions still has it, and the professions' tab says it", function(t)
    local WH, N = ns.buyWhere, ns.nav
    local blocked = {}
    stand({ N, "PlayerPos", function() return GADGET end, N, "plan", plan({ HAND, HEARTH, FLY, FIELD }), N, "TripSpeed", function() return 10 end, ns, "Paused", function() return false end,
        WH, "Houses", function() return { BLUFF, UNDER } end, ns.mapOverlay, "ZoneName", function(pt) return pt.zone end, N, "blockedGoals", blocked, N, "profGoals", {} }, function()
        local steps = WH.Apply({ HAND, HEARTH, FLY, FIELD, meat(), craft() }, blocked, function() return true end)
        t:ok(#steps == 4 and #blocked == 2, "the route without it and its craft: " .. #steps .. ", " .. #blocked)
        t:ok((WH.Waiting() or ""):find("^Buy 15 Tender Wolf Meat .*passes an auction house") ~= nil, "in words")
        local o = ns.profTarget.About(nil)
        local said = ""
        for _, l in ipairs(ns.profTarget.Lines(nil, o)) do said = said .. l[1] .. "\n" end
        t:ok(said:find("Tender Wolf Meat", 1, true) ~= nil, "the professions' tooltip has the same")
        local has = false
        for _, g in ipairs(ns.buySteps.Goals()) do has = has or g.key == WOLF end
        t:ok(has, "standing in an auction house anyway, you can buy it")
        t:ok(#WH.Lines() == 2, "the diagnostics")
        -- Broken on purpose: the steps as they were.
        stand({ WH, "Plan", function() error("on purpose", 0) end, ns.problems, "Note", function() end }, function()
            ns.fallBack.OnPurpose(function()
                local n = #blocked
                t:ok(#WH.Apply({ HAND, meat() }, blocked, function() return false end) == 2 and #blocked == n, "an error leaves every step where it was")
            end)
        end)
    end)
end)
