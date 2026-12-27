-- Self-tests for 26.52.21: one walk estimate for every caller (Gates.lua G.Estimate, Nav.lua N.WalkEstimate).
-- Same harness as Modules/Tests.lua; only Flow's own functions are stood in for (G.Region, G.Touching,
-- G.Between, N.SpotMap), never the game's, and what a test touches is put back.
--   23 Dec 23:54, a druid at Thunder Bluff's flight master, the step Braug Dimspirit in Stonetalon, 2,697 yd
--   off in a straight line: the arrow's "walk or fly" read 22m 50s (3 x 2,697 + 1,500 yd: Thunder Bluff's way
--   down not learned), the flight step's a minute later 6m 25s (the straight line). Flow had learned the pass
--   from Mulgore into Stonetalon, so the walk is that way and the lift: about 2,713 yd and G.CITY_EXIT.

local _, ns = ...

local with = ns.tests.With

local TB, MUL, STM, BAR = 1456, 1412, 1442, 1413
-- The ways learned (the diagnostics' "--- gates" of 23 Dec 23:59), on a continent given.
local function learned(cont)
    return {
        { cont = cont, wx = -253, wy = -72, a = MUL, b = STM },
        { cont = cont, wx = -2362, wy = -1534, a = MUL, b = BAR },
        { cont = cont, wx = -235, wy = -833, a = BAR, b = STM },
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
local function you(cont) return { cont = cont, wx = -1197.2, wy = 29.7, map = TB } end        -- Thunder Bluff's flight master
local function braug(cont) return { cont = cont, wx = 1428.9, wy = -602.2, map = STM } end    -- Braug Dimspirit, Sun Rock Retreat
local function straight(a, b) return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) end
local function withWays(cont, fn)
    local G = ns.gates
    local list = learned(cont)
    with(G, "Region", function(m) return m end, function()
    with(G, "Touching", touchingOf(list), function()
    with(G, "Between", betweenOf(list), function()
    with(G, "CityWalked", function() return false end, function()   -- (26.52.50: your own trails would answer)
        fn(G, ns.nav)
    end) end) end) end)
end

ns:Register("test", "walk: from Thunder Bluff's flight master into Stonetalon, every caller counts one walk: the ways learned and the lift (G.Estimate) (26.52.21)", function(t)
    local saidBefore = {}
    for k, v in pairs(ns.nav.walkSaid or {}) do saidBefore[k] = v end
    local ok, err = pcall(withWays, 1, function(G, N)
        local a, b = you(1), braug(1)
        local line = straight(a, b)
        t:near(line, 2701, 3, "2,701 yd in a straight line")
        local via = G.Via(a, b)
        t:ok(via and via.unknown and via.yards and via.yards > line, "the way down isn't learned; the rest is, by the pass into Stonetalon")
        local yards, kind = G.Estimate(a, b)
        t:near(yards or 0, via and via.yards + G.CITY_EXIT or 0, 1, "the walk: the ways learned and the lift")
        t:ok(kind and kind:find("isn't learned", 1, true) ~= nil, "and it says so: " .. tostring(kind))
        t:ok(yards and yards > line, "never the bare straight line out of a city")
        t:ok(yards and yards < G.UnknownWalk(line) / 2, "nor three times it and more (22m 50s): " .. tostring(yards))
        -- Every caller, the same yards.
        local arrow, _, how = N.WalkEstimate(a, b, "the arrow")
        local step = N.WalkEstimate(a, b, "the flight step")
        t:eq(arrow, yards, "the arrow")
        t:eq(step, yards, "the flight step, the same")
        t:eq(G.PlanWalk()(a, b), yards, "the route's order, the same")
        t:eq((G.Walk(a, b)), yards, "the hearthstone's walk, the same")
        t:eq(N.GateWalk(line, via), yards, "N.GateWalk, the same")
        t:ok(how and how:find("the arrow: ", 1, true) and how:find("isn't learned", 1, true), "the log's words name who and what kind: " .. tostring(how))
        -- The flight (5m 54s) still beats that walk.
        t:ok(354 < (yards / 7) * ns.transit.SAVES, "the flight to Sun Rock Retreat is still the way")
        -- A step Flow can't place on a map, from inside the city: the long way round, never the line.
        with(N, "SpotMap", function() return nil end, function()
            local y2, k2 = G.Estimate(a, { cont = 1, wx = b.wx, wy = b.wy })
            t:eq(y2, G.UnknownWalk(line), "a spot with no map, from a city: the long way round")
            t:ok(k2 and k2:find("can't place", 1, true) ~= nil, "and said: " .. tostring(k2))
        end)
        -- In the city: the straight line.
        local y3, k3 = G.Estimate(a, { cont = 1, wx = a.wx + 100, wy = a.wy, map = TB })
        t:near(y3 or 0, 100, 0.01, "in the city: the straight line")
        t:ok(k3 and k3:find("one zone or city", 1, true) ~= nil, "said: " .. tostring(k3))
        -- Two open zones and no way out of one ever learned: the straight line, as before, and said.
        local _, k4 = G.Estimate({ cont = 1, wx = 0, wy = 0, map = 1999 }, b)
        t:ok(k4 and k4:find("no way out of one learned", 1, true) ~= nil, "said: " .. tostring(k4))
    end)
    ns.nav.walkSaid = saidBefore
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "walk: a network that changes between two looks gives the same walk (the trails tidied, the ways' graph made again) (26.52.21)", function(t)
    local N, G = ns.nav, ns.gates
    local C = 98772   -- (a continent of the test's own)
    local all = ns.db.nav.graphs
    local ver, why, told = N.graphVersion[C], N.netWhy[C], N.fullTold[C]
    local saidBefore = {}
    for k, v in pairs(N.walkSaid or {}) do saidBefore[k] = v end
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function()
        with(ns.perf, "Idle", function() end, function()
            withWays(C, function()
                local a, b = you(C), braug(C)
                all[C] = { x = { a.wx, a.wx + 1 }, y = { a.wy, a.wy }, adj = { { 2 }, { 1 } } }
                N._ForgetGrid(C)
                local first, _, how1 = N.WalkEstimate(a, b, "the arrow")
                -- The trails are tidied (23:54:21: "joined walked tracks on continent 1: 5812 points -> 5400").
                local st = N.ConvergeInPlace(C, 16)
                t:eq(st and st.outcome, "room", "the network changed")
                local second, _, how2 = N.WalkEstimate(a, b, "the flight step")
                t:eq(second, first, "the same walk after the tidy")
                -- The ways' graph made again (G.Forget, as after a way is learned).
                G.Forget()
                local third = N.WalkEstimate(a, b, "the arrow")
                t:eq(third, first, "the same walk after the ways' graph is made again")
                t:ok(how1 and how2 and how1:gsub("^[^:]*: ", "") == how2:gsub("^[^:]*: ", ""), "the same kind, whoever asks")
            end)
        end) end)
    end)
    all[C] = nil
    N._ForgetGrid(C)
    N.graphVersion[C], N.netWhy[C], N.fullTold[C] = ver, why, told
    N.walkSaid = saidBefore
    G.Forget()
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "walk: the walk-or-fly line says what the walk was and who asked, and again when it changes (T.NoteAgain) (26.52.21)", function(t)
    local T = ns.transit
    local line = T.ChoiceLine(459, { kind = "fly", from = "Thunder Bluff, Mulgore", to = "Sun Rock Retreat, Stonetalon Mountains", sec = 354 },
        0.8, nil, true, "the arrow: the city's way out isn't learned, 3213 yd (straight 2697)")
    t:ok(line:find("[the walk: the arrow: the city's way out isn't learned, 3213 yd (straight 2697)]", 1, true) ~= nil, "the kind, on the line: " .. line)
    t:ok(T.ChoiceLine(20, nil, 0.8, nil, false):find("[the walk", 1, true) == nil, "nothing said: nothing added")
    -- (26.52.86) On the flight master's spot, but for the rounding: "/flow transit builds" failed there, and only there.
    for _, sec in ipairs({ 0, 1e-12, 1e-6, 0.3 }) do
        local ok, said = t:runs("a walk of " .. sec .. " s", T.ChoiceLine, sec, { kind = "fly", from = "A", to = "B", sec = 181 }, 0.8, nil, false)
        t:ok(ok and #(said:match("%((%d+)%% of the walk") or "a number too long") <= 5, "a share the game can write: " .. tostring(said))
    end
    t:ok(T.NoteAgain(nil, "a", 100, 0), "a first look: logged")
    t:ok(T.NoteAgain({ key = "a", walkSec = 100, at = 0 }, "b", 100, 1), "another spot: logged")
    t:ok(not T.NoteAgain({ key = "a", walkSec = 1370, at = 0 }, "a", 1300, 60), "the same spot, about the same walk: not again")
    t:ok(T.NoteAgain({ key = "a", walkSec = 1370, at = 0 }, "a", 385, 60), "the same spot, a walk a quarter shorter or more: logged again")
    t:ok(not T.NoteAgain({ key = "a", walkSec = 1370, at = 0 }, "a", 385, 2), "but not within T.WALK_NOTE_SECS of the last")
end)
