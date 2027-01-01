-------------------------------------------------------------------------------
-- Flow - Nav/PathClean.lua
-- Walked trails made into clean paths, in game (0.35.634).
--
-- "What I'm looking at in Mulgore looks like chicken scratch ... I would
-- expect us to erode, or whatever that is, ... to create the walkways, to
-- actually connect the paths and determine the paths through them. And then,
-- just because they connect doesn't really mean we want that path. We want
-- the optimal paths between things."
--
-- What tools\path-lab.ps1 showed offline, here on the trails Flow keeps (the
-- trail network and the walks kept from 0.35.630, outdoors), one continent
-- at a time, a little each frame so it never stutters:
--   1. thicken: each track becomes a band PC.RADIUS yards each side on a grid
--      of PC.CELL yards, so tracks walked side by side are one road;
--   2. fill: holes in a road under PC.HOLE square yards are filled;
--   3. thin: the roads are worn down to their middle line (Zhang-Suen);
--   4. graph: the middle lines become joins between forks and ends;
--   5. prune: dead ends under PC.SPUR yards go (a wander off to a mob);
--   6. simplify: each join keeps only the bends that matter (within PC.SIMPLE yd);
--   7. keep: a join is "kept" when it's on the shortest way between two
--      places Flow knows (your steps, the NPCs it has learned, flight
--      masters) within PC.PAIR yards of each other, or walked PC.BUSY times.
-- The result (ns.db.nav.clean[continent]) is drawn on the world map
-- (MapPaths.lua): kept joins bright, the rest faint. It's made again when the
-- trails change enough (a tidy, PC.REDO new walked points). The trails
-- themselves are never changed by it, so a better recipe can be tried later.
-------------------------------------------------------------------------------

local _, ns = ...
local PC = {}
ns.pathClean = PC

PC.CELL = 4          -- yards a grid cell (0.35.641: was 5; finer, less blocky)
PC.RADIUS = 8        -- yards each side of a track (0.35.641: was 10, which joined tracks 20 yd apart)
PC.HOLE = 2500       -- square yards: smaller holes in a road are filled
PC.SPUR = 20         -- yards: shorter dead ends go (0.35.641: was 30, which took real side paths)
PC.SMOOTH = 2        -- rounds of corner cutting on each join (0.35.641: "can we have smooth continuous paths?")
PC.SIMPLE = 2.5      -- yards: a bend nearer the straight line than this goes (the grid's steps are under it)
PC.REACH = 80        -- yards: a place this near a path is on it
PC.PAIR = 1500       -- yards: places this near each other are joined by their shortest way
PC.BUSY = 6          -- walked this often: kept, places or not
PC.REDO = 300        -- new walked points before a continent is made again
PC.BUDGET = 3        -- milliseconds a frame

local floor, sqrt, max, min, abs = math.floor, math.sqrt, math.max, math.min, math.abs
local OFF, ROW = 4096, 8192
local function key(i, j) return (i + OFF) * ROW + (j + OFF) end
local function ij(k) return floor(k / ROW) - OFF, k % ROW - OFF end

-- A yield now and then while running as a background job (never in tests).
local clock = debugprofilestop or function() return 0 end
local started = 0
local count = 0
local function pause()
    count = count + 1
    if count % 400 ~= 0 then return end
    if coroutine.running() and clock() - started > (PC.share or PC.BUDGET) then
        coroutine.yield()
        started = clock()
    end
end
PC._SetStart = function() started = clock() end

-- The eight around a cell, in turn (for the crossing count).
local RING = { { -1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 }, { 1, 0 }, { 1, -1 }, { 0, -1 }, { -1, -1 } }

-------------------------------------------------------------------------------
-- The recipe (pure: segments and places in, joins out)
--   segs: { { ax, ay, bx, by, w } } in world yards; places: { { x, y } }
--   -> { edges = { { pts = { x1, y1, x2, y2, ... }, w, len, keep } }, stats }
-------------------------------------------------------------------------------
function PC.Build(segs, places, o)
    o = o or {}
    local C, R = o.cell or PC.CELL, o.radius or PC.RADIUS
    local spur, simple, reach = o.spur or PC.SPUR, o.simple or PC.SIMPLE, o.reach or PC.REACH
    local pairMax, busy = o.pair or PC.PAIR, o.busy or PC.BUSY
    local st = { segs = #segs }
    -- 1. thicken
    local band = {}   -- [cell] = most walked
    local r = math.ceil(R / C)
    local disk = {}
    for di = -r, r do for dj = -r, r do if di * di + dj * dj <= r * r then disk[#disk + 1] = { di, dj } end end end
    for _, s in ipairs(segs) do
        local ax, ay, bx, by, w = s[1], s[2], s[3], s[4], s[5] or 1
        local len = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local n = max(1, floor(len / (C * 0.5)))
        for k = 0, n do
            local t = k / n
            local ci, cj = floor((ax + (bx - ax) * t) / C), floor((ay + (by - ay) * t) / C)
            for _, d in ipairs(disk) do
                local q = key(ci + d[1], cj + d[2])
                if (band[q] or 0) < w then band[q] = w end
            end
            pause()
        end
    end
    local nBand = 0
    for _ in pairs(band) do nBand = nBand + 1 end
    st.band = nBand
    -- 2. fill small holes: a patch of ground the road goes all round. (0.35.638: a patch that runs
    -- into ground already found open is open too: each look stopped at the size limit, and the next
    -- one, started beside it, saw only the unlooked-at cells and took open ground for a hole.)
    local limit = floor((o.hole or PC.HOLE) / (C * C))
    local seen, outside, filled = {}, {}, 0
    local cells = {}
    for q in pairs(band) do cells[#cells + 1] = q end
    local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
    for _, q in ipairs(cells) do
        local qi, qj = ij(q)
        for _, d in ipairs(SIDES) do
            local s0 = key(qi + d[1], qj + d[2])
            if not band[s0] and not seen[s0] then
                local comp, stack, hole = {}, { s0 }, true
                seen[s0] = true
                while #stack > 0 and hole do
                    local u = table.remove(stack)
                    comp[#comp + 1] = u
                    if #comp > limit then hole = false end
                    local ui, uj = ij(u)
                    for _, e in ipairs(SIDES) do
                        local v = key(ui + e[1], uj + e[2])
                        if not band[v] then
                            if outside[v] then hole = false
                            elseif not seen[v] then seen[v] = true; stack[#stack + 1] = v end
                        end
                    end
                    pause()
                end
                if hole then
                    for _, u in ipairs(comp) do band[u] = 1; filled = filled + 1 end
                else
                    for _, u in ipairs(comp) do outside[u] = true end
                    for _, u in ipairs(stack) do outside[u] = true end
                end
            end
        end
    end
    st.filled = filled
    -- 3. thin to the middle line (Zhang-Suen; only cells next to a change are looked at again)
    local function on(i, j) return band[key(i, j)] and 1 or 0 end
    local cand = {}
    for q in pairs(band) do cand[#cand + 1] = q end
    local rounds = 0
    while #cand > 0 and rounds < 200 do
        rounds = rounds + 1
        local touched = {}
        for pass = 0, 1 do
            local del = {}
            for _, q in ipairs(cand) do
                if band[q] then
                    local i, j = ij(q)
                    local p2, p3, p4, p5 = on(i - 1, j), on(i - 1, j + 1), on(i, j + 1), on(i + 1, j + 1)
                    local p6, p7, p8, p9 = on(i + 1, j), on(i + 1, j - 1), on(i, j - 1), on(i - 1, j - 1)
                    local B = p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9
                    if B >= 2 and B <= 6 then
                        local A = ((p2 == 0 and p3 == 1) and 1 or 0) + ((p3 == 0 and p4 == 1) and 1 or 0) + ((p4 == 0 and p5 == 1) and 1 or 0)
                            + ((p5 == 0 and p6 == 1) and 1 or 0) + ((p6 == 0 and p7 == 1) and 1 or 0) + ((p7 == 0 and p8 == 1) and 1 or 0)
                            + ((p8 == 0 and p9 == 1) and 1 or 0) + ((p9 == 0 and p2 == 1) and 1 or 0)
                        if A == 1 then
                            local ok
                            if pass == 0 then ok = p2 * p4 * p6 == 0 and p4 * p6 * p8 == 0
                            else ok = p2 * p4 * p8 == 0 and p2 * p6 * p8 == 0 end
                            if ok then del[#del + 1] = q end
                        end
                    end
                end
                pause()
            end
            for _, q in ipairs(del) do
                band[q] = nil
                local i, j = ij(q)
                for _, d in ipairs(RING) do
                    local v = key(i + d[1], j + d[2])
                    if band[v] then touched[v] = true end
                end
            end
        end
        cand = {}
        for q in pairs(touched) do if band[q] then cand[#cand + 1] = q end end
    end
    local skel = band
    local nSkel = 0
    for _ in pairs(skel) do nSkel = nSkel + 1 end
    st.middle = nSkel
    -- 4. the graph: forks and ends (a crossing count other than 2), touching ones as one
    local function nbrs(q)
        local i, j = ij(q)
        local out = {}
        for _, d in ipairs(RING) do
            local v = key(i + d[1], j + d[2])
            if skel[v] then out[#out + 1] = v end
        end
        return out
    end
    local function crossings(q)
        local i, j = ij(q)
        local n = 0
        for k = 1, 8 do
            local a, b = RING[k], RING[k % 8 + 1]
            if not skel[key(i + a[1], j + a[2])] and skel[key(i + b[1], j + b[2])] then n = n + 1 end
        end
        return n
    end
    local isNode, nodeOf, nodes = {}, {}, {}
    for q in pairs(skel) do if crossings(q) ~= 2 then isNode[q] = true end; pause() end
    for q in pairs(isNode) do
        if not nodeOf[q] then
            local id = #nodes + 1
            nodes[id] = q
            nodeOf[q] = id
            local stack = { q }
            while #stack > 0 do
                local u = table.remove(stack)
                for _, v in ipairs(nbrs(u)) do
                    if isNode[v] and not nodeOf[v] then nodeOf[v] = id; stack[#stack + 1] = v end
                end
            end
        end
    end
    local function stepLen(a, b)
        local ai, aj = ij(a)
        local bi, bj = ij(b)
        return (abs(ai - bi) + abs(aj - bj) == 2) and C * 1.4142 or C
    end
    local edges, visited, direct = {}, {}, {}
    local nodeCells = {}
    for q in pairs(nodeOf) do nodeCells[#nodeCells + 1] = q end
    local function traceFrom(q)
        local from = nodeOf[q]
        for _, n0 in ipairs(nbrs(q)) do
            if isNode[n0] then
                local to = nodeOf[n0]
                if to ~= from then
                    local kk = min(from, to) .. ":" .. max(from, to)
                    if not direct[kk] then
                        direct[kk] = true
                        edges[#edges + 1] = { a = from, b = to, cells = { q, n0 }, len = stepLen(q, n0), w = skel[n0] or 1 }
                    end
                end
            elseif not visited[n0] then
                local path, prev, cur = { q, n0 }, q, n0
                visited[n0] = true
                local len, wsum, to = stepLen(q, n0), skel[n0] or 1, nil
                while true do
                    local nextC, nodeNext
                    for _, v in ipairs(nbrs(cur)) do
                        if v ~= prev then
                            if isNode[v] then
                                if nodeOf[v] ~= from or #path > 3 then nodeNext = v end
                            elseif not visited[v] and not nextC then nextC = v end
                        end
                    end
                    if nodeNext then
                        path[#path + 1] = nodeNext
                        len = len + stepLen(cur, nodeNext)
                        to = nodeOf[nodeNext]
                        break
                    end
                    if not nextC then break end
                    visited[nextC] = true
                    path[#path + 1] = nextC
                    len = len + stepLen(cur, nextC)
                    wsum = wsum + (skel[nextC] or 1)
                    prev, cur = cur, nextC
                    pause()
                end
                if not to then
                    to = #nodes + 1
                    nodes[to] = cur
                    nodeOf[cur] = to
                end
                edges[#edges + 1] = { a = from, b = to, cells = path, len = len, w = wsum / max(1, #path - 1) }
            end
        end
    end
    for _, q in ipairs(nodeCells) do traceFrom(q) end
    -- A ring with no fork on it (round a lake): a start of its own, so it isn't lost.
    for q in pairs(skel) do
        if not isNode[q] and not visited[q] then
            isNode[q] = true
            nodes[#nodes + 1] = q
            nodeOf[q] = #nodes
            traceFrom(q)
        end
    end
    st.forks, st.joins = #nodes, #edges
    -- 5. prune short dead ends, a few rounds
    local deg = {}
    local function recount()
        for k = 1, #nodes do deg[k] = 0 end
        for _, e in ipairs(edges) do
            if not e.gone then deg[e.a] = deg[e.a] + 1; deg[e.b] = deg[e.b] + 1 end
        end
    end
    local pruned = 0
    for _ = 1, 4 do
        recount()
        local any = false
        for _, e in ipairs(edges) do
            if not e.gone and e.len < spur and (deg[e.a] == 1 or deg[e.b] == 1) and not (deg[e.a] == 1 and deg[e.b] == 1 and e.a ~= e.b and e.len >= spur) then
                e.gone, pruned, any = true, pruned + 1, true
            end
        end
        if not any then break end
    end
    st.pruned = pruned
    -- 6. the middle of each cell, and only the bends that matter
    local function centre(q)
        local i, j = ij(q)
        return (i + 0.5) * C, (j + 0.5) * C
    end
    for _, e in ipairs(edges) do
        if not e.gone then
            local xs, ys = {}, {}
            for n, q in ipairs(e.cells) do xs[n], ys[n] = centre(q) end
            local keepIdx = PC.Simplify(xs, ys, simple)
            local sx, sy = {}, {}
            for _, n in ipairs(keepIdx) do sx[#sx + 1] = xs[n]; sy[#sy + 1] = ys[n] end
            sx, sy = PC.Smooth(sx, sy, o.smooth or PC.SMOOTH)
            local pts = {}
            for n = 1, #sx do pts[#pts + 1] = floor(sx[n] * 10 + 0.5) / 10; pts[#pts + 1] = floor(sy[n] * 10 + 0.5) / 10 end
            e.pts = pts
        end
        e.cells = nil
        pause()
    end
    -- 7. keep: the shortest ways between places near each other, and busy joins
    recount()
    local adj = {}
    for k = 1, #nodes do adj[k] = {} end
    for idx, e in ipairs(edges) do
        if not e.gone then adj[e.a][#adj[e.a] + 1] = idx; adj[e.b][#adj[e.b] + 1] = idx end
    end
    local nodeX, nodeY = {}, {}
    for k, q in ipairs(nodes) do nodeX[k], nodeY[k] = centre(q) end
    -- (Places onto the nearest fork or end within reach; a grid of forks to look in.)
    local G = 100
    local grid = {}
    for k = 1, #nodes do
        if deg[k] > 0 then
            local gk = floor(nodeX[k] / G) .. ":" .. floor(nodeY[k] / G)
            grid[gk] = grid[gk] or {}
            table.insert(grid[gk], k)
        end
    end
    local placeNode, onRoad = {}, 0
    for _, p in ipairs(places or {}) do
        local gx, gy = floor(p[1] / G), floor(p[2] / G)
        local best, bestD
        for a = gx - 1, gx + 1 do
            for b = gy - 1, gy + 1 do
                for _, k in ipairs(grid[a .. ":" .. b] or {}) do
                    local d = sqrt((nodeX[k] - p[1]) ^ 2 + (nodeY[k] - p[2]) ^ 2)
                    if d <= reach and (not bestD or d < bestD) then best, bestD = k, d end
                end
            end
        end
        if best and not placeNode[best] then placeNode[best] = true; onRoad = onRoad + 1 end
    end
    st.places, st.onRoad = #(places or {}), onRoad
    local function cost(e) return e.len * (1 - 0.25 * min(1, math.log(max(1, e.w)) / math.log(10))) end
    local srcs = {}
    for k in pairs(placeNode) do srcs[#srcs + 1] = k end
    for _, src in ipairs(srcs) do
        -- Dijkstra (a small binary heap), out to the places within reach of this one.
        local dist, via = { [src] = 0 }, {}
        local heap = { { 0, src } }
        local function push(d, v)
            heap[#heap + 1] = { d, v }
            local c = #heap
            while c > 1 do
                local p = floor(c / 2)
                if heap[p][1] <= heap[c][1] then break end
                heap[p], heap[c] = heap[c], heap[p]
                c = p
            end
        end
        local function pop()
            local top = heap[1]
            local last = table.remove(heap)
            if #heap > 0 then
                heap[1] = last
                local c = 1
                while true do
                    local l, rr, m = c * 2, c * 2 + 1, c
                    if heap[l] and heap[l][1] < heap[m][1] then m = l end
                    if heap[rr] and heap[rr][1] < heap[m][1] then m = rr end
                    if m == c then break end
                    heap[m], heap[c] = heap[c], heap[m]
                    c = m
                end
            end
            return top
        end
        local limitCost = pairMax * 1.6
        while #heap > 0 do
            local top = pop()
            local d, u = top[1], top[2]
            if d <= (dist[u] or math.huge) and d <= limitCost then
                for _, idx in ipairs(adj[u]) do
                    local e = edges[idx]
                    local v = (e.a == u) and e.b or e.a
                    local nd = d + cost(e)
                    if nd < (dist[v] or math.huge) then dist[v] = nd; via[v] = idx; push(nd, v) end
                end
            end
            pause()
        end
        for _, dst in ipairs(srcs) do
            if dst ~= src and dist[dst] and sqrt((nodeX[dst] - nodeX[src]) ^ 2 + (nodeY[dst] - nodeY[src]) ^ 2) <= pairMax then
                local v, guard = dst, 0
                while v ~= src and via[v] and guard < 100000 do
                    local e = edges[via[v]]
                    e.keep = true
                    v = (e.a == v) and e.b or e.a
                    guard = guard + 1
                end
            end
        end
    end
    local out, keptLen, allLen = {}, 0, 0
    for _, e in ipairs(edges) do
        if not e.gone and e.pts and #e.pts >= 4 then
            if e.w >= busy then e.keep = true end
            out[#out + 1] = { pts = e.pts, w = floor(e.w * 10 + 0.5) / 10, len = floor(e.len + 0.5), keep = e.keep or nil }
            allLen = allLen + e.len
            if e.keep then keptLen = keptLen + e.len end
        end
    end
    st.left, st.yards, st.kept = #out, floor(allLen), floor(keptLen)
    return { edges = out, stats = st }
end

-- (0.35.641) Pure: a line with its corners cut (Chaikin), `rounds` times; the ends stay where they are,
-- so joins still meet at their forks. "Too blocky - can we have smooth continuous paths?"
-- xs, ys -> xs, ys
function PC.Smooth(xs, ys, rounds)
    for _ = 1, rounds or 0 do
        local n = #xs
        if n < 3 then return xs, ys end
        local nx, ny = { xs[1] }, { ys[1] }
        for i = 1, n - 1 do
            local ax, ay, bx, by = xs[i], ys[i], xs[i + 1], ys[i + 1]
            if i > 1 then nx[#nx + 1], ny[#ny + 1] = 0.75 * ax + 0.25 * bx, 0.75 * ay + 0.25 * by end
            if i < n - 1 then nx[#nx + 1], ny[#ny + 1] = 0.25 * ax + 0.75 * bx, 0.25 * ay + 0.75 * by end
        end
        nx[#nx + 1], ny[#ny + 1] = xs[n], ys[n]
        xs, ys = nx, ny
    end
    return xs, ys
end

-- Pure: which points of a line to keep (Ramer-Douglas-Peucker), the ends always. -> { index }
function PC.Simplify(xs, ys, tol)
    local n = #xs
    if n <= 2 then
        local all = {}
        for i = 1, n do all[i] = i end
        return all
    end
    local keep = { [1] = true, [n] = true }
    local stack = { { 1, n } }
    while #stack > 0 do
        local seg = table.remove(stack)
        local a, b = seg[1], seg[2]
        local ax, ay, bx, by = xs[a], ys[a], xs[b], ys[b]
        local len = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local far, at = 0, nil
        for i = a + 1, b - 1 do
            local d
            if len == 0 then d = sqrt((xs[i] - ax) ^ 2 + (ys[i] - ay) ^ 2)
            else d = abs((bx - ax) * (ay - ys[i]) - (ax - xs[i]) * (by - ay)) / len end
            if d > far then far, at = d, i end
        end
        if at and far > tol then
            keep[at] = true
            stack[#stack + 1] = { a, at }
            stack[#stack + 1] = { at, b }
        end
    end
    local out = {}
    for i = 1, n do if keep[i] then out[#out + 1] = i end end
    return out
end

-------------------------------------------------------------------------------
-- What goes in: the continent's trails (outdoors) and the places Flow knows
-------------------------------------------------------------------------------
function PC.Segments(cont)
    local segs = {}
    local g = ns.db.nav.graphs and ns.db.nav.graphs[cont]
    if g and g.x then
        for a, list in pairs(g.adj or {}) do
            for _, b in ipairs(list) do
                if a < b and g.x[a] and g.x[b] and not (g.indoor and (g.indoor[a] or g.indoor[b])) then
                    segs[#segs + 1] = { g.x[a], g.y[a], g.x[b], g.y[b], min((g.w and g.w[a]) or 1, (g.w and g.w[b]) or 1) }
                end
            end
        end
    end
    local W = ns.walks
    if W and W.Each then
        W.Each(cont, function(pts)
            for i = 2, #pts do
                local p, q = pts[i - 1], pts[i]
                if not (p[3] or q[3]) and (p[1] ~= q[1] or p[2] ~= q[2]) then segs[#segs + 1] = { p[1], p[2], q[1], q[2], 1 } end
            end
        end)
    end
    return segs
end

function PC.Places(cont)
    local out = {}
    local N = ns.nav
    local function add(c, x, y) if c == cont and x and y then out[#out + 1] = { x, y } end end
    for _, list in ipairs({ N and N.Goals and N:Goals() or {}, N and N.profGoals or {} }) do
        for _, g in ipairs(list) do
            for _, pt in ipairs(g.points or {}) do add(pt.cont, pt.wx, pt.wy) end
        end
    end
    for _, p in pairs(ns.db.places or {}) do
        if type(p) == "table" and p.map and N and N.ToWorld then
            local ok, c, x, y = pcall(N.ToWorld, N, p.map, p.x, p.y)
            if ok then add(c, x, y) end
        end
    end
    for _, f in pairs(ns.db.flights or {}) do
        if type(f) == "table" then add(f.cont, f.wx, f.wy) end
    end
    return out
end

-- Pure: the mark of what a continent's paths were made from; made again when it changes.
PC.RECIPE = 3   -- (0.35.641: finer, smoother; 0.35.638: the hole fill fixed) paths made before are made again
PC.NET_STEP = 150   -- the trail network grown or shrunk by this many points: made again
-- (0.35.641: by its size, not the time of its last tidy: a tidy after every login made them again
-- at every reload, 11 s of work each time for a change of a few points.)
function PC.Sig(g, walksN)
    return string.format("r" .. PC.RECIPE .. ":%d:%d", floor(((g and g.x and #g.x) or 0) / PC.NET_STEP), floor((walksN or 0) / PC.REDO))
end

-------------------------------------------------------------------------------
-- The background job
-------------------------------------------------------------------------------
PC.job = nil   -- { cont, co, began }
PC.last = nil  -- what the last finished job said
function PC.Start(cont, why)
    if PC.job or not cont then return false end
    local g = ns.db.nav.graphs and ns.db.nav.graphs[cont]
    local wn = ns.db.nav.walks and ns.db.nav.walks[cont] and ns.db.nav.walks[cont].n or 0
    local sig = PC.Sig(g, wn)
    local co = coroutine.create(function()
        local segs = PC.Segments(cont)
        local places = PC.Places(cont)
        return PC.Build(segs, places)
    end)
    PC.job = { cont = cont, co = co, began = GetTime(), sig = sig, why = why, frames = 0 }
    return true
end

function PC.Step()
    local j = PC.job
    if not j then return end
    if InCombatLockdown() then return end
    j.frames = j.frames + 1
    started, PC.share = clock(), ns.turns.Share(PC.BUDGET)
    local ok, res = coroutine.resume(j.co)
    if not ok then
        PC.job = nil
        PC.last = { cont = j.cont, err = tostring(res), at = time() }
        ns:Log("nav", "paths: making clean paths failed: " .. tostring(res))
        ns.problems.Job("making clean paths", res, j.co)
        return
    end
    if coroutine.status(j.co) == "dead" then
        PC.job = nil
        local secs = GetTime() - j.began
        ns.db.nav.clean = ns.db.nav.clean or {}
        ns.db.nav.clean[j.cont] = { sig = j.sig, at = time(), e = res.edges, stats = res.stats }
        PC.gen = (PC.gen or 0) + 1
        PC.last = { cont = j.cont, at = time(), secs = secs, frames = j.frames, stats = res.stats, why = j.why }
        local s = res.stats
        ns:Log("nav", string.format("paths: continent %s made clean (%s): %d tracks -> %d joins, %d yd (%d yd kept between %d places on a path) in %.1f s over %d frames",
            tostring(j.cont), tostring(j.why), s.segs, s.left, s.yards, s.kept, s.onRoad or 0, secs, j.frames))
    end
end

-- Made again when its trails changed since (or never made).
function PC.Check(cont, why)
    if not cont or PC.job then return end
    local g = ns.db.nav.graphs and ns.db.nav.graphs[cont]
    if not (g and g.x and #g.x > 1) then return end
    local wn = ns.db.nav.walks and ns.db.nav.walks[cont] and ns.db.nav.walks[cont].n or 0
    local have = ns.db.nav.clean and ns.db.nav.clean[cont]
    if have and have.sig == PC.Sig(g, wn) then return end
    PC.Start(cont, why or (have and "the trails changed" or "not made yet"))
end

function PC.Of(cont)
    local all = ns.db and ns.db.nav and ns.db.nav.clean
    return all and (all[cont] or all[tostring(cont)]) or nil
end

ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.clean = saved.nav.clean or {}
    local f = CreateFrame("Frame")
    local acc = 0
    local turn = ns.turns.Worker(function() return PC.job ~= nil end, function() pcall(PC.Step) end, { slack = 1 })
    ns.perf.SetOnUpdate(f, function(_, dt)
        if PC.job then turn() return end
        acc = acc + dt
        if acc < 20 then return end   -- (a look every 20 s: anything to make again?)
        acc = 0
        if InCombatLockdown() then return end
        local N = ns.nav
        local p = N and N.PlayerPos and N:PlayerPos()
        -- (0.35.644: only while the map draws them: off as it comes, no work in the background.)
        local MP = ns.mapPaths
        if p and MP and MP.CleanOn and MP.CleanOn() then pcall(PC.Check, p.cont) end
    end, function() return PC.job and 0 or 1 end)
end)

function PC.Lines()
    local out = {}
    local all = ns.db.nav and ns.db.nav.clean or {}
    local any = false
    for cont, c in pairs(all) do
        any = true
        local s = c.stats or {}
        out[#out + 1] = string.format("  clean paths, continent %s (%s): %d tracks; road %d cells, %d holes filled; %d middle cells, %d forks, %d joins, %d dead ends pruned; %d joins left, %d yd; %d of %d places on a path, %d yd kept",
            tostring(cont), date("%d %b %H:%M", c.at or 0), s.segs or 0, s.band or 0, s.filled or 0, s.middle or 0, s.forks or 0, s.joins or 0,
            s.pruned or 0, s.left or 0, s.yards or 0, s.onRoad or 0, s.places or 0, s.kept or 0)
    end
    if not any then out[#out + 1] = "  clean paths: none made yet" end
    if PC.job then out[#out + 1] = string.format("  making continent %s now (%d frames so far)", tostring(PC.job.cont), PC.job.frames) end
    if PC.last and PC.last.err then out[#out + 1] = "  the last try failed: " .. PC.last.err end
    if PC.last and PC.last.secs then out[#out + 1] = string.format("  the last took %.1f s over %d frames (%s)", PC.last.secs, PC.last.frames or 0, tostring(PC.last.why)) end
    return out
end
