-- Self-tests for 26.53.72: a flight or zeppelin you've gone for stays on the route (Nav/TravelPromise.lua), and the record
-- of a broken promise tells a step that's gone from one that was cut (Planner.lua P.KeepWhy).

local _, ns = ...
local with = ns.tests.With

local ORG, TB, FW = "Orgrimmar, Durotar", "Thunder Bluff, Mulgore", "Freewind Post, Thousand Needles"
local FLIGHTS = { [ORG] = { cont = 1, wx = 1676, wy = -4313 }, [TB] = { cont = 1, wx = -1196, wy = 26 }, [FW] = { cont = 1, wx = -5407, wy = -2414 } }
local KEY = "fly:" .. ORG .. ">" .. TB
local TARGET = { cont = 1, wx = -1100, wy = 100, map = 1456 }

ns:Register("test", "route: a flight you've gone for stays as you walk past its flight master (30 Dec, 00:43)", function(t)
    local FS, N, T, TP, RW = ns.flightStep, ns.nav, ns.transit, ns.travelPromise, ns.routeWatch
    if UnitOnTaxi and UnitOnTaxi("player") then return end
    local me = { cont = 1, wx = 1676, wy = -4313 + 136, map = 1454 }   -- 136 yd from the flight master, by the auction house
    local bank = { goal = { key = "bank", text = "Bank: put 10 stack(s) away" }, point = { cont = 1, wx = 1630, wy = -4370, map = 1454 } }
    local plan = { { goal = { key = KEY, kind = "flight", before = "train:class", flightFor = "train:class" }, point = FLIGHTS[ORG] }, bank,
                   { goal = { key = "train:class", text = "Train 6 spells" }, point = TARGET } }
    local cast = { kind = "cast", sec = 267, walkSec = 611, hops = { { kind = "cast" }, { kind = "walk" } } }
    local way, walkYd, air = cast, 5600, 200
    local current, last, cand = FS.current, FS.last, FS.cand
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function() with(ns.db, "flights", FLIGHTS, function() with(ns.db.nav, "hidden", {}, function() with(N, "plan", plan, function()
        with(N, "PlayerPos", function() return me end, function() with(N, "WalkEstimate", function() return walkYd, nil, "the test" end, function()
        with(N, "TripSpeed", function() return 7 end, function() with(N, "FlightSeconds", function() return air end, function()
        with(T, "Way", function() return way end, function() with(T, "WayOnFoot", function() return nil end, function()
            local choice = ns.loginPromise.ChoiceKey(ns.loginPromise.Choice())
            local function gone(yards, secs) RW.trip0 = { key = KEY, yards = yards, t = time() - secs, choice = choice } end
            local function step(at) TP.went, TP.gone = nil, nil; FS.current = { forKey = "train:class", from = ORG, to = TB, at = GetTime() - at, stepAt = GetTime() - at, sec = 500 } return FS.Step(me) end
            gone(75, 61)
            local g = step(61)
            t:eq(g and g.key, KEY, "a minute on, 136 yd from it, a cast the quickest way: the flight step is still made")
            t:eq(g and g.before, "train:class", "for the same step")
            t:eq(FS.First({ g or {}, bank.goal }, nil, nil, "bank"), KEY, "and it goes first again after something urgent in between")
            -- It stays as you go on walking about, until it's given up or beaten.
            me.wy = -4313 + 700
            FS.current.at = GetTime() - 300
            t:eq((FS.Step(me) or {}).key, KEY, "five minutes on, 700 yd off: still")
            me.wy = -4313 + 136 + RW.FAR + 100
            FS.current.at = GetTime() - 61
            t:eq(FS.Step(me), nil, "well away from it: you've given it up")
            t:ok(tostring(TP.GoneWhy(KEY)):find("away", 1, true) ~= nil, "and it says so: " .. tostring(TP.GoneWhy(KEY)))
            me.wy = -4313 + 136
            gone(75, 61); step(61)
            walkYd, way = 900, nil
            FS.current.at = GetTime() - 61
            t:eq((FS.Step(me) or {}).key, KEY, "walking a minute or two quicker now: it stays")
            air = 600
            FS.current.at = GetTime() - 61
            t:eq(FS.Step(me), nil, "walking there clearly quicker: it goes")
            walkYd, way, air = 5600, cast, 200
            gone(75, 61); step(61)
            plan[3] = nil
            FS.current.at = GetTime() - 61
            FS.Step(me)
            t:ok(tostring(TP.GoneWhy(KEY)):find("done", 1, true) ~= nil, "its step done: " .. tostring(TP.GoneWhy(KEY)))
            plan[3] = { goal = { key = "train:class", text = "Train 6 spells" }, point = TARGET }
            -- Not gone for: as before.
            gone(1000, 20)
            me.wy = -4313 + 990
            t:eq(step(61), nil, "never gone for: it goes with the way it came from")
        end) end) end) end) end) end) end) end) end) end)
    end)
    FS.current, FS.last, FS.cand = current, last, cand
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "route: a zeppelin you've gone for stays the same way", function(t)
    local C, N, T, RW = ns.crossings, ns.nav, ns.transit, ns.routeWatch
    local cr = ns:Get("crossing", "gromgol-uc")
    if not (cr and C.RideStep) then t:ok(true, "(no such zeppelin)") return end
    local board, land = { cont = 0, wx = -12400, wy = 200 }, { cont = 0, wx = 2060, wy = 290 }
    local me = { cont = 0, wx = -12400, wy = 340, map = 1434 }
    local plan = { { goal = { key = "ride:gromgol-uc", before = "s" }, point = board }, { goal = { key = "s", text = "S" }, point = { cont = 0, wx = 1700, wy = 300, map = 1458 } } }
    local ride = C.ride
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function() with(ns.db.nav, "hidden", {}, function() with(N, "plan", plan, function() with(N, "PlayerPos", function() return me end, function()
        with(N, "WalkEstimate", function() return 15000, nil, "the test" end, function() with(N, "TripSpeed", function() return 7 end, function()
        with(T, "Way", function() return { kind = "cast", sec = 60 } end, function()
            C.ride = { key = "gromgol-uc", side = "a", forStep = "s", board = board, land = land }
            RW.trip0 = { key = "ride:gromgol-uc", yards = 500, t = time() - 60, choice = ns.loginPromise.ChoiceKey(ns.loginPromise.Choice()) }
            local g = C.RideStep(me)
            t:eq(g and g.key, "ride:gromgol-uc", "a cast the quickest way: the step at the tower stays")
            t:eq(g and g.before, "s", "for the same step")
            C.ride = nil
            t:eq(C.RideStep(me), nil, "ridden: it goes")
        end) end) end) end) end) end) end)
    end)
    C.ride = ride
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "route: what ends a travel step you've gone for, each by its reason", function(t)
    local TP = ns.travelPromise
    local w = { key = "fly:A>B", forKey = "s", choice = "x", cont = 1, wx = 0, wy = 0, far = 1000 }
    local function over(o)
        local base = { choice = "x", onRoute = true, me = { cont = 1, wx = 100, wy = 0 } }
        for k, v in pairs(o) do base[k] = v end
        return TP.Over(w, base)
    end
    t:eq(over({}), nil, "it stands")
    t:ok(over({ choice = "y" }) and over({ hidden = true }), "yours: another pick or order, or hidden")
    t:ok(over({ onRoute = false }) and over({ me = { cont = 0, wx = 0, wy = 0 } }) and over({ me = { cont = 1, wx = 1001, wy = 0 } }), "its step done, another continent, gone away from")
    t:ok(TP.Worth(600, 500, 7), "a hundred seconds quicker isn't enough")
    t:ok(not TP.Worth(600, 200, 7), "three times as quick is")
    t:ok(TP.Worth(nil, 200, 7), "its time not known: it stays")
    t:eq(TP.OtherSec({ kind = "hearth", sec = 60 }, 600), 600, "a cast is never what it's weighed against")
    t:eq(TP.OtherSec({ kind = "fly", sec = 300 }, 600), 300, "another flight is")
end)

ns:Register("test", "route: a broken promise says whether the step was gone, waited, or was cut", function(t)
    local P, RW = ns.planner, ns.routeWatch
    local function g(key) return { key = key } end
    local stops = { { key = "b", goal = g("b") } }
    with(ns.travelPromise, "gone", { key = "a", why = "you skipped it" }, function()
        local k = P.KeepWhy("a", nil, "b", stops, { g("b") }, {})
        t:ok(k.code == "gone" and k.text:find("you skipped it", 1, true) ~= nil, "not made any more, and why: " .. tostring(k.text))
    end)
    t:eq(P.KeepWhy("a", nil, "b", stops, { g("a"), g("b") }, { a = { code = "sea" } }).code, "gone", "all of it overseas")
    t:eq(P.KeepWhy("a", nil, "b", stops, { g("a"), g("b") }, { a = { code = "after", key = "c" } }).code, "after", "waits for one that isn't planned")
    t:eq(P.KeepWhy("a", nil, "b", stops, { g("a"), g("b") }, {}).code, "cut", "there, and left out: the cut")
    t:eq(RW.Theme({ newKey = "e", keep = "gone", travel = true }), "gone", "a theme of its own")
    t:eq(RW.Theme({ newKey = "e", keep = "after" }), "waits", "made to wait")
    t:ok(RW.THEMES.gone ~= nil, "with words")
end)
