-- Self-tests for the route settling before it shows a step, and keeping a costly one (Modules/Nav/RouteSettle.lua,
-- 0.35.852). Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- The case: in Desolace, Flow sent the player to the flight master to fly to Thunder Bluff; at the flight
-- master the route turned to Sceptre of Light nearby. Flight master, Thunder Bluff and the quest nearby are
-- stood in for by three steps on a line: you at 0, the flight master at 50, the quest at 100, Thunder Bluff
-- at 3000 (or a 500 yd flight away).

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

local function steps()
    local far = { key = "test:tb", text = "Turn in at Thunder Bluff", points = { { cont = 0, wx = 3000, wy = 0 } } }
    local flight = { key = "fly:A>B", text = "Fly from A to B", kind = "flight", flightFor = "test:tb", before = "test:tb",
                     npcs = { "Test Flight Master" }, points = { { cont = 0, wx = 50, wy = 0 } } }
    local near = { key = "test:sceptre", text = "Sceptre of Light", points = { { cont = 0, wx = 100, wy = 0 } } }
    ns.nav.ApplyBefore({ far, flight, near })
    return far, flight, near
end
-- A flight from near the flight master to Thunder Bluff's end is 500 yd of running, either way.
local function air(a, b)
    if (a.wx < 500) ~= (b.wx < 500) then return 500 end
    return nil
end
local function keys(plan)
    local out = {}
    for i, e in ipairs(plan or {}) do out[i] = e.goal.key end
    return table.concat(out, ",")
end
local function quietly(fn)
    local P = ns.planner
    local steady, hold = P.steady, P.travelHold
    local ok, err = pcall(fn)
    P.steady, P.travelHold = steady, hold
    if not ok then error(err, 0) end
end

ns:Register("test", "route settling: a flight step keeps the step it's for next, and isn't replaced by a slightly better step nearby", function(t)
    local P = ns.planner
    quietly(function()
        local far, flight, near = steps()
        t:eq(P.LeadsTo(flight), "test:tb", "a flight step leads to the step it's for")
        t:eq(P.LeadsTo(near), nil, "a quest doesn't")
        -- Doing the quest first and flying after would save 400 yd of 1050: over 15% and 200 yd, under the costly margin.
        local plan = P:Plan({ cont = 0, wx = 0, wy = 0 }, { far, flight, near }, { areaFirst = false, first = "fly:A>B", release = true, air = air })
        t:eq(keys(plan), "fly:A>B,test:tb,test:sceptre", "the flight first, Thunder Bluff straight after it, the quest after that")
        local th = P.travelHold
        t:ok(th and not th.released, "the flight isn't let go for 400 yd")
        t:ok(th and th.also and th.also.key == "test:sceptre", "the quest near you is offered as 'also here'")
        local words = ns.routeSettle.AlsoWords(th and th.also)
        t:ok(words and words:find("Also here: Sceptre of Light", 1, true) ~= nil, "its card line: " .. tostring(words))
        -- The zone rule and this hub's pickups would put the quest first: not between the flight and its step.
        plan = P:Plan({ cont = 0, wx = 0, wy = 0 }, { far, flight, near }, { areaFirst = false, first = "fly:A>B", release = true, air = air,
            here = { ["fly:A>B"] = true, ["test:sceptre"] = true }, away = { ["test:tb"] = true }, tour = { ["test:sceptre"] = true } })
        t:eq(keys(plan), "fly:A>B,test:tb,test:sceptre", "with the zone rule and a pickup here: still the flight, then Thunder Bluff")
        -- The flight step's target is the step it was made for, wherever the plan puts it.
        local tgt = ns.flightStep.Target({ { goal = flight }, { goal = near }, { goal = far } })
        t:eq(tgt and tgt.goal.key, "test:tb", "a flight step leading the plan: its target is Thunder Bluff, not the quest after it")
        t:eq(ns.flightStep.Target({ { goal = near }, { goal = far } }).goal.key, "test:sceptre", "no flight step first: the plan's first step")
    end)
end)

ns:Register("test", "route settling: a flight step gives way to an urgent step, or to a clearly better order once settled; never your pick or frozen", function(t)
    local P, RS = ns.planner, ns.routeSettle
    quietly(function()
        local far, flight, near = steps()
        local p = { cont = 0, wx = 0, wy = 0 }
        -- Urgent (full bags): N:Options asks it first; the flight step doesn't take it back.
        local bags = { key = "test:bags", text = "Sell: bags full", points = { { cont = 0, wx = 20, wy = 0 } } }
        t:eq(ns.flightStep.First({ far, flight, near, bags }, "test:bags", "urgent"), nil, "the flight step doesn't jump an urgent step")
        local plan = P:Plan(p, { far, flight, near, bags }, { areaFirst = false, first = "test:bags", air = air })
        t:eq(plan and plan[1].goal.key, "test:bags", "the urgent step first")
        -- No flight priced: flying away and back for the quest costs 5900 yd against 3000. Clearly better.
        plan = P:Plan(p, { far, flight, near }, { areaFirst = false, first = "fly:A>B", release = true })
        t:eq(keys(plan), "test:sceptre,fly:A>B,test:tb", "clearly better: the quest first, then the flight, then Thunder Bluff")
        t:ok(P.travelHold and P.travelHold.released, "the flight let go, and said so")
        -- ...but only once it has settled.
        plan = P:Plan(p, { far, flight, near }, { areaFirst = false, first = "fly:A>B", release = true, challenger = function() return false, 1 end })
        t:eq(plan and plan[1].goal.key, "fly:A>B", "not settled yet: the flight stays")
        -- Your own pick, or frozen at the flight master (release unset): it stays, whatever it costs.
        plan = P:Plan(p, { far, flight, near }, { areaFirst = false, first = "fly:A>B" })
        t:eq(keys(plan), "fly:A>B,test:tb,test:sceptre", "release unset: the flight and Thunder Bluff, as asked")
        -- Frozen: at the flight master, the flight map open, talking to the flight master.
        local at = flight.points[1]
        t:ok(RS.Frozen(flight, at, { cont = 0, wx = 60, wy = 0 }, {}) ~= nil, "10 yd from the flight master: frozen")
        t:eq(RS.Frozen(flight, at, { cont = 0, wx = 400, wy = 0 }, {}), nil, "350 yd off: not frozen")
        t:ok(RS.Frozen(flight, at, { cont = 0, wx = 400, wy = 0 }, { taxi = true }) ~= nil, "the flight map open: frozen")
        t:ok(RS.Frozen(flight, at, { cont = 0, wx = 400, wy = 0 }, { talking = "Test Flight Master" }) ~= nil, "talking to the flight master: frozen")
        t:ok(RS.Frozen(near, near.points[1], { cont = 0, wx = 100, wy = 0 }, {}) == nil, "standing at a quest: not frozen (only travel steps)")
        t:ok(RS.Frozen(near, near.points[1], p, { talking = "Someone Else" }) == nil, "talking to someone the step isn't for: not frozen")
        -- What's costly to start.
        t:eq(RS.Costly(flight), "a flight", "a flight step is costly")
        t:eq(RS.Costly(near, 200, { jump = "hearth" }), "your hearthstone", "a step the arrow says to hearth for")
        t:eq(RS.Costly(near, 2000, {}, true), "a long walk out of the zone", "far, in another zone")
        t:eq(RS.Costly(near, 2000, {}, false), nil, "far, in this zone: not")
        t:eq(RS.Costly({ key = "x", dungeonStep = true }), "a dungeon", "a dungeon step")
        t:ok(P.KeepFirst(650, 1050, P.COSTLY_FRAC, P.COSTLY_YARDS) and not P.KeepFirst(650, 1050), "400 yd of 1050: a costly step stays, a plain one goes")
    end)
end)

ns:Register("test", "route settling: a new first step shows once it has settled; a two-step flip-flop never shows", function(t)
    local P, RS = ns.planner, ns.routeSettle
    -- Pure: B wins one plan, A wins the next, B again: never shown.
    local ok, pd = RS.Confirm(nil, "B", 100)
    t:ok(not ok and pd and pd.plans == 1, "B wins once: waits")
    ok, pd = RS.Confirm(pd, nil, 108)
    t:ok(not ok and pd == nil, "A wins the next plan: B starts again")
    ok, pd = RS.Confirm(pd, "B", 116)
    t:ok(not ok and pd.plans == 1, "B again: one plan, still waiting")
    _, pd = RS.Confirm(pd, "B", 116.5)
    t:eq(pd and pd.plans, 1, "plans in one burst count once")
    ok, pd = RS.Confirm(pd, "B", 124)
    t:ok(not ok and pd.plans == 2, "two plans: waiting")
    ok = RS.Confirm(pd, "B", 132)
    t:ok(ok, "three plans in a row: B shows")
    ok = RS.Confirm({ key = "B", since = 100, plans = 2, at = 110 }, "B", 100 + RS.CONFIRM_SECS)
    t:ok(ok, "or won for " .. RS.CONFIRM_SECS .. " s")
    ok, pd = RS.Confirm({ key = "B", since = 100, plans = 2, at = 110 }, "C", 111)
    t:ok(not ok and pd.key == "C" and pd.plans == 1, "another one: starts again")
    -- The planner: the old first step stays while the new one settles, though it's far better.
    quietly(function()
        local function goal(key, x) return { key = key, text = key, points = { { cont = 0, wx = x, wy = 0 } } } end
        local asked = {}
        local plan = P:Plan({ cont = 0, wx = 0, wy = 0 }, { goal("behind", -100), goal("ahead", 3000) }, { areaFirst = false, keep = "ahead",
            challenger = function(key) asked[#asked + 1] = tostring(key) return false, 1 end })
        t:eq(plan and plan[1].goal.key, "ahead", "not settled: the step shown stays first")
        t:eq(asked[1], "behind", "the settling was asked about the new one")
        t:ok(P.steady and P.SteadyWords(P.steady):find("settles", 1, true) ~= nil, "the log says so: " .. tostring(P.SteadyWords(P.steady)))
        asked = {}
        P:Plan({ cont = 0, wx = 0, wy = 0 }, { goal("behind", -100), goal("ahead", 120) }, { areaFirst = false, keep = "ahead",
            challenger = function(key) asked[#asked + 1] = tostring(key) return false, 1 end })
        t:eq(asked[1], "nil", "the step shown won the plan: the settling starts again")
        -- A long walk out of the zone needs the bigger margin.
        plan = P:Plan({ cont = 0, wx = 0, wy = 0 }, { goal("behind", -100), goal("ahead", 1000) }, { areaFirst = false, keep = "ahead", keepCostly = "a long walk out of the zone" })
        t:eq(plan and plan[1].goal.key, "ahead", "costly: 900 yd of 2100 doesn't replace it")
        t:ok(P.SteadyWords(P.steady):find("40%", 1, true) ~= nil, "the log gives the costly margin: " .. tostring(P.SteadyWords(P.steady)))
    end)
end)

ns:Register("test", "route settling: a flight step that lost its step while you stood at the flight master is a broken promise", function(t)
    local RW, P = ns.routeWatch, ns.planner
    t:ok(RW.Broken({ onRoute = true, atTravel = true, progress = 20, elapsed = 10 }), "at the flight master, however short the walk: broken")
    t:ok(not RW.Broken({ onRoute = true, progress = 20, elapsed = 10 }), "a short walk to a quest: not")
    t:eq(RW.Theme({ newKey = "test:sceptre", travel = true }), "travel", "its theme: the travel step lost its step")
    t:eq(RW.Theme({ newKey = "test:sceptre", travel = true, steadyWon = true }), "cost", "let go as clearly better: the planner's cost")
    t:eq(RW.Theme({ newKey = "x", forcedBy = "frozen" }), "hold", "frozen reads as a hold")
    local saved, now, trip0, steady = ns.db.nav.promises, RW.promisesNow, RW.trip0, P.steady
    local ok, err = pcall(function()
        ns.db.nav.promises, RW.promisesNow, P.steady = {}, {}, nil
        RW.trip0 = { key = "fly:A>B", yards = 400, t = 100 }
        local rec
        with(ns.problems, "Note", function() end, function()
            rec = RW.CheckPromise({ key = "fly:A>B", text = "Fly from Shadowprey Village to Thunder Bluff", yards = 30, onRoute = true, travel = true, newToOld = 50 },
                { key = "test:sceptre", text = "Sceptre of Light", yards = 60 }, { t = 130 })
        end)
        t:ok(rec and rec.theme == "travel", "recorded, theme travel: " .. tostring(rec and RW.PromiseLine(rec)))
        t:ok(rec and rec.more and rec.more:find("30 yd from it", 1, true) ~= nil, "it says how near the flight master you were")
        t:ok(ns.db.nav.promises.themes and ns.db.nav.promises.themes.travel and ns.db.nav.promises.themes.travel.n == 1, "counted across sessions")
        -- You took the flight: the step it led to first is the promise kept.
        RW.trip0 = { key = "fly:A>B", yards = 400, t = 100 }
        local kept
        with(ns.problems, "Note", function() end, function()
            kept = RW.CheckPromise({ key = "fly:A>B", text = "Fly from A to B", yards = 30, onRoute = true, travel = true, leads = "test:tb" },
                { key = "test:tb", text = "Turn in at Thunder Bluff", yards = 2900 }, { t = 140 })
        end)
        t:eq(kept, nil, "the flight taken, on to Thunder Bluff: no broken promise")
    end)
    ns.db.nav.promises, RW.promisesNow, RW.trip0, P.steady = saved, now, trip0, steady
    if not ok then error(err, 0) end
end)

ns:Register("test", "route settling: a flight goes up only once the route has settled on its step (the login at Shadowprey Village)", function(t)
    local RS = ns.routeSettle
    -- 16:54:21 the bank errand in Thunder Bluff first (plan 1); 16:54:24 the pickups came in (plan 2).
    local ready, cand = RS.TravelReady(nil, "bank", 100, 1, nil)
    t:ok(not ready and cand and cand.key == "bank", "just first: no flight yet")
    ready = RS.TravelReady(cand, "bank", 103, 2, nil)
    t:ok(not ready, "3 s later: still no flight")
    ready = RS.TravelReady(cand, "bank", 100 + RS.TRAVEL_SETTLE, 1, nil)
    t:ok(not ready, "long enough, but no plan since: no flight")
    ready = RS.TravelReady(cand, "bank", 100 + RS.TRAVEL_SETTLE, 3, { key = "pickup:sceptre", plans = 1 })
    t:ok(not ready, "another step waiting to take its place: no flight")
    ready = RS.TravelReady(cand, "bank", 100 + RS.TRAVEL_SETTLE, 3, nil)
    t:ok(ready, "first for " .. RS.TRAVEL_SETTLE .. " s, a later plan, nothing waiting: the flight goes up")
    ready, cand = RS.TravelReady(cand, "pickup:sceptre", 120, 4, nil)
    t:ok(not ready and cand.key == "pickup:sceptre", "the step changed: it starts again")
end)
