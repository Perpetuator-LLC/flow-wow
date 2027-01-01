-------------------------------------------------------------------------------
-- Flow - Nav/LoginPromise.lua
-- The route keeps its word over a logout (0.35.927).
--
-- "Last night it told me to hearth to Freewind Post, so I hearthed there and logged out. I log in
-- today and it immediately tells me to fly from Freewind Post to Ratchet. I was near the Crossroads;
-- staying there would have been much better. Now I've done the wrong thing and it costs time and gold."
--
-- What let it happen: the step your hearthstone was spent on is held first for N.TRIP_HOLD seconds
-- (Nav.lua, N.Commit), measured on the wall clock. Hearthed at 22:16, logged out at 22:17: the hold ran
-- out at 00:16, while you slept. And nothing else carried the route's word over the logout: the planner
-- keeps the step first in its last plan (P.KeepFirst), but the first plan after a login has no last plan,
-- so any step a few yards shorter took over, and RouteWatch, which starts afresh each session, never
-- saw it as a broken promise.
--
-- Now, for every kind of hold and every first step:
--   * Holds count only time in game. At logout (and at a /reload) Flow notes the time; at the next load
--     every hold saved with the clock (the trip your hearthstone or a flight was used for, nav.trip; the
--     step you'd arrived at, nav.arrivedHold) is moved on by the time you were away (LP.Shift).
--   * The step first when you logged out, and why it was held (your hearthstone, a flight, a crossing,
--     arrived, your pick, ...), is the promise at login. For LP.WAIT seconds after the load it's the step
--     the planner keeps first (OPT.keep), under the same rules a session uses: another step goes first
--     only to save 15% and 200 yd, or 40% and 1000 yd when it was a trip you'd spent something on or is
--     costly to start, and once that has settled (RouteSettle.lua). An urgent step and your own pick
--     still come first.
--   * Each login says what happened, in the log ("login: first step at logout X (held: why), now Y,
--     because ...") and the diagnostics ("--- logout and login"), and a step that lost its place is a
--     broken promise of its own theme, "login" (RouteWatch.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local LP = {}
ns.loginPromise = LP

LP.WAIT = 90    -- seconds after a load in which the step first at logout is weighed (quest data comes in late)
LP.KEEP = 6     -- logins kept in the record (per character)

local dist = ns.api.Dist

-- What a hold reason makes the step at login: a trip you spent something on needs the costly margin.
LP.COSTLY = {
    hearthstone = "a trip you used your hearthstone for",
    flight = "a trip you took a flight for",
    zeppelin = "a trip you took a zeppelin or boat for",
    crossing = "a trip you crossed the sea for",
    ["flight step"] = "a flight",
}

-- Pure: move each saved hold on by `gap` seconds (the time logged out), so it counts only time in game.
-- holds: { name = hold } (a hold may be nil); fields: the clock fields to move (default at, till).
-- -> how many holds were moved.
function LP.Shift(holds, gap, fields)
    if type(holds) ~= "table" or type(gap) ~= "number" or gap <= 0 then return 0 end
    local n = 0
    for _, h in pairs(holds) do
        if type(h) == "table" then
            for _, f in ipairs(fields or { "at", "till" }) do
                if type(h[f]) == "number" then h[f] = h[f] + gap end
            end
            n = n + 1
        end
    end
    return n
end

-- Pure: the record saved at logout. first: { key, text, cont, wx, wy, leads }; why: why it was held
-- (nil: it was simply first); costly: what made it costly to start (RS.CostlyNow), or nil.
-- choice: LP.Choice() then (the order, your custom route, your pick).
function LP.Record(first, why, costly, now, choice)
    if type(first) ~= "table" or not first.key then return nil end
    return { key = first.key, text = first.text, why = why, costly = costly, leads = first.leads,
             cont = first.cont, wx = first.wx, wy = first.wy, t = now, choice = choice }
end

-- (0.35.931) What changed the first step at a login, in four kinds (the diagnostics say which):
--   yours  your own choice: a step you picked, your custom route or the order changed since logout, or
--          the step isn't on your custom route. Not a broken promise.
--   hold   the step was held (your hearthstone, a flight, a crossing) and the hold had run out.
--   rule   a rule of the route: an urgent step, a clearly shorter order, the zone, a step it waits for.
--   done   the step isn't on the route any more, and not because of you: done, or no longer a step.
-- Only hold and rule are broken promises.
LP.CAUSES = {
    yours = "your own choice, not a broken promise",
    hold = "its hold had run out",
    rule = "a rule of the route",
    done = "done, or no longer a step",
    here = "it's done where you stand: no place to stay at",   -- (26.53.157)
}

-- What you chose for the route now: { order, custom, pick } (custom: your custom route's lines, "" when off).
function LP.Choice()
    local X, F, N = ns.xpValue, ns.focus, ns.nav
    local order = X and X.Mode and X:Mode() or "?"
    local custom = ""
    if F and F.Active and F.Active() and ns.db and ns.db.nav then
        local ls = {}
        for _, l in ipairs(ns.focus.Lines()) do
            ls[#ls + 1] = tostring(l.dungeon or l.quest or l.key) .. (l.stop and ("<" .. tostring(l.stop)) or l.alone and " alone" or "")
        end
        table.sort(ls)
        custom = table.concat(ls, ",")
    end
    -- (26.52.3) Professions mode and what's ticked in it: turning it on, off or over to another is yours.
    local PF, profs = ns.profFocus, nil
    if PF and PF.On() then
        local ps = {}
        for _, p in ipairs(PF.Plan()) do ps[#ps + 1] = p.name end
        profs = table.concat(ps, ",") .. (PF.Buying() and "+buy" or "")
    end
    return { order = tostring(order), custom = custom, pick = N and ns.picks.Choice() or nil, profs = profs,
        mode = ns.routeMode.Ask("choice") }   -- (26.52.51: Auto: turned on or off, or a zone skipped, by you)
end
-- Pure: the choice as one string (RouteWatch compares it over a trip).
function LP.ChoiceKey(c)
    if type(c) ~= "table" then return nil end
    return string.format("%s|%s|%s", tostring(c.order), tostring(c.custom), tostring(c.pick)) .. (c.profs and ("|professions:" .. c.profs) or "") .. (c.mode and ("|" .. c.mode) or "")
end
-- Pure: what you changed between two choices, in words, or nil (nothing, or not known: a record from before 0.35.927).
function LP.ChoiceWords(was, now)
    if type(was) ~= "table" or type(now) ~= "table" then return nil end
    if was.profs ~= now.profs then
        return now.profs and (was.profs and "you changed what professions mode raises" or "you turned professions mode on") or "you stopped professions mode"
    end
    if was.mode ~= now.mode then
        return now.mode and (was.mode and "you changed what " .. ns.focusMode.NAME .. " does" or "you turned " .. ns.focusMode.NAME .. " on") or ns.focusMode.NAME .. " ended, or you turned it off"
    end
    if was.custom ~= now.custom then
        if (now.custom or "") == "" then return "you cleared your custom route" end
        if (was.custom or "") == "" then return "you made a custom route" end
        return "you changed your custom route"
    end
    if was.pick ~= now.pick then return now.pick and "you picked a step to go first" or "you took your pick off the top" end
    -- (26.53.228: in a mode the order is the mode's own, said above; and "xp" is from before Most XP became part of Auto: not your doing.)
    if was.order ~= now.order and not now.mode and was.order ~= "xp" then return "you chose another order (" .. tostring(now.order) .. ")" end
    return nil
end

-- Pure: the step to keep first after a load, or nil and why not. rec: the logout's record; present: the
-- route's keys; since: seconds since the load. A travel step at logout (a flight, a zeppelin) is kept as
-- the step it led to: a new flight step is only made once that step leads again (FlightStep.lua).
function LP.KeepKey(rec, present, since)
    if type(rec) ~= "table" or not rec.key then return nil, "none" end
    present = present or {}
    if present[rec.key] then return rec.key end
    if rec.leads and present[rec.leads] then return rec.leads end
    if (since or 0) > LP.WAIT then return nil, "gone" end
    return nil, "waiting"
end

-- Pure: the margin it's kept by: the costly one for a trip you spent something on, or one costly to start.
function LP.Costly(rec)
    if type(rec) ~= "table" then return nil end
    return rec.costly or LP.COSTLY[rec.why or ""] or nil
end

-- Pure: why the step first at logout isn't first now. forced: { key, by } (what N:Options put first);
-- firstKey: the plan's first; kw: the planner's P.keepWhy; steady: P.steady; key: the step kept.
function LP.Because(key, firstKey, forced, kw, steady, words)
    if type(forced) == "table" and forced.key and forced.key == firstKey and forced.key ~= key then
        return "asked first: " .. tostring(forced.by)
    end
    if type(kw) == "table" and kw.key == key then
        if kw.code == "weighed" and type(steady) == "table" and steady.key == key and words then
            return tostring(words(steady))
        end
        if kw.text then return kw.text end
    end
    return "the planner put it first (it wasn't weighed against the step at logout: cause not known)"
end

-- Pure: the kind of cause when another step leads the plan (LP.CAUSES). forced: what N:Options put first.
function LP.Cause(forced, firstKey, holdLost)
    if type(forced) == "table" and forced.key == firstKey and forced.by == "you picked it" then return "yours" end
    if holdLost then return "hold" end
    return "rule"
end
-- Pure: one login as a line. e: { t, from, why, to, state, because, away }
function LP.Line(e, clock)
    clock = clock or function(t) return date and date("%m-%d %H:%M", t) or tostring(t) end
    local away = e.away and e.away > 0 and string.format(", away %s", LP.Span(e.away)) or ""
    local from = string.format("%s%s", tostring(e.from or "nothing"), e.why and (" (held: " .. tostring(e.why) .. ")") or "")
    if e.state == "kept" then
        return string.format("%s  at logout %s%s: kept first%s", clock(e.t or 0), from, away, e.because and (" (" .. e.because .. ")") or "")
    elseif e.state == "changed" then
        return string.format("%s  at logout %s%s: now %s [%s], because %s", clock(e.t or 0), from, away, tostring(e.to or "?"),
            tostring(LP.CAUSES[e.cause or ""] or e.cause or "cause not sorted"), tostring(e.because))
    elseif e.state == "gone" then
        return string.format("%s  at logout %s%s: not on the route after the login [%s]%s", clock(e.t or 0), from, away,
            tostring(LP.CAUSES[e.cause or ""] or LP.CAUSES.done), e.because and (", because " .. e.because) or "")
    elseif e.state == "free" then
        return string.format("%s  at logout %s%s: not held any more [%s]", clock(e.t or 0), from, away, tostring(LP.CAUSES[e.cause or ""] or e.cause))
    end
    return string.format("%s  at logout %s%s: %s", clock(e.t or 0), from, away, tostring(e.state))
end
-- Pure: "18h 39m", "4m 10s".
function LP.Span(s)
    s = math.floor((s or 0) + 0.5)
    if s >= 3600 then return string.format("%dh %dm", math.floor(s / 3600), math.floor((s % 3600) / 60)) end
    if s >= 60 then return string.format("%dm %ds", math.floor(s / 60), s % 60) end
    return string.format("%ds", s)
end

-------------------------------------------------------------------------------
-- Logout and load
-------------------------------------------------------------------------------
-- The step first now, as LP.Record wants it (nil: no plan).
function LP.FirstNow()
    local N = ns.nav
    local s = N and N.plan and N.plan[1]
    if not (s and s.goal and s.goal.key) then return nil end
    local pt = s.point or {}
    local why = N.HeldWhy and N.HeldWhy(s.goal.key) or nil
    local costly
    if ns.routeSettle and ns.routeSettle.CostlyNow and N.PlayerPos then
        local okC, c = pcall(ns.routeSettle.CostlyNow, s, N:PlayerPos())
        costly = okC and c or nil
    end
    return { key = s.goal.key, text = s.goal.text, cont = pt.cont, wx = pt.wx, wy = pt.wy,
             leads = ns.planner and ns.planner.LeadsTo and ns.planner.LeadsTo(s.goal) or nil }, why, costly
end

-- At logout (and a /reload): the time, and the step first now with why it's held. With no plan this
-- session (a logout seconds after a login), the record from before stays.
function LP.SaveLogout(nav, now)
    if type(nav) ~= "table" then return nil end
    nav.outAt = now
    local first, why, costly = LP.FirstNow()
    if first then nav.atLogout = LP.Record(first, why, costly, now, LP.Choice()) end
    -- (26.52.17) And whether you were on your way there: a reload half way isn't a trip not begun (Beside.lua).
    if first and nav.atLogout and ns.beside then
        local okG, going = pcall(ns.beside.GoingNow, first.key)
        nav.atLogout.going = okG and going or nil
        nav.atLogout.owed = ns.beside.OwedNow()   -- (26.52.20: a trip put off for a step on its way)
    end
    return nav.atLogout
end
ns:On("PLAYER_LOGOUT", function()
    if ns.db and ns.db.nav then LP.SaveLogout(ns.db.nav, time()) end
end)

-- Pure: was the step at logout held by a trip (hearthstone, flight, crossing) that no longer holds it
-- (run out, or ended)? rec: the logout's record; trip: nav.trip after LP.Shift.
function LP.HoldLost(rec, trip, now)
    if type(rec) ~= "table" or not LP.COSTLY[rec.why or ""] or rec.why == "flight step" then return false end
    if type(trip) == "table" and (trip.key == rec.key or trip.key == rec.leads) and (trip.till or 0) > (now or 0) then return false end
    return true
end
-- (26.53.32) The time you were in a dungeon or a raid doesn't count either (InsidePause.lua): the route waited in there, so
-- the step you were heading for before it, and what it was held for, are taken up where they were. A reload inside:
-- its wait for the step first at logout begins when you come out, with the first plan there is.
-- nav: the saved holds; now: time(); secs: how long you were in; at: GetTime() (nil: that clock is left). -> holds moved
function LP.CameOut(nav, secs, at)
    if type(nav) ~= "table" or (secs or 0) <= 0 then return 0 end
    local RW, B, N = ns.routeWatch, ns.beside, ns.nav
    local n = LP.Shift({ trip = nav.trip, arrived = nav.arrivedHold, round = nav.roundTrip }, secs)
    if N.trip and N.trip ~= nav.trip then LP.Shift({ N.trip }, secs) end
    LP.Shift({ LP.login, B.owed }, secs, { "at" })
    LP.Shift({ RW.trip0 }, secs, { "t" })
    LP.Shift({ RW }, secs, { "loadedAt", "since" })
    LP.Shift({ B }, secs, { "loadedAt" })
    if at then LP.Shift({ N }, secs, { "loadedAt" }) end
    ns.routeSettle.pending = nil   -- (a step about to take over counts from the start again)
    if n > 0 then ns:Log("nav", string.format("out of a dungeon after %s; %d hold(s) moved on by that", LP.Span(secs), n)) end
    return n
end
ns:Register("insidePause", "promise", { went = function(_, secs) LP.CameOut(ns.db and ns.db.nav, secs, GetTime()) end })

-- At load: holds move on by the time away, and the logout's first step becomes this login's promise.
function LP.Load(nav, now)
    if type(nav) ~= "table" then return nil end
    local gap = type(nav.outAt) == "number" and now - nav.outAt or nil
    local moved = LP.Shift({ trip = nav.trip, arrived = nav.arrivedHold, round = nav.roundTrip }, gap)   -- (26.53.9: RoundTrip.lua)
    LP.login = nil
    if type(nav.atLogout) == "table" and nav.atLogout.key then
        local rec = {}
        for k, v in pairs(nav.atLogout) do rec[k] = v end
        LP.login = { rec = rec, at = now, away = gap, state = "waiting", holdLost = LP.HoldLost(rec, nav.trip, now) }
    end
    if moved > 0 then
        ns:Log("nav", string.format("login: away %s; %d hold(s) moved on by that (holds count only time in game)", LP.Span(gap), moved))
    end
    return LP.login
end
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    LP.Load(saved.nav, time())
end)
ns:PerCharacter("nav.outAt")      -- (0.35.927: when you logged out or reloaded)
ns:PerCharacter("nav.atLogout")   -- (0.35.927: the step first then, and why)
ns:PerCharacter("nav.logins")     -- (0.35.927: what each login did with it)

-------------------------------------------------------------------------------
-- The first plans after a load
-------------------------------------------------------------------------------
-- From Nav.lua choose(), before each plan: the step to keep first (OPT.keep) and its margin, or nil.
-- (Not while the self-tests run: their stand-in steps and plans aren't yours, RW.Mine.)
local function mine() return not (ns.routeWatch and ns.routeWatch.Mine) or ns.routeWatch.Mine() end
-- (0.35.938) From N:Options, before it puts a step first by its own rules: is the step first at logout
-- still owed its place? -> its key when it's on the route (present: the route's keys), or nil and true
-- while it hasn't come onto the route yet (the game hands over its quests a few at a time after a load).
-- "At the reload the step first was Fly from Undercity to The Sepulcher; after it, Zeppelin to Grom'gol":
-- the first plan had 4 steps, its first was held as "only just became first" (settling), and when the
-- logout's step came in a second later the keep-first rule was never asked. Whatever a rule of the route
-- asks first in that time gives way; an urgent step, your pick, a trip you spent something on, the step
-- you stand at (frozen, arrived) still come first, as N:Options orders them.
function LP.Pending(present, now)
    local L = LP.login
    if not (L and (L.state == "waiting" or L.state == "settling")) or not mine() then return nil, false end
    local since = (now or time()) - (L.at or 0)
    local key, whyNot = LP.KeepKey(L.rec, present, since)
    if key and not L.cameAfter then L.cameAfter = since end   -- (for the diagnostics: how late it came in)
    return key, (not key and whyNot == "waiting") or false
end

function LP.KeepNow(goals, now)
    local L = LP.login
    if not (L and (L.state == "waiting" or L.state == "settling")) or not mine() then return nil end
    local present = {}
    for _, g in ipairs(goals or {}) do if g.key then present[g.key] = g end end
    -- You changed the route since logout (the order, your custom route, a pick): your choice rules, the promise is let go.
    local yours = LP.ChoiceWords(L.rec.choice, LP.Choice())
    if yours then
        L.keepKey = nil
        LP.Finish(L, "changed", nil, yours, now, "yours")
        return nil
    end
    local key, whyNot = LP.KeepKey(L.rec, present, (now or time()) - (L.at or 0))
    L.keepKey = key
    if not key and whyNot == "gone" then
        local F = ns.focus
        if F and F.Active and F.Active() then LP.Finish(L, "gone", nil, "it isn't on your custom route", now, "yours")
        else LP.Finish(L, "gone", nil, nil, now, "done") end
    end
    if not key then return nil end
    -- (26.53.157) A step you do where you stand, "arrived" at by a version before this one: no promise. Any other such step is kept
    -- as a plain one: nothing has been spent on it yet.
    if ns.routeWatch.InPlace(present[key]) then
        if key == L.rec.key and L.rec.why == "arrived" then
            L.keepKey = nil
            LP.Finish(L, "free", nil, nil, now, "here")
            return nil
        end
        return key, LP.COSTLY[L.rec.why or ""]
    end
    return key, LP.Costly(L.rec)
end

-- Keeps one login in the record (per character), newest last.
-- cause: LP.CAUSES' key (nil when kept).
function LP.Finish(L, state, to, because, now, cause)
    L.state, L.to, L.because, L.cause = state, to, because, cause
    local e = { t = now or time(), from = L.rec.text or L.rec.key, why = L.rec.why, to = to, state = state, because = because,
                cause = cause, away = L.away }
    L.entry = e
    if ns.db and ns.db.nav then
        ns.db.nav.logins = ns.db.nav.logins or {}
        local list = ns.db.nav.logins
        list[#list + 1] = e
        while #list > LP.KEEP do table.remove(list, 1) end
    end
    ns:Log("nav", "login: " .. LP.Line(e, function() return "" end):gsub("^%s+", ""))
    return e
end

-- From Nav.lua choose(), after each plan: did the step first at logout stay first? result: the plan;
-- p: you. A step that lost its place is a broken promise (RouteWatch, theme "login").
function LP.Weighed(result, p, now)
    local L = LP.login
    if not (L and (L.state == "waiting" or L.state == "settling") and L.keepKey) or type(result) ~= "table" or not mine() then return nil end
    local s = result[1]
    if not (s and s.goal and s.goal.key) then return nil end
    local key = L.keepKey
    local PL = ns.planner
    local kw = PL and PL.keepWhy
    if kw and kw.key ~= key then kw = nil end
    local steady = kw and kw.code == "weighed" and PL.steady or nil
    if steady and steady.key ~= key then steady = nil end
    local lead = PL and PL.LeadsTo and PL.LeadsTo(s.goal)
    -- (26.52.17) Steps beside you go before it, and it comes after them (Beside.lua): it kept its place.
    if ns.beside and ns.routeWatch and ns.routeWatch.PutOff(PL and PL.beside, key, s.goal.key) then
        LP.Finish(L, "kept", s.goal.text, "after the steps beside you", now)
        return "kept"
    end
    -- (26.52.95) A step done on the way now (Spread.lua): it goes on as you walk to the others.
    if kw and kw.code == "along" then
        LP.Finish(L, "kept", s.goal.text, "it's done on the way there", now)
        return "kept"
    end
    if s.goal.key == key or lead == key then
        -- Kept, or kept while a challenger settles (it may still win: watched until it's decided).
        if steady and steady.kept and steady.settling then L.state = "settling" return "settling" end
        local held = ns.nav and ns.nav.HeldWhy and ns.nav.HeldWhy(s.goal.key) or nil
        if held == L.rec.why then held = nil end   -- (the same hold as at logout: said once)
        LP.Finish(L, "kept", s.goal.text, held and ("held: " .. held) or (steady and PL.SteadyWords and PL.SteadyWords(steady)) or nil, now)
        return "kept"
    end
    local RW = ns.routeWatch
    local because = LP.Because(key, s.goal.key, RW and RW.forced, kw, steady, PL and PL.SteadyWords)
    local cause = LP.Cause(RW and RW.forced, s.goal.key, L.holdLost)
    if cause == "yours" then because = "you picked " .. tostring(s.goal.text or s.goal.key)
    elseif cause == "hold" then because = string.format("it was held for %s and that hold had run out; then %s", tostring(L.rec.why), because) end
    LP.Finish(L, "changed", s.goal.text or s.goal.key, because, now, cause)
    -- The broken promise, as RouteWatch keeps them: where the old step is on the route now. (Your own pick isn't one.)
    if cause ~= "yours" and RW and RW.CheckPromise and type(p) == "table" and p.wx then
        local old = { key = key, text = L.rec.text, login = true, loginWhy = L.rec.why, away = nil, yards = -1 }
        for _, r in ipairs(result) do
            if r.goal and r.goal.key == key and r.point then
                old.onRoute, old.away = true, r.goal.awayZone
                old.text = r.goal.text or old.text   -- (a flight step at logout: the step it led to)
                if r.point.cont == p.cont then old.yards = dist(p.wx, p.wy, r.point.wx, r.point.wy) end
                if s.point and r.point.cont == s.point.cont then old.newToOld = dist(s.point.wx, s.point.wy, r.point.wx, r.point.wy) end
                break
            end
        end
        local new = { key = s.goal.key, text = s.goal.text,
                      yards = (s.point and s.point.cont == p.cont) and dist(p.wx, p.wy, s.point.wx, s.point.wy) or nil,
                      spots = type(s.goal.points) == "table" and #s.goal.points or nil }
        local e = { t = now or time(), why = ns.nav and ns.nav.HeldWhy and ns.nav.HeldWhy(s.goal.key) or nil,
                    forcedBy = RW.forced and RW.forced.by or nil, zone = GetZoneText and GetZoneText() or nil }
        pcall(RW.CheckPromise, old, new, e)
    end
    return "changed"
end

-- The diagnostics' lines (Diag.lua, "--- logout and login").
function LP.Lines()
    local out = { string.format("Flow: the route over a logout or reload: holds count only time in game; the step first at logout is kept first for %d s after a load unless another saves enough", LP.WAIT) }
    local L = LP.login
    if L then
        local r = L.rec
        out[#out + 1] = string.format("  at the last logout (%s): %s%s%s", date and r.t and date("%m-%d %H:%M:%S", r.t) or "?",
            tostring(r.text or r.key), r.why and (" (held: " .. tostring(r.why) .. ")") or "", r.costly and (", " .. tostring(r.costly)) or "")
        out[#out + 1] = string.format("  away %s; at this load: %s", L.away and LP.Span(L.away) or "not known",
            L.entry and LP.Line(L.entry, function() return "" end):gsub("^%s+", "") or tostring(L.state))
        -- (0.35.938) How late the logout's step came onto the route (until then no rule's first step is held).
        out[#out + 1] = string.format("  the logout's step came onto the route: %s", L.cameAfter and string.format("%d s after the load", L.cameAfter)
            or "not yet (or never: then the first plans' first step stood)")
        -- (0.35.931) What you chose for the route then and now: a change here is yours, not a broken promise.
        local function words(c)
            if type(c) ~= "table" then return "not saved (before 0.35.931)" end
            return string.format("order %s, custom route %s%s%s", tostring(c.order), (c.custom or "") == "" and "off" or c.custom,
                c.pick and (", your pick " .. tostring(c.pick)) or "", c.profs and (", professions mode " .. c.profs) or "")
        end
        out[#out + 1] = string.format("  your route at logout: %s; now: %s", words(r.choice), words(LP.Choice()))
    else
        out[#out + 1] = "  at the last logout: nothing saved (no route then, or Flow before 0.35.927)"
    end
    local first, why = LP.FirstNow()
    out[#out + 1] = string.format("  first now (kept at this logout): %s%s", first and tostring(first.text or first.key) or "nothing",
        why and (" (held: " .. tostring(why) .. ")") or "")
    local N = ns.nav
    if N and N.trip then
        out[#out + 1] = string.format("  the trip held: %s (%s), %s of game time left", tostring(N.trip.key), tostring(N.trip.why),
            LP.Span(math.max(0, (N.trip.till or 0) - time())))
    end
    local list = ns.db and ns.db.nav and ns.db.nav.logins or {}
    if #list > 0 then
        out[#out + 1] = string.format("  the last %d load(s):", #list)
        for _, e in ipairs(list) do out[#out + 1] = "    " .. LP.Line(e) end
    end
    return out
end
