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
