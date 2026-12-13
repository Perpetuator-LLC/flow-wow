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

local function dist(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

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
function LP.Record(first, why, costly, now)
    if type(first) ~= "table" or not first.key then return nil end
    return { key = first.key, text = first.text, why = why, costly = costly, leads = first.leads,
             cont = first.cont, wx = first.wx, wy = first.wy, t = now }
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

-- Pure: one login as a line. e: { t, from, why, to, state, because, away }
function LP.Line(e, clock)
    clock = clock or function(t) return date and date("%m-%d %H:%M", t) or tostring(t) end
    local away = e.away and e.away > 0 and string.format(", away %s", LP.Span(e.away)) or ""
    local from = string.format("%s%s", tostring(e.from or "nothing"), e.why and (" (held: " .. tostring(e.why) .. ")") or "")
    if e.state == "kept" then
        return string.format("%s  at logout %s%s: kept first%s", clock(e.t or 0), from, away, e.because and (" (" .. e.because .. ")") or "")
    elseif e.state == "changed" then
        return string.format("%s  at logout %s%s: now %s, because %s", clock(e.t or 0), from, away, tostring(e.to), tostring(e.because))
    elseif e.state == "gone" then
        return string.format("%s  at logout %s%s: not on the route after the login (done, or no longer a step)", clock(e.t or 0), from, away)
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
    if first then nav.atLogout = LP.Record(first, why, costly, now) end
    return nav.atLogout
end
ns:On("PLAYER_LOGOUT", function()
    if ns.db and ns.db.nav then LP.SaveLogout(ns.db.nav, time()) end
end)

-- At load: holds move on by the time away, and the logout's first step becomes this login's promise.
function LP.Load(nav, now)
    if type(nav) ~= "table" then return nil end
    local gap = type(nav.outAt) == "number" and now - nav.outAt or nil
    local moved = LP.Shift({ trip = nav.trip, arrived = nav.arrivedHold }, gap)
    LP.login = nil
    if type(nav.atLogout) == "table" and nav.atLogout.key then
        local rec = {}
        for k, v in pairs(nav.atLogout) do rec[k] = v end
        LP.login = { rec = rec, at = now, away = gap, state = "waiting" }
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
function LP.KeepNow(goals, now)
    local L = LP.login
    if not (L and (L.state == "waiting" or L.state == "settling")) or not mine() then return nil end
    local present = {}
    for _, g in ipairs(goals or {}) do if g.key then present[g.key] = true end end
    local key, whyNot = LP.KeepKey(L.rec, present, (now or time()) - (L.at or 0))
    L.keepKey = key
    if not key and whyNot == "gone" then LP.Finish(L, "gone", nil, nil, now) end
    if not key then return nil end
    return key, LP.Costly(L.rec)
end

-- Keeps one login in the record (per character), newest last.
function LP.Finish(L, state, to, because, now)
    L.state, L.to, L.because = state, to, because
    local e = { t = now or time(), from = L.rec.text or L.rec.key, why = L.rec.why, to = to, state = state, because = because, away = L.away }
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
    LP.Finish(L, "changed", s.goal.text or s.goal.key, because, now)
    -- The broken promise, as RouteWatch keeps them: where the old step is on the route now.
    if RW and RW.CheckPromise and type(p) == "table" and p.wx then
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
