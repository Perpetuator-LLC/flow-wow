-- Self-tests for 0.35.949 (the hitches still recorded on 13 Dec 2026, the diagnostics of 09:43 on 0.35.945):
--   arrow + minimap (2/s)      "the way there" 50 ms   -> the "can you fly there" answers are kept until
--                                                         something is learned, not dropped every 30 s;
--                                                         the way's parts are timed
--   event AUCTION_HOUSE_SHOW   100 ms once a session   -> the game's read of the price file has its own row
--   route: order steps         50 ms and more          -> a slow plan is kept with what it was
-- Same harness as Modules/Tests.lua; anything they touch is put back.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "hitches: \"can you fly there\" is kept until something is learned, and the old ones are redone a few a frame (0.35.949)", function(t)
    local FN = ns.flightNet
    t:ok(FN and FN.Learned and FN.CanStale and FN.canStats, "the rule is there")
    if not (FN and FN.Learned and FN.CanStale) then return end
    -- Pure: the backstop.
    t:eq(FN.CanStale(10, 0, 300, 24), false, "a young answer stands")
    t:eq(FN.CanStale(301, 0, 300, 24), true, "an old one is worked out again")
    t:eq(FN.CanStale(301, 24, 300, 24), false, "but not when a frame's share is used up: it stands until the next")
    t:ok(FN.CAN_KEEP >= 120, "kept for minutes, not seconds: " .. tostring(FN.CAN_KEEP))
    -- What counts as learned: a count going up, or another table (a stand-in, another character's data).
    local seen = {}
    t:eq(FN.Learned(seen), true, "the first ask: everything is new")
    t:eq(FN.Learned(seen), false, "asked again with nothing changed: nothing learned")
    local gen = FN.gen
    FN.gen = gen + 1
    t:eq(FN.Learned(seen), true, "a flight map read (FN.gen): learned")
    FN.gen = gen
    t:eq(FN.Learned(seen), true, "(and back: a change too)")
    with(ns.db, "flightTimes", {}, function() t:eq(FN.Learned(seen), true, "another table of flight times: learned") end)
    FN.Learned(seen)
    -- The real thing, on stand-in data: asked twice, worked out once; a change drops it.
    local flights = { A = { cont = 1, wx = 0, wy = 0 }, B = { cont = 1, wx = 1000, wy = 0 }, C = { cont = 1, wx = 90000, wy = 0 } }
    with(ns.db, "flights", flights, function()
        with(ns.db, "flightRoutes", { A = { B = { "A", "B" } } }, function()
            with(ns.db, "flightHops", { A = { B = true }, B = { A = true } }, function()
                with(ns.db, "flightRead", {}, function()
                    with(ns.db, "flightTimes", {}, function()
                        local st = FN.canStats
                        local can, why = FN.CanFly("A", "B")
                        t:ok(can == true and why == "route", "a route the flight map showed: " .. tostring(why))
                        local worked = st.worked
                        t:eq((FN.CanFly("A", "B")), true, "asked again")
                        t:eq(st.worked, worked, "not worked out again")
                        t:eq((FN.CanFly("A", "C")), false, "another pair: no flight shown")
                        t:eq(st.worked, worked + 1, "worked out once")
                        -- A flight flown from A to C: the count goes up (as Nav.lua does), and the answer follows.
                        ns.db.flightTimes["A>C"] = 100
                        local N = ns.nav
                        local fg = N.flightGen
                        N.flightGen = (fg or 0) + 1
                        local can2, why2 = FN.CanFly("A", "C")
                        t:ok(can2 == true and why2 == "flown", "learned: worked out again, and it's a flight now: " .. tostring(why2))
                        N.flightGen = fg
                        -- The route between two is kept the same way.
                        local path = FN.Route("A", "B")
                        t:ok(path and #path == 2, "the route is read")
                        t:ok(FN.Route("A", "B") == path, "and kept while nothing is learned")
                    end)
                end)
            end)
        end)
    end)
    t:eq(select(2, pcall(FN.CanFly, "A", "B")) ~= nil, true, "back on your own data: no error")
    local lines = table.concat(FN.Lines(), "\n")
    t:ok(lines:find("\"can you fly there\" this session: asked", 1, true) ~= nil, "the diagnostics count them")
end)

ns:Register("test", "hitches: a hitch names its slowest part, and a row that is one call into the game says so (0.35.949)", function(t)
    local P, AH, N = ns.perf, ns.auction, ns.nav
    t:ok(P.WorstPart and P.Once and P.ONCE, "the perf rules are there")
    if not (P.WorstPart and P.Once) then return end
    local part, ms = P.WorstPart({ parts = { a = { total = 900, max = 4 }, b = { total = 60, max = 51 }, c = { total = 5, max = 1 } } })
    t:eq(part, "b", "the part with the longest single run, not the most time in all")
    t:eq(ms, 51, "and how long that run was")
    t:eq((P.WorstPart({})), nil, "no parts: none")
    t:eq((P.WorstPart(nil)), nil, "no row: none")
    -- A row marked as one call into the game isn't noted as a problem, however long it took.
    local noted = {}
    local name = "test row of HitchParts"   -- ("^test" rows are never noted: use another for the check)
    local row = "prices: a made-up row"
    with(ns.problems, "Note", function(_, where) noted[#noted + 1] = where end, function()
        P.Watch({ [row] = { max = 130 } })
        t:eq(noted[1], row, "a hitch is noted")
        P.Once(row, "made up")
        P.Watch({ [row] = { max = 230 } })
        t:eq(#noted, 1, "marked as one call into the game: not noted again")
        P.Watch({ [name] = { max = 500 } })
        t:eq(#noted, 1, "(a test's row never is)")
    end)
    P.ONCE[row] = nil
    if AH and AH.HISTORY_ROW then
        t:ok(AH.HISTORY_ROW:find("once a session", 1, true) ~= nil, "the price history's read has a row of its own: " .. AH.HISTORY_ROW)
        t:ok(type(AH.HISTORY_WHY) == "string" and #AH.HISTORY_WHY > 20, "with why it can't be spread")
    else
        t:ok(false, "the auction module names the row")
    end
    t:eq(N.ARROW_ROW, "arrow + minimap (2/s)", "the way's parts go on the arrow's row")
end)

-- The parts a run adds to a row, by name (the row's own are put back after).
local function partsOf(row, fn)
    local st = ns.perf.stats[row]
    if not st then return nil end
    local was = st.parts
    st.parts = nil
    local ok, err = pcall(fn)
    local got = st.parts or {}
    st.parts = was
    return got, ok, err
end

ns:Register("test", "hitches: a slow status icon and a slow way of the arrow's are named, not their row's sum (26.53.105)", function(t)
    local E, N = ns.rotation, ns.nav
    local ran = {}
    local def = ns:Get("status", "repair")
    local got, ok, err = partsOf(E.STATUS_ROW, function()
        with(def, "get", function() ran.repair = true return { icon = 1, text = "9%" } end, E.StatusList)
    end)
    t:ok(got ~= nil and ok, "the status icons have a row, and run: " .. tostring(err))
    if got then
        for key in ns:Each("status") do t:ok(got[key] and got[key].n == 1, "a part for " .. key) end
        t:ok(ran.repair, "(the worn gear's was asked)")
    end
    local p = { cont = 987, map = 987654, wx = 0, wy = 0 }
    local keep = {}
    local fields = { "via", "fly", "jump", "ride", "rideHint", "port", "portHint", "mustTrail", "leadHint", "howInside", "how", "howWhy", "flyFor", "jumpFor" }
    for _, k in ipairs(fields) do keep[k] = N[k] end
    got, ok, err = partsOf(N.ARROW_ROW, function()
        N._steer(p, { goal = { key = "test:way", text = "A test's step" }, point = { cont = 987, map = 987654, wx = 300, wy = 0 }, d = 300 })
    end)
    for _, k in ipairs(fields) do N[k] = keep[k] end
    t:ok(got ~= nil and ok, "the arrow's way runs: " .. tostring(err))
    local n = 0
    for part in pairs(got or {}) do
        n = n + 1
        t:ok(part:find("^the way: ") ~= nil, "each part says which: " .. part)
    end
    t:ok(n >= 5, "all of them: " .. n)
    local parts = ns.perf.stats[N.ARROW_ROW] and ns.perf.stats[N.ARROW_ROW].parts
    t:ok(not (parts and parts["the way there"]), "and no sum beside them, which would always be the one named")
end)

ns:Register("test", "hitches: a slow plan is kept with what it was (0.35.949)", function(t)
    local P = ns.planner
    t:ok(P.SlowLine and P.NoteSlow and P.SlowLines, "the record is there")
    if not (P.SlowLine and P.NoteSlow and P.SlowLines) then return end
    t:eq(P.SlowLine({ at = "12 Dec 22:44", ms = 71.8, steps = 30, visits = 33, far = 2910, air = 2533, legs = 2910, first = "turnin:5",
        asked = "fly:A>B", here = 4 }),
        "12 Dec 22:44: 72 ms; 30 step(s) in the cut, 33 visit(s) planned; 2910 distances (2533 asked the flights, 2910 your trips); first: turnin:5; asked first: fly:A>B, 4 step(s) of this zone first",
        "said in one line")
    t:eq(P.SlowLine({}), "?: 0 ms; 0 step(s) in the cut, 0 visit(s) planned; 0 distances (0 asked the flights, 0 your trips); first: none", "nothing known: no error")
    with(ns.db.nav, "slowPlans", nil, function()
        t:eq(P.NoteSlow(60, 3, 3, { far = 1, air = 0, legs = 0 }, {}, "a"), nil, "a plan made by a test isn't kept")
        local running = ns.tests.running
        ns.tests.running = nil
        for i = 1, P.SLOW_KEEP + 3 do pcall(P.NoteSlow, 50 + i, 3, 3, { far = i, air = 0, legs = 0 }, { first = "x", tour = { a = true } }, "a") end
        ns.tests.running = running
        local list = ns.db.nav.slowPlans
        t:eq(#list, P.SLOW_KEEP, "the last few are kept")
        t:eq(list[1].far, P.SLOW_KEEP + 3, "the newest first")
        t:eq(list[1].tour, 1, "with what was asked of it")
        local lines = P.SlowLines()
        t:eq(#lines, P.SLOW_KEEP + 1, "one line each under the heading")
        t:ok(lines[2]:find("asked first: x, a tour of 1", 1, true) ~= nil, "in words: " .. tostring(lines[2]))
    end)
    with(ns.db.nav, "slowPlans", nil, function()
        t:ok(P.SlowLines()[1]:find("none kept", 1, true) ~= nil, "none: said")
    end)
    t:ok(P.SLOW_MS >= 30 and P.SLOW_MS <= 50, "under the 50 ms that counts as a hitch, so the plans around it are seen too: " .. tostring(P.SLOW_MS))
end)
