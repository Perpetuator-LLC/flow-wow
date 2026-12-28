-- Self-tests for 26.53.26: ways are weighed at the speed of your long walks, not the last step's (Nav/TripSpeed.lua).
-- Same harness as Modules/Tests.lua.
--   28 Dec, Orgrimmar to Razorfen Downs: by Brackenwall Village at 13:21, by Freewind Post at 13:29. Only the form had changed.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "travel speed: the same trip after steps at 7 and at 9.8 yards a second gives the same flight (N.TripSpeed) (26.53.26)", function(t)
    local N, T = ns.nav, ns.transit
    local you = { cont = 1, wx = 0, wy = 0 }
    -- Two flights: a long one with a short walk on, a short one with a long walk on. A run takes the first, Travel Form the second.
    local places = { { name = "Home", cont = 1, wx = 10, wy = 0 }, { name = "Near", cont = 1, wx = 9300, wy = 0 }, { name = "Far", cont = 1, wx = 7500, wy = 0 } }
    local function none() return {}, {} end
    local before = N.lastSpeed
    local ok, err = pcall(function()
        with(T, "Masters", function() return { unpack(places) } end, function() with(T, "Spells", none, function() with(T, "Shuttles", none, function()
        with(T, "Carries", none, function() with(T, "Hearth", function() return nil, "off" end, function() with(T, "NoteChoice", function() end, function()
        with(T, "OnFoot", function(_, _, d) return d end, function()
        with(N, "FlightSeconds", function(a, b) return a == "Home" and (b == "Near" and 330 or b == "Far" and 120) or nil end, function()
            local function flight(speed)
                T.stays = {}   -- (each asked afresh: the flight chosen before has no say)
                local way = T.Now(you, { cont = 1, wx = 10000, wy = 0 }, 10000, speed)
                return way and way.to
            end
            t:ok(flight(7) == "Near" and flight(9.8) == "Far", "(asked at those speeds outright they differ: the trouble there was)")
            for _, y in ipairs({ 0, 2000 }) do
                ns.db.nav.tripSpeed = y > 0 and { y = y, s = y / 9.8 } or nil
                N.lastSpeed = 7
                local run, cost = flight(), N.PlanAir and N.TripSpeed()
                N.lastSpeed = 9.8
                t:eq(flight(), run, y .. " yd walked: the same flight, whatever the last step")
                t:eq(N.TripSpeed(), cost, "and the same speed for the route's order")
                t:eq(run, y > 0 and "Far" or "Near", "the one for how you travel")
                t:eq(ns.hearth.Speed(N), N.TripSpeed(), "the hearthstone too")
            end
            t:near(N.TravelSpeed(), 9.8, 3, "the time shown still goes by how you move now")
        end) end) end) end) end) end) end) end)
    end)
    N.lastSpeed = before
    ns.db.nav.tripSpeed = nil
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "travel speed: learned from long walks in the open, whatever carries you (N.TripLook, N.TripAdd) (26.53.26)", function(t)
    local N = ns.nav
    t:eq(N.TripSpeedOf(nil, 7), 7, "nothing walked: a run")
    local walk, store
    -- `secs` seconds at a speed, a look a second.
    local function go(speed, secs, what)
        for _ = 1, secs do
            local now = { speed = speed }
            for k, v in pairs(what or {}) do now[k] = v end
            local y, s = N.TripLook(walk, now, 1, 7)
            if y then store = N.TripAdd(store, y, s) end
        end
        return N.TripSpeedOf(store, 7)
    end
    walk, store = {}, nil
    for _ = 1, 10 do go(9.8, 8); go(0, 5) end
    t:eq(store, nil, "78 yd at a time, a stop between: from mob to mob, nothing learned")
    t:near(go(9.8, 11), 8.2, 0.2, "one walk of 108 yd: all of it counts")
    t:near(go(9.8, 300), 9.66, 0.1, "five minutes on: Travel Form's")
    local at = N.TripSpeedOf(store, 7)
    go(0, 5)
    t:eq(go(7, 12), at, "a dozen steps on foot: nothing")
    t:ok(math.abs(go(7, 4) - at) < 0.2, "a hundred yards on foot: hardly")
    walk = {}
    t:ok(go(14, 400) > 13, "a new mount: its speed within a few minutes' ride")
    t:ok(store.y <= N.TRIP_KEEP + 0.01, "only the last yards are kept")
    at = N.TripSpeedOf(store, 7)
    for _, what in ipairs({ { taxi = true }, { dead = true }, { fight = true }, { swim = true }, { indoor = true }, { speed = 2.5 }, { speed = 60 } }) do
        walk = {}
        t:eq(go(8, 60, what), at, "no word on how you travel: " .. tostring((next(what))))
    end
    walk = {}
    go(7, 13); go(7, 1, { fight = true })
    t:eq(go(7, 1), at, "a fight ends the walk")
    t:eq(N.TripCounts({}, 7), false, "a speed the game hides: nothing")
    t:ok(N.TripLine():find("weighed at", 1, true) ~= nil, "in the diagnostics: " .. N.TripLine())
end)
