-- Self-tests for 0.35.880's route fixes from the snapshot of 10 Dec (Orgrimmar, the Barrens, Ashenvale):
-- a flight taken at a flight map keeps the step it was for, the flight you stand at stays the way to its
-- step, and the arrow's way isn't counted as flipping while you fly. Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); anything they touch is put back. No game function is stood in for.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

ns:Register("test", "route: a flight taken at a flight map begins once, and holds the step it was for", function(t)
    local N, FS = ns.nav, ns.flightStep
    -- The TakeTaxiNode hook makes the trip while you're still on the ground.
    local trip = { from = "Crossroads, The Barrens", to = "Zoram'gar Outpost, Ashenvale", start = 100 }
    t:ok(not N.TripBegins(trip, false), "the flight map's trip before you leave the ground: not yet")
    t:ok(N.TripBegins(trip, true), "in the air: it begins (before 0.35.880 it never did for a flight map's trip)")
    trip.begun = true
    t:ok(not N.TripBegins(trip, true), "once: not again on the next update")
    t:ok(not N.TripBegins({ start = 1, partial = true }, true), "first seen in the air after a login: not a flight you took")
    t:ok(not N.TripBegins(nil, true), "no trip: nothing")
    -- It begins: the step the flight step was for is held first (N.Commit), as a hearthstone's is.
    -- (0.35.918) The flight taken (N.taxiTrip) is the test's own: on 910 it read the player's last real
    -- flight, to Thunder Bluff, and FS.Elsewhere rightly refused to hold a step for Zoram'gar.
    local function begin(takenTo)
        local committed
        local savedCur, savedCand = FS.current, FS.cand
        local ok, err = pcall(function()
            with(N, "taxiTrip", { from = "Crossroads, The Barrens", to = takenTo, start = 100, begun = true }, function()
                with(N, "fly", nil, function()
                    with(N, "Collect", function() end, function()
                        with(N, "Commit", function(key, why) committed = { key = key, why = why } end, function()
                            FS.current = { forKey = "pickup:6565", from = "Crossroads, The Barrens", to = "Zoram'gar Outpost, Ashenvale", at = GetTime(), stepAt = GetTime() }
                            N.FlightBegun()
                        end)
                    end)
                end)
            end)
        end)
        FS.current, FS.cand = savedCur, savedCand
        t:ok(ok, "ran: " .. tostring(err))
        return committed
    end
    local committed = begin("Zoram'gar Outpost, Ashenvale")
    t:eq(committed and committed.key, "pickup:6565", "the step the flight was for stays first")
    t:eq(committed and committed.why, "flight", "held as a flight")
    t:eq(begin("Thunder Bluff, Mulgore"), nil, "a flight somewhere else: its step isn't held")
end)

ns:Register("test", "route: at the flight master, the flight you stand at stays the way to its step", function(t)
    local FS = ns.flightStep
    local flights = { ["Orgrimmar, Durotar"] = { cont = 1, wx = 1676, wy = -4313 },
                      ["Freewind Post, Thousand Needles"] = { cont = 1, wx = -5407, wy = -2419 } }
    local cur = { forKey = "dungeon:48", from = "Orgrimmar, Durotar", to = "Splintertree Post, Ashenvale" }
    local here = { cont = 1, wx = 1678, wy = -4311 }
    local hearth = { from = "Freewind Post, Thousand Needles", to = "Zoram'gar Outpost, Ashenvale" }
    local keep = FS.KeepHere(cur, "dungeon:48", hearth, here, flights)
    t:eq(keep and keep.from, "Orgrimmar, Durotar", "a quicker way by hearthstone and another flight: the one you stand at stays")
    t:eq(keep and keep.to, "Splintertree Post, Ashenvale", "to the same place")
    t:ok(FS.KeepHere(cur, "dungeon:48", nil, here, flights) ~= nil, "no flight in the quickest way now: it stays too")
    t:eq(FS.KeepHere(cur, "dungeon:48", { from = cur.from, to = cur.to }, here, flights), nil, "the same flight: nothing to keep")
    t:eq(FS.KeepHere(cur, "98248:done", hearth, here, flights), nil, "a flight for another step: not kept")
    t:eq(FS.KeepHere(cur, "dungeon:48", hearth, { cont = 1, wx = 1676 + FS.AT + 50, wy = -4313 }, flights), nil,
        "not at its flight master yet: the quicker way may take over")
    t:eq(FS.KeepHere(cur, "dungeon:48", hearth, { cont = 0, wx = 1676, wy = -4313 }, flights), nil, "another continent: not")
    t:eq(FS.KeepHere(nil, "dungeon:48", hearth, here, flights), nil, "no flight shown: nothing to keep")
end)

ns:Register("test", "route: the arrow's way isn't counted as flipping while you fly", function(t)
    local RW = ns.routeWatch
    t:ok(RW.HowCounts(false), "on the ground: a flip counts")
    t:ok(not RW.HowCounts(true), "on a flight: it doesn't (you aren't walking it)")
end)
