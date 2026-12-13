-- Self-tests for the way on from where a cast, a crossing or a ride lands (0.35.943: Nav/FlightNet.lua
-- FN.Shown, FN.Fresh, FN.Alone; Nav/Crossings.lua C.Onward, C.NearestOn, C.BestCast, C.ThenWords,
-- C.OnwardLine; Nav/Rides.lua R.Way's onward; Nav/Transit.lua T.Through, T.OnwardWords). Same harness as
-- Modules/Tests.lua (ns:Register("test", ...)). No game function is stood in for; saved data changed
-- here is put back.
--
-- "Flow just told me to use my Moonglade portal and fly to Org, but I don't have the connecting flight
-- path!" The names and places below are the ones in that player's saved data (12 Dec, 0.35.941).

local _, ns = ...

local MG, ORG, XR, FW, TB = "Moonglade", "Orgrimmar, Durotar", "Crossroads, The Barrens", "Freewind Post, Thousand Needles", "Thunder Bluff, Mulgore"
local EVER, BLOOD = "Everlook, Winterspring", "Bloodvenom Post, Felwood"
local WHERE = {
    [MG] = { cont = 1, wx = 7470, wy = -2123 }, [ORG] = { cont = 1, wx = 1677, wy = -4315 },
    [XR] = { cont = 1, wx = -441, wy = -2596 }, [FW] = { cont = 1, wx = -5407, wy = -2414 },
    [TB] = { cont = 1, wx = -1197, wy = 29 },
}
local function pos(name) return WHERE[name] end
-- What the flight maps showed: at Orgrimmar and Freewind Post, routes to everything but Moonglade (and to
-- Everlook, not learned); at Moonglade, routes to Everlook and Bloodvenom Post alone.
local function routes()
    return {
        [ORG] = { [XR] = { ORG, XR }, [FW] = { ORG, XR, FW }, [TB] = { ORG, TB }, [EVER] = { ORG, EVER } },
        [FW] = { [XR] = { FW, XR }, [ORG] = { FW, XR, ORG }, [TB] = { FW, TB } },
        [MG] = { [EVER] = { MG, EVER }, [BLOOD] = { MG, BLOOD } },
    }
end
local function hops()
    return {
        [ORG] = { [XR] = true, [TB] = true, [EVER] = true }, [XR] = { [ORG] = true, [FW] = true }, [FW] = { [XR] = true, [TB] = true },
        [TB] = { [ORG] = true, [FW] = true }, [MG] = { [EVER] = true, [BLOOD] = true }, [EVER] = { [MG] = true, [ORG] = true }, [BLOOD] = { [MG] = true },
    }
end

ns:Register("test", "flights: a flight path of yours that nothing joins isn't flown through (Moonglade without Everlook)", function(t)
    local FN = ns.flightNet
    local o = { routes = routes(), hops = hops(), pos = pos, read = {}, knownN = 5,
                flown = function() return false end, near = function() return true end }
    local can, why = FN.Shown(MG, ORG, o)
    t:eq(can, false, "Moonglade to Orgrimmar: no flight, though both are yours and 6,200 yd apart")
    t:eq(why, "unseen", "because no flight map has shown a way between them")
    can = FN.Shown(ORG, MG, o)
    t:eq(can, false, "nor the other way")
    can, why = FN.Shown(FW, ORG, o)
    t:ok(can == true and why == "route", "Freewind Post to Orgrimmar: the flight map showed the route")
    can, why = FN.Shown(ORG, FW, o)
    t:ok(can == true and why == "route", "and back (read at the other end)")
    can, why = FN.Shown(XR, TB, o)
    t:ok(can == true and why == "chain", "the Crossroads to Thunder Bluff: over connections seen, through flight paths you have: " .. tostring(why))
    -- Everlook learned: Moonglade joins by the connections already seen.
    WHERE[EVER] = { cont = 1, wx = 6800, wy = -4600 }
    can, why = FN.Shown(MG, ORG, o)
    WHERE[EVER] = nil
    t:ok(can == true and why == "chain", "with Everlook learned, Moonglade to Orgrimmar is a flight: " .. tostring(why))
    -- A flight map read whole since you last learned a flight path, with no route: no, whatever else.
    o.read = { [ORG] = { known = 5, routes = 4, bad = 0 } }
    o.flown = function() return true end
    can, why = FN.Shown(MG, ORG, o)
    t:ok(can == false and why == "noroute", "Orgrimmar's flight map, read with these five flight paths, had no route to Moonglade: " .. tostring(why))
    t:eq(FN.Fresh({ known = 4, routes = 4, bad = 0 }, 5), false, "a reading from before you learned a flight path doesn't say no")
    t:eq(FN.Fresh({ known = 5, routes = 0, bad = 0 }, 5), false, "nor one that gave no routes at all (the list may not have been filled)")
    t:eq(FN.Fresh({ known = 5, routes = 4, bad = 1 }, 5), false, "nor one with a route that didn't add up")
    t:eq(FN.Fresh({ known = 5, routes = 4, bad = 0 }, 5), true, "a whole one does")
    o.read = {}
    can, why = FN.Shown(MG, ORG, o)
    t:ok(can == true and why == "flown", "a flight you've flown counts: " .. tostring(why))
    -- No flight map read at either end (data from before the routes were read): the old guess by nearness.
    local bare = { routes = {}, hops = {}, pos = pos, read = {}, knownN = 5, flown = function() return false end, near = function() return true end }
    can, why = FN.Shown(MG, ORG, bare)
    t:ok(can == true and why == "guess", "nothing read at either end: the guess, and it says so: " .. tostring(why))
    bare.near = function() return false end
    can, why = FN.Shown(MG, ORG, bare)
    t:ok(can == false and why == "far", "and no guess when nothing near joins them: " .. tostring(why))
    WHERE.Far = { cont = 0, wx = 0, wy = 0 }
    can, why = FN.Shown(MG, "Far", bare)
    WHERE.Far = nil
    t:ok(can == false and why == "cont", "another continent: never")
    for key in pairs({ route = 1, chain = 1, flown = 1, noroute = 1, unseen = 1, guess = 1, far = 1, cont = 1 }) do
        t:ok(type(FN.WHY[key]) == "string", "the reason '" .. key .. "' has its words")
    end
    -- A flight step the flight map doesn't offer is noticed (a problem in the diagnostics).
    t:eq(FN.Refused("fly:Moonglade>Orgrimmar, Durotar", MG, o.routes[MG]), ORG, "the step said fly Moonglade to Orgrimmar; Moonglade's map has no such route")
    t:eq(FN.Refused("fly:" .. FW .. ">" .. ORG, FW, o.routes[FW]), nil, "a flight the map offers: nothing to note")
    t:eq(FN.Refused("fly:" .. FW .. ">" .. ORG, MG, o.routes[MG]), nil, "a step from another flight master: not this map's to say")
    t:eq(FN.Refused("fly:Moonglade>Orgrimmar, Durotar", MG, {}), nil, "a map that gave no routes says nothing")
    t:eq(FN.Refused("pickup:2842", MG, o.routes[MG]), nil, "not a flight step")
    -- For the diagnostics: the flight paths nothing joins, with what their own map showed.
    o.flown = function() return false end
    local names = { XR, FW, MG, ORG, TB }
    table.sort(names)
    local alone = FN.Alone(names, function(a, b) return (FN.Shown(a, b, o)) end, o.routes, function(name) return WHERE[name] ~= nil end)
    t:eq(#alone, 1, "one flight path of yours stands alone")
    t:eq(alone[1], "Moonglade (its flight map showed routes only to Bloodvenom Post, Everlook: not yours yet)", "Moonglade, and why")
end)

ns:Register("test", "flights: N.FlightSeconds plans no flight the game hasn't shown, and the diagnostics say which count", function(t)
    local N, FN = ns.nav, ns.flightNet
    local db = ns.db
    local saved = { db.flights, db.flightRoutes, db.flightHops, db.flightRead, db.flightTimes, db.flightReach }
    local ok, err = pcall(function()
        db.flights = { [MG] = WHERE[MG], [ORG] = WHERE[ORG], [XR] = WHERE[XR], [FW] = WHERE[FW], [TB] = WHERE[TB] }
        db.flightRoutes, db.flightHops, db.flightRead, db.flightTimes = routes(), hops(), {}, {}
        -- What misled Flow: every flight map marked Moonglade "reachable" (it only meant the path is yours).
        db.flightReach = { [ORG] = { [MG] = true }, [MG] = { [ORG] = true } }
        FN.gen = FN.gen + 1
        t:eq(N.FlightSeconds(MG, ORG), nil, "Moonglade to Orgrimmar: no flight, though the flight map marked it reachable")
        t:eq(N.FlightSeconds(ORG, MG), nil, "nor back")
        t:ok(type(N.FlightSeconds(FW, ORG)) == "number", "Freewind Post to Orgrimmar: a flight")
        t:ok(type(N.FlightSeconds(XR, TB)) == "number", "the Crossroads to Thunder Bluff: a flight, by connections seen")
        local can, why = FN.CanFly(MG, ORG)
        t:ok(can == false and why == "unseen", "FN.CanFly says why: " .. tostring(why))
        local lines = table.concat(FN.Lines(), "\n")
        t:ok(lines:find("nothing joins to the rest: Moonglade", 1, true) ~= nil, "the diagnostics name Moonglade as joined to nothing: " .. lines)
        t:ok(lines:find("unseen", 1, true) ~= nil, "and count the pairs by rule")
        -- The world map: the line between them is one you can't fly, and says why.
        local MF = ns.mapFlights
        if MF and MF.Joined then
            local a, b = { name = MG, kind = "have", cont = 1 }, { name = ORG, kind = "have", cont = 1 }
            local joined, whyNot = MF.Joined(a, b)
            t:ok(joined == false and type(whyNot) == "string", "the world map: Moonglade to Orgrimmar isn't a flight of yours")
            t:eq((MF.Joined({ name = FW, kind = "have", cont = 1 }, b)), true, "Freewind Post to Orgrimmar is")
        end
    end)
    db.flights, db.flightRoutes, db.flightHops, db.flightRead, db.flightTimes, db.flightReach = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
    FN.gen = FN.gen + 1
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "crossings: a cast is weighed by the way on from where it lands, and loses when that's on foot only", function(t)
    local C, T = ns.crossings, ns.transit
    -- The step: in Orgrimmar. The hearthstone is set to Freewind Post; Teleport: Moonglade lands in Moonglade.
    local step = { cont = 1, wx = 1600, wy = -4400, map = 1454, text = "Accept: Chief Engineer Scooty" }
    local inn = { cont = 1, wx = -5400, wy = -2450, map = 1441 }
    local glade = { cont = 1, wx = 7900, wy = -2500, map = 1450 }
    local casts = { { kind = "hearth", name = "Freewind Post", land = inn }, { kind = "spell", spell = "Teleport: Moonglade", name = "Teleport: Moonglade", land = glade } }
    -- By the straight line (how it was): Moonglade is nearer, so the teleport won.
    local old = C.BestCast(casts, 1, { step })
    t:eq(old.cast.spell, "Teleport: Moonglade", "by the straight line the teleport is nearer (what went wrong)")
    -- By the way on: from the inn a flight (2,300 yd of running), from Moonglade nothing but the walk.
    local function air(a)
        if a == inn then return 2300, FW, ORG end
        return nil
    end
    local function onward(land, to) return C.Onward(land, to, nil, air, nil) end
    local best, all = C.BestCast(casts, 1, { step }, onward)
    t:eq(best.cast.kind, "hearth", "by the way on, the hearthstone wins: its inn is a flight from the step")
    t:eq(#all, 2, "both casts weighed, for the diagnostics")
    t:eq(best.on.how, "fly", "the hearthstone's way on is a flight")
    t:eq(best.target, step, "to the step it's nearest")
    local tele = all[1].cast.kind == "spell" and all[1] or all[2]
    t:eq(tele.on.how, "foot", "the teleport's way on is on foot: no flight of yours leaves Moonglade")
    t:ok(tele.yards > best.yards, "and it costs more: " .. tostring(tele.yards) .. " against " .. tostring(best.yards))
    -- A druid's ride out of Moonglade, and a flight on from where it lands: the teleport's real way on.
    local function ride(a)
        if a == glade then return { name = "Bunthen Plainswind", say = "the druids' flight to Thunder Bluff", toName = "Thunder Bluff", toNpc = 300, yards = 3900, onFrom = TB, onTo = ORG } end
        return nil
    end
    local on = C.Onward(glade, step, nil, air, ride)
    t:eq(on.how, "ride", "with the druids' flight, the way on from Moonglade is the ride")
    t:eq(on.yards, 3900, "at its cost")
    t:eq(C.ThenWords(on, T.OnwardWords), "the druids' flight to Thunder Bluff, then fly Thunder Bluff to Orgrimmar", "in words, with the flight on")
    t:eq(C.CastText(casts[2], 1, "Kalimdor", C.ThenWords(on, T.OnwardWords)),
        "Cast Teleport: Moonglade, then the druids' flight to Thunder Bluff, then fly Thunder Bluff to Orgrimmar (1 step waits in Kalimdor)", "the step says what it counts on")
    on.ride.onFrom, on.ride.onTo = nil, nil
    t:eq(C.CastText(casts[2], 1, "Kalimdor", C.ThenWords(on, T.OnwardWords)),
        "Cast Teleport: Moonglade, then the druids' flight to Thunder Bluff (1 step waits in Kalimdor)", "a step in Thunder Bluff: the ride alone")
    -- Even so the hearthstone wins here: 2,300 yd on against 3,900.
    local function onward2(land, to) return C.Onward(land, to, nil, air, ride) end
    t:eq(C.BestCast(casts, 1, { step }, onward2).cast.kind, "hearth", "the hearthstone still wins: a flight from the inn beats the ride and a flight")
    -- Without the hearthstone, the teleport by its ride beats a zeppelin that lands far off.
    t:eq(C.BestCast({ casts[2] }, 1, { step }, onward2).yards, C.CAST_YARDS + 3900, "the teleport alone: the cast and its ride")
    -- The words of the other ways on.
    t:eq(C.ThenWords(best.on, T.OnwardWords), "fly Freewind Post to Orgrimmar", "a flight on")
    t:eq(C.CastText(casts[1], 1, "Kalimdor", C.ThenWords(best.on, T.OnwardWords)), "Hearthstone to Freewind Post, then fly Freewind Post to Orgrimmar (1 step waits in Kalimdor)", "the hearthstone's step")
    t:eq(C.ThenWords({ how = "foot", yards = 6230 }), "6200 yd on foot", "a long walk on is said")
    t:eq(C.ThenWords({ how = "foot", yards = 200 }), nil, "a short one isn't")
    t:eq(C.CastText(casts[1], 2, "Kalimdor"), "Hearthstone to Freewind Post (2 steps wait in Kalimdor)", "no way on given: as before")
    t:eq(T.OnwardWords("@spell:Teleport: Moonglade", ORG), nil, "a way that starts with a cast has no flight words")
    t:eq(T.OnwardWords(FW, FW), nil, "nor one flight master alone")
    -- Leg by leg, each flight with why it counts.
    local line = C.OnwardLine(best.on, T.OnwardWords, function() return true, "the flight map showed this route" end)
    t:ok(line:find("fly Freewind Post to Orgrimmar (the flight map showed this route)", 1, true) ~= nil, "the details say why the flight counts: " .. line)
    t:ok(C.OnwardLine(tele.on):find("on foot", 1, true) ~= nil, "and when it's on foot")
    t:ok(type(C.OnwardLine(nil)) == "string", "nothing known: still a line")
    -- The walk on goes by the ways between zones when that's longer.
    local walked = C.Onward(glade, step, function() return 9000 end, nil, nil)
    t:eq(walked.yards, 9000, "the walk by the ways between zones, not the straight line")
    -- The nearest step is the nearest by the way on, among those nearest by the line.
    local nearLine = { cont = 1, wx = 7000, wy = -2500, map = 1448, text = "a step in Felwood" }
    local yd, way, target = C.NearestOn(inn, { nearLine, step }, onward)
    t:ok(target == step and yd == 2300 and way.how == "fly", "from the inn the step in Orgrimmar is nearer than its line says")
    _, way, target = C.NearestOn(inn, { nearLine, step })
    t:ok(target == step and way.how == "foot", "no way on given: the nearest by the line")
    t:eq((C.NearestOn(inn, { { cont = 0, wx = 0, wy = 0 } }, onward)), nil, "no step on that continent: none")
    t:near((C.NearestOn(inn, { step }, function() error("boom") end)), math.sqrt((inn.wx - step.wx) ^ 2 + (inn.wy - step.wy) ^ 2), 0.01, "a way on that fails: the straight line")
    -- A zeppelin's landing is priced the same way.
    local list = { { key = "z", cr = { how = "zeppelin", a = { name = "Grom'gol" }, b = { name = "Orgrimmar" } },
                     a = { cont = 0, wx = 0, wy = 0 }, b = { cont = 1, wx = 1400, wy = -4400, map = 1411 } } }
    local zep = C.Best(list, { cont = 0, wx = 100, wy = 0 }, { step }, onward)
    t:ok(zep and zep.near and zep.on and zep.on.how == "foot" and zep.target == step, "a zeppelin says its way on too")
    t:ok(pcall(C.OnwardFn), "with what you really know: it builds")
    t:ok(type(table.concat(C.Lines(), "\n")) == "string", "the diagnostics build")
end)

ns:Register("test", "rides: the druids' flight is priced with the flight on from where it lands", function(t)
    local R, T = ns.rides, ns.transit
    local npc = { map = 1450, cont = 1, wx = 7500, wy = -2200 }
    local land = { map = 1456, cont = 1, wx = -1200, wy = 0 }
    local spotOf, landOf = function() return npc end, function() return land end
    local you = { map = 1450, cont = 1, wx = 7900, wy = -2500 }
    local org = { map = 1454, cont = 1, wx = 1600, wy = -4400 }
    -- Priced as a run on from Thunder Bluff, it loses to the straight line out of Moonglade (how it was).
    t:eq((R.Way(you, org, "DRUID", "Horde", spotOf, landOf)), nil, "the run on from Thunder Bluff costs more than the line from Moonglade: no ride")
    t:eq((R.Way(you, org, "DRUID", "Horde", spotOf, landOf, false)), nil, "the same, said outright")
    -- With the flight on from Thunder Bluff, it's the way.
    local way = R.Way(you, org, "DRUID", "Horde", spotOf, landOf, function(a, b)
        if a == land and b == org then return 1600, TB, ORG end
    end)
    t:ok(way and way.name == "Bunthen Plainswind", "with the flight on, his flight is the way to Orgrimmar")
    t:ok(way and way.onFrom == TB and way.onTo == ORG and way.onward == 1600, "and it says the flight on")
    t:eq(way and way.say, "the druids' flight to Thunder Bluff", "in the words of the step")
    t:ok(way and way.yards < math.sqrt((you.wx - org.wx) ^ 2 + (you.wy - org.wy) ^ 2), "for less than the line: " .. tostring(way and way.yards))
    -- A flight on that costs more than the run changes nothing.
    local same = R.Way(you, { map = 1456, cont = 1, wx = -1100, wy = 0 }, "DRUID", "Horde", spotOf, landOf, function() return 99999, TB, ORG end)
    t:ok(same and same.onFrom == nil and same.onward == 100, "a step where it lands: the run on, no flight")
    for _, r in ipairs(R.List()) do t:ok(type(r.say) == "string" and r.say ~= "", r.name .. " has its words for a step") end
    -- The travel graph says where a way goes in and out, for those words.
    local D = { { 0, 100 }, { 100, 0 } }
    local sec, x, y = T.Through({ { i = 1, sec = 10 } }, { { i = 2, sec = 5 } }, D)
    t:ok(sec == 115 and x.i == 1 and y.i == 2, "T.Through: the seconds, and the places in and out")
    t:eq(T.OnwardWords(TB, ORG), "fly Thunder Bluff to Orgrimmar", "as words")
    t:eq(ns:Get("travelSpell", "Teleport: Moonglade").fly, nil, "Moonglade's flight master is one like any other: what the flight maps show decides")
    t:ok(T.Cost() == nil or type(T.Cost()) == "function", "the kept price builds with what you really know")
end)
