-------------------------------------------------------------------------------
-- Flow - Nav/FlightStep.lua
-- A flight the route takes you on is a step: the walk to the flight master (0.35.807).
--
-- "Right now it's showing me 'fly Freewind Post, Thousand Needles to Thunder Bluff, Mulgore', but the
-- map doesn't have me going to Freewind Post. It should put a dot on Freewind Post's flight master and
-- have me go there." Since 0.35.422 a flight was only the arrow's way to your next step: the arrow led
-- to the flight master while the travel planner (Transit.lua) said flying was quicker, and the step
-- card said where to fly. The route itself had no step there: no dot on the map, nothing in the Flow
-- Tracker or the Flow Router. And when the quickest way began with your hearthstone (hearth to Freewind
-- Post, then fly), the arrow stayed on the far step and only the distance line named the flight.
--
-- Now, while the quickest way to the route's next step has a flight in it, the route gets "Fly from
-- Freewind Post to Thunder Bluff" at the flight master. It comes first (Nav.lua N:Options asks
-- FS.First), the step it's for waits for it (goal.before, N.ApplyBefore), and it leaves the route once
-- you've taken off: then that step is held first until it's done (N.Commit, as a flight the arrow led
-- you to). The zeppelin on one continent has had the same kind of step since 0.35.768 (Crossings.lua
-- C.RideStep).
--
-- Under "Flight paths" in the route menu and Flow Settings (Finding your way), with the flight paths to
-- learn (FlightPaths.lua): the group's tick off means nothing about flight paths on the route at all.
-- "Add flights to the route" off: no step; the arrow still leads to the flight master when flying is
-- quicker, and the step card says where to fly from, as before 0.35.807.
-------------------------------------------------------------------------------

local _, ns = ...
local FS = {}
ns.flightStep = FS

FS.HOLD = 30     -- seconds a flight stays the way after the planner last chose it (no coming and going as you walk)
FS.SAME = 250    -- yards: a flight master NPC this near a flight point is the one you talk to there
FS.STOP = 800        -- yards: a stop this near to buy something is in the town the flight leaves from (ShopAhead.lua)
FS.KEEP = 120    -- seconds: a flight taken this soon after its step was on the route is the one it was for

ns:Register("routeKindGroup", "flights", { default = true,
    label = "Flight paths", short = "flight paths",
    tip = "Steps at flight masters: learning the paths you pass, and walking to the flight the route takes you on. "
        .. "Untick for nothing about flight paths on the route at all; the two ticks under it choose which. "
        .. "Flight masters drawn on the world map: Map, \"Flight masters on the map\"." })

-- (0.35.812) Once: a self-test's Clear all on a custom route unticked Flight paths at every /reload from
-- 0.35.807 on (N:SetAllKinds no longer does). The tick goes back to its default, on. Pure: nav -> changed.
function FS.MendGroup(nav)
    if type(nav) ~= "table" or nav.kindGroupsMended then return false end
    nav.kindGroupsMended = 1
    if type(nav.kindGroups) == "table" and nav.kindGroups.flights == false then
        nav.kindGroups.flights = nil
        return true
    end
    return false
end
ns:OnLoad(function(saved) pcall(FS.MendGroup, saved and saved.nav) end)

ns:Register("routeKind", "flights", { order = 65.5, default = true, group = "flights",
    label = "Add flights to the route", short = "flights",
    tip = "When flying gets you to your next step quicker, the walk to the flight master is a step of its own: "
        .. "a dot on the flight master, the arrow and the world map take you there, and the Flow Tracker and Flow Router "
        .. "list it (\"Fly from Freewind Post to Thunder Bluff\"). It leaves the route once you've taken off. "
        .. "Off: the arrow still leads to the flight master and the step's card says where to fly from; getting there is up to you.",
    match = function(g) return g.provider == "flight" end })

local dist = ns.api.Dist

-- Pure: a flight point's name without its zone ("Freewind Post, Thousand Needles" -> "Freewind Post").
function FS.Short(name)
    name = tostring(name or "?")
    return name:match("^(.-),") or name
end

-- Pure: the flight in a way of the travel planner (T.Plan's answer), or nil: { from, to } when one of its
-- hops is a flight. A way that starts with a zeppelin is Crossings.lua's (C.RideStep).
function FS.Flight(way)
    if type(way) ~= "table" or way.kind == "ride" or not (way.from and way.to) or way.from == way.to then return nil end
    for _, w in ipairs(way.hops or {}) do
        if w.kind == "fly" then return { from = way.from, to = way.to } end
    end
    return nil
end

-- (26.52.12) Pure: the flight the step is made from. way: the quickest way (T.Way); foot: the quickest way
-- that starts where you stand (T.WayOnFoot, asked only when `way` starts with a cast), or nil.
-- -> the flight ({ from, to }) or nil, and the way it's from (for the card; a copy with `quicker`, the cast
-- way, when the flight is the one you walk to). The arrow walks to a flight step's flight master, so it's
-- the flight you can walk to: by Splintertree Post's flight master, "hearthstone to Freewind Post, then fly"
-- made the step Freewind Post's, 7,400 yd off on foot. The cast is offered on the card. Only when no way on
-- foot has a flight in it is the flight after the cast the step (0.35.807: then the hearthstone's icon
-- stands in the arrow's place, and the step is where it lands).
function FS.Pick(way, foot)
    local T = ns.transit
    if T and T.CastFirst and T.CastFirst(way) then
        local f = FS.Flight(foot)
        if f then
            local w = {}
            for k, v in pairs(foot) do w[k] = v end
            w.quicker = way
            return f, w
        end
    end
    return FS.Flight(way), way
end

-- Pure: the flight still held for this step a while after the planner last chose it (nil: none).
-- held: FS.current ({ forKey, from, to, at, sec }); key: the step it's for now; now: GetTime().
-- walkSec (26.52.50): the walk now, in seconds. Once walking is quicker than the flight was, it isn't held.
function FS.Held(held, key, now, secs, walkSec)
    if type(held) ~= "table" or held.forKey ~= key or not held.at then return nil end
    if now - held.at > (secs or FS.HOLD) then return nil end
    if type(walkSec) == "number" and type(held.sec) == "number" and walkSec <= held.sec then return nil end
    return { from = held.from, to = held.to }
end

-- Pure: the step the route's next leg is for: the first in the plan that isn't a flight or a zeppelin.
-- (0.35.852) While a flight or zeppelin step leads the plan, the step it was made for, wherever the plan
-- puts it: before, the flight's step was read again from whatever came second, so a quest near the flight
-- master took Thunder Bluff's place and the flight step left the route as you stood there.
-- (26.52.66) And while steps of the camp you leave from go before the trip (Beside.lua), the step the trip is for: the
-- flight stays on the route after them, where it left it as soon as a hand-in led the plan.
function FS.Target(plan)
    local first = plan and plan[1] and plan[1].goal
    local leads = first and (ns.planner and ns.planner.LeadsTo(first) or ns.beside and ns.beside.TripFor(first.key)) or nil
    if leads then
        for _, e in ipairs(plan) do
            if e.goal and e.goal.key == leads then return e end
        end
    end
    local stops = true
    for _, e in ipairs(plan or {}) do
        local k = e.goal and e.goal.key
        -- (26.53.189) A stop in this town to buy something comes before the flight; the flight is still for what comes after it.
        stops = stops and e.goal and (e.goal.shop or e.goal.errand) and (e.leg or 0) <= FS.STOP
        if type(k) == "string" and not k:find("^fly:") and not k:find("^ride:") and not (stops and e ~= plan[#plan]) then return e end
    end
    return nil
end

-- Pure: the flight master to talk to at a flight point. npcs: the flight masters Flow knows on this
-- continent (Services S:All: { name, map, x, y, cont, wx, wy }); node: the flight point ({ cont, wx, wy }).
-- -> the nearest within FS.SAME yards, or nil.
function FS.Master(npcs, node)
    if not (node and node.wx) then return nil end
    local best, bestD
    for _, n in ipairs(npcs or {}) do
        if n.wx and n.cont == node.cont then
            local d = dist(n.wx, n.wy, node.wx, node.wy)
            if d <= FS.SAME and (not bestD or d < bestD) then best, bestD = n, d end
        end
    end
    return best
end

-- Pure: the step. fly: { from, to }; node: the flight point ({ cont, wx, wy }); master: its NPC (or nil);
-- target: the step it's for (a goal); way: the planner's way (for the card), or nil; fmt: seconds -> text.
function FS.Goal(fly, node, master, target, way, fmt)
    fmt = fmt or function(s) return string.format("%d s", math.floor(s)) end
    local forText = target and tostring(target.text or target.title or target.key) or "your next step"
    local pt = { cont = node.cont, wx = node.wx, wy = node.wy }
    if master and master.wx then
        pt = { cont = master.cont, wx = master.wx, wy = master.wy, map = master.map, x = master.x, y = master.y }
    end
    pt.lands, pt.flown = fly.lands, fly.flown   -- (26.52.50: the plan goes on from where the flight lands, Planner.lua far)
    local details = {}
    if master and master.name then
        details[#details + 1] = string.format("Talk to %s, the flight master, and fly to %s.", tostring(master.name), tostring(fly.to))
    else
        details[#details + 1] = string.format("Talk to the flight master at %s and fly to %s.", tostring(fly.from), tostring(fly.to))
    end
    details[#details + 1] = "Then on to: " .. forText .. "."
    if way and way.sec then
        local walk = way.walkSec and way.walkSec < math.huge and (", not " .. fmt(way.walkSec) .. " on foot") or ""
        details[#details + 1] = string.format("Quicker by air: about %s%s.", fmt(way.sec), walk)
        if way.kind and way.kind ~= "fly" and ns.transit and ns.transit.Say then
            details[#details + 1] = "The quickest way of all: " .. ns.transit.Say(way) .. "."
        end
        -- (26.52.12) A quicker way that starts with a cast: offered, not walked toward.
        local q = way.quicker
        if q and q.sec and ns.transit and ns.transit.Say then
            details[#details + 1] = string.format("Quicker still, if you use it: %s (about %s). Your call: Flow never casts it for you.",
                ns.transit.Say(q), fmt(q.sec))
        end
    end
    -- (0.35.852) A step near you that the flight put off: named here, not switched to.
    local also = ns.routeSettle and ns.routeSettle.AlsoWords(fly.also)
    if also then details[#details + 1] = also end
    details[#details + 1] = "It leaves the route once you've taken off. Off: untick \"Add flights to the route\" (right-click the arrow: Route, Flight paths)."
    return {
        key = "fly:" .. tostring(fly.from) .. ">" .. tostring(fly.to), kind = "flight", weight = 1,
        npcs = master and master.name and { master.name } or nil,
        points = { pt },
        title = "Flight", text = string.format("Fly from %s to %s", FS.Short(fly.from), FS.Short(fly.to)),
        details = details,
        fly = { from = fly.from, to = fly.to },
        flightFor = target and target.key or nil,
        forStep = target and target.key or nil,
        before = target and target.key or nil,   -- (the step it's for waits for it, Nav.lua N.ApplyBefore)
    }
end

-- Pure: which step goes first because of a flight step. goals: the route's steps; first, by: what
-- N:Options already put first and why; prev: the plan's first step before this one.
-- -> the flight step's key, or nil (no change).
--   A step put first (you picked it, a hold, arrived, settling) that a flight step is for: the flight
--   step instead, since that step waits for it. Not after the flight was taken (by "flight"): you're
--   past it. Nothing first: the flight step while its step (or the flight step itself) was first before.
function FS.First(goals, first, by, prev)
    if by == "flight" then return nil end
    local w = ns.travelPromise.went   -- (26.53.72: the one you've gone for, also after something urgent in between)
    for _, g in ipairs(goals or {}) do
        if type(g) == "table" and g.flightFor then
            if first then
                if first == g.flightFor then return g.key end
            elseif prev and (prev == g.flightFor or prev == g.key) or w and w.key == g.key then
                return g.key
            end
        end
    end
    return nil
end

-- (0.35.880) Pure: the flight you stand at stays the way to its step. At the Orgrimmar flight master, 2 yd
-- from "Fly from Orgrimmar to Splintertree Post" (for Blackfathom Deeps), the quickest way became "hearth to
-- Freewind Post, then fly to Zoram'gar": the step changed to that flight (a new key), the one you stood at
-- left the route (two broken promises, theme "cut"), and the route turned away to a turn-in in the Barrens.
-- A way that's quicker by a little isn't worth walking away from the flight master you reached.
-- cur: FS.current ({ forKey, from, to }); key: the step the flight is for now; fly: this plan's flight
-- ({ from, to }) or nil; me: you; flights: ns.db.flights (each { cont, wx, wy }); yards: how near.
-- -> { from, to } to keep, or nil (not at it, another step, or the same flight anyway).
FS.AT = 100   -- yards from the flight point: you're at its flight master
function FS.KeepHere(cur, key, fly, me, flights, yards)
    if type(cur) ~= "table" or not key or cur.forKey ~= key or not (cur.from and cur.to) then return nil end
    if fly and fly.from == cur.from and fly.to == cur.to then return nil end
    local node = type(flights) == "table" and flights[cur.from] or nil
    if not (type(me) == "table" and me.wx and type(node) == "table" and node.wx and node.cont == me.cont) then return nil end
    if dist(me.wx, me.wy, node.wx, node.wy) > (yards or FS.AT) then return nil end
    return { from = cur.from, to = cur.to }
end

-- (0.35.919) Pure: the flight waiting to settle (FS.cand, RS.TravelReady) after this plan. wanted: the
-- quickest way to the step has a flight in it now; ready: it settled and goes on the route. It lives only
-- while each plan still wants that flight: shown, or no longer wanted, it's gone. On 910 the flight for the
-- class trainer was shown at 20:45:55 and taken, and the candidate stayed: 43 minutes later the diagnostics
-- still said "waiting to settle: a flight for train:class, first for 2601 s", and a new flight for that
-- step would have counted as settled at once.
function FS.CandAfter(cand, wanted, ready)
    if not wanted or ready then return nil end
    return cand
end

-- (26.52.12) Pure: why a wanted flight isn't on the route yet, in words. cand: FS.cand ({ key, since, v });
-- ready: it goes up now; v: the plan's number now; pending: RS.pending (another step waiting to go first).
-- The flight is looked at only when the route's steps are gathered (an event, a fight's end, or a quiet minute).
function FS.WaitWords(cand, ready, now, v, pending)
    if ready or type(cand) ~= "table" then return "goes up" end
    local RS = ns.routeSettle
    local secs = RS and RS.TRAVEL_SETTLE or 8
    if type(pending) == "table" and pending.key ~= cand.key then
        return string.format("waits: %s is waiting to go first", tostring(pending.key))
    end
    if (now or 0) - (cand.since or 0) < secs then
        return string.format("waits to settle: its step must lead the route %d s (the next look is at the next gather)", secs)
    end
    if (v or 0) <= (cand.v or 0) then return "waits for a later plan of the route" end
    return "waits"
end

-- (26.52.50) The flight on the way to a step now, by the arrow's own walk estimate and planner: one answer for the
-- step going up, staying, and FS.Recheck. -> the flight ({ from, to }) or nil, the way it's from, the walk in seconds
function FS.Choose(me, pt)
    local N, T = ns.nav, ns.transit
    -- The walk it's weighed against: the arrow's own (26.52.21: N.WalkEstimate, one estimate for every caller;
    -- the flight step worked its own and read 6m 25s where the arrow read 22m 50s, Thunder Bluff, 23 Dec 23:55).
    local walk, walkHow
    if N.WalkEstimate then
        local w, _, h = N.WalkEstimate(me, pt, "the flight step")
        walk, walkHow = w, h
    end
    walk = walk or dist(me.wx, me.wy, pt.wx, pt.wy)
    local ok, way = pcall(T.Way, me, pt, walk, walkHow)
    way = ok and way or nil
    -- (26.52.12) A way that starts with a cast: the flight is the one you walk to, when there is one (FS.Pick).
    local foot
    if T.CastFirst and T.CastFirst(way) and T.WayOnFoot then
        local okF, f = pcall(T.WayOnFoot, me, pt, walk)
        foot = okF and f or nil
    end
    local fly
    fly, way = FS.Pick(way, foot)
    local walkSec = way and way.walkSec
    if not walkSec then
        local speed = N.TripSpeed and N.TripSpeed() or 7
        walkSec = walk / (speed > 0 and speed or 7)
    end
    return fly, way, walkSec
end

-- (26.53.72) The flight you've gone for (TravelPromise.lua; w: TP.Kept's), when the quickest way now is another. me: you;
-- pt: the step it's for; fly, way, walkSec: FS.Choose's -> { from, to, sec } to keep, or nil
function FS.KeepWent(w, fly, way, walkSec, me, pt)
    if not w then return nil end
    local TP, N = ns.travelPromise, ns.nav
    local from, to = w.key:match("^fly:(.-)>(.+)$")
    if fly and fly.from == from and fly.to == to then return nil end
    local flights = ns.db.flights or {}
    if not (from and flights[from] and flights[from].wx) then TP.End("its flight path isn't known any more") return nil end
    local speed = N.TripSpeed()
    local sec = TP.Seconds(me, flights[from], N.FlightSeconds(from, to), flights[to], pt, speed)
    if not TP.Worth(sec, TP.OtherSec(way, walkSec), speed) then TP.End("another way there is clearly quicker") return nil end
    return { from = from, to = to, sec = sec }
end

-- (26.52.50) While a flight step is on the route: is it still the way? The route is gathered on an event or once a
-- quiet minute, so a flight that had stopped being quickest stayed first until then, or until a /reload. Looked at
-- every FS.LOOK seconds; when it isn't, the route is gathered again, once for each time it goes up.
FS.LOOK = 5
function FS.Recheck()
    local N, cur, TP = ns.nav, FS.current, ns.travelPromise
    TP.Look()   -- (a zeppelin's too)
    if not (FS.last and cur and N and N.plan) or cur.gone or ns.going.Flight() then return false end
    local me = N:PlayerPos()
    local w, wentFor = TP.Kept("fly:", me)
    local target = wentFor or FS.Target(N.plan)
    local pt = target and target.point
    if not (me and me.wx and pt and pt.wx and pt.cont == me.cont and target.goal and target.goal.key == cur.forKey) then return false end
    local fly, way, walkSec = FS.Choose(me, pt)
    if fly or FS.KeepHere(cur, cur.forKey, nil, me, ns.db.flights) or FS.KeepWent(w, fly, way, walkSec, me, pt) or FS.Held(cur, cur.forKey, GetTime(), nil, walkSec) then return false end
    cur.gone = true
    ns:Log("nav", string.format("flight step: %s to %s isn't the way to %s any more: walking is as quick", tostring(cur.from), tostring(cur.to), tostring(cur.forKey)))
    N.RequestCollect("a flight that isn't the way any more")
    return true
end
ns:OnLoad(function() ns.perf.Every(FS.LOOK, "flight step: still the way? (every 5 s)", FS.Recheck, { outside = true }) end)

-- Where the flight puts you down, for the plan (Planner.lua): the flight master there, else the flight point.
local function landing(fly, npcs)
    local N, T = ns.nav, ns.transit
    local node = ns.db.flights and ns.db.flights[fly.to]
    if not (type(node) == "table" and node.wx) then return nil, nil end
    local master, map = FS.Master(npcs, node), nil
    for _, m in ipairs(T.Masters and T.Masters() or {}) do if m.name == fly.to then map = m.walled end end
    local sec = N.FlightSeconds and N.FlightSeconds(fly.from, fly.to)
    return { cont = node.cont, wx = node.wx, wy = node.wy, map = master and master.map or map },
        type(sec) == "number" and sec * (N.TripSpeed and N.TripSpeed() or 7) or nil
end

-- The step of a flight that's settled on, at its flight master. fly: { from, to }; target: the step it's for (a goal); way:
-- as FS.Goal's. -> nil: its flight point isn't known here
local function build(me, fly, target, way)
    local N = ns.nav
    local node = ns.db.flights and ns.db.flights[fly.from]
    if not (node and node.wx and node.cont == me.cont) then return nil end
    local npcs
    local S = ns.services
    if S and S.All then
        local okS, list = pcall(S.All, S, "flight", 40)
        npcs = okS and list or nil
    end
    FS.current.stepAt = GetTime()
    fly.lands, fly.flown = landing(fly, npcs)
    -- (0.35.852) The step near you this flight put off (Planner.lua P.travelHold), for the card.
    local th = ns.planner and ns.planner.travelHold
    if th and th.also and th.forKey == target.key and not th.released then fly.also = th.also end
    return FS.Goal(fly, node, FS.Master(npcs, node), target, way, N.FormatSeconds)
end

-- (26.53.184) The step while you're carried to where its flight begins (FS.Leg "start"): it stays on the route through that
-- leg. What it is stands on the trip itself (trip.leg: { from, to, forKey }), which is kept through a /reload in the air.
-- -> nil: you aren't; or you chose something else for the route, or the step it's for is gone
function FS.LegStep(me)
    local N, TP = ns.nav, ns.travelPromise
    local trip = N.taxiTrip
    local leg = trip and trip.leg
    if not leg then return nil end
    local key = "fly:" .. leg.from .. ">" .. leg.to
    local fresh = not (FS.current and FS.current.leg)   -- (just reloaded: nothing of it is known but the trip)
    local target
    if fresh then
        for _, e in ipairs(N.plan) do if e.goal and e.goal.key == leg.forKey then target = e break end end
        if not target then return nil end
        FS.current = { forKey = leg.forKey, from = leg.from, to = leg.to, leg = true }
    else
        local w
        w, target = TP.Kept("fly:", me)
        if not (w and w.key == key) then trip.leg, FS.current = nil, nil return nil end
    end
    FS.current.at = GetTime()
    local g = build(me, { from = leg.from, to = leg.to }, target.goal, nil)
    if g and fresh then TP.Take(g, me) end
    return g
end

-- The step now, or nil. me: N:PlayerPos().
function FS.Step(me)
    local N, T = ns.nav, ns.transit
    if not (N and T and T.Way and N.plan and me and me.wx) then return nil end
    if ns.going.Flight() then return FS.LegStep(me) end
    if FS.current then FS.current.leg = nil end   -- (landed: from here it's held like any other)
    local w, wentFor = ns.travelPromise.Kept("fly:", me)
    local target = wentFor or FS.Target(N.plan)
    local pt = target and target.point
    if not (pt and pt.wx and pt.cont == me.cont and target.goal) then FS.current, FS.cand = nil, nil return nil end
    local now = GetTime()
    local fly, way, walkSec = FS.Choose(me, pt)
    -- (0.35.880) At the flight master of the flight shown for this step: that flight stays.
    local kept = FS.KeepHere(FS.current, target.goal.key, fly, me, ns.db.flights)
    local went = not kept and FS.KeepWent(w, fly, way, walkSec, me, pt) or nil
    if went then
        kept = went
        if not (FS.current and FS.current.forKey == target.goal.key and FS.current.from == went.from and FS.current.to == went.to) then
            FS.current = { forKey = target.goal.key, from = went.from, to = went.to, sec = went.sec }
        end
    end
    if kept then
        if not (FS.current.keptLogged) then
            FS.current.keptLogged = true
            ns:Log("nav", string.format("flight step: kept %s to %s: you're %s (the quickest way now: %s)",
                tostring(kept.from), tostring(kept.to), went and "on your way to it" or "at its flight master", fly and (tostring(fly.from) .. " to " .. tostring(fly.to)) or "no flight"))
        end
        fly, way = nil, nil
        FS.current.at = now
    end
    -- (0.35.853) A flight is put on the route only once the route has settled on the step it's for: that step
    -- first for RS.TRAVEL_SETTLE seconds and a later plan, with nothing waiting to take its place. At 16:54:21
    -- the route started with a bank errand in Thunder Bluff; three seconds later Sceptre of Light's pickup came
    -- in, and the flight had already gone up at 16:54:24. Once shown, it stays (FS.Target, RouteSettle.lua).
    local shown = FS.current and FS.current.forKey == target.goal.key and FS.current.stepAt
    if not fly then FS.cand = FS.CandAfter(FS.cand, false, false) end
    if fly and not shown and ns.routeSettle and ns.routeSettle.TravelReady then
        local RS = ns.routeSettle
        local ready
        ready, FS.cand = RS.TravelReady(FS.cand, target.goal.key, now, N.planVersion, RS.pending)
        FS.cand = FS.CandAfter(FS.cand, true, ready)
        -- (26.52.12) Said in the log: a flight wanted and why it isn't up yet, once a reason; and when it goes up.
        -- From 23:10:35 to 23:14:02 the quickest way to Earthen Echo's turn-in was the flight from Splintertree
        -- Post, and no flight step came: the saved data couldn't say whether it waited to settle or was never asked.
        local why = FS.WaitWords(FS.cand, ready, now, N.planVersion, RS.pending)
        if FS.cand and FS.cand.said ~= why then
            FS.cand.said = why
            ns:Log("nav", string.format("flight step: %s to %s for %s: %s", tostring(fly.from), tostring(fly.to), tostring(target.goal.key), why))
        elseif ready then
            ns:Log("nav", string.format("flight step: %s to %s for %s goes up", tostring(fly.from), tostring(fly.to), tostring(target.goal.key)))
        end
        if not ready then
            FS.current = nil
            if FS.cand and not FS.cand.asked and C_Timer and N.RequestCollect then
                FS.cand.asked = true
                C_Timer.After(RS.TRAVEL_SETTLE + 1, function() pcall(N.RequestCollect, "a flight settling") end)
            end
            return nil
        end
    end
    if fly then
        FS.current = { forKey = target.goal.key, from = fly.from, to = fly.to, at = now, sec = way.sec, walkSec = way.walkSec }
    else
        fly = FS.Held(FS.current, target.goal.key, now, nil, (not kept) and walkSec or nil)
        if not fly then FS.current = nil return nil end
        way = nil
    end
    return build(me, fly, target.goal, way)
end

ns:Register("navGoal", "flight", {
    collect = function()
        local N = ns.nav
        -- (Unticked: no step, and no work for one. The tick itself still filters, Nav.lua N.FilterKinds.)
        if not (N and N.Includes and N:Includes("flights")) then FS.current, FS.last = nil, nil return nil end
        local me = N.PlayerPos and N:PlayerPos()
        local ok, g = pcall(FS.Step, me)
        FS.last = ok and g or nil
        if not ok then FS.lastError = tostring(g) end
        return (ok and g) and { g } or nil
    end,
})

-- (0.35.909) Pure: did the flight taken go somewhere else than the one planned? planned, taken: flight
-- points' names (taken: the flight map's choice, N.taxiTrip.to; nil when the game didn't say). The step was
-- "Fly from Crossroads to Sun Rock Retreat" for The Corrupter; you flew to Camp Taurajo, and The Corrupter
-- was still held first as the flight's step ("held: flight") all the way from there.
function FS.Elsewhere(planned, taken)
    if not (planned and taken) then return false end
    return FS.Short(planned) ~= FS.Short(taken)
end

-- (26.53.184) A flight has two ends, and being carried to the first one is the way to the flight. In Moonglade, "Fly from Thunder
-- Bluff to Gadgetzan" was first and the arrow rightly led to the druids' own flight to Thunder Bluff; taken, that was "a
-- flight somewhere else", and the step and what it was for were let go (1 Jan). So a flight taken is one of three things:
--   "there": the one that was planned (or the game doesn't say where it goes);
--   "start": one that brings you to where the planned one begins, or that the arrow had you take on the way to it;
--   "elsewhere": any other. Only this one lets go.

-- Where a place a flight goes to is: a flight point, or where someone who carries you puts you down (Rides.lua). -> spot or nil
function FS.Where(name)
    local node = ns.db.flights and ns.db.flights[name]
    if node then return node end
    for _, r in ipairs(ns.rides.List()) do if r.toName == name then return ns.rides.Landing(r) end end
    return nil
end
-- Pure: are these the same place? By name, or (the game's names are in your language, a ride's are Flow's) by where they
-- are. where(name) -> its spot ({ cont, wx, wy }) or nil; nil: by name only
function FS.SamePlace(a, b, where)
    if not (a and b) then return false end
    if not FS.Elsewhere(a, b) then return true end
    local p, q = where and where(a), where and where(b)
    return p ~= nil and q ~= nil and p.wx ~= nil and q.wx ~= nil and p.cont == q.cont and dist(p.wx, p.wy, q.wx, q.wy) <= FS.SAME
end
-- Pure: which of the three. fly: the flight planned ({ from, to }); taken: where you're flying to; rideTo: where the one the
-- arrow led you to for it puts you down (N.ride), or nil; where: as FS.SamePlace's
function FS.Leg(fly, taken, rideTo, where)
    if not taken or not fly.to or FS.SamePlace(fly.to, taken, where) then return "there" end
    if FS.SamePlace(fly.from, taken, where) or FS.SamePlace(rideTo, taken, where) then return "start" end
    return "elsewhere"
end

-- Pure: the step a flight that just began was for (nil: none), and which leg of the way it is (FS.Leg). cur: FS.current;
-- now: GetTime(); to: where the flight goes (nil: not known). A flight somewhere else isn't for it.
function FS.BegunFor(cur, now, keep, to, rideTo, where)
    if type(cur) ~= "table" or not cur.forKey or not cur.stepAt then return nil end
    if not cur.leg and now - cur.stepAt > (keep or FS.KEEP) then return nil end   -- (cur.leg: just carried here for it)
    local leg = FS.Leg(cur, to, rideTo, where)
    if leg == "elsewhere" then return nil, leg end
    return cur.forKey, leg
end

-- You flew somewhere else: said in the log, and a hold an earlier flight made for that step goes with it. as: whose plan it was
function FS.LetGo(key, to, planned, as)
    local N = ns.nav
    ns:Log("nav", string.format("trip: you flew to %s, not %s as %s had it: %s isn't held first", tostring(to), tostring(planned), as, tostring(key)))
    local trip = N.trip or ns.db.nav.trip
    if trip and trip.key == key and (trip.why == "flight" or trip.why == "ride") then N.trip, ns.db.nav.trip = nil, nil end
end

-- A flight began (Nav.lua N.FlightBegun) while a flight step was on the route: the step it was for stays
-- first until it's done (N.Commit), and the flight step leaves the route now, not at the next refresh.
-- (26.53.184) Unless it only brings you to where that flight begins: then both stay, until the real one is taken.
function FS.Begun()
    local N, TP = ns.nav, ns.travelPromise
    local trip, cur = N.taxiTrip, FS.current
    local to = trip and trip.to or nil
    local ride = N.ride and cur and N.rideFor == cur.forKey and N.ride.toName or nil   -- (who the arrow led you to, for this very step)
    local key, leg = FS.BegunFor(cur, GetTime(), nil, to, ride, FS.Where)
    if leg == "start" and N.ride and not ride then key = nil end   -- (you're on your way to another step)
    if key and leg == "start" then
        cur.leg, cur.at, cur.stepAt = true, GetTime(), GetTime()
        trip.leg = { from = cur.from, to = cur.to, forKey = key }
        if FS.last and FS.last.flightFor == key then TP.Take(FS.last, N:PlayerPos()) end
        ns:Log("nav", string.format("flight step: on the way to %s, where the flight to %s begins: it stays", tostring(cur.from), tostring(cur.to)))
        N.Commit(key, "ride", time())
        return key
    end
    if leg == "elsewhere" then FS.LetGo(cur.forKey, to, cur.to, "the flight step") end
    FS.current, FS.cand = nil, nil   -- (0.35.919: the flight began: nothing waits to settle)
    TP.End("you took off")
    if key then N.Commit(key, "flight", time()) end
    if N.Ticked then pcall(N.Ticked, "your flight began") end
    return key
end

-------------------------------------------------------------------------------
-- (26.52.12) The guard: a flight step first, and the arrow somewhere else
-------------------------------------------------------------------------------
-- A flight step (or a zeppelin step on one continent) first on the route means the arrow leads to its
-- flight master or tower, and the step it's for waits until you land. "It's not routing me to the flight
-- master. So how did that break? I remember this happened before." When the arrow leads elsewhere for
-- FS.GUARD_SECS, it's noted as a problem (and in the log, with the step and where the arrow went), so the
-- next time it breaks it's found without anyone having to say.
FS.GUARD_SECS = 5

-- Pure: is a travel step's key? (a flight "fly:", a zeppelin on one continent "ride:")
function FS.IsTravel(goal)
    if type(goal) ~= "table" then return false end
    local key = tostring(goal.key or "")
    return goal.kind == "flight" or key:find("^fly:") ~= nil or key:find("^ride:") ~= nil
end

-- Pure: why the arrow isn't on the first step's flight master, or nil. first: the plan's first step (a goal);
-- choiceKey: the step the arrow leads to; target: what it leads to (Nav.lua N.ArrowTarget: "step", "gate x,y",
-- "fly", "ride"); own: the arrow is yours (a step you picked, your waypoint, a party member you follow).
function FS.ArrowOff(first, choiceKey, target, own)
    if own or not FS.IsTravel(first) then return nil end
    if choiceKey ~= first.key then return "another step" end
    -- (A flight step's flight master is walked to, a gate on the way included: never flown to from another one. 26.53.184: who
    -- carries you there, "ride", is the way to it: Rides.lua R.Way is asked for the flight master's own spot.)
    if tostring(first.key):find("^fly:") and target == "fly" then return "another flight master" end
    return nil
end

-- Pure: the guard's state after this look. st: { key, why, since, noted } (kept between looks); off: FS.ArrowOff's
-- answer; key: the first step's key. -> true once, when it has been off the same way FS.GUARD_SECS or more.
function FS.GuardStep(st, off, key, now, secs)
    if not off then st.key, st.why, st.since, st.noted = nil, nil, nil, nil return false end
    if st.key ~= key or st.why ~= off then st.key, st.why, st.since, st.noted = key, off, now, nil return false end
    if not st.noted and now - (st.since or now) >= (secs or FS.GUARD_SECS) then st.noted = true return true end
    return false
end

FS.guard = {}
-- From Nav.lua update(), after the arrow's way is worked out. flying: on a flight (nothing to lead).
function FS.Guard(first, choiceKey, choiceText, target, own, now, flying)
    local off = (not flying) and FS.ArrowOff(first, choiceKey, target, own) or nil
    if not FS.GuardStep(FS.guard, off, first and first.key, now) then return false end
    ns:Log("nav", string.format("flight step: %s is first, but the arrow led to %s (%s, %s) for %d s",
        tostring(first.text or first.key), off, tostring(choiceText or choiceKey), tostring(target), FS.GUARD_SECS))
    if ns.problems and ns.problems.Note then
        ns.problems.Note("route", "arrow: a flight step first",
            string.format("the first step was a flight or zeppelin, but the arrow led to %s for %d s or more (see the log)", off, FS.GUARD_SECS))
    end
    return true
end

-- The diagnostics' line (Diag.lua, "flight step").
function FS.Lines()
    local out = {}
    local g, cur = FS.last, FS.current
    local N = ns.nav
    local on = N and N.Includes and N:Includes("flights")
    out[#out + 1] = string.format("Flow: flights on the route: %s", on and "on" or "off (Flight paths: Add flights to the route)")
    if g then
        local pt = g.points and g.points[1]
        out[#out + 1] = string.format("  step: %s, for %s, at %s (%s)", tostring(g.text), tostring(g.flightFor),
            g.npcs and g.npcs[1] or "the flight point", pt and pt.map and "the flight master Flow knows" or "the flight point itself")
    else
        out[#out + 1] = "  no flight step: the way to your next step has no flight in it"
    end
    local cand = FS.cand
    if cand and not FS.last then
        out[#out + 1] = string.format("  waiting to settle: a flight for %s, first for %d s", tostring(cand.key), math.floor(GetTime() - (cand.since or 0)))
    end
    if cur and cur.at then
        out[#out + 1] = string.format("  last chosen %d s ago: %s to %s for %s", math.floor(GetTime() - cur.at), tostring(cur.from), tostring(cur.to), tostring(cur.forKey))
    end
    local leg = N and N.taxiTrip and N.taxiTrip.leg
    if leg then out[#out + 1] = string.format("  you're being carried to %s, where its flight begins: it stays", tostring(leg.from)) end
    if FS.lastError then out[#out + 1] = "  error: " .. FS.lastError end
    if FS.guard.key then
        out[#out + 1] = string.format("  the arrow off the flight step's flight master: led to %s for %d s%s", tostring(FS.guard.why),
            math.floor(GetTime() - (FS.guard.since or GetTime())), FS.guard.noted and " (noted as a problem)" or "")
    end
    return out
end
