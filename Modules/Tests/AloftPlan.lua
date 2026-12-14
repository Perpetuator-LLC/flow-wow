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
        local p1, a1 = AP.Before(here, true, true)
        t:ok(a1 and p1 and p1.wx == -1196, "aloft: the planner is given the landing")
        t:eq(AP.Heading(), "After you land at Thunder Bluff, Mulgore", "the Flow Tracker says where it plans from")
        local p2, a2 = AP.Before({ cont = 1, wx = 500, wy = 500 }, true, true)
        t:ok(a2 and p2 == nil, "further along the flight: no re-plan from where you are")
        N.planDirty = false
        local p3, a3 = AP.Before(here, true, false)
        t:ok(p3 == here and not a3, "landed: planned from where you stand")
        t:ok(N.planDirty, "and planned again at once")
        t:eq(AP.Heading(), nil, "the Flow Tracker's words go")
    end)
    N.taxiTrip, AP.state, N.planDirty, ns.db.flights[trip.to] = oldTrip, oldState, oldDirty, oldFlights
    if not ok then error(err, 0) end
end)
