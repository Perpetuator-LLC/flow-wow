-------------------------------------------------------------------------------
-- Flow - Nav/MapPaths.lua
-- The paths you've walked, on the world map (0.35.553).
--
-- "I'm really struggling to see the pathing working. And I think what would be
-- so cool is if we started to actually show the paths on the map. Make it a
-- toggle, and then I can see it, and I want to see it all converging."
--
-- Flow learns where you walk (Nav.lua: trail points, the joins between them,
-- how often each was walked) and joins tracks walked close together into one
-- path (N.Converge). This draws that network on the world map: each join a
-- line, bold where you walk often, faint where you went once. A tick in the
-- Flow button's right-click menu on the world map (MapButton.lua) and a
-- setting (Finding your way) turn it on; it's off until you want it.
-- /flow paths: how many points and joins, the last tidy; /flow paths tidy.
-------------------------------------------------------------------------------

local _, ns = ...
local P = {}
ns.mapPaths = P

P.MAX_LINES = 6000          -- lines drawn at most (the least walked go first; 0.35.570: was 2500, and Kalimdor's
                            -- 4500 joins lost the paths walked once, the Barrens and Ashenvale)
P.THIN, P.BOLD = 1.0, 5     -- line thickness on screen: walked once, walked very often
P.SURE = 10                 -- walks along it before a path is drawn at its strongest
P.FAINT, P.STRONG = 0.22, 1 -- opacity: walked once, walked P.SURE times or more

function P.On() return ns.db and ns.db.nav and ns.db.nav.mapPaths == true end

-- Pure: how a join looks by how often it was walked (w: the less walked end).
-- -> thickness (screen units), opacity
function P.Look(w)
    w = math.max(1, tonumber(w) or 1)
    -- (0.35.570: "the more confidence we get in the path, maybe the more prominent it becomes ...
    -- kind of faded if it was just like one pass. But if we walked along an area like 10 times ...
    -- we start to make that more apparent.")
    local k = math.min(1, math.log(w) / math.log(P.SURE))   -- 1 walk: 0; P.SURE or more: 1
    return P.THIN + (P.BOLD - P.THIN) * k, P.FAINT + (P.STRONG - P.FAINT) * k
end

-- Pure: the joins of a network, each once ({ a, b, w }), the most walked first,
-- at most `max`.
-- (26.51.30) Sorted as plain numbers when it can be (whole walks, points numbered under P.KEY_N): one number a
-- join, most walked first, then by its ends, the same order as the comparison below. A sort that calls a Lua
-- function for each of 90,000 comparisons was most of a redraw of Kalimdor's 6,800 joins, at each map opening
-- after walking (a walk changes how bold a path is, and the order with it).
P.KEY_N = 8192           -- points numbered under this (a network holds at most 6000)
P.KEY_W = 2 ^ 26         -- walks under this (whole numbers): the key stays an exact number
local function byLook(x, y)
    if x[3] ~= y[3] then return x[3] > y[3] end
    if x[1] ~= y[1] then return x[1] < y[1] end
    return x[2] < y[2]
end
-- The comparison sort: when a walk isn't a whole number, or a point is numbered past P.KEY_N.
local function joinsSlow(g, max)
    local out = {}
    for a, list in pairs(g.adj or {}) do
        for _, b in ipairs(list) do
            if a < b then
                local wa, wb = (g.w and g.w[a]) or 1, (g.w and g.w[b]) or 1
                out[#out + 1] = { a, b, math.min(wa, wb) }
            end
        end
    end
    table.sort(out, byLook)
    if max and #out > max then for i = #out, max + 1, -1 do out[i] = nil end end
    return out
end
P._JoinsSlow = joinsSlow   -- (tests: the number sort gives the same list)
-- rest (26.53.66): called now and then, for a caller that works a few ms a frame (nil: in one go).
P.REST_EVERY = 200
function P.Joins(g, max, rest)
    local w, N, W = g.w, P.KEY_N, P.KEY_W
    local keys, adj = {}, g.adj or {}
    -- (By number, not by pairs: a point can be added while this rests, and pairs may not go on after that.)
    for a = 1, math.max(#(g.x or {}), #adj) do
        if rest and a % P.REST_EVERY == 0 then rest() end
        for _, b in ipairs(adj[a] or {}) do
            if a < b then
                local wa, wb = (w and w[a]) or 1, (w and w[b]) or 1
                local m = wa < wb and wa or wb
                if m ~= math.floor(m) or m < 1 or m >= W or b >= N then return joinsSlow(g, max) end
                keys[#keys + 1] = (W - m) * N * N + a * N + b
            end
        end
    end
    if rest then rest() end
    table.sort(keys)
    local n = #keys
    if max and n > max then n = max end
    local out, NN = {}, N * N
    for i = 1, n do
        if rest and i % P.REST_EVERY == 1 then rest() end
        local k = keys[i]
        local ab = k % NN
        out[i] = { math.floor(ab / N), ab % N, W - math.floor(k / NN) }
    end
    return out
end

-- Pure: is the map shown another one than the paths were drawn for?
function P.MapChanged(drawnFor, now) return drawnFor ~= nil and now ~= nil and drawnFor ~= now end

-- The continent a map lies on (the trails are kept by continent).
local contCache = {}
function P.ContOf(mapID)
    if not mapID then return nil end
    if contCache[mapID] ~= nil then return contCache[mapID] or nil end
    local cont
    if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
        local ok, c = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0.5, 0.5))
        if ok then cont = c end
    end
    contCache[mapID] = cont or false
    return cont
end
local function graphOf(cont)
    local all = ns.db and ns.db.nav and ns.db.nav.graphs
    if not (all and cont) then return nil end
    return all[cont] or all[tostring(cont)]
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------
local host, lines, nLines = nil, {}, 0

-- (0.35.670) The frame level for the paths: one over the map's explored-area overlay (the lowest pins), so
-- every other pin is drawn over them. -> level, how it was found (for the log)
P.PIN_UNDER = "PIN_FRAME_LEVEL_MAP_EXPLORATION"
function P.UnderPins(c)
    local base = c and c.GetFrameLevel and c:GetFrameLevel() or 1
    local m = WorldMapFrame and WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
    local ok, level = pcall(function() return m and m.GetValidFrameLevel and m:GetValidFrameLevel(P.PIN_UNDER) end)
    if ok and tonumber(level) then return level + 1, "over the explored areas, under the pins" end
    return base + 2, "the map's own level (the game gave no pin levels)"
end
local proj = { base = nil, n = nil, k = nil, x = {}, y = {} }   -- each point on the map shown (kept until the map or the trails change)
-- (26.51.30) A draw of the walked paths in progress: a slice a frame (P.DrawSlice). While it runs, nLines
-- counts every line that may be on screen (the new ones, and the last draw's not yet redrawn).
local job
local function hideAll()
    for i = 1, nLines do lines[i]:Hide() end
    nLines = 0
    job = nil
end
P._HideAll = hideAll

-- (0.35.805) A map's place for a world spot is a straight-line sum of its two numbers (u = a + b x + c y,
-- the same for v), one set per map. Pure: those six from the places of three spots (x0, y0), (x0 + d,
-- y0) and (x0, y0 + d). -> { au, bu, cu, av, bv, cv }
function P.Affine(x0, y0, d, u0, v0, u1, v1, u2, v2)
    local bu, cu = (u1 - u0) / d, (u2 - u0) / d
    local bv, cv = (v1 - v0) / d, (v2 - v0) / d
    return { u0 - bu * x0 - cu * y0, bu, cu, v0 - bv * x0 - cv * y0, bv, cv }
end
-- Pure: a world spot's place on the map by those six. -> u, v
function P.Apply(k, x, y) return k[1] + k[2] * x + k[3] * y, k[4] + k[5] * x + k[6] * y end
P.AFFINE_TOL = 1e-4   -- (a share of the map: well under a pixel on a 4K screen)
local function gamePos(cont, x, y, mapID)
    local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(x, y), mapID)
    if ok and pos then return pos:GetXY() end
    return nil
end
-- The six for this map, checked against the game at two more of the network's spots; nil when the game
-- disagrees (then each point is asked of the game, as before).
local function fitFor(g, cont, mapID)
    local n = #g.x
    local x0, y0, d = g.x[1], g.y[1], 1000
    local u0, v0 = gamePos(cont, x0, y0, mapID)
    local u1, v1 = gamePos(cont, x0 + d, y0, mapID)
    local u2, v2 = gamePos(cont, x0, y0 + d, mapID)
    if not (u0 and u1 and u2) then return nil end
    local k = P.Affine(x0, y0, d, u0, v0, u1, v1, u2, v2)
    for _, i in ipairs({ math.max(1, math.floor(n / 2)), n }) do
        local gu, gv = gamePos(cont, g.x[i], g.y[i], mapID)
        local fu, fv = P.Apply(k, g.x[i], g.y[i])
        if not gu or math.abs(gu - fu) > P.AFFINE_TOL or math.abs(gv - fv) > P.AFFINE_TOL then
            P.fitMiss = (P.fitMiss or 0) + 1
            if ns.problems and ns.problems.Note then
                pcall(ns.problems.Note, "perf", "world map (walked paths)", "the map's place for a spot wasn't a straight sum: each point is asked of the game (slower)")
            end
            return nil
        end
    end
    return k
end
-- Each point's place on the map (0..1, or beyond it), worked out once per map and network.
-- (0.35.805) The map open: 6000 asks of the game (a new table each) were a good part of a 192 ms draw.
-- Now three asks and a sum per point, into the same two lists; a new point adds only itself.
-- rest (26.53.66): as P.Joins'.
local function project(g, cont, mapID, rest)
    local base = table.concat({ mapID, tostring(cont), (ns.nav.graphVersion and ns.nav.graphVersion[cont]) or 0 }, ":")
    local n = #g.x
    if proj.base == base and proj.n == n then return proj end
    if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then proj.base, proj.n = base, n return proj end
    local from = 1
    if proj.base == base and proj.n and proj.n < n then from = proj.n + 1   -- (only the new points)
    else proj.k = fitFor(g, cont, mapID) end
    local k, px, py = proj.k, proj.x, proj.y
    if rest and from == 1 then proj.base = nil end   -- (given up halfway: it isn't this map's yet)
    for i = from, n do
        if rest and i % P.REST_EVERY == 0 then rest() end
        if k then px[i], py[i] = P.Apply(k, g.x[i], g.y[i])
        else px[i], py[i] = gamePos(cont, g.x[i], g.y[i], mapID) end
    end
    for i = n + 1, #px do px[i], py[i] = nil, nil end
    proj.base, proj.n = base, n
    return proj
end
P._project = project   -- (tests)

-- (0.35.805) The joins, sorted, kept until the network changes: 7400 new tables and a sort at each
-- redraw. Its key: the network, its tidy count, its points, joins and walks (a walk along a known
-- path changes how bold it is).
local joinsKept = {}
function P.JoinsKey(g, version)
    local nj, wsum = 0, 0
    for _, list in pairs(g.adj or {}) do nj = nj + #list end
    for i = 1, #(g.x or {}) do wsum = wsum + ((g.w and g.w[i]) or 1) end
    return string.format("%s:%s:%d:%d:%d", tostring(g), tostring(version or 0), #(g.x or {}), nj, wsum)
end
function P.JoinsOf(g, version, rest)
    local key = P.JoinsKey(g, version)
    if joinsKept.key ~= key then
        local list = P.Joins(g, nil, rest)
        joinsKept.key, joinsKept.list = key, list
    end
    return joinsKept.list
end
local function inside(x, y) return x and y and x >= -0.02 and x <= 1.02 and y >= -0.02 and y <= 1.02 end

-- (26.53.170) Where two paths cross and no walk went from the one to the other (a bridge over a road: TrailLevels.lua), the
-- second has a colour of its own round that spot: the joins of the network left out there, and the lines instead of them.
-- Kept until the network or what's known of its levels changes. Each line's place on the map shown: [8] to [11].
-- -> that (nil: none), and the joins it was made from
local paintKept = {}
function P.PaintOf(g, cont, version, rest)
    local joins = P.JoinsOf(g, version, rest)
    local TL = ns.trailLevels
    local key = joinsKept.key .. ":" .. tostring(cont) .. ":" .. TL.gen
    if paintKept.key ~= key then
        local paint = TL.Paint(g, TL.List(cont), rest)
        paintKept.key, paintKept.paint = key, paint or false
    end
    return paintKept.paint or nil, joins
end
-- pr: the network's points on this map (project), by whose sum the lines are placed.
local function place(paint, pr, cont, mapID, rest)
    if not paint or paint.base == pr.base then return paint end
    paint.base = nil                                 -- (given up halfway: it isn't this map's yet)
    for i, l in ipairs(paint.lines) do
        if rest and i % P.REST_EVERY == 0 then rest() end
        if pr.k then
            l[8], l[9] = P.Apply(pr.k, l[1], l[2])
            l[10], l[11] = P.Apply(pr.k, l[3], l[4])
        else
            l[8], l[9] = gamePos(cont, l[1], l[2], mapID)
            l[10], l[11] = gamePos(cont, l[3], l[4], mapID)
        end
    end
    paint.base = pr.base
    return paint
end
P._place = place   -- (tests)
P.OVER_THICK, P.OVER_ALPHA = 2, 0.6   -- a second way's line, at least: a colour can't be told on a hair
-- Pure: how such a line looks. l: one of ns.trailLevels.Paint's -> thickness, opacity, colour
local shades = {}
function P.OverLook(l)
    local thick, alpha = P.Look(l[5])
    local from, to = ns.theme.walked, ns.theme.walkedOver[l[6]]
    if l[7] == 0 then return thick, alpha, from end
    local n = l[6] * 100 + l[7]
    if not shades[n] then
        local k = l[7] / ns.trailLevels.SHADES
        shades[n] = { from[1] + (to[1] - from[1]) * k, from[2] + (to[2] - from[2]) * k, from[3] + (to[3] - from[3]) * k }
    end
    return math.max(thick, P.OVER_THICK), math.max(alpha, P.OVER_ALPHA), shades[n]
end

-- (0.35.634) The paths made clean (PathClean.lua) instead of the trails as walked: "I would expect us
-- to ... create the walkways ... We want the optimal paths between things."
-- (0.35.644: off unless you turn it on: "the new paths is way worse, go back to what we originally had".)
-- (26.53.312) Until there are roads that fit your trails, the trails are drawn as walked; and with them, every trail no road is near.
function P.CleanOn() return (ns.db and ns.db.nav and ns.db.nav.mapPathsClean == true) and true or false end
-- Ticked (in either menu, or found by Flow Settings' search): they're made at once, for the map that's open, or where you are.
function P.AskClean()
    if not (P.On() and P.CleanOn()) then return false end
    local cont = P.ContOf(P.MapNow())
    if not cont then
        local p = ns.nav:PlayerPos()
        cont = p and p.cont
    end
    return ns.pathClean.Ask(cont)
end
function P.SetClean(on)
    ns.db.nav.mapPathsClean = on and true or nil
    P.AskClean()
    P.Again()
end
P.KEPT_THICK, P.KEPT_ALPHA = 3, 0.95     -- a way between places
P.OTHER_THICK, P.OTHER_ALPHA = 2, 0.6    -- a path no trip between two places takes (26.53.312: was 1.5, 0.4, hard to see on sand)
-- Pure: how a clean join looks. -> thickness, opacity
function P.CleanLook(e)
    if e.keep then
        local thick, alpha = P.Look(e.w)
        return math.max(P.KEPT_THICK, thick), math.max(P.KEPT_ALPHA, alpha)
    end
    return P.OTHER_THICK, P.OTHER_ALPHA
end
P.ROAD_SHARE = 2500   -- a road's bends are drawn to a share of the map's width: under a pixel of a big map
-- Pure: the roads as lines on a map. k: the map's six numbers (P.Affine; nil: put(x, y) -> u, v asks the game for each).
-- -> { { [8] to [11] = its two ends, [5] = thickness, [6] = opacity } }, the faint ones first, so the ways between places lie on top
function P.Roads(edges, k, put, rest)
    local PC = ns.pathClean
    local tol = k and math.max(PC.SIMPLE / 5, 1 / math.max(1e-9, math.sqrt(k[2] * k[2] + k[3] * k[3])) / P.ROAD_SHARE) or PC.SIMPLE / 5
    if k then put = function(x, y) return P.Apply(k, x, y) end
    elseif rest then
        local ask = put
        put = function(x, y) rest() return ask(x, y) end   -- (a road can have hundreds of bends, and each is a question)
    end
    local faint, bright = {}, {}
    for _, e in ipairs(edges) do
        if rest then rest() end
        local p, seen = e.pts, false
        for i = 1, #p, 2 do
            if inside(put(p[i], p[i + 1])) then seen = true break end
        end
        if seen then
            local xs, ys = {}, {}
            for i = 1, #p, 2 do xs[#xs + 1] = p[i]; ys[#ys + 1] = p[i + 1] end
            if tol < PC.SIMPLE * 2 then xs, ys = PC.Smooth(xs, ys, PC.SMOOTH) end
            local thick, alpha = P.CleanLook(e)
            local to, lx, ly = e.keep and bright or faint, nil, nil
            for _, n in ipairs(PC.Simplify(xs, ys, tol)) do
                local x, y = put(xs[n], ys[n])
                if lx and x then to[#to + 1] = { [5] = thick, [6] = alpha, [8] = lx, [9] = ly, [10] = x, [11] = y } end
                lx, ly = x, y
            end
        end
    end
    for _, l in ipairs(bright) do faint[#faint + 1] = l end
    return faint
end
function P.RoadLook(l) return l[5], l[6], ns.theme.walked end

-- The roads to draw on this map, with the joins that have none, or nil (none that fit your trails: as walked). Each part is kept
-- until what it's made from changes. pr: project's; joins: P.JoinsOf's.
-- say: as P.Ready's.
local roadKept = {}
function P.RoadsOf(g, cont, mapID, pr, joins, rest, say)
    local PC, K = ns.pathClean, roadKept
    local clean = PC.Of(cont)
    if not PC.Fits(clean) or P.roadsBroke == clean then return nil end
    say = say or function() end
    if K.clean ~= clean then
        say("where the roads are")
        K.clean, K.near, K.joins, K.lines = nil, PC.Near(clean.e, rest), nil, nil
        K.clean = clean
    end
    if K.joins ~= joins or K.g ~= g then
        K.joins = nil
        say("trails with no road")
        K.gaps, K.lack, K.all = PC.Gaps(g, joins, K.near, rest)
        K.joins, K.g = joins, g
    end
    local fits = PC.Fits(clean, PC.Due(cont) ~= nil, K.lack, K.all)
    P.roadSaid = { cont = cont, fits = fits, lack = K.lack, all = K.all }
    if not fits then return nil end
    local key = tostring(mapID) .. ":" .. tostring(cont) .. (pr.k and "" or ":asked")
    if K.lines == nil or K.key ~= key then
        K.lines = nil
        say("the roads' lines")
        local lines = P.Roads(clean.e, pr.k, function(x, y) return gamePos(cont, x, y, mapID) end, rest)
        K.lines, K.key = lines, key
    end
    return K.lines, K.gaps
end

-- (26.51.30) The lines of a draw, a slice at a time: "world map (walked paths)" was 200 ms and more five times
-- in one evening on 26.51.24 (100 ms and more 11 times): opening the whole of Kalimdor sets the ends of up to
-- 6,000 lines, and the first draw of a session makes them too. Now a draw stops after P.SLICE_MS and goes on
-- in the next frame (the map's own driver, below), so the paths come up over a few frames instead of in one
-- long one. And a line whose ends, thickness and colour are as they were isn't told them again: a redraw after
-- walking (every P.GROW_EVERY seconds with the map open) mostly finds them where they were.
P.SLICE_MS = 6
P.CHECK_EVERY = 32   -- joins between looks at the clock
-- Pure (the lines and the clock passed in): draws job's joins from job.i on, into pool[job.n + 1 ...] (make()
-- makes a line), until `budget` ms have gone by clock(), or all are drawn, or P.MAX_LINES.
--   job: { joins, i, n, pr = { x, y }, c, w, h, scale, col, paint (P.PaintOf, or nil), look (its lines' look: P.OverLook) }
--   -> done, lines drawn so far
--   (26.53.170: then paint's lines, over the others, however many those are)
function P.DrawSlice(job, pool, make, budget, clock)
    local t0 = clock()
    local joins, pr, c = job.joins, job.pr, job.c
    local w, h, scale, col = job.w, job.h, job.scale, job.col
    local px, py = pr.x, pr.y
    local hide, over = job.paint and job.paint.hide, job.paint and job.paint.lines
    local look = job.look or P.OverLook
    local i, n, nj = job.i, job.n, #joins
    local last = nj + (over and #over or 0)
    while i <= last do
        local j, top = joins[i], i > nj
        local ax, ay, bx, by
        if top then
            j = over[i - nj]
            ax, ay, bx, by = j[8], j[9], j[10], j[11]
        elseif not (hide and hide[j[1] * P.KEY_N + j[2]]) then
            ax, ay, bx, by = px[j[1]], py[j[1]], px[j[2]], py[j[2]]
        end
        i = i + 1
        if ax and bx and (inside(ax, ay) or inside(bx, by)) then
            n = n + 1
            local l = pool[n]
            if not l then l = make(); pool[n] = l end
            local thick, alpha, ink
            if top then thick, alpha, ink = look(j) else thick, alpha = P.Look(j[3]); ink = col end
            if (l.fTop or false) ~= top then l.fTop = top; l:SetDrawLayer("ARTWORK", top and 1 or 0) end
            -- (only what changed: most lines keep their look, and their place, from one draw to the next)
            thick = thick / scale
            if l.fThick ~= thick then l.fThick = thick; l:SetThickness(thick) end
            if l.fAlpha ~= alpha or l.fCol ~= ink then l.fAlpha, l.fCol = alpha, ink; l:SetColorTexture(ink[1], ink[2], ink[3], alpha) end
            local sx, sy, ex, ey = ax * w, -ay * h, bx * w, -by * h
            if l.fsx ~= sx or l.fsy ~= sy or l.fex ~= ex or l.fey ~= ey or l.fc ~= c then
                l.fsx, l.fsy, l.fex, l.fey, l.fc = sx, sy, ex, ey, c
                l:SetStartPoint("TOPLEFT", c, sx, sy)
                l:SetEndPoint("TOPLEFT", c, ex, ey)
            end
            l:Show()
            if n >= P.MAX_LINES and not top then i = nj + 1 end
        end
        if i % P.CHECK_EVERY == 0 and clock() - t0 >= budget then break end
    end
    job.i, job.n = i, n
    return i > last, n
end
local sliceClock = debugprofilestop or function() return 0 end
local function newLine() return host:CreateLine(nil, "ARTWORK") end
local ROW = "world map (walked paths)"   -- (its name in /flow perf, where its parts are named too)
local lineMark, tickMark = ns.perf.Marker(ROW), ns.perf.Marker(ROW)
-- The next slice of the draw in progress (the first comes from P.Draw, the rest a frame each). -> lines so far
function P.Continue()
    if not job then return nil end
    lineMark()
    local done, n = P.DrawSlice(job, lines, newLine, ns.turns.Share(P.SLICE_MS), sliceClock)
    lineMark("lines")
    if not done then
        nLines = math.max(n, job.old)
        return n
    end
    for i = n + 1, job.old do lines[i]:Hide() end
    nLines = n
    P.shown = { lines = n, points = job.points, cont = job.cont, map = job.map, clean = job.clean }
    job = nil
    return n
end
function P.Drawing() return job ~= nil end
local function versionOf(cont) return ns.nav.graphVersion and ns.nav.graphVersion[cont] or nil end
-- The map that's open, or nil.
function P.MapNow() return WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() or nil end

-- What a draw is made of: the points' places, the joins in order, the second ways, or the roads. rest: as P.Joins'; nil: all in this frame.
-- say: ns.perf.Spread's: what it's at.
function P.Ready(g, cont, mapID, rest, say)
    say = say or function() end
    say("placing points")
    local pr = project(g, cont, mapID, rest)
    if P.CleanOn() then
        say("joins")
        local roads, gaps = P.RoadsOf(g, cont, mapID, pr, P.JoinsOf(g, versionOf(cont), rest), rest, say)
        if roads then return { pr = pr, joins = gaps, paint = { lines = roads }, look = P.RoadLook, clean = true } end
    end
    say("joins and second ways")
    local paint, joins = P.PaintOf(g, cont, versionOf(cont), rest)
    say("placing second ways")
    paint = place(paint, pr, cont, mapID, rest)
    return { pr = pr, joins = joins, paint = paint }
end
-- (26.53.66) The points placed and the joins sorted over a few frames, then drawn: 12 ms in one before, as the map opened.
-- (26.53.192) And what's drawn is what was made ready. It was asked for again as the draw began, and it's kept by your walks: one step taken
-- meanwhile on a path you know, and the joins and the second ways were all worked out anew in that one frame (61 ms, 1 Jan). That step is in the
-- next draw (P.GROW_EVERY).
local readying
function P.DrawSoon()
    if readying then readying.Stop(); readying = nil end
    local mapID = P.MapNow()
    local cont = P.ContOf(mapID)
    local g = graphOf(cont)
    if P.CleanOn() then ns.pathClean.Check(cont) end   -- (made, or made again, if it's due: PathClean.lua)
    if not ns.planJob.On() or not (g and g.x and #g.x > 1) then P.Draw() return end
    local mine
    local version = versionOf(cont)
    mine = ns.perf.Spread(ROW, function(rest, _, _, say) return P.Ready(g, cont, mapID, rest, say) end, function(ok, got)
        if readying ~= mine then return end
        readying = nil
        -- (Another map by now, or the network was tidied meanwhile, its points numbered anew: from the start, with the next look.)
        if P.MapNow() ~= mapID or graphOf(cont) ~= g or versionOf(cont) ~= version then P.last = nil return end
        if ok then P.Draw(got) return end
        -- (26.53.316) It failed (Spread has said so): never all of it again in this one frame. With roads it's made anew without them, as
        -- walked; the walked ones wait for the next change.
        local clean = P.CleanOn() and ns.pathClean.Of(cont)
        if clean and P.roadsBroke ~= clean then P.roadsBroke = clean; P.last = nil end
    end)
    readying = mine
end


-- Draws the walked paths of the map shown. got: P.Ready's; nil: made now, in this frame. -> how many lines, or nil (off, or no map)
function P.Draw(got)
    if readying then readying.Stop(); readying = nil end   -- (both write the same list of points)
    local M = ns.mapOverlay
    local c = M and M.Canvas and M.Canvas()
    if not (c and WorldMapFrame and WorldMapFrame:IsShown() and P.Showing()) then hideAll() return nil end
    local mapID = WorldMapFrame:GetMapID()
    local cont = P.ContOf(mapID)
    local g = graphOf(cont)
    if not (g and g.x and #g.x > 1) then hideAll() return 0 end
    if not host then
        host = CreateFrame("Frame", nil, c)
        host:SetAllPoints(c)
        host:EnableMouse(false)
    end
    -- (0.35.670) In the map's own layer, just over the explored areas and under every pin: "these paths are on
    -- top of all the icons ... is there a way for us to get that under the icons". They were a strata above
    -- the whole map, over the town icons, Questie's and the flight masters. (Flow's route stays on top.)
    host:SetFrameStrata(c:GetFrameStrata())
    local level, how = P.UnderPins(c)
    host:SetFrameLevel(level)
    if P.levelHow ~= how then P.levelHow = how; ns:Log("paths", string.format("drawn at frame level %d (%s; the map's canvas is %d)", level, how, c:GetFrameLevel())) end
    got = got or P.Ready(g, cont, mapID)
    local w, h, scale = c:GetWidth(), c:GetHeight(), M.CanvasScale()
    local col = ns.theme.walked or { 1, 0.95, 0.8 }
    -- (0.35.649: back to how it was before 0.35.634, "go back to the original pathing data and how you
    -- were drawing it": each join a line, bold where walked often.)
    -- (26.51.30) Drawn a slice a frame (P.Continue): the lines on screen from before stay until each is drawn
    -- again or the draw ends. P.shown says this map from the start, so another map chosen meanwhile stops it.
    job = { joins = got.joins, i = 1, n = 0, pr = got.pr, c = c, w = w, h = h, scale = scale, col = col, paint = got.paint, look = got.look, clean = got.clean,
            old = nLines, points = #g.x, cont = cont, map = mapID }
    P.shown = { lines = 0, points = #g.x, cont = cont, map = mapID, drawing = true }
    return P.Continue()
end

-------------------------------------------------------------------------------
-- On and off: a tick in the Flow button's right-click menu on the world map
-- (MapButton.lua, 0.35.810). It was the third round switch in the map's corner;
-- the setting is the same (nav.mapPaths), so everyone keeps their choice.
-------------------------------------------------------------------------------
-- Drawn now: ticked, and the Flow button on the map on.
function P.Showing() return P.On() and ns.mapButton.AllOn() end
-- After a click: drawn anew, made ready over frames as when the map opens (26.53.192: it was all in the click's own).
function P.Again()
    P.last = nil
    if P.MapNow() and P.Showing() then pcall(P.Tick) else hideAll() end
end
function P.Set(on)
    ns.db.nav.mapPaths = on and true or false
    P.AskClean()
    P.Again()
end

-- The map's tick: the lines kept up.
function P.Tick()
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
    tickMark()
    local M = ns.mapOverlay
    if not P.Showing() then
        if nLines > 0 then hideAll() end
        P.last = nil
        return
    end
    local c = M and M.Canvas and M.Canvas()
    local mapID = WorldMapFrame:GetMapID()
    local cont = P.ContOf(mapID)
    local g = graphOf(cont)
    local base = table.concat({ tostring(mapID), c and math.floor(c:GetWidth()) or 0, M and M.CanvasScale and string.format("%.3f", M.CanvasScale()) or 0,
        (ns.nav.graphVersion and ns.nav.graphVersion[cont]) or 0,
        tostring(P.CleanOn()), ns.pathClean and ns.pathClean.gen or 0, ns.trailLevels.gen }, ":")   -- (0.35.634: the clean paths, once made)
    local key = base .. ":" .. (g and #g.x or 0)
    if key == P.last then return end
    if P.last and not P.Due(P.lastBase, base, P.drawnAt, GetTime()) then return end   -- (P.last nil: asked to redraw)
    P.last, P.lastBase, P.drawnAt = key, base, GetTime()
    P.DrawSoon()
    tickMark("what has changed")
end
-- (0.35.801) A full redraw of a continent's paths is 50 ms, up to 200: it ran each time you walked
-- one new trail point with the map open (every half second while you walk). A new point waits for
-- GROW_EVERY seconds; another map, size, zoom or a tidy redraws at once.
P.GROW_EVERY = 10
-- Pure: redraw now? lastBase/base: what's drawn and what's wanted apart from the point count.
function P.Due(lastBase, base, drawnAt, now)
    if lastBase ~= base or not drawnAt then return true end
    return now - drawnAt >= P.GROW_EVERY
end
P.Tick = ns.perf and ns.perf.Wrap and ns.perf.Wrap(ROW, P.Tick) or P.Tick
-- (26.51.30: the slices after the first, on the same row)
P.ContinueTimed = ns.perf and ns.perf.Wrap and ns.perf.Wrap(ROW, P.Continue) or P.Continue

ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    local acc = 0
    local driver = CreateFrame("Frame")
    local turn = ns.turns.Worker(function() return job ~= nil end, function() pcall(P.ContinueTimed) end, { slack = 1 })
    local tickCost = { cost = 0 }
    ns.perf.SetOnUpdate(driver, function(_, dt)
        -- (0.35.570) Another map: the old one's paths go at once, and the new one's are drawn on
        -- the next frame ("it takes it a few seconds for the trails to disappear ... seeing the
        -- old paths on the new map, that looks really bad").
        if P.shown and WorldMapFrame and WorldMapFrame:IsShown() and P.MapChanged(P.shown.map, WorldMapFrame:GetMapID()) then
            hideAll()
            P.shown, P.last = nil, nil
            acc = math.huge
            return
        end
        -- (26.51.30) A draw in progress: its next slice, every frame. The map shut (or the paths turned off)
        -- meanwhile: it stops, and is drawn whole again when the map opens.
        if job then
            if WorldMapFrame and WorldMapFrame:IsShown() and P.Showing() then turn()
            else job, P.last = nil, nil end
        end
        acc = acc + dt
        if acc < ((ns.Lite and ns.Lite()) and 2 or 0.5) then return end   -- lite: every 2 s
        acc = 0
        if WorldMapFrame and WorldMapFrame:IsShown() then ns.turns.Due(function() pcall(P.Tick) end, tickCost) end
    -- (26.53.88: every frame only with the map open)
    end, function() return (job or WorldMapFrame and WorldMapFrame:IsShown()) and 0 or 0.5 end)
end)

-------------------------------------------------------------------------------

function P.Lines()
    local out = { "Flow paths: what you've walked, joined into paths (tracks within " .. ns.nav.JoinRadius() .. " yd join)" }
    local all = ns.db and ns.db.nav and ns.db.nav.graphs or {}
    local conts = {}
    for cont in pairs(all) do conts[#conts + 1] = cont end
    table.sort(conts, function(a, b) return tostring(a) < tostring(b) end)
    for _, cont in ipairs(conts) do
        local g = all[cont]
        if type(g) == "table" and g.x then
            local most = 0
            for i = 1, #g.x do most = math.max(most, (g.w and g.w[i]) or 1) end
            out[#out + 1] = string.format("  continent %s: %d points, %d joins, most walked %dx, %d new since the last tidy%s%s", tostring(cont), #g.x,
                #P.Joins(g), most, g.added or 0,
                g.tidy and string.format("; last tidy %s, %d -> %d (within %d yd)", date("%d %b %H:%M", g.tidy.at or 0), g.tidy.before or 0, g.tidy.after or 0, g.tidy.radius or 0) or "", ns.water.NetWords(cont, g))
        end
    end
    out[#out + 1] = "  on the world map: " .. (P.On() and "shown" or "hidden") .. (P.shown and string.format(" (%d lines last drawn)", P.shown.lines) or "")
    out[#out] = out[#out] .. (P.CleanOn() and ", made clean ticked" or ", as walked")
    local R = P.CleanOn() and P.roadSaid
    if R then
        out[#out + 1] = string.format("  roads at the last draw of continent %s: %s; %.0f of %.0f yd of trails have none within %d yd (%.0f%%)", tostring(R.cont),
            R.fits and "drawn, the rest as walked" or "not drawn, they lack too much: as walked", R.lack, R.all, ns.pathClean.GAP, 100 * R.lack / math.max(1, R.all))
    end
    for _, l in ipairs(ns.pathClean and ns.pathClean.Lines() or {}) do out[#out + 1] = l end
    for _, l in ipairs(ns.water.Lines()) do out[#out + 1] = l end
    return out
end
ns.commands.paths = function(arg)
    arg = (arg or ""):lower():match("^%s*(.-)%s*$")
    if arg == "on" or arg == "off" then
        P.Set(arg == "on")
        ns:Print("walked paths on the world map: " .. (P.On() and "shown" or "hidden"))
        return
    end
    if arg == "clean" then   -- (0.35.634) make the clean paths again now
        local N = ns.nav
        local p = N and N:PlayerPos()
        local PCl = ns.pathClean
        if PCl and p and PCl.Start(p.cont, "asked for") then ns:Print("making the clean paths of this continent again: a moment.")
        else ns:Print("already making them, or nothing walked here yet.") end
        return
    end
    if arg == "tidy" then
        if InCombatLockdown() then ns:Print("after the fight.") return end
        local all = ns.db.nav.graphs or {}
        local n = 0
        for cont in pairs(all) do
            local ok, st = pcall(ns.nav.ConvergeInPlace, cont)
            if ok and st then
                n = n + 1
                ns:Print(string.format("continent %s: %d points -> %d", tostring(cont), st.before, st.after))
            end
        end
        if n == 0 then ns:Print("nothing walked yet to tidy.") end
        P.last = nil
        return
    end
    for i, l in ipairs(P.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow paths on | off | tidy | clean")
end

P.TIP = "Every path Flow learned from your walking, bold where you walk often, faint where you went once. "
    .. "Tracks walked close together join into one (how close: \"Walked tracks join within\"). The arrow follows these paths."
ns:Register("mapLayer", "paths", {
    order = 30,
    label = "Paths you've walked", same = "Show the paths you've walked on the world map",
    tip = P.TIP,
    get = P.On,
    set = P.Set,
    refresh = function() P.Again() end,
})
ns:Register("mapLayer", "pathsClean", {
    order = 31, under = "paths",
    label = "Made clean (roads)", same = "Draw the walked paths made clean (roads)",
    tip = "Your walked paths as roads: tracks side by side as one, wanders off them gone. Off: every track as you walked it. "
        .. "Making them takes a minute or so beside your playing, and waits while you fight; until then the map shows your tracks as you walked them.",
    get = P.CleanOn,
    set = P.SetClean,
    state = function() return P.CleanOn() and ns.pathClean.State() or nil end,
})

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Show the paths you've walked on the world map",
        tip = P.TIP,
        get = P.On, set = P.Set }
end
if ns.settings and ns.settings.AddCheck then
    -- (0.35.634) Off: the trails as walked, every track and every wander.
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Draw the walked paths made clean (roads)",
        tip = "Off as it comes: your trails as walked, each run smoothed. On: the world map draws your walked paths as roads: tracks side by side as one, wanders off them gone, "
            .. "and the ways between places you go (your steps, the NPCs Flow knows, flight masters) bright; the rest faint. "
            .. "Off: every track as you walked it. The arrow follows your trails either way. /flow paths clean makes them again now.",
        get = P.CleanOn,
        set = P.SetClean }
end
