-------------------------------------------------------------------------------
-- Flow - Nav/TravelPromise.lua
-- A flight or zeppelin you've gone for stays on the route (26.53.72).
--
-- 30 Dec, 00:43: "Fly from Orgrimmar to Thunder Bluff" went first with the flight master 75 yd away. You walked past the auction house,
-- 136 yd from the flight master, and a minute later the step was gone and the arrow turned to the bank. Four minutes
-- after that you took that very flight. The record called it "the cut to the nearest", three times in a month: no cut
-- was in it. A travel step isn't kept anywhere: it's made again each time the steps are gathered, from the quickest
-- way at that moment, and what held it was a hundred yards round the flight master and thirty seconds. A quickest way that
-- begins with a cast (Teleport: Moonglade) or a flight a few seconds better was enough to lose it.
--
-- Now such a step is a promise like any other once you've gone for it (RouteWatch.lua RW.Went: 300 yd nearer, a
-- minute and a half on the way, or within 150 yd of it; 26.53.184: or you're carried to where it begins). Its source goes on making it until
--   * you've taken it, or the step it leads to is done or off the route;
--   * you gave it up: another pick, order or custom route, the step skipped, or you went RW.FAR yards further off;
--   * it can't be done any more (the flight path or the crossing isn't there, or you're on another continent);
--   * another way there without a cast is clearly quicker, by the planner's margin for a trip (P.COSTLY_FRAC, P.COSTLY_YARDS).
-- Which of them it was is kept (TP.gone) and said in the record of a broken promise (Planner.lua P.KeepWhy).
-------------------------------------------------------------------------------

local _, ns = ...
local TP = {}
ns.travelPromise = TP

TP.went = nil   -- { key, forKey, choice, far, cont, wx, wy }: the travel step you've gone for
TP.gone = nil   -- { key, why, t }: the last one that ended, and why
ns:Register("testAside", "travel promise", { of = function() return TP end, none = { "went", "gone" } })

local dist = ns.api.Dist

local function choiceNow()
    local LP = ns.loginPromise
    return LP and LP.ChoiceKey(LP.Choice()) or nil
end

function TP.End(why)
    local w = TP.went
    if not w then return end
    TP.went, TP.gone = nil, { key = w.key, why = why, t = GetTime() }
    ns:Log("nav", string.format("travel: %s, which you'd gone for, isn't kept any more: %s", tostring(w.key), why))
end
-- Why a travel step isn't made any more, in words, or nil. key: the step's
function TP.GoneWhy(key)
    return TP.gone and TP.gone.key == key and TP.gone.why or nil
end

-- Have you gone for the travel step that leads the route? Looked at every few seconds and before each gathering.
function TP.Look()
    local N, RW = ns.nav, ns.routeWatch
    local s = N.plan and N.plan[1]
    local g, pt, start = s and s.goal, s and s.point, RW.trip0
    if not (g and pt and pt.wx and ns.flightStep.IsTravel(g)) or TP.went and TP.went.key == g.key then return end
    local leads = ns.planner.LeadsTo(g)
    local me = N:PlayerPos()
    if not (leads and me and me.wx and me.cont == pt.cont and start and start.key == g.key and start.yards) then return end
    local yards = dist(me.wx, me.wy, pt.wx, pt.wy)
    if not RW.Went({ progress = start.yards - yards, elapsed = time() - (start.t or 0), atTravel = yards <= RW.AT_TRAVEL }) then return end
    TP.went = { key = g.key, forKey = leads, choice = start.choice, cont = pt.cont, wx = pt.wx, wy = pt.wy,
                far = math.max(start.yards, yards) + RW.FAR }
end

-- (26.53.184) You're being carried to where it begins (FlightStep.lua FS.Begun): you've gone for it, however far off it still is.
-- goal: the travel step; me: you
function TP.Take(goal, me)
    local pt, leads = goal.points and goal.points[1], ns.planner.LeadsTo(goal)
    if not (pt and pt.wx and leads and me and me.wx and me.cont == pt.cont) then return end
    TP.went = { key = goal.key, forKey = leads, choice = choiceNow(), cont = pt.cont, wx = pt.wx, wy = pt.wy,
                far = dist(me.wx, me.wy, pt.wx, pt.wy) + ns.routeWatch.FAR }
end

-- Pure: why you've given it up, or it can't be any more; nil: it stands.
-- w: TP.went; o: { choice, hidden, me = { cont, wx, wy }, onRoute = the step it leads to is still planned }
function TP.Over(w, o)
    if o.choice ~= w.choice then return "you chose something else for the route" end
    if o.hidden then return "you skipped it" end
    if not o.onRoute then return "the step it led to is done or off the route" end
    if not (o.me and o.me.wx) or o.me.cont ~= w.cont then return "you're on another continent" end
    if dist(o.me.wx, o.me.wy, w.wx, w.wy) > w.far then return "you went well away from it" end
    return nil
end

-- For the source that makes them ("fly:" or "ride:"): the step you've gone for, and the plan's entry of the step it leads
-- to; nil: none of its kind.
function TP.Kept(prefix, me)
    TP.Look()
    local w, N = TP.went, ns.nav
    if not w or w.key:sub(1, #prefix) ~= prefix then return nil end
    local target
    for _, e in ipairs(N.plan or {}) do
        if e.goal and e.goal.key == w.forKey and not e.tail then target = e break end
    end
    local hidden = ns.db.nav.hidden and ns.db.nav.hidden[w.key]
    local why = TP.Over(w, { choice = choiceNow(), hidden = hidden, me = me, onRoute = target ~= nil and target.point ~= nil })
    if why then TP.End(why) return nil end
    return w, target
end

-- Pure: is it still worth it? Seconds from here: mine: by the step you've gone for; other: by the quickest way that
-- doesn't begin with a cast. Only a clearly quicker one takes its place, as with any trip.
function TP.Worth(mine, other, speed)
    local P = ns.planner
    if not (mine and other) then return true end
    return P.KeepFirst(other * speed, mine * speed, P.COSTLY_FRAC, P.COSTLY_YARDS)
end
-- Pure: seconds from `me` to `board`, through the air or over the sea, and on from `land` to `to`
function TP.Seconds(me, board, middle, land, to, speed)
    if not (board and board.wx and middle) then return nil end
    local on = land and land.wx and to and to.wx and land.cont == to.cont and dist(land.wx, land.wy, to.wx, to.wy) or 0
    return dist(me.wx, me.wy, board.wx, board.wy) / speed + middle + on / speed
end
-- The seconds of a way of the travel planner, or of the walk (walkSec) when it has none you'd set out on: a cast is
-- offered, never led to (FlightStep.lua FS.Pick).
function TP.OtherSec(way, walkSec)
    local T = ns.transit
    if way and way.sec and not T.CastFirst(way) then return math.min(way.sec, walkSec or math.huge) end
    return walkSec
end
