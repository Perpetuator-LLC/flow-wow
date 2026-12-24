-- Self-tests for 26.52.12: the arrow and a flight step, from the diagnostics of 23 Dec 23:15 (a druid of 36
-- in Ashenvale, by Splintertree Post, with Earthen Echo to turn in at Thunder Bluff). Same harness as
-- Modules/Tests.lua; only Flow's own functions are stood in for, and what a test touches is put back.
--   The hearthstone came ready at 23:14:02; "hearthstone to Freewind Post, then fly" became the quickest way;
--   the flight step became "Fly from Freewind Post to Thunder Bluff" at Nyse, 7,398 yd away, and the arrow
--   walked there through the Barrens instead of to Splintertree Post's flight master, ~500 yd off.
--   -> T.Now(..., onFoot) / T.WayOnFoot, FS.Pick, N.ArrowWay, and the guard FS.Guard.

local _, ns = ...

local with = ns.tests.With

-- The ways as the snapshot had them, on a continent of the test's own (99): you by Splintertree Post (A), the
-- turn-in at Thunder Bluff by its flight master (C), Freewind Post (B) far off with your inn beside it.
local CONT = 99
local ME = { cont = CONT, wx = 0, wy = 0 }
local STEP = { cont = CONT, wx = 0, wy = 6000 }
local MASTERS = {
    { name = "Splintertree Post, Ashenvale", cont = CONT, wx = 0, wy = 100 },
    { name = "Freewind Post, Thousand Needles", cont = CONT, wx = 5000, wy = 0 },
    { name = "Thunder Bluff, Mulgore", cont = CONT, wx = 0, wy = 5950 },
}
local FLIGHTS = {
    ["Splintertree Post, Ashenvale>Thunder Bluff, Mulgore"] = 400,
    ["Freewind Post, Thousand Needles>Thunder Bluff, Mulgore"] = 100,
    ["Splintertree Post, Ashenvale>Freewind Post, Thousand Needles"] = 320,
}

-- Runs fn with the travel graph's sources stood in for: the masters above, your hearthstone ready at the inn
-- by Freewind Post, no travel spells, zeppelins or rides, walks as the straight line at 7 yd a second.
local function withWays(fn)
    local T, N = ns.transit, ns.nav
    local inn = { name = "@inn", cont = CONT, wx = 5000, wy = 20, landing = true }
    local cast = { to = "@inn", sec = 20, kind = "hearth", name = "Freewind Post", from = "you" }
    with(T, "Masters", function()
        local out = {}
        for i, m in ipairs(MASTERS) do out[i] = { name = m.name, cont = m.cont, wx = m.wx, wy = m.wy } end
        return out
    end, function()
    with(T, "Spells", function() return {}, {} end, function()
    with(T, "Hearth", function() return inn, cast, 0 end, function()
    with(T, "Shuttles", function() return {}, {} end, function()
    with(T, "Carries", function() return {}, {} end, function()
    with(T, "OnFoot", function(_, _, d) return d end, function()
    with(T, "NoteChoice", function() end, function()
    with(N, "TravelSpeed", function() return 7 end, function()
    with(N, "FlightSeconds", function(a, b) return FLIGHTS[tostring(a) .. ">" .. tostring(b)] end, fn)
    end) end) end) end) end) end) end) end)
end

ns:Register("test", "route: the way that starts where you stand leaves the hearthstone out (T.Now onFoot, T.CastFirst)", function(t)
    local T = ns.transit
    if UnitOnTaxi and UnitOnTaxi("player") then t:ok(true, "skipped: on a flight, no way is worked out") return end
    withWays(function()
        local way = T.Now(ME, STEP)
        t:ok(way ~= nil and way.kind == "hearth", "the quickest way starts with your hearthstone")
        t:eq(way and way.from, "Freewind Post, Thousand Needles", "and flies from Freewind Post")
        t:ok(T.CastFirst(way), "a way that starts with a cast")
        local foot = T.Now(ME, STEP, nil, nil, true)
        t:ok(foot ~= nil and foot.kind == "fly", "the way that starts where you stand is a flight")
        t:eq(foot and foot.from, "Splintertree Post, Ashenvale", "from the flight master by you")
        t:ok(not T.CastFirst(foot), "it doesn't start with a cast")
        t:ok(foot and foot.point and foot.point.wx == 0 and foot.point.wy == 100, "its flight master's spot comes with it, for the arrow")
    end)
    t:ok(not T.CastFirst(nil) and not T.CastFirst({ kind = "fly" }) and T.CastFirst({ kind = "cast" }), "a cast first: hearth or cast only")
end)

ns:Register("test", "route: a flight step is the flight you walk to, the hearthstone's offered on its card (FS.Pick)", function(t)
    local FS = ns.flightStep
    local hearth = { kind = "hearth", from = "Freewind Post, Thousand Needles", to = "Thunder Bluff, Mulgore", sec = 337, walkSec = 815,
        hops = { { kind = "hearth", name = "Freewind Post" }, { kind = "fly", a = "Freewind Post, Thousand Needles", b = "Thunder Bluff, Mulgore" } } }
    local foot = { kind = "fly", from = "Splintertree Post, Ashenvale", to = "Thunder Bluff, Mulgore", sec = 553, walkSec = 815,
        hops = { { kind = "walk" }, { kind = "fly", a = "Splintertree Post, Ashenvale", b = "Thunder Bluff, Mulgore" } } }
    local fly, way = FS.Pick(hearth, foot)
    t:eq(fly and fly.from, "Splintertree Post, Ashenvale", "the hearthstone first: the step is the flight you walk to")
    t:ok(way ~= foot and way.quicker == hearth and foot.quicker == nil, "its way carries the quicker cast (a copy: T.Way's kept way stays as it was)")
    -- Nothing on foot has a flight in it: the flight after the cast is the step, as 0.35.807 made it.
    fly = FS.Pick(hearth, nil)
    t:eq(fly and fly.from, "Freewind Post, Thousand Needles", "no flight on foot: the flight after the hearthstone")
    fly = FS.Pick(hearth, { kind = "walk" })
    t:eq(fly and fly.from, "Freewind Post, Thousand Needles", "a way on foot without a flight: the same")
    -- A flight first: as it always was, whatever the way on foot.
    fly, way = FS.Pick(foot, nil)
    t:ok(fly and fly.from == "Splintertree Post, Ashenvale" and way == foot, "a flight first: that flight")
    t:ok(FS.Pick(nil, nil) == nil, "no way: no flight")
    -- The card offers the cast, and the step stands at the flight master you walk to.
    local master = { name = "Vhulgra", cont = 1, wx = 10, wy = 20, map = 1440, x = 0.73, y = 0.61 }
    local _, picked = FS.Pick(hearth, foot)
    local g = FS.Goal({ from = foot.from, to = foot.to }, { cont = 1, wx = 0, wy = 0 }, master, { key = "98823:done", text = "Muln Earthfury: turn in \"Earthen Echo\"" }, picked)
    t:eq(g.text, "Fly from Splintertree Post to Thunder Bluff", "the step's words")
    t:ok(g.points[1].wx == 10 and g.points[1].map == 1440, "it stands at the flight master you walk to")
    local said = false
    for _, d in ipairs(g.details) do if d:find("Quicker still", 1, true) and d:find("hearthstone to Freewind Post", 1, true) then said = true end end
    t:ok(said, "the card says the hearthstone is quicker still")
end)

ns:Register("test", "arrow: a flight step leads to its flight master, the way's hold and a kept walk aside (N.ArrowWay)", function(t)
    local N, G, FS = ns.nav, ns.gates, ns.flightStep
    local masterPt = { cont = 1, wx = 2380, wy = -1880, map = 1440 }
    local flightStep = { key = "fly:Splintertree Post, Ashenvale>Thunder Bluff, Mulgore", kind = "flight", fly = { from = "Splintertree Post, Ashenvale" }, points = { masterPt } }
    local turnIn = { key = "98823:done", text = "Muln Earthfury: turn in \"Earthen Echo\"" }
    local flyFirst = { kind = "fly", from = "Splintertree Post, Ashenvale", to = "Thunder Bluff, Mulgore", point = { cont = 1, wx = 2380, wy = -1880 } }
    local hearth = { kind = "hearth", from = "Freewind Post, Thousand Needles", to = "Thunder Bluff, Mulgore" }
    -- A step that isn't a flight: the flight master of the quickest way, or of the way on foot when it starts with a cast.
    local lead, jump = N.ArrowWay(turnIn, flyFirst, nil)
    t:ok(lead == flyFirst and jump == nil, "a flight first: the arrow leads to its flight master")
    lead, jump = N.ArrowWay(turnIn, hearth, flyFirst)
    t:ok(lead == flyFirst and jump == hearth, "the hearthstone first: the arrow leads to the flight master by you, and offers the hearthstone in words")
    lead, jump = N.ArrowWay(turnIn, hearth, nil)
    t:ok(lead == nil and jump == hearth, "the hearthstone first, nothing on foot but walking: on foot, the cast in words")
    lead, jump = N.ArrowWay(turnIn, { kind = "fly", point = { cont = 1 } }, nil)
    t:ok(lead == nil and jump == nil, "a flight master with no spot isn't a way (0.35.938)")
    -- A flight step: its own flight master, walked to, never flown to.
    lead, jump = N.ArrowWay(flightStep, { kind = "fly", from = "Orgrimmar, Durotar", point = { cont = 1, wx = 1, wy = 1 } }, nil)
    t:ok(lead == nil and jump == nil, "a flight step: never another flight master's way")
    lead, jump = N.ArrowWay(flightStep, hearth, flyFirst)
    t:ok(lead == nil and jump == hearth, "a flight step reached by the hearthstone: walked to, the cast in words")
    t:ok(N.ArrowTarget(nil, lead, nil) == "step", "so the arrow's target is the step: its flight master")
    t:ok(FS.ArrowOff(flightStep, flightStep.key, N.ArrowTarget(nil, lead, nil)) == nil, "and the guard is quiet")
    -- (26.52.7) A hold on the turn-in's way (or its flight master's) doesn't carry over to the flight step.
    local now = 1000
    local w = N.NextWay({ key = turnIn.key .. ":fly", how = "path", at = now - 2 }, flightStep.key, "direct", now)
    t:ok(w.key == flightStep.key and w.at == -math.huge, "a new step starts with no hold")
    local take, why = N.TakeTrail(900, 1000, false, false, false, w.how ~= "path", (w.at > -math.huge) and (now - w.at) or nil)
    t:ok(why ~= "held", "so nothing held decides the flight step's way")
    t:eq(take, N.TrailWorthIt(900 * N.TRAIL_TAKE, 1000, false, false), "the trail is weighed as for any step")
    -- (26.52.10) The planner's kept walks go by place: the flight master's place isn't the turn-in's.
    local tbSpot = { cont = 1, wx = -1280, wy = 140, map = 1456 }
    t:ok(G.PlaceKey(masterPt) ~= G.PlaceKey(tbSpot), "the flight master and the turn-in are two places")
    t:eq(G.PlaceKey(flightStep.points[1]), G.PlaceKey({ cont = 1, wx = 2380, wy = -1880, map = 1440 }), "and the flight step's spot is its flight master's place")
end)

ns:Register("test", "route: a flight step first and the arrow elsewhere for 5 s is noted as a problem (FS.Guard)", function(t)
    local FS = ns.flightStep
    local first = { key = "fly:Freewind Post, Thousand Needles>Thunder Bluff, Mulgore", kind = "flight", text = "Fly from Freewind Post to Thunder Bluff" }
    t:eq(FS.ArrowOff(first, "98823:done", "step"), "another step", "the arrow on another step")
    t:eq(FS.ArrowOff(first, first.key, "fly"), "another flight master", "the arrow to another flight master")
    t:ok(FS.ArrowOff(first, first.key, "step") == nil and FS.ArrowOff(first, first.key, "gate 10,20") == nil, "to its flight master, a gate on the way included: fine")
    t:ok(FS.ArrowOff(first, "98823:done", "step", true) == nil, "a step you picked, your waypoint, someone you follow: yours")
    t:ok(FS.ArrowOff({ key = "98823:done" }, "1154:1", "step") == nil, "the first step isn't a flight: nothing to guard")
    t:eq(FS.ArrowOff({ key = "ride:0" }, "98823:done", "step"), "another step", "a zeppelin step on one continent too")
    t:ok(FS.ArrowOff({ key = "ride:0" }, "ride:0", "fly") == nil, "a zeppelin's tower may be flown to")
    -- Noted once it has stood FS.GUARD_SECS, once.
    local st = {}
    t:ok(not FS.GuardStep(st, "another step", first.key, 100), "the first look: not yet")
    t:ok(not FS.GuardStep(st, "another step", first.key, 100 + FS.GUARD_SECS - 1), "under the time: not yet")
    t:ok(FS.GuardStep(st, "another step", first.key, 100 + FS.GUARD_SECS), "after it: noted")
    t:ok(not FS.GuardStep(st, "another step", first.key, 100 + FS.GUARD_SECS + 5), "only once")
    t:ok(not FS.GuardStep(st, nil, first.key, 200) and st.key == nil, "back on its flight master: it starts again")
    t:ok(not FS.GuardStep(st, "another step", first.key, 300) and not FS.GuardStep(st, "another flight master", first.key, 300 + FS.GUARD_SECS - 1),
        "another reason starts its own count")
    -- FS.Guard notes it as a problem (Problems.lua), and not on a flight.
    local kept = FS.guard
    local notes = {}
    local ok, err = pcall(with, ns.problems, "Note", function(kind, where, text) notes[#notes + 1] = { kind, where, text } end, function()
        FS.guard = {}
        FS.Guard(first, "98823:done", "Muln Earthfury: turn in", "step", false, 10, false)
        FS.Guard(first, "98823:done", "Muln Earthfury: turn in", "step", false, 10 + FS.GUARD_SECS, false)
        FS.guard = {}
        FS.Guard(first, "98823:done", "Muln Earthfury: turn in", "step", false, 50, true)
        FS.Guard(first, "98823:done", "Muln Earthfury: turn in", "step", false, 50 + FS.GUARD_SECS, true)
    end)
    FS.guard = kept
    t:ok(ok, "the guard ran" .. (ok and "" or (": " .. tostring(err))))
    t:eq(#notes, 1, "one problem noted, none on a flight")
    t:ok(notes[1] and notes[1][1] == "route" and tostring(notes[1][3]):find("another step", 1, true) ~= nil, "a route problem that says where the arrow went")
    t:ok(notes[1] and not tostring(notes[1][3]):find("Freewind", 1, true), "its words name no place (the log has them)")
end)

ns:Register("test", "route: the game's pin goes on the arrow's first leg, the flight master when it leads to one (GP.LegSpot)", function(t)
    local GP = ns.gamePin
    local cur = { point = { map = 1412, x = 0.334, y = 0.226, cont = 1, wx = -1280, wy = 140 } }
    local fly = { kind = "fly", from = "Splintertree Post, Ashenvale", point = { cont = 1, wx = 2380, wy = -1880 } }
    local function spotMap(c, wx, wy)
        if c == 1 and wx == 2380 and wy == -1880 then return 1440, 0.73, 0.61 end
        return nil
    end
    local s = GP.LegSpot(cur, nil, fly, spotMap)
    t:ok(s and s.map == 1440 and s.x == 0.73 and s.leg == "flight", "the arrow leads to a flight master: the pin is on it, not on Thunder Bluff")
    s = GP.LegSpot(cur, nil, nil, spotMap)
    t:ok(s and s.map == 1412 and s.leg == "step", "on foot: the pin is on the step")
    s = GP.LegSpot(cur, { point = { cont = 1, wx = 2380, wy = -1880 } }, nil, spotMap)
    t:ok(s and s.leg == "ride", "someone who carries you: the pin is on them")
    s = GP.LegSpot(cur, nil, { point = { cont = 1, wx = 5, wy = 5 } }, spotMap)
    t:ok(s and s.leg == "step", "a flight master's spot with no map: the step, as before")
    t:ok(GP.LegSpot({ point = cur.point, waypoint = true }, nil, fly, spotMap) == nil, "your own waypoint: not Flow's pin")
    t:ok(GP.LegSpot(nil, nil, fly, spotMap) == nil, "no step: no pin")
end)

ns:Register("test", "route: what the arrow says, where it leads and by which way is one log line as it changes (N.ArrowSaid)", function(t)
    local N = ns.nav
    local fly = { kind = "fly", from = "Splintertree Post, Ashenvale", to = "Thunder Bluff, Mulgore" }
    local hearth = { kind = "hearth", hops = { { kind = "hearth", name = "Freewind Post" } } }
    local a = N.ArrowSaid("Muln Earthfury: turn in", "512 yd to the flight master: fly from Splintertree Post, Ashenvale to Thunder Bluff, Mulgore",
        "fly", fly, hearth, { kind = "hearth" })
    t:ok(a:find("to fly", 1, true) and a:find("way: fly Splintertree Post, Ashenvale to Thunder Bluff, Mulgore", 1, true), "the target and the way")
    t:ok(a:find("offered: hearthstone to Freewind Post", 1, true) and a:find("in the arrow's place: hearth", 1, true), "the cast offered, and the icon")
    t:ok(not a:find("512", 1, true) and a:find("# yd to the flight master", 1, true), "no numbers: a step closer isn't a change")
    local b = N.ArrowSaid("Muln Earthfury: turn in", "498 yd to the flight master: fly from Splintertree Post, Ashenvale to Thunder Bluff, Mulgore",
        "fly", fly, hearth, { kind = "hearth" })
    t:eq(a, b, "the same words a few yards on")
    local c = N.ArrowSaid("Muln Earthfury: turn in", "3781 yd (trail, 4336 yd walk). Quicker: hearthstone to Freewind Post", "step", nil, hearth, nil)
    t:ok(c ~= a and c:find("way: on foot", 1, true) and not c:find("trail", 1, true), "on foot, with the aside taken out")
    -- Logged once a change, and a flicker only where it settles.
    local kept = N.arrowSaid
    N.arrowSaid = { n = 0, at = -math.huge }
    local ok, err = pcall(function()
        t:ok(N.NoteArrowSaid("98823:done", a, 100), "the first: logged")
        t:ok(not N.NoteArrowSaid("98823:done", b, 101), "the same: not again")
        t:ok(not N.NoteArrowSaid("98823:done", c, 101), "changed within " .. N.SAID_SECS .. " s for the same step: not yet")
        t:ok(N.NoteArrowSaid("98823:done", c, 100 + N.SAID_SECS), "where it settled: logged")
        t:ok(N.NoteArrowSaid("fly:x>y", a, 100 + N.SAID_SECS), "another step: logged at once")
    end)
    N.arrowSaid = kept
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "route: a wanted flight says why it isn't on the route yet (FS.WaitWords)", function(t)
    local FS, RS = ns.flightStep, ns.routeSettle
    local cand = { key = "98823:done", since = 100, v = 5 }
    t:ok(FS.WaitWords(cand, false, 100, 5, nil):find("settle", 1, true) ~= nil, "just wanted: waits to settle")
    t:ok(FS.WaitWords(cand, false, 100 + RS.TRAVEL_SETTLE, 5, nil):find("later plan", 1, true) ~= nil, "settled, no new plan yet: waits for one")
    t:ok(FS.WaitWords(cand, false, 100 + RS.TRAVEL_SETTLE, 6, { key = "cross:0" }):find("cross:0", 1, true) ~= nil, "another step waiting to go first: named")
    t:eq(FS.WaitWords(cand, true, 200, 9, nil), "goes up", "ready: goes up")
end)
