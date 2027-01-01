-- Self-tests for 26.53.157: a step done where you stand is never arrived at (Nav/RouteWatch.lua RW.InPlace), a mode switched on and
-- off gives back the route you had (Nav/ModeBack.lua), and being sent over the sea and away again is a broken promise.
-- 31 Dec, 18:25 to 18:30: the hearthstone to Grom'gol for Stranglethorn's quests, professions mode on for three seconds, and
-- "Cast Teleport: Moonglade" first from then on, over a /reload too.

local _, ns = ...
local with = ns.tests.With

local HERE, OVER, ZONE = 987801, 987802, 990201   -- two continents and a zone of the test's own
local AXE, CAST = "900213:1", "cross:" .. OVER
local function at(x, y) return { cont = HERE, wx = x, wy = y or 0, map = ZONE } end
local function quest(key, x) return { key = key, text = "Kill " .. key, weight = 1, points = { at(x) } } end
local function cast(me) return { key = CAST, text = "Cast Teleport: Moonglade", weight = 1, toCont = OVER, cast = { kind = "spell", spell = "Teleport: Moonglade" }, points = { at(me.wx) } } end
local function planOf(...)
    local out = {}
    for i, g in ipairs({ ... }) do out[i] = { goal = g, point = g.points[1] } end
    return out
end

-- Runs fn(w) on a route of its own; all of it is put back. w.me: you; w.mode: professions mode is on;
-- w.ask(goals) -> what N:Options puts first, and why; w.show(goal, ...) the plan as it came out, noted as Nav.lua does
local function world(fn)
    local N, RW, PF, nav = ns.nav, ns.routeWatch, ns.profFocus, ns.db.nav
    local w = { me = at(0), log = {} }
    local goals, current = N._Goals(), N.current
    for _, k in ipairs({ "key", "choice", "said", "back", "trip" }) do ns.modeBack[k] = nil end
    nav.modeBefore, nav.sentOver, nav.arrivedHold = nil, nil, nil   -- (each run of this begins afresh; yours are put aside: TestAside.lua)
    local was = { RW.history, RW.flips, RW.lastDiff, RW.planKeys, RW.promisesNow, RW.modeHolds, nav.promises, nav.firstIgnored }
    RW.history, RW.flips, RW.lastDiff, RW.planKeys, RW.promisesNow, RW.modeHolds, nav.promises, nav.firstIgnored = {}, 0, nil, nil, {}, nil, nil, nil
    function w.ask(list)
        N._Goals(list)
        N.keepBack = nil
        local o = N:Options()
        return o.first, o.by
    end
    function w.show(...)
        local plan, old = planOf(...), N.plan and N.plan[1] and N.plan[1].goal
        RW.NotePlan(plan)
        local s = plan[1]
        if not old or old.key ~= s.goal.key then
            local o = old and { key = old.key, text = old.text, yards = 373, onRoute = true, newToOld = 373 } or nil
            RW.Changed(o, { key = s.goal.key, text = s.goal.text, yards = math.abs(s.point.wx - w.me.wx) }, #plan, nil, time())
        end
        N.plan, N.current = plan, { goal = s.goal, point = s.point }
    end
    local ok, err = pcall(function()
        with(RW, "recordInTests", true, function() with(ns, "Log", function(_, _, s) w.log[#w.log + 1] = tostring(s) end, function()
        with(ns.problems, "Note", function() end, function() with(N, "PlayerPos", function() return w.me end, function() with(N, "plan", nil, function()
        with(N, "ZoneOf", function(m) return m end, function()
        -- (What N:Options prices for the planner isn't asked here: no plan is made with it.)
        with(N, "AreaSplit", function() end, function() with(N, "PickupKeys", function() end, function() with(ns.transit, "PlanCost", function() return function() end end, function()
        with(PF, "On", function() return w.mode == true end, function() with(PF, "Plan", function() return { { name = "Herbalism" } } end, function()
        with(PF, "Buying", function() return false end, function() fn(w, N, RW) end)
        end) end) end) end) end) end) end) end) end) end) end)
    end)
    N._Goals(goals)
    N.current = current
    RW.history, RW.flips, RW.lastDiff, RW.planKeys, RW.promisesNow, RW.modeHolds, nav.promises, nav.firstIgnored = was[1], was[2], was[3], was[4], was[5], was[6], was[7], was[8]
    if not ok then error(err, 0) end
end
local function said(w, words)
    for _, s in ipairs(w.log) do if s:find(words, 1, true) then return true end end
    return false
end

ns:Register("test", "mode back: three seconds of professions mode, and the quests you crossed for lead again (31 Dec, 18:27)", function(t)
    world(function(w, N, RW)
        local axe, b, c = quest(AXE, 373), quest("900214:1", 600), quest("900215:1", 800)
        local all = { axe, b, c, cast(w.me) }
        w.ask(all); w.show(axe, b, c, all[4])
        t:eq(w.ask(all), AXE, "within 450 yd of it")
        t:eq(RW.held, AXE, "arrived: held")
        -- 18:27:32: professions mode. Its route has no quests: the way back over the sea leads.
        w.mode = true
        local herbs = { cast(w.me) }
        w.ask(herbs); w.show(herbs[1])
        w.ask(herbs)
        t:eq(RW.held, nil, "a cast isn't arrived at, however near your own feet are")
        t:eq(ns.db.nav.arrivedHold, nil, "nor is a hold saved")
        -- 18:27:35: off. The first plan may still have the mode's steps.
        w.mode = nil
        t:eq(w.ask(herbs), nil, "the steps not gathered again yet: nothing is held first")
        w.show(herbs[1])
        local first, by = w.ask(all)
        t:eq(first, AXE, "the quests are back: the one that led before leads again")
        t:eq(by, "settling", "as a step that has just become first, not as one you picked")
        w.show(axe, b, c, all[4])
        t:eq(RW.held, AXE, "and it's held as it was")
        t:eq(ns.modeBack.back, nil, "that's settled")
        t:eq(w.ask(all), AXE, "the next plan: still")
        t:ok(said(w, "you stopped professions mode"), "the log says why")
        t:eq(#RW.promisesNow, 0, "what led in the mode was promised to nobody")
        t:eq(RW.flips, 0, "and it's no going back and forth")
        -- On and off before a plan was made in it: nothing happened.
        w.mode = true; w.mode = nil
        t:eq(w.ask(all), AXE, "on and off between two plans: the same step")
    end)
end)

ns:Register("test", "mode back: gone elsewhere meanwhile, done meanwhile, and one mode inside another", function(t)
    world(function(w, N)
        local MB, axe, b = ns.modeBack, quest(AXE, 373), quest("900214:1", 600)
        local all, herb = { axe, b }, { quest("900216:1", 50) }
        w.ask(all); w.show(axe, b)
        w.mode = true; w.ask(herb); w.show(herb[1])
        w.me = at(5000)
        w.mode = nil
        t:eq(w.ask(all), nil, "5,000 yd away since: it isn't put first")
        t:eq(N.keepBack and N.keepBack.key, AXE, "but it's the one to keep, by the usual rule")
        w.show(b, axe)
        t:eq(MB.back, nil, "and that's settled with the next plan")
        -- Done while the mode was on.
        w.me = at(0)
        w.mode = true; w.ask(herb); w.show(herb[1])
        w.mode = nil
        t:eq(w.ask({ axe }), nil, "the step that led isn't there any more: nothing is put first")
    end)
    local MB, list = ns.modeBack, {}
    t:eq(MB.Turn(list, "profs", { choice = "usual", key = "a" }), nil, "a mode on")
    t:eq(MB.Turn(list, "focus", { choice = "profs", key = "b" }), nil, "another from there")
    t:eq((MB.Turn(list, "profs", { choice = "focus", key = "c" }) or {}).key, "b", "back to the first: its step")
    t:eq((MB.Turn(list, "usual", { choice = "profs", key = "b" }) or {}).key, "a", "back to the usual route: its own")
    t:eq(#list, 0, "nothing left over")
    for i = 1, 9 do MB.Turn(list, "x" .. i, { choice = "y" .. i }) end
    t:eq(#list, MB.MOST, "and it doesn't grow")
end)

ns:Register("test", "route watch: a step done where you stand is never arrived at, and an older version's hold on one goes", function(t)
    local RW, RS, LP = ns.routeWatch, ns.routeSettle, ns.loginPromise
    t:ok(RW.InPlace({ cast = { kind = "hearth" } }) and RW.InPlace({ anywhere = true }), "a cast, your hearthstone, a thing to make or use anywhere")
    t:ok(not RW.InPlace({ crossing = "x", points = { at(0) } }) and not RW.InPlace(nil), "a boat has its dock")
    world(function(w, N)
        local axe, c = quest(AXE, 373), cast(w.me)
        -- Saved by the version before: held again after the reload then.
        ns.db.nav.arrivedHold = { key = CAST, text = c.text, cont = HERE, wx = 0, wy = 0, at = time() }
        with(RW, "loadedAt", time(), function()
            N.current = nil
            t:eq(RW.Arrived({ [AXE] = true }, w.me), nil, "the cast not on the route yet: nothing")
            N._Goals({ axe, c })
            t:eq(RW.Arrived({ [AXE] = true, [CAST] = true }, w.me), nil, "on the route: not taken up again")
            t:eq(ns.db.nav.arrivedHold, nil, "and dropped for good")
        end)
        -- A crossing held at its dock that turns into a cast (your hearthstone is ready).
        local boat = { key = CAST, text = "Boat", toCont = OVER, crossing = "x", points = { at(100) } }
        N._Goals({ axe, boat })
        N.current = { goal = boat, point = boat.points[1] }
        t:eq(RW.Arrived({ [AXE] = true, [CAST] = true }, w.me), CAST, "at the dock: held, as ever")
        t:ok(ns.db.nav.arrivedHold and ns.db.nav.arrivedHold.placed, "saved as one with a place")
        N._Goals({ axe, c })
        t:eq(RW.Arrived({ [AXE] = true, [CAST] = true }, w.me), nil, "a cast now: let go")
        -- The step first at logout.
        with(LP, "login", { rec = { key = CAST, text = c.text, why = "arrived", costly = "a crossing", choice = LP.Choice() }, at = time(), state = "waiting" }, function()
            with(ns.db.nav, "logins", {}, function()
                t:eq(LP.KeepNow({ axe, c }, time()), nil, "arrived at it at logout: no promise")
                t:eq(LP.login.state, "free", "and that's said: " .. LP.Line(LP.login.entry))
            end)
        end)
        with(LP, "login", { rec = { key = CAST, why = "hearthstone", costly = "a crossing", choice = LP.Choice() }, at = time(), state = "waiting" }, function()
            local key, costly = LP.KeepNow({ axe, c }, time())
            t:ok(key == CAST and costly ~= nil, "one you've spent something on is kept as before")
        end)
    end)
    -- While you're casting it, it stays; standing where it's done says nothing.
    local c = cast(at(0))
    t:eq(RS.Frozen(c, c.points[1], at(0), {}), nil, "not casting: free to change")
    t:eq(RS.Frozen(c, c.points[1], at(0), { casting = "Teleport: Moonglade" }), "you're casting it", "casting it: it stays")
    t:eq(RS.Frozen(c, c.points[1], at(0), { casting = "Regrowth" }), nil, "another spell: not")
    t:ok(RS.CastsIt({ cast = { kind = "hearth" } }, "Hearthstone"), "your hearthstone")
end)

ns:Register("test", "broken promises: sent over the sea for a zone's quests and sent away before they're done", function(t)
    world(function(w, N, RW)
        local axe, b, c, back = quest(AXE, 373), quest("900214:1", 600), quest("900215:1", 800), cast(w.me)
        local over = { key = "cross:" .. HERE, toCont = HERE, forZone = ZONE }
        N._Goals({ axe, b, c, back })
        t:eq(RW.Landed({ over }, HERE, time()), nil, "a crossing the route hadn't put first: you went by yourself")
        RW.history[1] = { from = "x", to = over.key, t = 0 }
        t:ok(RW.Landed({ over }, HERE, time()), "one it had: what it's for counts")
        t:eq(RW.SentAway(planOf(axe, b, c, back), time()), nil, "its quests first: as promised")
        t:eq(ns.db.nav.sentOver.n, 3, "three steps there")
        -- In another mode it's your own doing; picked too.
        w.mode = true
        t:eq(RW.SentAway(planOf(back, axe, b, c), time() + 94), nil, "professions mode on: yours")
        w.mode = nil
        with(RW, "forced", { key = CAST, by = "you picked it" }, function()
            t:eq(RW.SentAway(planOf(back, axe, b, c), time() + 94), nil, "picked: yours")
        end)
        t:eq(RW.SentAway(planOf(back, c), time() + 94), nil, "two of three done: the zone was seen to")
        with(RW, "forced", { key = CAST, by = "arrived" }, function()
            local p = RW.SentAway(planOf(back, axe, b, c), time() + 96)
            t:eq(p and p.theme, "crossing", "the way back first with all of them left: a broken promise")
            t:ok(p and RW.PromiseLine(p):find("3 of 3 step(s) still to do", 1, true) and p.more:find("arrived", 1, true), "the record: " .. tostring(p and RW.PromiseLine(p)))
        end)
        t:eq(RW.SentAway(planOf(back, axe, b, c), time() + 97), nil, "said once")
        -- A cast is 0 yd off, and was "on the way" to everything.
        RW.trip0 = { key = AXE, yards = 900, t = time() - 100 }
        local e = { t = time() }
        local p = RW.CheckPromise({ key = AXE, text = "axes", yards = 373, onRoute = true, newToOld = 373 }, { key = CAST, text = "Cast", yards = 0 }, e)
        t:eq(p and p.theme, "crossing", "500 yd on your way there, then a cast away over the sea: counted")
    end)
end)

ns:Register("test", "route changes: a hold that begins right after a mode changed says so", function(t)
    world(function(w, N, RW)
        local axe = quest(AXE, 373)
        N._Goals({ axe })
        N.current = { goal = axe, point = axe.points[1] }
        t:eq(RW.Arrived({ [AXE] = true }, w.me), AXE, "held")
        t:eq(RW.modeHolds, nil, "no mode changed: nothing to say")
        RW.held, ns.db.nav.arrivedHold = nil, nil
        ns.modeBack.said = { words = "you stopped professions mode", t = time() }
        RW.Arrived({ [AXE] = true }, w.me)
        t:eq(RW.modeHolds and #RW.modeHolds, 1, "right after one: kept")
        local found
        for _, l in ipairs(RW.Lines()) do if l:find("HELD RIGHT AFTER A MODE CHANGED", 1, true) and l:find("you stopped professions mode", 1, true) then found = true end end
        t:ok(found, "and it stands in the route changes")
        t:ok(RW.MoreLine({ mode = "you stopped professions mode" }):find("right after you stopped", 1, true) ~= nil, "a change of first step says it too")
        t:eq(ns.modeBack.Since(time() + ns.modeBack.RIGHT_AFTER + 1), nil, "a minute later it isn't the mode's doing any more")
    end)
end)
