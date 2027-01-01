-- Self-tests for 26.53.225: which trails are water, and what a way costs you now (Nav/Water.lua, Nav.lua N.EdgeCost).

local _, ns = ...
local with = ns.tests.With
local C = 98774   -- (a continent of the tests' own)

-- fn with this network on the tests' continent, and at these speeds (yards a second)
local function on(g, trip, swim, fn)
    local N, WA = ns.nav, ns.water
    with(ns.db.nav, "graphs", { [C] = g }, function() with(N, "noPath", nil, function()
        with(N, "TripSpeed", function() return trip end, function() with(WA, "Speed", function() return swim end, function()
            N._ForgetGrid(C)
            fn(N, WA)
        end) end)
    end) end)
    N._ForgetGrid(C)
end
-- A walk in steps of 3 yards along y = 8, from x0 to x1, in the water or not.
local function go(WA, st, x0, x1, swim)
    for x = x0, x1, x1 > x0 and 3 or -3 do
        local k, what = WA.Look(st, C, x, 8, swim)
        if what then WA.Learn(C, k, what) end
    end
end
local function count(set) local n = 0 for _ in pairs(set or {}) do n = n + 1 end return n end
-- Two ways from 1 (0, 0) to 2 (300, 0): straight, half of it water, and round by y = 150, all dry (about 387 yd).
local function twoWays()
    local g = { x = { 0, 300 }, y = { 0, 0 }, adj = { {}, {} }, w = {} }
    local function way(pts)
        local a = 1
        for _, q in ipairs(pts) do
            local n = #g.x + 1
            g.x[n], g.y[n], g.adj[n] = q[1], q[2], { a }
            table.insert(g.adj[a], n)
            a = n
        end
        table.insert(g.adj[a], 2); table.insert(g.adj[2], a)
        return a
    end
    local low, high = {}, {}
    for x = 30, 270, 30 do low[#low + 1] = { x, 0 } end
    for x = 30, 270, 30 do high[#high + 1] = { x, 122 - math.abs(x - 150) * 122 / 150 } end
    way(low); way(high)
    g.water = {}
    for x = 72, 232, 16 do g.water[ns.water.Square(x, 1)] = true end
    return g
end
local function dips(g, path) for _, n in ipairs(path) do if g.y[n] > 40 then return false end end return true end

ns:Register("test", "swims: ground you swim through is water, and dry once you've gone over it on your feet", function(t)
    on({ x = {}, y = {}, adj = {} }, 7, 4.7, function(_, WA)
        local st, g = {}, ns.db.nav.graphs[C]
        go(WA, st, 0, 60, false)
        t:eq(g.water, nil, "a walk: nothing kept")
        go(WA, st, 63, 200, true)
        local wet = count(g.water)
        t:ok(wet >= 7 and wet <= 9, "a swim of 137 yd: some 8 squares of 16 yd: " .. wet)
        t:ok(WA.For(C) ~= nil, "a search asks about them")
        t:near(WA.Share(g.water, 100, 8, 130, 8, 30), 1, 0.001, "a stretch in the middle is water")
        t:near(WA.Share(g.water, 10, 8, 40, 8, 30), 0, 0.001, "one before it isn't")
        t:eq(WA.Near(WA.For(C), 5000, 8), nil, "far away nothing is looked up")
        go(WA, {}, 200, 0, false)
        t:eq(count(g.water), 0, "back over it on a bridge: dry")
        t:eq(WA.For(C), nil, "and nothing to ask")
        local k, what = WA.Look({ cont = C, x = 0, y = 8, k = WA.Square(0, 8), wet = 0, dry = 15 }, C, 900, 8, true)
        t:ok(k == nil and what == nil, "a teleport: no ground between")
    end)
end)

ns:Register("test", "swims: in the air or dead nothing is learned, and your speed in the water is", function(t)
    on({ x = {}, y = {}, adj = {} }, 7, 4.7, function(_, WA)
        ns.db.nav.swimSpeed = nil
        local now = 100
        local function swim(how)
            with(ns.going, "stand", how, function()
                for x = 0, 200, 3.5 do now = now + 0.5; WA.Track({ cont = C, wx = x, wy = 8 }, now) end
            end)
        end
        swim({ swimming = true, flying = true, speed = 7 })
        t:eq(ns.db.nav.graphs[C].water, nil, "over the water on wings: nothing")
        if ns.InFight() or UnitIsDeadOrGhost("player") then return end
        swim({ swimming = true, speed = 7.1 })
        t:ok(count(ns.db.nav.graphs[C].water) > 8, "swum: water")
        local v = WA.SpeedOf(ns.db.nav.swimSpeed)
        t:ok(v > 6.5 and v < 7.1, "Aquatic Form: nearly its speed after 200 yd: " .. v)
    end)
    local WA = ns.water
    t:eq(WA.SpeedOf(nil), WA.SWIM, "no swim yet: the game's usual")
    t:eq(WA.Swim({}, true, 2.5, 1), nil, "paddling backwards says nothing")
    t:eq(WA.Swim({}, true, 4.7, 1), nil, "nor does a splash")
end)

ns:Register("test", "swims: what a stretch costs on foot, on a mount and for a druid in the water", function(t)
    local N, WA = ns.nav, ns.water
    t:near(N.EdgeCost(30, nil, 1, WA.WeightOf(7, 4.7)), 44.7, 0.1, "on foot: 30 yd of water are 45 of ground")
    t:near(N.EdgeCost(30, nil, 1, WA.WeightOf(11.2, 4.7)), 71.5, 0.1, "on a mount: 71")
    t:near(N.EdgeCost(30, nil, 1, WA.WeightOf(7, 7.1)), 29.6, 0.1, "a druid in Aquatic Form, on foot before: the same")
    t:near(N.EdgeCost(30, nil, 0.5, 2), 45, 0.001, "half of it water")
    t:eq(N.EdgeCost(30, 30 / 7, 0, 2), 30, "an old time on foot: a road is a road to a rider")
    t:eq(N.EdgeCost(30, 30 / 11.2), 30, "and no cheaper for having been ridden")
    t:near(N.EdgeCost(30, 30 / 3.5), 60, 0.001, "ground that took twice as long on foot stays dearer")
    t:near(N.EdgeCost(30, 30 / 3.5, 1, 2), 60, 0.001, "but a swim isn't counted slow twice")
    -- What's kept of a stretch now: the yards you ran, standing left out.
    t:eq(N.RanOn(10, 11, 11, 0.5), 15.5, "half a second on a mount")
    t:eq(N.RanOn(10, 0, 0, 1.5), 10, "standing: nothing")
    t:eq(N.RanOn(10, 7, 7, 30), nil, "a loading screen: not known")
    t:eq(N.RanOn(nil, 7, 7, 1), nil, "not known stays so")
end)

ns:Register("test", "swims: of two ways the quicker one for you now, by swim or round", function(t)
    local g = twoWays()
    on(g, 7, 7.1, function(N)
        local path, yards, _, cost = N._astar(C, 1, 2)
        t:ok(path and dips(g, path), "a druid on foot swims as fast: straight through")
        t:near(yards, 300, 0.5, "300 yd")
        t:ok(cost <= 300, "and it costs no more")
    end)
    on(g, 11.2, 4.7, function(N, WA)
        local path, yards, _, cost = N._astar(C, 1, 2)
        t:ok(path and not dips(g, path), "on a mount: round it")
        t:near(yards, 387, 2, "the longer way")
        t:near(cost, yards, 0.001, "all dry")
        t:eq(WA.Ahead(C, g, path), nil, "no swim to speak of")
        local first, other = WA.Ways(C, 1, 2)
        t:ok(first and other and first.cost < other.cost, "the diagnostics have both, the best first")
        t:ok(other and other.swim > 150 and first.swim == 0, "and the other's swim")
        t:near(N.WayCost(C, path), cost, 0.001, "a way's cost is the search's")
        local w, yd = N.PathYards({ cont = C, wx = 90, wy = 0 }, { cont = C, wx = 210, wy = 0 })
        t:ok(w and w > yd, "what weighs a walk counts the swim: " .. tostring(w) .. " for " .. tostring(yd))
        local swimming = N._astar(C, 5, 7)
        local ahead = WA.Ahead(C, g, swimming)
        t:ok(ahead and ahead[1] >= 50 and ahead[#swimming] == 0, "the swim still to come, less with each point")
        t:eq(WA.Words(203), ", a swim: 200 yd", "the arrow's line says it")
        t:eq(WA.Words(WA.TELL - 1), "", "a ford isn't worth a word")
        t:eq(WA.Words(nil), "", "nor no water")
    end)
end)

ns:Register("test", "swims: water stays water when trails are thinned, joined, forgotten and tidied", function(t)
    local g = { x = {}, y = {}, adj = {}, w = {}, water = {} }
    for i = 1, 20 do
        g.x[i], g.y[i], g.w[i], g.adj[i] = (i - 1) * 15, 8, 2, {}
        if i > 1 then table.insert(g.adj[i - 1], i); table.insert(g.adj[i], i - 1) end
    end
    for x = 72, 232, 16 do g.water[ns.water.Square(x, 8)] = true end
    on(g, 14, 7, function(N, WA)
        local _, yards, _, cost = N._astar(C, 1, 20)
        t:ok(cost > yards + 150, "176 yd of it a swim")
        t:ok(N.ThinInPlace(g, C) > 5, "thinned")
        N._ForgetGrid(C)
        local _, _, _, after = N._astar(C, N.NearestPoint(C, 0, 8, 10), (N.NearestPoint(C, 285, 8, 10)))
        t:near(after, cost, 20, "thinned: the same cost")
        N.ConvergeInPlace(C, 20)
        N._ForgetGrid(C)
        local a, b = N.NearestPoint(C, 0, 8, 40), N.NearestPoint(C, 285, 8, 40)
        local path, yd, _, joined = N._astar(C, a, b)
        t:ok(path and joined > yd + 120, "joined: still a swim")
        t:ok(WA.NetWords(C, g):find("water 1%d%d of ") ~= nil, "the diagnostics say how much: " .. WA.NetWords(C, g))
        local net = ns.trailWalk.Net({ { { 90, 8 }, { 120, 8 } } }, nil, nil, nil, nil, WA.Weigher(C))
        t:near(net.out[1][2], 60, 0.001, "walks between zones count it too, kept walks with it")
    end)
end)

ns:Register("test", "swims: the way you're on stays unless the other is clearly quicker, whatever you do this moment", function(t)
    local g = twoWays()
    local function best(trip, swim, kept)
        local through
        on(g, trip, swim, function(N)
            with(N, "kept", nil, function()
                local lean
                if kept then N.KeepWay("s", C, g, kept); lean = N.KeptWay("s", C, 0, 0) end
                through = dips(g, (N._astar(C, 1, 2, nil, lean)))
            end)
        end)
        return through
    end
    local low, high = { 1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 2 }, { 1, 12, 13, 14, 15, 16, 17, 18, 19, 20, 2 }
    -- 176 yd of water: the two are equal at about 1.5.
    t:eq(best(7, 4.9), true, "a little quicker through the water")
    t:eq(best(7, 4.3), false, "a little quicker round")
    t:eq(best(7, 4.9, high), false, "going round already: round, though it's a little longer")
    t:eq(best(7, 4.3, low), true, "swimming already: on through")
    t:eq(best(14, 4.7, low), false, "clearly quicker round: round")
    on(g, 7, 4.9, function(N)
        N.KeepWay("s", C, g, low)
        t:ok(N.KeptWay("s", C, 150, 60) ~= nil, "a little off it: still on it")
        t:eq(N.KeptWay("s", C, 150, 400), nil, "far from it: you chose otherwise")
        t:eq(N.KeptWay("other", C, 150, 0), nil, "another step starts afresh")
        -- Mounted or not, in the water or not: the same numbers.
        local w = ns.water.Weight()
        for _, how in ipairs({ { mounted = true, speed = 11.2 }, { swimming = true, speed = 4.7 }, { speed = 0 } }) do
            with(ns.going, "stand", how, function() t:eq(ns.water.Weight(), w, "your usual speeds, not this moment's") end)
        end
        -- The arrow's own search goes by it too.
        with(ns.planJob, "On", function() return false end, function()
            N.KeepWay("s", C, g, high)
            local L = N.LookForTrail("s", C, 1, 2, 0, { wx = 300, wy = 0 }, false, N.KeptWay("s", C, 0, 0))
            t:ok(L.got and L.got[1] and not dips(g, L.got[1]), "the arrow: round already, so round")
            L = N.LookForTrail("s", C, 1, 2, 0, { wx = 300, wy = 0 }, true, nil)
            t:ok(L.got and L.got[1] and dips(g, L.got[1]), "and with nothing kept, the quicker one")
        end)
        N.kept = nil
    end)
end)
