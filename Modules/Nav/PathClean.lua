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
-- The result (ns.db.nav.clean[continent]) is drawn on the world map (MapPaths.lua): kept joins bright, the rest faint, and the
-- trails as walked wherever no road is near (PC.Gaps). The trails themselves are never changed by it, so a better recipe can
-- be tried later.
--
-- When (26.53.312): only while "Made clean (roads)" is ticked, at once when you tick it, and after that when a map of the
-- continent is open and you've walked PC.REDO points since, or the recipe is another one (PC.Due). "When I click made clean, it
-- still just makes them all disappear": what was drawn then was a month old and knew nothing of Tanaris, 0 of 9,400 yards of it.
-- The work stands in the one line of Turns.lua, out of fights; PC.Share says how far it is.
-------------------------------------------------------------------------------

local _, ns = ...
local PC = {}
ns.pathClean = PC

PC.CELL = 4          -- yards a grid cell (0.35.641: was 5; finer, less blocky)
PC.RADIUS = 8        -- yards each side of a track (0.35.641: was 10, which joined tracks 20 yd apart)
PC.HOLE = 2500       -- square yards: smaller holes in a road are filled
PC.SPUR = 20         -- yards: shorter dead ends go (0.35.641: was 30, which took real side paths)
PC.SMOOTH = 2        -- rounds of corner cutting on each join as it's drawn (0.35.641: "can we have smooth continuous paths?")
PC.SIMPLE = 2.5      -- yards: a bend nearer the straight line than this goes (the grid's steps are under it)
PC.REACH = 80        -- yards: a place this near a path is on it
PC.PAIR = 1500       -- yards: places this near each other are joined by their shortest way
PC.BUSY = 6          -- walked this often: kept, places or not
PC.REDO = 1500       -- points walked since (some 9,000 yards) before a continent is made again (26.53.312: was 300, four minutes on a horse)
PC.BUDGET = 5        -- milliseconds of a frame at most
PC.GAP = 30          -- yards: a trail with no road this near is drawn as you walked it
PC.MISS = 0.15       -- an older network still stands in for the trails while the new one is made, if it lacks no more of them than this
PC.RECIPE = 4        -- what was made by another one is made again (4: the bends saved, smoothed as they're drawn)

local floor, sqrt, max, min, abs = math.floor, math.sqrt, math.max, math.min, math.abs
local OFF, ROW = 4096, 8192
local function key(i, j) return (i + OFF) * ROW + (j + OFF) end
local function ij(k) return floor(k / ROW) - OFF, k % ROW - OFF end

PC.LOOK = 200   -- small steps between rests (looks at the clock)
-- (26.53.312) Cells in rows, grid[i][j]: a continent has 300,000, and a table that size takes some 20 ms to grow once.
local NONE = {}
local function put(grid, i, j, v)
    local r = grid[i]
    if not r then r = {}; grid[i] = r end
    r[j] = v
end
local function at(grid, i, j) return (grid[i] or NONE)[j] end
-- And lists of them in pieces, for the same reason: for _, piece in ipairs(list) do for _, q in ipairs(piece) do.
local PIECE = 4096
local function push(list, q)
    local p = list[#list]
    if not p or #p >= PIECE then p = {}; list[#list + 1] = p end
    p[#p + 1] = q
end

-- The eight around a cell, in turn (for the crossing count).
local RING = { { -1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 }, { 1, 0 }, { 1, -1 }, { 0, -1 }, { -1, -1 } }

-------------------------------------------------------------------------------
-- The recipe (pure: segments and places in, joins out)
--   segs: { { ax, ay, bx, by, w } } in world yards; places: { { x, y } }
--   o: other numbers than the usual; rest() = called now and then; share(k) = told how far it is, 0 to 1; say(part) = what it's at
--   -> { edges = { { pts = { x1, y1, x2, y2, ... }, w, len, keep } }, stats }
-------------------------------------------------------------------------------
-- Where each part begins, as shares of the whole (timed on Kalimdor, 51,636 pieces of trail).
PC.PARTS = { thicken = 0, fill = 0.1, thin = 0.43, graph = 0.9, places = 0.97 }
function PC.Build(segs, places, o)
    o = o or {}
    local rest, count = o.rest, 0
    local function pause()
        count = count + 1
        if count < PC.LOOK then return end
        count = 0
        if rest then rest() end
    end
    local share, say, PARTS = o.share or function() end, o.say or function() end, PC.PARTS
    local C, R = o.cell or PC.CELL, o.radius or PC.RADIUS
    local spur, simple, reach = o.spur or PC.SPUR, o.simple or PC.SIMPLE, o.reach or PC.REACH
    local pairMax, busy = o.pair or PC.PAIR, o.busy or PC.BUSY
    local st = { segs = #segs }
    -- 1. thicken
    say("thicken")
    local band, nBand = {}, 0   -- [i][j] = most walked
    local r = math.ceil(R / C)
    local wide = {}             -- how far each row of the disk reaches
    for di = -r, r do wide[di] = floor(sqrt(r * r - di * di)) end
    for n, s in ipairs(segs) do
        local ax, ay, bx, by, w = s[1], s[2], s[3], s[4], s[5] or 1
        local len = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        local steps = max(1, floor(len / (C * 0.5)))
        local li, lj
        for k = 0, steps do
            local t = k / steps
            local ci, cj = floor((ax + (bx - ax) * t) / C), floor((ay + (by - ay) * t) / C)
            if ci ~= li or cj ~= lj then
                li, lj = ci, cj
                for di = -r, r do
                    local row = band[ci + di]
                    if not row then row = {}; band[ci + di] = row end
                    for j = cj - wide[di], cj + wide[di] do
                        local was = row[j]
                        if not was then nBand = nBand + 1; row[j] = w elseif was < w then row[j] = w end
                    end
                end
                for _ = 1, 4 do pause() end
            end
        end
        if n % 500 == 0 then share(PARTS.thicken + (PARTS.fill - PARTS.thicken) * n / #segs) end
    end
    st.band = nBand
    local function cellsOf(grid)
        local out = {}
        for i, row in pairs(grid) do
            for j in pairs(row) do push(out, key(i, j)); pause() end
            pause()
        end
        return out
    end
    -- 2. fill small holes: a patch of ground the road goes all round. (0.35.638: a patch that runs
    -- into ground already found open is open too: each look stopped at the size limit, and the next
    -- one, started beside it, saw only the unlooked-at cells and took open ground for a hole.)
    say("fill")
    local limit = floor((o.hole or PC.HOLE) / (C * C))
    local seen, outside, filled = {}, {}, 0
    local cells, looked = cellsOf(band), 0
    local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
    local comp, stack = {}, {}   -- (used again for each patch: a table each was most of what it threw away)
    for _, piece in ipairs(cells) do for _, q in ipairs(piece) do
        local qi, qj = ij(q)
        pause()
        for _, d in ipairs(SIDES) do
            local si, sj = qi + d[1], qj + d[2]
            if not at(band, si, sj) and not at(seen, si, sj) then
                local nc, left, hole = 0, 1, true
                stack[1] = key(si, sj)
                put(seen, si, sj, true)
                while left > 0 and hole do
                    local u = stack[left]
                    left = left - 1
                    nc = nc + 1
                    comp[nc] = u
                    if nc > limit then hole = false end
                    local ui, uj = ij(u)
                    for _, e in ipairs(SIDES) do
                        local vi, vj = ui + e[1], uj + e[2]
                        if not at(band, vi, vj) then
                            if at(outside, vi, vj) then hole = false
                            elseif not at(seen, vi, vj) then put(seen, vi, vj, true); left = left + 1; stack[left] = key(vi, vj) end
                        end
                    end
                    pause()
                end
                local ui, uj
                if hole then
                    for n = 1, nc do ui, uj = ij(comp[n]); put(band, ui, uj, 1) end
                    filled = filled + nc
                else
                    for n = 1, nc do ui, uj = ij(comp[n]); put(outside, ui, uj, true) end
                    for n = 1, left do ui, uj = ij(stack[n]); put(outside, ui, uj, true) end
                end
            end
        end
    end
        looked = looked + #piece
        share(PARTS.fill + (PARTS.thin - PARTS.fill) * looked / nBand)
    end
    st.filled = filled
    -- 3. thin to the middle line (Zhang-Suen; only cells next to a change are looked at again)
    say("thin")
    local cand = cellsOf(band)
    local worn = max(1, 0.85 * (nBand + filled))   -- (about so many go)
    local mark, rounds, gone = {}, 0, 0
    while #cand > 0 and rounds < 200 do
        rounds = rounds + 1
        local touched = {}
        for pass = 0, 1 do
            local del = {}
            for _, piece in ipairs(cand) do for _, q in ipairs(piece) do
                local i, j = ij(q)
                local row = band[i] or NONE
                if row[j] then
                    local up, down = band[i - 1] or NONE, band[i + 1] or NONE
                    local p2, p3, p4, p5 = up[j] and 1 or 0, up[j + 1] and 1 or 0, row[j + 1] and 1 or 0, down[j + 1] and 1 or 0
                    local p6, p7, p8, p9 = down[j] and 1 or 0, down[j - 1] and 1 or 0, row[j - 1] and 1 or 0, up[j - 1] and 1 or 0
                    local B = p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9
                    if B >= 2 and B <= 6 then
                        local A = ((p2 == 0 and p3 == 1) and 1 or 0) + ((p3 == 0 and p4 == 1) and 1 or 0) + ((p4 == 0 and p5 == 1) and 1 or 0)
                            + ((p5 == 0 and p6 == 1) and 1 or 0) + ((p6 == 0 and p7 == 1) and 1 or 0) + ((p7 == 0 and p8 == 1) and 1 or 0)
                            + ((p8 == 0 and p9 == 1) and 1 or 0) + ((p9 == 0 and p2 == 1) and 1 or 0)
                        if A == 1 then
                            local ok
                            if pass == 0 then ok = p2 * p4 * p6 == 0 and p4 * p6 * p8 == 0
                            else ok = p2 * p4 * p8 == 0 and p2 * p6 * p8 == 0 end
                            if ok then push(del, q) end
                        end
                    end
                end
                pause()
            end end
            for _, piece in ipairs(del) do for _, q in ipairs(piece) do
                local i, j = ij(q)
                band[i][j] = nil
                for _, d in ipairs(RING) do
                    local vi, vj = i + d[1], j + d[2]
                    if at(band, vi, vj) and at(mark, vi, vj) ~= rounds then
                        put(mark, vi, vj, rounds)
                        push(touched, key(vi, vj))
                    end
                end
                pause(); pause()
            end
                gone = gone + #piece
                share(PARTS.thin + (PARTS.graph - PARTS.thin) * min(1, gone / worn))
            end
        end
        cand = {}
        for _, piece in ipairs(touched) do for _, q in ipairs(piece) do
            if at(band, ij(q)) then push(cand, q) end
            pause()
        end end
    end
    share(PARTS.graph)
    say("graph")
    local skel = {}
    for _, piece in ipairs(cellsOf(band)) do for _, q in ipairs(piece) do skel[#skel + 1] = q end end
    local function on(q) return at(band, ij(q)) end
    st.middle = #skel
    -- 4. the graph: forks and ends (a crossing count other than 2), touching ones as one
    local function nbrs(q)
        local i, j = ij(q)
        local out = {}
        for _, d in ipairs(RING) do
            if at(band, i + d[1], j + d[2]) then out[#out + 1] = key(i + d[1], j + d[2]) end
        end
        pause()
        return out
    end
    local function crossings(q)
        local i, j = ij(q)
        local n = 0
        for k = 1, 8 do
            local a, b = RING[k], RING[k % 8 + 1]
            if not at(band, i + a[1], j + a[2]) and at(band, i + b[1], j + b[2]) then n = n + 1 end
        end
        return n
    end
    local isNode, nodeOf, nodes = {}, {}, {}
    for _, q in ipairs(skel) do if crossings(q) ~= 2 then isNode[q] = true end; pause(); pause() end
    for _, q in ipairs(skel) do
        if isNode[q] and not nodeOf[q] then
            local id = #nodes + 1
            nodes[id] = q
            nodeOf[q] = id
            local near = { q }
            while #near > 0 do
                local u = table.remove(near)
                for _, v in ipairs(nbrs(u)) do
                    if isNode[v] and not nodeOf[v] then nodeOf[v] = id; near[#near + 1] = v end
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
                        edges[#edges + 1] = { a = from, b = to, cells = { q, n0 }, len = stepLen(q, n0), w = on(n0) or 1 }
                    end
                end
            elseif not visited[n0] then
                local path, prev, cur = { q, n0 }, q, n0
                visited[n0] = true
                local len, wsum, to = stepLen(q, n0), on(n0) or 1, nil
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
                    wsum = wsum + (on(nextC) or 1)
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
    for _, q in ipairs(skel) do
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
            local pts = {}
            for _, n in ipairs(keepIdx) do pts[#pts + 1] = xs[n]; pts[#pts + 1] = ys[n] end
            e.pts = pts
        end
        e.cells = nil
        if rest then rest() end
    end
    share(PARTS.places)
    say("between places")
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
            pause()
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
        pause()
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
-- rest (may be nil): called now and then, for a caller that works over frames.
function PC.Segments(cont, rest)
    local segs = {}
    local g = ns.db.nav.graphs and ns.db.nav.graphs[cont]
    if g and g.x then
        for a, list in pairs(g.adj or {}) do   -- (in one go: a tidy between two frames numbers its points anew)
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
            if rest then rest() end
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

-------------------------------------------------------------------------------
-- What the clean paths don't have (26.53.312)
-------------------------------------------------------------------------------
-- Pure: the roads as spots to look near for: every 10 yards, by squares of PC.GAP.
local function square(i, j) return (i + OFF) * ROW + j + OFF end
function PC.Near(edges, rest)
    local near, G = {}, PC.GAP
    for _, e in ipairs(edges) do
        local p = e.pts
        for i = 1, #p - 3, 2 do
            local ax, ay, bx, by = p[i], p[i + 1], p[i + 2], p[i + 3]
            local n = max(1, math.ceil(sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) / 10))
            for k = 0, n do
                local x, y = ax + (bx - ax) * k / n, ay + (by - ay) * k / n
                local q = square(floor(x / G), floor(y / G))
                local l = near[q]
                if not l then l = {}; near[q] = l end
                l[#l + 1] = x; l[#l + 1] = y
            end
        end
        if rest then rest() end
    end
    return near
end
-- Pure: is a road within PC.GAP yards of this spot?
function PC.IsNear(near, x, y)
    local G = PC.GAP
    local gi, gj = floor(x / G), floor(y / G)
    for di = 0, 2 do
        for dj = 0, 2 do   -- (its own square first: mostly that's the answer)
            local l = near[square(gi + (di == 2 and -1 or di), gj + (dj == 2 and -1 or dj))]
            for i = 1, l and #l or 0, 2 do
                if (l[i] - x) ^ 2 + (l[i + 1] - y) ^ 2 <= G * G then return true end
            end
        end
    end
    return false
end
-- Pure: the network's joins ({ { a, b, w } }) no road goes along: either end or the middle has none near. Indoors none is made,
-- so those are always among them, and not counted. -> the joins, their yards outdoors, all yards outdoors
function PC.Gaps(g, joins, near, rest)
    local out, lack, all, by = {}, 0, 0, {}
    local function has(i)
        if by[i] == nil then by[i] = PC.IsNear(near, g.x[i], g.y[i]) end
        return by[i]
    end
    for n, j in ipairs(joins) do
        local a, b = j[1], j[2]
        local ax, ay, bx, by_ = g.x[a], g.y[a], g.x[b], g.y[b]
        if ax and bx then
            local indoor = g.indoor and (g.indoor[a] or g.indoor[b])
            local len = indoor and 0 or sqrt((ax - bx) ^ 2 + (ay - by_) ^ 2)
            all = all + len
            if indoor or not (has(a) and has(b) and PC.IsNear(near, (ax + bx) / 2, (ay + by_) / 2)) then
                out[#out + 1] = j
                lack = lack + len
            end
        end
        if rest and n % 50 == 0 then rest() end
    end
    return out, lack, all
end
-- Pure: may this network be drawn instead of the trails? due: it's to be made again. lack, all: PC.Gaps'. What it lacks is drawn
-- as walked beside it; one that lacks a good part of them waits for the new one.
function PC.Fits(clean, due, lack, all)
    if not (clean and clean.v == PC.RECIPE and clean.e and #clean.e > 0) then return false end
    return not due or lack <= PC.MISS * all
end

-------------------------------------------------------------------------------
-- When it's made, and the background job
-------------------------------------------------------------------------------
function PC.Of(cont)
    local all = ns.db and ns.db.nav and ns.db.nav.clean
    return all and (all[cont] or all[tostring(cont)]) or nil
end
-- What was walked on a continent since then: the points (it stops counting at `enough`), and the trails they're in.
function PC.Since(cont, when, enough)
    local c = ns.db.nav.walks and ns.db.nav.walks[cont]
    local tracks, n, trails = c and c.tracks or {}, 0, 0
    for i = #tracks, 1, -1 do
        if (tracks[i].t or 0) <= when or n >= (enough or math.huge) then break end
        n, trails = n + ns.walks.Count(tracks[i].s), trails + 1
    end
    return n, trails
end
-- Why a continent is to be made (again), in words; nil: it isn't.
function PC.Due(cont)
    local g = ns.db.nav.graphs and ns.db.nav.graphs[cont]
    if not (g and g.x and #g.x > 1) then return nil end
    local have = PC.Of(cont)
    if not have then return "not made yet" end
    if have.v ~= PC.RECIPE then return "made in an older way" end
    if PC.Since(cont, have.from or 0, PC.REDO) >= PC.REDO then return "you've walked on since" end
    return nil
end

PC.job = nil      -- the one being made: { cont, why, h (ns.perf.Spread's), share }
PC.last = nil     -- what the last one came to
PC.failed = {}    -- [continent] = true: it failed; not tried again until you ask
-- How far the one being made is: 0 to 1, or nil.
function PC.Share() return PC.job and PC.job.share or nil end
function PC.Start(cont, why)
    if PC.job or not cont then return false end
    local job = { cont = cont, why = why, share = 0, began = GetTime(), from = time(), told = 0 }
    PC.job = job
    local function share(k)
        job.share = k
        if k - job.told >= 0.05 then job.told = k; ns.turns.Once("clean paths: said", ns.menu.LiveChanged) end
    end
    job.h = ns.perf.Spread("walked paths made clean", function(pause, _, _, say)
        say("your walks")
        local segs = PC.Segments(cont, pause)
        pause()
        say("places")
        local places = PC.Places(cont)
        pause()
        return PC.Build(segs, places, { rest = pause, share = share, say = say })
    end, function(ok, res)
        if PC.job == job then PC.job = nil end
        PC.Made(job, ok, res)
    end, ns.perf.OutOfFights(2))
    if job.h then job.h.ms = PC.BUDGET end
    return true
end
-- It's done, or it failed (Spread has said so under "--- problems").
function PC.Made(job, ok, res)
    local cont = job.cont
    if not ok then
        PC.failed[cont] = true
        PC.last = { cont = cont, err = tostring(res), at = time() }
        ns:Log("nav", "paths: making clean paths failed: " .. tostring(res))
    else
        local s, walks = res.stats, ns.db.nav.walks and ns.db.nav.walks[cont]
        ns.db.nav.clean = ns.db.nav.clean or {}
        ns.db.nav.clean[cont] = { v = PC.RECIPE, at = time(), from = job.from, trails = walks and walks.tracks and #walks.tracks or 0, e = res.edges, stats = s }
        PC.failed[cont] = nil
        local h = job.h or {}
        PC.last = { cont = cont, at = time(), secs = GetTime() - job.began, frames = h.slices, longest = h.longest, spent = h.spent, why = job.why }
        ns:Log("nav", string.format("paths: continent %s made clean (%s): %d tracks -> %d joins, %d yd (%d yd kept between %d places on a path) in %.1f s",
            tostring(cont), tostring(job.why), s.segs, s.left, s.yards, s.kept, s.onRoad or 0, PC.last.secs))
    end
    PC.gen = (PC.gen or 0) + 1   -- (the open map draws it with its next look)
    ns.menu.LiveChanged()
end

-- Made if it's due: as the map draws that continent (MapPaths.lua). -> was it started
function PC.Check(cont)
    if not cont or PC.job or PC.failed[cont] then return false end
    local why = PC.Due(cont)
    return why ~= nil and PC.Start(cont, why)
end
-- You ticked it: at once, and one that failed again. cont: the continent of the open map, or yours.
function PC.Ask(cont)
    PC.failed = {}
    return PC.Check(cont)
end
-- What the tick says beside its name.
function PC.State()
    if PC.job then return string.format("working, %d%%", floor((PC.job.share or 0) * 100)) end
    if next(PC.failed) then return "didn't work, as walked" end
    return nil
end

ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.clean = saved.nav.clean or {}
    for cont, c in pairs(saved.nav.clean) do
        if type(c) ~= "table" or c.v ~= PC.RECIPE then saved.nav.clean[cont] = nil end   -- (never drawn again: no use saving it)
    end
end)
-- A test starts with none being made and the tick off.
ns:Register("testAside", "clean paths", { of = function() return PC end, none = { "job", "last" }, empty = { "failed" }, keep = { "gen" } })
ns:Register("testAside", "clean paths saved", { of = function() return ns.db and ns.db.nav end, none = { "mapPathsClean" }, empty = { "clean" } })

function PC.Lines()
    local out = {}
    local all = ns.db.nav and ns.db.nav.clean or {}
    for cont, c in pairs(all) do
        local s = c.stats or {}
        local n, trails = PC.Since(cont, c.from or 0)
        out[#out + 1] = string.format("  clean paths, continent %s: made %s of %d trails; walked since and not in it: %d trail(s), %d points%s", tostring(cont),
            date("%d %b %H:%M", c.at or 0), c.trails or 0, trails, n, PC.Due(cont) and " (to be made again: " .. PC.Due(cont) .. ")" or "")
        out[#out + 1] = string.format("    %d pieces; road %d cells, %d holes filled; %d middle cells, %d forks, %d joins, %d dead ends pruned; %d joins left, %d yd; %d of %d places on a path, %d yd kept",
            s.segs or 0, s.band or 0, s.filled or 0, s.middle or 0, s.forks or 0, s.joins or 0,
            s.pruned or 0, s.left or 0, s.yards or 0, s.onRoad or 0, s.places or 0, s.kept or 0)
    end
    if #out == 0 then out[1] = "  clean paths: none made yet" end
    if PC.job then out[#out + 1] = string.format("  making continent %s now: %d%% (%s)", tostring(PC.job.cont), floor((PC.job.share or 0) * 100), tostring(PC.job.why)) end
    local l = PC.last
    if l and l.err then out[#out + 1] = "  the last try failed: " .. l.err end
    if l and l.secs then out[#out + 1] = string.format("  the last took %.0f s: %.0f ms of work in %d turns, the longest %.1f ms (%s)", l.secs, l.spent or 0, l.frames or 0, l.longest or 0, tostring(l.why)) end
    return out
end
