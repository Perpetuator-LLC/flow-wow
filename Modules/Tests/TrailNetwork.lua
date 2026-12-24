-- Self-tests for 26.52.16: a trail the arrow keeps while its network changes under it. Same harness as
-- Modules/Tests.lua; only Flow's own functions are stood in for, and what a test touches is put back.
--   23 Dec 23:36: the tidy joined Kalimdor's walked tracks, 5,713 points -> 5,638, while the arrow kept a
--   trail numbered for the old points: "Nav.lua:32: attempt to perform arithmetic on local 'bx' (a nil
--   value)" x3, from the arrow's "off the path?" look at a point past the end of the new network.
--   -> N.NetworkChanged (the one place a network says it changed) and N.RouteStale (a trail knows the
--   network it was made on).

local _, ns = ...

local with = ns.tests.With

-- A straight line of n points, 10 yd apart along y = 0, each joined to the next.
local function line(n)
    local g = { x = {}, y = {}, adj = {} }
    for i = 1, n do
        g.x[i], g.y[i], g.adj[i] = (i - 1) * 10, 0, {}
        if i > 1 then table.insert(g.adj[i], i - 1); table.insert(g.adj[i - 1], i) end
    end
    return g
end

ns:Register("test", "trails: a trail is dropped when its network changes, told or not (N.RouteStale) (26.52.16)", function(t)
    local N = ns.nav
    local g = line(3)
    local r = { goalKey = "k", cont = 7, nodes = { 1, 2, 3 }, idx = 1, gen = 3, xs = g.x }
    t:ok(not N.RouteStale(r, "k", 7, g, 3), "the same network: kept")
    local s, why = N.RouteStale(r, "k", 7, g, 4)
    t:ok(s and why == "network", "the network said it changed: dropped")
    s, why = N.RouteStale(r, "k", 7, line(2), 3)
    t:ok(s and why == "network", "the network replaced without a word: dropped all the same")
    s, why = N.RouteStale(r, "j", 7, g, 3)
    t:ok(s and why == "step", "another step: a new trail")
    s, why = N.RouteStale(r, "k", 8, g, 3)
    t:ok(s and why == "continent", "another continent: a new trail")
    s, why = N.RouteStale(nil, "k", 7, g, 3)
    t:ok(s and why == "none", "no trail kept")
    t:ok(not N.RouteStale({ goalKey = "k", cont = 7, nodes = {}, idx = 1, xs = g.x }, "k", 7, g, nil),
        "no change since the reload on either side: kept")
end)

ns:Register("test", "trails: a kept trail and a network that changed under it gives a fresh way, no error (N.NetworkChanged) (26.52.16)", function(t)
    local N = ns.nav
    t:ok(N.NetworkChanged and N._steerTo and N._Route, "the pieces are there")
    if not (N.NetworkChanged and N._steerTo and N._Route) then return end
    local all = ns.db.nav.graphs
    local C = 98771   -- (a continent of the test's own)
    local kept, ver, why0, paths = N._Route(), N.graphVersion[C], N.netWhy[C], ns.db.nav.arrowPaths
    local logs = {}
    local ok, err = pcall(function()
        with(ns, "Log", function(_, _, text) logs[#logs + 1] = tostring(text) end, function()
            ns.db.nav.arrowPaths = true
            local long = line(40)   -- x 0 to 390
            all[C] = long
            N._ForgetGrid(C)
            local function trail()
                local r = { goalKey = "test:stale", cont = C, nodes = {}, idx = 35,
                            gen = N.graphVersion[C] or 0, xs = all[C].x }
                for i = 1, 40 do r.nodes[i] = i end
                return r
            end
            -- Told (the tidy, a thinning, /flow nav forget): the trail goes with the old numbers, and says so.
            local old = trail()
            N._Route(true, old)
            N.NetworkChanged(C, "tidy: 40 points -> 20")
            t:ok(N._Route() == nil, "a change told drops the trail")
            t:eq(N.netWhy[C], "tidy: 40 points -> 20", "and what changed it is kept")
            local said = false
            for _, l in ipairs(logs) do if l:find("dropped", 1, true) and l:find("tidy: 40 points", 1, true) then said = true end end
            t:ok(said, "the log says which change dropped it")
            -- Untold: a shorter network in its place. The arrow stands by old point 35, past the new end (20).
            old = trail()
            N._Route(true, old)
            local short = line(20)   -- x 0 to 190
            all[C] = short
            N._ForgetGrid(C)
            local p, pt = { cont = C, wx = 345, wy = 0 }, { cont = C, wx = 0, wy = 0 }
            local okS, x, y = pcall(N._steerTo, p, pt, 345, "test:stale", false)
            t:ok(okS, "no error: " .. tostring(okS or x))
            t:ok(okS and type(x) == "number" and type(y) == "number", "a way to lead along")
            local r = N._Route()
            t:ok(r ~= old, "the old trail isn't followed")
            t:ok(r == nil or (r.xs == short.x and (r.nodes[r.idx] or 0) <= #short.x), "a new one numbers the new points")
            said = false
            for _, l in ipairs(logs) do if l:find("replaced unannounced", 1, true) then said = true end end
            t:ok(said, "the log says the network was replaced without a word")
        end)
    end)
    all[C] = nil
    N._ForgetGrid(C)
    N._Route(true, kept)
    N.graphVersion[C], N.netWhy[C], ns.db.nav.arrowPaths = ver, why0, paths
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)
