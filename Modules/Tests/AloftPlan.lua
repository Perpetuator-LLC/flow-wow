-- Self-tests for 0.35.1016 (AloftPlan.lua): on a flight the route is planned once from where it lands
-- and held until you land, then planned again from where you stand. No game function is stood in for:
-- whether you're on a flight is passed in.

local _, ns = ...

ns:Register("test", "route: a flight plans once from its landing, holds, and plans again on landing", function(t)
    local AP, N = ns.aloftPlan, ns.nav
    local flights = { ["Thunder Bluff, Mulgore"] = { cont = 1, wx = -1196, wy = 29, map = 1456 } }
    local trip = { from = "Crossroads, The Barrens", to = "Thunder Bluff, Mulgore", start = 100 }
    local m, spot, st = AP.Mode(true, trip, flights, nil, true)
    t:eq(m, "landing", "the flight begins: planned once")
    t:ok(spot and spot.wx == -1196 and spot.wy == 29 and spot.cont == 1, "from the landing flight master's spot, not from the air")
    local m2 = AP.Mode(true, trip, flights, st, true)
    t:eq(m2, "hold", "the next update in the air: no plan")
    t:eq(AP.Mode(false, trip, flights, st, true), nil, "on the ground: planned as always")
    local um, _, us = AP.Mode(true, { from = "?", start = 1 }, flights, nil, true)
    t:eq(um, "hold", "a landing Flow doesn't know: the plan from before is held")
    t:ok(us and us.held and not us.to, "and it says so")
    t:eq(AP.Mode(true, { from = "?", start = 1 }, flights, nil, false), "here", "no plan at all: one from where you are")
    t:eq(AP.Landing({ to = "Nowhere" }, flights), nil, "a flight master never seen: no spot")

    -- Through Nav's hook: the trip and the state are Flow's own, put back after.
    local oldTrip, oldState, oldDirty, oldFlights = N.taxiTrip, AP.state, N.planDirty, ns.db.flights[trip.to]
    local ok, err = pcall(function()
        ns.db.flights[trip.to] = flights[trip.to]
        N.taxiTrip, AP.state = trip, nil
        local here = { cont = 1, wx = 0, wy = 0 }
        local p1, a1 = AP.Before(here, true, true, false)
        t:ok(a1 and p1 and p1.wx == -1196, "aloft: the planner is given the landing")
        t:eq(AP.Heading(), "After you land at Thunder Bluff, Mulgore", "the Flow Tracker says where it plans from")
        local p2, a2 = AP.Before({ cont = 1, wx = 500, wy = 500 }, true, true, false)
        t:ok(a2 and p2 == nil, "further along the flight: no re-plan from where you are")
        N.planDirty = false
        local p3, a3 = AP.Before(here, true, false, false)
        t:ok(p3 == here and not a3, "landed: planned from where you stand")
        t:ok(N.planDirty, "and planned again at once")
        t:eq(AP.Heading(), nil, "the Flow Tracker's words go")
    end)
    N.taxiTrip, AP.state, N.planDirty, ns.db.flights[trip.to] = oldTrip, oldState, oldDirty, oldFlights
    if not ok then error(err, 0) end
end)

ns:Register("test", "route: a flight whose landing isn't known takes the arrow's flight as Flow's guess", function(t)
    local AP = ns.aloftPlan
    local flights = { ["Thunder Bluff, Mulgore"] = { cont = 1, wx = -1196, wy = 29 } }
    local trip = { from = "?", start = 1 }
    local m, spot, st = AP.Mode(true, trip, flights, nil, true, "Thunder Bluff, Mulgore")
    t:eq(m, "landing", "a guess: planned once from it")
    t:ok(spot and spot.wx == -1196, "from the arrow's flight's landing")
    t:ok(st and st.guess, "marked a guess")
    local old = AP.state
    AP.state = st
    t:eq(AP.Heading(), "After you land at Thunder Bluff, Mulgore (Flow's guess)", "the Flow Tracker says it's a guess")
    AP.state = old
    local m2, _, st2 = AP.Mode(true, { to = "Thunder Bluff, Mulgore", start = 1 }, flights, nil, true, "Elsewhere")
    t:ok(m2 == "landing" and not st2.guess, "the game's own landing wins over the guess")
end)

ns:Register("test", "route: aboard a zeppelin or boat, planned once from where it arrives and held", function(t)
    local AP, N = ns.aloftPlan, ns.nav
    -- Carried: your spot moves while you don't.
    t:ok(AP.Carried({ cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 12, wy = 0 }, 1, false, false), "12 yd/s standing still: carried")
    t:ok(not AP.Carried({ cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 12, wy = 0 }, 1, true, false), "walking yourself: not carried")
    t:ok(not AP.Carried({ cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 12, wy = 0 }, 1, false, true), "falling: not carried")
    t:ok(not AP.Carried({ cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 1, wy = 0 }, 1, false, false), "drifting a yard: not carried")
    t:ok(not AP.Carried({ cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 900, wy = 0 }, 1, false, false), "a teleport: not carried")
    t:ok(not AP.Carried({ cont = 1, wx = 0, wy = 0 }, { cont = 0, wx = 12, wy = 0 }, 1, false, false), "another continent: not carried")
    -- By a boarding place: which crossing, and where it lands.
    local list = { { key = "org-uc", cr = { a = { name = "Orgrimmar" }, b = { name = "Undercity" } },
        a = { cont = 1, wx = 1000, wy = 1000 }, b = { cont = 0, wx = 5000, wy = 5000, map = 1420 } } }
    local by = AP.BoardOf(list, { cont = 1, wx = 1100, wy = 1000 })
    t:ok(by and by.key == "org-uc" and by.to == "Undercity" and by.spot.cont == 0 and by.spot.wx == 5000, "carried by Orgrimmar's tower: bound for Undercity")
    t:eq(AP.BoardOf(list, { cont = 1, wx = 3000, wy = 1000 }), nil, "far from any boarding place: no crossing")
    local back = AP.BoardOf(list, { cont = 0, wx = 5050, wy = 5000 })
    t:ok(back and back.to == "Orgrimmar", "the other way too")
    -- The plan: once from the landing, held, and over when you stand still there.
    local ab = { key = "org-uc", to = "Undercity", spot = by.spot, at = 100, still = 0 }
    local m, spot, st = AP.Mode(true, ab, {}, nil, true)
    t:ok(m == "landing" and spot == by.spot and st.kind == "crossing", "planned once from where it lands")
    t:eq(AP.Mode(true, ab, {}, st, true), "hold", "and held")
    t:eq(AP.CrossingOver(ab, { cont = 0, wx = 5000, wy = 5000 }, 200), nil, "just docked: not yet")
    ab.still = 5
    t:eq(AP.CrossingOver(ab, { cont = 0, wx = 5010, wy = 5000 }, 200), "arrived", "standing still at the landing: arrived")
    t:eq(AP.CrossingOver(ab, { cont = 1, wx = 1000, wy = 1000 }, 200), nil, "standing still on the dock you boarded at: still waiting")
    ab.still = 30
    t:eq(AP.CrossingOver(ab, { cont = 1, wx = 1000, wy = 1000 }, 200), "off", "half a minute still elsewhere: off")
    ab.still = 0
    t:eq(AP.CrossingOver(ab, { cont = 1, wx = 1000, wy = 1000 }, 100 + AP.RIDE_MAX + 1), "long", "longer than a crossing: over")
    -- Through Nav's hook: aboard is passed in; the state is Flow's own, put back after.
    local oldState, oldDirty = AP.state, N.planDirty
    local ok, err = pcall(function()
        AP.state = nil
        local ab2 = { key = "org-uc", to = "Undercity", spot = by.spot, at = 1, still = 0 }
        local p1, a1 = AP.Before({ cont = 1, wx = 1100, wy = 1000 }, true, false, ab2)
        t:ok(a1 and p1 == by.spot, "aboard: the planner is given where it arrives")
        t:eq(AP.Heading(), "After you arrive at Undercity", "the Flow Tracker says so")
        local p2, a2 = AP.Before({ cont = 1, wx = 1300, wy = 1000 }, true, false, ab2)
        t:ok(a2 and p2 == nil, "further on: no re-plan")
        N.planDirty = false
        local here = { cont = 0, wx = 5000, wy = 5000 }
        local p3, a3 = AP.Before(here, true, false, false)
        t:ok(p3 == here and not a3 and N.planDirty, "arrived: planned again from where you stand")
    end)
    AP.state, N.planDirty = oldState, oldDirty
    if not ok then error(err, 0) end
end)
