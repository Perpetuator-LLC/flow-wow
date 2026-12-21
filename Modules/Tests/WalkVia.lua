-- Self-tests for the walk through the ways between maps (Modules/Nav/Gates.lua, 26.51.25).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
-- They stand in for Flow's own functions (G.Region, G.Touching, N.SpotMap), never the game's.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- The game's map numbers for the maps in the player's report, and the ways between them their Flow had
-- learned (the diagnostics' "--- gates", 20 Dec 21:11), on Kalimdor.
local DES, STM, BAR, MUL, DUR, TN, FER, ASH, DUS, TAN, SHEN = 1443, 1442, 1413, 1412, 1411, 1441, 1444, 1440, 1445, 1446, 99001
local function learned()
    return {
        { cont = 1, wx = -2362, wy = -1534, a = MUL, b = BAR },
        { cont = 1, wx = 371, wy = -3769, a = BAR, b = DUR },
        { cont = 1, wx = -235, wy = -833, a = BAR, b = STM },
        { cont = 1, wx = 1215, wy = -3901, a = BAR, b = DUR },
        { cont = 1, wx = -3566, wy = -2502, a = BAR, b = DUS },
        { cont = 1, wx = 365, wy = 1795, a = STM, b = DES },
        { cont = 1, wx = 1333, wy = -2263, a = BAR, b = ASH },
        { cont = 1, wx = -4568, wy = -1845, a = BAR, b = TN },
        { cont = 1, wx = -6835, wy = -3756, a = TN, b = TAN },
        { cont = 1, wx = -4544, wy = -800, a = TN, b = FER },
        { cont = 1, wx = -2012, wy = 1427, a = DES, b = SHEN },
        -- and one on the other continent, which never counts here
        { cont = 0, wx = 1532, wy = 621, a = 1420, b = 1421 },
    }
end
local function touchingOf(list)
    return function(r)
        local out = {}
        for _, g in ipairs(list) do if g.a == r or g.b == r then out[#out + 1] = g end end
        return out
    end
end
local function betweenOf(list)
    return function(r1, r2)
        local out = {}
        for _, g in ipairs(list) do
            if (g.a == r1 and g.b == r2) or (g.a == r2 and g.b == r1) then out[#out + 1] = g end
        end
        return out
    end
end
-- The player in Desolace near 66, 37, and the cooking fire in Thunder Bluff the step was at (on Mulgore's map here).
local YOU = { cont = 1, wx = -923.4, wy = 1155.0, map = DES }
local FIRE = { cont = 1, wx = -1216.5, wy = -17.9, map = MUL }
local function straight(a, b) return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) end

-- "It's telling me to go cook one Brilliant Smallfish at Thunder Bluff. And it's just showing me a route like
-- I should run, through the mountains ... I can't do that."
ns:Register("test", "gates: Desolace to Mulgore on foot goes via Stonetalon and the Barrens, far longer than the straight line", function(t)
    local G = ns.gates
    local list = learned()
    local r = G.Route(YOU, FIRE, DES, MUL, betweenOf(list), touchingOf(list))
    t:ok(r ~= nil, "a way is found three maps away (it looked at most two)")
    if not r then return end
    t:eq(#r.points, 3, "through three ways between maps")
    t:ok(r.points[1] == list[6] and r.points[2] == list[3] and r.points[3] == list[1],
        "into Stonetalon, then the Barrens, then Mulgore")
    t:eq(table.concat(r.through, ","), STM .. "," .. BAR, "the maps passed: Stonetalon Mountains, the Barrens")
    t:near(r.yards, 8274, 5, "about 8,274 yd on foot")
    local direct = straight(YOU, FIRE)
    t:near(direct, 1209, 2, "where the straight line over the mountains is 1,209")
    t:ok(r.yards > direct * 5, "far above it")
    t:eq(G.Measure(r, direct), r.yards, "and that's the walk Flow counts")
    t:eq(G.ViaWords({ points = r.points, yards = r.yards, through = r.through, from = DES, to = MUL },
        function(m) return ({ [STM] = "Stonetalon Mountains", [BAR] = "The Barrens", [MUL] = "Mulgore", [DES] = "Desolace" })[m] end),
        "via Stonetalon Mountains, The Barrens into Mulgore", "the diagnostics say which way")
    -- The shortest of several: from Desolace to Feralas it's on through Thousand Needles.
    local fer = G.Route(YOU, { cont = 1, wx = -4800, wy = 200 }, DES, FER, betweenOf(list), touchingOf(list))
    t:ok(fer and #fer.points == 4 and fer.through[3] == TN, "Desolace to Feralas: via Stonetalon, the Barrens, Thousand Needles")
    t:eq(G.Route(YOU, FIRE, DES, 1999, betweenOf(list), touchingOf(list)), nil, "a map no way reaches: nothing")
    t:eq(G.Route({ cont = 0, wx = -923.4, wy = 1155.0 }, FIRE, DES, MUL, betweenOf(list), touchingOf(list)), nil,
        "ways on another continent don't count")
end)

ns:Register("test", "gates: with no chain of learned ways the walk is unknown, the long way round; the same map stays the straight line", function(t)
    local G, N = ns.gates, ns.nav
    local list = learned()
    table.remove(list, 3)   -- no way between the Barrens and Stonetalon learned
    with(G, "Region", function(m) return m end, function()
    with(G, "Touching", touchingOf(list), function()
    with(G, "Between", betweenOf(list), function()
        local via = G.Via(YOU, FIRE)
        t:ok(via and via.unknown and via.open and #via.points == 0, "two open zones Flow knows ways out of, none joined: unknown")
        local direct = straight(YOU, FIRE)
        t:eq(G.Measure(via, direct), G.UnknownWalk(direct), "counted the long way round, never the straight line")
        t:eq(N.GateWalk(direct, via), G.UnknownWalk(direct), "the arrow counts it the same (N.GateWalk)")
        t:ok(N.HowText(nil, via):find("knows no way on foot from", 1, true) ~= nil, "and says so: " .. N.HowText(nil, via))
        local words = G.ViaWords(via, function(m) return m == DES and "Desolace" or m == MUL and "Mulgore" or tostring(m) end)
        t:eq(words, "no known way on foot from Desolace to Mulgore", "the diagnostics' line")
        -- A zone Flow has never seen you walk out of: it can't say, so the straight line as before.
        t:eq(G.Via(YOU, { cont = 1, wx = 0, wy = 0, map = 1999 }), nil, "a zone with no way out learned: the straight line, as before")
        -- The same map: the straight line, or your paths when they're longer.
        local near = { cont = 1, wx = -700, wy = 1300, map = DES }
        t:eq(G.Via(YOU, near), nil, "the same map: no way between maps")
        t:near(G.Measure(G.Via(YOU, near), straight(YOU, near)), straight(YOU, near), 0.01, "the straight line")
        t:eq(N.LongerWalk(G.Measure(nil, 266), 410), 410, "or a walked path, when it's longer")
        -- The planner counts the same (G.PlanWalk).
        local walk = G.PlanWalk()
        t:eq(walk(YOU, FIRE), G.UnknownWalk(direct), "the route's order counts the long way round too")
        t:eq(walk(YOU, near), nil, "and the straight line on one map")
    end) end) end)
    -- With the way learned, everything counts the same walk through it.
    list = learned()
    with(G, "Region", function(m) return m end, function()
    with(G, "Touching", touchingOf(list), function()
    with(G, "Between", betweenOf(list), function()
        local via = G.Via(YOU, FIRE)
        t:ok(via and not via.unknown and #via.points == 3 and via.to == MUL, "with the way learned: through it")
        local yards = G.Walk(YOU, FIRE)
        t:near(yards or 0, 8274, 5, "G.Walk: the hearthstone's walk")
        t:near(N.GateWalk(straight(YOU, FIRE), via), 8274, 5, "N.GateWalk: the arrow's walk")
        t:near(G.PlanWalk()(YOU, FIRE) or 0, 8274, 5, "G.PlanWalk: the route's order")
        t:near(G.OpenWalk(YOU, FIRE, straight(YOU, FIRE)), 8274, 5, "G.OpenWalk: a leg to or from a flight master")
        t:ok(via.points[1] == list[6], "and the arrow leads to the first way, into Stonetalon (not over the mountains)")
        t:ok(N.GateText(via):find("into " .. G.Name(STM), 1, true) ~= nil, "its words name the next map: " .. N.GateText(via))
        -- A spot saved with only world yards (the cooking fire was): placed by them (N.SpotMap).
        with(N, "SpotMap", function(cont, wx, wy) if cont == 1 and wx == FIRE.wx and wy == FIRE.wy then return MUL, 0.5, 0.5 end end, function()
            local v = G.Via(YOU, { cont = 1, wx = FIRE.wx, wy = FIRE.wy })
            t:ok(v and #v.points == 3, "a step with no map of its own: placed on Mulgore's by its world yards, and walked through the ways")
        end)
        with(N, "SpotMap", function() return nil end, function()
            t:eq(G.Via(YOU, { cont = 1, wx = 300, wy = 300 }), nil, "one that can't be placed: the straight line")
        end)
    end) end) end)
end)

-- The player's numbers (the diagnostics' "--- transit", 20 Dec 21:11): hearthstone ready, set at Freewind Post.
ns:Register("test", "travel: Desolace to the fire in Thunder Bluff, with the walk through the ways between maps: the hearthstone and a flight, not a walk", function(t)
    local G, T = ns.gates, ns.transit
    local list = learned()
    local via = G.Route(YOU, FIRE, DES, MUL, betweenOf(list), touchingOf(list))
    local walkYd = G.Measure(via, straight(YOU, FIRE))
    local you = { cont = 1, wx = YOU.wx, wy = YOU.wy }
    local fire = { cont = 1, wx = FIRE.wx, wy = FIRE.wy, region = 1456 }
    local places = {
        { name = "Shadowprey Village", cont = 1, wx = -1767.6, wy = 3263.9 },
        { name = "Thunder Bluff", cont = 1, wx = -1197.2, wy = 29.7, walled = 1456 },
        { name = "Freewind Post", cont = 1, wx = -5407.0, wy = -2419.0 },
        { name = "@inn", cont = 1, wx = -5479.6, wy = -2460.4, landing = true },
    }
    local flights = { ["Freewind Post>Thunder Bluff"] = 213, ["Shadowprey Village>Thunder Bluff"] = 250 }
    local function sec(a, b) return flights[a .. ">" .. b] or flights[b .. ">" .. a] end
    local extra = T.JumpWays(places, { { to = "@inn", sec = T.CAST + T.LOAD, kind = "hearth", name = "Freewind Post", from = "you" } })
    local speed = 9.1
    local way = T.Plan(you, fire, places, speed, sec, walkYd, nil, extra)
    t:ok(way and way.kind ~= "walk" and way.to == "Thunder Bluff",
        "by the ways between maps (" .. math.floor(walkYd) .. " yd, ~" .. math.floor(walkYd / speed / 60) .. " min): " ..
        tostring(way and way.kind) .. " to " .. tostring(way and way.to))
    t:ok(way and way.sec < walkYd / speed * T.SAVES, "well under 80% of the walk")
    t:eq(T.Plan(you, fire, places, speed, sec, straight(YOU, FIRE), nil, extra), nil,
        "priced as the straight line over the mountains (1,209 yd), walking won: the bug")
end)
