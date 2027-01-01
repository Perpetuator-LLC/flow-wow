-------------------------------------------------------------------------------
-- Flow - Nav/ModeBack.lua
-- A mode or an order switched on and off again gives back the route you had (26.53.157).
--
-- "Flow told me to come to Stranglethorn Vale and hearth over to Grom'gol. And I did that, and now it's telling me to cast
-- Teleport: Moonglade." (31 Dec, 18:27)
--
-- Professions mode was on for three seconds. It took the quests off the route, so the way back over the sea led for a moment,
-- and "arrived" made that stick once the mode was off: a cast is where you stand, wherever you stand (RouteWatch.lua RW.InPlace).
--
-- Now, when what you chose for the route changes (the order, a custom route, professions mode, Focus, only this quest),
-- the step that leads is noted with the choice it led under. When that choice is back:
--   * what led meanwhile is held by nothing: not arrived, not settling, no promise;
--   * the step that led before leads again, if it's still on the route and you're still about where you were (RW.FAR);
--     if you've gone elsewhere meanwhile it's the one to keep, by the usual rule: a clearly shorter order takes over.
-- It holds over a /reload in between. A step you put first yourself has its own way back (Picks.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local MB = {}
ns.modeBack = MB

MB.MOST = 4           -- choices remembered, one inside the other
MB.WAIT = 20          -- seconds: the steps are gathered again after a mode, and the one that led may come in late
MB.RIGHT_AFTER = 60   -- a hold or a change of first step this soon after one is said to be

-- MB.key, MB.choice: what you've chosen, as of the last plan; MB.said: { words, t } the last change of it;
-- MB.back: { key, rec, t, near } the step to lead again; MB.trip: its trip, for RouteWatch's record
local dist = ns.api.Dist
local function mine() return ns.routeWatch.Mine() end

-- What you chose for the route, without the steps you put first (they make the order "custom" while they're there).
function MB.Choice()
    local c = ns.loginPromise.Choice()
    c.pick = nil
    if c.order == "custom" then c.order = tostring(ns.xpValue:Base()) end
    return c
end
function MB.Key() return ns.loginPromise.ChoiceKey(MB.Choice()) end

-- Pure but for the list: the choice is now `now`. list: { { choice, ... } } the ones left behind, the last one last;
-- rec: the record of the one left now (nil: none). -> the record of the choice you're back at, or nil
function MB.Turn(list, now, rec)
    for i = #list, 1, -1 do
        if list[i].choice == now then
            local back = list[i]
            for k = #list, i, -1 do list[k] = nil end
            return back
        end
    end
    if rec then
        list[#list + 1] = rec
        while #list > MB.MOST do table.remove(list, 1) end
    end
    return nil
end
-- Pure: are you still about where you were then?
function MB.Near(rec, p, yards)
    return type(p) == "table" and p.wx ~= nil and rec.wx ~= nil and p.cont == rec.cont and dist(p.wx, p.wy, rec.wx, rec.wy) <= yards
end

-- The step that leads under the choice `key` now. One that was still to lead again is that step.
local function record(key, p, now)
    if MB.back then return MB.back.rec end
    local N, RW = ns.nav, ns.routeWatch
    local s = N.plan and N.plan[1]
    if not (s and s.goal and s.goal.key) then return nil end
    local trip, t = nil, RW.trip0
    if type(t) == "table" and t.key == s.goal.key then trip = { key = t.key, yards = t.yards, t = t.t, choice = t.choice } end
    return { choice = key, key = s.goal.key, text = s.goal.text, t = now, held = RW.held == s.goal.key or nil, trip = trip,
             cont = p and p.cont, wx = p and p.wx, wy = p and p.wy }
end

-- What came first meanwhile is held by nothing. key: the step that led before
local function letGo(key)
    local RW, B, saved, keys = ns.routeWatch, ns.beside, ns.db.nav.arrivedHold, {}
    for _, k in ipairs({ RW.held or false, RW.sinceKey or false, type(saved) == "table" and saved.key or false }) do
        if k and k ~= key then keys[k] = true end
    end
    if not next(keys) then return end
    RW.Forget(keys)
    if B.owed and keys[B.owed.key] then B.owed = nil end
end

-- From N:Options, before the route's own plan. present: the route's keys (not for a preview); p: you. -> the step to put first, or nil
function MB.Look(present, p)
    if not (present and mine()) then return nil end   -- (nil: a preview)
    local N, LP, nav, now = ns.nav, ns.loginPromise, ns.db.nav, time()
    local choice = MB.Choice()
    local key = LP.ChoiceKey(choice)
    nav.modeBefore = nav.modeBefore or {}
    if MB.key == nil then
        MB.Turn(nav.modeBefore, key)   -- (just loaded: the step first at logout is LoginPromise.lua's)
    elseif MB.key ~= key then
        local words = LP.ChoiceWords(MB.choice, choice) or "what you chose for the route changed"
        local back = MB.Turn(nav.modeBefore, key, record(MB.key, p, now))
        MB.said = { words = words, t = now }
        MB.back = back and { key = back.key, rec = back, t = now, near = MB.Near(back, p, ns.routeWatch.FAR) } or nil
        if back then
            ns.routeSettle.pending, ns.routeSettle.frozen = nil, nil
            ns:Log("nav", string.format("mode: %s: %s led before it and %s", words, tostring(back.text or back.key),
                MB.back.near and "leads again" or "is the one to keep (you've gone elsewhere since)"))
        end
    end
    MB.key, MB.choice, MB.trip = key, choice, nil
    local b = MB.back
    if b and now - b.t > MB.WAIT then MB.back, b = nil, nil end
    if not b then return nil end
    letGo(b.key)
    N.keepBack = { key = b.key }   -- (also: nothing else is held first in this plan)
    return b.near and present[b.key] and b.key or nil
end

-- From RW.NotePlan, with each plan of the route: the step is back on it, so it's the route's again.
function MB.Noted(result)
    local b = MB.back
    if not b then return end
    for i, s in ipairs(result or {}) do
        if s.goal and s.goal.key == b.key then
            local RW, trip = ns.routeWatch, b.rec.trip
            if i == 1 and b.rec.held then RW.held, RW.heldText = b.key, b.rec.text end
            if trip then
                -- (The time in the mode isn't time on the way.)
                MB.trip = { key = trip.key, yards = trip.yards, t = (trip.t or b.rec.t) + math.max(0, b.t - b.rec.t), choice = trip.choice }
            end
            MB.back = nil
            return
        end
    end
end
-- From RW.Changed: the trip to this step goes on from where it began, or nil.
function MB.Trip(key)
    local t = MB.trip
    MB.trip = nil
    return t and t.key == key and t or nil
end
-- What you changed, when that was just before `now`; else nil
function MB.Since(now)
    local s = MB.said
    return s and now >= s.t and now - s.t <= MB.RIGHT_AFTER and s.words or nil
end

ns:PerCharacter("nav.modeBefore")
ns:Register("testAside", "mode back", { of = function() return MB end, none = { "key", "choice", "said", "back", "trip" } })
ns:Register("testAside", "mode back, saved", { of = function() return ns.db and ns.db.nav end, none = { "modeBefore", "sentOver" } })
