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
