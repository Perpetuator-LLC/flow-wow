-- Self-tests for 26.52.50: a city you've walked into isn't a guess away (Gates.lua G.CityWalked), a flight step goes
-- once walking is as quick (FlightStep.lua), and the plan goes on from where a flight lands (Planner.lua far).
-- Same harness as Modules/Tests.lua; only Flow's own functions are stood in for, and what a test touches is put back.
--   24 Dec 10:25, a druid in Mulgore 700 yd from Thunder Bluff's bank: "should I set my hearth it is telling me to fly
--   from freewind post to TB". They had walked that way three times; no lift had been learned, so the walk was
--   guessed at 3,612 yd and "hearthstone to Freewind Post, then fly" (4m 15s) won.

local _, ns = ...

local with = ns.tests.With
local TB, MUL = 1456, 1412
local HOME, BANK = { wx = -668, wy = 355 }, { wx = -1254.5, wy = 25.2 }
local FROM, TO = "Freewind Post, Thousand Needles", "Thunder Bluff, Mulgore"
local HEARTH_SEC = 255   -- hearthstone to Freewind Post, then fly

-- The walk of 23 Dec 23:47, plateau to flight master by the east lift, on a continent of the test's own; point 8 is
-- beside the bank and no trail joins it.
local function trails()
    return { x = { -668, -806, -969, -1029, -1093, -1131, -1199, -1253, -1235 }, y = { 355, 245, 19, -30, -5, 25, 23, 28, 30 },
             adj = { { 2 }, { 1, 3 }, { 2, 4 }, { 3, 5 }, { 4, 6 }, { 5, 7 }, { 6, 9 }, {}, { 7 } } }
end
local function inCity(C, g, fn)
    local N, G = ns.nav, ns.gates
    local all, ver = ns.db.nav.graphs, N.graphVersion[C]
    local had = all[C]
    all[C] = g
    N.graphVersion[C] = (ver or 0) + 1
    if N._ForgetGrid then N._ForgetGrid(C) end
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function()
        with(N, "ToWorld", function(_, map, x, y) if map == TB then return C, -849 - 695 * y, 516 - 1043 * x end end, function()
        with(ns.db, "flights", { [TO] = { cont = C, wx = -1197, wy = 29 } }, function()
        with(G, "Name", function(r) return r == TB and "Thunder Bluff" or "a zone" end, function()
        with(G, "Region", function(m) return m end, function()
        with(G, "Touching", function() return {} end, function()
        with(G, "Between", function() return {} end, function() fn(N, G) end) end) end) end) end) end) end)
    end)
    all[C], N.graphVersion[C] = had, ver
    if N._ForgetGrid then N._ForgetGrid(C) end
    return ok, err
end

ns:Register("test", "walk: a city your trails lead into isn't a guess away: from Mulgore's plateau you walk to Thunder Bluff's bank (26.52.50)", function(t)
    local C = 98773
    local function spots() return { cont = C, wx = HOME.wx, wy = HOME.wy, map = MUL }, { cont = C, wx = BANK.wx, wy = BANK.wy, map = TB } end
    local ok, err = inCity(C, trails(), function(N, G)
        local T, saidBefore = ns.transit, N.walkSaid
        local a, b = spots()
        t:eq(G.CityWalked(TB, true), true, "your trails lead in")
        t:eq(G.CityWalked(TB, false), true, "and out")
        N.walkSaid = {}
        local yards, via, how = N.WalkEstimate(a, b, "the test")
        N.walkSaid = saidBefore
        local line = math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2)
        t:near(yards or 0, line + G.CITY_EXIT, 1, "the walk: the line and the lift")
        t:ok(via and via.walked and how and how:find("your trails lead", 1, true), "said: " .. tostring(how))
        t:ok(HEARTH_SEC > (yards / 7) * T.SAVES, "the hearthstone and a flight don't beat it")
        t:ok(HEARTH_SEC < (G.UnknownWalk(line) / 7) * T.SAVES, "(they beat the guess)")
        t:eq(G.PlanWalk()(a, b), yards, "the route's order counts the same")
        -- The arrow's trail: the point nearest the bank joins nothing, the next one does.
        local nodes, length, _, left = N.TrailToAny(C, 1, b.wx, b.wy, 80)
        t:ok(nodes and length and length > line, "a trail to the bank by a point near it that can be reached")
        t:ok(left and left > 5, "not the nearest one")
    end)
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
    -- Never walked in: still a guess.
    local g = trails()
    g.adj[4], g.adj[5] = { 3 }, { 6 }
    ok, err = inCity(C, g, function(_, G)
        t:eq(G.CityWalked(TB, true), false, "no trail through the lift: no way in known")
        local a, b = spots()
        local via = G.Via(a, b)
        t:ok(via and via.unknown and not via.walked, "and the walk stays a guess")
    end)
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
    ns.gates.Forget()
end)

ns:Register("test", "walk: jumping off a mesa is no way up it (G.TrailOut) (26.52.50)", function(t)
    local g = { x = { 0, 100 }, y = { 0, 0 }, adj = { { 2 }, { 1 } } }
    local function outside(x) return x > 50 end
    local function down(ax, _, bx) return bx > ax end   -- (only from the city out)
    local G = ns.gates
    t:eq(G.TrailOut(g, { 1 }, outside, false, down), true, "out: over the edge")
    t:eq(G.TrailOut(g, { 1 }, outside, true, down), false, "in: not up the cliff")
    t:eq(G.TrailOut(g, { 1 }, outside, true, nil), true, "no cliff there: in as well")
    t:eq(G.TrailOut(g, {}, outside, true, nil), false, "no trail by the flight master: not known")
end)

ns:Register("test", "route: a flight step goes once walking is as quick, without waiting for the next gather (FS.Recheck) (26.52.50)", function(t)
    local FS, N, T = ns.flightStep, ns.nav, ns.transit
    local cur = { forKey = "bank", from = FROM, to = TO, at = 100, sec = HEARTH_SEC }
    t:ok(FS.Held(cur, "bank", 110, nil, 516) ~= nil, "the walk is longer: held")
    t:eq(FS.Held(cur, "bank", 110, nil, 168), nil, "the walk is 2m 48s now: not held")
    if UnitOnTaxi and UnitOnTaxi("player") then return end
    local me = { cont = 1, wx = HOME.wx, wy = HOME.wy, map = MUL }
    local plan = { { goal = { key = "fly:x", kind = "flight", before = "bank" } }, { goal = { key = "bank" }, point = { cont = 1, wx = BANK.wx, wy = BANK.wy, map = TB } } }
    local way = { kind = "fly", from = FROM, to = TO, sec = HEARTH_SEC, walkSec = 516, hops = { { kind = "fly", a = FROM, b = TO } } }
    local walkYd, asked = 3612, 0
    local current, last = FS.current, FS.last
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function()
        with(ns.db, "flights", {}, function()
        with(N, "plan", plan, function()
        with(N, "PlayerPos", function() return me end, function()
        with(N, "WalkEstimate", function() return walkYd, nil, "the test" end, function()
        with(N, "RequestCollect", function() asked = asked + 1 end, function()
        with(N, "TravelSpeed", function() return 7 end, function()
        with(T, "Way", function() return way end, function()
            FS.current, FS.last = { forKey = "bank", from = FROM, to = TO, at = GetTime(), sec = HEARTH_SEC }, plan[1].goal
            t:eq(FS.Recheck(), false, "still the way: it stays")
            way, walkYd = nil, 700
            t:eq(FS.Recheck(), true, "walking is quicker: it goes")
            t:eq(asked, 1, "the route is gathered again")
            t:eq(FS.Recheck(), false, "once")
        end) end) end) end) end) end) end) end)
    end)
    FS.current, FS.last = current, last
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "route: the plan goes on from where a flight lands, so two flights don't take turns (26.52.50)", function(t)
    local P, FS, C = ns.planner, ns.flightStep, ns.crossings
    -- The bank's step has a spot in each city. By the flight master the near one is Gadgetzan's; where you land, Thunder Bluff's.
    local land = { cont = 1, wx = -1197, wy = 29, map = TB }
    local fly = { from = FROM, to = TO, lands = land, flown = 1200 }
    local target = { key = "bank", text = "Bank", points = { { cont = 1, wx = -7100, wy = -3800, map = 1446 }, { cont = 1, wx = BANK.wx, wy = BANK.wy, map = TB } } }
    local flight = FS.Goal(fly, { cont = 1, wx = -5407.7, wy = -2414.3 }, nil, target, nil)
    t:eq(flight.points[1].lands, land, "the flight step says where it lands")
    ns.nav.ApplyBefore({ target, flight })
    local plan = P:Plan({ cont = 1, wx = -5500, wy = -2500, map = 1441 }, { target, flight }, { areaFirst = false, first = flight.key })
    t:eq(plan and plan[1] and plan[1].goal.key, flight.key, "the flight first")
    t:eq(plan and plan[2] and plan[2].point.wx, BANK.wx, "then the bank where you land")
    t:near(plan and plan[2] and plan[2].leg or 0, 57.6, 1, "a short walk from there")
    t:near(P._Far(flight.points[1], target.points[2], {}), 1200 + 57.6, 1, "counted with the flight")
    -- A zeppelin the same.
    local ends = { name = "A", x = 50, y = 50, map = 1 }
    local ride = C.RideGoal("k", { how = "zeppelin", sec = 60 }, ends, { name = "B" }, { cont = 1, wx = 0, wy = 0 }, target, land)
    t:eq(ride.points[1].lands, land, "a zeppelin step too")
end)
