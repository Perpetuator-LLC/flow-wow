-- Self-tests for the route keeping its word over a logout (Modules/Nav/LoginPromise.lua, 0.35.927). Same
-- harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- The case: the arrow said to hearth to Freewind Post for Hypercapacitor Gizmo; the player hearthed at
-- 22:16 and logged out at 22:17. The hold on that step was two hours of the wall clock, so it ran out at
-- 00:16; at the next day's login the route had no step to keep and sent them on a flight to Ratchet.
-- Stood in for by steps on a line: you at 0, the Gizmo at 400, Ratchet's turn-in at -200, one more at 700.

local _, ns = ...

local with = ns.tests.With
local function goal(key, x, text) return { key = key, text = text or key, points = { { cont = 0, wx = x, wy = 0 } } } end
local function quietly(fn)
    local P, LP, RW = ns.planner, ns.loginPromise, ns.routeWatch
    local steady, hold, keepWhy, login = P.steady, P.travelHold, P.keepWhy, LP.login
    local promises, now, forced, logins = ns.db.nav.promises, RW.promisesNow, RW.forced, ns.db.nav.logins
    ns.db.nav.promises, RW.promisesNow, ns.db.nav.logins = {}, {}, nil
    local ok, err = pcall(with, ns, "Log", function() end, function() with(ns.problems, "Note", function() end, fn) end)
    P.steady, P.travelHold, P.keepWhy, LP.login = steady, hold, keepWhy, login
    ns.db.nav.promises, RW.promisesNow, RW.forced, ns.db.nav.logins = promises, now, forced, logins
    if not ok then error(err, 0) end
end

ns:Register("test", "login promise: a hold counts only time in game, not the night you were logged out", function(t)
    local LP, N, RW = ns.loginPromise, ns.nav, ns.routeWatch
    -- Hearthed at 22:16 (time 1000), logged out at 22:17 (1060), back 18 hours later.
    local gap = 18 * 3600
    local trip = { key = "pickup:5151", why = "hearthstone", at = 1000, till = 1000 + N.TRIP_HOLD }
    local present = { ["pickup:5151"] = true }
    t:eq(N.HeldTrip(trip, present, 1060 + gap), nil, "on the wall clock the hold has run out (the bug)")
    local arrived = { key = "x", cont = 0, wx = 0, wy = 0, at = 1050 }
    t:eq(LP.Shift({ trip = trip, arrived = arrived, none = nil }, gap), 2, "both saved holds moved on")
    t:eq(N.HeldTrip(trip, present, 1060 + gap), "pickup:5151", "moved on by the time away: still held, a minute of it used")
    t:eq(trip.till - (1060 + gap), N.TRIP_HOLD - 60, "the hold has what was left at logout")
    t:eq(arrived.at, 1050 + gap, "the step you'd arrived at too")
    t:eq(LP.Shift({ trip = trip }, -5), 0, "a clock that went back: nothing moved")
    t:eq(LP.Shift({ trip = trip }, nil), 0, "no logout time saved (an older Flow): nothing moved")
    -- LP.Load does it with the saved data, and makes the logout's first step this login's promise.
    quietly(function()
        local nav = { outAt = 1060, trip = { key = "pickup:5151", why = "hearthstone", at = 1000, till = 1000 + N.TRIP_HOLD },
                      arrivedHold = { key = "x", cont = 0, wx = 0, wy = 0, at = 1050 }, atLogout = { key = "pickup:5151", text = "Accept: Hypercapacitor Gizmo", why = "hearthstone", t = 1060 } }
        local L = LP.Load(nav, 1060 + gap)
        t:eq(nav.trip.till, 1000 + N.TRIP_HOLD + gap, "Load: the trip's hold moved on")
        t:ok(L and L.state == "waiting" and L.rec.key == "pickup:5151" and L.away == gap, "Load: the step first at logout is the promise")
        t:eq(RW.Restored(nav.arrivedHold, { x = true }, { cont = 0, wx = 0, wy = 0 }, 1060 + gap + 5, 1060 + gap), "x",
            "the step you'd arrived at is held again after a long logout, if you're still at it")
        t:eq(LP.Load({}, 5000), nil, "nothing saved: no promise")
    end)
end)

ns:Register("test", "login promise: logout saves the step first and why it was held", function(t)
    local LP, N = ns.loginPromise, ns.nav
    local plan, trip = N.plan, N.trip
    local RW, RS = ns.routeWatch, ns.routeSettle
    local forced, held, frozen, sel = RW.forced, RW.held, RS.frozen, N.selection
    RW.forced, RW.held, RS.frozen, N.selection = nil, nil, nil, nil
    local ok, err = pcall(function()
        local g = goal("pickup:5151", 1216, "Accept: Hypercapacitor Gizmo")
        N.plan = { { goal = g, point = g.points[1] } }
        N.trip = { key = "pickup:5151", why = "hearthstone", till = time() + 60 }
        local nav = {}
        local rec = LP.SaveLogout(nav, 1060)
        t:eq(nav.outAt, 1060, "the logout time")
        t:ok(rec and rec.key == "pickup:5151" and rec.why == "hearthstone" and rec.wx == 1216, "the step, its spot and why: " .. tostring(rec and rec.why))
        t:eq(LP.Costly(rec), LP.COSTLY.hearthstone, "a step you spent your hearthstone on is kept by the costly margin")
        N.trip = nil
        rec = LP.SaveLogout(nav, 1070)
        t:eq(rec and rec.why, nil, "first because it's shortest: no hold")
        t:eq(LP.Costly({ key = rec.key, why = rec.why }), nil, "kept by the plain margin")
        N.plan = nil
        t:eq(LP.SaveLogout(nav, 1080), rec, "no plan this session (logged out at once): the record from before stays")
        t:eq(N.HeldWhy(nil), nil, "HeldWhy: no step")
    end)
    N.plan, N.trip = plan, trip
    RW.forced, RW.held, RS.frozen, N.selection = forced, held, frozen, sel
    if not ok then error(err, 0) end
end)

ns:Register("test", "login promise: the step first at logout stays first unless another saves enough", function(t)
    local LP, P = ns.loginPromise, ns.planner
    quietly(function()
        local p = { cont = 0, wx = 0, wy = 0 }
        local gizmo, ratchet = goal("pickup:5151", 400, "Gizmo"), goal("1221:done", -200, "Ratchet")
        local more = goal("more", 700)
        local goals = { gizmo, ratchet, more }
        -- Without the promise (as before), the shorter order puts Ratchet first: -200, then 400, 700 is
        -- 1100 yd; Gizmo first is 400, 700, -200: 1600 yd. It saves 500 yd of 1600 (31%).
        local plan = P:Plan(p, goals, { areaFirst = false })
        t:eq(plan and plan[1].goal.key, "1221:done", "no step kept: Ratchet first (what happened at the login)")
        local present = { ["pickup:5151"] = true, ["1221:done"] = true, more = true }
        -- Hearthed for it: kept by the costly margin (40% and 1000 yd).
        local rec = { key = "pickup:5151", text = "Gizmo", why = "hearthstone" }
        local key = LP.KeepKey(rec, present, 5)
        t:eq(key, "pickup:5151", "the step at logout is the one to keep")
        plan = P:Plan(p, goals, { areaFirst = false, keep = key, keepCostly = LP.Costly(rec) })
        t:eq(plan and plan[1].goal.key, "pickup:5151", "hearthed for it: it stays first (500 yd isn't 40% and 1000 yd)")
        -- Simply first at logout: the plain margin (15% and 200 yd), which 500 of 1600 clears.
        rec = { key = "pickup:5151", text = "Gizmo" }
        plan = P:Plan(p, goals, { areaFirst = false, keep = LP.KeepKey(rec, present, 5), keepCostly = LP.Costly(rec) })
        t:eq(plan and plan[1].goal.key, "1221:done", "first by distance alone: a clearly shorter order still wins")
        -- ...once that has settled, as in a session.
        plan = P:Plan(p, goals, { areaFirst = false, keep = "pickup:5151", challenger = function() return false, 1 end })
        t:eq(plan and plan[1].goal.key, "pickup:5151", "not settled yet: the step at logout stays")
        -- An urgent step still comes first (N:Options asks it first: keep isn't used then).
        plan = P:Plan(p, { gizmo, ratchet, more, goal("bags", 50) }, { areaFirst = false, first = "bags", keep = "pickup:5151" })
        t:eq(plan and plan[1].goal.key, "bags", "urgent first")
        -- A flight step at logout: the step it led to (a new flight step comes once that step leads).
        t:eq(LP.KeepKey({ key = "fly:A>B", leads = "1221:done" }, present, 5), "1221:done", "a flight at logout: the step it was for")
        local k, why = LP.KeepKey({ key = "gone" }, present, 5)
        t:ok(k == nil and why == "waiting", "not on the route yet (quest data comes in late): waits")
        k, why = LP.KeepKey({ key = "gone" }, present, LP.WAIT + 1)
        t:ok(k == nil and why == "gone", "still not there after " .. LP.WAIT .. " s: done, or no longer a step")
    end)
end)

ns:Register("test", "login promise: at login the log says what was first at logout and what is now, and a lost step is a broken promise (theme login)", function(t)
    local LP, RW, P = ns.loginPromise, ns.routeWatch, ns.planner
    t:eq(RW.Theme({ newKey = "x", login = true }), "login", "its own theme")
    t:eq(RW.Theme({ newKey = "x", login = true, forcedBy = "urgent" }), "urgent", "an urgent step stays urgent")
    t:ok(RW.Broken({ onRoute = true, login = true }), "first at logout: a promise, however far you'd gone")
    t:ok(not RW.Broken({ onRoute = true, login = true, picked = true }), "your own pick: not broken")
    t:ok(not RW.Broken({ onRoute = false, login = true }), "done (off the route): not broken")
    quietly(function()
        with(RW, "recordInTests", true, function()
            local gizmo, ratchet = goal("pickup:5151", 400, "Gizmo"), goal("1221:done", -200, "Ratchet")
            local p = { cont = 0, wx = 0, wy = 0 }
            local function result(a, b) return { { goal = a, point = a.points[1] }, { goal = b, point = b.points[1] } } end
            -- Kept.
            LP.login = { rec = { key = "pickup:5151", text = "Gizmo", why = "hearthstone" }, at = 1000, away = 3600, state = "waiting" }
            t:eq(LP.KeepNow({ gizmo, ratchet }, 1005), "pickup:5151", "KeepNow: the step to keep")
            P.keepWhy, P.steady, RW.forced = nil, nil, nil
            t:eq(LP.Weighed(result(gizmo, ratchet), p, 1006), "kept", "it led the plan: kept")
            local list = ns.db.nav.logins
            t:ok(list and #list == 1 and list[1].state == "kept", "the login is kept in the record")
            t:eq(LP.KeepNow({ gizmo, ratchet }, 1007), nil, "decided: nothing more to keep")
            t:eq(#RW.promisesNow, 0, "kept: no broken promise")
            -- Lost to a shorter order (as the Ratchet case would be, before the fix).
            LP.login = { rec = { key = "pickup:5151", text = "Gizmo" }, at = 1000, state = "waiting" }
            LP.KeepNow({ gizmo, ratchet }, 1005)
            P.keepWhy = { key = "pickup:5151", code = "weighed" }
            P.steady = { kept = false, key = "pickup:5151", keptText = "Gizmo", newKey = "1221:done", newText = "Ratchet", newCost = 1300, keptCost = 1700 }
            t:eq(LP.Weighed(result(ratchet, gizmo), p, 1006), "changed", "another led the plan: changed")
            local e = LP.login.entry
            t:ok(e and e.because and e.because:find("saves 400 yd", 1, true) ~= nil, "because: the planner's words: " .. tostring(e and e.because))
            local line = LP.Line(e, function() return "" end)
            t:ok(line:find("at logout Gizmo", 1, true) and line:find("now Ratchet", 1, true), "the line: " .. line)
            local rec = RW.promisesNow[#RW.promisesNow]
            t:ok(rec and rec.theme == "login", "a broken promise, theme login: " .. tostring(rec and RW.PromiseLine(rec)))
            t:ok(rec and rec.more and rec.more:find("first at logout", 1, true) ~= nil, "it says it was the step at logout")
            t:ok(ns.db.nav.promises.themes and ns.db.nav.promises.themes.login and ns.db.nav.promises.themes.login.n == 1, "counted across sessions")
            -- Settling: kept for now, decided later.
            LP.login = { rec = { key = "pickup:5151", text = "Gizmo" }, at = 1000, state = "waiting" }
            LP.KeepNow({ gizmo, ratchet }, 1005)
            P.steady = { kept = true, settling = 1, key = "pickup:5151", newKey = "1221:done" }
            t:eq(LP.Weighed(result(gizmo, ratchet), p, 1006), "settling", "kept while the other settles: not decided yet")
            t:eq(LP.KeepNow({ gizmo, ratchet }, 1010), "pickup:5151", "still kept while it settles")
            -- An urgent step: changed, said why.
            LP.login = { rec = { key = "pickup:5151", text = "Gizmo" }, at = 1000, state = "waiting" }
            LP.KeepNow({ gizmo, ratchet }, 1005)
            local bags = goal("bags", -300, "Sell: bags full")   -- (behind you: not on the way to the Gizmo)
            P.keepWhy, P.steady, RW.forced = nil, nil, { key = "bags", by = "urgent" }
            LP.Weighed(result(bags, gizmo), p, 1006)
            t:eq(LP.login.because, "asked first: urgent", "an urgent step: said so")
            t:eq(RW.promisesNow[#RW.promisesNow].theme, "urgent", "its theme: urgent")
            -- The diagnostics' lines.
            local lines = table.concat(LP.Lines(), "\n")
            t:ok(lines:find("at the last logout", 1, true) and lines:find("first now", 1, true), "diagnostics: at logout and first now")
        end)
    end)
    -- Not while the self-tests run (without recordInTests): their steps aren't yours.
    local login = LP.login
    LP.login = { rec = { key = "k" }, at = 0, state = "waiting" }
    local k = LP.KeepNow({ { key = "k" } }, 1)
    LP.login = login
    t:eq(k, nil, "during the self-tests: nothing kept")
end)

-- (0.35.931) "Today the player also added dungeons to the custom route": a first step that changed because of
-- your own choice isn't a broken promise, and the login line says which of the four it was.
ns:Register("test", "login promise: the login line tells your own choice, a hold that ran out and a rule apart", function(t)
    local LP, RW, P = ns.loginPromise, ns.routeWatch, ns.planner
    -- Pure parts.
    local was = { order = "distance", custom = "", pick = nil }
    t:eq(LP.ChoiceWords(was, { order = "distance", custom = "" }), nil, "nothing changed")
    t:eq(LP.ChoiceWords(was, { order = "custom", custom = "dungeon:gnomeregan,dungeon:rfd" }), "you made a custom route", "dungeons added since logout")
    t:eq(LP.ChoiceWords({ order = "custom", custom = "a" }, { order = "custom", custom = "a,b" }), "you changed your custom route", "a line added")
    t:eq(LP.ChoiceWords({ order = "custom", custom = "a" }, { order = "distance", custom = "" }), "you cleared your custom route", "cleared")
    t:eq(LP.ChoiceWords(was, { order = "shortest", custom = "" }), "you chose another order (shortest)", "another order")
    t:eq(LP.ChoiceWords({ order = "xp", custom = "" }, was), nil, "from before Most XP became part of Auto: not your doing (26.53.228)")
    t:eq(LP.ChoiceWords({ order = "distance", custom = "", mode = "focus3" }, { order = "auto", custom = "", mode = "focus3" }), nil, "nor the order's new name in Auto")
    t:eq(LP.ChoiceWords(was, { order = "distance", custom = "", pick = "k" }), "you picked a step to go first", "a pick")
    t:eq(LP.ChoiceWords(nil, was), nil, "a record from before this version: not known")
    local rec = { key = "pickup:5151", why = "hearthstone" }
    t:eq(LP.HoldLost(rec, { key = "pickup:5151", till = 200 }, 100), false, "the trip still holds it")
    t:eq(LP.HoldLost(rec, { key = "pickup:5151", till = 50 }, 100), true, "the trip ran out")
    t:eq(LP.HoldLost(rec, nil, 100), true, "the trip ended")
    t:eq(LP.HoldLost({ key = "x", why = "arrived" }, nil, 100), false, "not a trip: no hold to lose")
    t:eq(LP.Cause({ key = "a", by = "you picked it" }, "a", true), "yours", "your pick")
    t:eq(LP.Cause({ key = "a", by = "urgent" }, "a", true), "hold", "the hold ran out (then urgent)")
    t:eq(LP.Cause(nil, "a", false), "rule", "a rule")
    t:ok(not RW.ChoiceChanged({ key = "k" }) and not RW.ChoiceChanged(nil), "a trip with no choice saved: not changed")
    t:ok(RW.ChoiceChanged({ key = "k", choice = "not|this|one" }), "a trip begun under another choice: changed (yours)")
    quietly(function()
        with(RW, "recordInTests", true, function()
            local gizmo, ratchet = goal("pickup:5151", 400, "Gizmo"), goal("1221:done", -200, "Ratchet")
            local p = { cont = 0, wx = 0, wy = 0 }
            local function result(a, b) return { { goal = a, point = a.points[1] }, { goal = b, point = b.points[1] } } end
            P.keepWhy, P.steady, RW.forced = nil, nil, nil
            -- Your custom route changed since logout: let go at once, yours, no broken promise.
            local now = LP.Choice()
            LP.login = { rec = { key = "pickup:5151", text = "Gizmo", why = "hearthstone",
                                 choice = { order = now.order, custom = now.custom .. ",dungeon:test", pick = now.pick } }, at = 1000, state = "waiting" }
            t:eq(LP.KeepNow({ gizmo, ratchet }, 1005), nil, "your route changed: nothing kept for the logout")
            t:ok(LP.login.state == "changed" and LP.login.cause == "yours", "said: your own choice (" .. tostring(LP.login.because) .. ")")
            t:ok(LP.Line(LP.login.entry):find(LP.CAUSES.yours, 1, true) ~= nil, "the line says it: " .. LP.Line(LP.login.entry))
            t:eq(#RW.promisesNow, 0, "not a broken promise")
            -- You picked Ratchet: yours.
            LP.login = { rec = { key = "pickup:5151", text = "Gizmo" }, at = 1000, state = "waiting" }
            LP.KeepNow({ gizmo, ratchet }, 1005)
            RW.forced = { key = "1221:done", by = "you picked it" }
            LP.Weighed(result(ratchet, gizmo), p, 1006)
            t:eq(LP.login.cause, "yours", "your pick: yours")
            t:eq(#RW.promisesNow, 0, "your pick: not a broken promise")
            -- The hold had run out, then a shorter order: hold, a broken promise.
            LP.login = { rec = { key = "pickup:5151", text = "Gizmo", why = "hearthstone" }, at = 1000, state = "waiting", holdLost = true }
            LP.KeepNow({ gizmo, ratchet }, 1005)
            RW.forced = nil
            LP.Weighed(result(ratchet, gizmo), p, 1006)
            t:ok(LP.login.cause == "hold" and LP.login.because:find("hold had run out", 1, true) ~= nil, "the hold ran out: " .. tostring(LP.login.because))
            t:eq(RW.promisesNow[#RW.promisesNow] and RW.promisesNow[#RW.promisesNow].theme, "login", "a broken promise, theme login")
            -- Not on the route after the wait, with a custom route on: it isn't on yours.
            with(ns.focus, "Active", function() return true end, function()
                LP.login = { rec = { key = "gone:1", text = "Gone" }, at = 1000, state = "waiting" }
                LP.KeepNow({ gizmo, ratchet }, 1000 + LP.WAIT + 1)
            end)
            t:ok(LP.login.state == "gone" and LP.login.cause == "yours", "not on your custom route: yours")
            LP.login = { rec = { key = "gone:1", text = "Gone" }, at = 1000, state = "waiting" }
            with(ns.focus, "Active", function() return false end, function() LP.KeepNow({ gizmo, ratchet }, 1000 + LP.WAIT + 1) end)
            t:eq(LP.login.cause, "done", "no custom route: done")
        end)
    end)
end)
