-- Self-tests for 26.53.25: a walk between two zones is as long as the ground you've walked (TrailWalk.lua, Gates.lua G.Chain), a
-- gate that only leads back is set aside, and the flight chosen stays while another is about as quick (Transit.lua T.Plan).
-- Same harness as Modules/Tests.lua; made-up trails on a continent of the test's own, only Flow's own functions stood in for.
--   28 Dec, to Razorfen Downs: "verify by actual walking paths, not straight lines". Freewind Post was counted 695 yd off through
--   a "way" on a plateau where the map only flips, and the ground walked is about 1,100.

local _, ns = ...

local with = ns.tests.With
local C = 98771
local NORTH, SOUTH = 1413, 1441   -- the wall between them runs along x = 0
local STEP, LAND = { cont = C, wx = 400, wy = 0, map = NORTH }, { cont = C, wx = -500, wy = 0, map = SOUTH }
local PASS, FLIP = { cont = C, wx = 0, wy = 450, a = NORTH, b = SOUTH }, { cont = C, wx = 0, wy = 0, a = NORTH, b = SOUTH }

-- A walk along these corners, a point every 6 yards ({ x, y, indoor }), and its yards.
local function walk(indoor, ...)
    local pts, len, c = {}, 0, { ... }
    for i = 1, #c - 1 do
        local ax, ay, bx, by = c[i][1], c[i][2], c[i + 1][1], c[i + 1][2]
        local d = math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
        local n = math.ceil(d / 6)
        for k = (i == 1) and 0 or 1, n do pts[#pts + 1] = { ax + (bx - ax) * k / n, ay + (by - ay) * k / n, indoor } end
        len = len + d
    end
    return pts, len
end
-- From the step by the pass to where you land, and up onto the plateau and back.
local function road() return walk(false, { 400, 0 }, { 350, 300 }, { 0, 450 }, { -400, 300 }, { -500, 0 }) end
local function plateau() return walk(false, { 350, 300 }, { 100, 0 }, { 0, 0 }, { -60, 0 }, { 0, 0 }) end
local function made(tracks, gates, allowed, pause)
    local TW, hubs = ns.trailWalk, {}
    for i, g in ipairs(gates) do hubs[i] = { wx = g.wx, wy = g.wy, a = g.a, b = g.b } end
    hubs[#hubs + 1] = { wx = LAND.wx, wy = LAND.wy, zone = SOUTH }
    return TW.Work(TW.Net(tracks, nil, allowed, nil, pause), hubs, pause)
end
local function way(w, gates, from, to)
    local G = ns.gates
    return G.Chain(G.Graph(gates, w and G.LegsOf(w) or nil), from, to, from.map, to.map)
end

ns:Register("test", "walk: along your trails when they join the two ends, longer than gate to gate (26.53.25)", function(t)
    local r, len = road()
    local w = made({ r }, { PASS })
    local straight = way(nil, { PASS }, LAND, STEP)
    local via = way(w, { PASS }, LAND, STEP)
    t:ok(straight.yards < len - 100, "gate to gate is shorter than the road")
    t:near(via and via.yards or 0, len, len * 0.04, "the road's own yards")
    t:eq(via and via.how, "trail", "said: along your trails")
    t:eq(via and via.points[1], PASS, "by the pass")
    t:near(way(w, { PASS }, STEP, LAND).yards, via.yards, 20, "and back the same")
end)

ns:Register("test", "walk: a spot where the map only flips is no way between two zones: set aside, never deleted (TW.Aside) (26.53.25)", function(t)
    local TW = ns.trailWalk
    local gates = { FLIP, PASS }
    local r, len = road()
    t:eq(way(nil, gates, LAND, STEP).points[1], FLIP, "(without your trails: through it, 900 yd)")
    local w = made({ r, (plateau()) }, gates)
    local flip = w.aside[TW.HubKey(FLIP.wx, FLIP.wy)]
    t:ok(flip and flip[SOUTH] and not flip[NORTH], "set aside on the side where your trails only lead back")
    t:eq(flip and flip[SOUTH].by, TW.HubKey(PASS.wx, PASS.wy), "back by the pass")
    t:eq(w.aside[TW.HubKey(PASS.wx, PASS.wy)], nil, "the pass stays")
    local via = way(w, gates, LAND, STEP)
    t:eq(via and via.points[1], PASS, "the walk goes by the pass")
    t:near(via and via.yards or 0, len, len * 0.04, "and is the road's")
    -- With no trail at the other end it isn't lost: the straight line and the way round.
    local far = { cont = C, wx = -900, wy = -2500, map = SOUTH }
    t:near(ns.gates.LegsOf(w)(FLIP, far, SOUTH), 2657 + flip[SOUTH].extra, 2, "no trail there: the line and the way round")
    t:near(TW.AsideYards(100, 1000), 200, 0.01, "just past it: at most twice the line")
end)

ns:Register("test", "walk: a tunnel is a way: indoors on both sides, and your trails go on from it (TW.Aside) (26.53.25)", function(t)
    local gates = { FLIP, PASS }
    local r = road()
    local tunnel, len = walk(true, { 100, 0 }, { 0, 0 }, { -100, 0 })
    local before, l1 = walk(false, { 400, 0 }, { 100, 0 })
    local after, l2 = walk(false, { -100, 0 }, { -500, 0 })
    -- (One walk: in at one end and out at the other.)
    local all = {}
    for _, part in ipairs({ before, tunnel, after }) do for _, p in ipairs(part) do all[#all + 1] = p end end
    local w = made({ r, all }, gates)
    t:eq(next(w.aside), nil, "neither is set aside")
    local via = way(w, gates, LAND, STEP)
    t:eq(via and via.points[1], FLIP, "through the tunnel")
    t:near(via and via.yards or 0, len + l1 + l2, 45, "its own yards")
    t:eq(via and via.how, "trail", "along your trails")
end)

ns:Register("test", "walk: a gate stays when nothing says it's false: no trail there, or a second road you've gone a little way (26.53.25)", function(t)
    local r = road()
    t:eq(next(made({ r }, { FLIP, PASS }).aside), nil, "no trail from it: not known, so it counts")
    -- 800 yd along the wall: a road you turned back on.
    local second = { cont = C, wx = 0, wy = -800, a = NORTH, b = SOUTH }
    local stub = walk(false, { 400, 0 }, { 200, -600 }, { 0, -800 }, { -60, -800 })
    t:eq(next(made({ r, stub }, { second, PASS }).aside), nil, "far from the pass: a road of its own")
    -- Two on one road, a few yards apart: the way by the other is no detour.
    local beside = { cont = C, wx = -14, wy = 436, a = NORTH, b = SOUTH }
    t:eq(next(made({ r }, { beside, PASS }).aside), nil, "two on one road: both stay")
end)

ns:Register("test", "walk: down a cliff isn't up it, and a stretch you've climbed is no cliff (TrailWalk.lua, Drops.lua) (26.53.25)", function(t)
    local D = ns.drops
    -- On the south side the road was only ever come down: a fall of 1.5 s at (-200, 375), towards where you land.
    local cells = D.Grid({ { -200, 375, -212, 370.5, 1.5, 1, 0 } })
    local function allowed(ax, ay, bx, by, climbed) return D.Allowed(cells, ax, ay, bx, by, climbed) end
    local r, len = road()
    local w = made({ r }, { PASS }, allowed)
    local down, up = way(w, { PASS }, STEP, LAND), way(w, { PASS }, LAND, STEP)
    t:near(down.yards, len, len * 0.04, "down: the road")
    t:eq(down.how, "trail", "along your trails")
    t:ok(up.how ~= "trail" and up.yards < down.yards, "up: no trail, so as before: " .. tostring(up.how))
    -- Walked up it once: the ramp beside the ledge.
    local back = {}
    for i = #r, 1, -1 do back[#back + 1] = r[i] end
    up = way(made({ r, back }, { PASS }, allowed), { PASS }, LAND, STEP)
    t:near(up.yards, len, len * 0.04, "climbed: the road up too")
    t:eq(up.how, "trail", "along your trails")
    t:eq(D.Allowed(D.Grid({ { 0, 0, 20, 0, 3, 1, 0 } }), 0, 0, 20, 0, true), false, "a fall that hurts is never taken")
    t:ok(D.Real({ 0, 0, 30, 0, 3 }) and not D.Real({ -4919, -1596, -5191, -2803, 3.5 }), "1,237 yd in 3.5 s is a teleport, not a cliff")
end)

ns:Register("test", "walk: no trails, or none that help: gate to gate in straight lines, as before (26.53.25)", function(t)
    local G, TW = ns.gates, ns.trailWalk
    local plain = way(nil, { PASS }, LAND, STEP)
    t:eq(next(TW.built), nil, "a self-test starts with none of yours")
    local far = walk(false, { 3000, 3000 }, { 3300, 3000 })
    for _, tracks in ipairs({ {}, { far } }) do
        local via = way(made(tracks, { PASS }), { PASS }, LAND, STEP)
        t:near(via.yards, plain.yards, 0.01, "the same yards")
        t:eq(via.how, "lines", "said")
    end
    t:ok(G.HowWords("lines"):find("straight lines", 1, true) and G.HowWords(nil) == G.HowWords("lines"), "in words: " .. G.HowWords(nil))
    t:ok(G.HowWords("part"):find("part along your trails", 1, true) ~= nil, "and part: " .. G.HowWords("part"))
end)

ns:Register("test", "walk: part of the way along a trail, and a winding trail has a limit (TW.PART, TW.Bound) (26.53.25)", function(t)
    local TW = ns.trailWalk
    -- The road ends 200 yd short of where you land.
    local r, len = walk(false, { 400, 0 }, { 200, 250 }, { 0, 450 }, { -200, 250 }, { -340, 120 })
    local via = way(made({ r }, { PASS }), { PASS }, LAND, STEP)
    t:eq(via.how, "part", "part of it")
    t:near(via.yards, len + 200, 40, "the gap straight, the rest along the trail")
    -- Round every camp of the zone.
    local wind, long = walk(false, { 400, 0 }, { 400, 900 }, { 300, 900 }, { 300, -900 }, { 200, -900 }, { 200, 900 }, { 0, 900 }, { 0, 450 })
    local w = made({ wind }, { PASS })
    local line = math.sqrt(400 ^ 2 + 450 ^ 2)
    local yards, kind = ns.gates.LegsOf(w)(STEP, PASS, NORTH)
    t:ok(long > 5000 and kind == "trail", "the only trail winds: " .. math.floor(long) .. " yd")
    t:near(yards, line * TW.WIND + TW.WIND_ADD, 1, "counted as the limit, not " .. math.floor(long))
    t:eq(TW.Bound(90, 100), 100, "never less than the straight line")
    t:eq(TW.Bound(700, 200), 700, "a short way round a hill: as walked")
end)

ns:Register("test", "walk: every part of Flow counts the walk by your trails alike: the arrow, the route, the hearthstone, a flight's landing (26.53.25)", function(t)
    local G, N, T, TW, db = ns.gates, ns.nav, ns.transit, ns.trailWalk, ns.db
    local r, len = road()
    local ends = { cont = C, wx = LAND.wx, wy = LAND.wy }
    local near = { cont = C, wx = -200, wy = 250, map = SOUTH }
    local dirty, runs, said = N.planDirty, TW.stats.runs, N.walkSaid
    N.walkSaid = {}
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function()
        with(db.nav, "gates", { FLIP, PASS }, function()
        with(db.nav.walks, C, { tracks = { { t = 1, s = "" } }, n = 0 }, function()
        with(ns.walks, "Read", function(_, fn) for _, l in ipairs({ r, (plateau()) }) do for _, p in ipairs(l) do fn(p[1], p[2], p[3]) end end end, function()
        with(db, "flights", { ["Here, South"] = ends, ["Else, North"] = { cont = C, wx = 5000, wy = 0 } }, function()
        with(N, "SpotMap", function(_, x) return x < 0 and SOUTH or NORTH end, function()
        with(N, "TrailsOn", function() return false end, function()
        with(ns.legs or {}, "On", function() return false end, function()
            G.Forget()
            local before = G.Walk(LAND, STEP)
            t:near(before, 900, 1, "before they're worked out: gate to gate")
            t:eq(TW.wanted and TW.wanted[C], true, "and asked for")
            T.stays = { spot = { from = "Here", to = "There" } }
            TW.BuildNow(C)
            t:eq(next(T.stays), nil, "a flight chosen on straight lines doesn't stay")
            T.stays.spot = { from = "Here", to = "There" }
            TW.BuildNow(C)
            t:ok(T.stays.spot ~= nil, "worked out again: one chosen since does")
            t:near(G.Walk(LAND, STEP), len, 45, "the road")
            local yards, kind = G.Estimate(LAND, STEP)
            t:eq(yards, G.Walk(LAND, STEP), "the estimate, the same as the hearthstone's walk")
            t:ok(kind:find("by the ways between zones, along your trails", 1, true) ~= nil, "says what it is: " .. kind)
            t:eq((N.WalkEstimate(LAND, STEP, "a test")), yards, "the arrow and the flight step")
            t:eq(G.PlanWalk()(LAND, STEP), yards, "the route's order")
            t:eq(T.OnFoot(ends, STEP, 900), yards, "on from where a flight lands (a place with no map)")
            t:near(N.WalkBetween(LAND, STEP, 900), yards, 0.01, "the walk between two spots")
            -- In one zone: from the flight master along your trails, between two other spots the straight line.
            local other = { cont = C, wx = -30, wy = 420, map = SOUTH }
            local line = math.sqrt(470 ^ 2 + 420 ^ 2)
            t:ok(G.OpenWalk(ends, other, line) >= line and G.Estimate(LAND, other) == G.OpenWalk(ends, other, line), "from the flight master, alike")
            t:eq(G.PlanWalk()(near, other), nil, "two steps in one zone: the straight line, as ever")
            -- A stand-in's gates know nothing of your trails.
            with(G, "Touching", function() return { PASS } end, function()
                t:near(G.Walk(LAND, STEP), way(nil, { PASS }, LAND, STEP).yards, 0.01, "other gates: straight lines")
            end)
        end) end) end) end) end) end) end) end)
    end)
    N.planDirty, TW.stats.runs, N.walkSaid = dirty, runs, said
    G.Forget()
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "walk: worked out a little a frame, the same as at once; and when again (TrailWalk.lua) (26.53.25)", function(t)
    local TW, W = ns.trailWalk, ns.walks
    local r = road()
    local once, frames, w = made({ r, (plateau()) }, { FLIP, PASS }), 0, nil
    local co = coroutine.create(function() w = made({ r, (plateau()) }, { FLIP, PASS }, nil, coroutine.yield) end)
    while coroutine.status(co) ~= "dead" and frames < 5000 do
        local ok, err = coroutine.resume(co)
        if not ok then t:ok(false, tostring(err)) break end
        frames = frames + 1
    end
    t:ok(frames > 5 and w ~= nil, frames .. " steps")
    local same = w and w.n == once.n
    for k, list in pairs(once.to) do for a, d in pairs(list) do if not w or w.to[k][a] ~= d then same = false end end end
    t:ok(same, "the same yards")
    -- A walk read point by point is the walk.
    local s = W.Start(10, 20, true) .. W.Step(5, -3) .. W.INDOOR .. W.Step(-44, 44) .. W.Step(1, 0)
    local got = {}
    W.Read(s, function(x, y, i) got[#got + 1] = x .. "," .. y .. "," .. tostring(i) end)
    local want = {}
    for i, p in ipairs(W.Decode(s)) do want[i] = p[1] .. "," .. p[2] .. "," .. tostring(p[3]) end
    t:eq(table.concat(got, " "), table.concat(want, " "), "W.Read reads what W.Decode does")
    W.Read("nonsense", function() got = nil end)
    t:ok(got ~= nil, "and nothing from nonsense")
    t:eq(TW.Stale(nil, 1, 0, 0), true, "nothing yet: worked out")
    local kept = { hubsOf = 1005, kept = 100, at = 50 }
    t:eq(TW.Stale(kept, 1005, 100 + TW.AGAIN_POINTS, 60), false, "a long walk since, but only just worked out")
    t:eq(TW.Stale(kept, 1005, 100 + TW.AGAIN_POINTS, 50 + TW.AGAIN_SECS), true, "ten minutes on")
    t:eq(TW.Stale(kept, 1005, 110, 5000), false, "hardly walked since")
    t:eq(TW.Stale(kept, 2005, 100, 60), true, "a gate learned: now")
end)

ns:Register("test", "transit: two flights about as quick: the one chosen stays, and the log names the other with its time (T.Plan, T.OtherFlight) (26.53.25)", function(t)
    local T = ns.transit
    local you, step = { cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 10000, wy = 0 }
    -- (To each of two landings, then on foot: 7 yd a second and 10 are 1,400 yd and 700.)
    local places = { { name = "Home", cont = 1, wx = 10, wy = 0 }, { name = "Near", cont = 1, wx = 9300, wy = 0 }, { name = "Far", cont = 1, wx = 8600, wy = 0 } }
    local secs = { Near = 300, Far = 215 }
    local function plan(speed, stay)
        local way = T.Plan(you, step, places, speed, function(a, b) return a == "Home" and secs[b] or nil end, nil, nil, nil, nil, stay)
        return way and way.to, way, T.lastBest
    end
    local best, walkSec = T.lastBest, T.lastWalkSec
    local ok, err = pcall(function()
        local to, way, said = plan(7)
        t:eq(to, "Near", "on foot: 400 s against 415")
        t:eq(said.other and said.other.to, "Far", "the other is known")
        t:near(said.other and said.other.sec or 0, 416.4, 1, "with its time")
        t:eq(plan(10), "Far", "mounted: 355 s against 370")
        local stays, kept, saidKept = plan(10, { from = "Home", to = "Near" })
        t:eq(stays, "Near", "but Near was chosen: 4% isn't worth turning round for")
        t:near(kept.sec, 371, 1.5, "with its own time")
        t:eq(kept.hops[#kept.hops - 1].b, "Near", "and its own way")
        t:ok(saidKept.kept and saidKept.other.to == "Far", "the quicker one is named")
        secs.Far = 150
        t:eq(plan(10, { from = "Home", to = "Near" }), "Far", "80 s quicker: that one")
        t:eq(plan(10, { from = "Elsewhere", to = "Near" }), "Far", "a flight from another flight master isn't kept")
        local line = T.ChoiceLine(700, said, 0.8, nil, true, "the arrow")
        t:ok(line:find("the next best flight: to Far, 416 s", 1, true) ~= nil, "the log: " .. line)
        t:ok(T.ChoiceLine(700, saidKept, 0.8, nil, true):find("stays", 1, true) ~= nil, "and that it stays")
        t:ok(way and #way.hops == 3, "walk, fly, walk")
        t:ok(T.NoteAgain({ key = "k", walkSec = 100, at = 0, to = "Far" }, "k", 100, 60, "Near"), "another flight for the same step: logged")
        t:ok(not T.NoteAgain({ key = "k", walkSec = 100, at = 0, to = "Far" }, "k", 100, 60, "Far"), "the same: not again")
    end)
    T.lastBest, T.lastWalkSec = best, walkSec
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)
