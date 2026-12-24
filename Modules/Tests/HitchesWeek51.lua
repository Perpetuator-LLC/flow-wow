-- Self-tests for the hitches of 20 Dec 2026 (the diagnostics of 21:56 on 26.51.27; 26.51.29 and after):
--   arrow + minimap (2/s)        "the way: the rest" 52 ms, once a session -> the trail network isn't thinned
--                                                                             again at the first look after a reload
--   world map (walked paths)     200 ms and more                          -> (26.51.30) the joins sorted as numbers,
--                                                                             the lines drawn a slice a frame
--   route: order steps           50 ms and more                           -> (26.51.31) the walk by the gates
--                                                                             kept between plans; the distances timed
--   gather: skillplan            55 ms                                    -> (26.51.32) one profession a frame
-- Same harness as Modules/Tests.lua; anything they touch is put back.

local _, ns = ...

local TEST_CONT = "test:hitches51"   -- (a continent of the tests' own in the saved trails, taken out after)

local clock = debugprofilestop or function() return 0 end

ns:Register("test", "hitches: the trail network isn't thinned at the first look after a reload, and its grid finds the same points (26.51.29)", function(t)
    local N = ns.nav
    t:ok(N and N._graph and N._ForgetGrid and N.GridKey, "the grid is there to test")
    if not (N and N._graph and N._ForgetGrid and N.GridKey) then return end
    -- Number keys: unique around zero and far out, both signs.
    local seen, clash = {}, false
    for cx = -3, 3 do
        for cy = -3, 3 do
            for _, far in ipairs({ 0, 400, -400 }) do
                local k = N.GridKey(cx + far, cy - far)
                if seen[k] then clash = true end
                seen[k] = true
            end
        end
    end
    t:ok(not clash, "every square has a key of its own")
    -- A nearly full network on a straight line (every middle point could be thinned): looked at as after a
    -- reload, it keeps every point (the tidy thins, a slice a frame; a look doesn't).
    local all = ns.db.nav.graphs
    local n = 5000
    local g = { x = {}, y = {}, adj = {}, indoor = { [7] = true } }
    for i = 1, n do
        g.x[i], g.y[i] = i * 6, -300
        g.adj[i] = {}
        if i > 1 then g.adj[i][#g.adj[i] + 1] = i - 1 end
        if i < n then g.adj[i][#g.adj[i] + 1] = i + 1 end
    end
    local old = all[TEST_CONT]
    local ok, err = pcall(function()
        all[TEST_CONT] = g
        N._ForgetGrid(TEST_CONT)
        local t0 = clock()
        local g2 = N._graph(TEST_CONT)
        local ms = clock() - t0
        t:eq(#g2.x, n, "no point thinned away at the look")
        t:ok(ms < 40, string.format("the grid of %d points made in %.1f ms (under 40)", n, ms))
        -- The same answers as looking at every point: the indoor point 7 (at 42, -300) is found from 20 yd
        -- away, and nothing from 100 yd off the line.
        t:eq(N:Inside(TEST_CONT, 42, -280), true, "an indoor point found through the grid")
        t:eq(N:Inside(TEST_CONT, 42, -400), false, "nothing within 35 yd: not inside")
        t:eq(N:Inside(TEST_CONT, 60, -300), false, "an outdoor point found: not inside")
        -- Negative squares: a point at -6, -300 (left of zero) is found too.
        g.x[1] = -6
        N._ForgetGrid(TEST_CONT)
        g.indoor[1] = true
        t:eq(N:Inside(TEST_CONT, -10, -305), true, "a point in a square left of zero is found")
    end)
    all[TEST_CONT] = old
    N._ForgetGrid(TEST_CONT)
    if not ok then error(err, 0) end
end)

ns:Register("test", "hitches: the map's walked joins sort as numbers to the same list, and a draw goes a slice a frame (26.51.30)", function(t)
    local P = ns.mapPaths
    t:ok(P and P.Joins and P._JoinsSlow and P.DrawSlice, "the parts are there")
    if not (P and P.Joins and P._JoinsSlow and P.DrawSlice) then return end
    -- A network of 600 points, each joined to the next and (every 7th) to one further on, walked unevenly.
    local g = { x = {}, y = {}, adj = {}, w = {} }
    local n = 600
    for i = 1, n do
        g.x[i], g.y[i], g.adj[i] = i, 0, {}
        g.w[i] = (i * 37) % 11 + 1
    end
    local function join(a, b) table.insert(g.adj[a], b); table.insert(g.adj[b], a) end
    for i = 1, n - 1 do join(i, i + 1) end
    for i = 7, n - 20, 7 do join(i, i + 13) end
    local function same(a, b)
        if #a ~= #b then return false end
        for i = 1, #a do
            if a[i][1] ~= b[i][1] or a[i][2] ~= b[i][2] or a[i][3] ~= b[i][3] then return false end
        end
        return true
    end
    t:ok(same(P.Joins(g), P._JoinsSlow(g)), "the same joins in the same order as the comparison sort")
    t:ok(same(P.Joins(g, 50), P._JoinsSlow(g, 50)), "and the same first 50")
    t:eq(#P.Joins(g, 50), 50, "at most so many")
    g.w[3] = 2.5
    t:ok(same(P.Joins(g), P._JoinsSlow(g)), "a walk that isn't a whole number: the comparison sort, the same answer")
    g.w = nil
    t:ok(same(P.Joins(g), P._JoinsSlow(g)), "no walks kept: each counts once")
    -- The draw, on stand-in lines and a clock that moves 0.1 ms each look: a slice stops at its budget.
    local calls = { ends = 0, made = 0 }
    local function make()
        calls.made = calls.made + 1
        return { SetThickness = function() end, SetColorTexture = function() end, Show = function() end,
                 SetStartPoint = function() calls.ends = calls.ends + 1 end, SetEndPoint = function() end }
    end
    local now = 0
    local function clock() now = now + 0.1 return now end
    local pr = { x = {}, y = {} }
    for i = 1, n do pr.x[i], pr.y[i] = i / n, 0.5 end
    pr.x[n] = 5   -- (one point off the map: a join with both ends off isn't drawn; this one has one end on)
    local joins = P.Joins({ x = g.x, y = g.y, adj = g.adj })
    local function newJob() return { joins = joins, i = 1, n = 0, pr = pr, c = "canvas", w = 1000, h = 800, scale = 1, col = { 1, 1, 1 } } end
    local pool, job, slices, done, drawn = {}, newJob(), 0, false, 0
    while not done and slices < 1000 do
        slices = slices + 1
        done, drawn = P.DrawSlice(job, pool, make, 0.5, clock)
    end
    t:ok(slices > 1, "spread over " .. slices .. " slices")
    t:eq(drawn, #joins, "every join drawn in the end")
    t:eq(calls.made, #joins, "a line made for each")
    local all, allDone = P.DrawSlice(newJob(), {}, make, math.huge, clock)
    t:ok(all, "one long slice draws them all")
    t:eq(allDone, drawn, "as many lines as the slices drew")
    -- Drawn again over the same lines, nothing moved: no line is told its ends again.
    local before = calls.ends
    local again = newJob()
    repeat local d = P.DrawSlice(again, pool, make, math.huge, clock) until d
    t:eq(calls.ends - before, 0, "a redraw with nothing moved sets no line's ends")
    -- The canvas grew: every line is placed again.
    local bigger = newJob()
    bigger.w = 1200
    repeat local d = P.DrawSlice(bigger, pool, make, math.huge, clock) until d
    t:eq(calls.ends - before, drawn, "another size: every line placed again")
end)

ns:Register("test", "hitches: the planner's walks between maps are kept between plans until a way is learned, with the same answers (26.51.31)", function(t)
    local G, PL = ns.gates, ns.planner
    t:ok(G and G.PlanWalk and G._WalkYards and G.WalkKeptGood and PL and PL.FarParts, "the parts are there")
    if not (G and G.PlanWalk and G._WalkYards and G.WalkKeptGood and PL and PL.FarParts) then return end
    -- Stand-in ways (as the gates tests do): region = map; one way between maps 1 and 2 at 100, 0.
    local gate = { cont = 1, wx = 100, wy = 0, a = 1, b = 2 }
    local function touching(r) return (r == 1 or r == 2) and { gate } or {} end
    local function between(a, b) return ((a == 1 and b == 2) or (a == 2 and b == 1)) and { gate } or nil end
    local here = { cont = 1, wx = 0, wy = 300, map = 1 }
    local there = { cont = 1, wx = 200, wy = 300, map = 2 }
    local oldR, oldT, oldB = G.Region, G.Touching, G.Between
    local ok, err = pcall(function()
        G.Region, G.Touching, G.Between = function(m) return m end, touching, between
        local fresh = G._WalkYards(here, there)
        t:ok(type(fresh) == "number" and fresh > 200, "the walk goes by the way between maps: " .. tostring(fresh))
        local st = G.walkStats
        local worked = st.worked
        t:near(G.PlanWalk()(here, there) or 0, fresh, 0.01, "the planner's answer is the same")
        t:eq(st.worked, worked + 1, "worked out once")
        t:near(G.PlanWalk()(here, there) or 0, fresh, 0.01, "asked again by the next plan")
        t:eq(st.worked, worked + 1, "kept: not worked out again")
        -- A spot that moved: worked out again.
        there.wx = 260
        t:near(G.PlanWalk()(here, there) or 0, G._WalkYards(here, there), 0.01, "a spot that moved: its own walk")
        t:eq(st.worked, worked + 2, "worked out again")
        -- (26.52.10) The same places in new tables, as the next gather of the route makes them: kept.
        local here2 = { cont = 1, wx = 0, wy = 300, map = 1 }
        local there2 = { cont = 1, wx = 260, wy = 300, map = 2 }
        t:near(G.PlanWalk()(here2, there2) or 0, G._WalkYards(here, there), 0.01, "the same places in new tables: the same walk")
        t:eq(st.worked, worked + 2, "kept by place: not worked out again (it was 7,314 of 7,891 on 26.52.4)")
        t:ok(G.PlaceKey(here2) == G.PlaceKey(here) and G.PlaceKey(here2) ~= G.PlaceKey(there2), "a place's key: the same place, the same key")
        t:ok(G.PlaceKey({ cont = 1, wx = 0, wy = 300, map = 3 }) ~= G.PlaceKey(here), "another map: another key")
        -- A way learned or forgotten (G.Forget): worked out again.
        G.Forget()
        G.PlanWalk()(here, there)
        t:eq(st.worked, worked + 3, "after G.Forget: worked out again")
        -- Other ways read through another function (a test's stand-in): its own answer.
        G.Touching, G.Between = function() return {} end, function() return nil end
        t:eq(G.PlanWalk()(here, there), G._WalkYards(here, there) or nil, "other ways: the answer they give")
        t:eq(st.worked, worked + 4, "not the one kept for the old ways")
    end)
    G.Region, G.Touching, G.Between = oldR, oldT, oldB
    G.Forget()
    if not ok then error(err, 0) end
    -- The distances' time, as parts of the planner's row, each plan's own.
    local got = {}
    local ms = { all = 5, walk = 2, air = 1, legs = 0 }
    PL.FarParts(ms, function(row, part, v) got[#got + 1] = { row = row, part = part, ms = v } end, "row")
    t:eq(#got, 3, "the parts with time in them: in all, the walk, the flights")
    t:eq(got[1] and got[1].part, PL.FAR_PARTS.all, "in all first")
    t:eq(ms.all + ms.walk + ms.air, 0, "and counted from nothing again for the next plan")
end)

ns:Register("test", "hitches: the skill plan gathers a profession a frame, to the same steps; the XP-bonus food is asked of the game once an item (26.51.32)", function(t)
    local SP, N, XB = ns.skillPlan, ns.nav, ns.xpBonus
    t:ok(SP and SP.Slices and N and N.SliceStep and N.AddFound, "the parts are there")
    if not (SP and SP.Slices and N and N.SliceStep and N.AddFound) then return end
    -- Pure: the start in a frame of its own, then a profession a frame, the end with the last one.
    local did = {}
    local function begin() did[#did + 1] = "begin" return {}, { { prof = "A", t = 1 }, { prof = "B", t = 2 } } end
    local function one(prof, _, out) did[#did + 1] = prof; out[#out + 1] = { key = prof } end
    local function finish(out) did[#did + 1] = "end" return out end
    local step = SP.Slices(begin, one, finish)
    t:eq(step(), false, "the start: not done")
    t:eq(step(), false, "the first profession: not done")
    local done, steps = step()
    t:eq(done, true, "the last profession, and the end: done")
    t:eq(table.concat(did, ","), "begin,A,B,end", "each piece once, in order")
    t:eq(steps and #steps, 2, "every profession's steps")
    local none = SP.Slices(function() return {}, {} end, one, finish)
    local d0, s0 = none()
    t:ok(d0 == true and type(s0) == "table" and #s0 == 0, "nothing to raise: done at once")
    -- The real skill plan: its steps a piece at a time are the steps of the whole gathering.
    local def = ns:Get("navGoal", "skillplan")
    t:ok(def and type(def.slices) == "function", "the skill plan gathers in pieces")
    if def and def.collect and def.slices then
        local whole = def.collect() or {}
        local st, n, okAll, found = def.slices(), 0, true, nil
        local fin = false
        while not fin and n < 50 do
            n = n + 1
            local ok, d, f = pcall(st)
            if not ok then okAll = false break end
            fin, found = d, f
        end
        t:ok(okAll and fin, "the pieces run to the end (" .. n .. " frames)")
        local a, b = {}, {}
        for _, g in ipairs(whole) do a[#a + 1] = tostring(g.key) end
        for _, g in ipairs(found or {}) do b[#b + 1] = tostring(g.key) end
        table.sort(a); table.sort(b)
        t:eq(table.concat(b, "|"), table.concat(a, "|"), "the same steps as gathered whole")
    end
    -- The route's side: a piece timed on the source's row; the steps added with their source.
    local list = {}
    local ok, d, f = N.SliceStep("test: hitches51", function() return true, { { key = "s1", text = "a" } } end)
    t:ok(ok and d == true and f and #f == 1, "a piece runs and says done")
    N.AddFound("test: hitches51", ok, f, list)
    t:ok(#list == 1 and list[1].provider == "test: hitches51", "its steps added, tagged with the source")
    local bad = N.SliceStep("test: hitches51", function() error("boom") end)
    t:eq(bad, false, "a piece that fails says so (the route ends that source)")
    ns.perf.stats["gather: test: hitches51"] = nil
    -- The XP-bonus food: the game asked once an item.
    if XB and XB._IsFood then
        local a0 = XB.foodAsked
        XB._IsFood(4536)   -- (Shiny Red Apple)
        local a1 = XB.foodAsked
        t:ok(a1 - a0 <= 1, "asked at most once")
        XB._IsFood(4536)
        t:eq(XB.foodAsked, a1, "asked again: the kept answer")
    end
end)
