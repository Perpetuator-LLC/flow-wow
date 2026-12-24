-- Self-tests for the steps beside you going before a long way off (Modules/Nav/Beside.lua, 26.52.17).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- The case: at a camp in Mulgore the step first was a hand-in 2,000 yd away, and the camp's own quests came
-- after it. You stand at 0 on a line; the far hand-in is at 2000 and another step of the trip at 2300.

local _, ns = ...

local ME = { cont = 0, wx = 0, wy = 0 }
local function goal(key, x, more)
    local g = { key = key, text = key, points = { { cont = 0, wx = x, wy = 0 } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function keys(plan)
    local out = {}
    for i, e in ipairs(plan or {}) do out[i] = e.goal.key end
    return table.concat(out, ",")
end
-- What the planner keeps between plans, put back after.
local function quietly(fn)
    local P, B = ns.planner, ns.beside
    local steady, hold, beside, active, owed, under, loaded = P.steady, P.travelHold, P.beside, B.active, B.owed, B.under, B.loadedAt
    B.active, B.owed, B.under, B.loadedAt = nil, nil, nil, nil
    local ok, err = pcall(fn)
    P.steady, P.travelHold, P.beside, B.active, B.owed, B.under, B.loadedAt = steady, hold, beside, active, owed, under, loaded
    if not ok then error(err, 0) end
end
-- One plan with "far" asked first (as when it only just became first). going: that trip is under way.
local function plan(goals, going, more)
    local opts = { areaFirst = false, first = "far", beside = { going = function(key) return going == true and key == "far" end } }
    for k, v in pairs(more or {}) do opts[k] = v end
    return ns.planner:Plan(ME, goals, opts)
end

ns:Register("test", "beside: steps beside you go before a long way off when leaving them means coming back", function(t)
    local P, B = ns.planner, ns.beside
    quietly(function()
        local function camp() return { goal("far", 2000), goal("next", 2300), goal("campA", 60), goal("campB", -90) } end
        t:eq(keys(ns.planner:Plan(ME, camp(), { areaFirst = false, first = "far" })):sub(1, 4), "far,", "without the rule: the far step, as asked")
        local got = keys(plan(camp()))
        t:eq(got, "campA,campB,far,next", "the camp's two steps first, then the trip as it was")
        t:ok(P.beside and P.beside.key == "far" and P.beside.set.campA and P.beside.set.campB, "what was done is kept for the route's record")
        t:ok(P.beside and P.beside.saves > 1500, "it says what coming back would have cost")
        t:ok((B.Words(P.beside) or ""):find("campA and 1 more before far: beside you", 1, true) ~= nil, "in words: " .. tostring(B.Words(P.beside)))
        -- The plan comes back past the step anyway: nothing is moved.
        got = keys(plan({ goal("far", 1000), goal("campA", 60), goal("back", -900) }))
        t:eq(got, "far,campA,back", "passed again on the way to the next step: left where it is")
        t:eq(P.beside, nil, "and nothing recorded")
        -- Not a long way off, or not beside you.
        t:eq(keys(plan({ goal("far", 500), goal("campA", -100) })), "far,campA", "500 yd isn't a long way: the step first stays")
        t:eq(keys(plan({ goal("far", 2000), goal("campA", -400) })), "far,campA", "400 yd from you isn't beside you")
        -- A step that waits for the far one can't go before it; one that waits for a camp step goes after that.
        t:eq(keys(plan({ goal("far", 2000), goal("campA", 60, { deps = { "far" } }) })), "far,campA", "a step that waits for the far one stays after it")
        t:eq(keys(plan({ goal("far", 2000), goal("campA", 60, { deps = { "campB" } }), goal("campB", -90) })), "campB,campA,far", "in the order they need")
    end)
end)

ns:Register("test", "beside: a trip under way isn't turned round; a step on the way may go first", function(t)
    local P, B = ns.planner, ns.beside
    quietly(function()
        t:eq(keys(plan({ goal("far", 2000), goal("behind", -100) }, true)), "far,behind", "100 yd behind you: not turned round")
        t:eq(P.beside, nil, "nothing recorded")
        t:eq(keys(plan({ goal("far", 2000), goal("ahead", 120) }, true)), "ahead,far", "on the way: done as you pass")
        t:ok(P.beside and P.beside.going, "kept as a trip under way")
        -- That trip is owed its place once the step on the way is done.
        B.After(P.beside, { { goal = { key = "ahead" } } }, 1000)
        t:eq(B.KeepKey("ahead", { ahead = true, far = true }, 1010), "ahead", "still doing it: it stays first")
        local key, costly = B.KeepKey("ahead", { far = true, behind = true }, 1020)
        t:ok(key == "far" and costly ~= nil, "done: the trip is the step to keep, by the costly margin")
        t:ok(B.Opts(nil, nil).going("far", 1900), "and it's still under way")
        t:eq(B.KeepKey("other", { behind = true }, 1030), "other", "the far step done: nothing owed")
        t:eq(B.owed, nil, "and forgotten")
        -- A flight or zeppelin under way is left alone; one not begun isn't.
        local function trip() return { goal("far", 50, { kind = "flight", before = "land" }), goal("land", 3000, { deps = { "far" } }), goal("campA", -100) } end
        t:eq(keys(plan(trip(), true)), "far,land,campA", "on your way to the flight master: the flight stays")
        t:eq(keys(plan(trip())), "campA,far,land", "not begun: the step beside you, then the flight and where it lands")
        -- A step you picked, or one you've arrived at.
        for _, by in ipairs({ "you picked it", "frozen", "urgent", "arrived" }) do t:ok(B.Opts(by).hold, by .. ": nothing goes before it") end
        t:ok(not B.Opts("settling").hold and not B.Opts("flight step").hold, "a step that only just became first isn't held against them")
        t:eq(keys(plan({ goal("far", 2000), goal("campA", 60) }, false, { beside = { hold = true } })), "far,campA", "held: the first step stays")
    end)
end)

ns:Register("test", "beside: under way is told from where the trip began, and the record doesn't call it a broken promise", function(t)
    local B, RW = ns.beside, ns.routeWatch
    local trip = { key = "far", yards = 2000, t = 100 }
    t:ok(not B.Going(trip, "far", 1980, 110), "20 yd nearer: not begun")
    t:ok(B.Going(trip, "far", 1900, 110), "100 yd nearer: on your way")
    t:ok(B.Going(trip, "far", 1940, 200), "100 s and 60 yd nearer: on your way")
    t:ok(not B.Going(trip, "far", 2010, 400), "standing about at the camp: not begun")
    t:ok(not B.Going(trip, "other", 0, 400) and not B.Going(nil, "far", 0, 400), "another step's trip, or none: no")
    quietly(function()
        t:ok(B.Opts("trip", "far").going("far", 2000), "you used your hearthstone or a flight for it: under way wherever you stand")
        B.under = { key = "far" }
        t:ok(B.Opts(nil, nil).going("far", 2000), "under way when you reloaded: still")
        B.After(nil, { { goal = { key = "other" } } }, 100)
        t:eq(B.under, nil, "until another step leads")
    end)
    local info = { key = "fly:A>B", leads = "land", set = { campA = true } }
    t:ok(RW.PutOff(info, "fly:A>B", "campA") and RW.PutOff(info, "land", "campA"), "a step beside you before the trip: the trip is only put off")
    t:ok(not RW.PutOff(info, "land", "other") and not RW.PutOff(info, "other", "campA") and not RW.PutOff(nil, "land", "campA"), "any other change is weighed as before")
    t:ok(pcall(B.Line), "the diagnostics' line")
end)

-- (26.52.20) The save of 23 Dec 23:38: at the camp, "Test of Lore" 2,277 yd off was first at logout (held: settling)
-- and "kept first" after the reload, and the plan came 2,326 yd back for the camp's three quests. The change saved
-- 2,003 yd of 10,304: not the 40% a costly first step asks for.
local function campPlan(more)
    local goals = { goal("far", 2277), goal("campA", 40), goal("campB", -60), goal("campC", 90),
                    goal("other", 0, { points = { { cont = 0, wx = 0, wy = 5700 } } }) }
    local opts = { areaFirst = false, keep = "far", keepCostly = "it's a long walk out of the zone" }
    for k, v in pairs(more or {}) do opts[k] = v end
    return ns.planner:Plan(ME, goals, opts), goals
end

ns:Register("test", "beside: after a reload, the step first at logout doesn't go before the steps beside you", function(t)
    local B, LP, RW, P = ns.beside, ns.loginPromise, ns.routeWatch, ns.planner
    local with = ns.tests.With
    local login, keepWhy, promises, now, logins = LP.login, P.keepWhy, ns.db.nav.promises, RW.promisesNow, ns.db.nav.logins
    ns.db.nav.promises, RW.promisesNow, ns.db.nav.logins = {}, {}, nil
    local ok, err = pcall(quietly, function()
        with(ns, "Log", function() end, function() with(RW, "recordInTests", true, function() with(RW, "trip0", { key = "far", yards = 2277, t = time() }, function()
            t:eq(keys(campPlan()):sub(1, 4), "far,", "without the rule: kept first after the reload, as in the save")
            -- What the login rule asks of the plan, and what the logout saved: not under way.
            local rec = { key = "far", text = "far", why = "settling", costly = "it's a long walk out of the zone" }
            B.Load(rec, 1000)
            LP.login = { rec = rec, at = 1000, away = 9, state = "waiting" }
            local _, goals = campPlan()
            local key, costly = LP.KeepNow(goals, 1005)
            t:eq(key, "far", "the login rule keeps the far step")
            local plan1 = campPlan({ keep = key, keepCostly = costly, beside = B.Opts(nil, nil) })
            local got = keys(plan1)
            t:ok(got:find("^camp%u,camp%u,camp%u,far,other$") ~= nil, "the camp's three first, then the far step: " .. got)
            t:eq(LP.Weighed(plan1, ME, 1006), "kept", "the login rule: it kept its place, after the steps beside you")
            t:eq(#RW.promisesNow, 0, "no broken promise")
            -- And while a step that only just became first is held (the minute after): the same.
            got = keys(plan(goals, false, { beside = B.Opts("settling", nil) }))
            t:ok(got:find("^camp%u,camp%u,camp%u,far") ~= nil, "held as only just first: the camp still goes first: " .. got)
            -- The other way: you were on your way there when you reloaded.
            B.Load({ key = "far", going = true }, 1000)
            local function back() return { goal("far", 2277), goal("behind", -100) } end
            t:eq(keys(plan(back(), false, { beside = B.Opts(nil, nil) })), "far,behind",
                "under way at the reload: not turned round for a step behind you")
            B.Load({ key = "far" }, 1000)
            t:eq(keys(plan(back(), false, { beside = B.Opts(nil, nil) })), "behind,far", "not under way: the step beside you first")
        end) end) end)
    end)
    LP.login, P.keepWhy, ns.db.nav.promises, RW.promisesNow, ns.db.nav.logins = login, keepWhy, promises, now, logins
    if not ok then error(err, 0) end
end)

ns:Register("test", "beside: a trip under way is kept over a reload, though the quests come in a few at a time", function(t)
    local B = ns.beside
    local function lead(key) return { { goal = { key = key } } } end
    quietly(function() ns.tests.With(ns, "Log", function() end, function()
        local going = function(key, yards) return B.Opts(nil, nil).going(key, yards) end
        B.Load({ key = "tfar", going = true }, 1000)
        B.After(nil, lead("early"), 1002, { early = true })
        t:ok(going("tfar", 1200), "the first plan hasn't got it yet: still under way")
        t:ok(not going("tfar", 1350), "150 yd further from it than you were: you've left that trip")
        B.After(nil, lead("early"), 1010, { early = true, tfar = true })
        t:ok(not going("tfar", 1200), "it's there and another step leads: over")
        B.Load({ key = "tfly", leads = "tland", going = true }, 1000)
        t:ok(going("tfly", 300) and going("tland", 3000), "on your way to a flight: the step it leads to is under way too")
        B.Load({ key = "tfar" }, 1000)
        t:ok(not going("tfar", 1200), "not on your way at logout: not after it")
        -- Put off for a step on its way, then a reload.
        B.Load(nil, 900)
        B.owed = { key = "tfar", set = { tahead = true }, at = 950 }
        local rec = { key = "tahead", owed = B.OwedNow(960) }
        t:ok(rec.owed and rec.owed.key == "tfar" and rec.owed.set.tahead, "the logout saves the trip that was put off")
        t:eq(B.OwedNow(950 + B.OWED_SECS + 1), nil, "not one put off long ago")
        B.Load(rec, 90000)
        B.After(nil, lead("early"), 90002, { early = true })
        t:eq(B.KeepKey("early", { early = true }, 90003), "early", "neither is there yet: nothing asked")
        t:eq(B.KeepKey("tahead", { tahead = true, tfar = true }, 90005), "tahead", "the step on the way still goes first")
        local key, costly = B.KeepKey("tahead", { tfar = true, behind = true }, 90020)
        t:ok(key == "tfar" and costly ~= nil, "done: the trip has its place back")
        B.After(nil, lead("tfar"), 90021, { tfar = true, behind = true })
        t:ok(B.owed == nil and going("tfar", 1100), "it leads again: nothing owed, and still under way")
    end) end)
end)
