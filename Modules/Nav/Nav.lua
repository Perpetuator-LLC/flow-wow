-- Navigation arrow: points at your next goal (a quest mob, an item source, a
-- turn-in NPC...), with a short sentence and the distance. Left-click for
-- details, right-click to switch to the next goal, Ctrl-drag to move.
--
-- Paths: WoW gives addons no map of walkable ground, so Flow learns it.
-- As you travel, your route is recorded as a network of trail points per
-- continent. When both you and your goal are near known trails, the arrow
-- follows the shortest known trail (A* search) instead of a straight line,
-- so it leads you around hills, rivers and walls the way you've actually
-- walked before. In new places it points straight until it has learned more.
--
-- Goals come from registered providers:
--   ns:Register("navGoal", key, { collect = function() return { goal, ... } end })
--   goal = { key, title, text, details = { lines }, weight = 1,
--            points = { { map = uiMapID, x = 0-1, y = 0-1 }, ... } }

local _, ns = ...
local A = ns.api
local N = {}
ns.nav = N

local SPACING = 15     -- yards between recorded trail points
local SNAP = 8         -- reuse an existing trail point this close
local MAX_EDGE = 45    -- longer jumps are teleports/hearths, not walking
local MAX_NODES = 6000 -- per continent
local CELL = 50        -- spatial grid size (yards)
local ARRIVED = 12     -- yards

local floor, sqrt, atan2 = math.floor, math.sqrt, math.atan2

local function dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return sqrt(dx * dx + dy * dy)
end

-------------------------------------------------------------------------------
-- Positions
-------------------------------------------------------------------------------

-- (26.53.33) What's worked out as if you stood at `spot` in the open world: the game gives no position in a dungeon, and
-- what comes after it is planned from its door ("What's next?", InsideView.lua). fn(...) is run, and what it gives is given
-- on; an error is one here too. Only for that call: everything else goes on knowing where you are.
N.standAt = nil
local function backTo(I, stand, at, ok, ...)
    I.stand, N.standAt = stand, at
    if not ok then error((...), 0) end
    return ...
end
function N.AsIfAt(spot, fn, ...)
    local I = ns.inside
    local stand, at = I.stand, N.standAt
    I.stand, N.standAt = I.OUTSIDE, spot
    return backTo(I, stand, at, pcall(fn, ...))
end
ns:Register("testAside", "as if at", { of = function() return N end, none = { "standAt" } })

function N:PlayerPos()
    local s = N.standAt
    if s then return { map = s.map, x = s.x, y = s.y, cont = s.cont, wx = s.wx, wy = s.wy } end
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return nil end
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    x, y = A.Safe(x), A.Safe(y)
    if not x or not y then return nil end
    local cont, world = C_Map.GetWorldPosFromMapPos(map, pos)
    if not world then return nil end
    local wx, wy = world:GetXY()
    return { map = map, x = x, y = y, cont = cont, wx = wx, wy = wy }
end

-- World position (yards) of a point on a map, as the game works it out.
local function gameToWorld(map, x, y)
    local cont, world = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y))
    if not world then return nil end
    local wx, wy = world:GetXY()
    return cont, wx, wy
end
N._gameToWorld = gameToWorld   -- (tests)

-- A zone map is a flat rectangle of the world: from its corner and its two
-- edges, any point on it is plain arithmetic (no game call, no garbage).
-- Gathering the route turns thousands of spawn spots into world positions,
-- so this matters. Each map is checked against the game on two more points
-- first; a map that doesn't fit keeps asking the game (as before).
local flatMaps = {}
local CHECKS = { { 1, 1 }, { 0.37, 0.71 } }
local function flatMap(map)
    local f = flatMaps[map]
    if f ~= nil then return f end
    f = false
    local c0, ox, oy = gameToWorld(map, 0, 0)
    local c1, ax, ay = gameToWorld(map, 1, 0)
    local c2, bx, by = gameToWorld(map, 0, 1)
    if ox and ax and bx and c0 == c1 and c0 == c2 then
        local t = { cont = c0, ox = ox, oy = oy, ux = ax - ox, uy = ay - oy, vx = bx - ox, vy = by - oy }
        local fits = true
        for _, q in ipairs(CHECKS) do
            local c, wx, wy = gameToWorld(map, q[1], q[2])
            local px, py = ox + q[1] * t.ux + q[2] * t.vx, oy + q[1] * t.uy + q[2] * t.vy
            if not (wx and c == c0 and math.abs(wx - px) < 0.05 and math.abs(wy - py) < 0.05) then fits = false end
        end
        if fits then f = t end
    end
    flatMaps[map] = f
    return f
end

function N:ToWorld(map, x, y)
    -- A spot with no map (an NPC place saved without one): nil, not an error
    -- from the game (it stopped the anvil/forge step finding trainers, 0.35.130).
    map, x, y = tonumber(map), tonumber(x), tonumber(y)
    if not (map and x and y) then return nil end
    local f = flatMap(map)
    if f then return f.cont, f.ox + x * f.ux + y * f.vx, f.oy + x * f.uy + y * f.vy end
    return gameToWorld(map, x, y)
end

-- East/south unit vectors of a map in world space, so world offsets can be
-- turned into a compass bearing without caring how world axes are oriented.
local axes = {}
local function mapAxes(map)
    if not map then return nil end   -- (a spot with no map: no axes, and no nil table key)
    local a = axes[map]
    if a ~= nil then return a or nil end
    local _, ox, oy = N:ToWorld(map, 0, 0)
    local _, ex, ey = N:ToWorld(map, 1, 0)
    local _, sx, sy = N:ToWorld(map, 0, 1)
    if not (ox and ex and sx) then axes[map] = false return nil end
    local el, sl = dist(ex, ey, ox, oy), dist(sx, sy, ox, oy)
    if el == 0 or sl == 0 then axes[map] = false return nil end
    a = { ex = (ex - ox) / el, ey = (ey - oy) / el, sx = (sx - ox) / sl, sy = (sy - oy) / sl }
    axes[map] = a
    return a
end

-- The arrow turns with your character: up = the way you face. (Map-style
-- north-up and "like my minimap" were tried in 0.35.51-0.35.54 and removed:
-- neither turned the way you look.) Add-ons can read your character's
-- facing but not the camera's, so the arrow can't follow the camera as you
-- swing it around your character; it matches your screen whenever the
-- camera is behind you.
function N.ArrowFacing()
    return A.Safe(GetPlayerFacing and GetPlayerFacing())
end
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.arrowTurn, saved.nav.northUp = nil, nil   -- (the removed modes)
end)

-- Bearing (radians clockwise from north) from the player to a world point.

local function bearing(p, wx, wy)
    local a = mapAxes(p.map)
    if not a then return nil end
    local dx, dy = wx - p.wx, wy - p.wy
    local east = dx * a.ex + dy * a.ey
    local south = dx * a.sx + dy * a.sy
    return atan2(east, -south)
end

-- East / south offset in yards from the player to a world point (minimap pin).
function N:Offset(p, wx, wy)
    local a = mapAxes(p.map)
    if not a then return nil end
    local dx, dy = wx - p.wx, wy - p.wy
    return dx * a.ex + dy * a.ey, dx * a.sx + dy * a.sy
end
-- And back: the world point that many yards east and south of the player (AreaTip.lua).
function N.FromOffset(p, east, south)
    local a = mapAxes(p.map)
    if not a then return nil end
    return p.wx + east * a.ex + south * a.sx, p.wy + east * a.ey + south * a.sy
end

local COMPASS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local function compass(b)
    local i = floor(((b % (2 * math.pi)) / (2 * math.pi)) * 8 + 0.5) % 8
    return COMPASS[i + 1]
end

-------------------------------------------------------------------------------
-- Learned trails
-------------------------------------------------------------------------------

local grids = {}  -- runtime spatial index per continent (not saved)
-- (26.51.29) A grid square's key: a number, not "x:y" (5,700 strings were made at the first look after
-- every reload). Unique while |cy| < N.CELL_ROW: a continent is some 800 squares across.
N.CELL_ROW = 100000
local function gridKey(cx, cy) return cx * N.CELL_ROW + cy end
N.GridKey = gridKey   -- (tests)

-- (26.51.29) The network is no longer thinned here. The tidy thins as it joins (N.Converge), and it
-- runs a slice a frame (N.ScheduleTidy) after login when you've walked since the last one, after
-- N.TIDY_EVERY new points, and on a full network. Here it ran in one frame at the first look at a
-- continent after every reload, because its "thinned at this count" mark wasn't saved: 5,700 points
-- of Kalimdor, 50 to 60 ms, in the arrow's "the way: the rest" part (x55 sessions) and the long
-- frames after login. It took out one point or none ("5677 -> 5676"): the tidy had thinned it already.
local function graph(cont)
    local all = ns.db.nav.graphs
    local g = all[cont]
    if not g then
        g = { x = {}, y = {}, adj = {} }
        all[cont] = g
    end
    if not grids[cont] then
        local grid, gx, gy = {}, g.x, g.y
        for i = 1, #gx do
            local k = gridKey(floor(gx[i] / CELL), floor(gy[i] / CELL))
            local cell = grid[k]
            if not cell then cell = {}; grid[k] = cell end
            cell[#cell + 1] = i
        end
        grids[cont] = grid
    end
    return g, grids[cont]
end
N._graph = graph   -- (tests)
-- (tests) The grid is made again at the next look, as after a reload.
function N._ForgetGrid(cont) grids[cont] = nil end

local NO_CELL = {}
local function nearestNode(cont, x, y, radius)
    local g, grid = graph(cont)
    local cx, cy, r = floor(x / CELL), floor(y / CELL), math.ceil(radius / CELL)
    local best, bestD
    for i = cx - r, cx + r do
        for j = cy - r, cy + r do
            for _, n in ipairs(grid[gridKey(i, j)] or NO_CELL) do
                local d = dist(x, y, g.x[n], g.y[n])
                if d <= radius and (not bestD or d < bestD) then best, bestD = n, d end
            end
        end
    end
    return best, bestD
end
N.NearestPoint = nearestNode   -- (Water.lua's diagnostics, tests)

-- (0.35.630) A full network learned nothing, without a word: until 0.35.550 Kalimdor filled up in
-- Mulgore and the Barrens, and Stonetalon was never kept. Now it's said (the log, Flow's problems
-- list) and the tracks are joined at once to make room.
N.fullTold = {}
-- (0.35.801) "Too many calculations while recording": Kalimdor was full and joining its tracks made no
-- room (6000 -> 6000), but each tidy said there was room again, so the next step you took filled it,
-- and it was joined again: 6000 points, every five seconds, with a world map redraw after each. Now a
-- tidy that doesn't make N.ROOM of the network free leaves it marked stuck (g.stuck), and a stuck
-- network isn't tidied again until the join radius changes or you ask (/flow paths tidy).
N.ROOM = 0.05   -- share of MAX_NODES a tidy must free to count as room
-- Pure: what a tidy of `before` points to `after` did, with `max` the cap: "room" (enough free to
-- learn again), "some" (fewer points, still nearly full), "none" (no fewer).
function N.TidyOutcome(before, after, max)
    if after >= before then return "none" end
    if after <= max * (1 - N.ROOM) then return "room" end
    return "some"
end
-- Pure: is this network stuck full at this join radius (a tidy now would change nothing)?
function N.StuckFull(g, count, radius)
    local s = type(g) == "table" and g.stuck
    return type(s) == "table" and s.radius == radius and (count or 0) >= (s.count or math.huge) or false
end
function N.NoteFull(cont, count)
    if N.fullTold[cont] then return end
    N.fullTold[cont] = true
    local all = ns.db and ns.db.nav and ns.db.nav.graphs
    local stuck = N.StuckFull(all and all[cont], count, N.JoinRadius())
    local text = string.format("the trail network of continent %s is full (%d points): nothing new is learned there until it's tidied%s",
        tostring(cont), count, stuck and " (joining its tracks made no room: a wider join would: right-click the Flow button on the world map, The path)" or "")
    ns:Log("nav", text)
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "trails", "continent " .. tostring(cont), "full: " .. count .. " points" .. (stuck and ", a tidy made no room" or "")) end
    if N.ScheduleTidy and not stuck then N.ScheduleTidy(cont) end
end

local function addNode(cont, x, y)
    local g, grid = graph(cont)
    if #g.x >= MAX_NODES then N.NoteFull(cont, #g.x) return nil end
    local n = #g.x + 1
    g.x[n], g.y[n] = floor(x * 10) / 10, floor(y * 10) / 10
    local k = gridKey(floor(x / CELL), floor(y / CELL))
    grid[k] = grid[k] or {}
    table.insert(grid[k], n)
    return n
end

local function link(g, a, b)
    g.adj[a] = g.adj[a] or {}
    g.adj[b] = g.adj[b] or {}
    for _, v in ipairs(g.adj[a]) do if v == b then return end end
    N.joins = N.joins + 1
    if N.noPath then N.NoPathJoin(g, a, b) end
    table.insert(g.adj[a], b)
    table.insert(g.adj[b], a)
end

-------------------------------------------------------------------------------
-- How long each stretch takes, and thinning (0.35.286)
-------------------------------------------------------------------------------
-- "You're capturing where I go and the time, so you could connect the points
-- and collapse them, right?" Flow kept the points and their joins, no time,
-- and never tidied. Now:
--   * each join remembers the quickest you've covered it, in seconds on foot.
--     (26.53.225) That says one thing now: where it was longer than the join's
--     length at a run, the ground there is slow (steep, winding) and the search
--     counts it dearer. It never makes a stretch cheaper, and a road walked
--     before you had a mount is as good as one ridden. What is kept from then on
--     is the yards you ran between the two points over N.RUN, whatever carried
--     you and however long you stood. Water has its own price: Water.lua.
--   * when a continent's network is nearly full, points in the middle of a
--     straight run are taken out and their neighbours joined, so the same
--     ground takes fewer points and there's room to learn new places.
N.RUN = 7                 -- yards a second on foot: an untimed stretch counts as this
N.SLOWEST, N.FASTEST = 2, 40   -- yards a second: outside this a time isn't travel
N.COST_MAX = 4            -- slow ground counts as this many times its length at most
N.THIN_AT = 0.8           -- (no longer read: the tidy thins, 26.51.29) a continent this full was thinned at a look
N.THIN_GAP, N.THIN_OFF = 45, 2.5   -- a join after thinning is at most this long; a point this near the line is "on" it

-- Pure: the seconds worth keeping for a stretch of d yards walked in `sec`,
-- or nil when that wasn't travel.
function N.EdgeSeconds(d, sec)
    if type(d) ~= "number" or type(sec) ~= "number" or sec <= 0 or d <= 0 then return nil end
    local speed = d / sec
    if speed < N.SLOWEST or speed > N.FASTEST then return nil end
    return floor(sec * 10 + 0.5) / 10
end
-- Pure: what a stretch of d yards costs the search, in yards of dry ground at your usual speed: its length, more where
-- it's slow ground (sec: the quickest it was covered, on foot), and a swim as what you'd ride or run in that time.
-- wet: how much of it is water, 0 to 1 (nil: none); weight: a yard of water in yards of dry ground (Water.lua)
function N.EdgeCost(d, sec, wet, weight)
    local dry = d
    if sec and sec * N.RUN > d then dry = math.min(d * N.COST_MAX, sec * N.RUN) end
    if wet and wet > 0 then return dry * (1 - wet) + d * wet * weight end
    return dry
end
local function edgeTime(g, a, b)
    if a > b then a, b = b, a end
    return g.t and g.t[a] and g.t[a][b] or nil
end
local function setEdgeTime(g, a, b, sec)
    if a > b then a, b = b, a end
    g.t = g.t or {}
    g.t[a] = g.t[a] or {}
    local old = g.t[a][b]
    if not old or sec < old then g.t[a][b] = sec end
end
N._edgeTime, N._setEdgeTime = edgeTime, setEdgeTime   -- (tests)

-- (0.35.930) Joining a continent's walked tracks (N.Converge, N.Thin, N.Forget) took 100 ms and more
-- in one frame (x24 on 0.35.924, about 5700 points on Kalimdor). As the tidy after login or after 300
-- new points it runs as a job of its own (N.ScheduleTidy), and these loops stop for the next frame
-- once N.TIDY_MS have gone. Anywhere else (a test, /flow paths tidy) they never stop.
N.TIDY_MS = 4
local tidyCo                 -- the tidy's coroutine while one runs
local tidyClock = debugprofilestop or function() return 0 end
local tidyStart, tidyCount = 0, 0
local function tidyPause()
    tidyCount = tidyCount + 1
    if tidyCount % 8 ~= 0 or not tidyCo or coroutine.running() ~= tidyCo then return end
    if tidyClock() - tidyStart >= (N.tidyShare or N.TIDY_MS) then
        coroutine.yield()
        tidyStart = tidyClock()
    end
end

-- Pure: a thinned copy of a network ({ x, y, adj, indoor, t }) and how many
-- points went. A point goes when it has exactly two neighbours that aren't
-- joined already, lies on the line between them (within `off` yards), isn't
-- indoors, and the new join is at most `gap` long. Times add up.
function N.Thin(g, gap, off)
    gap, off = gap or N.THIN_GAP, off or N.THIN_OFF
    local count = #g.x
    local adj, times = {}, {}
    for a = 1, count do
        tidyPause()
        adj[a] = {}
        for _, b in ipairs(g.adj[a] or {}) do adj[a][b] = true end
    end
    for a, row in pairs(g.t or {}) do
        tidyPause()
        for b, sec in pairs(row) do times[a .. ":" .. b] = sec end
    end
    local function key(a, b) if a > b then a, b = b, a end return a .. ":" .. b end
    local gone, removed = {}, 0
    for b = 1, count do
        tidyPause()
        if not (g.indoor and g.indoor[b]) then
            local nb = {}
            for k in pairs(adj[b]) do nb[#nb + 1] = k end
            if #nb == 2 then
                local a, c = nb[1], nb[2]
                local ax, ay, cx, cy = g.x[a], g.y[a], g.x[c], g.y[c]
                local len = dist(ax, ay, cx, cy)
                if not adj[a][c] and len <= gap and len > 0 then
                    -- How far b lies from the line a-c.
                    local away = math.abs((cx - ax) * (ay - g.y[b]) - (ax - g.x[b]) * (cy - ay)) / len
                    if away <= off then
                        adj[a][b], adj[c][b], adj[b] = nil, nil, {}
                        adj[a][c], adj[c][a] = true, true
                        local t1, t2 = times[key(a, b)], times[key(b, c)]
                        if t1 and t2 then times[key(a, c)] = t1 + t2 end
                        times[key(a, b)], times[key(b, c)] = nil, nil
                        gone[b] = true
                        removed = removed + 1
                    end
                end
            end
        end
    end
    local out = { x = {}, y = {}, adj = {} }
    local map = {}
    for i = 1, count do
        tidyPause()
        if not gone[i] then
            local m = #out.x + 1
            out.x[m], out.y[m], map[i] = g.x[i], g.y[i], m
            if g.w and g.w[i] then out.w = out.w or {}; out.w[m] = g.w[i] end   -- (0.35.550: how often it was walked)
            if g.indoor and g.indoor[i] then out.indoor = out.indoor or {}; out.indoor[m] = true end
        end
    end
    for a = 1, count do
        tidyPause()
        if not gone[a] then
            local list = {}
            for b in pairs(adj[a]) do list[#list + 1] = map[b] end
            table.sort(list)
            if #list > 0 then out.adj[map[a]] = list end
        end
    end
    for k, sec in pairs(times) do
        tidyPause()
        local a, b = k:match("^(%d+):(%d+)$")
        a, b = map[tonumber(a)], map[tonumber(b)]
        if a and b then
            if a > b then a, b = b, a end
            out.t = out.t or {}
            out.t[a] = out.t[a] or {}
            out.t[a][b] = sec
        end
    end
    return out, removed
end
-- Thins a saved network where it lies (everything else kept on it stays).
-- (26.52.16) Fewer points are new numbers: it says so (N.NetworkChanged), for the continent given or
-- the saved one this network is.
function N.ThinInPlace(g, cont)
    local thin, removed = N.Thin(g)
    if removed > 0 then
        g.x, g.y, g.adj, g.indoor, g.t, g.w = thin.x, thin.y, thin.adj, thin.indoor, thin.t, thin.w
        if cont == nil then
            for c, saved in pairs(ns.db and ns.db.nav and ns.db.nav.graphs or {}) do
                if saved == g then cont = c end
            end
        end
        if cont ~= nil and N.NetworkChanged then N.NetworkChanged(cont, string.format("thinned: %d point(s) out", removed)) end
    end
    return removed
end

-------------------------------------------------------------------------------
-- Converging walked tracks into paths (0.35.550)
--
-- "Where I walk, the natural paths should get a line, and then it should just
-- converge on ... the center of all those points ... have it be somewhat
-- configurable ... and then the data set becomes very small. It's just
-- walkable paths across the game." Each point remembers how often a walk
-- passed through it (g.w). Points closer than the join radius become one, at
-- their weighted average, so tracks walked side by side meet in the middle
-- and the busier one pulls hardest. Indoor and outdoor points never join (a
-- cave under a road). A point that just took in others and has two neighbours
-- is eased toward their middle, so a converged path is a line, not a zigzag;
-- then straight runs are thinned as before.
-------------------------------------------------------------------------------
N.JOIN_DEFAULT, N.JOIN_MIN, N.JOIN_MAX = 16, 8, 40   -- yards: how close tracks join
N.TIDY_EVERY = 300   -- new points on a continent before its tracks are joined again
N.graphVersion = {}  -- [continent] = bumped when its network is rebuilt (the map's drawing cache)
function N.JoinRadius()
    local r = tonumber(ns.db and ns.db.nav and ns.db.nav.pathJoin) or N.JOIN_DEFAULT
    return math.max(N.JOIN_MIN, math.min(N.JOIN_MAX, r))
end
-- Pure: 1 to n by weight(i) (nil: left out), the least first (desc: the most), those of one weight in their order.
function N.ByWeight(n, weight, desc)
    local has, ws, out = {}, {}, {}
    for i = 1, n do
        tidyPause()
        local w = weight(i)
        if w then
            if not has[w] then has[w] = {}; ws[#ws + 1] = w end
            has[w][#has[w] + 1] = i
        end
    end
    table.sort(ws, function(a, b) if desc then return a > b end return a < b end)
    for _, w in ipairs(ws) do
        for _, i in ipairs(has[w]) do tidyPause(); out[#out + 1] = i end
    end
    return out
end
-- Pure: a converged copy of a network ({ x, y, adj, indoor, t, w }) and what happened
-- ({ before, joined, after, radius }).
function N.Converge(g, radius)
    radius = radius or N.JOIN_DEFAULT
    local count = #g.x
    local function wOf(i) return (g.w and g.w[i]) or 1 end
    -- (26.53.55: the most walked first, then as recorded, by weight: a sort of 6000 points can't stop halfway for the next frame.)
    local order = N.ByWeight(count, wOf, true)
    local cell = math.max(radius, 1)
    local grid, of = {}, {}
    -- (0.35.930) A cell's key is a number: "a:b" made nine strings a point, 50,000 on Kalimdor.
    local function cellKey(a, b) return (a + 1048576) * 2097152 + (b + 1048576) end
    local none = {}
    local cx, cy, cw, sx, sy, cin, members = {}, {}, {}, {}, {}, {}, {}
    for _, i in ipairs(order) do
        tidyPause()
        local x, y, wi = g.x[i], g.y[i], wOf(i)
        local ind = (g.indoor and g.indoor[i]) and true or false
        local gx, gy = floor(x / cell), floor(y / cell)
        local best, bestD
        for a = gx - 1, gx + 1 do
            for b = gy - 1, gy + 1 do
                for _, c in ipairs(grid[cellKey(a, b)] or none) do
                    if cin[c] == ind then
                        local d = dist(x, y, cx[c], cy[c])
                        if d <= radius and (not bestD or d < bestD) then best, bestD = c, d end
                    end
                end
            end
        end
        if best then
            sx[best], sy[best], cw[best] = sx[best] + x * wi, sy[best] + y * wi, cw[best] + wi
            cx[best], cy[best] = sx[best] / cw[best], sy[best] / cw[best]
            members[best] = members[best] + 1
            of[i] = best
        else
            local c = #cx + 1
            cx[c], cy[c], cw[c], sx[c], sy[c], cin[c], members[c] = x, y, wi, x * wi, y * wi, ind, 1
            local k = cellKey(gx, gy)
            grid[k] = grid[k] or {}
            table.insert(grid[k], c)
            of[i] = c
        end
    end
    -- Joins between the new points; a join keeps the quickest time.
    local adj, times = {}, {}
    for c = 1, #cx do adj[c] = {} end
    for a = 1, count do
        tidyPause()
        for _, b in ipairs(g.adj[a] or {}) do
            local ca, cb = of[a], of[b]
            if ca and cb and ca ~= cb then
                adj[ca][cb], adj[cb][ca] = true, true
                local t = edgeTime(g, a, b)
                if t then
                    local k = math.min(ca, cb) .. ":" .. math.max(ca, cb)
                    if not times[k] or t < times[k] then times[k] = t end
                end
            end
        end
    end
    -- Ease the points that just took others in onto the line between their two neighbours.
    local nx, ny = {}, {}
    for c = 1, #cx do
        tidyPause()
        nx[c], ny[c] = cx[c], cy[c]
        if members[c] > 1 and not cin[c] then
            local nb = {}
            for k in pairs(adj[c]) do nb[#nb + 1] = k end
            if #nb == 2 then
                nx[c] = (cx[c] + (cx[nb[1]] + cx[nb[2]]) / 2) / 2
                ny[c] = (cy[c] + (cy[nb[1]] + cy[nb[2]]) / 2) / 2
            end
        end
    end
    local out = { x = {}, y = {}, adj = {}, w = {} }
    for c = 1, #cx do
        tidyPause()
        out.x[c], out.y[c], out.w[c] = floor(nx[c] * 10 + 0.5) / 10, floor(ny[c] * 10 + 0.5) / 10, cw[c]
        if cin[c] then out.indoor = out.indoor or {}; out.indoor[c] = true end
        local list = {}
        for k in pairs(adj[c]) do list[#list + 1] = k end
        table.sort(list)
        if #list > 0 then out.adj[c] = list end
    end
    for k, sec in pairs(times) do
        tidyPause()
        local a, b = k:match("^(%d+):(%d+)$")
        a, b = tonumber(a), tonumber(b)
        out.t = out.t or {}
        out.t[a] = out.t[a] or {}
        out.t[a][b] = sec
    end
    local thin = N.Thin(out)
    return thin, { before = count, joined = #cx, after = #thin.x, radius = radius }
end

local lastNode, lastCont, lastIndoor
-- (26.53.225) The yards you've run since lastNode (nil: not known, or some of it was a swim), and the last look's time and speed.
local ran = { yd = nil, at = nil, speed = 0 }
-- Pure: some more of it. speed: now; was: at the last look, secs ago
function N.RanOn(yd, was, speed, secs)
    if not yd or secs > 2 then return nil end
    return yd + (was + speed) / 2 * secs
end
local function record(p)
    local speed, at = ns.going.Speed() or 0, GetTime()
    ran.yd = not ns.going.Swimming() and N.RanOn(ran.yd, ran.speed, speed, at - (ran.at or at)) or nil
    ran.at, ran.speed = at, speed
    if ns.going.Air() then lastNode = nil return end
    -- (0.35.930) Its tracks are being joined (N.TidyJob): new points would be numbered for the old network.
    if N.tidying ~= nil and N.tidying == p.cont then lastNode, ran.yd = nil, nil return end
    if speed == 0 then return end
    if lastCont ~= p.cont then lastNode, lastCont = nil, p.cont end
    local g = graph(p.cont)
    if lastNode then
        local d = dist(p.wx, p.wy, g.x[lastNode], g.y[lastNode])
        if d < SPACING then return end
        if d > MAX_EDGE then lastNode, ran.yd = nil, nil end
    end
    local n = nearestNode(p.cont, p.wx, p.wy, SNAP)
    if not n then
        n = addNode(p.cont, p.wx, p.wy)
        -- (0.35.550: enough new ground and the tracks are joined again: N.ConvergeInPlace.)
        if n then
            g.added = (g.added or 0) + 1
            if g.added >= N.TIDY_EVERY and N.ScheduleTidy then N.ScheduleTidy(p.cont) end
        end
    end
    -- (0.35.550) How often a walk passed through it: busy paths pull hardest when tracks join.
    if n and n ~= lastNode then
        g.w = g.w or {}
        g.w[n] = (g.w[n] or 0) + 1
    end
    -- Caves and buildings: trail points walked indoors are marked, and the
    -- spot where you went from outdoors to indoors is kept as an entrance.
    local indoor = IsIndoors and IsIndoors() or false
    if n and indoor then g.indoor = g.indoor or {}; g.indoor[n] = true end
    if indoor and lastIndoor == false then N:AddEntrance(p) end
    lastIndoor = indoor
    if n and lastNode and n ~= lastNode then
        link(g, lastNode, n)
        local sec = ran.yd and N.EdgeSeconds(dist(g.x[lastNode], g.y[lastNode], g.x[n], g.y[n]), ran.yd / N.RUN)
        if sec then setEdgeTime(g, lastNode, n, sec) end
    end
    if n and n ~= lastNode then ran.yd = 0 end
    lastNode = n or lastNode
end

-- (0.35.818) "continent 1: full: 6000 points, a tidy made no room": Kalimdor was walked so widely
-- that joining tracks freed nothing (6000 -> 6000), so from 07 Dec 11:14 nothing new was learned
-- there, all day. A full network now forgets what it knows least: first the tips of tracks walked
-- once (a spur off the road, eaten back from its end, the oldest first), then, if that isn't
-- enough, the least-walked points anywhere. Busy paths stay; room comes back for new ground.
N.FORGET = 0.10   -- share of MAX_NODES left free after forgetting
-- Pure: a copy of a network ({ x, y, adj, indoor, t, w }) without `count` of its least-walked
-- points, and how many went.
function N.Forget(g, count)
    local n = #g.x
    count = math.min(count or 0, n)
    if count <= 0 then return g, 0 end
    local function wOf(i) return (g.w and g.w[i]) or 1 end
    local deg, gone, removed = {}, {}, 0
    for i = 1, n do deg[i] = #(g.adj[i] or {}) end
    local function drop(i)
        gone[i], removed = true, removed + 1
        for _, b in ipairs(g.adj[i] or {}) do if not gone[b] then deg[b] = deg[b] - 1 end end
    end
    -- Tips of tracks walked once, eaten back from their ends (a queue: each one gone may make the next a tip).
    local queue, head, queued = {}, 1, {}
    for i = 1, n do if wOf(i) <= 1 and deg[i] <= 1 then queue[#queue + 1] = i; queued[i] = true end end
    while removed < count and head <= #queue do
        tidyPause()
        local i = queue[head]
        head = head + 1
        if not gone[i] then
            drop(i)
            for _, b in ipairs(g.adj[i] or {}) do
                if not gone[b] and not queued[b] and wOf(b) <= 1 and deg[b] <= 1 then queue[#queue + 1] = b; queued[b] = true end
            end
        end
    end
    -- Not enough: the least walked anywhere (fewest joins, then the oldest, first).
    if removed < count then
        local order = N.ByWeight(n, function(i) return not gone[i] and wOf(i) + deg[i] / 4096 or nil end)
        for _, i in ipairs(order) do
            if removed >= count then break end
            drop(i)
        end
    end
    local map, out = {}, { x = {}, y = {}, adj = {}, w = {} }
    for i = 1, n do
        tidyPause()
        if not gone[i] then
            local m = #out.x + 1
            map[i] = m
            out.x[m], out.y[m], out.w[m] = g.x[i], g.y[i], g.w and g.w[i] or nil
            if g.indoor and g.indoor[i] then out.indoor = out.indoor or {}; out.indoor[m] = true end
        end
    end
    for i = 1, n do
        tidyPause()
        if map[i] then
            local list = {}
            for _, b in ipairs(g.adj[i] or {}) do if map[b] then list[#list + 1] = map[b] end end
            table.sort(list)
            if #list > 0 then out.adj[map[i]] = list end
        end
    end
    for a, row in pairs(g.t or {}) do
        for b, sec in pairs(row) do
            local ma, mb = map[a], map[b]
            if ma and mb then
                local lo, hi = math.min(ma, mb), math.max(ma, mb)
                out.t = out.t or {}
                out.t[lo] = out.t[lo] or {}
                out.t[lo][hi] = sec
            end
        end
    end
    return out, removed
end

-- Joins a continent's walked tracks into paths where they lie (N.Converge).
-- -> what happened, or nil (nothing learned there)
function N.ConvergeInPlace(cont, radius)
    local all = ns.db and ns.db.nav and ns.db.nav.graphs
    local g = all and all[cont]
    if not (g and g.x and #g.x > 0) then return nil end
    radius = radius or N.JoinRadius()
    local out, st = N.Converge(g, radius)
    g.added = 0
    g.tidy = { at = time(), before = st.before, after = st.after, radius = radius }
    -- (0.35.801) No fewer points: nothing is changed (no new numbers, no map redraw), and a full
    -- network stays told, marked stuck at this radius (N.NoteFull).
    local outcome = N.TidyOutcome(st.before, st.after, MAX_NODES)
    -- (0.35.818) Joining made no room on a full network: the least-walked points are forgotten
    -- (N.Forget) until N.FORGET of it is free, so new ground is learned again.
    if outcome ~= "room" and st.before >= MAX_NODES * (1 - N.ROOM) then
        local base = outcome == "none" and g or out
        local need = #base.x - floor(MAX_NODES * (1 - N.FORGET))
        if need > 0 then
            -- (As a job it may stop for the next frame, which it can't do inside a pcall: an error
            -- there ends the job, N.TidyJob.)
            local okF, kept, forgot
            if tidyCo and coroutine.running() == tidyCo then okF, kept, forgot = true, N.Forget(base, need)
            else okF, kept, forgot = pcall(N.Forget, base, need) end
            if okF and kept and forgot > 0 then
                out, st.forgot, st.after = kept, forgot, #kept.x
                outcome = N.TidyOutcome(st.before, st.after, MAX_NODES)
                g.tidy.after, g.tidy.forgot = st.after, forgot
                ns:Log("nav", string.format("trails: continent %s was full and joining made no room: forgot the %d least-walked point(s) (%d left)",
                    tostring(cont), forgot, st.after))
            end
        end
    end
    st.outcome = outcome
    if ns.perf and ns.perf.Idle then ns.perf.Idle("trails: joining walked tracks", outcome ~= "none") end
    if outcome == "room" then g.stuck = nil
    elseif st.before >= MAX_NODES * (1 - N.ROOM) then g.stuck = { count = st.after, radius = radius } end
    ns:Log("nav", string.format("trails: joined walked tracks on continent %s: %d points -> %d (tracks within %d yd)%s",
        tostring(cont), st.before, st.after, radius, g.stuck and ": still full, not tidied again at this radius" or ""))
    if outcome == "none" then return st end
    g.x, g.y, g.adj, g.indoor, g.t, g.w = out.x, out.y, out.adj, out.indoor, out.t, out.w
    if not g.stuck then N.fullTold[cont] = nil end   -- (room again: a full network is told again)
    -- (The points' numbers changed: everything holding the old ones goes, the arrow's trail too.)
    N.NetworkChanged(cont, string.format("tidy: %d points -> %d", st.before, st.after))
    return st
end
-- (0.35.930) One tidy as a job: -> step(), which does the next slice of it (about N.TIDY_MS) and
-- says done, ok, and what N.ConvergeInPlace said (or its error). The network is replaced in one
-- step, at the end; until then routes and the map use the old one. While it runs, walking on that
-- continent isn't recorded (N.tidying): new points would be numbered for the old network.
function N.TidyJob(cont)
    local co = coroutine.create(function() return N.ConvergeInPlace(cont) end)
    return function()
        tidyCo, N.tidying = co, cont
        tidyStart, N.tidyShare = tidyClock(), ns.turns.Share(N.TIDY_MS)
        local ok, res = coroutine.resume(co)
        tidyCo = nil
        local done = not ok or coroutine.status(co) == "dead"
        if done then N.tidying = nil end
        return done, ok, res
    end
end
-- Later, out of a fight, a slice each frame.
local tidyWaiting, tidyJobs, tidyNow = {}, {}, nil
local tidyStep, tidyFrame
local function runTidies(self)
    if ns.InFight() then return end   -- (a fight first; the old network serves meanwhile)
    if ns.Paused() then self:Hide() return end   -- (in a dungeon: goes on when you're out, below)
    if not tidyNow then
        local cont = table.remove(tidyJobs, 1)
        if not cont then self:Hide() return end
        tidyNow = { cont = cont, step = N.TidyJob(cont), frames = 0 }
    end
    tidyNow.frames = tidyNow.frames + 1
    local done, ok, res = tidyStep(tidyNow.step)
    if done then
        if not ok then
            ns:Log("nav", "trails: joining walked tracks on continent " .. tostring(tidyNow.cont) .. " failed: " .. tostring(res))
            ns.problems.Job("joining walked tracks", res)
        else ns:Log("nav", string.format("trails: continent %s joined over %d frame(s)", tostring(tidyNow.cont), tidyNow.frames)) end
        tidyWaiting[tidyNow.cont] = nil
        tidyNow = nil
    end
end
function N.ScheduleTidy(cont)
    if tidyWaiting[cont] then return end
    tidyWaiting[cont] = true
    tidyStep = tidyStep or ns.perf.Wrap("trails: joining walked tracks", function(step) return step() end)
    if not tidyFrame then
        tidyFrame = CreateFrame("Frame")
        tidyFrame:Hide()
        ns.perf.SetOnUpdate(tidyFrame, ns.turns.Worker(function() return tidyFrame:IsShown() end,
            function() runTidies(tidyFrame) end, { slack = 1 }))
    end
    tidyJobs[#tidyJobs + 1] = cont
    C_Timer.After(1, function() tidyFrame:Show() end)
end
ns:Register("insidePause", "trails", { went = function() if tidyFrame and (tidyNow or #tidyJobs > 0) then tidyFrame:Show() end end })
-- Pure: is a continent's network tidied after login? Walked since its last tidy, or (0.35.818)
-- left stuck full by an older Flow: the tidy now forgets enough to learn again.
function N.TidyAtLogin(g)
    return type(g) == "table" and type(g.x) == "table" and #g.x > 0 and (g.added == nil or g.added > 0 or g.stuck ~= nil) or false
end
-- After login: each continent walked since its last tidy, one at a time.
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) then return end
    ns.startUp.Queue("trails: tidy", "rest", function()
        local all = ns.db and ns.db.nav and ns.db.nav.graphs or {}
        local delay = 0
        for cont, g in pairs(all) do
            if N.TidyAtLogin(g) then
                C_Timer.After(delay, function() N.ScheduleTidy(cont) end)
                delay = delay + 0.5
            end
        end
    end, 2, { after = "route" })
end)

-------------------------------------------------------------------------------
-- Shortest known trail (A*)
-------------------------------------------------------------------------------

local function heapPush(h, node, f)
    local i = #h + 1
    h[i] = { node, f }
    while i > 1 do
        local parent = floor(i / 2)
        if h[parent][2] <= h[i][2] then break end
        h[parent], h[i] = h[i], h[parent]
        i = parent
    end
end

local function heapPop(h)
    local top = h[1]
    local last = table.remove(h)
    if #h > 0 then
        h[1] = last
        local i = 1
        while true do
            local l, r, s = i * 2, i * 2 + 1, i
            if h[l] and h[l][2] < h[s][2] then s = l end
            if h[r] and h[r][2] < h[s][2] then s = r end
            if s == i then break end
            h[i], h[s] = h[s], h[i]
            i = s
        end
    end
    return top[1]
end

-- (26.52.47) A search that finds no way looks at every point it can reach before it says so: thousands, up to
-- 38 ms in one frame, and the arrow asked again each second with the same answer (24 Dec, down from Thunder
-- Bluff). What it could reach is kept: from any point in there to any point outside it there's no way, until
-- the network, the drops, or a new join between the two says otherwise.
N.noPath = nil   -- { g, ver, drops, seen = { [point] = true } }
function N.NoPathKnown(m, g, ver, drops, s, t)
    return (m and m.g == g and m.ver == ver and m.drops == drops and m.seen[s] and not m.seen[t]) or false
end
-- A new join a-b in network g: one between inside and outside ends the answer, unless the outside point is
-- brand new (the next step of the trail you're walking now): then it's inside too.
N.joins = 0   -- how many joins were made, for a search that stood still meanwhile
function N.NoPathJoin(g, a, b)
    local m = N.noPath
    if not m or m.g ~= g then return end
    local ina, inb = m.seen[a], m.seen[b]
    if (ina and inb) or not (ina or inb) then return end
    local out = ina and b or a
    if #(g.adj[out] or {}) == 0 then m.seen[out] = true else N.noPath = nil end
end
-- -> the points from s to t and their yards (or nil, nil), and how many points were looked at
-- rest (26.53.143): called every N.SEARCH_REST points, for a search spread over frames (never inside a pcall). When the
-- network was replaced while it stood still, or a drop learned, its points are old: nil, nil, and false for "not known".
N.SEARCH_REST = 50
-- lean (26.53.225): { cells = { [Water.lua's square] = true }, by = share }: what ground there counts as (the way you're on, a little less).
-- -> also what the way costs: yards of dry ground at your usual speed
local function astar(cont, s, t, rest, lean)
    local g = graph(cont)
    local ver, drops = N.graphVersion[cont] or 0, ns.drops and ns.drops.gen
    if N.NoPathKnown(N.noPath, g, ver, drops, s, t) then return nil, nil, 0 end
    local tx, ty = g.x[t], g.y[t]
    local open, gScore, came, closed, joins = {}, { [s] = 0 }, {}, {}, N.joins
    -- (Costs are in yards of dry ground at your usual speed: N.EdgeCost. The guess to the end is the straight line at the
    -- least a yard can count, so the search stays exact. Until 26.53.225 that was half, for the quick times: twice the points.)
    local WA = ns.water
    local water = WA.For(cont)
    local least = (water and math.min(1, water.weight) or 1) * (lean and math.min(1, lean.by) or 1)
    heapPush(open, s, dist(g.x[s], g.y[s], tx, ty) * least)
    -- (0.35.728) A join up a cliff you once fell down (or down one that would hurt) isn't taken
    -- (Drops.lua). Nil when the continent has no drop: nothing more to check.
    local allowed = ns.drops and ns.drops.EdgeTest and ns.drops.EdgeTest(cont)
    local steps = 0
    while #open > 0 do
        steps = steps + 1
        if steps > 20000 then return nil, nil, steps end
        if rest and steps % N.SEARCH_REST == 0 then
            rest()
            if graph(cont) ~= g or (N.graphVersion[cont] or 0) ~= ver or (ns.drops and ns.drops.gen) ~= drops then return nil, nil, false end
        end
        local cur = heapPop(open)
        if cur == t then
            local path, n, length = { t }, t, 0
            while came[n] do
                length = length + dist(g.x[n], g.y[n], g.x[came[n]], g.y[came[n]])
                n = came[n]
                table.insert(path, 1, n)
            end
            return path, length, steps, gScore[t]
        end
        if not closed[cur] then
            closed[cur] = true
            local cx, cy = g.x[cur], g.y[cur]
            local wet = water and WA.Near(water, cx, cy)
            local here = lean and lean.cells[WA.Square(cx, cy)]
            for _, nb in ipairs(g.adj[cur] or {}) do
                local d = dist(cx, cy, g.x[nb], g.y[nb])
                local cost = N.EdgeCost(d, edgeTime(g, cur, nb), wet and WA.Share(water.cells, cx, cy, g.x[nb], g.y[nb], d), water and water.weight)
                if here and lean.cells[WA.Square(g.x[nb], g.y[nb])] then cost = cost * lean.by end
                local ng = gScore[cur] + cost
                -- (26.52.47: whether a drop forbids the join is asked only of one that would help.)
                if (not gScore[nb] or ng < gScore[nb])
                    and (not allowed or closed[nb] or allowed(g.x[cur], g.y[cur], g.x[nb], g.y[nb])) then
                    gScore[nb] = ng
                    came[nb] = cur
                    heapPush(open, nb, ng + dist(g.x[nb], g.y[nb], tx, ty) * least)
                end
            end
        end
    end
    -- (Two stretches joined while it stood still: what it had seen by then isn't all it could reach.)
    if N.joins == joins then N.noPath = { g = g, ver = ver, drops = drops, seen = closed } end
    return nil, nil, steps
end
N._astar = astar   -- (Water.lua's diagnostics, tests)
-- What a way costs, by its points: yards of dry ground at your usual speed.
function N.WayCost(cont, nodes)
    local g, WA, sum = graph(cont), ns.water, 0
    local water = WA.For(cont)
    for i = 2, #nodes do
        local a, b = nodes[i - 1], nodes[i]
        local d = dist(g.x[a], g.y[a], g.x[b], g.y[b])
        sum = sum + N.EdgeCost(d, edgeTime(g, a, b), water and WA.Share(water.cells, g.x[a], g.y[a], g.x[b], g.y[b], d), water and water.weight)
    end
    return sum
end

-- (26.53.225) The way you're on, while it's looked for anew (you left it, its network was tidied): ground within WA.BAND yards
-- of it counts for N.WAY_KEEP of its length, so the other way round must be clearly quicker. Once you're N.WAY_LEFT yards
-- from it you've chosen otherwise. Kept by place: a tidy gives the points other numbers.
N.WAY_KEEP, N.WAY_LEFT = 0.85, 100
N.kept = nil   -- { key, cont, xs, ys }
function N.KeepWay(key, cont, g, nodes)
    local k = { key = key, cont = cont, xs = {}, ys = {} }
    for i, n in ipairs(nodes) do k.xs[i], k.ys[i] = g.x[n], g.y[n] end
    N.kept = k
end
function N.KeptWay(key, cont, x, y)
    local k = N.kept
    if not (k and k.key == key and k.cont == cont) then return nil end
    for i = 1, #k.xs do
        if dist(x, y, k.xs[i], k.ys[i]) <= N.WAY_LEFT then
            k.lean = k.lean or { cells = ns.water.Band(k.xs, k.ys), by = N.WAY_KEEP }
            return k.lean
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Goals
-------------------------------------------------------------------------------

local goals = {}       -- collected goals
local current          -- chosen goal
local pinnedKey        -- goal chosen with right-click
local route            -- { goalKey, cont, nodes = {...}, idx, length, gen, xs } or nil

-- (26.52.16) The one place a network says it changed: anything that replaces, renumbers or shortens a
-- continent's points calls it. Everything that holds the old point numbers goes with it: the spatial
-- index, the last point you walked from, the arrow's trail (its nodes are numbers into the old points),
-- and the map's and the legs' caches (by N.graphVersion). On 23 Dec 23:36 the tidy took Kalimdor from
-- 5,713 points to 5,638 while the arrow kept a trail of old numbers: "Nav.lua:32: attempt to perform
-- arithmetic on local 'bx' (a nil value)" x3, a point past the end of the new network.
N.netWhy = {}   -- [continent] = what last changed its network (for the log and "--- trails")
function N.NetworkChanged(cont, why)
    if cont == nil then return end
    grids[cont] = nil
    if lastCont == cont then lastNode, ran.yd = nil, nil end
    N.graphVersion[cont] = (N.graphVersion[cont] or 0) + 1
    N.netWhy[cont] = why or "?"
    if route and route.cont == cont then
        ns:Log("nav", string.format("a trail to %s dropped: continent %s's network changed (%s)",
            tostring(route.goalKey), tostring(cont), N.netWhy[cont]))
        route = nil
    end
end
-- Pure: is a kept trail no use for this step here? -> stale, why ("none", "step", "continent", or
-- "network": the points it numbers aren't the network's now, though nothing said so: the backstop for a
-- network replaced without N.NetworkChanged, such as a saved network swapped whole).
function N.RouteStale(r, key, cont, g, gen)
    if not r then return true, "none" end
    if r.goalKey ~= key then return true, "step" end
    if r.cont ~= cont then return true, "continent" end
    if (r.gen or 0) ~= (gen or 0) or (g and r.xs ~= g.x) then return true, "network" end
    return false
end
function N._Route(set, r) if set then route = r end return route end   -- (tests)

local function resolvePoints(goal)
    for _, pt in ipairs(goal.points or {}) do
        if pt.wx == nil and pt.map then
            local cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y)
            pt.cont, pt.wx, pt.wy = cont, wx, wy
            if not wx then pt.wx = false end
        end
    end
end

-- Nearest point of a goal to the player (same continent only).
local function nearestPoint(goal, p)
    local best, bestD
    for _, pt in ipairs(goal.points or {}) do
        if pt.wx and pt.cont == p.cont then
            local d = dist(p.wx, p.wy, pt.wx, pt.wy)
            if not bestD or d < bestD then best, bestD = pt, d end
        end
    end
    return best, bestD
end

-- The one spot for a step, the same everywhere (the arrow, "Point the arrow
-- here", the step card, tooltips): its route spot when it's on the route
-- (the arrow's own for your next step), else its spawn nearest you, else its
-- first. (Off the route it used to be the first spawn Flow happened to keep,
-- anywhere in the zone.)
function N:Spot(goal, p)
    if not goal then return nil end
    for _, s in ipairs(N.plan or {}) do
        if s.goal == goal or s.goal.key == goal.key then return s.point end
    end
    p = p or self:PlayerPos()
    if p then
        local best = nearestPoint(goal, p)
        if best then return best end
    end
    return goal.points and goal.points[1]
end

function N:Coin(c)
    return ns.Money(c or 0)
end

local timedProviders = {}   -- each step source timed on its own in /flow perf
-- One step source's goals, added to `list`.
local function gatherFrom(key, provider, list)
    local t = timedProviders[key]
    if not t or t.fn ~= provider.collect then
        t = { fn = provider.collect, timed = ns.perf.Wrap("gather: " .. key, provider.collect) }
        timedProviders[key] = t
    end
    local ok, found = pcall(t.timed)
    N.AddFound(key, ok, found, list)
end
-- One step source's answer, added to `list` (or, when it failed, said with debug on).
function N.AddFound(key, ok, found, list)
    ns.routeReady.Answer(key, ok, found)   -- (26.53.236: a dungeon's entrance waits when a source failed)
    if ok then
        local name = ns.quests and ns.quests.NameGiver
        for _, goal in ipairs(found or {}) do
            goal.provider = key
            -- (0.35.860) An Accept step names its giver, a hand-in who takes it (WhoGives.lua).
            if name then pcall(name, goal) end
            resolvePoints(goal)
            list[#list + 1] = goal
        end
    elseif ns.db.rotation.debug then
        ns:Debug("nav goal " .. key .. ": " .. tostring(found))
    end
end
N._gatherFrom = gatherFrom  -- (tests)
-- (26.51.32) A source may gather a piece a frame: provider.slices() -> step(), called once a frame until it
-- says done (-> true, its steps). Timed on the source's own row, a piece a call (the hitch is one frame's).
local timedSlices = {}
function N.SliceStep(key, step)
    local t = timedSlices[key]
    if not t then
        t = ns.perf.Wrap("gather: " .. key, function(fn) return fn() end)
        timedSlices[key] = t
    end
    return pcall(t, step)
end

-- (26.52.17) Pure but for the clock: a gathering that stops itself. fn(pause) does the work and calls
-- pause(out, back) between its pieces, outside any pcall (Lua 5.1 can't stop inside one): once this frame has had
-- its N.SLICE_MS it waits for the next, with out() run before the wait and back() after.
-- -> step() -> done, the steps (when done)
N.SLICE_MS = 5
function N.Sliced(fn, ms, now)
    now = now or debugprofilestop or function() return 0 end
    local t0, share
    local function pause(out, back)
        if now() - t0 < share then return end
        if out then out() end
        coroutine.yield()
        if back then back() end
    end
    local co = coroutine.create(fn)
    return function()
        t0, share = now(), ns.turns.Share(ms or N.SLICE_MS)
        local ok, res = coroutine.resume(co, pause)
        if not ok then error(res, 0) end
        if coroutine.status(co) == "dead" then return true, res end
        return false
    end
end

-- The steps among these that are your own pick: what you put first, a quest you added by name (FlowPlan.lua), and the quest that's your whole route
-- (RouteMode.lua keys), or that teaches what professions mode levels. { [key] = any }, or nil. cut: the mode has made its choice among them, so for one that's the
-- whole route everything left is yours (its steps folded into one, what they buy, the bank visit for them).
function N.PickedIn(steps, cut)
    local RM = ns.routeMode
    local keys, more = ns.picks.Keys(steps), RM.Ask("keys", steps)
    keys = ns.flowPlan.Both(keys, ns.flowPlan.Asked(steps))
    keys = ns.flowPlan.Both(keys, ns.profFocus.Asked(steps))   -- (26.53.191: the quests that teach what professions mode levels)
    keys = ns.flowPlan.Both(keys, ns.startedQuest.Asked(steps))   -- (26.53.200: a quest that has begun)
    if cut and more then for _, g in ipairs(steps) do if RM.Ask("whole", g) then more[g.key] = 1 end end end
    for key in pairs(more or {}) do keys = keys or {}; keys[key] = keys[key] or 1 end
    return keys
end

-- Every source in one go, then planned: what commands use. The routine
-- refresh (collectSoon below) gathers one source per frame instead and
-- hands the list in as `gathered`, so no one frame does all of it.
-- rest (26.53.55): the caller spreads it over frames, and it may stop here whenever rest() is called (one piece of work,
-- it took 40 ms, 78 at worst); between two of them you have the steps from before.
function N:Collect(gathered, rest)
    rest = rest or function() end
    -- (26.53.32) In a dungeon or a raid the route waits (InsidePause.lua): once you're out it's gathered, with whatever
    -- you ticked or picked in there.
    if not gathered and ns.Paused() then N.litePending = true return end
    ns.routeChoices.Mark()
    N.cameOutAt = nil   -- (N.Awaits: the steps are in)
    local list = gathered
    -- Asked for directly while a spread-out refresh is still gathering: that
    -- refresh would replace this list with older steps when it finishes, so
    -- it goes once more after (N.MarkAgain, below).
    if not gathered and N.MarkAgain then N.MarkAgain() end
    if not gathered and N.collecting then N.collecting.Stop() end   -- (a newer look at the game than the one being cut)
    if not list then
        list = {}
        for key, provider in ns:Each("navGoal") do gatherFrom(key, provider, list) end
    end
    if ns.crossings and ns.crossings.Undo then ns.crossings.Undo(list) end   -- (26.52.39: the last plan's order round a crossing)
    N.allSteps = list   -- (26.52.49: every step there is, before anything is cut)
    do   -- (26.53.200: failed a moment ago, and its giver near: StartedQuest.lua)
        local okM, errM = pcall(ns.startedQuest.Mark, list)
        if not okM then ns:Log("nav", "a failed quest: " .. tostring(errM)) end
    end
    if ns.rareDrops then
        local okT, errT = pcall(ns.rareDrops.Tag, list)
        if not okT then ns:Log("nav", "rare drops: " .. tostring(errT)) end
    end
    -- (26.53.139) A quest that counts Craftsman's Writs has the steps of the writs in your log with it (Writs.lua).
    do
        local okW, errW = pcall(ns.writs.Link, list)
        if not okW then ns:Log("nav", "writs: " .. tostring(errW)) end
    end
    -- Only the kinds of step you ticked (the route menu's "Route includes":
    -- current quests, new quests, training, professions...). Steps no kind
    -- claims stay: a dungeon run you prepared, party steps. First of all, so
    -- a step never waits on (or is listed as blocked by) a kind you left out.
    -- (26.52.13) Every finished quest's hand-in is watched through the cuts below, so one that goes says which
    -- took it (Quests/HandIns.lua).
    local HI = ns.handIns
    local watch = HI and HI.Watch(list)
    local WO = ns.whyOff
    local watchAll = WO and WO.Watch(list)   -- (26.52.84: and every step but the quests to pick up, WhyOff.lua)
    local function left(stage, now)
        if watch then HI.Left(watch, stage, now) end
        if watchAll then WO.Left(watchAll, stage, now) end
        rest("after the cut: " .. stage)
    end
    -- (On a custom route, 0.35.377: the quest kinds are all gathered, since the
    -- lines you picked choose among them; the rest go by the custom route's own ticks.)
    local FK = ns.focus
    local customOn = FK and FK.KindsOn and FK.KindsOn()
    -- (0.35.482: a step you picked yourself is never cut by a tick. "I clicked
    -- the up arrow [on the First Aid book] to make it the next stop. It shows
    -- for a second, and then it just disappears completely from the list":
    -- Professions is unticked on a custom route, and that cut the very step
    -- the custom route was made of.)
    -- (26.52.101: nor a step you put first, on any route: Picks.lua.)
    local PK = ns.picks
    local pickedKeys = N.PickedIn(list)
    local RM = ns.routeMode
    local mode = RM.On()   -- (26.52.51: something else decides what's on the route: Auto)
    if not mode and customOn and FK.Sets then
        local okS, _, keys = pcall(FK.Sets)
        if okS then
            for key in pairs(pickedKeys or {}) do keys[key] = true end
            pickedKeys = keys
        end
    end
    pickedKeys = PK.WithDeps(pickedKeys, list)
    list = N.FilterKinds(list, function(kind)
        if customOn and FK.Replaces(kind) then return true end
        return N:Includes(kind)
    end, UnitLevel("player"), pickedKeys)
    list = ns.dungeonFirst.Bring(list, N.allSteps)   -- (26.53.236: a tick never takes a dungeon run's quests and leaves its entrance)
    left("kinds", list)
    list = ns.takeStep.Once(list)
    local whole = list
    -- "Only the dungeon run" (Dungeons.lua): just the prepared run's steps. Here
    -- with the ticks, before the blocked steps are set apart, so a blocked
    -- step of another kind isn't listed either.
    -- (26.52.3: professions mode, ProfFocus.lua, is the route in their place: both wait as they are.)
    local PF = ns.profFocus
    local profsOnly = PF and PF.On()
    if ns.dungeons and ns.dungeons.FilterOnly and not profsOnly then list = ns.dungeons:FilterOnly(list) end
    left("run", list)
    -- "(D)" on dungeon steps (Dungeons.lua).
    if ns.dungeons and ns.dungeons.Tag then pcall(ns.dungeons.Tag, list) end
    -- A custom route: only the quest lines you picked (Focus.lua).
    if profsOnly then
        list = PF.Filter(list)
    elseif mode then
        list = RM.Ask("filter", list) or list
    elseif ns.focus and ns.focus.Filter then
        local okF, cut = pcall(ns.focus.Filter, list)
        if okF and type(cut) == "table" then list = cut
        elseif not okF then ns:Log("nav", "custom route: " .. tostring(cut)) end
    end
    -- (26.53.132) Nor does a mode or a custom route take off a quest you added by name in Flow Planner.
    if not profsOnly then list = ns.flowPlan.Keep(list, whole) end
    list = PK.Keep(list, whole, ns.startedQuest.Asked(whole))   -- (26.53.200: nor a quest that has begun)
    -- (26.52.101) What you put first stays on whatever route you're on: a mode's, a dungeon run's, your own.
    if PK.Any() then
        if ns.focus.State() == "first" then
            local okP, errP = pcall(PK.Fill, whole)
            if not okP then ns:Log("nav", "put first: " .. tostring(errP)) end
        end
        list = PK.Keep(list, whole, PK.WithDeps(PK.Keys(whole), whole))
    end
    list = ns.dungeonFirst.Bring(list, whole)
    list = ns.bankFetch.Bring(list, whole)   -- (26.53.217: a hand-in kept keeps the bank step it waits for)
    left("custom", list)
    -- (0.35.769) goal.before = key: this step comes before that one (the Grom'gol zeppelin before the
    -- step it's the way to, Crossings.lua).
    pcall(N.ApplyBefore, list)
    -- (0.35.909) An objective that counts crates you fill (CrateSteps.lua): get the materials and fill them
    -- first; the objective, and so its turn-in, waits for those steps.
    if ns.crateSteps and ns.crateSteps.Apply then
        local okC, errC = pcall(ns.crateSteps.Apply, list)
        if not okC then ns:Log("nav", "crate steps: " .. tostring(errC)) end
    end
    -- (26.53.133) An objective that counts other quests, begun by things in your bags (Writs.lua): off the route, saying
    -- why; with one on your way, or once you put it on your route, the steps for those quests (26.53.139).
    do
        local okW, errW = pcall(ns.writs.Apply, list)
        if not okW then ns:Log("nav", "writs: " .. tostring(errW)) end
    end
    rest("crates")
    -- (26.51.28) A craft step whose materials lie in your bank (CraftBank.lua): a step at a banker to take
    -- them out comes before it, and the craft waits for it.
    if ns.craftBank and ns.craftBank.Apply then
        local okB, errB = pcall(ns.craftBank.Apply, list)
        if not okB then ns:Log("nav", "craft bank: " .. tostring(errB)) end
    end
    -- (26.52.30) A step that buys at the auction house, set against what you've bought already (BuySteps.lua):
    -- it asks for the rest, or sends you to the mailbox when it's all there.
    if ns.buySteps and ns.buySteps.Apply then
        local okS, errS = pcall(ns.buySteps.Apply, list)
        if not okS then ns:Log("nav", "buy steps: " .. tostring(errS)) end
    end
    rest("things to buy")
    -- (0.35.844) Rival quests (Rivals.lua): only one side of a pair whose work undoes the other's
    -- standing is planned; the other's steps are held with the reason.
    if ns.rivals and ns.rivals.Apply then
        local okR, errR = pcall(ns.rivals.Apply, list)
        if not okR then ns:Log("nav", "rival quests: " .. tostring(errR)) end
    end
    rest("rival quests")
    -- (26.52.127) A step that isn't about a mob, in the middle of elites (EliteAreas.lua): it says so, and waits
    -- while you're alone, as a step to kill an elite does. Before what follows, so what hangs on it says why.
    if ns.eliteAreas then
        local okE, errE = pcall(ns.eliteAreas.Apply, list)
        if not okE then ns:Log("nav", "elites round your steps: " .. tostring(errE)) end
    end
    rest("elites")
    -- (26.53.5) Quest things that drop rarely from nearly every mob around are one step, on the way (RareDrops.lua).
    if ns.rareDrops then
        local okR, res = pcall(ns.rareDrops.Apply, list, watchAll)
        if okR then list = res else ns.rareDrops.Failed(res) end
    end
    rest("rare drops")
    -- (26.53.17) A quest that asks you to learn what a step of Flow's own is for ("Learn riding"): that one step
    -- stands for both, and the hand-in waits for it (LearnQuest.lua).
    do
        local okL, res = pcall(ns.learnQuest.Apply, list, watchAll)
        if okL then list = res else ns:Log("nav", "quests to learn something: " .. tostring(res)) end
    end
    -- What steps need first (Needs.lua): after the step that provides it, or
    -- blocked with the reason when nothing on the route does.
    if N.ResolveNeeds then
        local okN, errN = pcall(N.ResolveNeeds, list)
        if not okN then ns:Log("nav", "needs: " .. tostring(errN)) end
    end
    rest("needs")
    -- Blocked steps stay off the route but are listed (with a lock and the
    -- reason) on the map list and the tracker:
    --   goal.blockedBy = "needs Mining"     set by the goal's provider
    --   goal.cost = copper                  blocked while you have less money
    -- Money-blocked steps are remembered in ns.db.nav.deferred. When your
    -- money reaches the cost (PLAYER_MONEY below) they come back and are
    -- planned like any other step: by distance and weight, so a trainer you're
    -- standing near (say, after a hearth) goes to the top by itself.
    local money = GetMoney and GetMoney() or 0
    local deferred = ns.db.nav.deferred or {}
    ns.db.nav.deferred = deferred
    local present, kept, blockedGoals = {}, {}, {}
    for _, g in ipairs(list) do
        present[g.key] = g
        g.unpayable = nil
        if g.cost and g.cost > money then
            if not deferred[g.key] then
                ns:Print(string.format("skipping %s for now: it costs %s and you have %s. It comes back on the route once you can pay.",
                    g.title or g.text or g.key, N:Coin(g.cost), N:Coin(money)))
            end
            deferred[g.key] = { text = g.title or g.text, cost = g.cost, since = deferred[g.key] and deferred[g.key].since or time() }
            N.HoldForMoney(g, money)
        elseif deferred[g.key] then
            ns:Print((g.title or g.text or g.key) .. ": you have the money now, back on the route.")
            deferred[g.key] = nil
            g.details = g.details or {}
            table.insert(g.details, 1, "Skipped earlier for lack of money; you can afford it now.")
        end
        if g.blockedBy then blockedGoals[#blockedGoals + 1] = g else kept[#kept + 1] = g end
    end
    -- Gone altogether (trained elsewhere, no longer needed): forget it.
    for key in pairs(deferred) do if not present[key] then deferred[key] = nil end end
    -- A quest's hand-in waits with the objective it's waiting for (0.35.387).
    -- (0.35.670) A quest that waits for money holds its other steps (N.HoldUnpayable); then its hand-in.
    kept = N.HoldUnpayable(kept, blockedGoals)
    kept = N.HoldTurnIns(kept, blockedGoals)
    N.blockedGoals = blockedGoals
    N.deferredGoals = blockedGoals  -- older name
    list = kept
    left("held", list)
    -- "Just <name>'s" quests (PartyHelp.lua): only theirs, and yours where
    -- they need the same thing.
    local wholeRoute = RM.Ask("whole") == true   -- (26.53.125: "Only this quest" is the whole route)
    if ns.partyHelp and not profsOnly and not wholeRoute then list = ns.partyHelp:FilterGoals(list) end
    left("party", list)
    -- Inside a dungeon: only its quests (Dungeons.lua).
    if ns.dungeons then list = ns.dungeons:FilterInside(list) end
    left("inside", list)
    -- Steps you skipped (right-click on the map) stay out of the route; they're
    -- kept in N.hiddenGoals so the map panel can list them and clear the skip.
    -- (0.35.871) A step skipped for a while (N:HideFor) comes back on its own when its time is up.
    local hidden = ns.db.nav.hidden or {}
    N.ExpireHidden(hidden, time(), N.LevelNow())   -- (26.51.18: and one hidden for 2 levels at its level)
    local shown, hiddenGoals = {}, {}
    for _, g in ipairs(list) do
        if hidden[g.key] then hiddenGoals[#hiddenGoals + 1] = g else shown[#shown + 1] = g end
    end
    N.hiddenGoals = hiddenGoals
    left("hidden", shown)
    local picked, unhidden = N.PickedIn(shown, true), shown   -- (26.52.101: the zones don't take a step you put first)
    -- Your quests by zone, and the zones you haven't picked (0.35.293; picked
    -- one by one since 0.35.316, N.ZoneOn).
    do
        local function filter(sel)
            return pcall(N.ZoneFilter, shown, function(zone) return sel ~= nil and not sel[zone] and not N.IsCity(zone) end,
                function(g) return N.GoalZone(g) end, N.ZoneNameOf)
        end
        local sel = N.ZonesSel()
        local okZ, summary, keptZ, leftOut = filter(sel)
        -- This character's first zones: the one it's in, and those where the
        -- quests in its log are (N.FirstZones). After that, only what you pick.
        if okZ and sel == nil then
            local p = N:PlayerPos()
            local here = p and N.ZoneOf(p.map)
            if here then
                sel = N.FirstZones(summary, here, ns.db.nav.zonesOff)
                ns.db.nav.zonesOn = sel
                ns:Log("route", "your questing zones, to start: " .. N.ZoneNames(sel))
                okZ, summary, keptZ, leftOut = filter(sel)
            end
        end
        if okZ then
            N.zoneSummary = summary
            -- (26.51.21) Which picked zones are being worked, which are done for now (N.ZoneWork). The quests to
            -- pick up are WhereNext's last look (no new scan from here); none yet: no zone is done for lack of them.
            if sel then
                local W = ns.whereNext
                local okW, work, working = pcall(N.ZoneWork, sel, summary, W and W.forLevel and W.byUi or nil,
                    N.HeadingZone(shown), N.ZoneNameOf, N.IsCity)
                if okW then N.zoneWork, N.zoneWorking = work, working else N.zoneWork, N.zoneWorking = nil, nil end
            else
                N.zoneWork, N.zoneWorking = nil, nil
            end
            -- "Finish each zone before leaving it" (0.35.311): the zones you
            -- didn't tick stay on the route, after the ones you did (N:Options).
            if N.ZonesFirstOn() then
                for _, z in ipairs(summary) do z.later, z.off = z.off, false end
                N.zoneLeftOut = 0
                -- (0.35.427: but never a quest to pick up there. "I only have The
                -- Barrens and Thunder Bluff set up as my zones, and it is telling me
                -- to go pick up a bunch of low-level quests in Durotar." What stays
                -- for after is what's already in your log.)
                local okP, keptP, dropped = pcall(N.DropNewInOff, shown, function(g)
                    local zone = N.ZONE_PROVIDERS[g.provider or ""] and N.GoalZone(g) or nil
                    return zone ~= nil and sel ~= nil and not sel[zone] and not N.IsCity(zone) and not ns.routeMode.Ask("keeps", g)
                end)
                if okP then shown, N.zoneLeftOut = keptP, dropped end
            else
                shown, N.zoneLeftOut = keptZ, leftOut
            end
        end
    end
    -- (0.35.778) A city's quests by kind: class quests, riders while you're there anyway, the rest off (N.CityRiders).
    -- (0.35.789) Every city, picked or not; a chain's or breadcrumb's only when it leads into one of your zones.
    do
        local sel = N.ZonesSel()
        local function mine(z) return not N.IsCity(z) and (sel == nil or sel[z] == true) end
        local okC, keptC, outC = pcall(N.CityRiders, shown, N.IsCity, N.GoalZone, mine, N.CityQuestLeadsTo, N.ZoneNameOf)
        if okC then shown, N.cityLeftOut = keptC, outC end
    end
    shown = ns.forNow.Keep(PK.Keep(shown, unhidden, picked), unhidden)   -- (and one you dropped for now that it's time for)
    shown = ns.dungeonFirst.Bring(shown, unhidden)
    shown = ns.bankFetch.Bring(shown, unhidden)
    left("zones", shown)
    -- New quests that wait: your log is nearly full, or their dungeon isn't the next one (LeanLog.lua). Listed last of what's held.
    local leanHeld = {}
    do
        local okL, keptL, heldL = pcall(ns.leanLog.Hold, shown, picked)
        if okL then shown, leanHeld = keptL, heldL else ns:Log("nav", "lean log: " .. tostring(keptL)) end
        -- One zone at a time, what you started before new quests ("Finish each zone before leaving it": FinishZone.lua).
        local okF, keptF, heldF = pcall(ns.finishZone.Hold, shown, present, blockedGoals, ns.flowPlan.Both(ns.dungeonFirst.Keys(shown, shown, false), picked))
        if okF then
            shown = keptF
            for _, g in ipairs(heldF) do leanHeld[#leanHeld + 1] = g end
        else ns:Log("nav", "finish zone: " .. tostring(keptF)) end
    end
    -- A step that waits for one you skipped (a quest's hand-in, its objective
    -- skipped) can't be done yet either: off the route, with the reason
    -- (0.35.240: "Turn in: Centaur Bracers" at 10/15, its collect step hidden).
    local waiting
    shown, waiting = N.HoldForHidden(shown, hiddenGoals)
    for _, g in ipairs(waiting) do blockedGoals[#blockedGoals + 1] = g end
    -- And one that waits for a step on another continent (0.35.290: "Trial of
    -- the Sea Lion" sent to the shrine with half the pendant: the other half
    -- is across the sea, so its step wasn't on the route, and nothing held
    -- back the steps that need it). Both are listed, with where and how.
    do
        local me = N:PlayerPos()
        if me and me.cont then
            -- (26.53.154: not when a crossing to that continent is on the route: then it's done over there, and the one that waits
            -- for it comes after, in its place on the way: WholeWay.lua.)
            local over = {}
            for _, g in ipairs(shown) do if g.toCont ~= nil and tostring(g.key):find("^cross:") then over[g.toCont] = true end end
            local function awayOf(g)
                local cont = N.AwayCont(g, me.cont)
                if cont ~= nil and over[cont] then return nil end
                return cont
            end
            local okA, keptA, heldA = pcall(N.HoldForAway, shown, awayOf, N.AwayWords)
            if okA then
                shown = keptA
                for _, g in ipairs(heldA) do blockedGoals[#blockedGoals + 1] = g end
            end
        end
    end
    -- And one that waits for any step left off the route for another reason:
    -- held (a quest 3+ levels above you, an elite), blocked, in a zone you
    -- didn't pick, filtered out. "Flow is telling me to turn in quests I have
    -- that are incomplete": "Turn in: Deepmoss Spider Eggs" at 0/15, its
    -- collect step held until level 20, so the hand-in had nothing left to
    -- wait for and looked ready.
    do
        local okD, keptD, heldD = pcall(N.HoldForDropped, shown, present)
        if okD then
            shown = keptD
            for _, g in ipairs(heldD) do blockedGoals[#blockedGoals + 1] = g end
        else
            ns:Log("nav", "hold for dropped: " .. tostring(keptD))
        end
    end
    left("held", shown)
    -- A quest to pick up that's done where a step of yours is comes before that
    -- step (Overlap.lua, 0.35.428): one visit does both.
    if ns.overlap then
        local okO, errO = pcall(ns.overlap.Apply, shown)
        if not okO then ns:Log("nav", "overlap failed: " .. tostring(errO)) end
    end
    rest("quests done where you go")
    -- A quest to pick up that your log has no slot for comes after the hand-ins that make one, or waits (LogRoom.lua).
    do
        local okR, keptR, heldR = pcall(ns.logRoom.Gather, shown, N:PlayerPos())
        if not okR then ns:Log("nav", "log room: " .. tostring(keptR))
        elseif #heldR > 0 then
            for _, g in ipairs(heldR) do leanHeld[#leanHeld + 1] = g end
            local waitR
            shown, waitR = N.HoldForDropped(keptR, present)
            for _, g in ipairs(waitR) do blockedGoals[#blockedGoals + 1] = g end
            left("held", shown)
        end
    end
    rest("your log's room")
    -- What the hand-ins on it open, worked out on the frames after this one (LookAhead.lua, 26.52.114).
    if ns.lookAhead then
        local okL, errL = pcall(ns.lookAhead.Look, shown)
        if not okL then ns:Log("nav", "look ahead: " .. tostring(errL)) end
    end
    -- An escort comes before the steps along its path: they're done during it
    -- (Escorts.lua, 0.35.860).
    if ns.escorts then
        local okE, errE = pcall(ns.escorts.Apply, shown)
        if not okE then ns:Log("nav", "escorts failed: " .. tostring(errE)) end
    end
    rest("escorts")
    -- Steps done in the same area are one group (Areas.lua, 0.35.431).
    if ns.areas then
        local okG, errG = pcall(ns.areas.Apply, shown)
        if not okG then ns:Log("nav", "area groups failed: " .. tostring(errG)) end
    end
    rest("areas")
    -- "Along the way" goals (loot meat for an optional profession): never a
    -- step of their own, so the route never sends you off to grind them.
    -- They're listed in the arrow panel and step cards, and their mobs are
    -- worth looting when you meet them anyway.
    ns.onYourWay.Settle(shown)   -- (26.53.172: fishing where you are, for its aim)
    local routed, along = {}, {}
    for _, g in ipairs(shown) do
        if g.along then along[#along + 1] = g else routed[#routed + 1] = g end
    end
    N.alongGoals = along
    shown = routed
    -- XP-first sorting (XpValue.lua): weights by XP and quest level; also adds XP to tooltips.
    -- and the route objective (what the route optimises; XpValue.lua) weighs
    -- the steps and may pick which ones count.
    if ns.xpValue then
        local okA, count = pcall(ns.xpValue.Apply, ns.xpValue, shown)
        if okA and count then shown = ns.dungeonFirst.Bring(PK.Keep(count, shown, picked), shown) end
    end
    left("order", shown)
    ns.finishZone.After(shown)
    -- (26.53.9) Over the sea for one step, there and back: only that, what's beside it and the way home (RoundTrip.lua).
    if not wholeRoute then
        local okR, cutR = pcall(ns.roundTrip.Cut, shown)
        if okR then shown = PK.Keep(cutR, shown, ns.startedQuest.Asked(shown)) else ns:Log("nav", "round trip: " .. tostring(cutR)) end
        left(ns.roundTrip.STAGE, shown)
    end
    if HI then HI.Done(watch) end
    if WO then WO.Done(watchAll) end
    ns.routeChoices.Cut(shown)
    -- A craft whose materials come from a step that's off the route (blocked,
    -- hidden, filtered out) can't be made yet: it waits, never "Here: Make".
    local held
    shown = ns.dungeonFirst.Settle(shown, present, blockedGoals)
    shown, held = N.HoldCrafts(shown, present)
    for _, g in ipairs(held) do blockedGoals[#blockedGoals + 1] = g end
    for _, g in ipairs(leanHeld) do blockedGoals[#blockedGoals + 1] = g end
    shown = RM.Ask("last", shown, blockedGoals) or shown   -- (26.53.130: "Only this quest" says what it waits for)
    -- Profession steps (training, skill-ups) get their own faint arrow when
    -- it's on, so the quest arrow never sends you off to them.
    -- (On a custom route a profession step you picked is the route: the main arrow has it.)
    -- (0.35.822) Only the one you picked: "I want the professions to be on the minimap only, and it's
    -- showing up like it's the next thing I need to do ... in the custom route". 0.35.367 turned the split
    -- off for every custom route, so every profession step riding along (the Profession steps tick under
    -- Route) took the main arrow, whatever way you chose to show them. The way you chose holds in every
    -- mode now; a step you picked yourself (its line, the dot, its ^) is the exception.
    -- (26.53.42) Only gathering, making and buying: training goes by the Trainers tick (N.ProfPlace).
    -- (26.53.107) The one bank visit is for the crafts that are left (CraftBank.lua), and with those beside the route it's
    -- in both: before them there, and in passing here.
    -- (26.53.198) What's bought for a profession, where the route goes; passing no such place, it waits (BuyWhere.lua).
    do
        local beside, mine = N:ProfPointerOn(), N.PickedKeep(shown)
        shown = ns.buyWhere.Apply(shown, blockedGoals, function(g) return beside and not mine(g) end)
    end
    ns.craftBank.Settled(shown)
    local keepIt = N.PickedKeep(shown)
    local quest, prof = N.SplitProfessions(shown, N:ProfPointerOn(), keepIt)
    if #prof > 0 then ns.craftBank.Split(quest, prof, keepIt({ key = ns.craftBank.ALL })) end
    ns.trainStop.Mark(quest, keepIt)
    rest("your professions")
    local before, profsBefore = goals, N.profGoals
    N.profGoals = prof
    goals = quest
    -- (26.52.39) What comes before a crossing to another continent and what after it, judged on these steps (WholeWay.lua).
    if ns.crossings and ns.crossings.Judge then
        local okX, errX = pcall(ns.crossings.Judge, goals)
        if not okX then ns:Log("nav", "crossings: " .. tostring(errX)) end
    end
    -- (26.53.9) A step across the sea worth going there and back for: the cast or the boat, and the way home (RoundTrip.lua).
    do
        local okR, errR = pcall(ns.roundTrip.Join, goals)
        if not okR then ns:Log("nav", "round trip: " .. tostring(errR)) end
    end
    ns.shopAhead.Apply(goals, rest)   -- (26.53.189: what the steps ahead ask for is bought on the way, ShopAhead.lua)
    PK.Look()   -- (26.52.101: a step you put first that's done goes, and the last one gives your usual order back)
    N.PlanAgain(before, profsBefore, gathered ~= nil and N.gatherQuiet)
    -- (Not for a self-test: your things are judged by your own ticks.)
    if not (ns.tests and ns.tests.running) then ns.quests:ComingAgain() end   -- (26.53.70: your level, ticks or picks changed: what the quests ahead keep in your bags)
end

-- (26.53.55) The steps are new: the route is put in order again, unless they say just what the last ones did
-- (SameSteps.lua). quiet: nothing but the steps was asked about.
function N.PlanAgain(before, profsBefore, quiet)
    local SS = ns.sameSteps
    local was, profWas = N.stepsWere, N.profsWere
    N.stepsWere, N.profsWere = SS.Snap(goals), SS.Snap(N.profGoals)
    if quiet and profWas and SS.Same(profWas, N.profGoals) then
        SS.Carry(profWas, profsBefore, N.profGoals)
        N.ProfRekey(N.profGoals)
    else
        N.profDirty = true
    end
    local same, why = false, nil
    if quiet then same, why = SS.Same(was, goals) end
    SS.stats[same and "same" or "new"] = SS.stats[same and "same" or "new"] + (quiet and 1 or 0)
    SS.stats.why = quiet and why or SS.stats.why
    -- (A trip, a first step not settled yet, a party's route: they read more than the steps.)
    if same and not N.planDirty and N.plan and not N.planShared and not (ns.routeSettle and ns.routeSettle.pending)
        and not (ns.roundTrip.on or ns.roundTrip.rows) and not (ns.planJob and ns.planJob.Is("route")) then
        SS.Carry(was, before, goals)
        ns.planJob.Rekey(N.plan, goals)
        ns.wholeWay.Rows(N.plan, goals)
        N.planVersion = N.planVersion + 1   -- (what's drawn from it is drawn again: a count may have changed)
        N.planKept = true
        return
    end
    N.planDirty = true
end

-- The kind of step it is: the tick that puts it on the route (Goals.lua's routeKinds).
function N.StepKind(g) return g.routeKind or N.KindOf(g, UnitLevel("player")) end
-- A profession step: gathering, making or buying for a profession, which how profession steps show is about. (26.53.42)
-- The step's kind decides, and nothing else: training, a profession's too, is another kind with a tick of its own.
-- ("Train Artisan Herbalism ... That should be on my route.")
function N.IsProfessionStop(g)
    if not g or g.milestone then return false end
    return N.StepKind(g) == "professions"
end

-- The faint profession arrow: off unless you tick it (arrow menu, Options,
-- /flow nav profarrow on, or under Professions in the route menu), and only with Professions on the route. (On by
-- default it moved profession steps off the main route, where the Flow key
-- does their steps: at a forge step the key no longer made the bars.)
function N:ProfPointerOn()
    local cfg = ns.db.nav
    if ns.profFocus and ns.profFocus.On() then return false end   -- (professions mode: they are the route)
    return cfg.profArrow == true and self:Includes("professions")
end

-- Craft steps whose deps (bank, smelting, an earlier craft) are steps that
-- exist (all: key -> goal) but aren't in `shown` can't be made yet. They come
-- out of the route, blocked with the reason; repeats so a craft that needs a
-- held craft waits too. A dep that isn't in `all` is done and doesn't hold.
-- Returns kept, held.
function N.HoldCrafts(shown, all)
    local kept, held = shown, {}
    while true do
        local inRoute, next, changed = {}, {}, false
        for _, g in ipairs(kept) do inRoute[g.key] = true end
        for _, g in ipairs(kept) do
            local wait
            if g.kind == "craft" then
                for _, dep in ipairs(g.deps or {}) do
                    if not inRoute[dep] and all[dep] then wait = all[dep] break end
                end
            end
            if wait then
                -- A copy: providers may hand back the same goal next time.
                local c = {}
                for k, v in pairs(g) do c[k] = v end
                local name = wait.text or wait.title or wait.key
                c.blockedBy = "first: " .. name .. (wait.blockedBy and (" (" .. wait.blockedBy .. ")") or "")
                held[#held + 1] = c
                changed = true
            else
                next[#next + 1] = g
            end
        end
        kept = next
        if not changed then return kept, held end
    end
end

-- Pure: steps in `shown` that wait (goal.deps) for a step in `off`
-- ({ [key] = goal }) leave the route too, blocked (a copy: the step itself
-- isn't marked); and so on down the chain. why(wait) -> blockedBy,
-- blockedShort. binds(g, dep) -> false for a dep that only orders (optional:
-- every dep binds). Returns kept, held.
local function holdChain(shown, off, why, binds)
    local kept, held = shown, {}
    if not next(off) then return kept, held end
    while true do
        local nextKept, changed = {}, false
        for _, g in ipairs(kept) do
            local wait
            -- (26.52.13: a finished quest's hand-in waits for no quest step: a flight before it only orders it.)
            for _, dep in ipairs(not g.finished and g.deps or {}) do
                if off[dep] and (not binds or binds(g, dep)) then wait = off[dep] break end
            end
            if wait then
                local c = {}
                for k, v in pairs(g) do c[k] = v end
                c.blockedBy, c.blockedShort = why(wait)
                held[#held + 1] = c
                off[g.key] = c
                changed = true
            else
                nextKept[#nextKept + 1] = g
            end
        end
        kept = nextKept
        if not changed then return kept, held end
    end
end

local function stepName(g) return g.text or g.title or g.key end

-- Pure: steps that come after a step you skipped (goal.deps) leave the route
-- too, blocked with the reason; and so on down the chain. Returns kept, held.
function N.HoldForHidden(shown, hiddenGoals)
    local off = {}
    for _, g in ipairs(hiddenGoals or {}) do off[g.key] = g end
    return holdChain(shown, off, function(wait)
        -- (26.53.142: a quest's things you left in the bank; Flow Quest Log, its text and every quest hover say these words.)
        if wait.toHand then return ns.bankFetch.SKIPPED .. " (" .. N.CLEAR_SKIP .. ")", ns.bankFetch.SKIPPED_SHORT end
        return "first: " .. stepName(wait) .. " (you skipped that step: " .. N.CLEAR_SKIP .. ")", "its step is skipped"
    end)
end

-- Pure: steps that wait for one Flow knows (known: { [key] = goal }: N:Collect's
-- `present`, every step of the kinds you ticked, blocked and hidden ones too)
-- that isn't on the route (`shown`) leave it too: a hand-in whose objective is
-- held, blocked or in a zone you left out can't be done yet, so it isn't
-- "Turn in". A step that is done is in neither, so what waits for it stays.
-- A dep that only orders (goal.softDeps, a soft need: class training after
-- the quest that teaches Bear Form) never holds: training doesn't wait for a
-- quest you can't do yet. Returns kept, held.
function N.HoldForDropped(shown, known)
    local on, off = {}, {}
    for _, g in ipairs(shown) do on[g.key] = true end
    for key, g in pairs(known or {}) do
        if not on[key] then off[key] = g end
    end
    return holdChain(shown, off, function(wait)
        if wait.mailed then return "take it out of your mail first", ns.questHeld.WORDS.mail end   -- (26.53.142)
        local reason = wait.blockedBy and (" (" .. wait.blockedBy .. ")") or " (not on your route)"
        return "first: " .. stepName(wait) .. reason, "waits for another step"
    end, function(g, dep) return not (g.softDeps and g.softDeps[dep]) end)
end

-- Quests by zone (0.35.293). "Quests are starting to pull me into the
-- Stonetalon Mountains and I don't know if I want to go there. I'd like to
-- be able to tell which zone I should be heading towards." Flow had "finish
-- the area you're in first" (an order, not a choice) and nothing that said
-- what waits where. Now it counts your quest steps by zone, with their
-- levels, and a zone can be left out of the route: its quests stay in your
-- log and come back when you tick it again.
--   Only quest steps count (accepting, objectives, handing in): a trainer or
--   a vendor is wherever it is.
N.ZONE_PROVIDERS = { questie = true, pickups = true, native = true, newQuests = true }
-- Pure: summary ({ { zone, name, steps, accept, log, min, max, off,
-- classSpells } }, most steps first), the goals kept, and how many were
-- left out.
--   off: { [zone] = true }, or function(zone) -> true for a zone left out;
--   zoneOf(goal) -> zone or nil; nameOf(zone) -> name
--   log: steps of quests in your log (not ones to pick up); classSpells:
--   { [spell] = true } for class-quest steps there
-- Pure: without the quests to pick up (and repeatable hand-ins) in zones that
-- are off. off(goal) -> true when its zone isn't one of yours. -> kept, how many left out
function N.DropNewInOff(goals, off)
    local kept, dropped = {}, 0
    for _, g in ipairs(goals or {}) do
        local new = type(g.key) == "string" and (g.key:find("^pickup:") or g.key:find("^repeat:"))
        if new and off(g) then dropped = dropped + 1 else kept[#kept + 1] = g end
    end
    return kept, dropped
end
-- (26.51.21) now: the steps there you can do at your level now (N.StepAtLevel), none of them waiting for a
-- step in another zone: what keeps a picked zone "working" rather than done for now (N.ZoneWork).
function N.ZoneFilter(goals, off, zoneOf, nameOf)
    local isOff = type(off) == "function" and off or function(zone) return (off or {})[zone] == true end
    local byZone, order, kept, left = {}, {}, {}, 0
    local byKey, zoneOfKey = {}, {}
    for _, g in ipairs(goals or {}) do if type(g) == "table" and g.key then byKey[g.key] = g end end
    local function depZone(key)
        if zoneOfKey[key] == nil then
            local dg = byKey[key]
            local okZ, dz = false, nil
            if dg then okZ, dz = pcall(zoneOf, dg) end
            zoneOfKey[key] = (okZ and dz) or false
        end
        return zoneOfKey[key]
    end
    for _, g in ipairs(goals or {}) do
        local zone = N.ZONE_PROVIDERS[g.provider or ""] and zoneOf(g) or nil
        local z
        if zone then
            z = byZone[zone]
            if not z then
                z = { zone = zone, name = nameOf(zone), steps = 0, accept = 0, log = 0, now = 0, off = isOff(zone) and true or false }
                byZone[zone] = z
                order[#order + 1] = z
            end
            z.steps = z.steps + 1
            if N.StepAtLevel(g) then
                local elsewhere = false
                for _, dep in ipairs(g.deps or {}) do
                    local dz = depZone(dep)
                    if dz and dz ~= zone then elsewhere = true break end
                end
                if not elsewhere then z.now = z.now + 1 end
            end
            if g.kind == "accept" then z.accept = z.accept + 1 end
            if g.provider ~= "pickups" then z.log = z.log + 1 end
            if g.classQuest then
                z.classSpells = z.classSpells or {}
                z.classSpells[g.classQuest] = true
            end
            local lv = tonumber(g.level)
            if lv and lv > 0 then
                z.min = math.min(z.min or lv, lv)
                z.max = math.max(z.max or lv, lv)
            end
        end
        -- (26.52.13: a finished quest is handed in whatever zones you've picked, after what your zones hold.)
        if z and z.off and not g.finished then left = left + 1 else kept[#kept + 1] = g end
    end
    table.sort(order, function(a, b)
        if a.steps ~= b.steps then return a.steps > b.steps end
        return tostring(a.name) < tostring(b.name)
    end)
    return order, kept, left
end
-- Pure: one zone's line: "The Barrens: 55 steps (12 to accept), levels 12-20".
function N.ZoneLine(z)
    local levels = z.min and (z.min == z.max and string.format(", level %d", z.min) or string.format(", levels %d-%d", z.min, z.max)) or ""
    return string.format("%s: %d step%s%s%s%s", tostring(z.name), z.steps, z.steps == 1 and "" or "s",
        z.accept > 0 and string.format(" (%d to accept)", z.accept) or "", levels,
        z.off and " - LEFT OUT" or (z.later and " - after your zones" or ""))
end
-- Pure: the zone a typed name means among the summary (a part of its name), or nil.
function N.ZoneByName(summary, text)
    text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    for _, z in ipairs(summary or {}) do
        if tostring(z.name):lower():find(text, 1, true) then return z end
    end
    return nil
end
-------------------------------------------------------------------------------
-- A city's quests (0.35.778)
--
-- "I want the quests in my major cities. Some of those are class, some of those are special ... those are
-- pretty major quests that we'd want to pick up at some point, but I also understand how we don't want to
-- just flood the route with all this stuff." (Advice taken from a second model, 2026-12-05: a ticked city
-- is a hub, not a place you quest; its quests join by kind, and apart from class quests they ride along
-- with a trip that already takes you there, never causing one.) So, for the quests to pick up in a capital
-- you ticked:
--   class quests (for your class): on the route like any, and they may take you there;
--   the next part of a chain, a breadcrumb, a profession's: only while another step of yours is in that
--     city anyway (a hand-in, an objective, a trainer, the bank, a flight path, a class quest): riders;
--   the rest (a delivery, a tour, reputation): off the route.
-------------------------------------------------------------------------------
-- Pure: a quest's kind from its quest data (Questie's fields). -> "class" | "chain" | "breadcrumb" | "profession" | "plain"
function N.QuestKind(raw)
    if type(raw) ~= "table" then return "plain" end
    if (tonumber(raw.requiredClasses) or 0) ~= 0 then return "class" end
    if (tonumber(raw.breadcrumbForQuestId) or 0) > 0 then return "breadcrumb" end
    if type(raw.requiredSkill) == "table" and raw.requiredSkill[1] then return "profession" end
    local group, single = raw.preQuestGroup, raw.preQuestSingle
    if (type(group) == "table" and #group > 0) or (type(single) == "table" and #single > 0) then return "chain" end
    return "plain"
end
-- The rule in the step's own words ("Accept: X (while you're here)"), once.
function N.TagRule(g, rule)
    g.cityRule = rule
    local tag = " (" .. rule .. ")"
    if type(g.text) == "string" and not g.text:find(tag, 1, true) then g.text = g.text .. tag end
end
-- (0.35.789) Cities are no longer picked, so what's worth it is read from where a quest takes you: a
-- breadcrumb into one of your zones is a step of its own, tagged with the zone ("leads to Hillsbrad
-- Foothills"), and a chain's next part rides along only when it leads into one of your zones. A breadcrumb
-- to a quest you've taken or done leads nowhere new (N.CityQuestLeadsTo gives it no zones).
-- Pure: the first of your zones (lowest number, so it's the same every time) in a set of zones, or nil.
--   zones: { [zone] = true }; mine(zone) -> one of yours; isCity(zone).
function N.LeadsInto(zones, mine, isCity)
    local best
    for z in pairs(type(zones) == "table" and zones or {}) do
        if type(z) == "number" and mine(z) and not isCity(z) and (not best or z < best) then best = z end
    end
    return best
end
-- Pure: the steps with a city's quests sorted by kind. list: the route's steps; isCity(zone); zoneOf(goal);
-- mine(zone) -> one of your zones; leadsTo(goal) -> { [zone] = true } where the quest takes you;
-- nameOf(zone) -> its name. -> kept, how many were left out
function N.CityRiders(list, isCity, zoneOf, mine, leadsTo, nameOf)
    mine = mine or function() return false end
    leadsTo = leadsTo or function() return {} end
    -- The cities you have another reason to be in.
    local reason = {}
    for _, g in ipairs(list or {}) do
        local key = type(g.key) == "string" and g.key or ""
        local z = zoneOf(g)
        if z and isCity(z) and not g.optional and not key:find("^hearth:")
            and (not key:find("^pickup:") or g.classQuest or g.questKind == "class") then reason[z] = true end
    end
    local kept, out = {}, 0
    for _, g in ipairs(list or {}) do
        local key = type(g.key) == "string" and g.key or ""
        local z = key:find("^pickup:") and zoneOf(g) or nil
        g.cityInto, g.cityAlong = nil, nil   -- (26.52.63: which rule let it on, for "Why it's here", WhyHere.lua)
        if z and isCity(z) and not (g.classQuest or g.questKind == "class") and g.provider ~= "dungeon" then
            local kind = g.questKind or ""
            local into = (kind == "breadcrumb" or kind == "chain") and N.LeadsInto(leadsTo(g), mine, isCity) or nil
            if kind == "breadcrumb" and into then
                g.cityInto = tostring(nameOf and nameOf(into) or into)
                N.TagRule(g, "leads to " .. g.cityInto)
                kept[#kept + 1] = g
            elseif g.comeFor and (reason[z] or g.comeHere) then   -- (26.53.314: for the dungeon Auto has in mind, AutoDungeons.lua)
                g.cityAlong = true
                kept[#kept + 1] = g
            elseif ((kind == "chain" and into) or kind == "profession") and reason[z] then
                g.cityInto, g.cityAlong = into and tostring(nameOf and nameOf(into) or into) or nil, true
                N.TagRule(g, "while you're here")
                kept[#kept + 1] = g
            else
                out = out + 1
            end
        else
            if z and isCity(z) and (g.classQuest or g.questKind == "class") then N.TagRule(g, "class quest") end
            kept[#kept + 1] = g
        end
    end
    return kept, out
end

-- Pure: the zones a quest takes you to: where its mobs, items' droppers and things to use are, who takes it in,
-- and for a breadcrumb who gives the quest it leads to. quest: the quest data (Questie's fields);
-- get(what, id) -> Questie's NPC, item, object or quest; zoneOfArea(areaId) -> zone or nil.
-- -> { [zone] = true }, the quest a breadcrumb leads to (or nil)
function N.QuestLeadsTo(quest, get, zoneOfArea)
    local zones = {}
    if type(quest) ~= "table" then return zones, nil end
    local function add(spawns)
        for area in pairs(type(spawns) == "table" and spawns or {}) do
            local z = zoneOfArea(area)
            if z then zones[z] = true end
        end
    end
    local function npc(id) local n = id and get("GetNPC", id) if type(n) == "table" then add(n.spawns) end end
    for _, od in ipairs(type(quest.ObjectiveData) == "table" and quest.ObjectiveData or {}) do
        if od.Type == "monster" or od.Type == "killcredit" then   -- (0.35.830: the creatures it's done to)
            for _, n in ipairs(ns.quests.ActedOn(od)) do npc(n) end
        elseif od.Type == "object" then
            local o = get("GetObject", od.Id)
            if type(o) == "table" then add(o.spawns) end
        elseif od.Type == "item" then
            local item = get("GetItem", od.Id)
            for i, id in ipairs(type(item) == "table" and type(item.npcDrops) == "table" and item.npcDrops or {}) do
                if i > 3 then break end
                npc(id)
            end
        end
    end
    for _, s in ipairs(ns.quests and ns.quests.ExtraSpawns and ns.quests.ExtraSpawns(quest) or {}) do add(s) end
    local fin = ns.quests and ns.quests.FinisherOf and ns.quests.FinisherOf(quest) or {}
    for _, id in ipairs(type(fin.NPC) == "table" and fin.NPC or {}) do npc(id) end
    local target = tonumber(quest.breadcrumbForQuestId)
    if target and target > 0 then
        local t = get("GetQuest", target)
        local starts = type(t) == "table" and (type(t.Starts) == "table" and t.Starts.NPC or (type(t.startedBy) == "table" and t.startedBy[1])) or nil
        for _, id in ipairs(type(starts) == "table" and starts or {}) do npc(id) end
    else
        target = nil
    end
    return zones, target
end
-- Where a city's quest to pick up (a "pickup:<id>" step) takes you, read once per quest. A breadcrumb to a
-- quest you've taken or done takes you nowhere new.
local leadsCache, areaZones = {}, {}
function N.CityQuestLeadsTo(g)
    local id = type(g) == "table" and type(g.key) == "string" and tonumber(g.key:match("^pickup:(%d+)$")) or nil
    local Q = ns.quests
    if not (id and Q and Q.QuestieGet) then return {} end
    local c = leadsCache[id]
    if c == nil then
        local quest = Q:QuestieGet("GetQuest", id)
        if not quest then return {} end   -- (no quest data yet: asked again later)
        local zones, target = N.QuestLeadsTo(quest, function(what, x) return Q:QuestieGet(what, x) end, function(area)
            local z = areaZones[area]
            if z == nil then
                local m = Q.UiMapForArea and Q:UiMapForArea(area)
                z = m and N.ZoneOf and N.ZoneOf(m) or false
                areaZones[area] = z
            end
            return z or nil
        end)
        c = { zones = zones, target = target }
        leadsCache[id] = c
    end
    if c.target and ((Q.IsCompleted and Q:IsCompleted(c.target)) or (Q.InLog and Q:InLog(c.target))) then return {} end
    return c.zones
end

function N.GoalZone(g)
    local pt = g.points and g.points[1]
    return pt and pt.map and N.ZoneOf and N.ZoneOf(pt.map) or nil
end
-- Your questing zones (0.35.316): the zones you pick, per character. "I
-- don't really want [Flow] intelligently picking what zone was next ...
-- show the user what the options were and what was suggested for the next
-- level, and then let them pick." Until 0.35.315 every zone was in unless
-- you unticked it, so quests to pick up anywhere around your level pulled
-- you into zones you hadn't chosen (Stonetalon). Now the route's quests are
-- in the zones you've ticked: the Flow Router's Zones list shows each zone
-- with what it holds (WhereNext.lua) and marks a few "suggested", and a note
-- says when you're in one you haven't picked (ZoneNotice.lua). A trainer,
-- vendor or flight master is wherever it is: only quest steps count.
-- (0.35.293's list of zones left out, zonesOff, was shared by every
-- character; it's read once, for a character's first zones.)
ns:PerCharacter("nav.zonesOn")
-- (0.35.789) A capital isn't a zone you pick. "What do they get when they select Undercity? It's not like
-- you go questing there ... all a user wants to do is go level." A city is a hub that's always in: what it
-- gives you is decided by the zones you did pick (N.CityRiders), it isn't in the zone lists, and no note
-- asks you to quest there. A city ticked before this is simply no longer read.
function N.IsCity(zone) return zone ~= nil and ns:Get("walledMap", zone) ~= nil end
-- (26.52.51) The zones that count as picked now: a route mode's (RouteMode.lua) while one is on, else
-- yours. Every reader asks here; only what you pick by hand writes nav.zonesOn. nil: not picked yet.
function N.ZonesSel() return ns.routeMode.Ask("zones") or ns.db.nav.zonesOn end
-- (26.53.216) The zones you've ticked, for every list with a tick a zone: a route mode's own ticks while it has some (Auto works
-- through them one at a time, so N.ZonesSel is only the one of now), else the ones that count. nil: not picked yet.
function N.ZonesTicked() return ns.routeMode.AskZoned("picks") or N.ZonesSel() end
function N.ZoneTicked(zone)
    if N.IsCity(zone) then return true end
    local sel = N.ZonesTicked()
    return sel == nil or (sel[zone] and true or false)
end
-- Is this zone one of yours? (Not picked yet: every zone, as before. A city: always.)
function N.ZoneOn(zone)
    if N.IsCity(zone) then return true end
    local sel = N.ZonesSel()
    return sel == nil or sel[zone] == true
end
-- Pure: a character's first zones: the one it's in and those where quests
-- in its log have steps, less those left out before (legacyOff).
function N.FirstZones(summary, here, legacyOff)
    legacyOff = legacyOff or {}
    local out = {}
    for _, z in ipairs(summary or {}) do
        if (z.log or 0) > 0 and not legacyOff[z.zone] then out[z.zone] = true end
    end
    if here and not legacyOff[here] then out[here] = true end
    return out
end
-- The zones of a set by name, for a line ("Mulgore, Thunder Bluff").
function N.ZoneNames(set)
    local names = {}
    for zone in pairs(set or {}) do names[#names + 1] = tostring(N.ZoneNameOf(zone)) end
    table.sort(names)
    return #names > 0 and table.concat(names, ", ") or "none"
end
local function zonesChanged(why)
    N.ByHand()
    if ns.quests and ns.quests.ZonesPicked then pcall(ns.quests.ZonesPicked, ns.quests) end   -- (26.52.17: a new one's quests are looked up now)
    if N.RequestCollect then N.RequestCollect(why) end
    if ns.zoneNotice and ns.zoneNotice.Check then pcall(ns.zoneNotice.Check) end
end
function N.SetZoneOn(zone, on)
    if not zone then return end
    -- (A mode with zones of its own: those are what you see ticked, so only those change. Until 26.53.216 yours did too, and
    -- were full of Auto's zones when it ended.)
    if ns.routeMode.Zoned() then ns.routeMode.AskZoned("setZone", zone, on and true or false) return end
    local mode = ns.routeMode.On()
    if not ns.db.nav.zonesOn and not mode then ns.db.nav.zonesOn = N.SelectedZones() or {} end
    if ns.db.nav.zonesOn then ns.db.nav.zonesOn[zone] = on and true or nil end
    N.zonePick = on and { zone = zone, at = GetTime() } or nil   -- (26.52.17: N.NotePicked)
    zonesChanged(on and "a zone picked" or "a zone left out")
end
-- (26.52.17) A zone just picked puts its quests on the route within a few seconds: how long it took is logged,
-- and one with none after N.PICK_WAIT seconds says so.
N.PICK_WAIT = 15
-- Pure: pick: { zone, at }; plan: the route; zoneOf(goal). -> how many of its steps are there; nil: wait
function N.PickLanded(pick, plan, now, zoneOf, wait)
    if type(pick) ~= "table" then return nil end
    local n = 0
    for _, s in ipairs(plan or {}) do
        if s.goal and N.ZONE_PROVIDERS[s.goal.provider or ""] and zoneOf(s.goal) == pick.zone then n = n + 1 end
    end
    if n > 0 or now - (pick.at or now) >= (wait or N.PICK_WAIT) then return n end
    return nil
end
function N.NotePicked(plan)
    local pick = N.zonePick
    local n = N.PickLanded(pick, plan, GetTime(), N.GoalZone)
    if not n then return end
    N.zonePick = nil
    ns:Log("route", string.format("%s picked: %d of its quest steps on the route %.1f s later", tostring(N.ZoneNameOf(pick.zone)), n, GetTime() - pick.at))
end
function N.SetZoneOff(zone, off) N.SetZoneOn(zone, not off) end   -- (its older name)

-- "Finish the selected zones first" (0.35.311: "the option to finish the
-- area you're in first should be finish the selected zones first, and then
-- in zones the user can select the zones that they want"). The ticks in
-- the Flow menu's Zones are the selection either way:
--   off (default): an unticked zone is left out of the route (0.35.293);
--   on: an unticked zone stays on it, after the ticked ones are done.
-- (26.53.154) "Finish each zone before leaving it" since then, and the only setting of its kind: "Finish a zone before leaving it"
-- and "Finish the area you're in first" said nearly the same (FinishZone.lua carries over what they were).
-- (26.52.85) N.ZonesFirstSet: your own setting, for its tick; N.ZonesFirstOn: how the route goes now (Auto finishes its own).
function N.ZonesFirstSet() return ns.db.nav.zonesFirst == true end
function N.ZonesFirstOn() return ns.routeMode.Ask("zonesFirst") == true or N.ZonesFirstSet() end
function N.SetZonesFirst(on)
    ns.db.nav.zonesFirst = on and true or false
    if on then ns.db.nav.zoneFirst = nil end
    N.ByHand()
    if N.RequestCollect then N.RequestCollect("finish each zone first " .. (on and "on" or "off")) end
end
-- The zones ticked: { [zone] = true }. Not picked yet: every zone with
-- quest steps (the summary), as the route has them.
function N.SelectedZones(summary)
    local sel, out = N.ZonesSel(), {}
    if sel then
        for zone in pairs(sel) do out[zone] = true end
        return out
    end
    for _, z in ipairs(summary or N.zoneSummary or {}) do out[z.zone] = true end
    return out
end
-------------------------------------------------------------------------------
-- A picked zone done for now (26.51.21)
--
-- "flow keeps saying finishing your 9 zones first, then the next zone.... can we have it clear these as we
-- clear the zones? ... it would be nice if it was more current, like working 3 zones... we kind of do this
-- with dungeons, and have this concept of when done." Nine ticks: four cities with no steps, Ashenvale with
-- nothing at level 35, and the four zones really being worked. As a dungeon run whose quests you've all
-- done is "all done" (Dungeons.lua), a picked zone is done for now when the route has nothing there you
-- can do at your level: no step at your level (N.StepAtLevel) that isn't waiting for a step in another
-- zone, and no quest to pick up there at your level (WhereNext.lua). Your tick stays: a done zone only
-- leaves the focus the Flow Router names ("Finishing Desolace, Thousand Needles and The Barrens first")
-- and is marked in the Zones list, and comes back by itself when a step at your level appears there (you
-- level into its quests, or a quest leads you back). The route's split still reads every picked zone
-- (N:Options says why), so a zone turning done moves no step; and the zone of the step you're heading to
-- is never done (its promise: RouteWatch.lua).
-------------------------------------------------------------------------------
-- Pure. picked: { [zone] = true }; summary: N.ZoneFilter's rows ({ zone, name, now, steps });
-- where: { [zone] = W tally ({ quests, name }) }: quests to pick up at your level, nil when not looked
-- up yet (then a zone is never done for lack of them: nothing you picked drops out early);
-- keep: a zone that stays (the step you're heading to is there); nameOf(zone) -> name; isCity(zone) -> bool:
-- a city's quests to pick up don't count (they stay off your route but for riders, N.CityRiders), so a city
-- with no step of yours is done from the start, looked up or not.
-- -> { [zone] = { zone, name, now, pickup, steps, work, done } }, and the working rows, most to do first.
function N.ZoneWork(picked, summary, where, keep, nameOf, isCity)
    local byZone = {}
    for _, z in ipairs(summary or {}) do byZone[z.zone] = z end
    local out, working = {}, {}
    for zone in pairs(picked or {}) do
        local s, w = byZone[zone], where and where[zone]
        local city = isCity and isCity(zone) or false
        local now = s and (s.now or 0) or 0
        local pickup = (not city) and ns.whereNext.Take(w) or 0   -- (26.52.41: what you can take now, not what waits for another quest)
        local row = { zone = zone, name = (s and s.name) or (w and w.name) or (nameOf and nameOf(zone)) or tostring(zone),
                      now = now, pickup = pickup, steps = s and s.steps or 0, work = now + pickup, city = city or nil }
        row.done = row.work == 0 and zone ~= keep and (where ~= nil or city)
        out[zone] = row
        if not row.done then working[#working + 1] = row end
    end
    table.sort(working, function(a, b)
        if a.work ~= b.work then return a.work > b.work end
        return tostring(a.name) < tostring(b.name)
    end)
    return out, working
end
-- Pure: the picked zones still being worked ({ [zone] = true }): picked less the done ones (work: N.ZoneWork's;
-- nil: none known done yet, all of them).
function N.FocusZones(picked, work)
    local out = {}
    for zone in pairs(picked or {}) do
        if not (work and work[zone] and work[zone].done) then out[zone] = true end
    end
    return out
end
-- Pure: the done ones ({ [zone] = true }) of N.ZoneWork's.
function N.DoneZones(work)
    local out = {}
    for zone, row in pairs(work or {}) do if row.done then out[zone] = true end end
    return out
end
N.FOCUS_NAMES = 3   -- zones named in the Flow Router's title; the rest "and N more"
-- Pure: the Flow Router's words for it (26.53.37: the Flow Tracker had them too). picked: { [zone] = true } (the zones being worked); nameOf(zone) -> name;
-- order: N.ZoneWork's working rows (most to do first; nil: by name).
-- "Finishing Desolace, Thousand Needles and The Barrens first"; past three, "... and 2 more first".
function N.PickedNote(picked, nameOf, order)
    local names, seen = {}, {}
    for _, r in ipairs(order or {}) do
        if picked and picked[r.zone] and not seen[r.zone] then seen[r.zone] = true; names[#names + 1] = tostring(r.name or nameOf(r.zone)) end
    end
    local rest = {}
    for z in pairs(picked or {}) do if not seen[z] then rest[#rest + 1] = tostring(nameOf(z)) end end
    table.sort(rest)
    for _, n in ipairs(rest) do names[#names + 1] = n end
    if #names == 0 then return nil end
    local shown, more = {}, #names - N.FOCUS_NAMES
    for i = 1, math.min(#names, N.FOCUS_NAMES) do shown[i] = names[i] end
    if more > 0 then
        return string.format("Finishing %s and %d more first", table.concat(shown, ", "), more)
    end
    if #shown == 1 then return "Finishing " .. shown[1] .. " first" end
    return "Finishing " .. table.concat(shown, ", ", 1, #shown - 1) .. " and " .. shown[#shown] .. " first"
end
-- Pure: the line when every picked zone is done for now: the next suggested zone (nil: say nothing).
function N.DoneNote(suggested)
    if not suggested then return nil end
    return "Your picked zones are done: next, " .. tostring(suggested)
end
-- Pure: the suggested zone to name next: one marked suggested (WhereNext.lua) that you haven't picked, the
-- most XP first. where: { [zone] = tally }; picked: { [zone] = true }. -> its name, or nil
function N.NextSuggested(where, picked)
    local best
    for zone, w in pairs(where or {}) do
        if w.suggested and not (picked and picked[zone]) and not N.IsCity(zone) then
            if not best or (w.xp or 0) > (best.xp or 0) or ((w.xp or 0) == (best.xp or 0) and tostring(w.name) < tostring(best.name)) then best = w end
        end
    end
    return best and best.name or nil
end
-- The zone of the step you're heading to (RouteWatch's trip), among goals; nil if none.
function N.HeadingZone(goals)
    local RW = ns.routeWatch
    local key = RW and RW.trip0 and RW.trip0.key
    if not key then return nil end
    for _, g in ipairs(goals or {}) do
        if type(g) == "table" and g.key == key then return N.GoalZone(g) end
    end
    return nil
end
-- Pure: the zones a quick choice picks. how: "all" (every zone listed),
-- "none", or "here" (only `here`, the zone you're in). -> { [zone] = true }
function N.ZonesOnFor(how, choices, here)
    local on = {}
    if how == "none" then return on end
    if how == "here" then
        if here then on[here] = true end
        return on
    end
    for _, c in ipairs(choices or {}) do on[c.zone] = true end
    return on
end

-- The Zones list (0.35.316): your zones with quest steps, and the zones
-- with quests for your level (WhereNext.lua), a row each. Pure:
--   summary: N.ZoneFilter's; where: { [zone] = tally } (W.ByZone);
--   selected: { [zone] = true } (nil: not picked yet, every zone is in);
--   here: the zone you're in.
-- -> { { zone, name, route = summary row, where = tally, on, here } }:
--   yours first (most steps first), then the suggested, then the rest
--   (most XP first).
-- every: { [zone] = W.FinishEvery's row } (0.35.523): a zone you picked is
-- always listed, even with nothing at your level yet (Desolace at 27), with
-- its levels from there.
-- work: N.ZoneWork's (26.51.21): a picked zone done for now is marked (c.done) and listed after the
-- picked zones still being worked, before the suggested.
-- o (26.53.216, a route mode that works through your zones one at a time) = { now = { [zone] = true } the ones it's on, listed first,
--   done = { [zone] = true } those that left by themselves, each listed while Flow knows it }
function N.ZoneChoices(summary, where, selected, here, every, work, o)
    local byZone, out = {}, {}
    local function row(zone, name)
        local c = byZone[zone]
        if not c then
            c = { zone = zone, name = name, on = selected == nil or (selected[zone] and true or false), here = zone == here, now = o and o.now[zone] or nil }
            byZone[zone] = c
            out[#out + 1] = c
        end
        return c
    end
    for _, z in ipairs(summary or {}) do row(z.zone, z.name).route = z end
    for zone, w in pairs(where or {}) do
        local c = row(zone, w.name)
        c.where = w
        c.name = c.name or w.name
    end
    local extra = {}
    for _, set in ipairs({ selected or {}, o and o.now or {}, o and o.done or {} }) do for zone in pairs(set) do extra[zone] = true end end
    for zone in pairs(extra) do
        local e = every and every[zone]
        if byZone[zone] or e or (work and work[zone]) or (o and not o.done[zone]) then   -- (26.52.81: a ticked zone is always listed, or it couldn't be unticked)
            local c = row(zone, e and e.name or (N.ZoneNameOf and N.ZoneNameOf(zone)) or tostring(zone))
            c.every = e
        end
    end
    for _, c in ipairs(out) do
        local wk = c.on and work and work[c.zone]
        c.done = (o and o.done[c.zone] or (wk and wk.done)) and true or nil
        c.unticks = o ~= nil or nil
    end
    local function rank(c) return (c.now and 0) or (c.on and (c.done and 2 or 1)) or ((c.where and c.where.suggested) and 3) or 4 end
    table.sort(out, function(a, b)
        local ra, rb = rank(a), rank(b)
        if ra ~= rb then return ra < rb end
        local sa, sb = a.route and a.route.steps or 0, b.route and b.route.steps or 0
        if sa ~= sb then return sa > sb end
        local xa, xb = a.where and a.where.xp or 0, b.where and b.where.xp or 0
        if xa ~= xb then return xa > xb end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end
-- The list as it is now.
-- What a city gives you, for the grey line under the zones (N.ZoneMenuItems).
N.CITY_TIP = { "Cities aren't picked",
    "A city isn't a place you quest. Flow brings in from it, whatever zones you pick:",
    "- your class quests;",
    "- a quest that sends you into one of your zones (\"leads to ...\");",
    "- the next part of a chain into your zones, and profession quests, while you're there anyway (\"while you're here\").",
    "The rest of a city's quests stay off your route, and Flow accepts only your route's quests there." }
-- Pure (0.35.789): the rows ({ zone, ... }) less the cities: they aren't picked (N.IsCity).
function N.NotCities(rows, isCity)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if not (type(r) == "table" and isCity(r.zone)) then out[#out + 1] = r end
    end
    return out
end
function N.ZoneChoicesNow()
    local p = N.PlayerPos and N:PlayerPos()
    local here = p and N.ZoneOf(p.map)
    local W = ns.whereNext
    local where = W and W.ByZone and W.ByZone() or {}
    local every = W and W.EveryByZone and W.EveryByZone() or {}
    local RM = ns.routeMode
    local own = RM.Zoned() and { now = RM.Ask("zones") or {}, done = RM.AskZoned("doneZones") or {} } or nil
    local list = N.NotCities(N.ZoneChoices(N.zoneSummary, where, N.ZonesTicked(), here, every, N.zoneWork, own), N.IsCity)
    -- (0.35.744) Each row's own level range (the map's, MapZoneLevels.lua) and its continent.
    local ZL = ns.mapZoneLevels
    local mine = here and N.ContinentName(here)
    local level = UnitLevel and UnitLevel("player") or nil   -- (26.51.21: "12 above your level")
    for _, c in ipairs(list) do
        c.level = level
        c.left = c.on and ns.zonesLeft.by[c.zone] or nil   -- (26.52.81: what's left there, sorted: ZonesLeft.lua)
        -- (0.35.959: the game's own range when it gives one, ZL.Levels.)
        local lo, hi = nil, nil
        if ZL and ZL.Levels then lo, hi = ZL.Levels(c.zone) end
        if lo then c.range = { lo, hi } end
        c.cont, c.myCont = N.ContinentName(c.zone), mine
    end
    return list, here
end
-- The continent a zone's map is on, by the game's map tree ("Kalimdor"), or nil.
function N.ContinentName(map)
    if not (map and C_Map and C_Map.GetMapInfo) then return nil end
    local m, guard = map, 0
    while m and guard < 8 do
        local ok, info = pcall(C_Map.GetMapInfo, m)
        if not (ok and type(info) == "table") then return nil end
        if info.mapType == 2 then return info.name end   -- (Enum.UIMapType.Continent)
        m, guard = info.parentMapID, guard + 1
    end
    return nil
end

-- Pure: a zone's row: "Ashenvale 18-30: 22 to pick up - suggested".
-- (0.35.744) "When I go into the route ... under zone, it says that Ashenvale is level 19 to 60 ... we
-- have it right on the map." With nothing at your level there, the row took its levels from every
-- quest you hadn't done in the zone, a level-60 one too, and called all twelve "not yet at your level"
-- (they're the ones left at any level). Now: the zone's own range when Flow has it (c.range, as the
-- map shows it), else the quests'; "12 left, none at your level now"; "here" and the continent (only
-- when it isn't yours) at the end, short, so the row doesn't grow.
N.NOW_SIGN = "|TInterface\\ChatFrame\\ChatFrameExpandArrow:12:12|t "   -- (before the zone a route mode is on now)
function N.ZoneChoiceText(c)
    local w, r = c.where, c.route
    local e = (not (w or r)) and c.every or nil   -- (only its levels from every zone: nothing at yours)
    local lo, hi
    if c.range then lo, hi = c.range[1], c.range[2]
    else
        lo = math.min(w and w.min or 999, r and r.min or 999, e and e.min or 999)
        hi = math.max(w and w.max or 0, r and r.max or 0, e and e.max or 0)
    end
    local parts = {}
    -- (26.52.81) Each of its quests asked: "Mulgore 1-10: done: 1 left, far below you". The steps you have there stay said.
    local sorted = c.done and c.left or nil
    if sorted then
        parts[1] = ns.zonesLeft.Words(sorted)
        if r and r.steps > 0 then parts[2] = string.format("%d step%s for later", r.steps, r.steps == 1 and "" or "s") end
    elseif c.done then
        -- (26.51.21) A picked zone done for now (N.ZoneWork): "Ashenvale 18-30: done for now, 12 above your level".
        parts[#parts + 1] = "done for now"
        if r and r.steps > 0 then parts[#parts + 1] = string.format("%d step%s for later", r.steps, r.steps == 1 and "" or "s") end
        if e and (e.quests or 0) > 0 then
            parts[#parts + 1] = (e.min and c.level and e.min > c.level) and string.format("%d above your level", e.quests)
                or string.format("%d left, none at your level now", e.quests)
        end
    else
        if r and r.steps > 0 then parts[#parts + 1] = string.format("%d step%s", r.steps, r.steps == 1 and "" or "s") end
        local take = ns.whereNext.Take(w)
        if take > 0 then parts[#parts + 1] = string.format("%d to pick up", take) end
        if e and (e.quests or 0) > 0 then parts[#parts + 1] = string.format("%d left, none at your level now", e.quests) end
    end
    -- (26.52.41) "Desolace: 16 to pick up", with none you could take: the ones that wait are said apart.
    if w and not sorted and (w.later or 0) > 0 then
        local k = w.kinds or {}
        local after, high = k.after or 0, k.level or 0
        if after > 0 then parts[#parts + 1] = string.format("%d wait%s for another quest", after, after == 1 and "s" or "") end
        if high > 0 then parts[#parts + 1] = string.format("%d above your level", high) end
    end
    -- (26.53.197) What its quests give you to wear (ZoneRewards.lua).
    if w and not c.done then parts[#parts + 1] = ns.zoneRewards.RowWords(w.ups) end
    local text = tostring(c.name) .. ((lo and hi and lo <= hi) and (" " .. (lo == hi and tostring(lo) or (lo .. "-" .. hi))) or "")
    if #parts > 0 then text = text .. ": " .. table.concat(parts, ", ") end
    if c.now then text = N.NOW_SIGN .. "|cffffd200" .. text .. " · now|r" end
    if c.here then text = text .. " · here" end
    if c.cont and c.myCont and c.cont ~= c.myCont then text = text .. " |cff999999· " .. c.cont .. "|r" end
    if w and w.suggested then text = text .. " |cffffd100- suggested|r" end
    return text
end

-- Pure: a zone's tooltip: its name, then short lines (what's on your route
-- there, what you could pick up, how it levels: WhereNext.lua).
function N.ZoneChoiceTip(c)
    local lines = { tostring(c.name) .. (c.cont and (" (" .. c.cont .. ")") or "") }
    local w, r = c.where, c.route
    if c.range then lines[#lines + 1] = string.format("The zone: levels %d-%d", c.range[1], c.range[2]) end
    if c.now then lines[#lines + 1] = "|cffffd200Flow is on this zone now.|r" end
    lines[#lines + 1] = c.zone and ns.finishZone.TipLine(c.zone) or nil
    if w and w.suggested then lines[#lines + 1] = "|cffffd100Suggested: " .. tostring(w.why) .. "|r" end
    if c.done and c.unticks then
        lines[#lines + 1] = "Done for now: nothing here you can do at your level, so it isn't ticked any more. Flow offers it again when something opens here."
    elseif c.done then
        lines[#lines + 1] = "Done for now: nothing here you can do at your level, so it doesn't pull your route. It stays picked, and comes back by itself when there's a quest here for you."
    end
    -- (0.35.744) What "left" means: quests you haven't done there, at any level, none you can pick up now
    -- (too low or high, or waiting on another quest first).
    local e = (not (w or r)) and c.every or nil
    if c.left then
        for _, l in ipairs(ns.zonesLeft.TipLines(c.left, c.level and ns.xpValue.Estimate(c.level))) do lines[#lines + 1] = l end
        e = nil
    end
    if e and (e.quests or 0) > 0 then
        lines[#lines + 1] = string.format("%d quest%s you haven't done here (levels %s-%s): none to pick up at your level now (too high or low, or waiting on another quest).",
            e.quests, e.quests == 1 and "" or "s", tostring(e.min), tostring(e.max))
    end
    if r and r.steps > 0 then
        local levels = r.min and (r.min == r.max and string.format(", level %d", r.min) or string.format(", levels %d-%d", r.min, r.max)) or ""
        lines[#lines + 1] = string.format("Your route here: %d step%s%s%s", r.steps, r.steps == 1 and "" or "s",
            r.accept > 0 and string.format(" (%d to accept)", r.accept) or "", levels)
    end
    if r and r.classSpells then
        local spells = {}
        for s in pairs(r.classSpells) do spells[#spells + 1] = s end
        table.sort(spells)
        lines[#lines + 1] = "Class quest here: " .. table.concat(spells, ", ")
    end
    local W = ns.whereNext
    if w and W and W.TipLines then
        for _, l in ipairs(W.TipLines(w, c.left ~= nil, c.more)) do lines[#lines + 1] = l end
    elseif not w and not c.left then
        lines[#lines + 1] = "No quests to pick up here for your level"
        if c.every and c.on then
            lines[#lines + 1] = N.AheadNote()
        end
    end
    return lines
end

-- Pure but for the setting: what happens to a picked zone that's above you.
function N.AheadNote(above)
    above = above or (ns.quests and ns.quests.Above and ns.quests.Above()) or 2
    return string.format("Picked: its quests come onto your route as you reach them, up to %d level%s above you (Flow menu, Quest levels). Its flight path and its other errands are on your route now.",
        above, above == 1 and "" or "s")
end

-- (26.53.307) While Auto manages the zones a zone's row is dimmed and still takes a click: nil, or true. Not the one it's on.
function N.ZoneDim(zone) return ns.menu.AutoDim(ns.focusMode.ZONES, zone) end
-- "Every zone, by continent" (0.35.523): every zone with quests you haven't
-- done, whatever their levels, under its continent (yours first), the
-- lowest first; a tick picks it. Pure but for the lookups, which the tests
-- pass in. rows: W.every's; isOn(zone) -> bool; here: your zone.
function N.EveryZoneItems(rows, myCont, isOn, here)
    local W = ns.whereNext
    local items = { { title = true, text = "Every zone, by continent",
        tipLines = { "Every zone, by continent", "Every zone with quests you haven't done, whatever their levels. Tick the ones you're heading for: their quests come onto your route as you reach them." } } }
    local groups = W and W.ByContinent and W.ByContinent(rows, myCont) or {}
    if #groups == 0 then
        items[#items + 1] = { text = "|cff888888Looking through the quest data: open this again in a moment|r", disabled = true }
    end
    for _, g in ipairs(groups) do
        items[#items + 1] = { title = true, text = g.name }
        for _, r in ipairs(N.NotCities(g.zones, N.IsCity)) do   -- (0.35.789: cities aren't picked)
            local levels = (r.min and r.max) and (r.min == r.max and (" level " .. r.min) or string.format(" levels %d-%d", r.min, r.max)) or ""
            local zone = r.zone
            local function tip()
                return string.format("%d quest%s you haven't done. ", r.quests or 0, (r.quests or 0) == 1 and "" or "s") .. (ns.routeMode.AskZoned("zoneTip", zone) or "Ticked: one of your zones.")
            end
            items[#items + 1] = { text = tostring(r.name) .. ":" .. levels .. (zone == here and " (you're here)" or ""), stay = true, every = zone,
                checked = isOn(zone), dim = N.ZoneDim(zone), tip = tip(),
                func = function() N.SetZoneOn(zone, not N.ZoneTicked(zone)) end,
                refresh = function(it) it.checked, it.dim, it.tip = N.ZoneTicked(zone), N.ZoneDim(zone), tip() end }
        end
    end
    -- (0.35.814: "< Your zones" is the first row now, and every pop-out's: Menu.lua's back rows.)
    return items
end
local function everyMenu()
    local W = ns.whereNext
    local p = N:PlayerPos()
    local rows = W and W.every or {}
    if W and #rows == 0 then pcall(W.Scan, true, true) end
    ns.menu:Open(N.EveryZoneItems(rows, p and p.cont, N.ZoneTicked, p and N.ZoneOf(p.map)),
        { home = { name = "Your zones", section = "Zones", build = function() return ns.menu:RouteItems() end } })
end
N._everyMenu = everyMenu   -- (tests)

function N.SelectZones(how)
    local choices, here = N.ZoneChoicesNow()
    if how == "here" and N.IsCity(here) then
        ns:Print(tostring(N.ZoneNameOf(here)) .. " is a city: cities aren't picked, so your zones stay as they are.")
        return false
    end
    local mode, set = ns.routeMode.On(), N.ZonesOnFor(how, choices, here)
    if ns.routeMode.Zoned() then ns.routeMode.AskZoned("setZones", set) return end
    ns.db.nav.zonesOn = set
    if mode then ns:Print("Your own zones are changed. They count again when " .. tostring(mode.word) .. " ends" .. (mode.zones and ": until then its zones do." or ".")) end
    zonesChanged("zones: select " .. tostring(how))
end
function N.ZoneLines()
    local choices = N.ZoneChoicesNow()
    if #choices == 0 then return { "zones: none with quests for you yet" } end
    local who = ns.routeMode.AskZoned("zoneLine")
    local flow = ns.routeMode.AskZoned("flowPicks") == true
    local out = { who and (who .. (flow and ". The zones with something for you:" or ". The zones, [x] ticked:")) or string.format("your questing zones, [x] picked (%d quest steps left out of the route now%s):", N.zoneLeftOut or 0,
        N.ZonesFirstOn() and "; finishing the picked zones first" or "") }
    -- (26.51.21) The zones being worked now, as the Flow Tracker says it.
    if N.ZonesFirstOn() and N.zoneNote then out[#out + 1] = "  now: " .. N.zoneNote end
    for _, l in ipairs(ns.finishZone.Lines()) do out[#out + 1] = l end
    for _, l in ipairs(ns.wholeWay.Lines()) do out[#out + 1] = l end
    for _, l in ipairs(ns.bankFetch.Lines()) do out[#out + 1] = l end
    for _, c in ipairs(choices) do
        out[#out + 1] = "  " .. (c.on and "[x] " or "[ ] ") .. N.ZoneChoiceText(c)
        if c.left then out[#out + 1] = "        " .. ns.zonesLeft.SplitText(c.left) end   -- (26.52.81: which quests those are)
    end
    out[#out + 1] = who and "  /flow zones on <zone>: only the zones you tick, this one too; /flow zones off <zone> unticks it; /flow zones here: only this one; /flow zones none: Auto manages zones"
        or "  /flow zones on <zone> picks a zone; /flow zones off <zone> leaves it out; /flow zones all | none | here; /flow zones first (on or off)"
    return out
end
ns.commands.zones = function(arg)
    arg = arg or ""
    local cmd, rest = arg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    -- (A route mode with zones of its own says what it does with them.)
    local function say(words) ns:Print(ns.routeMode.AskZoned("zoneLine") or words) end
    if cmd == "all" then
        N.SelectZones("all")
        say("every zone listed is picked")
        return
    end
    if cmd == "none" or cmd == "here" then
        if N.SelectZones(cmd) == false then return end
        say(cmd == "none" and "no zone is picked: tick the ones you want (Flow Router, Route, Zones, or /flow zones on <zone>)"
            or "only the zone you're in is picked")
        return
    end
    if cmd == "first" then
        N.SetZonesFirst(not N.ZonesFirstSet())
        ns:Print("finish each zone before leaving it: " .. (N.ZonesFirstSet() and "on (what you started counts in any zone)" or "off (the zone you're in first; unticked zones are left out)"))
        return
    end
    if cmd == "off" or cmd == "on" then
        local W = ns.whereNext
        local z = N.ZoneByName(N.ZoneChoicesNow(), rest) or N.ZoneByName(W and W.every, rest)   -- (any zone, at any level: 0.35.523)
        if not z then ns:Print("no zone with quests for you called \"" .. tostring(rest) .. "\" (/flow zones lists them)") return end
        N.SetZoneOn(z.zone, cmd == "on")
        say(cmd == "off" and (z.name .. " is left out of your route: its quests stay in your log. /flow zones on " .. z.name .. " puts it back.")
            or (z.name .. " is one of your zones: its quests are on your route"))
        return
    end
    for i, l in ipairs(N.ZoneLines()) do if i == 1 then ns:Print(l) else print(l) end end
end
-- (26.52.81) "Should I just be turning these off when they say none at your level now?" One row for it, above the ticked
-- zones: it unticks every one that's done for now (N.ZoneWork), in one change.
-- Pure: those of `picked` that are done, by name: { { zone, name } }. work: N.ZoneWork's.
function N.SpentZones(picked, work)
    local out = {}
    for zone in pairs(picked or {}) do
        local row = work and work[zone]
        if row and row.done and not row.city then out[#out + 1] = { zone = zone, name = tostring(row.name) } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
function N.UntickSpent()
    local spent = N.SpentZones(N.ZonesSel(), N.zoneWork)
    if #spent == 0 then return 0 end
    for _, z in ipairs(spent) do
        if ns.db.nav.zonesOn then ns.db.nav.zonesOn[z.zone] = nil end
    end
    zonesChanged(#spent .. " zones done for now unticked")
    return #spent
end
-- Pure: the row's words and its tooltip. first: "Finish each zone" is on (then what's in your log in an unticked
-- zone stays on the route; else it waits in your log, all but the finished ones: N.ZoneFilter).
function N.UntickWords(spent, first)
    local names = {}
    for _, z in ipairs(spent) do names[#names + 1] = z.name end
    local n = #spent
    return n == 1 and "Untick the 1 zone with nothing for you now" or string.format("Untick the %d zones with nothing for you now", n), {
        "Nothing for you now", table.concat(names, ", ") .. ".",
        "Nothing is lost: quests in your log stay there, and " .. (first and "they stay on your route."
            or "finished ones are still handed in on your route. One you haven't finished waits until its zone is ticked again."),
        "Leaving them ticked does no harm either: they don't pull your route, and count again when there's something for you." }
end
function N.UntickItem(always)   -- (always: the row also when there's nothing to untick, greyed)
    local it = { stay = true, untick = true, func = function() N.UntickSpent() end }
    it.refresh = function(row)
        local spent = N.SpentZones(N.ZonesSel(), N.zoneWork)
        row.disabled = #spent == 0 or nil
        if #spent == 0 then row.text, row.tipLines = "Every ticked zone has something for you now", nil return end
        row.text, row.tipLines = N.UntickWords(spent, N.ZonesFirstOn())
    end
    it.refresh(it)
    if it.disabled and not always then return nil end
    return it
end
-- The Flow menu's entries: one row about Auto (its switch, or while it leads "Let Auto manage zones"), then a tick a zone (your zones, then the suggested,
-- then the rest, each with its levels and a tooltip of what it holds), then
-- (under a line) the quick choices. ("Finish each zone before leaving it" is
-- under Order.)
function N.ZoneMenuItems()
    local items = {}
    local choices, here = N.ZoneChoicesNow()
    -- (26.53.228) The first row is there whether Auto is on or not, and a click on it leaves the menu open: so the rows that are only for
    -- one of the two are all built, and each says when it's drawn whether it shows (gone).
    local FM, RM = ns.focusMode, ns.routeMode
    local byZone   -- the zones as they are at this drawing: whose ticks count, and which one is worked now, change with Auto
    local top = FM.TopItem()
    local topNow = top.refresh
    top.refresh = function(row) byZone = nil; topNow(row) end
    local function asNow(c)
        if not byZone then
            byZone = {}
            for _, z in ipairs((N.ZoneChoicesNow())) do byZone[z.zone] = z end
        end
        return byZone[c.zone] or c
    end
    local function yours(it, fits)   -- a row for your own ticks, not Auto's. fits() -> does it show otherwise? (nil: yes)
        local now = it.refresh
        it.refresh = function(row)
            if now then now(row) end
            row.gone = RM.Zoned() ~= nil or (fits and not fits(row)) or nil
        end
        it.refresh(it)
        items[#items + 1] = it
    end
    items[1] = top
    items[2] = ns.menu.AutoTick(FM.ZONES)
    items[3] = FM.LineItem()
    local spent = N.UntickItem(true)
    local had = not spent.disabled   -- (after its click it stays, and says there's nothing more)
    yours(spent, function(row) had = had or not row.disabled return had end)
    pcall(ns.zoneRewards.Look)   -- (26.53.197: you look at the zones: what their quests give is brought up to date)
    -- (0.35.789) No cities here: they aren't picked (N.IsCity). A grey line under the zones says what a
    -- city gives you instead, for anyone looking for the Undercity.
    for _, c in ipairs(choices) do
        local function zoneTip()
            return RM.AskZoned("zoneTip", c.zone) or N.ZonesFirstOn() and "Ticked: new quests from it are on your route, once what you started is done. Unticked: none are. The quests you started there count either way: the route finishes one zone at a time."
                or "Ticked: you quest here, and its quests are on your route. Unticked: left out (quests in your log stay there)."
        end
        local it = { text = N.ZoneChoiceText(c), stay = true, checked = N.ZoneTicked(c.zone), dim = N.ZoneDim(c.zone), zoneRow = true, tip = zoneTip(),
            func = function() N.SetZoneOn(c.zone, not N.ZoneTicked(c.zone)) end,
            refresh = function(row)
                c = asNow(c)
                row.checked, row.text, row.tip, row.dim = N.ZoneTicked(c.zone), N.ZoneChoiceText(c), zoneTip(), N.ZoneDim(c.zone)
            end }
        -- (Its tooltip is made when it's asked for: with Ctrl held or not, and with what has been read by then.)
        items[#items + 1] = setmetatable(it, { __index = function(_, key)
            if key ~= "tipLines" then return nil end
            c.more = N.MoreHeld()
            return N.ZoneChoiceTip(c)
        end })
    end
    items[#items + 1] = { text = "|cff888888Cities aren't picked|r", disabled = true, cityLine = true,
        tipLines = N.CITY_TIP }
    local W = ns.whereNext
    if W and W.scanning then
        items[#items + 1] = { text = "|cff888888Looking up the zones for your level...|r", disabled = true }
    end
    -- (0.35.523) Any zone, at any level, by continent.
    items[#items + 1] = { text = "Every zone, by continent", opens = true, everyZones = true,
        tipLines = { "Every zone, by continent", "Every zone with quests you haven't done, whatever their levels, under its continent. Pick one you're heading for, even above you." },
        func = function() C_Timer.After(0.05, everyMenu) end }
    items[#items + 1] = { rule = true }
    -- (Not in Auto: there it would be that zone's own row above, said again.)
    if here then
        yours({ text = "Quest in the zone you're in (" .. N.ZoneNameOf(here) .. ")", stay = true,
            func = function() N.SetZoneOn(here, true) end,
            tip = "Adds the zone you're in to your zones: its quests come onto your route." }, function() return not N.ZoneTicked(here) end)
    end
    -- ("Select all zones", not "Select all": Route includes has a Select all
    -- of its own, and no entry may be in the Flow menu twice.)
    yours({ text = "Select all zones", stay = true, func = function() N.SelectZones("all") end })
    yours({ text = "Select no zones", stay = true, func = function() N.SelectZones("none") end,
        tip = "Untick every zone, then tick the ones you want." })
    if not N.IsCity(here) then   -- (0.35.789: in a city it would leave you no zones)
        items[#items + 1] = { text = here and ("Current zone only (" .. N.ZoneNameOf(here) .. ")") or "Current zone only", stay = true,
            func = function() N.SelectZones("here") end }
    end
    items[#items + 1] = FM.OffItem()
    return items
end

-- Steps that wait for one on another continent. Pure:
--   awayOf(g) -> the continent a step is on when that isn't yours (nil: here)
--   words(wait, waiting) -> blockedBy, blockedShort for the step across the
--     sea itself (waiting = false) or for one that waits for it (true)
--   -> kept, held: the away steps something waits for and everything that
--      waits (in turn) for them are held; an away step nothing waits for
--      stays as it was.
function N.HoldForAway(shown, awayOf, words)
    local away = {}
    for _, g in ipairs(shown or {}) do
        if awayOf(g) ~= nil then away[g.key] = g end
    end
    local held = {}
    if not next(away) then return shown, held end
    local off, needed = {}, {}
    for k, g in pairs(away) do off[k] = g end
    local kept = shown
    while true do
        local nextKept, changed = {}, false
        for _, g in ipairs(kept) do
            local wait
            if not away[g.key] and not g.finished then
                for _, dep in ipairs(g.deps or {}) do
                    if off[dep] then wait = off[dep] break end
                end
            end
            if wait then
                -- (The step across the sea it comes down to.)
                local root = wait.awayRoot or wait
                needed[root.key] = root
                local c = {}
                for k, v in pairs(g) do c[k] = v end
                c.blockedBy, c.blockedShort = words(root, true)
                c.awayRoot = root
                held[#held + 1] = c
                off[g.key] = c
                changed = true
            else
                nextKept[#nextKept + 1] = g
            end
        end
        kept = nextKept
        if not changed then break end
    end
    -- The away steps that are waited for: listed too, saying where they are.
    local out = {}
    for _, g in ipairs(kept) do
        if needed[g.key] then
            local c = {}
            for k, v in pairs(g) do c[k] = v end
            c.blockedBy, c.blockedShort = words(g, false)
            c.awayHeld = true   -- (held only because it is across the sea: HearthWhere.lua)
            table.insert(held, 1, c)
        else
            out[#out + 1] = g
        end
    end
    return out, held
end
-- The continent a step is on when none of its places is on yours (nil: it
-- has a place here, or none Flow knows).
function N.AwayCont(g, mine)
    local other
    for _, pt in ipairs(g.points or {}) do
        if pt.wx == nil and pt.map then
            local cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y)
            pt.cont, pt.wx, pt.wy = cont, wx, wy
            if not wx then pt.wx = false end
        end
        if pt.wx and pt.cont == mine then return nil end
        if pt.wx and pt.cont ~= nil then other = pt.cont end
    end
    return other
end
-- Pure: the words, from a step's text, its zone, its continent and how to
-- cross. The row's few words name the zone when it's known (0.35.309: three
-- rows said "overseas" and "waits for a step overseas", and only the tooltip
-- said Silverpine Forest).
function N.AwayText(text, zone, continent, hint, waiting)
    local where = (zone and (zone .. ", ") or "") .. (continent or "another continent")
    if waiting then
        return string.format("first: %s. That's in %s.%s", text, where, hint and (" " .. hint) or ""),
            zone and ("after " .. zone) or "waits for a step overseas"
    end
    return string.format("It's in %s, not on this continent.%s", where, hint and (" " .. hint) or ""),
        zone and ("in " .. zone) or "overseas"
end
function N.AwayWords(wait, waiting)
    local pt = wait.points and wait.points[1]
    local zoneMap = pt and pt.map and N.ZoneOf and N.ZoneOf(pt.map)
    local info = zoneMap and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(zoneMap)
    local D = ns.dungeons
    local cont = pt and pt.cont
    local continent = D and D.CONTINENTS and cont ~= nil and D.CONTINENTS[cont] or nil
    local hint = D and D.TravelHint and cont ~= nil and D.TravelHint(cont, UnitFactionGroup and UnitFactionGroup("player")) or nil
    return N.AwayText(wait.text or wait.title or wait.key, info and info.name or nil, continent, hint, waiting)
end

-- Splits the steps into quest steps and profession steps. Off, or with
-- nothing but profession steps left, everything stays on the main arrow.
--   keep(g): a profession step that stays on the main route anyway (one you picked: N.PickedKeep)
function N.SplitProfessions(list, on, keep)
    if not on then return list, {} end
    local quest, prof = {}, {}
    for _, g in ipairs(list) do
        if N.ProfPlace(g, on, keep) == "beside" then prof[#prof + 1] = g else quest[#quest + 1] = g end
    end
    if #quest == 0 then return list, {} end
    return quest, prof
end
-- (26.53.42) Where one step goes, and by which rule (the diagnostics say it): "beside" the route or on it.
function N.ProfPlace(g, on, keep)
    if g and g.passing then return "route", ns.craftBank.WHY end
    if not N.IsProfessionStop(g) then return "route", ns.trainStop.Is(g) and ns.trainStop.Why(g) or "not a profession step" end
    if not on then return "route", "profession steps show on the route" end
    if keep and keep(g) then return "route", "you picked it yourself" end
    return "beside", "gathering, making and buying go by how profession steps show"
end
-- (0.35.822) A step you picked yourself stays on the main route whatever way profession steps show:
-- the next step you chose (its ^: N.selection.first) or a step that is a line of your custom route on
-- its own (Focus.lua: First Aid from Flow Improvements, the dot), while that custom route is the route.
-- Pure: first: the picked key (nil: none); lineKeys: { [key] = true } (nil: none).
function N.PickedStepOf(g, first, lineKeys)
    if type(g) ~= "table" or type(g.key) ~= "string" then return false end
    if first ~= nil and g.key == first then return true end
    return lineKeys ~= nil and lineKeys[g.key] == true
end
-- -> keep(g) for N.SplitProfessions, read once per plan.
--   steps: the steps there are: what a picked one waits for stays with it (Picks.lua PK.WithDeps)
function N.PickedKeep(steps)
    local F = ns.focus
    local keys = F and F.Active and F.Active() and not F.idle and F.LineKeys and F.LineKeys() or nil
    -- (26.52.101: every step you put first, not only the one that leads)
    local function picked(g) return N.PickedStepOf(g, nil, keys) or (g ~= nil and (ns.picks.At(g.key) ~= nil or ns.onlyQuest.Has(g.key))) end
    local with = ns.picks.WaitedFor(steps, picked)
    if not with then return picked end
    return function(g) return picked(g) or (g ~= nil and with[g.key] == true) end
end

-- Turn the faint profession arrow on or off, and redo the route.
function N:SetProfArrow(on)
    ns.db.nav.profArrow = on and true or false
    if not on then ns.db.nav.profArrowSide = false; ns.db.nav.profArrowEcho = nil end   -- (0.35.597: "beside" is a way to show the faint arrow; 0.35.975: the echo too)
    N.Ticked("where your profession steps go")
end
-- (0.35.586) The faint profession arrow beside the main one instead of under it. (0.35.597: turning it
-- on turns the faint arrow on: "it let me keep both the faint one underneath and the one on the side".)
function N:SetProfArrowSide(on)
    ns.db.nav.profArrowSide = on and true or false
    if on then ns.db.nav.profArrowEcho = nil end   -- (one arrow of their own: beside it, not the echo too)
    if N.arrowFrame then N.arrowFrame.stackSig = nil end
    if on and ns.db.nav.profArrow ~= true then self:SetProfArrow(true) end
end
-- (0.35.597) One choice of three: "route" (steps on the one route), "under" (their own faint arrow under
-- the main one), "beside" (their own faint arrow, down and to the right).
function N.ProfMode()
    local cfg = ns.db and ns.db.nav or {}
    if cfg.profArrow ~= true or (ns.profFocus and ns.profFocus.On()) then return "route" end
    if cfg.profMinimap == true then return "minimap" end   -- (0.35.632: off the route, no arrow of their own)
    -- (0.35.975: "echo", one more way, only when you chose it; a saved "beside" stays "beside".)
    if cfg.profArrowEcho == true then return "echo" end
    return cfg.profArrowSide == true and "beside" or "under"
end
-- (0.35.619) The four ways profession steps show, the first being the default: "profession steps on
-- the minimap only ... we show the professions on the minimap as the user's coming through". "minimap":
-- Professions isn't on the route (the Route includes tick off): the herbs and ore near you are marked on
-- the minimap (MinimapPin.lua) with a pointer to the nearest; "route", "under", "beside": on the route,
-- on the route with the needle, the small arrow (N.ProfMode).
-- (0.35.632) The four ways, in the profession arrow's own menu and under Route, Professions alike.
-- (26.53.42) What they're about: not training, which has a tick of its own.
N.PROF_WHAT = "Gathering, making and buying for your professions; training stays on your route (its tick is Trainers). "
N.PROF_WAYS = {
    { mode = "minimap", text = "On the minimap only", state = "on the minimap only",
      tip = N.PROF_WHAT .. "Off the route and no arrow: the minimap points to the next profession step (or the nearest herb or ore that raises your skill), and the Flow Tracker names it above your top step." },
    { mode = "route", text = "On the route", state = "on the route",
      tip = N.PROF_WHAT .. "They're steps on the one route, where the Flow key does their steps." },
    { mode = "under", text = "A faint needle under the main arrow", state = "a faint needle",
      tip = N.PROF_WHAT .. "They get a route of their own and a long faint needle under the main arrow, which then only takes you to the rest." },
    { mode = "beside", text = "A small arrow of their own", state = "a small arrow",
      tip = N.PROF_WHAT .. "They get a route of their own and a small violet arrow, down and to the right of the main one to start with. Ctrl + drag moves both arrows; Ctrl + right-drag pulls it away on its own; right-click it for its words above or under it. The main arrow keeps its size." },
    -- (0.35.975, a contributor's, pull request 64) One more way, off unless you choose it.
    { mode = "echo", text = "Echo of the main arrow (not checked in game yet)", state = "an echo",
      tip = "Not checked in game yet. " .. N.PROF_WHAT .. "They get a route of their own and a violet see-through copy of the main arrow behind it, pointing to the profession step. "
          .. "While the two point within about 30 degrees of each other it sits tucked under the main arrow; past that it slides out below it, "
          .. "where you can click it, right-click it for its options, or Ctrl + drag it. The main arrow then only takes you to the rest." },
}
-- (0.35.635) "off": the Professions tick off, "not part of the route or on the map".
function N.ProfShow()
    if not (N.Includes and N:Includes("professions")) then return "off" end
    return N.ProfMode()
end
-- (0.35.632) "I really want the minimap only, so I click that, and it removes it from the list, which it
-- shouldn't. It should still be at the top, just above my next step." On the minimap only, profession
-- steps stay Flow's steps, off the route (as with their own arrows) but with no arrow: the minimap
-- points to the next one and the Flow Tracker names it above your top step (RouteTracker.lua).
function N:SetProfShow(mode)
    if not self:Includes("professions") then self:SetKind("professions", true) end
    self:SetProfMode(mode)
end
-- (0.35.597) "when I pick both of those, I don't see any professions additional arrow": what the faint
-- arrow is doing, for the diagnostics, so the next report says which part didn't happen.
function N.ProfArrowLines()
    local f = N.arrowFrame
    local h = f and f.prof
    local c = N.profChoice
    local out = { string.format("Flow: profession arrow: %s; Professions on the route: %s; on: %s",
        N.ProfMode(), tostring(N.Includes and N:Includes("professions")), tostring(N.ProfPointerOn and N:ProfPointerOn())) }
    out[#out + 1] = string.format("  its own steps: %d; its next: %s", N.profGoals and #N.profGoals or 0,
        c and string.format("%s, %d yd", tostring(c.goal and (c.goal.text or c.goal.key)), c.d or -1) or "none")
    if h then
        local p, rel, rp, x, y = h:GetPoint(1)
        out[#out + 1] = string.format("  shown %s (the arrow %s); mode %s; needle %s; beside %s; slid %s; at %s of %s %s %.0f, %.0f; scale %.2f",
            tostring(h:IsShown()), tostring(f:IsShown()), tostring(h.mode), tostring(h.arrow and h.arrow:IsShown()), tostring(h.side), tostring(h.slid),
            tostring(p), rel == f and "the arrow" or tostring(rel and rel.GetName and rel:GetName()), tostring(rp), x or 0, y or 0, h:GetScale() or 0)
    end
    for _, l in ipairs(N.ProfPlaceLines()) do out[#out + 1] = l end
    return out
end
-- (26.53.42) For the diagnostics: each profession step and each training, on the route or beside it, and the rule that put
-- it there (N.ProfPlace). only: "route" or "beside" (nil: both)
N.PLACE_LINES = 20
function N.ProfPlaceLines(only)
    local out, more = {}, 0
    local all = {}
    for _, list in ipairs({ goals, N.profGoals or {} }) do for _, g in ipairs(list) do all[#all + 1] = g end end
    local on, keep = N:ProfPointerOn(), N.PickedKeep(all)
    for i, list in ipairs({ goals, N.profGoals or {} }) do
        for _, g in ipairs(list) do
            if N.IsProfessionStop(g) or ns.trainStop.Is(g) then
                local place, why = N.ProfPlace(g, on, keep)
                if i == 1 and place == "beside" then place, why = "route", "nothing else is left for the route" end
                if not only or place == only then
                    if #out < N.PLACE_LINES then
                        out[#out + 1] = string.format("  %s [%s]: %s the route: %s", tostring(g.text or g.title), tostring(g.key), place == "beside" and "beside" or "on", why)
                    else more = more + 1 end
                end
            end
        end
    end
    if more > 0 then out[#out + 1] = string.format("  and %d more", more) end
    return out
end
function N:SetProfMode(mode)
    ns.db.nav.profArrowSide = (mode == "beside")
    ns.db.nav.profArrowEcho = (mode == "echo") or nil   -- (0.35.975: saved only when chosen)
    local wasMini = ns.db.nav.profMinimap == true
    ns.db.nav.profMinimap = (mode == "minimap") or nil
    if N.arrowFrame then N.arrowFrame.stackSig = nil end
    local arrow = (mode == "under" or mode == "beside" or mode == "echo" or mode == "minimap")
    if (ns.db.nav.profArrow == true) ~= arrow then self:SetProfArrow(arrow)
    elseif wasMini ~= (mode == "minimap") then N.Ticked("where your profession steps go") end
end
-- Flow Settings' two profession-arrow ticks and /flow nav profarrow set profArrow alone, and
-- the "On the minimap only" default (profMinimap, set for everyone at 0.35.632) wins over it, so ticking
-- them drew no arrow. They now pick one of the Flow menu's four ways, as its Professions rows do.
-- True when profession steps have an arrow of their own (the faint needle or the small arrow beside).
function N.ProfArrowShown()
    local mode = N.ProfShow()
    return mode == "under" or mode == "beside" or mode == "echo"
end
-- On: the needle under the main arrow, or the small arrow beside it. Off: back to the minimap only
-- (the default); off with no arrow showing leaves the choice as it is.
-- (0.35.975: beside == "echo": the echo of the main arrow, as /flow nav profarrow echo asks.)
function N:SetProfArrowShown(on, beside)
    if not on then
        if N.ProfArrowShown() then self:SetProfShow("minimap") end
    elseif beside == "echo" then
        self:SetProfShow("echo")
    elseif beside then
        self:SetProfShow("beside")
    else
        self:SetProfShow("under")
    end
end

function N:Hide(key)
    if not key then return end
    ns.db.nav.hidden = ns.db.nav.hidden or {}
    ns.db.nav.hidden[key] = true
    N.Ticked("a step you skipped")   -- (26.53.72: a source a frame, as for a tick; gathered whole in the click it was one frame of 118 ms)
end

-- Pure: a step you can't pay for waits, and says what it needs. -> true when it does
function N.HoldForMoney(g, money)
    if not (g.cost and g.cost > money) then return false end
    g.blockedBy = string.format("needs %s (you have %s)", N:Coin(g.cost), N:Coin(money))
    g.blockedShort = "needs " .. N:Coin(g.cost)
    g.blockIcon = "Interface\\MoneyFrame\\UI-GoldIcon"
    g.unpayable = true   -- (0.35.670: N.HoldUnpayable)
    return true
end

-- "It's telling me to go turn in Pigments for Paints, but I don't have any of
-- the Mirkweed Pods" (0.35.387). The quest's one objective was held off the
-- route (a level 26 quest at 22), and a held step isn't on the route, so
-- nothing stood before the hand-in any more: it became step 1. A hand-in
-- whose objective is off the route is off it too, with the reason.
-- Pure: kept, blocked: the steps on and off the route. -> the steps still on
-- (the hand-ins held are added to `blocked`).
function N.HoldTurnIns(kept, blocked)
    local off = {}
    for _, g in ipairs(blocked or {}) do if type(g.key) == "string" then off[g.key] = g end end
    local out = {}
    for _, g in ipairs(kept or {}) do
        local held
        if type(g.key) == "string" and g.key:find(":done$") and not g.finished then
            for _, dep in ipairs(g.deps or {}) do
                if off[dep] then held = off[dep] break end
            end
        end
        if held then
            g.blockedBy = "Its quest isn't finished yet, and what's left is waiting: " .. tostring(held.blockedBy or "a step of it is off your route")
            g.blockedShort = held.blockedShort or "not finished"
            blocked[#blocked + 1] = g
        else
            out[#out + 1] = g
        end
    end
    return out
end

-- (0.35.670) Pure: a quest that can't be finished until you can pay for something holds its other steps too.
-- "Flow is now telling me to go buy 5 more Yeti [writs]": Craftsman's Writ: Tranquil Mechanical Yeti wants the
-- writ in your bags and a Tranquil Mechanical Yeti (about 29.5g, the auction house the only way). With 7.62g
-- the Yeti waited, but "take 1 writ out of your bank" and "buy a writ (1c)" stayed on the route, after you'd
-- sold the writs. Stuck: an objective (quest:i) off the route whose buy step (qbuy:quest:i) waits for money.
function N.HoldUnpayable(kept, blocked)
    local buys, objs = {}, {}
    for _, g in ipairs(blocked or {}) do
        if type(g.key) == "string" then
            local k = g.key:match("^qbuy:(%d+:%d+)$")
            if k and g.unpayable then buys[k] = g end
            local o = g.key:match("^(%d+:%d+)$")
            if o then objs[o] = true end
        end
    end
    local stuck = {}
    for k, g in pairs(buys) do
        if objs[k] then stuck[k:match("^(%d+)")] = g end
    end
    if not next(stuck) then return kept end
    local out = {}
    for _, g in ipairs(kept or {}) do
        local q = type(g.key) == "string" and (g.key:match("^qbuy:(%d+):") or g.key:match("^(%d+):")) or nil
        local w = q and stuck[q]
        if w then
            g.blockedBy = string.format("Its quest can't be finished until you can pay for the rest: %s (%s)",
                tostring(w.text or w.title or w.key), tostring(w.blockedBy or "not yet"))
            g.blockedShort = w.blockedShort or "waits"
            g.blockIcon = w.blockIcon
            blocked[#blocked + 1] = g
        else
            out[#out + 1] = g
        end
    end
    return out
end

-- The player's word for all of this is "skip" (26.53.112); the code and the saved data (nav.hidden) keep "hidden".
-- (0.35.871) "Instead of just hide, hide the step for 30 minutes": a step you can't do yet (a giver who
-- walks a caravan's road and isn't back, a mob that's been killed) comes back by itself.
N.LATER_SECS = 30 * 60
-- (26.51.18) "Just like we have the hide for 30 minutes, we should add the hide for 2 levels": a quest a
-- little above you, or one that's better done stronger, comes back when you've grown into it. Saved as
-- { level = the level it's back at } beside the timed hides (a number: the time it's back) and the plain
-- ones (true), so a hide saved before reads as it did.
N.LATER_LEVELS = 2
-- Pure: is this saved hide one that waits for a level? -> that level, or nil.
function N.HiddenLevel(v)
    return type(v) == "table" and tonumber(v.level) or nil
end
-- Pure: drops the timed hides whose time is up and the level ones whose level you've reached (a plain hide
-- is `true` and stays). level: your level now (nil: level hides stay). -> how many came back.
function N.ExpireHidden(hidden, now, level)
    local n = 0
    for key, v in pairs(type(hidden) == "table" and hidden or {}) do
        local at = N.HiddenLevel(v)
        if (type(v) == "number" and now and v <= now) or (at and level and level >= at) then hidden[key] = nil; n = n + 1 end
    end
    return n
end
-- Pure: the words for a timed or level hide's return, or nil for a plain hide.
function N.HiddenUntilText(v)
    local at = N.HiddenLevel(v)
    if at then return "back at level " .. at end
    if type(v) ~= "number" then return nil end
    return "back at " .. date("%H:%M", v)
end
-- Your level now: the game's, or the level a level-up just said if the game hasn't caught up yet.
function N.LevelNow()
    local lv = tonumber(UnitLevel("player")) or 0
    return math.max(lv, N.levelSeen or 0)
end
function N:HideFor(key, secs)
    if not key then return end
    secs = secs or N.LATER_SECS
    ns.db.nav.hidden = ns.db.nav.hidden or {}
    if ns.db.nav.hidden[key] == true then return end   -- (hidden for good already: that stays)
    local back = time() + secs
    ns.db.nav.hidden[key] = back
    ns:Print(string.format("skipped for %d minutes: it's back on the route at %s (or %s)", math.floor(secs / 60 + 0.5), date("%H:%M", back), N.CLEAR_SKIP))
    C_Timer.After(secs + 1, function() N.planDirty = true; N.RequestCollect("a step skipped for a while is back") end)
    N.Ticked("a step you skipped")
end
-- (26.51.18) Hidden until you're N.LATER_LEVELS levels higher. -> the level it's back at, or nil.
function N:HideLevels(key, levels)
    if not key then return nil end
    levels = levels or N.LATER_LEVELS
    ns.db.nav.hidden = ns.db.nav.hidden or {}
    if ns.db.nav.hidden[key] == true then return nil end   -- (hidden for good already: that stays)
    local at = N.LevelNow() + levels
    ns.db.nav.hidden[key] = { level = at }
    ns:Print(string.format("skipped for %d levels: it's back on the route at level %d (or %s)", levels, at, N.CLEAR_SKIP))
    N.Ticked("a step you skipped")
    return at
end
-- (26.53.112) "Let's change 'hide this step' to skip this step, and can it have the pull out 'Until cleared', 'For 30
-- minutes', 'For 2 levels'." One entry of a step's menu (StepMenu.lua), its three ways beside it (Menu.lua: `entry`). Code
-- that looks for it goes by `skip`, never by its words. Saved as ever: ns.db.nav.hidden.
N.CLEAR_SKIP = "clear the skip in the Flow Router"   -- (what the player is told, wherever a reason names a skipped step)
function N.SkipItem(g)
    local key = g and g.key
    return { section = true, entry = true, skip = true, text = "Skip this step", sub = {
        { text = "Until cleared", tip = "It stays off your route until you clear the skip: click it at the end of the Flow Router's list.",
            func = function() N:Hide(key) end },
        { text = "For 30 minutes", func = function() N:HideFor(key) end },
        { text = "For 2 levels", tip = "It comes back on the route by itself when you reach level " .. (N.LevelNow() + N.LATER_LEVELS) .. ".",
            func = function() N:HideLevels(key) end },
    } }
end
-- Pure but for the clock's words: /flow nav skipped's lines, each step with when it's back ("back at level
-- 37", "back at 21:40"; nothing for one skipped until you clear it).
function N.HiddenLines(goals, hidden)
    local out = {}
    for _, g in ipairs(goals or {}) do
        local until_ = N.HiddenUntilText(hidden and hidden[g.key])
        out[#out + 1] = "  " .. tostring(g.text or g.title or g.key) .. (until_ and (" (" .. until_ .. ")") or "")
    end
    return out
end
-- A level-hide comes back when the level is reached.
ns:On("PLAYER_LEVEL_UP", function(level)
    N.levelSeen = tonumber(level) or N.levelSeen
    local hidden = ns.db and ns.db.nav and ns.db.nav.hidden
    if hidden and N.ExpireHidden(hidden, time(), N.LevelNow()) > 0 then
        N.planDirty = true
        if N.RequestCollect then pcall(N.RequestCollect, "a step skipped for 2 levels is back") end
    end
end)

function N:Unhide(key)
    if ns.db.nav.hidden then ns.db.nav.hidden[key] = nil end
    ns.picks.Unskip(key)
    N.Ticked("a step you brought back")
end

-------------------------------------------------------------------------------
-- What the route is made of: one tick per kind of step (0.35.157), in place
-- of the three routes (Quests only / Optimal / Completionist) and their
-- Professions switch. Each kind is a registration (Goals.lua has Flow's):
--   ns:Register("routeKind", key, { order, label, short, tip, default, custom,
--       match = function(goal, yourLevel) return true or false end })
-- get, set: a kind whose tick is a setting of its own (Hearthstone suggestions, Hearth.lua): get() -> on, set(on);
-- the same on your usual route and a custom one, and wherever else that setting is shown.
-- custom (0.35.377) is what the kind does on a custom route: "lines" for the
-- quest kinds (your picked lines stand in for them), false for a kind that
-- starts unticked there (professions), nothing for one that starts ticked.
-- withDungeon = false (0.35.907): a kind that's an activity of its own, not
-- getting ready for a trip (professions, repeatable hand-ins): it doesn't ride
-- along on a custom route of dungeon runs alone, whatever its tick (Focus.lua).
-- A step takes the first kind that matches it (lowest order first). A step
-- no kind claims is always on the route: a dungeon run you prepared and
-- party steps are there because you asked for them.
-- Your choice: ns.db.nav.kinds[key] (nothing saved: the kind's default).
-------------------------------------------------------------------------------
N.LOW_QUEST_BELOW = 4   -- a quest this many levels under you is "low-level" (grey soon)

local kindList
-- A kind's tip; while Auto leads, what the tick does there (def.autoTip: only where Auto decides part of it itself).
function N.KindTip(def) return ns.focusMode.On() and def.autoTip or def.tip end
function N.Kinds()
    if not kindList then
        kindList = {}
        for key, def in ns:Each("routeKind") do kindList[#kindList + 1] = { key = key, def = def } end
        table.sort(kindList, function(a, b) return (a.def.order or 50) < (b.def.order or 50) end)
    end
    return kindList
end
function N.KindOf(goal, level)
    for _, k in ipairs(N.Kinds()) do
        local ok, yes = pcall(k.def.match, goal, level)
        if ok and yes then return k.key end
    end
end
-- On a custom route the kinds that aren't quests (trainers, errands, the bank,
-- flight paths, crossings, professions) have ticks of their own (Focus.lua,
-- 0.35.377), so leaving it gives you your usual ticks back untouched.
local function customTick(kind)
    local F = ns.focus
    return F and F.KindsOn and F.KindsOn() and not F.Replaces(kind)
end
-- (0.35.807) A group of kinds under one tick: Flight paths, with the ones to learn and the flights on
-- the route under it (FlightStep.lua). "Both can be on ... the parent unticked means nothing about
-- flight paths at all."
--   ns:Register("routeKindGroup", key, { label, short, tip, default })
-- A kind joins one with `group = key` in its routeKind. The group's tick off: none of its kinds are on
-- the route, whatever their own ticks say (kept for when it's ticked again). Ticking a kind of it ticks
-- the group too. Your choice: ns.db.nav.kindGroups[key] (nothing saved: the group's default).
function N:GroupOn(group)
    local saved = ns.db.nav.kindGroups and ns.db.nav.kindGroups[group]
    if saved ~= nil then return saved end
    local def = ns:Get("routeKindGroup", group)
    return not def or def.default ~= false
end
function N:SetGroup(group, on)
    ns.db.nav.kindGroups = ns.db.nav.kindGroups or {}
    ns.db.nav.kindGroups[group] = on and true or false

    N.Ticked()
end
function N:Includes(kind)
    local def = ns:Get("routeKind", kind)
    if def and def.get then return def.get() and true or false end   -- (a kind with a setting of its own, the same on every route)
    if def and def.group and not self:GroupOn(def.group) then return false end
    -- (26.52.3) Professions mode: professions and their training on, quests off, the rest by your usual ticks.
    local mode = ns.profFocus and ns.profFocus.Kind(def)
    if mode ~= nil then return mode end
    if customTick(kind) then return ns.focus.KindOn(kind) end
    return self:YourTick(kind)
end
-- (26.53.70) Your own tick for a kind, whatever professions mode, a route mode or a custom route makes of it meanwhile.
function N:YourTick(kind)
    local saved = ns.db.nav.kinds and ns.db.nav.kinds[kind]
    if saved ~= nil then return saved end
    local def = ns:Get("routeKind", kind)
    return not def or def.default ~= false
end

function N:SetKind(kind, on)

    local def = ns:Get("routeKind", kind)
    if def and def.set then return def.set(on and true or false) end
    if on and def and def.group then
        ns.db.nav.kindGroups = ns.db.nav.kindGroups or {}
        ns.db.nav.kindGroups[def.group] = true
    end
    if customTick(kind) then
        ns.focus.SetKind(kind, on)
        return N.Ticked()
    end
    ns.db.nav.kinds = ns.db.nav.kinds or {}
    ns.db.nav.kinds[kind] = on and true or false
    if kind == "professions" then ns.db.nav.professions = on and true or false end   -- (its older saved name)
    N.Ticked()
end
function N:SetAllKinds(on)

    local custom = ns.focus and ns.focus.KindsOn and ns.focus.KindsOn()
    -- (0.35.812) A group's tick is shared by your usual route and a custom one. Clear all on a custom
    -- route unticked it, and with it flights on your usual route (a self-test did exactly that at every
    -- /reload). On a custom route Select all ticks the groups (as ticking one of their kinds does) and
    -- Clear all leaves them: the custom route's own ticks of their kinds go off instead.
    ns.db.nav.kindGroups = ns.db.nav.kindGroups or {}
    if on or not custom then
        for key in ns:Each("routeKindGroup") do ns.db.nav.kindGroups[key] = on and true or false end
        for _, k in ipairs(N.Kinds()) do if k.def.set then k.def.set(on and true or false) end end   -- (shared the same way)
    end
    if custom then
        -- (Select all / Clear all on a custom route: its own ticks; your lines stay.)
        for _, k in ipairs(N.Kinds()) do
            if not ns.focus.Replaces(k.key) then ns.focus.SetKind(k.key, on) end
        end
        return N.Ticked()
    end
    local kinds = {}
    for _, k in ipairs(N.Kinds()) do kinds[k.key] = on and true or false end
    ns.db.nav.kinds = kinds
    ns.db.nav.professions = on and true or false   -- (its older saved name)
    N.Ticked()
end
-- The steps whose kind is ticked (includes(kind) -> bool); each step is
-- tagged with its kind (goal.routeKind) for the map and menus.
-- picked: { [step key] = true }, the steps your custom route is made of: kept whatever their kind.
function N.FilterKinds(list, includes, level, picked)
    local out = {}
    for _, g in ipairs(list) do
        local kind = N.KindOf(g, level)
        g.routeKind = kind
        if not kind or includes(kind) or (picked and picked[g.key]) then out[#out + 1] = g end
    end
    return out
end
-- "everything", "current quests, new quests", "all but professions", "3 of 6 kinds".
function N.KindsSummary(includes)
    local on, off = {}, {}
    for _, k in ipairs(N.Kinds()) do
        local t = includes(k.key) and on or off
        t[#t + 1] = k.def.short or k.def.label
    end
    if #on == 0 then return "nothing" end
    if #off == 0 then return "everything" end
    if #on <= 2 then return table.concat(on, ", ") end
    if #off <= 2 then return "all but " .. table.concat(off, ", ") end
    return string.format("%d of %d kinds", #on, #on + #off)
end

-- The three older routes, still understood (/flow nav quests|optimal|complete
-- and code that asks which one you're on): told from the ticks.
function N:Mode()
    if self:Includes("lowQuests") then return "complete" end
    for _, k in ipairs(N.Kinds()) do
        if k.key ~= "quests" and k.key ~= "lowQuests" and self:Includes(k.key) then return "optimal" end
    end
    return "quests"
end
-- The ticks an older route stood for: "quests" (your log only), "complete"
-- (everything, low-level quests too), else "optimal" (everything at your
-- level). Professions stay as you had them.
function N.ModeKinds(mode, professions)
    local kinds = {
        quests = true,
        newQuests = mode ~= "quests",
        lowQuests = mode == "complete",
        training = mode ~= "quests",
        professions = mode ~= "quests" and professions ~= false,
        town = mode ~= "quests",
        battlegrounds = mode == "complete",   -- (0.35.357: only "everything" has them)
        crossings = mode ~= "quests",
    }
    -- (Kinds added since: the bank, flight paths. On, except on "quests only".)
    for _, k in ipairs(N.Kinds()) do
        if kinds[k.key] == nil then kinds[k.key] = mode ~= "quests" end
    end
    return kinds
end
function N:SetMode(mode)
    mode = (mode == "quests" or mode == "complete") and mode or "optimal"
    ns.db.nav.kinds = N.ModeKinds(mode, ns.db.nav.professions)
    for _, k in ipairs(N.Kinds()) do if k.def.set then k.def.set(ns.db.nav.kinds[k.key]) end end
    ns.db.nav.mode = mode   -- (its older saved name, kept in step)
    N.Ticked()
end

function N:Goals() return goals end
function N._Goals(list) if list then goals = list end return goals end   -- (tests)

-------------------------------------------------------------------------------
-- The arrow's size (26.53.86): "If we can do that precisely and ensure that it'll fit just above the default
-- text, I think it'll look so clean." Two lines, the arrow and the line under it fit between Flow Top Bar with its
-- strips and the game's red messages (ArrowFit.lua has the sum). One number: the arrow is drawn for a frame of
-- 56, and everything on it (rings, beam, icons, the profession arrows) is that times N.ARROW_K.
-------------------------------------------------------------------------------
N.ARROW_DRAWN, N.ARROW_SIZE = 56, 44
N.ARROW_K = N.ARROW_SIZE / N.ARROW_DRAWN
-- How far each style's arrow reaches above and below its middle, whichever way it points and as it floats, in the
-- units it's drawn in. (Modern: measured on all 128 turns of its picture, and 1.5 of floating.)
N.ARROW_REACH = { modern = { 23.5, 29.5 }, ["3d"] = { 27, 27.5 }, flat = { 29.5, 29.5 } }
N.ARROW_CLEAR = 0.8   -- the least room between it and a line of text
-- Pure: from the arrow's frame to the nearest line above it and below it: past where the arrow reaches. -> above, below
function N.ArrowGaps(style)
    local reach = N.ARROW_REACH[style] or N.ARROW_REACH.modern
    local function gap(r) return math.max(0, math.ceil(r * N.ARROW_K - N.ARROW_SIZE / 2 + N.ARROW_CLEAR)) end
    return gap(reach[1]), gap(reach[2])
end
-- An arrow's scale: k (default 1) of its usual size.
function N.ScaleArrow(a, k) a:SetScale(N.ARROW_K * (k or 1)) end

-------------------------------------------------------------------------------
-- HUD arrow: a chevron drawn from thin lines with a soft glow, a centre
-- spine, and a faint ring of dots with one bright dot in the direction of
-- travel. Lines can point anywhere, so the arrow is redrawn rotated instead
-- of rotating a picture. Same calls as a texture: SetRotation (radians,
-- counter-clockwise), SetVertexColor, Show, Hide.
-------------------------------------------------------------------------------

local CHEVRON = { { 0, 22 }, { -15, -14 }, { 0, -5 }, { 15, -14 } }
local RING_R, RING_DOTS = 27, 16

function N:MakeHudArrow(parent)
    local a = CreateFrame("Frame", nil, parent)
    a:SetSize(64, 64)
    a:SetPoint("CENTER")
    a.glow, a.core = {}, {}
    for i = 1, #CHEVRON do
        a.glow[i] = a:CreateLine(nil, "BACKGROUND")
        a.glow[i]:SetThickness(7)
        a.core[i] = a:CreateLine(nil, "ARTWORK")
        a.core[i]:SetThickness(2.5)
    end
    a.spine = a:CreateLine(nil, "OVERLAY")
    a.spine:SetThickness(1)
    a.ring = {}
    for i = 1, RING_DOTS do
        local d = a:CreateTexture(nil, "BACKGROUND")
        d:SetSize(2, 2)
        d:SetColorTexture(1, 1, 1, 0.22)
        local t = (i - 1) / RING_DOTS * 2 * math.pi
        d:SetPoint("CENTER", a, "CENTER", RING_R * math.sin(t), RING_R * math.cos(t))
        a.ring[i] = d
    end
    a.lead = a:CreateTexture(nil, "OVERLAY")
    a.lead:SetSize(5, 5)
    a.lead:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")

    a.angle, a.r, a.g, a.b = 0, 1, 0.62, 0
    local function draw()
        local c, s = math.cos(a.angle), math.sin(a.angle)
        local pts = {}
        for i, p in ipairs(CHEVRON) do
            pts[i] = { p[1] * c - p[2] * s, p[1] * s + p[2] * c }
        end
        for i = 1, #pts do
            local p1, p2 = pts[i], pts[i % #pts + 1]
            for _, l in ipairs({ a.glow[i], a.core[i] }) do
                l:SetStartPoint("CENTER", a, p1[1], p1[2])
                l:SetEndPoint("CENTER", a, p2[1], p2[2])
            end
            a.glow[i]:SetColorTexture(a.r, a.g, a.b, 0.25)
            a.core[i]:SetColorTexture(a.r, a.g, a.b, 1)
        end
        a.spine:SetStartPoint("CENTER", a, pts[1][1], pts[1][2])
        a.spine:SetEndPoint("CENTER", a, pts[3][1], pts[3][2])
        a.spine:SetColorTexture(1, 1, 1, 0.85)
        -- Bright dot on the ring where the arrow points.
        a.lead:ClearAllPoints()
        a.lead:SetPoint("CENTER", a, "CENTER", -RING_R * s, RING_R * c)
        a.lead:SetVertexColor(a.r, a.g, a.b, 1)
    end
    function a:SetRotation(r) self.angle = r or 0; draw() end
    function a:SetVertexColor(r, g, b) self.r, self.g, self.b = r, g, b; draw() end
    -- The step's own icon in the middle instead of the dot (cooking, a bag...).
    function a:SetCenterIcon(tex)
        if tex == self.iconTex then return end
        self.iconTex = tex
        if tex then
            self.center:SetTexture(tex); self.center:SetTexCoord(0.08, 0.92, 0.08, 0.92); self.center:SetSize(18, 18)
        else
            self.center:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask"); self.center:SetTexCoord(0, 1, 0, 1)
            self.center:SetSize(10, 10)
        end
    end
    -- Arrived: chevron gone, the ring lights up in the route colour and pulses,
    -- with a dot in the middle ("you're here").
    a.center = a:CreateTexture(nil, "OVERLAY")
    a.center:SetSize(10, 10)
    a.center:SetPoint("CENTER")
    a.center:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    a.center:Hide()
    function a:SetArrived(on)
        on = on and true or false
        if self.arrived == on then return end
        self.arrived = on
        for i = 1, #CHEVRON do self.glow[i]:SetShown(not on); self.core[i]:SetShown(not on) end
        self.spine:SetShown(not on); self.lead:SetShown(not on)
        self.center:SetShown(on)
        for _, d in ipairs(self.ring) do d:SetSize(on and 4 or 2, on and 4 or 2) end
        if on then
            ns.perf.SetOnUpdate(self, function(me)
                local pulse = 0.6 + 0.4 * math.sin(GetTime() * 4)
                for _, d in ipairs(me.ring) do d:SetColorTexture(me.r, me.g, me.b, pulse) end
                if me.iconTex then me.center:SetVertexColor(1, 1, 1, 1) else me.center:SetVertexColor(me.r, me.g, me.b, 0.5 + 0.5 * pulse) end
            end)
        else
            ns.perf.SetOnUpdate(self, nil)
            for _, d in ipairs(self.ring) do d:SetColorTexture(1, 1, 1, 0.22) end
        end
    end
    draw()
    return a
end

-------------------------------------------------------------------------------
-- 3D arrow (/flow nav arrow 3d; the modern arrow below is the default).
-- A thick chevron lying on the ground in front of you, seen from above and
-- behind like the game camera: it tilts away towards the horizon, its far
-- end is smaller (perspective), it has a lit top, darker sides and a soft
-- shadow, and it floats with a slight bob. Built from lines only:
--   * the slab is a stack of slices, darker at the bottom (the sides),
--   * each slice is filled with nested outlines,
--   * the top slice is shaded per edge by a fixed light (top-left).
-- Looks only: it turns left and right like the flat arrow. Forever gives no
-- heights, so it can't point up or down.
-------------------------------------------------------------------------------

local TILT = math.rad(52)                    -- how far the ground leans away from you
local COS_T, SIN_T = math.cos(TILT), math.sin(TILT)
local DEPTH = 150                            -- perspective strength (bigger = flatter)
local SLICES, FILL = 5, 7                    -- slab thickness (slices), fill density of the top
local THICK = 1.4                            -- pixels between slices
local LIGHT = { -0.6, 0.8 }                  -- light from the top-left of the screen
local CHEVRON3D = { { 0, 26 }, { -18, -16 }, { 0, -6 }, { 18, -16 } }

-- A ground point (x right, z forward) turned by `angle`, on screen. Pure
-- maths, so it can be tested: returns screen x, y and the perspective scale.
function N.Project3D(x, z, angle)
    local c, s = math.cos(angle), math.sin(angle)
    local gx, gz = x * c - z * s, x * s + z * c
    local k = DEPTH / (DEPTH + gz * SIN_T)
    return gx * k, gz * COS_T * k, k
end

-- Brightness of each slice of the 3D arrow's slab (0 = bottom): the top is
-- the route colour itself (1), the sides below a little darker.
function N.ArrowSliceShade(slice)
    if slice >= SLICES - 1 then return 1 end
    return 0.55 + 0.3 * slice / (SLICES - 1)
end

function N:MakeArrow3D(parent)
    local a = CreateFrame("Frame", nil, parent)
    a:SetSize(64, 64)
    a:SetPoint("CENTER")
    a.lines, a.n = {}, 0
    local function line(layer, thick)
        a.n = a.n + 1
        local l = a.lines[a.n]
        if not l then
            l = a:CreateLine(nil, layer)
            a.lines[a.n] = l
        end
        l:SetThickness(thick)
        l:Show()
        return l
    end
    -- The ring on the ground: a circle of pillars standing on it (short while
    -- pointing the way, tall and glowing when you've arrived). Each pillar is
    -- a stem with a lit cap; the ones at the back sit behind the arrow, the
    -- ones in front of it in front.
    local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    a.ring = {}
    for i = 1, RING_DOTS do
        local p = {}
        p.stem = a:CreateLine(nil, "BACKGROUND")
        p.stem:SetThickness(2)
        p.cap = a:CreateTexture(nil, "BACKGROUND", nil, 1)
        p.cap:SetTexture(CIRCLE)
        p.cap:SetSize(3, 2)
        a.ring[i] = p
    end
    -- Pillar height: small (3.5) while pointing, only a little taller (5)
    -- once you've arrived, with a quick bounce up as the change happens
    -- (POP for half a second).
    a.hStart, a.hFrom = 0, 3.5
    local POP, POP_SECS = 11, 0.5
    function a:PillarHeight()
        local base = self.arrived and 5 or 3.5
        local u = (GetTime() - (self.hStart or 0)) / POP_SECS
        if u >= 1 then return base end
        if self.arrived then return base + POP * math.sin(math.pi * u) * (1 - u) end
        return base + ((self.hFrom or base) - base) * (1 - u)   -- shrink back
    end
    function a:Popping() return GetTime() - (self.hStart or 0) < POP_SECS end
    -- Right on the spot: a sine wave runs round the ring, each pillar rising
    -- and falling a little after the one before it (two crests at a time).
    local WAVE_AMP, WAVE_SPEED, WAVE_CRESTS = 5, 5, 2
    function a:SetWave(on)
        on = (on and self.arrived) and true or false
        if on == (self.wave or false) then return end
        self.wave = on
        self.needDraw = true   -- (draw is defined further down: the frame update redraws)
    end
    function a:Wave(i)
        if not (self.wave and self.arrived) then return 0 end
        local phase = (i - 1) / RING_DOTS * WAVE_CRESTS * 2 * math.pi
        return WAVE_AMP * (0.5 + 0.5 * math.sin(GetTime() * WAVE_SPEED - phase))
    end
    -- The sphere in the middle when you've arrived: a dark base, a lit body
    -- and a white highlight up and to the left (the light), floating above
    -- its own shadow on the ground.
    local function ball(layer, sub, w, h)
        local t = a:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(CIRCLE); t:SetSize(w, h or w); t:Hide()
        return t
    end
    a.ballShadow = ball("BACKGROUND", 2, 13, 4)
    a.ballBase = ball("OVERLAY", 1, 12)
    a.ballBody = ball("OVERLAY", 2, 9)
    a.ballHi = ball("OVERLAY", 3, 3)
    a.center = a.ballBody   -- older name
    function a:PlaceBall(lift)
        self.ballShadow:SetPoint("CENTER", self, "CENTER", 0, -1)
        self.ballBase:SetPoint("CENTER", self, "CENTER", 0, lift)
        self.ballBody:SetPoint("CENTER", self, "CENTER", -0.8, lift + 0.8)
        self.ballHi:SetPoint("CENTER", self, "CENTER", -2.4, lift + 2.6)
    end
    -- The step's own icon in place of the ball (the cooking icon at "Make 4 x
    -- Roasted Boar Meat", a bag for something to use from your bags):
    -- round, on a dark disc, bouncing over its shadow.
    a.icon = a:CreateTexture(nil, "OVERLAY", nil, 4)
    a.icon:SetSize(18, 18)
    a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    a.icon:Hide()
    if a.CreateMaskTexture then
        local okM, mask = pcall(a.CreateMaskTexture, a)
        if okM and mask then
            mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(a.icon)
            pcall(a.icon.AddMaskTexture, a.icon, mask)
        end
    end
    function a:SetCenterIcon(tex)
        if tex == self.iconTex then return end
        self.iconTex = tex
        if tex then self.icon:SetTexture(tex) end
        self:ShowBall(self.arrived)
    end
    function a:ShowBall(on)
        local icon = on and self.iconTex ~= nil
        self.icon:SetShown(icon)
        self.ballShadow:SetShown(on)
        self.ballBase:SetShown(on)                     -- the dark disc (behind the icon too)
        self.ballBody:SetShown(on and not icon); self.ballHi:SetShown(on and not icon)
        self.ballBase:SetSize(icon and 22 or 12, icon and 22 or 12)
    end

    a.angle, a.r, a.g, a.b, a.bob = 0, 1, 0.62, 0, 0
    local function outline(pts, dx, dy, layer, thick, r, g, b, alpha, shade)
        for i = 1, #pts do
            local p1, p2 = pts[i], pts[i % #pts + 1]
            local l = line(layer, thick)
            l:SetStartPoint("CENTER", a, p1[1] + dx, p1[2] + dy)
            l:SetEndPoint("CENTER", a, p2[1] + dx, p2[2] + dy)
            local m = 1
            if shade then
                -- Edge facing the light: brighter; facing away: darker.
                local ex, ey = p2[1] - p1[1], p2[2] - p1[2]
                local len = math.sqrt(ex * ex + ey * ey)
                if len > 0 then m = 0.8 + 0.35 * ((ey * LIGHT[1] - ex * LIGHT[2]) / len) end
            end
            l:SetColorTexture(math.min(1, r * m), math.min(1, g * m), math.min(1, b * m), alpha)
        end
    end
    local function draw()
        a.n = 0
        local pts, cx, cy = {}, 0, 0
        for i, p in ipairs(CHEVRON3D) do
            local x, y = N.Project3D(p[1], p[2], a.angle)
            pts[i] = { x, y }
            cx, cy = cx + x / #CHEVRON3D, cy + y / #CHEVRON3D
        end
        local function shrink(f)
            local out = {}
            for i, p in ipairs(pts) do out[i] = { cx + (p[1] - cx) * f, cy + (p[2] - cy) * f } end
            return out
        end
        if not a.arrived then
            -- Shadow on the ground: soft, offset down and right.
            outline(pts, 3, -5, "BACKGROUND", 7, 0, 0, 0, 0.22)
            outline(shrink(0.5), 3, -5, "BACKGROUND", 7, 0, 0, 0, 0.22)
            -- The slab: slices from the bottom (the sides, a little darker) up.
            -- The top is the route colour exactly, flat, the same purple as
            -- the (o) over the NPC you're heading to (it used to be shaded per
            -- edge and read as a muddier purple).
            local lift = 4 + a.bob
            for sl = 0, SLICES - 1 do
                local top = (sl == SLICES - 1)
                local m = N.ArrowSliceShade(sl)
                local dy = lift + sl * THICK
                for f = 1, (top and FILL or 1) do   -- lower slices: outline only (the sides)
                    local scale = 1 - (f - 1) / FILL
                    outline(scale == 1 and pts or shrink(scale), 0, dy, top and "ARTWORK" or "BORDER",
                        top and 2.6 or 2.5, a.r * m, a.g * m, a.b * m, 1, false)
                end
            end
            -- Ridge along the middle of the top: a faint highlight.
            local ridge = line("OVERLAY", 1.2)
            local dy = lift + (SLICES - 1) * THICK
            ridge:SetStartPoint("CENTER", a, pts[1][1], pts[1][2] + dy)
            ridge:SetEndPoint("CENTER", a, pts[3][1], pts[3][2] + dy)
            ridge:SetColorTexture(1, 1, 1, 0.3)
        end
        for i = a.n + 1, #a.lines do a.lines[i]:Hide() end
        -- The ring lies on the ground (an ellipse); its pillars stand up from it.
        local tall = a.arrived
        local hgt = a:PillarHeight()
        for i, p in ipairs(a.ring) do
            local t = (i - 1) / RING_DOTS * 2 * math.pi
            local x, y, k = N.Project3D(RING_R * math.sin(t), RING_R * math.cos(t), 0)
            local h = (hgt + a:Wave(i)) * k
            local front = math.cos(t) < 0      -- near you: in front of the arrow
            p.stem:SetDrawLayer(front and "ARTWORK" or "BACKGROUND", front and 7 or 0)
            p.cap:SetDrawLayer(front and "ARTWORK" or "BACKGROUND", 7)
            p.stem:SetStartPoint("CENTER", a, x, y)
            p.stem:SetEndPoint("CENTER", a, x, y + h)
            p.cap:ClearAllPoints()
            p.cap:SetPoint("CENTER", a, "CENTER", x, y + h)
            p.cap:SetSize(tall and 4 or 3, tall and 3 or 2)
            p.k = k
        end
        a:Light(a.arrived and a.pulse or 1)
    end
    -- Colours of the pillars: faint white while pointing; in the route colour
    -- (pulsing) when arrived, darker at the back, caps brightest.
    function a:Light(pulse)
        local tall = self.arrived
        pulse = pulse or 1
        for i, p in ipairs(self.ring) do
            if tall then
                local depth = 0.55 + 0.45 * math.min(1, math.max(0, ((p.k or 1) - 0.85) * 3))   -- back: darker
                p.stem:SetColorTexture(self.r * depth, self.g * depth, self.b * depth, 0.55 + 0.4 * pulse)
                p.cap:SetVertexColor(math.min(1, self.r + 0.45), math.min(1, self.g + 0.45), math.min(1, self.b + 0.45), 0.7 + 0.3 * pulse)
            else
                p.stem:SetColorTexture(1, 1, 1, 0.22)
                p.cap:SetVertexColor(1, 1, 1, 0.35)
            end
        end
        local r, g, b = self.r, self.g, self.b
        self.ballBase:SetVertexColor(r * 0.35, g * 0.35, b * 0.35, 1)
        self.ballBody:SetVertexColor(math.min(1, r * 0.9 + 0.1), math.min(1, g * 0.9 + 0.1), math.min(1, b * 0.9 + 0.1), 1)
        self.ballHi:SetVertexColor(1, 1, 1, 0.85)
        self.ballShadow:SetVertexColor(0, 0, 0, 0.45)
    end
    function a:SetRotation(r)
        r = r or 0
        if math.abs(r - self.angle) < 0.003 then return end
        self.angle = r; draw()
    end
    function a:SetVertexColor(r, g, b)
        if self.r == r and self.g == g and self.b == b then return end
        self.r, self.g, self.b = r, g, b; draw()
    end
    -- Gentle floating; once you've arrived the pillars pulse and the sphere floats.
    ns.perf.SetOnUpdate(a, function(me)
        if me.arrived then
            local now = GetTime()
            if me:Popping() or me.wave or me.needDraw then me.needDraw = nil; draw() end   -- pop and wave move every frame
            me.pulse = 0.5 + 0.5 * math.sin(now * 4)
            me:Light(me.pulse)
            if me.iconTex then
                -- The icon bounces (a hop, not a float): "do this here, now".
                local hop = math.abs(math.sin(now * 3.2)) * 5
                me:PlaceBall(9 + hop)
                me.icon:ClearAllPoints(); me.icon:SetPoint("CENTER", me, "CENTER", 0, 9 + hop)
                me.ballShadow:SetSize(15 - hop, math.max(2, 4 - hop * 0.3))
            else
                me:PlaceBall(7 + 1.5 * math.sin(now * 2.4))
                me.ballShadow:SetSize(13, 4)
            end
            return
        end
        local bob = math.floor(1.5 * math.sin(GetTime() * 2.4) * 4 + 0.5) / 4   -- quarter pixels
        if bob ~= me.bob or me:Popping() then me.bob = bob; draw() end
    end)
    function a:SetArrived(on)
        on = on and true or false
        if self.arrived == on then return end
        self.hFrom = self:PillarHeight()   -- pop from where they are now
        self.hStart = GetTime()
        self.arrived = on
        self:ShowBall(on)
        if on then self:PlaceBall(7) end
        draw()
    end
    draw()
    return a
end

-------------------------------------------------------------------------------
-- Modern arrow (the default look): a glossy, bevelled chevron with a dark
-- outline and a soft shadow, drawn from pictures that tools/make-arrow-art.py
-- renders (128 turns, one picture each, in Modules/Nav/Art). Its colour
-- tells you how close you are (N.ArrowColor): grey while the step is in
-- another zone, red far away through yellow to green close by, blue in the
-- step's area. It floats over its shadow and a pool of its own light. When
-- you've arrived it gives way to a glowing ring on the ground with ripples
-- running out of it and a beam of light rising from the middle.
-------------------------------------------------------------------------------

local ART = "Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\"
local TURNS, ART_COLS, ART_ROWS = 128, 16, 8
local COLOR_NEAR, COLOR_FAR = 40, 600   -- yards: fully green inside NEAR, fully red beyond FAR

-- The picture for a turn of `angle` (radians, anticlockwise, 0 = pointing
-- up): its number (0-127) and its texture coordinates left, right, top, bottom.
function N.ArrowCell(angle)
    local two = 2 * math.pi
    local i = math.floor(((angle or 0) % two) / two * TURNS + 0.5) % TURNS
    local col, row = i % ART_COLS, math.floor(i / ART_COLS)
    return i, col / ART_COLS, (col + 1) / ART_COLS, row / ART_ROWS, (row + 1) / ART_ROWS
end

-- How the arrow should be coloured for this step: "here" (you're in its
-- area), "away" (it's in another zone or on another continent) or "zone"
-- (same zone: by distance). p = N:PlayerPos(), pt = the step's point.
function N.ArrowState(p, pt, here)
    if here then return "here" end
    if p and pt then
        if p.cont and pt.cont and p.cont ~= pt.cont then return "away" end
        local mine, theirs = N.ZoneOf(p.map), N.ZoneOf(pt.map)
        if mine and theirs and mine ~= theirs then return "away" end
    end
    return "zone"
end

local function mix(a, b, t)
    return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

-- The arrow's colour (r, g, b) for a state from N.ArrowState and the
-- distance in yards, from the theme (the colour-blind palette has its own).
function N.ArrowColor(state, d)
    local th = ns.theme
    if state == "away" then return th.arrowAway[1], th.arrowAway[2], th.arrowAway[3] end
    if state == "here" then return th.arrowHere[1], th.arrowHere[2], th.arrowHere[3] end
    local near = 1 - math.min(1, math.max(0, ((d or COLOR_FAR) - COLOR_NEAR) / (COLOR_FAR - COLOR_NEAR)))
    if near < 0.5 then return mix(th.arrowFar, th.arrowMid, near * 2) end
    return mix(th.arrowMid, th.arrowNear, near * 2 - 1)
end

-- The ring on the ground when you've arrived: an ellipse as wide as the
-- arrow, flattened by the same camera tilt as the pictures.
local HALO_W, HALO_H, HALO_Y = 58, 42, -4

-- The beam of light through the ring is one picture drawn twice: upright
-- above the ring's middle, mirrored below it. The picture (32 x 128) has a
-- see-through row round its edge, so where the two met there was a thin dark
-- line: "a slight crack between the centre up and down graphic" (0.35.179).
-- Both now stop at the middle of the picture's brightest row (one and a half
-- rows in from its bottom edge): bright meets bright, nothing between.
--   down: the mirrored one. -> left, right, top, bottom
N.BEAM_ROWS, N.BEAM_TRIM = 128, 1.5
function N.BeamCoords(down)
    local edge = 1 - N.BEAM_TRIM / N.BEAM_ROWS
    if down then return 0, 1, edge, 0 end
    return 0, 1, 0, edge
end

function N:MakeArrowModern(parent)
    local a = CreateFrame("Frame", nil, parent)
    a:SetSize(64, 64)
    a:SetPoint("CENTER")
    local function tex(file, layer, sub, blend)
        local t = a:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(ART .. file)
        if blend then t:SetBlendMode(blend) end
        return t
    end
    -- Pointing the way: shadow and light pool stay on the ground, the
    -- arrow (body + its highlights) floats above them.
    a.shadow = tex("ArrowShadow", "BACKGROUND", 1)
    a.shadow:SetAllPoints()
    a.pool = tex("ArrowGlow", "BACKGROUND", 2, "ADD")
    a.pool:SetSize(60, 36)
    a.pool:SetPoint("CENTER", a, "CENTER", 0, -3)
    a.body = tex("ArrowBody", "ARTWORK", 1)
    a.body:SetSize(64, 64)
    a.body:SetPoint("CENTER")
    a.shine = tex("ArrowShine", "ARTWORK", 2, "ADD")
    a.shine:SetAllPoints(a.body)
    -- Arrived: the ring, a ripple running out of it and the beam.
    a.halo = tex("ArrowRing", "BACKGROUND", 3, "ADD")
    a.halo:SetSize(HALO_W, HALO_H)
    a.halo:SetPoint("CENTER", a, "CENTER", 0, HALO_Y)
    a.ripple = tex("ArrowRing", "BACKGROUND", 4, "ADD")
    a.ripple:SetPoint("CENTER", a, "CENTER", 0, HALO_Y)
    a.beam = tex("ArrowBeam", "ARTWORK", 3, "ADD")
    a.beam:SetTexCoord(N.BeamCoords(false))
    a.beam:SetPoint("BOTTOM", a, "CENTER", 0, HALO_Y)
    -- The same beam mirrored below the ring: it fades downward just as it
    -- fades upward, so the light runs through the ring both ways.
    a.beamDown = tex("ArrowBeam", "ARTWORK", 3, "ADD")
    a.beamDown:SetTexCoord(N.BeamCoords(true))
    a.beamDown:SetPoint("TOP", a, "CENTER", 0, HALO_Y)
    -- The step's own icon (craft here, use from your bags) bouncing in the
    -- ring: round, on a dark disc.
    local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    a.disc = a:CreateTexture(nil, "OVERLAY", nil, 1)
    a.disc:SetTexture(CIRCLE)
    a.disc:SetSize(24, 24)
    a.icon = a:CreateTexture(nil, "OVERLAY", nil, 2)
    a.icon:SetSize(18, 18)
    a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if a.CreateMaskTexture then
        local okM, mask = pcall(a.CreateMaskTexture, a)
        if okM and mask then
            mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(a.icon)
            pcall(a.icon.AddMaskTexture, a.icon, mask)
        end
    end
    for _, t in ipairs({ a.halo, a.ripple, a.beam, a.beamDown, a.disc, a.icon }) do t:Hide() end

    -- a.r/g/b and a.angle are where the arrow is heading; a.cr/cg/cb and
    -- a.at are what's on screen, easing towards them. a.atOnce: there at once, until its next
    -- frame (shown for the first time: it mustn't swing round from straight up).
    a.angle, a.at, a.cell = 0, 0, -1
    a.r, a.g, a.b = 1, 0.62, 0
    a.cr, a.cg, a.cb = a.r, a.g, a.b
    a.fade = 0   -- 0 = pointing, 1 = arrived (the arrow faded out, the ring in)

    local function paintCell()
        local i, l, r, t, b = N.ArrowCell(a.at)
        if i == a.cell then return end
        a.cell = i
        a.body:SetTexCoord(l, r, t, b)
        a.shine:SetTexCoord(l, r, t, b)
        a.shadow:SetTexCoord(l, r, t, b)
    end
    local function paintColor()
        local r, g, b = a.cr, a.cg, a.cb
        a.body:SetVertexColor(r, g, b)
        a.pool:SetVertexColor(r, g, b)
        a.halo:SetVertexColor(r, g, b)
        a.ripple:SetVertexColor(r, g, b)
        a.beam:SetVertexColor(r, g, b)
        a.beamDown:SetVertexColor(r, g, b)
        a.disc:SetVertexColor(r * 0.3, g * 0.3, b * 0.3, 1)
    end
    local function paintFade()
        local on = 1 - a.fade
        a.body:SetAlpha(on); a.shine:SetAlpha(on * 0.9)
        a.shadow:SetAlpha(on * 0.75); a.pool:SetAlpha(0.35 * on)
        local arrived = a.fade > 0.01
        a.halo:SetShown(arrived); a.ripple:SetShown(arrived); a.beam:SetShown(arrived); a.beamDown:SetShown(arrived)
        local icon = a.arrived and a.iconTex ~= nil
        a.icon:SetShown(icon); a.disc:SetShown(icon)
    end

    function a:SetRotation(r)
        self.angle = r or 0
        if self.atOnce then self.at = self.angle; paintCell() end
    end
    function a:SetVertexColor(r, g, b)
        self.r, self.g, self.b = r, g, b
        if self.atOnce then self.cr, self.cg, self.cb = r, g, b; paintColor() end
    end
    function a:SetArrived(on)
        on = on and true or false
        if self.arrived == on then return end
        self.arrived = on
        self.arrivedAt = GetTime()
        paintFade()
    end
    function a:SetCenterIcon(tex)
        if tex == self.iconTex then return end
        self.iconTex = tex
        if tex then self.icon:SetTexture(tex) end
        paintFade()
    end
    -- Right on the spot: the ripples run faster and brighter.
    function a:SetWave(on) self.wave = (on and self.arrived) and true or false end

    ns.perf.SetOnUpdate(a, function(me, elapsed)
        local dt = math.min(elapsed or 0, 0.1)
        local now = GetTime()
        me.atOnce = nil
        -- Turn the shortest way round, quickly but without snapping.
        local diff = (me.angle - me.at + math.pi) % (2 * math.pi) - math.pi
        if math.abs(diff) > 0.001 then
            me.at = me.at + diff * (1 - math.exp(-dt * 14))
            paintCell()
        end
        -- Colour changes blend over about a second.
        local k = 1 - math.exp(-dt * 3)
        if math.abs(me.r - me.cr) + math.abs(me.g - me.cg) + math.abs(me.b - me.cb) > 0.004 then
            me.cr = me.cr + (me.r - me.cr) * k
            me.cg = me.cg + (me.g - me.cg) * k
            me.cb = me.cb + (me.b - me.cb) * k
            paintColor()
        end
        -- Fade between pointing and arrived (a quarter second).
        local want = me.arrived and 1 or 0
        if me.fade ~= want then
            local step = dt * 4
            me.fade = (want > me.fade) and math.min(want, me.fade + step) or math.max(want, me.fade - step)
            paintFade()
        end
        if me.fade < 1 then
            -- Float: the arrow bobs, its shadow stays on the ground.
            me.body:SetPoint("CENTER", me, "CENTER", 0, 1.5 * math.sin(now * 2.4))
        end
        if me.fade > 0 then
            local f = me.fade
            local pulse = 0.5 + 0.5 * math.sin(now * 4)
            me.halo:SetAlpha(f * (0.6 + 0.4 * pulse))
            local u = (now * (me.wave and 1.4 or 0.7)) % 1
            me.ripple:SetSize(HALO_W * (0.55 + 0.75 * u), HALO_H * (0.55 + 0.75 * u))
            me.ripple:SetAlpha(f * (1 - u) * (me.wave and 0.9 or 0.6))
            me.beam:SetSize(18 + 4 * pulse, 50 + 8 * pulse)
            me.beam:SetAlpha(f * (0.45 + 0.25 * pulse))
            me.beamDown:SetSize(18 + 4 * pulse, 50 + 8 * pulse)
            me.beamDown:SetAlpha(f * (0.45 + 0.25 * pulse))
            if me.icon:IsShown() then
                local hop = math.abs(math.sin(now * 3.2)) * 5   -- a hop: "do this here, now"
                me.icon:SetPoint("CENTER", me, "CENTER", 0, 8 + hop)
                me.disc:SetPoint("CENTER", me, "CENTER", 0, 8 + hop)
            end
        end
    end)
    paintCell(); paintColor(); paintFade()
    return a
end

-- The arrow styles, in the order the menus list them.
N.ARROW_STYLES = {
    { "modern", "Modern" },
    { "3d", "3D (pillars)" },
    { "flat", "Flat lines" },
}

-- The style in use: "modern" (default), "3d" or "flat".
function N:ArrowStyle()
    local s = ns.db.nav.arrowStyle
    return (s == "3d" or s == "flat") and s or "modern"
end

-- The arrow in the style you chose.
function N:MakeArrow(parent)
    local style = self:ArrowStyle()
    local make = style == "flat" and self.MakeHudArrow or style == "3d" and self.MakeArrow3D or self.MakeArrowModern
    local a = make(self, parent)
    N.ScaleArrow(a)
    return a
end

-- Arrow colour: "distance" (default: grey in another zone, orange to green as
-- you close in, blue in the area) or "route" (the route's own colour, your
-- waypoint green).
function N:ArrowColorMode()
    return ns.db.nav.arrowColor == "route" and "route" or "distance"
end
function N:SetArrowColorMode(mode)
    ns.db.nav.arrowColor = (mode == "route") and "route" or nil
end

-- Switch styles on the fly (arrow menu, settings, /flow nav arrow).
function N:SetArrowStyle(style)
    ns.db.nav.arrowStyle = (style == "3d" or style == "flat") and style or "modern"
    local frame = N.arrowFrame
    if frame and frame.arrow then
        local old = frame.arrow
        old:Hide(); ns.perf.SetOnUpdate(old, nil)
        frame.arrow = self:MakeArrow(frame)
        frame.arrow:SetVertexColor(old.r or 1, old.g or 0.62, old.b or 0)
        frame.arrow:SetRotation(old.angle or 0)
        if old.arrived then frame.arrow:SetArrived(true) end
    end
    if frame and frame.prof and (frame.prof.needle or frame.prof.arrow) then
        local h = frame.prof
        local old = h.needle or h.arrow
        old:Hide(); ns.perf.SetOnUpdate(old, nil)
        h.needle = self:MakeProfArrow(h)
        h.needle:SetRotation(old.angle or 0)
        h.needle.at = old.at or old.angle or 0
        h.needle:Paint()
        h.arrow = h.needle
        -- (0.35.599) The small one beside it is the main arrow in the new style too.
        if h.mini then h.mini:Hide(); ns.perf.SetOnUpdate(h.mini, nil); h.mini = nil end
        h.needle:Hide()
        h.side = nil   -- (placed again, with the right one, at the next update)
    end
end

-- The faint profession arrow: the main arrow's own art, stretched narrow and
-- long (66% of its width, 133% of its length), in dark smoked glass under
-- the main arrow. It turns as one piece and eases round like the main arrow.
-- Same turning: 0 = straight up, counter-clockwise.
-- Measured on the art you see, not its 64 px picture cell: the main arrow's
-- drawn arrow is MAIN_WID across and MAIN_LEN long (its side-on length; the
-- pointing-up picture is tilted away, so it looks shorter), shown at
-- ON_NEEDLE_SCALE while this arrow is out. The pointing-up cell this one is
-- cut from holds an arrow ART0_W x ART0_H inside its 64 px.
N.MAIN_WID, N.MAIN_LEN = 40 * N.ARROW_K, 54 * N.ARROW_K
N.ART0_W, N.ART0_H = 40, 38
N.ON_NEEDLE_SCALE, N.ON_NEEDLE_ALPHA = 0.8, 0.7
N.PROF_WID_K, N.PROF_LEN_K = 0.5, 1.5   -- vs the main arrow you see: thinner, longer
N.PROF_WID = N.MAIN_WID * N.ON_NEEDLE_SCALE * N.PROF_WID_K
N.PROF_LEN = N.MAIN_LEN * N.ON_NEEDLE_SCALE * N.PROF_LEN_K
N.PROF_ARROW_W = 64 * N.PROF_WID / N.ART0_W
N.PROF_ARROW_H = 64 * N.PROF_LEN / N.ART0_H
N.PROF_RING_ALPHA = 0.35   -- the faint ring at the profession step
function N:MakeProfArrow(holder)
    local a = CreateFrame("Frame", nil, holder)
    a:SetAllPoints(holder)
    local W, H = N.PROF_ARROW_W, N.PROF_ARROW_H
    local function tex(file, layer, sub, blend, alpha)
        local t = a:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(ART .. file)
        if blend then t:SetBlendMode(blend) end
        t:SetAlpha(alpha)
        t:SetPoint("CENTER")
        return t
    end
    -- Dark body, a soft shadow under it and the main arrow's highlights on
    -- top: dark glass, not a flat grey cut-out.
    a.shadow = tex("ArrowShadow", "BACKGROUND", 1, nil, 0.45)
    a.body = tex("ArrowBody", "ARTWORK", 1, nil, 0.9)
    a.shine = tex("ArrowShine", "ARTWORK", 2, "ADD", 0.55)
    a.parts = { a.shadow, a.body, a.shine }
    -- Turning the picture itself keeps it narrow at every angle. A client
    -- that can't turn pictures gets the main arrow's pre-turned frames at
    -- full size instead.
    a.turns = a.body.SetRotation ~= nil
    local _, l, r, t, b = N.ArrowCell(0)
    for _, part in ipairs(a.parts) do
        if a.turns then part:SetSize(W, H); part:SetTexCoord(l, r, t, b) else part:SetSize(H, H) end
    end
    -- a.angle is where it's heading, a.at what's on screen.
    a.angle, a.at, a.cell = 0, 0, -1
    function a:Paint()
        if self.turns then
            for _, part in ipairs(self.parts) do part:SetRotation(self.at) end
            return
        end
        local i, l2, r2, t2, b2 = N.ArrowCell(self.at)
        if i == self.cell then return end
        self.cell = i
        for _, part in ipairs(self.parts) do part:SetTexCoord(l2, r2, t2, b2) end
    end
    function a:SetRotation(rad) self.angle = rad or 0 end
    function a:SetVertexColor(r2, g2, b2) self.body:SetVertexColor(r2, g2, b2) end
    local c = ns.theme.profPointer
    a:SetVertexColor(c[1], c[2], c[3])
    ns.perf.SetOnUpdate(a, function(me, elapsed)
        local dt = math.min(elapsed or 0, 0.1)
        -- Turn the shortest way round, quickly but without snapping.
        local diff = (me.angle - me.at + math.pi) % (2 * math.pi) - math.pi
        if math.abs(diff) > 0.001 then
            me.at = me.at + diff * (1 - math.exp(-dt * 14))
            me:Paint()
        end
    end)
    a:Paint()
    return a
end

-- How far the profession arrow reaches past the arrow frame's edge (it is
-- longer than the frame), plus a little air: the texts above and below move
-- out by this much so the arrow never runs over or under them.
-- (0.35.597) Pure: a saved arrow place kept as a distance from the bottom-left corner (the game's
-- own way after a plain drag), not from the nearest edge. q: { point, relativePoint, x, y }.
function N.CornerKept(q)
    return type(q) == "table" and q[1] == "BOTTOMLEFT" and q[2] == "BOTTOMLEFT"
end
-- Is the frame mostly on the screen now?
function N.OnScreen(f)
    local SC = ns.screenChange
    if not (f and SC and SC.OffScreen) then return false end
    local l, b, w, h = f:GetRect()
    if not l then return false end
    local s, k = f:GetEffectiveScale() or 1, UIParent:GetEffectiveScale() or 1
    return not SC.OffScreen(l * s, b * s, w * s, h * s, (UIParent:GetWidth() or 0) * k, (UIParent:GetHeight() or 0) * k)
end
function N.NeedleClearance(f)
    local h = (f and f.GetHeight and f:GetHeight()) or N.ARROW_SIZE
    return math.max(0, math.ceil(N.PROF_LEN / 2 - h / 2)) + 2
end

-- While the needle shows, the main arrow sits on top of it smaller and
-- see-through (the short hand), so the needle shows through and past it
-- (ON_NEEDLE_SCALE / ALPHA, set with the profession arrow's size above).
function N.SetOverNeedle(f, on)
    local a = f and f.arrow
    on = on and true or false
    if not a or a.overNeedle == on then return end
    a.overNeedle = on
    N.ScaleArrow(a, on and N.ON_NEEDLE_SCALE or 1)
    a:SetAlpha(on and N.ON_NEEDLE_ALPHA or 1)
    -- (The arrow's lines move clear of the long profession arrow: N.LayoutLines.)
    f.stackSig = nil
end

-- The arrow's lines of text (0.35.323). "I'd like to see the text at the top
-- of the arrow with the largest at the very top, then the medium, then the
-- shortest under that, and then the arrow. If it's on the bottom half of the
-- screen it could flip, so the largest text is at the very bottom and it
-- works up almost like a triangle to the arrow on top."
--
-- Every line that goes with the arrow (the step's name, how far, the
-- profession arrow's line, the party and dungeon lines) is stacked on one
-- side of it, the shortest next to the arrow and the longest furthest away:
--   * arrow in the top half of the screen: the lines above it;
--   * arrow in the bottom half: the lines below it;
--   * no room above (the arrow sits right at the top edge): below, so
--     nothing runs off the screen. Drag the arrow down a little for "above".
-- A long second line ("2166 yd (to the flight master: fly ...). Hearthstone
-- is about 3 min quicker") is wrapped to N.SUB_WIDTH (0.35.302).
N.SUB_LONG, N.SUB_WIDTH = 60, 340
N.LINE_GAP = 2
-- Pure: is this a long line (to wrap)? Colour codes don't count.
function N.LongLine(text)
    if type(text) ~= "string" then return false end
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    plain = plain:gsub("|r", "")
    return #plain > N.SUB_LONG
end
-- Pure: the lines in the order they leave the arrow: shortest first.
--   lines: { { key, w, h } } -> a new list
function N.StackOrder(lines)
    local out = {}
    for i, l in ipairs(lines or {}) do out[i] = l end
    table.sort(out, function(a, b)
        if a.w ~= b.w then return a.w < b.w end
        return tostring(a.key) < tostring(b.key)
    end)
    return out
end
-- Pure: which side of the arrow? centerY, top: the arrow's middle and top
-- edge, from the bottom of the screen; need: the stack's height.
-- (0.35.626) bottom, needBelow: the arrow's bottom edge and the height of the text below it: in the
-- bottom half, text that would run off the bottom goes above (when it fits there): "unless it hits the
-- edge, then it'll go the other way".
function N.StackSide(centerY, screenH, top, need, lock, bottom, needBelow)
    -- (0.35.459: "a toggle somewhere in the settings to lock it up or lock it down".)
    -- (0.35.477: and why, for the lines' order and the log: "locked", "bottom
    -- half", "no room above", "top half".)
    if lock == "above" or lock == "below" then return lock, "locked" end
    if centerY < screenH / 2 then
        if bottom and needBelow and bottom - needBelow < 0 and top + need <= screenH then return "above", "no room below" end
        return "below", "bottom half"
    end
    if top + need > screenH then return "below", "no room above" end
    return "above", "top half"
end
-- Pure: is the arrow in the top half of the screen (or its text locked above)?
-- There the step's name and the distance are one line each (N.ONE_LINE wide
-- at most, cut short with "..."): "those top two should probably be only one
-- line at most."
N.ONE_LINE = 460
function N.TopHalf(centerY, screenH, lock)
    if lock == "above" then return true end
    if lock == "below" then return false end
    return (centerY or 0) >= (screenH or 0) / 2
end
-- Your choice of side: "above" | "below" | nil (by where the arrow is).
function N.TextSide()
    local v = ns.db and ns.db.nav and ns.db.nav.textSide
    return (v == "above" or v == "below") and v or nil
end
function N.SetTextSide(v)
    if not (ns.db and ns.db.nav) then return end
    ns.db.nav.textSide = (v == "above" or v == "below") and v or nil
    if N.arrowFrame then N.arrowFrame.stackSig = nil; pcall(N.LayoutLines, N.arrowFrame) end
end
-- Pure: which lines go on the arrow's text side, in the order they leave it,
-- and which on the other side (0.35.459).
--   below: all of them, the shortest next to the arrow, as it always was.
--   above: "Biggest at the top, then the smallest. So the yellow at the very
--   top, then that white under that. And then there's an extra line of text:
--   that's okay to appear below the arrow." The distance line sits next to
--   the arrow, the step's name over it; any other line goes below the arrow.
-- -> main, other
--   below, because there's no room above (0.35.477: the arrow sits at the top
--   edge of the screen, as in "I'm just confused on why we didn't put the
--   yellow text at the very top, and then the white text underneath it"): the
--   same reading order as far as it can be kept: the name right under the
--   arrow, the distance under that, then the rest.
function N.StackSplit(lines, side, why)
    if side == "below" and why == "no room above" then
        local main, rest, sub = {}, {}, nil
        for _, l in ipairs(lines or {}) do
            if l.key == "title" then main[#main + 1] = l
            elseif l.key == "sub" then sub = l
            else rest[#rest + 1] = l end
        end
        if sub then main[#main + 1] = sub end
        for _, l in ipairs(N.StackOrder(rest)) do main[#main + 1] = l end
        return main, {}
    end
    if side ~= "above" then return N.StackOrder(lines), {} end
    local main, rest, title = {}, {}, nil
    for _, l in ipairs(lines or {}) do
        if l.key == "sub" then main[#main + 1] = l
        elseif l.key == "title" then title = l
        else rest[#rest + 1] = l end
    end
    if title then main[#main + 1] = title end
    return main, N.StackOrder(rest)
end
-- Pure: how far from the arrow's edge each line starts. -> { [key] = offset }, total
function N.StackOffsets(ordered, first, gap)
    local out, at = {}, first or 0
    for _, l in ipairs(ordered) do
        out[l.key] = at
        at = at + (l.h or 0) + (gap or 0)
    end
    return out, at
end

local function arrowLines(f, oneLine)
    local out = {}
    local function add(key, region, fs, cap)
        fs = fs or region
        local text = fs:GetText()
        if not (region:IsShown() and text and text ~= "") then return end
        local w = fs:GetStringWidth() or 0
        if cap then w = math.min(w, cap) end
        out[#out + 1] = { key = key, region = region, fs = fs, w = w, h = math.max(fs:GetStringHeight() or 0, 10) }
    end
    add("title", f.text)
    local long = N.LongLine(f.sub:GetText())
    -- (Top half: one line, cut short. Bottom half: a long line is wrapped, as before.)
    local shape = (long and "long" or "short") .. (oneLine and ":1" or ":w")
    local cap = long and (oneLine and N.ONE_LINE or N.SUB_WIDTH) or nil
    if shape ~= f.subShape then
        f.subShape, f.subLong = shape, long
        f.sub:SetWordWrap(not oneLine)
        f.sub:SetWidth(cap or 0)
    end
    add("sub", f.sub, nil, cap)
    if f.prof and f.prof:IsShown() and not f.prof.side then add("prof", f.prof.text, nil, 260) end   -- (0.35.586: beside it: its words go with it)
    -- The lines other parts of Flow hang on the arrow: buttons with a .text.
    for _, pair in ipairs({ { "party", ns.party }, { "partyHelp", ns.partyHelp }, { "dungeon", ns.dungeons }, { "custom", ns.focus }, { "profMode", ns.profFocus }, { "routeMode", ns.routeMode } }) do
        local t = pair[2] and pair[2].toggle
        if t and t.text and t ~= ns.routeMode.Peeking() then add(pair[1], t, t.text) end
    end
    return out
end

-- Pure: why the arrow's text is on the side it's on, in words.
function N.StackWhyText(side, why, top, screenH, need)
    if why == "locked" then return "the arrow's text is " .. side .. " it: you locked it there (right-click the arrow: Arrow, Its text)" end
    if why == "bottom half" then return "the arrow's text is below it: the arrow is in the bottom half of your screen" end
    if why == "no room below" then return "the arrow's text is above it: the arrow is in the bottom half, but its text would run off the bottom of the screen. Drag the arrow up a little and the text goes below it" end
    if why == "no room above" then
        return string.format("the arrow's text is below it: the arrow is in the top half, but its top edge is %d from the top of the screen and the text needs %d. Drag the arrow down a little and the text goes above it",
            math.max(0, math.floor((screenH or 0) - (top or 0) + 0.5)), math.floor((need or 0) + 0.5))
    end
    return "the arrow's text is above it: the arrow is in the top half of your screen"
end

-- (0.35.626) "If you got really close to that edge, if it snapped to it, just like it snaps to center ...
-- But if you push it just a little bit past, then the text rotates, and then the arrow will snap to."
-- Pure: where the arrow's middle stops near the screen's top and bottom edges while you drag it (the
-- alignment lines' magnet, MoveGuides.lua), in the screen's units:
--   * its text on the top edge (the text above it), and, a little further up (the text below by then),
--     the arrow itself on the edge; the same at the bottom;
--   * locked above: no stop with the text below it at the top (it isn't), and none for the arrow on
--     the top edge (its text would be off the screen); locked below the other way round.
--   screenH: the screen's height; topOff, botOff: from the arrow's middle to its top and bottom edge;
--   needAbove, needBelow: the text's height on each side; lock: N.TextSide().
-- -> { { v = the middle's height, label, draw = where the line shows } }
function N.EdgeSnapYs(screenH, topOff, botOff, needAbove, needBelow, lock)
    local out = {}
    -- (A pixel inside: exactly on the edge, rounding could flip the text the other way.)
    local top, bottom = screenH - 1, 1
    if lock ~= "below" and needAbove then out[#out + 1] = { v = screenH - topOff - needAbove - 1, label = "top edge (the text on it)", draw = top } end
    if lock ~= "above" then out[#out + 1] = { v = screenH - topOff, label = "top edge", draw = top } end
    if lock ~= "above" and needBelow then out[#out + 1] = { v = botOff + needBelow + 1, label = "bottom edge (the text on it)", draw = bottom } end
    if lock ~= "below" then out[#out + 1] = { v = botOff, label = "bottom edge", draw = bottom } end
    return out
end
-- The arrow's, for the magnet: from where its lines were last laid out.
function N.ArrowEdgeYs(f)
    local need = f and f.stackNeed
    local _, cy = f:GetCenter()
    local top, bottom = f:GetTop(), f:GetBottom()
    if not (need and cy and top and bottom) then return nil end
    local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)   -- (its units to the screen's)
    return N.EdgeSnapYs(UIParent:GetHeight() or 768, (top - cy) * k, (cy - bottom) * k, need.above * k, need.below * k, N.TextSide())
end

-- Pure: the side the line that comes up for the mouse goes to: under the arrow and what hangs there, unless the screen ends first.
-- bottom: the arrow's lower edge; below: how far what hangs there reaches; h: the line's height
function N.PeekSide(bottom, below, h) return bottom - below - h >= 0 and "below" or "above" end
-- The arrow's tooltip, off the line under it (26.53.297): under that line, or beside the arrow when the screen ends there. Only where
-- Flow's tooltips open by the mouse: at WoW's own spot it's in nobody's way.
function N.ClearOfLine(tt, f)
    local line = ns.routeMode.toggle
    if ns.TipsAtGameSpot() or not (line and line:IsShown() and line:GetBottom()) then return false end
    local k = (line:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    tt:ClearAllPoints()
    if (line:GetBottom() or 0) * k - 4 >= (tt:GetHeight() or 0) then tt:SetPoint("TOP", line, "BOTTOM", 0, -4)
    elseif ns.TipBeside(f, "ANCHOR_RIGHT", (tt:GetWidth() or 0) + 130) == "ANCHOR_LEFT" then tt:SetPoint("RIGHT", f, "LEFT", -130, 0)
    else tt:SetPoint("LEFT", f, "RIGHT", 130, 0) end
    return true
end

-- Places the arrow's lines. Cheap when nothing changed (called a few times a second).
function N.LayoutLines(f)
    if not (f and f.text and f.sub and f:IsVisible()) then return false end
    local _, cy0 = f:GetCenter()
    local scale0 = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local all = arrowLines(f, N.TopHalf(cy0 or 0, (UIParent:GetHeight() or 768) / scale0, N.TextSide()))
    local h = f:GetHeight() or N.ARROW_SIZE
    local gapAbove, gapBelow = N.ArrowGaps(N:ArrowStyle())
    local clear = ((f.arrow and f.arrow.overNeedle) or (f.prof and f.prof:IsShown() and not f.prof.side)) and N.NeedleClearance(f) or nil   -- (0.35.586: not for the side arrow)
    local travel = (f.travel and f.travel:IsShown()) and (((N.TRAVEL_ICON or 0) - h) / 2 + 4) or 0
    -- (0.35.975) The docked echo and its name sit under the arrow: the lines below start past them.
    -- 0 without the echo, and nothing here changes.
    local echo = N.EchoRoomOf and N.EchoRoomOf(f) or 0
    -- (Room is asked for the lines that would go above: the name and the distance.)
    local _, need = N.StackOffsets((N.StackSplit(all, "above")), 0, N.LINE_GAP)
    local _, cy = f:GetCenter()
    local scale = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local screenH = (UIParent:GetHeight() or 768) / scale
    -- (0.35.626) And for the lines below it, all of them: the bottom edge flips them too, and the edge
    -- snap (N.EdgeSnapYs) stops the arrow with them on either edge.
    local _, needBelow = N.StackOffsets((N.StackSplit(all, "below")), 0, N.LINE_GAP)
    needBelow = needBelow + math.max(clear or gapBelow, travel, echo)
    f.stackNeed = { above = need + (clear or gapAbove), below = needBelow }
    local side, why = N.StackSide(cy or 0, screenH, f:GetTop() or 0, need + (clear or gapAbove), N.TextSide(), f:GetBottom() or 0, needBelow)
    local lines, other = N.StackSplit(all, side, why)
    -- (Why the text is where it is, in the log when it changes: "is there a
    -- setting somewhere that I have enabled that is forcing it to the bottom?")
    if why ~= f.stackWhy then
        f.stackWhy = why
        ns:Log("arrow", N.StackWhyText(side, why, f:GetTop() or 0, screenH, need + (clear or gapAbove)))
    end
    local first = math.max(clear or (side == "above" and gapAbove or gapBelow), travel, side == "below" and echo or 0)
    local otherFirst = math.max(clear or gapBelow, travel, side == "above" and echo or 0)
    local parts = { side, tostring(math.floor(first + 0.5)) }
    if echo > 0 then parts[#parts + 1] = "echo:" .. math.floor(echo + 0.5) end   -- (the lines on the other side move with it too)
    for _, l in ipairs(lines) do parts[#parts + 1] = string.format("%s:%d:%d", l.key, math.floor(l.w + 0.5), math.floor(l.h + 0.5)) end
    for _, l in ipairs(other) do parts[#parts + 1] = string.format("o:%s:%d:%d", l.key, math.floor(l.w + 0.5), math.floor(l.h + 0.5)) end
    -- (26.53.297) The line that's up only while the mouse is here: after the others, so none of them moves for it.
    local peek = ns.routeMode.Peeking()
    if peek then parts[#parts + 1] = "peek:" .. math.floor((peek.text:GetStringWidth() or 0) + 0.5) end
    local sig = table.concat(parts, "|")
    f.stackSide, f.stackFirst, f.stackOrder, f.stackOther, f.stackOtherFirst = side, first, lines, other, otherFirst
    if sig == f.stackSig then return false end
    f.stackSig = sig
    local function place(list, where, from)
        local offsets, total = N.StackOffsets(list, from, N.LINE_GAP)
        for _, l in ipairs(list) do
            local r, at = l.region, offsets[l.key]
            if r ~= l.fs then
                -- (A button: as wide as its words, a little taller. 26.53.86: its words stand at their place in the
                -- stack, not the button's edge, which had put them 3 further from the arrow.)
                local tall = math.max(16, l.h)
                r:SetSize(math.max(60, l.w), tall)
                at = at - (tall - l.h) / 2
            end
            r:ClearAllPoints()
            if where == "above" then r:SetPoint("BOTTOM", f, "TOP", 0, at)
            else r:SetPoint("TOP", f, "BOTTOM", 0, -at) end
        end
        return total
    end
    local total = place(lines, side, first)
    local otherTotal = place(other, side == "above" and "below" or "above", otherFirst)
    if peek then
        local below, above = side == "below" and total or otherTotal, side == "above" and total or otherTotal
        local where = N.PeekSide(f:GetBottom() or 0, below, 16)
        peek:SetSize(math.max(60, peek.text:GetStringWidth() or 0), 16)
        peek:ClearAllPoints()
        if where == "below" then peek:SetPoint("TOP", f, "BOTTOM", 0, -below) else peek:SetPoint("BOTTOM", f, "TOP", 0, above) end
    end
    -- The part of the stack that clicks like the arrow: over the lines, on their side.
    if f.textHit then
        f.textHit:ClearAllPoints()
        f.textHit:SetSize(240, math.max(20, total))
        if side == "above" then f.textHit:SetPoint("BOTTOM", f, "TOP", 0, 0)
        else f.textHit:SetPoint("TOP", f, "BOTTOM", 0, 0) end
    end
    return true
end

-- Flow Settings, On your screen: the side, when you'd sooner choose it. (0.35.626: in the arrow's own
-- menu they're with its look, N:ArrowMenuItems, not among the window's other ticks.)
N.TEXT_SIDE_TIP = "Neither ticked: above the arrow in the top half of your screen, below it in the bottom half, and the other way "
    .. "when the text would run off the screen's edge. Drag the arrow to an edge: it stops with its text on the edge, and a little further it turns and the arrow stops on the edge."
N.TEXT_SIDES = { { "above", "The arrow's text always above it", N.TEXT_SIDE_TIP }, { "below", "The arrow's text always below it", N.TEXT_SIDE_TIP } }
if ns.settings and ns.settings.AddCheck then
    for _, s in ipairs(N.TEXT_SIDES) do
        ns.settings:AddCheck{ group = "screen", topic = "travel.arrow", label = s[2], tip = s[3],
            get = function() return N.TextSide() == s[1] end,
            set = function(on) N.SetTextSide(on and s[1] or nil) end }
    end
end

-- (For the time shown. Ways are weighed against each other by N.TripSpeed, which a few steps don't change: TripSpeed.lua.)
-- Travel time: yards to "~1m 20s" at the speed you are moving, or the speed
-- you last moved at (a run, 7 yd a second, before you have moved at all).
N.RUN_SPEED = 7
-- (A flight path's speed isn't yours: it is never remembered as your speed.)
function N.TravelSpeed()
    local onTaxi = ns.going.Flight()
    local s = ns.going.Speed() or 0
    if not onTaxi and type(s) == "number" and s > 0.5 then N.lastSpeed = s end
    return N.lastSpeed or N.RUN_SPEED
end
function N.FormatTravel(yd, speed)
    speed = speed or N.TravelSpeed()
    if type(yd) ~= "number" or yd <= 0 or type(speed) ~= "number" or speed <= 0 then return "" end
    return N.FormatSeconds(yd / speed)
end
-- Seconds to "~45s" / "~1m 20s" / "~1h 02m" ("" for no time).
function N.FormatSeconds(sec)
    if type(sec) ~= "number" or sec <= 0 then return "" end
    sec = math.max(1, math.floor(sec + 0.5))
    if sec < 60 then return string.format("~%ds", sec) end
    if sec < 3600 then return string.format("~%dm %02ds", math.floor(sec / 60), sec % 60) end
    return string.format("~%dh %02dm", math.floor(sec / 3600), math.floor(sec % 3600 / 60))
end
-- The same with a space in front, or nothing when there is no time to show.
function N.TravelSuffix(yd, speed)
    local t = N.FormatTravel(yd, speed)
    return t ~= "" and (" " .. t) or ""
end

-- Shared look for route steps (trip plan, world map pins, map list):
--   label "3 [9]" = 3rd step, quest level 9; "!2 [8]" = 2nd quest pickup
--   colour: route colour (green) = where the arrow points now, blue = quest pickup,
--           sky blue = your waypoint, bluish green = the rest of the route
-- A blocked step for lists: lock (or coin) icon, greyed text, and the reason.
local LOCK = "Interface\\Buttons\\LockButton-Locked-Up"
-- A few words for a locked step's row: its own short form (blockedShort),
-- else its reason cut to size. The whole reason is in the step's tooltip and
-- on its card. (The Flow Router's rows are 300 wide: "Flow doesn't know
-- where: Questie has no spot for Fish Chunks. Your quest log says how." ran
-- out of the Router and over the quest log beside it.)
N.BLOCKED_MAX = 26
N.NO_SPOT = "no known spot"   -- (a quest step neither the quest data nor the game's marker places)
-- Reasons that start the same way, in two or three words.
local SHORT_REASONS = {
    { "^Flow doesn't know who sells", "no known seller" },
    { "^Flow doesn't know where .- comes from", "no known source" },
    { "^Flow doesn't know where", N.NO_SPOT },
    { "^Flow needs Questie", "needs Questie" },
}
function N.ShortBlocked(goal, max)
    max = max or N.BLOCKED_MAX
    local s = goal.blockedShort
    if not s then
        s = goal.blockedBy or "blocked"
        for _, r in ipairs(SHORT_REASONS) do
            if s:find(r[1]) then return r[2] end
        end
        -- "(you have 6c)", "(sold by Seller A or Seller B)": asides, kept for the tooltip.
        s = (s:gsub("%s*%b()", ""))
        s = s:match("^(.-)%.%s") or s   -- its first sentence
    end
    -- (Never cut through a colour or texture code: the row's own width does that.)
    if #s > max and not s:find("|", 1, true) then
        local cut = s:sub(1, max - 3)
        cut = cut:match("^(.*%S)%s+%S*$") or cut   -- (at a word, not through one)
        s = cut .. "..."
    end
    return s
end
function N:FormatBlocked(goal)
    return string.format("|T%s:12:12|t |cff9a9a9a%s|r", goal.blockIcon or LOCK, goal.text or goal.title or "?"),
           "|cffff7070" .. N.ShortBlocked(goal) .. "|r"
end

-- Everything to do around you (the Flow Tracker): the next step, and every
-- step on the route within N.HERE_YARDS of you or of that step, in route
-- order. `p` (where you are) may be nil. Returns plan indices.
N.HERE_YARDS = 150
local function within(a, b, yards)
    return a and b and a.cont == b.cont and a.wx and b.wx and dist(a.wx, a.wy, b.wx, b.wy) <= yards or false
end
-- Is any of step s's spots near `at`? Its route spot first, then every spawn
-- of its objective (goal.points), as the arrow's "in the area" does: a kill
-- objective whose wolves roam right here counts even when its one route spot
-- is across the zone (0.35.140: the map and Flow Tracker went by that one
-- spot only, the arrow by every spawn, so they disagreed).
-- (Each objective's spawns get a box around them, worked out once: a step
-- nowhere near you is ruled out at once instead of spawn by spawn. Checking
-- up to 80 spawns of every step, twice a second, doubled the Flow Tracker's
-- cost in 0.35.140.)
-- (Keyed by the spawn list itself and its length, so a list that is
-- replaced or grows gets a new box.)
local boxes = setmetatable({}, { __mode = "k" })
local function boxOf(points)
    local b = boxes[points]
    if b and b.n == #points then return b end
    b = { n = #points }
    for _, pt in ipairs(points) do
        if pt.wx and pt.wy then
            if not b.any then b.any, b.cont, b.x1, b.x2, b.y1, b.y2 = true, pt.cont, pt.wx, pt.wx, pt.wy, pt.wy
            elseif pt.cont ~= b.cont then b.mixed = true
            else
                if pt.wx < b.x1 then b.x1 = pt.wx elseif pt.wx > b.x2 then b.x2 = pt.wx end
                if pt.wy < b.y1 then b.y1 = pt.wy elseif pt.wy > b.y2 then b.y2 = pt.wy end
            end
        end
    end
    boxes[points] = b
    return b
end
N.SpawnBox = boxOf   -- (Actions.lua's "at the step" check; tests)
local function stopNear(s, at, yards)
    if not at then return false end
    if within(s.point, at, yards) then return true end
    local pts = s.goal and s.goal.points
    local b = pts and boxOf(pts)
    if not (b and b.any) or not at.wx then return false end
    if not b.mixed and (b.cont ~= at.cont or at.wx < b.x1 - yards or at.wx > b.x2 + yards
        or at.wy < b.y1 - yards or at.wy > b.y2 + yards) then
        return false
    end
    for _, pt in ipairs(pts) do
        if within(pt, at, yards) then return true end
    end
    return false
end
N._stopNear = stopNear   -- (tests)
-- Is step i of the plan "here": the next step, or near you, or near the
-- next step? (One step at a time, for a caller that only cares about a few.)
function N.IsHere(plan, i, p, yards)
    local s = plan and plan[i]
    if not s then return false end
    yards = yards or N.HERE_YARDS
    local first = plan[1] and plan[1].point
    return i == 1 or stopNear(s, p, yards) or stopNear(s, first, yards)
end
function N.HereStops(plan, p, yards)
    local out = {}
    for i in ipairs(plan or {}) do
        if N.IsHere(plan, i, p, yards) then out[#out + 1] = i end
    end
    return out
end

function N:PlanLabels(plan)
    local out, pickups = {}, 0
    -- (0.35.861) Numbered by rows: an area's kills on one row (Areas.lua, AR.FoldOf) share its number,
    -- on the map too, and the rows after it count on from there.
    local fold = ns.areas and ns.areas.FoldOf and ns.areas.FoldOf(plan)
    for i, s in ipairs(plan or {}) do
        local lead = fold and fold.leadOf[i] or i
        if lead ~= i and out[lead] then
            out[i] = out[lead]
        else
            local isPickup = s.goal.key:find("^pickup:") ~= nil
            if isPickup then pickups = pickups + 1 end
            -- (The quest's level: shown and coloured as the game's map filter has it, QuestLevels.lua.)
            out[i] = (isPickup and ("!" .. pickups) or tostring(fold and fold.rowOf[i] or i))
                .. (s.goal.level and (ns.questLevels and ns.questLevels.For(s.goal.level) or string.format(" [%d]", s.goal.level)) or "")
        end
    end
    return out
end

-- Steps on the map: how many upcoming steps the world map and the Flow
-- Tracker show. Returns the number, or nil for all of them. Saved: nothing
-- = 1, just the next step (the default); 0 = all.
-- The whole trip is still planned (the next step depends on everything after
-- it), and the Flow Router still lists all of it so you can pick any step.
N.STOP_CHOICES = { 1, 3, 5, 10 }
function N:StopsShown()
    local saved = ns.db.nav.stopsShown
    if saved == nil then return 1 end
    local n = tonumber(saved)
    if n and n >= 1 then return math.floor(n) end
    return nil
end
-- "All steps in this area", the last choice of Steps on the map (per
-- character): the map and the Flow Tracker show the steps around you and
-- around your next step (N.HereStops: within N.HERE_YARDS) instead of your
-- next N. Somewhere with nothing else nearby that is just your next step.
-- Off unless you choose it (0.35.225: "make 'next step only' the default";
-- until then it was on unless you had picked a number). Called "All
-- objectives in this area" before: a step is Flow's word, an objective is a
-- line of a quest (docs/ARCHITECTURE.md, "Words").
N.AREA_LABEL = "All steps in this area"
-- One choice now (0.35.485). "Next step only has kind of evolved to be the
-- group of objectives ... I'd like to just merge those two menu items unless
-- there's some significant difference." Since 0.35.431 your next step shows
-- with the rest of its area group (Areas.lua), so the two choices showed
-- nearly the same thing. What the area choice still did differently: any
-- step within N.HERE_YARDS of you or of your next step, wherever it comes on
-- the route (a step the route does later, a vendor, a trainer). The menu and
-- Flow Settings now have the one choice, N.NEXT_LABEL; the old one is only
-- /flow nav steps area. A character that had it chosen moves to the one
-- choice, once (N.MergeArea).
N.NEXT_LABEL = "Next step and its area"
N.NEXT_TIP = "Your next step, and with it the other steps of the same area that the route does right after it."
-- Pure: a character's saved choice, moved over once. -> stopsShown, stopsArea, merged
function N.MergeArea(shown, area, merged)
    if merged then return shown, area, true end
    if area == true then return nil, false, true end
    return shown, area, true
end
function N:AreaMode()
    return ns.db.nav.stopsArea == true
end
local function stopsChanged()
    if ns.mapOverlay and WorldMapFrame and WorldMapFrame:IsShown() then pcall(ns.mapOverlay.Redraw, ns.mapOverlay) end
    if ns.routeTracker then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
end
function N:SetArea(on)
    ns.db.nav.stopsArea = on and true or false
    stopsChanged()
end
-- Is step i one of the area's? (Worked out at most twice a second.)
-- (Named StopInArea: it was InArea too, the same name as "are you in a
-- quest's area" further down, which replaced it, so with "All objectives in
-- this area" on every map and Flow Tracker check failed with "attempt to
-- index local 'goal' (a number)". Lint now refuses a name defined twice.)
local areaCache = { at = -10 }
function N:StopInArea(i)
    local now = GetTime()
    if now - areaCache.at > 0.5 or areaCache.plan ~= N.plan then
        areaCache = { at = now, plan = N.plan, set = {} }
        for _, k in ipairs(N.HereStops(N.plan, self:PlayerPos())) do areaCache.set[k] = true end
    end
    return areaCache.set[i] == true
end
-- Is step i drawn? Past your limit (or outside the area) only the step you
-- point at is.
-- (Named StopVisible: it was ShowStop too, the same name as the step card
-- below, and the card's later definition replaced it, so every map and
-- Tracker call failed with "attempt to index local 'goal' (a number)".)
function N:StopVisible(i, pointed)
    if pointed then return true end
    if self:AreaMode() then return self:StopInArea(i) end
    local limit = self:StopsShown()
    -- (0.35.431: the whole group your next step leads shows, however few steps you asked for.)
    if limit == nil then return true end
    -- (0.35.861) Counted in rows: an area's kills on one row (Areas.lua) are one, wherever its steps are.
    return N.WithinRows(N.plan, i, limit, ns.areas and N.plan and ns.areas.Lead(N.plan) or 1)
end
-- Is plan index i on one of the first `rows` rows, or on the rows of the area group the plan
-- starts with (lead: how many plan steps that group's run is, AR.Lead)? (Areas.lua, AR.FoldOf)
function N.WithinRows(plan, i, rows, lead)
    lead = lead or 1
    local fold = ns.areas and ns.areas.FoldOf and plan and ns.areas.FoldOf(plan)
    if not (fold and fold.rowOf[i]) then return i <= math.max(rows, lead) end
    return fold.rowOf[i] <= math.max(rows, ns.areas.RowsUpTo(fold, lead))
end
-- Your next n steps (nil: all of them); this turns the area choice off.
function N:SetStopsShown(n)
    n = tonumber(n)
    ns.db.nav.stopsShown = (n and n >= 1) and math.floor(n) or 0   -- (0 = all; nothing saved = 1)
    ns.db.nav.stopsArea = false
    stopsChanged()
end
function N:StopsShownLabel(n)
    if n == nil and self:AreaMode() then return N.AREA_LABEL end
    if n == nil then n = self:StopsShown() end
    if not n or n < 1 then return "All steps" end
    if n == 1 then return N.NEXT_LABEL end
    return string.format("Next %d steps", n)
end

-- The kind of a step (accept, turnin, kill, collect, ...): set by the goal's
-- provider, or worked out from its key for older goals.
function N:StopKind(goal)
    if goal.kind then return goal.kind end
    local k = goal.key
    if k == "user:wp" then return "waypoint" end
    if k:find("^party:") then return "party" end
    if k:find("^pickup:") then return "accept" end
    if k:find(":done$") then return "turnin" end
    if k == "train:class" then return "classtrainer" end
    if k:find("^train:") then return "proftrainer" end
    if k:find("^skill:") then return "skill" end
    if k:find("^hearth:") then return "hearth" end
    if k == "merchant" then return "merchant" end
    return "kill"
end

-- Colour for a step: by its kind (see Theme.lua kinds).
function N:StopColor(i, goal)
    local kinds = ns.theme.kinds
    local k = kinds[self:StopKind(goal)]
    return k and k.color or ns.theme.current
end

-- "icon number text" for lists: the number is in the route colour for the step the arrow
-- points at now, in its area's colour for one with an area (AreaColors.lua: as on the minimap and
-- the map), grey for the rest; the text takes the kind's colour.
-- members: the steps of an area's row (Areas.lua, AR.FoldOf), nil for a step's own row.
-- onWay: it's listed under "On your way" (OnYourWay.lua), which says that much for it.
function N:FormatStop(i, goal, label, members, onWay)
    -- (26.52.95) One done on the way to the others, not led to: said so, with no number of its own (Spread.lua).
    if ns.spread and ns.spread.IsAlong(goal.key) then
        local text, around = (onWay and ns.spread.What or ns.spread.Words)(goal, self:PlayerPos())
        local k = ns.theme.kinds[self:StopKind(goal)]
        -- (A square in its area's colour, where another step has its number: AreaColors.lua.)
        local area = ns.areaColors and ns.areaColors.Of(goal)
        return string.format("%s%s|cff%s%s|r%s", k and k.icon and string.format("|T%s:13:13|t ", k.icon) or "",
            area and (ns.areaTip.Swatch(area) .. " ") or "", k and k.color.hex or "ffffff", text,
            around and string.format(" |cff888888(%s)|r", around) or "")
    end
    -- (26.53.5) Things that drop rarely from everything around: one line for all of them (RareDrops.lua).
    if goal.rare and goal.along then
        local k = ns.theme.kinds[self:StopKind(goal)]
        return string.format("%s|cff%s%s|r", k and k.icon and string.format("|T%s:13:13|t ", k.icon) or "", k and k.color.hex or "ffffff", (onWay and ns.rareDrops.What or ns.rareDrops.Words)(goal))
    end
    local kindName = self:StopKind(goal)
    local kind = ns.theme.kinds[kindName]
    local path = kind and kind.icon
    -- Profession steps show that profession's own icon (pickaxe, anvil...).
    local prof = goal.key:match("^train:(.+)$") or goal.key:match("^skill:(.+)$")
    if prof and ns.disposition and ns.disposition.PROF_ICON[prof] then path = ns.disposition.PROF_ICON[prof] end
    local icon = path and string.format("|T%s:13:13|t ", path) or ""
    -- Objectives of a quest you're on: the game's in-progress "?" (grey) first,
    -- so every quest step shows a quest icon (accept "!" and turn-in "?" already do).
    if goal.key:find("^%d+:%d+$") then
        icon = "|TInterface\\GossipFrame\\ActiveQuestIcon:13:13:0:0:16:16:0:16:0:16:150:150:150|t" .. icon
    end
    -- (0.35.722) A repeatable quest's step: the repeatable mark instead of the quest's (Flow Router and
    -- Flow Tracker alike: both use this line). QuestIcons.lua.
    local QI = ns.questIcons
    if QI and select(2, pcall(QI.StepRepeats, goal)) == true then icon = QI.Inline(13) .. " " end
    local numColor = (i == 1) and ns.theme.route.hex or (ns.areaColors and ns.areaColors.Hex(goal)) or "999999"
    local textColor = kind and kind.color.hex or "ffffff"
    -- A step in another zone, waiting until this zone is done: says where.
    local where = goal.awayZone and string.format(" |cff888888(%s, %s)|r", goal.awayZone, N.awayWords or "after this zone") or ""
    -- A step that goes after another (Needs.lua): "after Bear Form".
    if goal.after then where = where .. string.format(" |cff888888(after %s)|r", goal.after) end
    -- A class quest's step names the spell it leads to (0.35.310: "I don't see
    -- Cure Poison at all": on WoW: Forever it's "The Principal Source", not the
    -- trainer, and the row only said the quest's name).
    if goal.classQuest then where = where .. string.format(" |cff888888(for %s)|r", goal.classQuest) end
    -- One of an area's steps (Areas.lua): says how many there are here.
    local text = goal.text or goal.title or "?"
    -- (0.35.861) An area's kills on one row (Areas.lua, AR.FoldOf): every kind's count, then the quests.
    local AR = ns.areas
    local folded = members and #members > 1 and AR and AR.FoldText and AR.FoldText(members)
    if folded then
        local _, quests = AR.FoldText(members)
        text = folded
        where = where .. string.format(" |cff888888(%s)|r", table.concat(quests or {}, ", "))
    elseif goal.areaGroup and (goal.areaSize or 0) > 1 then
        where = where .. string.format(" |cff888888(this area: %d steps)|r", goal.areaSize)
    end
    -- (26.53.232) Whom you protect: their health and the wave; or why the last try failed (DefendQuest.lua).
    local live = ns.defendQuest.Tail(goal)
    if live then where = where .. string.format(" |cff888888(%s)|r", live) end
    return string.format("%s|cff%s%s|r |cff%s%s|r%s", icon, numColor, label or tostring(i),
        textColor, text, where)
end

-------------------------------------------------------------------------------
-- Finish a zone before leaving it. Quest steps in your zone come before
-- steps in another zone, except:
--   * quests too low (reduced XP) or too high (3+ levels above) for you: they
--     don't hold you here
--   * a step just over the border (within BRIEF yards of you) and your class
--     trainer (a milestone): short trips that don't wait
--   * a step here that needs one over there first (its objectives are in the
--     next zone) can't hold you here either
-- The waiting steps say "(Westfall, after this zone)", and the Flow Router
-- says "Finishing Elwynn Forest first". Setting: /flow settings.
-------------------------------------------------------------------------------

local BRIEF = 150
local zoneCache = {}
-- The zone a map belongs to (a town, cave or sub-zone map -> its zone).
function N.ZoneOf(map)
    if not map then return nil end
    local z = zoneCache[map]
    if z ~= nil then return z or nil end
    local zoneType = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
    local m = map
    for _ = 1, 6 do
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
        if not info then break end
        if (info.mapType or zoneType) <= zoneType then zoneCache[map] = m return m end
        if not info.parentMapID or info.parentMapID == 0 then break end
        m = info.parentMapID
    end
    zoneCache[map] = false
    return nil
end

local function zoneName(map)
    local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info and info.name or "another zone"
end
N.ZoneNameOf = zoneName

-------------------------------------------------------------------------------
-- Travel by air: the flight masters this character can fly to (read when
-- you open a flight map), how long each flight took (for the whole account),
-- and the time to a step by air when that beats going on foot.
-- A flight between two flight paths of yours is planned only where the game
-- has shown it (0.35.943, FlightNet.lua FN.Shown: a flight path can be yours
-- with nothing of yours joining it, Moonglade's); the stops on the way are
-- read from each flight map you open (FlightNet.lua).
-------------------------------------------------------------------------------

ns:OnLoad(function(saved)
    saved.flights = saved.flights or {}
    saved.flightTimes = saved.flightTimes or {}
end)
ns:PerCharacter("flights")

-- Flight paths fly around hills and through other flight masters: yards (in
-- a straight line) per second of flight, learned from your own flights.
N.FLIGHT_RATE = 24
N.FLIGHT_OVERHEAD = 10   -- seconds: taking off and landing
-- Only worth saying when it saves this much (fraction of the walk).
N.AIR_SAVES = 0.8

-- The flight masters on the open flight map: name, map position, and the
-- one you are standing at. Either client API.
function N.ReadTaxiNodes()
    local map = GetTaxiMapID and GetTaxiMapID()
    local nodes, here = {}, nil
    -- (0.35.765) reach: [name] = true / false, what the game says of each place on this map: can you
    -- fly there from here? N.LearnReach keeps it for N.CanFly.
    local canReach = {}
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and map then
        local st = Enum and Enum.FlightPathState
        for _, n in ipairs(C_TaxiMap.GetAllTaxiNodes(map) or {}) do
            local reach = not (st and n.state == st.Unreachable)
            if n.name then canReach[n.name] = reach end
            if reach and n.name and n.position then
                -- (A vector on most clients; a plain { x, y } table on Forever.)
                local pos, x, y = n.position
                if type(pos.GetXY) == "function" then x, y = pos:GetXY() else x, y = pos.x, pos.y end
                nodes[#nodes + 1] = { name = n.name, x = x, y = y }
                if st and n.state == st.Current then here = n.name end
            end
        end
    elseif NumTaxiNodes and TaxiNodeGetType then
        for i = 1, NumTaxiNodes() do
            local kind = TaxiNodeGetType(i)
            local nm = TaxiNodeName(i)
            if nm then canReach[nm] = (kind == "CURRENT" or kind == "REACHABLE") end
            if kind == "CURRENT" or kind == "REACHABLE" then
                local x, y = TaxiNodePosition(i)
                nodes[#nodes + 1] = { name = TaxiNodeName(i), x = x, y = y }
                if kind == "CURRENT" then here = TaxiNodeName(i) end
            end
        end
    end
    return nodes, here, map, canReach
end

-- (0.35.765) What the game said, at each flight map you opened, of where you can fly from there.
-- "It's telling me to go from Booty Bay all the way up to Undercity ... I can't fly up there. I don't
-- even have the flight path." The arrow said "fly from Booty Bay to Undercity, Tirisfal": Flow took any
-- two flight paths you have on one continent to connect, and the game's own routes were never read
-- (FlightNet.lua: "0 connection(s)"). The flight map says it per place, so that's kept:
--   ns.db.flightReach[from][to] = true (you can fly there from `from`) / false (the game says no).
ns:OnLoad(function(saved) saved.flightReach = saved.flightReach or {} end)
ns:PerCharacter("flightReach")
-- Pure: keep one flight map's answer (the row of `here` replaced). -> how many known places it says you can't reach
function N.LearnReach(all, here, reach, known)
    if not (type(all) == "table" and here and type(reach) == "table") then return 0 end
    local row, no = {}, 0
    for name, yes in pairs(reach) do
        if name ~= here then
            row[name] = yes and true or false
            if not yes and known and known[name] then no = no + 1 end
        end
    end
    all[here] = row
    return no
end
-- Pure: can you fly from one flight master to another? true / false as the game said (at either end),
-- nil when Flow hasn't been told (then it's taken that you can, as before).
function N.CanFly(all, from, to)
    local row = all and all[from]
    if row and row[to] ~= nil then return row[to] end
    local back = all and all[to]
    if back and back[from] ~= nil then return back[from] end
    return nil
end
-- (0.35.767) Before a flight map has said anything: a flight between two flight paths you have is taken
-- as possible only when a chain of flight paths you have joins them, each at most N.HOP yards from the
-- next (or a flight you've taken, or one a flight map said you can take). "Notice the map, straight to
-- UC": in Booty Bay, with only Undercity and The Sepulcher known in the Eastern Kingdoms, 15,000 yards
-- off, the arrow still said "fly from Booty Bay to The Sepulcher" (the game flies only through paths you
-- have). A real flight's hops are a few thousand yards.
N.HOP = 6000
-- Pure: which group of joined flight paths each one is in. known: { [name] = { cont, wx, wy } };
-- linked(a, b) -> true for a pair joined whatever the distance. -> { [name] = group number }
function N.FlightGroups(known, hop, linked)
    local names = {}
    for name, f in pairs(known or {}) do if type(f) == "table" and f.wx then names[#names + 1] = name end end
    table.sort(names)
    local group, n = {}, 0
    hop = hop or N.HOP
    for _, start in ipairs(names) do
        if not group[start] then
            n = n + 1
            group[start] = n
            local queue, i = { start }, 1
            while queue[i] do
                local a = queue[i]; i = i + 1
                local fa = known[a]
                for _, b in ipairs(names) do
                    if not group[b] then
                        local fb = known[b]
                        local near = fa.cont == fb.cont and dist(fa.wx, fa.wy, fb.wx, fb.wy) <= hop
                        if near or (linked and fa.cont == fb.cont and linked(a, b)) then group[b] = n; queue[#queue + 1] = b end
                    end
                end
            end
        end
    end
    return group
end
local groupsKept = { key = nil, at = -100, groups = nil }
function N.FlightJoined(from, to)
    local db = ns.db
    local key = tostring(db.flights) .. ":" .. tostring(db.flightReach) .. ":" .. tostring(N.flightGen or 0)
    local now = GetTime and GetTime() or 0
    if groupsKept.key ~= key or now - groupsKept.at > 30 then
        local times = db.flightTimes or {}
        groupsKept.groups = N.FlightGroups(db.flights, N.HOP, function(a, b)
            -- (0.35.943: not what the flight map marks "reachable": that only says the flight path is yours.)
            return times[a .. ">" .. b] ~= nil or times[b .. ">" .. a] ~= nil
        end)
        groupsKept.key, groupsKept.at = key, now
    end
    local g = groupsKept.groups
    return g[from] ~= nil and g[from] == g[to]
end

-- Pure: the known flight paths the game says you can't fly to from `here`, sorted (for the log).
function N.CantReach(all, here, known)
    local out = {}
    for name, yes in pairs(all and all[here] or {}) do
        if yes == false and known and known[name] then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

-- Remembers the flight masters this character can fly to, in world yards.
function N.LearnTaxiNodes(nodes, map)
    local known = ns.db.flights
    for _, n in ipairs(nodes) do
        local cont, wx, wy = N:ToWorld(map, n.x, n.y)
        if cont and wx then known[n.name] = { cont = cont, wx = wx, wy = wy } end
    end
    N.flightGen = (N.flightGen or 0) + 1
end

-- Seconds a flight takes: what it took last time, else a guess from the
-- straight distance at the rate your flights have gone.
function N.FlightSeconds(from, to)
    -- (0.35.943) Only a flight the game has shown: a route on a flight map, a chain of its connections
    -- through flight paths you have, one you've flown; with no flight map read at either end, the old guess
    -- by nearness (FlightNet.lua FN.Shown). What the flight map marks "reachable" (N.CanFly, 0.35.765) isn't
    -- asked any more: it says the flight path is yours, not that a flight joins it to where you stand.
    local FN = ns.flightNet
    if FN and FN.CanFly then
        if not FN.CanFly(from, to) then return nil end
    elseif not N.FlightJoined(from, to) then return nil end
    local a, b = ns.db.flights[from], ns.db.flights[to]
    local guess = (a and b and a.cont == b.cont) and (N.FlightYards(from, to) / (ns.db.flightRate or N.FLIGHT_RATE) + N.FLIGHT_OVERHEAD) or nil
    local t = ns.db.flightTimes and ns.db.flightTimes[from .. ">" .. to]
    if t and N.FlightTimeFits(t, guess) then return t end
    return guess
end
-- (0.35.685) Pure: is a flight time Flow saw believable next to its guess? Ratchet to the Crossroads was
-- kept as 3142 s (52 minutes: a logout on the way, or a landing missed): such a time made every way
-- through that flight look hopeless. More than three times the guess and two minutes is not a flight.
function N.FlightTimeFits(sec, guess)
    if type(sec) ~= "number" or sec <= 0 then return false end
    if type(guess) ~= "number" then return true end
    return sec <= guess * 3 + 120
end

-- The yards a flight covers: along its stops when Flow knows the route
-- (FlightNet.lua, 0.35.625: Zoram'gar to Sun Rock goes by the Crossroads),
-- else in a straight line.
function N.FlightYards(from, to)
    local FN = ns.flightNet
    if FN and FN.Route then
        local _, _, yards = FN.Route(from, to)
        if yards then return yards end
    end
    local a, b = ns.db.flights[from], ns.db.flights[to]
    if not (a and b and a.wx and b.wx) then return 0 end
    return dist(a.wx, a.wy, b.wx, b.wy)
end

-- The known flight master nearest a spot on a continent, and how far.
local function nearestFlightMaster(cont, wx, wy)
    local best, bd
    for name, n in pairs(ns.db.flights or {}) do
        if n.cont == cont and n.wx then   -- (0.35.938: a flight point known by name alone has no spot)
            local d = dist(wx, wy, n.wx, n.wy)
            if not bd or d < bd then best, bd = name, d end
        end
    end
    return best, bd
end
N.NearestFlightMaster = nearestFlightMaster

-- Each spot's nearest flight master, kept until you learn a new one (the
-- route asks this for the same spots thousands of times a plan).
local fmCache = setmetatable({}, { __mode = "k" })
local function flightMasterOf(pt)
    local c = fmCache[pt]
    local gen = N.flightGen or 0
    if c and c.gen == gen and c.wx == pt.wx and c.wy == pt.wy and c.flights == ns.db.flights then
        return c.name, c.d
    end
    local name, d = nearestFlightMaster(pt.cont, pt.wx, pt.wy)
    fmCache[pt] = { gen = gen, wx = pt.wx, wy = pt.wy, flights = ns.db.flights, name = name, d = d }
    return name, d
end

-- Running yards from spot a to spot b by flight: the walk to the flight
-- master nearest a, the flight (the yards you'd run in its seconds) and the
-- walk on from the one nearest b. nil without a flight between them. The
-- route picks steps by this when it beats the straight line (Planner: air).
-- memo (optional): { [from] = { [to] = seconds or false } }, flight times
-- already worked out in this plan.
function N.TravelYards(a, b, speed, memo)
    if not (a and b and a.wx and b.wx and a.cont == b.cont and ns.db.flights) then return nil end
    local from, d1 = flightMasterOf(a)
    local to, d2 = flightMasterOf(b)
    if not (from and to) or from == to then return nil end
    local fly
    if memo then
        local row = memo[from]
        if not row then row = {}; memo[from] = row end
        fly = row[to]
        if fly == nil then fly = N.FlightSeconds(from, to) or false; row[to] = fly end
    else
        fly = N.FlightSeconds(from, to)
    end
    if not fly then return nil end
    return d1 + d2 + fly * (speed or N.TripSpeed())
end

-- The planner's "by flight" answer for one plan (Planner: air), or nil when
-- you know fewer than two flight masters (then nothing can be flown, and
-- the planner needn't ask). The planner asks it for thousands of pairs of
-- spots a plan, so your speed is read once and each pair of flight masters
-- is worked out once (review of pull request 20: it read your speed and
-- built a text key on every call).
function N.PlanAir()
    local n = 0
    for _ in pairs(ns.db.flights or {}) do
        n = n + 1
        if n >= 2 then break end
    end
    if n < 2 then return nil end
    local speed, memo = N.TripSpeed(), {}
    return function(a, b) return N.TravelYards(a, b, speed, memo) end
end

-- By air to a point from where you are: { sec, from, to } when walking to a
-- flight master, flying and walking on beats walking `walkYd` at `speed`.
-- (0.35.708) "The arrow is thrashing again": its second line went "(it's inside: entrance first)",
-- "(to the flight master: fly Thunder Bluff to Crossroads, 101 yd)", back and forth, for the same step.
-- Whether a flight saves enough is weighed with your last speed (N.TravelSpeed), and stepping about a
-- tent changes it, so the answer flipped at the line, and with it the way the arrow took. Now a flight
-- chosen for a place is kept N.AIR_HOLD seconds, and only then weighed again.
N.AIR_HOLD = 10
local airHeld = { key = nil, way = nil, at = 0 }
-- Pure: keep the flight chosen a moment ago? held: { key, way, at }; key: the place's key; fresh: the
-- answer now (nil: no flight). -> the way to use
function N.HoldAir(held, key, fresh, now, secs)
    if fresh then return fresh end
    if held and held.key == key and held.way and now - (held.at or 0) < (secs or N.AIR_HOLD) then return held.way end
    return nil
end
local airRouteNow
function N.AirRoute(p, pt, walkYd, speed)
    -- (0.35.814) The walk as the arrow weighs it (N.GateWalk: by the gates, or the long way out of a walled
    -- place), so the arrow's words and the step's panel say the same as the arrow. Callers pass the straight line.
    -- (26.52.21: by N.WalkEstimate, as every caller.)
    if walkYd then walkYd = N.WalkEstimate(p, pt, "a flight by air") or walkYd end
    local way = airRouteNow(p, pt, walkYd, speed)
    if not (pt and pt.wx) then return way end
    local key = string.format("%s:%d:%d", tostring(pt.cont), math.floor(pt.wx / 10), math.floor(pt.wy / 10))
    local now = GetTime()
    local use = N.HoldAir(airHeld, key, way, now)
    if way then airHeld.key, airHeld.way, airHeld.at = key, way, now end
    -- (0.35.719) Held only while its flight master is still one Flow knows (a self-test emptied the list
    -- and still got the flight it held).
    if use and use ~= way and not (ns.db.flights and use.from and ns.db.flights[use.from]) then use = nil end
    return use
end
function airRouteNow(p, pt, walkYd, speed)
    if not (p and pt and pt.wx and p.cont == pt.cont and walkYd) then return nil end
    speed = speed or N.TripSpeed()   -- (26.53.26: not your last step's, N.TravelSpeed: TripSpeed.lua)
    -- (0.35.422: the quickest pair of flight masters, found over the leg's own
    -- travel graph, Transit.lua. It used to be the one nearest you to the one
    -- nearest the step, whether or not that pair was the quickest.)
    local TR = ns.transit
    if TR then
        local way = TR.Plan(p, pt, TR.Masters(), speed, N.FlightSeconds, walkYd, N.AIR_SAVES)
        return (way and way.kind == "fly") and way or nil
    end
    local from, d1 = nearestFlightMaster(p.cont, p.wx, p.wy)
    local to, d2 = nearestFlightMaster(pt.cont, pt.wx, pt.wy)
    if not (from and to) or from == to then return nil end
    local fly = N.FlightSeconds(from, to)
    if not fly then return nil end
    local sec = (d1 + d2) / speed + fly
    if sec >= (walkYd / speed) * N.AIR_SAVES then return nil end
    return { sec = sec, from = from, to = to }
end

-- The flight you are on: where from and to, and when it took off.
N.taxiTrip = nil
local taxiHere   -- the flight master whose map is open
ns:On("TAXIMAP_OPENED", function()
    local ok, nodes, here, map, reach = pcall(N.ReadTaxiNodes)
    if not ok then return end
    taxiHere = here
    if map then N.LearnTaxiNodes(nodes, map) end
    if here and reach then
        N.LearnReach(ns.db.flightReach, here, reach, ns.db.flights)
        local no = N.CantReach(ns.db.flightReach, here, ns.db.flights)
        -- (0.35.943: this mark isn't asked for the route any more, FN.Shown: it turned out to say "not yours", not "no flight from here".)
        ns:Log("flight", string.format("flight map at %s: %d place(s); flight paths you have that the flight map marks unreachable: %s",
            tostring(here), (function() local c = 0 for _ in pairs(reach) do c = c + 1 end return c end)(), #no > 0 and table.concat(no, ", ") or "none"))
        N.flightGen = (N.flightGen or 0) + 1
    end
end)
if hooksecurefunc and TakeTaxiNode then
    hooksecurefunc("TakeTaxiNode", function(i)
        local to = TaxiNodeName and TaxiNodeName(i)
        if to and taxiHere and to ~= taxiHere then
            N.taxiTrip = { from = taxiHere, to = to, start = GetTime() }
            if ns.db and ns.db.nav then ns.db.nav.taxiTrip = N.taxiTrip end
        end
    end)
end

-- A flight that didn't start at a flight map (a druid's ride out of
-- Moonglade starts with a word to Bunthen Plainswind): all Flow sees is that
-- you're on one. Where it lands comes from the ride you were standing by
-- (Rides.lua); how long it takes is learned the first time it's flown whole.
-- The trip is kept through a /reload (GetTime carries on), so reloading in
-- the air doesn't lose it. Called on every arrow update.
--   onTaxi: are you on a flight now; now: GetTime();
--   rideHere() -> the ride of the zone you're in, or nil; saved: ns.db.nav
N.TAXI_MAX = 1200   -- no flight is longer: an older saved trip is stale
local groundSeen = false
function N.NoteTaxi(onTaxi, now, rideHere, saved)
    if not onTaxi then
        groundSeen = true
        if saved and saved.taxiTrip and not N.taxiTrip then saved.taxiTrip = nil end
        return nil
    end
    if N.taxiTrip then return N.taxiTrip end
    local kept = saved and saved.taxiTrip
    if type(kept) == "table" and type(kept.start) == "number" and kept.start <= now and now - kept.start < N.TAXI_MAX then
        N.taxiTrip = kept
        return kept
    end
    local r = rideHere and rideHere() or nil
    -- (partial: first seen in the air, after a login: its time isn't the flight's)
    N.taxiTrip = { from = r and r.name or "?", to = r and r.toName or nil, start = now, partial = not groundSeen or nil }
    if saved then saved.taxiTrip = N.taxiTrip end
    return N.taxiTrip
end
function N._TaxiReset(seen) N.taxiTrip, groundSeen = nil, seen and true or false end   -- (tests)

-------------------------------------------------------------------------------
-- A trip you spent something on stays the trip (0.35.631)
--
-- The arrow said "Quicker: hearthstone to Sun Rock Retreat, then fly to
-- Thunder Bluff" for a turn-in there. You hearthed; Flow planned again from
-- Sun Rock, where Zoram'gar was 40 yards nearer in a straight line, and sent
-- you back to Ashenvale: the hearthstone was spent for nothing. Now, when you
-- use your hearthstone (or take a flight) the arrow suggested for a step, that
-- step stays first until it's done, for up to N.TRIP_HOLD seconds. Picking
-- another step yourself still wins. Both are logged ("[nav] trip: ...").
-------------------------------------------------------------------------------
N.TRIP_HOLD = 7200   -- (0.35.636: two hours; a quicker way is offered meanwhile, BetterRoute.lua)
-- Pure: the step a held trip keeps first, or nil (none, done, or too old).
function N.HeldTrip(trip, present, now)
    if type(trip) ~= "table" or not trip.key or not (present and present[trip.key]) then return nil end
    if not trip.till or now > trip.till then return nil end
    return trip.key
end
-- Holds `key` first: why = "hearthstone" | "flight" | "ride" (26.53.184: carried part of the way, its flight still to take) | ...
function N.Commit(key, why, now)
    if not key then return nil end
    -- (0.35.939: held again for the same step, e.g. a second flight toward it: what it was offered as a
    -- quicker way, and your answer, stay with it. BetterRoute.lua BR.Rec.)
    local was = N.trip or ns.db.nav.trip
    N.trip = { key = key, why = why, at = now, till = now + N.TRIP_HOLD,
        offers = type(was) == "table" and was.key == key and was.offers or nil }
    ns.db.nav.trip = N.trip
    N.planDirty = true
    local g
    for _, x in ipairs(goals) do if x.key == key then g = x break end end
    ns:Log("nav", string.format("trip: %s used for %s: it stays first until it's done", why, g and g.text or key))
    return N.trip
end
-- Your hearthstone: what the arrow suggested it for when the cast began.
local hearthFor
ns:On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo and A.SpellInfo(A.Safe(spellID) or 0)
    if name ~= "Hearthstone" then return end
    hearthFor = (N.jump and N.jump.kind == "hearth") and N.jumpFor or nil
    ns:Log("nav", string.format("trip: hearthstone cast begun%s", hearthFor and (" (the arrow suggested it for " .. hearthFor .. ")") or " (not suggested by the arrow)"))
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo and A.SpellInfo(A.Safe(spellID) or 0)
    if name ~= "Hearthstone" then return end
    if hearthFor then N.Commit(hearthFor, "hearthstone", time()) end
    hearthFor = nil
end)
-- A flight the arrow led you to: held the same way (called when a flight begins).
-- (0.35.807: or the flight step the route had you walk to, FlightStep.lua.)
-- (26.53.184: or someone who carries you, N.ride; and a flight to where the real one begins is on the way: FS.Leg.)
function N.FlightBegun()
    local FSt = ns.flightStep
    local to = N.taxiTrip and N.taxiTrip.to or nil
    if N.fly and N.flyFor then
        -- (0.35.909) Not when the flight goes somewhere else than the one the arrow led you to.
        local leg = FSt.Leg(N.fly, to, nil, FSt.Where)
        if leg == "elsewhere" then FSt.LetGo(N.flyFor, to, N.fly.to, "the arrow")
        else N.Commit(N.flyFor, leg == "start" and "ride" or "flight", time()) end
    elseif not FSt.Begun() and N.ride and N.rideFor and FSt.SamePlace(N.ride.toName, to, FSt.Where) then
        N.Commit(N.rideFor, "ride", time())
    end
end
-- (0.35.880) Pure: has this flight just begun (call N.FlightBegun once)? trip: N.taxiTrip; onTaxi: in the
-- air now. A flight taken at a flight map has its trip made by the TakeTaxiNode hook before you leave the
-- ground, so "a trip that wasn't there a moment ago" never held for one: no flight from a flight master
-- ever kept its step (the snapshot of 10 Dec: Crossroads to Zoram'gar for Blackfathom Deeps, and in the
-- air the route turned to a turn-in back at Crossroads; no "trip:" line all session). The trip is marked
-- once it has begun (trip.begun, kept with it through a /reload).
function N.TripBegins(trip, onTaxi)
    return (onTaxi and type(trip) == "table" and not trip.partial and not trip.begun) and true or false
end

-- Pure: the words for a change of first step. old/new: { key, text, yards }.
function N.FirstWords(old, new, held)
    local function one(s) return string.format("%s (%d yd)", tostring(s.text or s.key), math.floor((s.yards or 0) + 0.5)) end
    return string.format("first step now %s, was %s%s", one(new), old and one(old) or "nothing", held and (" (held: " .. held .. ")") or "")
end
-- (0.35.927) Why a step is held first now, or nil (it's first only because it's the shortest): the trip
-- your hearthstone, a flight or a crossing was used for, arrived, your own pick, frozen at the flight
-- master, or what N:Options last put first (a flight step, settling, urgent). Saved at logout with the
-- step (LoginPromise.lua).
function N.HeldWhy(key)
    if not key then return nil end
    if N.trip and N.trip.key == key then return N.trip.why or "trip" end
    local RW, RS = ns.routeWatch, ns.routeSettle
    if RW and RW.held == key then return "arrived" end
    if ns.picks.Is(key) then return "you picked it" end
    if RS and RS.frozen and RS.frozen.key == key then return "frozen" end
    if RW and RW.forced and RW.forced.key == key then return RW.forced.by end
    return nil
end
local lastFirst
-- Logs the plan's first step when it changes, with how far each is from you (straight yards).
function N.NoteFirst(result, p)
    local s = result[1]
    if not (s and s.goal and s.point and s.point.wx and p and p.wx) then return end   -- (0.35.938: a step with no spot has no yards)
    if lastFirst and lastFirst.key == s.goal.key then return end
    local now = { key = s.goal.key, text = s.goal.text, yards = dist(p.wx, p.wy, s.point.wx, s.point.wy),
                  -- (0.35.852: where it is, and the step a travel step leads to, for a broken promise below)
                  cont = s.point.cont, wx = s.point.wx, wy = s.point.wy, leads = ns.planner and ns.planner.LeadsTo(s.goal) or nil,
                  spots = type(s.goal.points) == "table" and #s.goal.points or nil }   -- (0.35.863: RouteWatch's record)
    local old
    if lastFirst then
        old = { key = lastFirst.key, text = lastFirst.text }
        for _, r in ipairs(result) do
            if r.goal and r.goal.key == lastFirst.key and r.point and r.point.wx then
                old.yards = dist(p.wx, p.wy, r.point.wx, r.point.wy)
                -- (0.35.775) For RouteWatch's broken promises: still on the route, waiting behind your zones,
                -- and how far the new first step is from it (is the new one on the way?).
                old.onRoute, old.away = true, r.goal.awayZone
                if r.point.cont == s.point.cont then old.newToOld = dist(s.point.wx, s.point.wy, r.point.wx, r.point.wy) end
                break
            end
        end
        -- (0.35.852) A flight or zeppelin step that left the route while the step it led to is still on it:
        -- you walked to the flight master for that step, and the route turned away. Its promise is that step's.
        -- (Still on the route or not, a step by the flight master isn't "on the way" to the flight: old.travel.)
        if lastFirst.leads then old.travel, old.leads = true, lastFirst.leads end
        if not old.onRoute and lastFirst.leads then
            for _, r in ipairs(result) do
                if r.goal and r.goal.key == lastFirst.leads then
                    old.onRoute = true
                    if lastFirst.wx and lastFirst.cont == p.cont then
                        old.yards = dist(p.wx, p.wy, lastFirst.wx, lastFirst.wy)
                        if s.point.cont == lastFirst.cont then old.newToOld = dist(s.point.wx, s.point.wy, lastFirst.wx, lastFirst.wy) end
                    end
                    break
                end
            end
        end
        -- (26.53.299) Still to do, but a hold took it (a death there, its elites, its level): a broken promise of its own kind.
        if not old.onRoute then
            for _, g in ipairs(N.blockedGoals or {}) do
                if g.key == lastFirst.key and g.heldAt then
                    old.held = { why = g.heldWhy, words = g.heldTo or g.blockedBy }
                    if lastFirst.wx and lastFirst.cont == p.cont then old.yards = dist(p.wx, p.wy, lastFirst.wx, lastFirst.wy) end
                    break
                end
            end
        end
        old.yards = old.yards or -1
    end
    local held = N.trip and N.trip.key == s.goal.key and N.trip.why or nil
    local RW = ns.routeWatch
    if not held and RW and RW.held == s.goal.key then held = "arrived" end
    if not held and ns.picks.Is(s.goal.key) then held = "you picked it" end
    ns:Log("nav", N.FirstWords(old, now, held))
    pcall(ns.routeReady.NoteFirst, s.goal, #result)
    pcall(ns.dungeonFirst.Led, s.goal)
    -- (0.35.704) Every change kept for the diagnostics, flips back and forth noted (RouteWatch.lua).
    if old and not old.onRoute then old.gone = true end   -- (0.35.938: done, or no longer a step: coming back from it is no flip)
    if RW then pcall(RW.Changed, old, now, #result, held) end
    lastFirst = now
end

-- On a flight you can't steer, so the arrow's two lines are the flight's.
--   to: where it lands (nil: Flow doesn't know); left: seconds to landing
--   (nil: not learned yet); nextText: your next step
function N.FlightWords(to, left, nextText)
    local title = to and ("Flying to " .. to) or "On a flight"
    local sub = left and ("landing in " .. N.FormatSeconds(left)) or "landing time not known yet"
    if nextText and nextText ~= "" then sub = sub .. ", then: " .. nextText end
    return title, sub
end

-- Landed: remember how long it took, and learn how fast flights go.
function N.Landed(trip, elapsed)
    if not (trip and trip.to and not trip.partial and elapsed and elapsed > 5) then return end
    local a, b = ns.db.flights[trip.from], ns.db.flights[trip.to]
    local guess = (a and b and a.cont == b.cont) and (N.FlightYards(trip.from, trip.to) / (ns.db.flightRate or N.FLIGHT_RATE) + N.FLIGHT_OVERHEAD) or nil
    if not N.FlightTimeFits(elapsed, guess) then
        ns:Log("nav", string.format("flight %s to %s: %d s isn't a flight (about %d s expected), not kept", tostring(trip.from), tostring(trip.to),
            math.floor(elapsed), math.floor(guess or 0)))
        return
    end
    ns.db.flightTimes[trip.from .. ">" .. trip.to] = math.floor(elapsed + 0.5)
    if ns.flightNet and ns.flightNet.Landed then ns.flightNet.Landed(trip.from, trip.to, elapsed) end   -- (0.35.958: one connection against a straight flight)
    N.flightGen = (N.flightGen or 0) + 1   -- (0.35.773: the groups of joined flight paths are worked out again, N.FlightJoined)
    if a and b and a.cont == b.cont and elapsed > N.FLIGHT_OVERHEAD then
        local rate = N.FlightYards(trip.from, trip.to) / (elapsed - N.FLIGHT_OVERHEAD)
        if rate > 5 and rate < 100 then
            ns.db.flightRate = ns.db.flightRate and (ns.db.flightRate * 0.7 + rate * 0.3) or rate
        end
    end
end
ns:On("PLAYER_CONTROL_GAINED", function()
    local trip = N.taxiTrip
    if trip and not ns.going.Flight() then
        N.taxiTrip = nil
        if ns.db and ns.db.nav then ns.db.nav.taxiTrip = nil end
        N.Landed(trip, GetTime() - trip.start)
    end
end)

-- The arrow's words while you're on a flight (title, sub), or nil on the ground.
function N.FlightNow(nextText)
    local trip = N.taxiTrip
    if not (trip and ns.going.Flight()) then return nil end
    local left = N.TaxiLeft()
    return N.FlightWords(trip.to, left, nextText)
end

-- On a flight: seconds until you land, and where.
function N.TaxiLeft()
    local trip = N.taxiTrip
    if not (trip and ns.going.Flight()) then return nil end
    if not trip.to then return nil end
    local total = N.FlightSeconds(trip.from, trip.to)
    if not total then return nil, trip.to end
    return math.max(1, total - (GetTime() - trip.start)), trip.to
end

-- The walk to a step crosses into another zone: yards to that zone's edge
-- along the arrow's line, and the zone's map (nil: it stays in this zone).
-- at(yd) -> the zone at that distance along the line.
function N.FirstChange(len, at, step)
    step = step or 50
    local z0 = at(0)
    local lo, hi
    local d = step
    while d < len + step do
        local dd = math.min(d, len)
        local z = at(dd)
        if z and z ~= z0 then lo, hi = dd - step, dd break end
        lo = dd
        d = d + step
    end
    if not hi then return nil end
    lo = math.max(0, lo)
    for _ = 1, 6 do
        local mid = (lo + hi) / 2
        local z = at(mid)
        if z and z ~= z0 then hi = mid else lo = mid end
    end
    return hi, at(hi)
end

-- The continent's map above a zone's map.
local function continentMap(map)
    local want = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2
    local m = map
    for _ = 1, 6 do
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
        if not info then return nil end
        if info.mapType == want then return m end
        if not info.parentMapID or info.parentMapID == 0 then return nil end
        m = info.parentMapID
    end
end

-- The zone under a world spot on a continent.
local function zoneAtWorld(cont, contMap, wx, wy)
    if not (C_Map.GetMapPosFromWorldPos and C_Map.GetMapInfoAtPosition) then return nil end
    local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(wx, wy), contMap)
    if not (ok and pos) then return nil end
    local x, y = pos:GetXY()
    if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
    local info = C_Map.GetMapInfoAtPosition(contMap, x, y)
    return info and N.ZoneOf(info.mapID)
end

-- (26.51.25) The zone under a spot Flow has only world yards for (a cooking fire found before fires kept
-- their map), and the spot on that zone's map: zone, x, y; nil when it can't tell. near: a map on the
-- same continent (yours, or the other end of a walk), for the continent's map. Kept per 5 yards: the
-- walk is weighed several times a second.
local spotMaps, spotMapsN = {}, 0
N.SPOT_MAPS = 500
function N.SpotMap(cont, wx, wy, near)
    if not (cont and wx and wy and near and CreateVector2D and C_Map and C_Map.GetMapPosFromWorldPos) then return nil end
    local key = string.format("%s:%d:%d", tostring(cont), math.floor(wx / 5), math.floor(wy / 5))
    local hit = spotMaps[key]
    if hit == nil then
        hit = false
        local contMap = continentMap(near)
        local zone = contMap and zoneAtWorld(cont, contMap, wx, wy)
        if zone then
            local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(wx, wy), zone)
            if ok and pos then
                local x, y = pos:GetXY()
                hit = { zone, x, y }
            end
        end
        if spotMapsN >= N.SPOT_MAPS then spotMaps, spotMapsN = {}, 0 end
        spotMaps[key], spotMapsN = hit, spotMapsN + 1
    end
    if hit then return hit[1], hit[2], hit[3] end
    return nil
end

-- Yards to the next zone on the way to a step in another zone, and its
-- name. Worked out again only after you've moved a bit, one answer kept per
-- step (a single shared one missed every time with two steps in other
-- zones: ~100 zone lookups a call, several calls a second).
local borderCache = setmetatable({}, { __mode = "k" })
function N.NextZone(p, pt)
    if not (p and pt and pt.wx and p.cont == pt.cont) then return nil end
    local zone, goal = N.ZoneOf(p.map), N.ZoneOf(pt.map)
    if not (zone and goal) or zone == goal then return nil end
    local c = borderCache[pt] or {}
    if c.wx and dist(c.wx, c.wy, p.wx, p.wy) < 20 then return c.yd, c.name end
    local contMap = continentMap(p.map)
    local yd, z
    if contMap then
        local len = dist(p.wx, p.wy, pt.wx, pt.wy)
        local ux, uy = (pt.wx - p.wx) / len, (pt.wy - p.wy) / len
        yd, z = N.FirstChange(math.min(len, 5000), function(d)
            return zoneAtWorld(p.cont, contMap, p.wx + ux * d, p.wy + uy * d)
        end)
    end
    c = { wx = p.wx, wy = p.wy, yd = yd, name = z and zoneName(z) }
    borderCache[pt] = c
    return yd, c.name
end

-- The time part of a step's distance line (with a space in front, or ""):
--   on a flight: "~1m 10s (landing at Sentinel Hill in ~50s)"
--   quicker by air: "~2m 10s by air"
--   on foot: "~3m 40s", and, for a step in another zone, "(Westfall in ~40s)".
-- (Each step's text is kept a second: the arrow, its drawer and the
-- profession arrow ask ten times a second each.)
local travelCache = setmetatable({}, { __mode = "k" })
-- (0.35.709) "It doesn't tell me where to fly!?" At Tal, Thunder Bluff's wind rider master, the arrow said
-- "2188 yd ~3m 29s by air" and nothing more: on the way there it says "to the flight master: fly ... to
-- ...", but standing at the flight master that leg is done and the plain line took over, whose "by air"
-- never named the flight. Now it does; at the flight master it says to talk to them.
N.AT_MASTER = 40   -- yards: this near the flight master you fly from, you're at them
-- Pure: the words for a step quicker by air. air: { sec, from, to }; at: you're at the flight master.
function N.AirWords(air, at)
    local t = " " .. N.FormatSeconds(air.sec or 0) .. " by air"
    if not air.to then return t end
    if at then return t .. string.format(": talk to the flight master, fly to %s", tostring(air.to)) end
    return t .. string.format(" (fly %s to %s)", tostring(air.from or "?"), tostring(air.to))
end
function N.TravelText(p, pt, yd)
    local now = GetTime()
    local c = pt and travelCache[pt]
    if c and now - c.at < 1 then return c.text end
    local text = N.TravelTextNow(p, pt, yd)
    if pt then travelCache[pt] = { at = now, text = text } end
    return text
end
function N.TravelTextNow(p, pt, yd)
    local speed = N.TravelSpeed()
    local left, landing = N.TaxiLeft()
    if landing then
        local node = ns.db.flights[landing]
        local walk = (node and pt and pt.wx and node.cont == pt.cont) and dist(node.wx, node.wy, pt.wx, pt.wy) / speed or 0
        if not left then return string.format(" (flying to %s)", landing) end
        return string.format(" %s (landing at %s in %s)", N.FormatSeconds(left + walk), landing, N.FormatSeconds(left))
    end
    local air = N.AirRoute(p, pt, yd)
    if air then
        local node = ns.db.flights and ns.db.flights[air.from]
        local at = node and p and node.cont == p.cont and node.wx and dist(p.wx, p.wy, node.wx, node.wy) <= N.AT_MASTER
        return N.AirWords(air, at)
    end
    local out = N.TravelSuffix(yd, speed)
    local okZ, zyd, zname = pcall(N.NextZone, p, pt)
    if okZ and zyd and zname and zyd < (yd or 0) then
        out = out .. string.format(" (%s in %s)", zname, N.FormatTravel(zyd, speed))
    end
    return out
end

local function isQuestStop(key)
    return key:find("^%d+:") ~= nil or key:find("^pickup:") ~= nil or key:find("^help:") ~= nil
end
-- Pure: a quest step you can do at your level now: not 3 or more levels above you, not one worth little
-- (far below you), not optional. What holds you in your zones (N.AreaSplit), and what keeps a picked zone
-- working rather than done for now (N.ZoneFilter's now, N.ZoneWork: 26.51.21).
function N.StepAtLevel(g)
    if type(g) ~= "table" or type(g.key) ~= "string" or not isQuestStop(g.key) then return false end
    if g.finished then return not g.optional end   -- (26.52.13: handing it in is worth it at any level)
    local tooHigh = (g.levelsAbove or 0) >= 3
    local tooLow = g.share ~= nil and g.share < 1
    return not (tooHigh or tooLow or g.optional)
end

-- Pure: a step that never waits for "this zone first" or "your zones first":
-- a profession's next tier (its trainer, or the book: "train:First Aid").
-- 0.35.495: "I'm going to start collecting all of this silk and I still can't
-- do anything with it ... that's not showing up here, and I do have
-- professions enabled." The book's seller is in a zone that wasn't ticked,
-- so the step waited behind every quest of the ticked zones.
-- 0.35.523: and a flight path. "I just ran out into Desolace and got over to
-- Shadowprey Village. It should be telling me to learn the flight path here,
-- and it is not." Desolace wasn't one of the picked zones, so Thalon, 244
-- yards away, waited behind every quest of seven zones (21st of 22). A flight
-- path is one word with its flight master and shortens every trip after; it's
-- planned by distance like any step instead.
-- (0.35.769) "I still don't see the dot at Grom'gol": the zeppelin's step was on the route, 11th, after
-- the Silverpine and Alterac steps it's the way to, while the arrow already led to the tower. To the
-- planner it was one more spot: the ride itself it already counted in every trip north. So a step can say
-- it comes first: goal.before = the key of the step it's for, which then waits for it (its deps get this
-- step's key, in a new table: a source may keep its goals between gatherings).
-- Pure: list: the route's steps. -> how many steps now wait for another
function N.ApplyBefore(list)
    local byKey, n = {}, 0
    for _, g in ipairs(list or {}) do if type(g) == "table" and g.key then byKey[g.key] = g end end
    for _, g in ipairs(list or {}) do
        local t = type(g) == "table" and g.before and byKey[g.before]
        if t and t ~= g then
            local deps, has = {}, false
            for _, d in ipairs(t.deps or {}) do deps[#deps + 1] = d; if d == g.key then has = true end end
            if not has then deps[#deps + 1] = g.key end
            t.deps = deps
            n = n + 1
        end
    end
    return n
end

function N.NeverWaits(key)
    if type(key) ~= "string" then return false end
    if key:find("^flightpath:") or key:find("^tour:") then return true end   -- (26.53.9: a trip there and back: RoundTrip.lua)
    if key:find("^fly:") then return true end   -- (0.35.807: the walk to a flight you take, FlightStep.lua)
    return ns.trainStop.Key(key) and key ~= "train:class"
end

-- Which steps hold you in `zone` (here) and which wait (away); nil, nil when
-- there's nothing to hold you or nowhere else to go. zone: one zone, or a set
-- of them ({ [zone] = true }: the zones you ticked, "Finish the selected
-- zones first").
-- (0.35.774) current: the zone you stand in, when `zone` is your ticked zones. "If it's my quest, things
-- I'm on, things I'm doing, then we do want to show those ... even if this zone isn't selected ... When
-- we turn off the area, that means, look, don't go accepting quests ... But we want to do everything
-- else: get the flight masters, turn in our quests, buy any quest items, empty bags, vendor, repair."
-- At the Undercity's zeppelin tower, a hand-in in the Undercity waited behind eight zones in Kalimdor.
-- So in the zone you're in, your own quests' steps (not a quest to pick up) count as your zones', and
-- any other step there (an errand, a vendor, the bank) doesn't wait.
function N.AreaSplit(list, zone, p, zoneOf, current)
    local here, away, byKey = {}, {}, {}
    local function inSet(z)
        if type(zone) == "table" then return z ~= nil and zone[z] == true end
        return z == zone
    end
    for _, g in ipairs(list) do
        byKey[g.key] = g
        local inZone, inCurrent, nearest = false, false, nil
        local thisSide = false   -- (a place on your continent, or none known)
        for _, pt in ipairs(g.points or {}) do
            local z = pt.map and zoneOf(pt.map)
            if z and inSet(z) then inZone = true end
            if current and z == current then inCurrent = true end
            if not (p and p.cont ~= nil and pt.cont ~= nil and pt.cont ~= p.cont) then thisSide = true end
            if p and pt.wx and pt.cont == p.cont then
                local d = dist(p.wx, p.wy, pt.wx, pt.wy)
                if not nearest or d < nearest then nearest = d end
            end
        end
        -- (0.35.812) A step in one of your zones across the sea (Thundering Hearts in the Undercity, from
        -- Thunder Bluff) can't be done from here: it waits for its crossing (Crossings.lua), so it doesn't
        -- hold you here. Counted here, the zones check said WRONG whenever the crossing was on the route.
        if inZone and not thisSide then inZone = false end
        local pickup = type(g.key) == "string" and g.key:find("^pickup:") ~= nil
        if inZone or (inCurrent and isQuestStop(g.key) and not pickup) then
            if N.StepAtLevel(g) then here[g.key] = true end
        elseif g.points and #g.points > 0 then
            -- (A dungeon run you put on your route: its steps are planned with the
            -- rest wherever they are, never left behind your zones unseen.)
            -- (0.35.774: nor a step in the zone you're in that isn't a quest to pick up.)
            if not ((nearest and nearest < BRIEF) or g.milestone or N.NeverWaits(g.key) or g.provider == "dungeon"
                    or (inCurrent and not pickup)) then away[g.key] = true end
        end
    end
    local changed = true
    while changed do
        changed = false
        for key in pairs(here) do
            for _, dep in ipairs(byKey[key].deps or {}) do
                if away[dep] then here[key] = nil; away[key] = true; changed = true; break end
            end
        end
    end
    if not (next(here) and next(away)) then return nil, nil end
    return here, away
end

-------------------------------------------------------------------------------
-- Choosing the route. N.selection = { first = goal key, tour = { [key] = true }, queue = { entry, ... } }
--   first : the step you put first (its ^ in the Flow Router, "Add to my custom route"; N.CustomAdd, below)
--   tour  : the steps that go with it (picking one of the "!" quest pickups puts this
--           hub's other pickups after it: !3 -> what else you put first -> the other pickups
--           -> then the normal plan)
--   queue : everything you put first, the last clicked on top (26.52.101, Picks.lua, which keeps all of this).
--           While there is one the order says Custom route (F.State, Focus.lua).
-- Your own waypoint (Waypoint.lua) is NOT part of the route: see
-- N.WaypointChoice (the arrow follows it in green while it's set).
-------------------------------------------------------------------------------

N.planVersion = 0

-- This hub's business before heading out, like a walkthrough: turn in every
-- finished quest near you, train if you're standing at your trainer (below),
-- then pick up the quests here (nearest first,
-- capped at the free quest log slots; each turn-in frees one). Turn-ins used
-- to be left out, so a hand-in right next to you waited behind every pickup.
local HUB_RADIUS = 250  -- yards
local function ready(g, present)
    for _, dep in ipairs(g.deps or {}) do if present[dep] then return false end end
    return true
end

-- Training is hub business too, but only when you're right at the trainer
-- (in town, N.TRAIN_NEAR yards): Yang stood next to the trainer with
-- training as step 7. Wider (0.35.98's 300 yards) pulled you off the mobs
-- you were killing for a quest. Not when you can't pay for any of it (cost),
-- nor when your trainer, seen at this level, has nothing left to learn (a
-- spell Flow lists that the trainer doesn't have would keep you there).
N.TRAIN_NEAR = 60
-- Anything to learn at your class trainer now? Not seen at this level: yes,
-- as far as Flow knows. Seen: its own list must still show something
-- "available". (0.35.115 skipped training as soon as you'd opened the
-- trainer at your level, bought or not: Yang still had Blessing of Might.)
function N.TrainerHasSomething(tr, level)
    if not (tr and tr.seenAt == level) then return true end
    for _, s in ipairs(tr.services or {}) do
        if s.category == "available" then return true end
    end
    return false
end
-- What a goal is for the hub's business at distance d: "turnin", "pickup",
-- "train" or nil (not this hub's business). nothingToLearn: your class
-- trainer has nothing left for you (N.TrainerHasSomething).
function N.HubBusiness(g, d, present, nothingToLearn, radius)
    if not d then return nil end
    -- (Not while a step it goes after is still on the route: training after
    -- the Bear Form quest, Needs.lua. The town's errands go first and would
    -- otherwise pull it ahead of what it waits for.)
    -- (26.53.42: a profession's price is no reason against it: one you can't pay isn't on the route at all.)
    if ns.trainStop.Key(g.key) then
        if g.key == "train:class" and (g.cost or nothingToLearn) or not ready(g, present) then return nil end
        return d <= N.TRAIN_NEAR and "train" or nil
    end
    if d > (radius or HUB_RADIUS) then return nil end
    if g.key:find(":done$") and ready(g, present) then return "turnin" end
    if (g.provider == "pickups" or (g.provider == "dungeon" and g.key:find("^pickup:"))) and ready(g, present) then   -- (a prepared dungeon run's too)
        return "pickup"
    end
    return nil
end

function N:PickupKeys(radius)
    local p = self:PlayerPos()
    if not p then return nil end
    local present = {}
    for _, g in ipairs(goals) do present[g.key] = true end
    local trained = not N.TrainerHasSomething(ns.db.trainer, UnitLevel("player"))
    local near, turnins, nTurnins = {}, {}, 0
    for _, g in ipairs(goals) do
        -- (Distances only for what can be hub business: some goals have many spawn points.)
        if g.provider == "pickups" or g.provider == "dungeon" or g.key:find(":done$") or ns.trainStop.Key(g.key) then
            local _, d = nearestPoint(g, p)
            local kind = N.HubBusiness(g, d, present, trained, radius)
            -- Turn-ins and training take no quest log slot; each turn-in frees one.
            if kind == "turnin" or kind == "train" then turnins[#turnins + 1] = { key = g.key, d = d } end
            if kind == "turnin" then nTurnins = nTurnins + 1 end
            if kind == "pickup" then near[#near + 1] = { key = g.key, d = d } end
        end
    end
    table.sort(near, function(a, b) return a.d < b.d end)
    local free = (ns.quests.FreeSlots and ns.quests:FreeSlots() or 20) + nTurnins
    local t, any = {}, false
    for _, e in ipairs(turnins) do t[e.key] = true; any = true end
    for i = 1, math.min(#near, free) do t[near[i].key] = true; any = true end
    return any and t or nil
end

-- Your custom route becomes this step's quest line, or gets it added (Focus.lua's part), and it goes first. A click
-- that leaves your route as it is under it goes through N.CustomAdd, which sets N.addFirst (26.52.101).
function N:Select(key)
    -- On a shared party route, choosing edits the shared route instead:
    -- a shared step moves to the front; anything else is added at the front.
    if key and ns.party and ns.party:Following() then
        local id = key:match("^party:(.+)$")
        if id then
            ns.party:MoveFirst(id)
        else
            for _, g in ipairs(goals) do
                if g.key == key then ns.party:AddGoal(g) break end
            end
        end
        return
    end
    if key and N.addFirst then
        local text
        for _, g in ipairs(goals) do if g.key == key then text = g.text or g.title break end end
        ns.picks.Lead({ key = key, title = text or N.addFirst })
        return true
    end
    -- (26.52.3) In professions mode a step of its route just goes first: your custom route waits as it is.
    if ns.profFocus and ns.profFocus.TakePick(self, key) then return true end
    if ns.routeMode.Ask("pick", self, key, N.addingCustom) then return true end   -- (26.52.51)
    -- Picking a step: Custom route (orange). Clearing it: back to optimised
    -- (your last objective).
    if key then
        ns.picks.Put({ key = key })
        ns.db.nav.sorter = "custom"
    else
        ns.picks.Undo("your picks cleared")
    end
    if key then ns.focus.UpdateBar()
    elseif ns.db.nav.sorter == "custom" or ns.db.nav.sorter == "selected" then
        ns.db.nav.sorter = ns.xpValue and ns.xpValue:Base() or "distance"
    end
    ns.theme:UpdateRoute()
    N.ByHand()
    pinnedKey = nil
    ns.routeMode.Update()   -- (the order is what it is now only here: the three in the Flow Router are marked by it)
end

function N:ClearSelection() self:Select(nil) end

function N.Unpin() pinnedKey = nil end
function N.CtrlHeld() return ns.hands.Ctrl() end
-------------------------------------------------------------------------------
-- "Do this first", "Add to my custom route" and the ^ in the Flow Router: one action, one way everywhere (26.52.101)
--
-- "Clicking on the chevron, I think it's the same exact action. ... Just making that behave just like the tooltip
-- button does, I think, is the mission." Every entry that changes your route by hand (the ^, a step's menu on the map,
-- in the Flow Router and the Flow Tracker, the step card, Flow Improvements' links, a dungeon's menu, Flow Quest Line)
-- reads its words from N.CustomAddLabel and does its click through N.CustomAdd:
--   a click       with no custom route "Do this first": it goes to the top, what's on your route stays after it, and that
--                 is a custom route from then on (Picks.lua). With one, or with Flow Planner open, "Add to my custom route":
--                 it joins it where it's the least way round (26.53.265), nothing goes. The ^, and the menu of a step that's
--                 on your route already, put it first then too.
--   Ctrl held     "Only this quest" (its quest line, this dungeon, go here): it's your whole route, and what was waits behind
--                 it until it's done or you press x back (OnlyQuest.lua). The same as the entry of that name.
-- "If you don't have any custom route, then that menu option should say do this first. ... If the user already has a custom
-- route, then add to my custom route makes sense. We don't want to clear it." "We need to use the user terminology." (26.53.214;
-- until then Ctrl was "Set as my custom route (clears it first)", and threw the one you had away.)
-- In a route mode (Auto, professions mode) a click puts it first within the mode.
-- The words change as Ctrl goes down and up (a menu's entries through their refresh, Menu.lua; a button through
-- N.OnCtrl), and every tooltip names both.
-------------------------------------------------------------------------------
-- The words of each kind of thing: what Ctrl makes of it, with no custom route, and beside one.
N.ADD_WORDS = {
    quest = { "Only this quest", "Do this first", "Add to my custom route" },
    step = { "Only go here", "Do this first", "Add to my custom route" },
    line = { "Only its quest line", "Do its quest line first", "Add its quest line to my custom route" },
    chain = { "Only this quest line", "Do this quest line first", "Add this quest line to my custom route" },   -- (in Flow Quest Line)
    dungeon = { "Only this dungeon", "Do this dungeon first", "Add this dungeon to my custom route" },
}
-- (26.53.265) "Do this first" and "Add to my custom route" are two things on a route you've changed yourself: the first is for what's on
-- it already (and the ^ always), the second for what isn't: it goes where it's the least way round, and nothing makes way for it.
function N.OnRoute(key)
    for _, s in ipairs(N.plan or {}) do if s.goal and s.goal.key == key then return true end end
    return false
end
-- What kind a step is, for those words.
function N.AddKind(g) return g ~= nil and ns.takeStep.About(g) ~= nil and "quest" or "step" end
-- The ^ of a step, clicked. clear: Ctrl was held; text: the step's words. -> your custom route's kind now (F.State), nil: no step
function N:PutFirst(key, clear, text)
    if type(key) ~= "string" then return nil end
    local step = { key = key, text = text }
    for _, g in ipairs(goals) do if g.key == key then step = g break end end
    N.CustomAdd(clear, N.StepAdder(step, not text), text or "the Flow Router's ^", true)
    return ns.focus.State()
end
-- Does a click only add it? top: this entry puts it first on a route you've changed too. (Flow Planner open: you're building one.)
local function onlyAdds(top)
    local state = ns.focus.State()
    return not top and (state == "first" or state == nil and ns.planView.Open())
end
-- An entry's words. ctrl: Ctrl is held; kind: N.ADD_WORDS' (nil: a quest); top: as above
function N.CustomAddLabel(ctrl, kind, top)
    local w = N.ADD_WORDS[kind or "quest"]
    return ctrl and w[1] or (ns.focus.State() == "lines" or onlyAdds(top)) and w[3] or w[2]
end
-- The tooltip: what the entry adds (a sentence, or nil), then what a click does now. beside: a click adds
-- it to a custom route of picked lines without putting it first.
N.CLICK_ADDS = "Click: it goes to the top, and everything on your route stays after it."
N.CLICK_JOINS = "Click: it joins what's on your custom route, and goes first."
N.CLICK_BESIDE = "Click: it joins what's on your custom route."
N.CLICK_FREE = "Click: it joins your route where it's the least way round."
N.CLICK_ONLY = "Click: it's your whole route. Everything else waits, and is back when it's done or you press x back under the Flow Tracker."
N.CTRL_ONLY = "With Ctrl: only this."
function N.CustomAddTip(says, beside, ctrl, top)
    local lines = ns.focus.State() == "lines"
    return (says and (tostring(says) .. " ") or "")
        .. (ctrl and N.CLICK_ONLY or (lines and (beside and N.CLICK_BESIDE or N.CLICK_JOINS) or onlyAdds(top) and N.CLICK_FREE or N.CLICK_ADDS) .. " " .. N.CTRL_ONLY)
end
-- The click of every such entry. only: Ctrl was held (it's your whole route, OnlyQuest.lua); add(only): a function that
-- adds this (and says so in chat, but for only: that's said for it); why: for the custom route's log. -> what add returned.
-- top: it goes first, also on a route you've changed already.
function N.CustomAdd(only, add, why, top)
    if type(add) ~= "function" then return nil end
    if only then return (ns.onlyQuest.Only(function() return add(true) end)) end
    local following = ns.party and ns.party.Following and ns.party:Following()
    -- (26.52.101) A click leaves your route under it, unless it's a custom route of picked lines: then it joins them.
    local wasFirst, wasAdding, wasFree = N.addFirst, N.addingCustom, N.addFree
    N.addFree = not following and onlyAdds(top) or nil
    N.addFirst = not following and ns.focus.State() ~= "lines" and tostring(why or "a step") or nil
    N.addingCustom = not N.addFirst or nil   -- (a route mode tells this from a step picked to go first)
    local lines, mode = #ns.focus.Lines(), ns.routeMode.On()
    local ok, res = pcall(add, false)
    N.addFirst, N.addingCustom, N.addFree = wasFirst, wasAdding, wasFree
    if not ok then error(res, 0) end
    if mode and not mode.custom and #ns.focus.Lines() > lines then
        if mode.customAdded then ns.routeMode.Ask("customAdded")   -- (26.52.85: Auto lets your custom route lead)
        else ns:Print("It waits until " .. tostring(mode.word) .. " ends, or you pause it.") end
    end
    return res
end
-- What the click did, for the chat. title: what was added.
function N.AddedWords(title)
    if ns.focus.State() == "lines" then return "Custom route: " .. tostring(title) .. " added." end
    if N.addFree then return "Custom route: " .. tostring(title) .. " added, where it's the least way round." end
    return "Custom route: " .. tostring(title) .. " first, then the rest of " .. N.OrderWords() .. "."
end
-- A step only added to the route you're on: its quest, or the step.
function N.AddFree(g, quiet)
    local title = ns.focus.AddStep(g)
    if not quiet then ns:Print(title and N.AddedWords(title) or tostring(g.text or g.title or g.key) .. " is on your custom route already.") end
    return title
end
-- A step added the way every entry for a step does: it goes first, on a custom route of lines with its quest
-- (N:Select, Focus.lua); a step across the sea leads with its zeppelin or boat (Crossings.lua). quiet: no chat line.
function N.CustomStep(g, quiet)
    if not (g and g.key) then return nil end
    if ns.crossings and ns.crossings.CanLead and ns.crossings.CanLead(g) then return ns.crossings.Lead(g) end
    if N.addFree then return N.AddFree(g, quiet) end
    local first = N.addFirst
    if first then N.addFirst = g.text or g.title or first end   -- (its words, for one that isn't on the route yet)
    local res = N:Select(g.key)
    -- (A crossing picked for no step beyond it: it's the line itself.)
    if not first and g.key:find("^cross:") and ns.focus.Custom() and #ns.focus.Lines() == 0 then ns.focus.AddKey(g.key, g.text or g.title) end
    if not quiet and (first or ns.focus.State() == "lines" and not (ns.party and ns.party:Following())) then ns:Print(N.AddedWords(g.text or g.title or g.key)) end
    if g.canPick or g.key:find("^rare:") then N.RequestCollect("a held step you picked") end   -- (26.52.127: it was off the route; picked, it's on it)
    return res
end
-- What N.CustomAdd calls for a step: the step put there, or with Ctrl what it stands for (its quest) alone.
function N.StepAdder(g, quiet)
    return function(only)
        if only then return ns.focus.AddStep(g) end
        return N.CustomStep(g, quiet)
    end
end
-- A menu entry for it. opts: add (function), kind (N.ADD_WORDS), says (the tooltip's first sentence), ctrlSays (with Ctrl
-- held, its last: what that does besides), beside (N.CustomAddTip), disabled, why, top (fn() -> does it go first on a route you've changed too?).
-- Its words and tooltip follow Ctrl while the menu is open (refresh; Menu.lua redraws on MODIFIER_STATE_CHANGED).
function N.CustomAddItem(opts)
    local it = { disabled = opts.disabled, customAdd = true }
    it.refresh = function(row, ctrl)
        if ctrl == nil then ctrl = N.CtrlHeld() end
        local top = opts.top and opts.top()
        row.text = N.CustomAddLabel(ctrl, opts.kind, top)
        row.tip = N.CustomAddTip(opts.says, opts.beside, ctrl, top) .. (ctrl and opts.ctrlSays and (" " .. opts.ctrlSays) or "")
    end
    it.refresh(it)
    it.func = function() return N.CustomAdd(N.CtrlHeld(), opts.add, opts.why, opts.top and opts.top()) end
    return it
end
-- The step menus' entry (the map's pins and areas, the Flow Router's and the Flow Tracker's rows); for a step that's on your
-- custom route already it takes it off (Focus.lua F.OffItem), but for Ctrl.
-- disabled: it can't go on the route now. (26.52.127) One held because it's hard alone can: your call (goal.canPick, EliteAreas.lua).
-- adder: what a click adds (nil: the step)
function N.CustomStepItem(g, disabled, adder)
    if g.canPick then disabled = false end
    local it = N.CustomAddItem({ kind = N.AddKind(g), disabled = disabled, why = g.text or g.title or g.key, add = adder or N.StepAdder(g), top = function() return N.OnRoute(g.key) end })
    local words, add = it.refresh, it.func
    it.refresh = function(row, ctrl)
        if ctrl == nil then ctrl = N.CtrlHeld() end
        words(row, ctrl)
        row.disabled, row.off = disabled and not ctrl, nil
        local off = not ctrl and ns.focus.OffItem(g) or nil
        if off then row.text, row.tip, row.disabled, row.off = off.text, off.tip .. " " .. N.CTRL_ONLY, false, off.func end
    end
    it.refresh(it)
    it.func = function()
        local off = not N.CtrlHeld() and ns.focus.OffItem(g) or nil
        if off then return off.func() end
        return add()
    end
    return it
end
-- The same as one line or link that goes with a step (the professions' drawer, the step card), read again at each show, click
-- and press of Ctrl (ctrl: nil asks). -> { text, tip, func, disabled, off }
function N.CustomLink(g, ctrl)
    local it = N.CustomStepItem(g, N.CantPick(g))
    it.refresh(it, ctrl)
    return it
end
-- A step that waits for something can't go on the route, but its zeppelin or boat can (Crossings.lua).
function N.CantPick(g) return g ~= nil and g.blockedBy ~= nil and not ns.crossings.CanLead(g) end
-- Buttons whose words follow Ctrl (the step card's link, Flow Quest Line's button, Flow Improvements'
-- tooltip): fn(ctrl) runs whenever Ctrl goes down or up. A failing one is left out.
N.ctrlWatch = N.ctrlWatch or {}
function N.OnCtrl(fn) if type(fn) == "function" then N.ctrlWatch[#N.ctrlWatch + 1] = fn end end
function N.CtrlChanged(ctrl)
    if ctrl == nil then ctrl = N.CtrlHeld() end
    for _, fn in ipairs(N.ctrlWatch) do pcall(fn, ctrl) end
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if type(key) == "string" and key:find("CTRL") then N.CtrlChanged() end
end)

-- Your usual order's name ("Shortest"), or the mode's that leads ("Auto").
function N.OrderName()
    local mode = ns.routeMode.On()
    if mode then return tostring(mode.word) end
    if ns.profFocus and ns.profFocus.On() then return "professions mode" end
    local def = ns:Get("routeObjective", ns.xpValue:Base())
    return tostring(def and def.label or ns.xpValue:Base())
end
-- What a step you put first goes before, in words: "your custom route", "your route (Shortest)", "Auto".
function N.OrderWords()
    if ns.focus.Active() then return "your custom route" end
    local name = N.OrderName()
    if ns.routeMode.On() or (ns.profFocus and ns.profFocus.On()) then return name end
    return "your route (" .. name .. ")"
end
-- Pure: is your pick done, so the route carries on without it (Picks.lua PK.Look)? first: the step that
-- leads for it (nil: it's gone), tour: its pickups left, picked: there is a pick, sinceLoad: seconds since the
-- load (not in the first 20: quest data may not be in yet, and the pick would be dropped too early).
function N.PickDone(first, tour, picked, sinceLoad)
    return (not first and not tour and picked and (sinceLoad or 0) > 20) and true or false
end

-- Open what a step is about, without changing the route (tracker clicks,
-- arrow menu): a quest in your log opens in the quest log; anything else
-- opens the world map on that step, highlighted.
local function questLogIndex(id)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then return C_QuestLog.GetLogIndexForQuestID(id) end
    if GetQuestLogIndexByID then
        local i = GetQuestLogIndexByID(id)
        if i and i > 0 then return i end
    end
end

-- One readable tooltip for any step (map pins, map list, tracker, minimap):
--   title (gold) with the step type icon and level
--   WHAT TO DO: the objective or task, large and white
--   quest objectives with progress (done ones green), the quest text (short)
--   details from the step's provider, XP, blocked reason
--   footer hint (grey)
local function questText(id)
    local q = ns.quests.QuestieGet and ns.quests:QuestieGet("GetQuest", id)
    local d = q and (q.Description or q.objectivesText)
    if type(d) == "table" then d = table.concat(d, " ") end
    if type(d) == "string" and d ~= "" then return d end
end

-- Clickable things look clickable: the hand (interact) cursor while hovering
-- anything a click does something for (route rows, map points...).
function N:ClickCursor(on)
    -- (0.35.621: kept with the frame under the mouse, so it goes back even when that frame is hidden
    -- before the mouse leaves it: Core.lua ns.SetFlowCursor.)
    if on then
        local focus
        for _, f in ipairs(ns.UnderMouse()) do if ns.MayRead(f) then focus = f break end end
        if ns.SetFlowCursor and focus then ns.SetFlowCursor(focus, "INTERACT_CURSOR")
        elseif SetCursor then pcall(SetCursor, "INTERACT_CURSOR") end
    elseif ns.ResetFlowCursor then
        ns.ResetFlowCursor()
    elseif ResetCursor then
        ResetCursor()
    end
end

-- Pure: should a tooltip line be wrapped? A bullet ("- ...") and a short
-- line are written as they are, so they stay on one line; a sentence wraps.
N.WRAP_FROM = 60
function N.WrapLine(text)
    if type(text) ~= "string" then return true end
    if text:find("^%- ") then return false end
    return #text > N.WRAP_FROM
end
-- Pure: a footer of several hints ("Click: open it. Right-click: menu.") as
-- one short line each.
function N.FooterLines(footer)
    local out = {}
    for part in tostring(footer or ""):gmatch("[^%.]+%.?") do
        part = part:gsub("^%s+", ""):gsub("%s+$", "")
        -- (A closing bracket left over after a full stop, "... the world map.)",
        -- belongs to the line before it: it was a line of its own, 0.35.412.)
        if part:find("^[%)%]]+$") and #out > 0 then
            out[#out] = out[#out] .. part
        elseif part ~= "" and part ~= "." then
            out[#out + 1] = (part:gsub("%.$", ""))
        end
    end
    return out
end
-- The lines the "stepNote" registrations have for a step ({ order, lines = fn(goal, more) -> { lines } or nil,
-- hidden }), by order, with a blank line before them. One that fails is left out. more: Ctrl is held; a
-- note that has more to show with Ctrl says so (hidden), and the card adds the "Hold Ctrl" hint (0.35.841).
-- All of it is for the card and for Ctrl; the tooltip without it is StepTip.lua's overview, which only a note's
-- `now` gets into.
function N.StepNotes(goal, more)
    local notes, hidden = {}, false
    for key, def in ns:Each("stepNote") do if def.lines then notes[#notes + 1] = { key = key, def = def } end end
    table.sort(notes, function(a, b) return (a.def.order or 50) < (b.def.order or 50) end)
    local out = {}
    for _, n in ipairs(notes) do
        local ok, lines, more_ = pcall(n.def.lines, goal, more)
        if ok and more_ then hidden = true end
        if ok and type(lines) == "table" and #lines > 0 then
            out[#out + 1] = " "
            for _, l in ipairs(ns.tipRows.Cut(lines, ns.tipRows.LONG)) do out[#out + 1] = tostring(l) end
        end
    end
    return out, hidden
end

-- Ctrl is Flow's one key for "more" (0.35.735: "I don't want there to be
-- Shift and Ctrl for Flow stuff ... Ctrl on the steps, holding it can show
-- more information, and Shift-clicking them can share them"), as on item
-- tooltips (ItemTip.lua). Its own function so a test can stand in for it.
function N.MoreHeld() return ns.hands.Ctrl() end
N.MORE_HINT = "Hold Ctrl for details"
N.QUEST_TEXT_SHORT = 260   -- the quest's words, cut here unless Ctrl is held
-- Everything about a step: its card, and its tooltip with Ctrl held (N:FillTooltip, StepTip.lua).
-- head: a line above the rest (the map's disc puts its label there).
function N:FillDetails(tt, goal, footer, head)
    -- (0.35.861) A step of an area's row: the row's tooltip, every objective and its quest (Areas.lua).
    local AR = ns.areas
    local members = AR and AR.MembersOf and AR.MembersOf(N.plan, goal)
    if members and #members > 1 then return AR.FillFold(tt, members, footer, head) end
    if head then tt:AddLine(head) end
    local more, hidden = N.MoreHeld(), false
    local kind = ns.theme.kinds[self:StopKind(goal)]
    local icon = kind and string.format("|T%s:16:16|t ", kind.icon) or ""
    local title = goal.title or goal.text or "?"
    tt:AddLine(icon .. title .. (goal.level and (ns.questLevels and ns.questLevels.For(goal.level, "  ") or string.format("  |cff999999[%d]|r", goal.level)) or ""), 1, 0.82, 0.25, true)
    -- (What the level's colour says: too high, full XP, dropping, none.)
    if goal.level and ns.questLevels then
        local says, hex = ns.questLevels.Says(goal.level)
        if says then tt:AddLine(string.format("|cff%sLevel %d|r: %s", hex, goal.level, says), 0.8, 0.8, 0.8, true) end
    end
    -- What to do: the line your eyes should land on.
    local task = goal.text or title
    if goal.title and task:sub(1, #goal.title + 2) == goal.title .. ": " then task = task:sub(#goal.title + 3) end
    tt:AddLine(" ")
    tt:AddLine(task, 1, 1, 1, true)
    if goal.blockedBy then tt:AddLine("Blocked: " .. goal.blockedBy, 1, 0.45, 0.45, true) end
    -- Inside a cave or building (learned from your trails): say so, the arrow
    -- goes through the entrance.
    local pt = N:Spot(goal)
    if pt and pt.wx and pt.cont and N:Inside(pt.cont, pt.wx, pt.wy) then
        tt:AddLine("Inside (cave or building): the arrow takes you through the entrance.", 0.6, 0.8, 1, true)
    end
    -- (0.35.689) What other parts of Flow know about this step (registry "stepNote": the dungeon
    -- it's for and its quests, Dungeons.lua).
    local notes, notesHidden = N.StepNotes(goal, more)
    for _, l in ipairs(notes) do tt:AddLine(l, 0.85, 0.85, 0.85, true) end
    if notesHidden then hidden = true end
    local id = ns.takeStep.About(goal)
    if id then
        -- (26.53.140) Its quest from start to hand-in, each step with its place, not the objectives' names alone (QuestTip.lua).
        local steps = ns.questTip.Lines(id, { hint = false, here = goal, pairs = tt.AddDoubleLine and ns.questTip.WIDE or nil })
        if #steps > 0 then
            tt:AddLine(" ")
            for _, l in ipairs(steps) do
                if type(l) == "table" then tt:AddDoubleLine(l[1], l[2], 1, 1, 1, 1, 1, 1) else tt:AddLine(l, 1, 1, 1, true) end
            end
        end
        local text = questText(id)
        if text then
            if #text > N.QUEST_TEXT_SHORT and not more then
                text, hidden = text:sub(1, N.QUEST_TEXT_SHORT - 3) .. "...", true
            end
            tt:AddLine(" ")
            tt:AddLine(text, 0.7, 0.7, 0.7, true)
        end
    end
    local with = AR and goal.areaWith and AR.CardLines(goal.areaWith, id) or {}
    for i, l in ipairs(with) do
        if i == 1 then tt:AddLine(" ") end
        tt:AddLine(l, 0.8, 0.8, 0.8, N.WrapLine(l))
    end
    local first = true
    for _, d in ipairs(goal.details or {}) do
        if not d:find("^Quest: ") and not d:find("^Objective: ") then
            if first then tt:AddLine(" "); first = false end
            if d:find("^XP: ") then tt:AddLine(d, 0.64, 0.21, 0.93, true)
            elseif goal.moreMobs and d:find("^%- and %d+ more$") then
                -- The rest of the mobs and their drop rates, with Ctrl.
                if more then
                    for _, l in ipairs(ns.tipRows.Cut(goal.moreMobs, ns.tipRows.LONG, "- and %d more")) do tt:AddLine(l, 0.8, 0.8, 0.8) end
                else
                    tt:AddLine(d, 0.8, 0.8, 0.8); hidden = true
                end
            else tt:AddLine(d, 0.8, 0.8, 0.8, N.WrapLine(d)) end
        end
    end
    if hidden then tt:AddLine(N.MORE_HINT, 0.5, 0.5, 0.5) end
    if footer then
        tt:AddLine(" ")
        for _, hint in ipairs(N.FooterLines(footer)) do tt:AddLine(hint, 0.55, 0.55, 0.55, N.WrapLine(hint)) end
    end
end

-- Clicking a step (Flow Router row or pin, tracker row, map area) opens
-- Flow's own card for it next to what you clicked (N:ShowStop, below). The
-- game's quest log, which folds the Flow Router away, is a link on the card.
function N:OpenStop(goal, anchor)
    if not goal then return end
    if N.ShowStop then return N:ShowStop(goal, anchor) end
    return N:OpenInGame(goal)
end

-- A step in the game's own windows, WITHOUT calling the game's map or
-- quest-log functions from Flow's code (QuestMapFrame_OpenToQuestDetails,
-- ToggleWorldMap, SetMapID...): those run the map from add-on code and taint
-- it, and in a later fight the map's own buttons get blocked (0.35.47). So:
-- the quest is selected in your log (you open it with L or M, so the game
-- runs its own window), and Flow's map layer highlights the step for the
-- next 20 seconds.
-- The map a step is on: where the route goes for it, else its first spot.
function N.GoalMap(goal)
    if not goal then return nil end
    for _, s in ipairs(N.plan or {}) do
        if s.goal == goal or (s.goal and s.goal.key == goal.key) then
            if s.point and s.point.map then return s.point.map end
        end
    end
    local pt = goal.points and goal.points[1]
    return pt and pt.map or nil
end

function N:OpenInGame(goal)
    if not goal then return end
    local id = tonumber(goal.key:match("^(%d+):"))
    -- (Its section in the log, opened if it's collapsed: MapOpen.lua, 0.35.391.)
    if id and ns.mapOpen and ns.mapOpen.ExpandFor then pcall(ns.mapOpen.ExpandFor, id) end
    if id and questLogIndex(id) and C_QuestLog and C_QuestLog.SetSelectedQuest then
        pcall(C_QuestLog.SetSelectedQuest, id)
    end
    if ns.mapOverlay and ns.mapOverlay.Focus then ns.mapOverlay:Focus(goal.key, 20) end
end

-- The constraints for planning, dropping any that refer to finished goals.
-- rests (26.53.55): { due, breathe } of a plan made over frames
function N:Options(sel, rests)
    local main = sel == nil   -- (0.35.706: the route's own plan, not a preview: what it forces first is recorded)
    sel = sel or self.selection or {}
    if rests then
        local s = { rests = rests }
        for k, v in pairs(sel) do s[k] = v end
        sel = s
    end
    local present = {}
    for _, g in ipairs(goals) do present[g.key] = true end
    -- (26.52.101) What you put first, the last clicked on top (Picks.lua): one step leads, or a whole quest line or
    -- dungeon run does (first nil: the planner picks among its steps). lead: each one's place among them.
    local PK = ns.picks
    local queue = sel.queue or (sel.first and { { key = sel.first } }) or nil
    local picks = queue and PK.Order(queue, function(e) return PK.StepsOf(e, goals) end) or nil
    local first = picks and picks.first or nil
    local by = first and "you picked it" or nil
    local tour, lead
    if picks then
        local with = picks.top == queue[1] and sel.tour or nil   -- (this hub's other pickups, while the one you picked is there)
        if with or picks.n > 1 or not first then
            tour, lead = {}, {}
            for key, n in pairs(picks.keys) do tour[key], lead[key] = true, n end
            for key in pairs(with or {}) do
                if present[key] then tour[key], lead[key] = true, lead[key] or picks.n + 1 end
            end
            if picks.n == 1 then lead = nil end
        end
    end
    -- (26.53.157) A mode or an order that's off again: the step that led before it leads (ModeBack.lua).
    local okB, again = pcall(ns.modeBack.Look, main and present, self:PlayerPos())
    if not okB then ns:Log("nav", "mode back: " .. tostring(again)); again = nil end
    -- Just undone (PK.Undo): the step that led before leads again by the usual rules; nothing holds the pick's.
    local back = main and N.keepBack or nil
    local function may(key) return tour == nil or tour[key] == true end   -- (no rule below goes ahead of what you put first)
    -- (26.53.200) A quest that begins the moment it's accepted: its own step first until it's done or failed, before an
    -- order made earlier too (StartedQuest.lua). "15 Patients Saved!", and the route went to another quest.
    if main and not sel.noHold then
        local okQ, key = pcall(ns.startedQuest.First, goals, picks and picks.top or nil, self:PlayerPos())
        if not okQ then ns:Log("nav", "a quest that has started: " .. tostring(key))
        elseif key then
            if picks and key ~= first then
                tour = tour or { [first] = true }
                lead = lead or (first and { [first] = 1 }) or {}
                tour[key], lead[key] = true, 0
            end
            first, by = key, ns.startedQuest.BY
        end
    end
    -- (0.35.852) Frozen: the flight map open, talking to the step's NPC, or standing at a flight or
    -- zeppelin step's flight master or tower: the step first now stays, whatever comes up (RouteSettle.lua).
    -- "I clicked the flight master, nearly took the flight, and right then it sent me elsewhere."
    if not first and main and not back and not sel.noHold and ns.routeSettle and ns.routeSettle.FrozenKey then
        local okZ, key = pcall(ns.routeSettle.FrozenKey, present, self:PlayerPos())
        if okZ and key and may(key) then first, by = key, "frozen" end
    end
    -- (0.35.631) A trip you spent your hearthstone (or a flight) on: its step stays first until it's
    -- done. "It was telling me to Hearth so that I could go and turn in a quest ... So I Hearthed, and
    -- then after a little bit, Flow rerouted me and said that I should go back to Ashenvale ... I just
    -- blew my Hearth." From Sun Rock, Zoram'gar was 40 yards nearer in a straight line than Thunder Bluff.
    -- (0.35.636: sel.noHold: the order Flow would pick without it, for "a quicker way" in BetterRoute.lua.)
    if not first and not sel.noHold then
        N.trip = N.trip or ns.db.nav.trip   -- (kept over a reload)
        local held = N.HeldTrip(N.trip, present, time())
        if held then if may(held) then first, by = held, N.trip.why or "trip" end
        elseif N.trip and (time() > (N.trip.till or 0) or GetTime() - (N.loadedAt or 0) > 20) then
            ns:Log("nav", string.format("trip: %s no longer held (%s)", tostring(N.trip.key), time() > (N.trip.till or 0) and "too long ago" or "it's done"))
            N.trip, ns.db.nav.trip = nil, nil
        end
    end
    -- (0.35.622) Bags full: emptying them comes first, before anything that would loot more. (0.35.624)
    -- Any urgent step (goal.urgentYards: full bags, broken gear) comes first once you're within its reach,
    -- the nearest of them: "It's suggesting that my bags are full so that I go sell one item ... and that I
    -- use my Hearthstone to get there." Further off it's planned where it fits. A step you picked still wins.
    -- (26.53.124: before an order you made in Flow Planner too, which can be the whole route: PlanMoves.lua.)
    local ordered = picks and queue[1].own and picks.top == queue[1] and by ~= ns.startedQuest.BY
    if (not first and not picks) or ordered then
        local p = self:PlayerPos()
        local best, bestD
        for _, g in ipairs(goals) do
            local yards = tonumber(g.urgentYards)
            if yards and p and not g.blockedBy and not (ns.db.nav.hidden and ns.db.nav.hidden[g.key]) then
                for _, pt in ipairs(g.points or {}) do
                    if pt.wx and pt.cont == p.cont then
                        local d = dist(p.wx, p.wy, pt.wx, pt.wy)
                        if d <= yards and (not bestD or d < bestD) then best, bestD = g.key, d end
                    end
                end
            end
        end
        if ordered and best then
            tour, lead = tour or { [picks.first] = true }, lead or { [picks.first] = 1 }
            tour[best], lead[best] = true, 0
        end
        first = best or first
        if best then by = "urgent" end
    end
    -- (0.35.704) Arrived at the step you were heading to: it stays first until it's done, so a ding
    -- (and the new quests it brings) can't send you off mid-errand (RouteWatch.lua).
    if not first and not back and not sel.noHold and ns.routeWatch then
        local okA, key = pcall(ns.routeWatch.Arrived, present, self:PlayerPos())
        if okA and key and may(key) then first, by = key, "arrived" end   -- (a Custom route keeps to its own steps)
    end
    -- (0.35.705) A step that only just became first stays first a minute: two steps that cost about the
    -- same no longer swap at each replan ("short to long, short to long").
    -- (0.35.938) Not in the first plans after a load while the step first at logout is owed its place
    -- (LoginPromise.lua LP.Pending): the game hands over its quests a few at a time, so the first plan's
    -- first step is whatever had come in by then. Held for this minute, it kept the logout's step from
    -- being weighed at all ("the keep-first rule wasn't asked", a broken promise of theme login).
    local loginKey, loginWaits
    if main and not sel.noHold and ns.loginPromise and ns.loginPromise.Pending then
        local okP, k, w = pcall(ns.loginPromise.Pending, present, time())
        if okP then loginKey, loginWaits = k, w end
    end
    if not first and not back and not sel.noHold and not (loginKey or loginWaits) and ns.routeWatch and ns.routeWatch.Settled then
        local okS, key = pcall(ns.routeWatch.Settled, present, time())
        if okS and key and may(key) then first, by = key, "settling" end
    end
    if not first and again and may(again) then first, by = again, "settling" end
    -- (26.53.9) A trip there and back that's worth it goes first, or right after what the rules above put first or you're
    -- on your way to (RoundTrip.lua).
    if ns.roundTrip.on then
        local at1 = N.plan and N.plan[1] and N.plan[1].goal and N.plan[1].goal.key or nil
        local going = at1 ~= nil and ns.beside.GoingNow(at1) or false
        local L = ns.loginPromise.login   -- (just loaded: what you were on your way to at logout)
        if not at1 and (loginKey or loginWaits) and L and L.rec and L.rec.going then at1, going = loginKey or L.rec.key, true end
        local okR, f, b = pcall(ns.roundTrip.First, goals, first, by, { me = self:PlayerPos(), lead = at1, going = going,
            at = function(key) for _, s in ipairs(N.plan or {}) do if s.goal and s.goal.key == key then return s.point end end end })
        if okR then first, by = f, b else ns:Log("nav", "round trip: " .. tostring(f)) end
    end
    -- (26.52.39) A crossing comes after the steps of the zones before it, unless you picked it or set off for it: put on the
    -- steps here, and one that waits isn't put first by the rules above (Crossings.lua).
    local crossLater, crossHeld
    if ns.crossings and ns.crossings.ForPlan then
        local okX, f, b, l, h = pcall(ns.crossings.ForPlan, goals, sel, first, by, main)
        if okX then first, by, crossLater, crossHeld = f, b, l, h
        else ns:Log("nav", "crossings: " .. tostring(f)) end
    end
    local asked = picks and by ~= "urgent" and by ~= ns.startedQuest.BY and "you picked it" or by   -- (26.52.17: why it goes first, whether or not a flight step takes its place)
    local spent = first and N.trip and N.trip.key == first and first or nil
    -- (0.35.807) The flight to that step, when the route flies you there: the walk to the flight master
    -- goes first (FlightStep.lua). Also when nothing else is first but the flight's step was first before.
    if ns.flightStep and ns.flightStep.First then
        local prev = N.plan and N.plan[1] and N.plan[1].goal and N.plan[1].goal.key or nil
        if back then prev = back.key end
        -- (0.35.938: after a load, the step first at logout is the one a flight step may lead to, LP.Pending.)
        if main and not loginKey and ns.beside then prev = ns.beside.KeepKey(prev, present) end   -- (26.52.17: a trip put off for a step on its way)
        if loginKey then prev = loginKey elseif loginWaits then prev = nil end
        local okF, fk = pcall(ns.flightStep.First, goals, first, by, prev)
        local leads
        if picks and not first and okF and fk then
            for _, g in ipairs(goals) do if g.key == fk then leads = g.flightFor or g.before end end
        end
        if okF and fk and not (crossHeld and crossHeld[fk]) and (first or may(leads or fk)) then
            spent = spent and fk or nil
            first, by = fk, "flight step"
        end
    end
    if main and ns.routeWatch and ns.routeWatch.Forced then ns.routeWatch.Forced(first, by) end
    -- Default (nothing chosen): pick up the quests in this hub before heading
    -- out, like a walkthrough does, as long as your quest log has room.
    if not picks and self:Mode() ~= "quests" then
        tour = self:PickupKeys()
    end
    -- (Until 0.35.496 a dungeon run on your route came first: its pickups,
    -- then its entrance, ahead of everything. "If it's set to do it with my
    -- questing, then it should just be part of the normal plan ... if the
    -- user really wants to just focus on those dungeons, that's what the
    -- custom route is for." Its steps are ordered like any others now.)
    -- (Party members' quests, PartyHelp.lua, need no order of their own:
    -- "Combined" is one optimal route over everyone's steps, and "Just
    -- <name>'s" leaves only theirs on the route.)
    -- Shared party route: its steps come first, in the shared order (their
    -- deps chain), before your own goals.
    if ns.party and ns.party:Following() then
        local partyFirst
        for _, s in ipairs(ns.party:Stops()) do
            local k = "party:" .. s.id
            if present[k] then
                tour = tour or {}
                tour[k] = true
                partyFirst = partyFirst or k
            end
        end
        if partyFirst then first, lead = partyFirst, nil end
    end
    -- Finish the zones you ticked first, else this zone before leaving it
    -- (see N.AreaSplit).
    local here, away
    local p = self:PlayerPos()
    ns.trainStop.AtPlan(goals, p)   -- (26.53.42: training in the town you're in)
    local zone = p and N.ZoneOf(p.map)
    -- (26.51.21) The focus is the picked zones still being worked: one done for now (nothing there at your
    -- level, N.ZoneWork) keeps its tick but leaves the Tracker's line, and comes back by itself when there's
    -- something to do. The split itself still reads every picked zone: a done zone has no step at your level
    -- to hold you there anyway, and its errands (a trainer, the bank, a vendor in a city you ticked) stay as
    -- they were, not sent behind your zones. So a zone turning done never moves a step: no broken promise.
    local area = ns.routeMode.Ask("area", goals, p, BRIEF)   -- (26.52.85: Auto's one rule about leaving, FocusPick.lua FK.Split)
        or ns.finishZone.Area(goals, p, zone, main)          -- (one of your zones at a time: FinishZone.lua)
    local chosen = not area and N.ZonesFirstOn() and N.SelectedZones() or nil
    local picked = chosen and N.FocusZones(chosen, N.zoneWork) or nil
    if area then
        here, away, N.awayWords = area.here, area.away, area.words
    elseif chosen and next(chosen) then
        here, away = N.AreaSplit(goals, chosen, p, N.ZoneOf, zone)   -- (0.35.774: the zone you're in counts for your own quests)
        N.awayWords = "after your zones"
    elseif zone and ns.db.nav.zoneFirst ~= false then
        here, away = N.AreaSplit(goals, zone, p, N.ZoneOf)
        N.awayWords = "after this zone"
    end
    -- (26.52.39: a step that comes after the crossing doesn't hold the rest here.)
    if here and crossLater then
        for key in pairs(crossLater) do here[key] = nil end
        if not next(here) then here, away = nil, nil end
    end
    for _, g in ipairs(goals) do
        local awayZone
        if away and away[g.key] then
            local pt = g.points and g.points[1]
            awayZone = zoneName(N.ZoneOf(pt and pt.map))
        end
        g.awayZone = awayZone
    end
    N.zoneNote, N.zoneNoteDone = nil, nil
    if area then
        N.zoneNote = (here or area.always) and area.note or nil
    elseif chosen and next(chosen) then
        if next(picked) then
            if here and away then N.zoneNote = N.PickedNote(picked, zoneName, N.zoneWorking) end
        else
            -- (26.51.21) Every picked zone done for now: the next suggested one.
            local W = ns.whereNext
            N.zoneNote = N.DoneNote(N.NextSuggested(W and W.byUi, chosen))
            N.zoneNoteDone = N.zoneNote ~= nil or nil
        end
    elseif here and away then
        N.zoneNote = "Finishing " .. zoneName(zone) .. " first"
    end
    -- Set your home before a spell casts you far from it: a step that's a
    -- travel spell away waits for the "Set hearthstone" step here (Hearth.lua).
    if p and ns.hearth and ns.hearth.BeforeTrips and ns.travelSpells then
        pcall(ns.hearth.BeforeTrips, goals, function(pt) return ns.travelSpells.Spell(p, pt) ~= nil end)
    end
    -- (0.35.424: a trip is priced over every flight master and travel spell you
    -- know, Transit.lua, not by the flight masters nearest its two ends.)
    if main then
        N.planHere, N.planAway = here, away   -- (the zones check in /flow nav why; 26.52.63: a preview's sets replaced the route's)
        N.lastTour = tour                     -- (0.35.852: this hub's pickups, for a broken promise's record)
    end
    local okT, cost
    if sel.rests and ns.transit then okT, cost = true, ns.transit.PlanCost(nil, sel.rests.breathe)   -- (26.53.55: a plan made over frames, PlanJob.lua)
    else okT, cost = pcall(function() return ns.transit and ns.transit.PlanCost() end) end
    return { first = first, by = by, tour = tour, lead = lead, picks = picks and picks.keys or nil, here = here, away = away, ranks = area and area.ranks or nil, air = (okT and cost) or N.PlanAir(), walk = ns.gates and ns.gates.PlanWalk() or nil,
             port = ns.travelSpells and ns.travelSpells.PlanPort() or nil,
             ride = ns.rides and ns.rides.PlanRide() or nil,
             -- (Trips you've made, and how long they took: Legs.lua.)
             legs = ns.legs and ns.legs.PlanLegs() or nil,
             -- (0.35.731: the optional steps on the route now keep their place a little longer: P.OptionalLimit.)
             kept = N.optionalKept,
             -- (0.35.852: a travel step Flow put first may be let go when clearly beaten; never your pick,
             -- a trip already spent, urgent, or frozen: Planner.lua OPT.release.)
             release = (not picks and (by == "flight step" or by == "arrived" or by == "settling")) or nil,
             -- (26.52.17) Steps beside you before a long way off (Beside.lua). Your party's shared route keeps its order.
             due = rests and rests.due or nil, breathe = rests and rests.breathe or nil,
             beside = main and ns.beside and not (ns.party and ns.party:Following()) and ns.beside.Opts(asked, spent) or nil,
             room = main and ns.logRoom.Opts() or nil }
end

-- A plan as if you had picked this step (for previews on the map / advice list).
-- Previews are cached until the main route is re-planned (goals changed or
-- every few seconds), so hovering checkpoints doesn't re-plan every frame.
local previewCache, previewVersion = {}, -1
function N:PlanFor(key)
    if previewVersion ~= self.planVersion then
        wipe(previewCache)
        previewVersion = self.planVersion
    end
    local cacheKey = key or "-"
    local hit = previewCache[cacheKey]
    if hit ~= nil then return hit or nil end
    if not (self:PlayerPos() and ns.planner) then return nil end
    -- (The route's own order round a crossing is put back on the steps.)
    local function putBack() if ns.crossings and ns.crossings.ForPlan then pcall(ns.crossings.ForPlan, goals) end end
    local function run(rests)
        local tour = key and key:find("^pickup:") and self:PickupKeys() or nil
        local opts = self:Options(key and { first = key, tour = tour, queue = ns.picks.With(ns.picks.List(), { key = key }) } or {}, rests)
        return N.PlanWith(self:PlayerPos(), goals, opts, rests, putBack)
    end
    local PJ = ns.planJob
    if PJ and PJ.On() then
        -- (26.53.55) Not in one frame: the map draws your route alone meanwhile, and both once it's there.
        local was = PJ.Is("preview")
        if not (was and was.cacheKey == cacheKey) then
            PJ.Start({ key = "preview", hand = true, cacheKey = cacheKey, run = run, done = function(ok, result)
                previewCache[cacheKey] = (ok and result) or false
                if ns.mapOverlay then pcall(ns.mapOverlay.Redraw, ns.mapOverlay) end
            end })
        end
        return nil
    end
    local ok, result = pcall(run)
    if not ok then putBack() end
    previewCache[cacheKey] = (ok and result) or false
    return ok and result or nil
end
-- One plan by these options, all at once or over frames (rests: PlanJob.lua). after: once the options have been read into
-- it. -> the plan, with these steps in it
function N.PlanWith(p, list, opts, rests, after)
    if not rests then
        local out = ns.planner.Plan(ns.planner, p, list, opts)
        if after then after() end
        return out
    end
    local mine, back = ns.planJob.Copies(list)
    if after then after() end
    local at = {}   -- (where you stood when it began, whatever happens to that table)
    for k, v in pairs(p) do at[k] = v end
    p = at
    local out = ns.planJob.Home(ns.planner.Plan(ns.planner, p, mine, opts), back)
    ns.planner.Rest(opts)   -- (what's done with the plan has the next frame, when this one's share is used up)
    return out
end
-- (26.53.55) You asked for this yourself (a pick, a tick, an order): planned at once, before anything else.
function N.ByHand()
    ns.routeChoices.Mark()   -- (26.53.240: what you chose, with its time)
    N.planDirty, N.planHand = true, true
    N.Poke()
end

-- The plan: the whole trip in order (see Planner.lua). Re-planned when goals
-- change, and every few seconds as you move.
local plan, planAt = nil, 0

-- Every step by (weighted) distance from you. Only needed for a step you
-- pinned, or when there's no plan: not on every arrow tick (it was ~90
-- steps x up to 80 spots, 10 times a second).
local function rank(p)
    local ranked = {}
    for _, goal in ipairs(goals) do
        local pt, d = nearestPoint(goal, p)
        if pt then ranked[#ranked + 1] = { goal = goal, point = pt, d = d, score = d * (goal.weight or 1) } end
    end
    table.sort(ranked, function(a, b) return a.score < b.score end)
    return ranked
end

-- Pure: of these rows ({ goal }), those whose step waits for none of `steps`; all of them when every one waits.
function N.Ready(rows, steps)
    local there, out = {}, {}
    for _, g in ipairs(steps) do there[g.key] = true end
    for _, r in ipairs(rows) do
        local waits = false
        for _, dep in ipairs(r.goal.deps or {}) do waits = waits or there[dep] == true end
        if not waits then out[#out + 1] = r end
    end
    return #out > 0 and out or rows
end

-- Is any step on your continent at all? (Else there's nothing to plan.)
-- Known again when the steps are gathered, you change continent, or after 5 s.
local reach = { at = -10 }
local function anyReachable(p)
    if reach.goals == goals and reach.cont == p.cont and GetTime() - reach.at < 5 then return reach.yes end
    local yes = false
    for _, goal in ipairs(goals) do
        if goal.anywhere then yes = true break end
        for _, pt in ipairs(goal.points or {}) do
            if pt.wx and pt.cont == p.cont then yes = true break end
        end
        if yes then break end
    end
    reach.goals, reach.cont, reach.yes, reach.at = goals, p.cont, yes, GetTime()
    return yes
end

-- The arrow's words when nothing here is left but a dungeon run's steps are
-- on another continent (worked out at most every 2 s: it reads every step).
local away = { at = -10 }
local function awayHint(p)
    if not (ns.dungeons and ns.dungeons.AwayHint) then return nil end
    if away.goals == goals and away.cont == p.cont and GetTime() - away.at < 2 then return away.text, away.sub end
    local ok, text, sub = pcall(ns.dungeons.AwayHint, ns.dungeons, goals, p.cont, UnitFactionGroup("player"))
    if not ok then text, sub = nil, nil end
    away.goals, away.cont, away.at, away.text, away.sub = goals, p.cont, GetTime(), text, sub
    return text, sub
end

-- (Timed for /flow perf: the parts of one arrow update. Up here so choose() can split its own part,
-- "choosing the step", which was 95 ms at worst: the plan's options, the plan, and what's noted after.)
N.ARROW_ROW = "arrow + minimap (2/s)"
local arrowMark = ns.perf.Marker(N.ARROW_ROW)

local function keysOf(list)
    local out = {}
    for _, g in ipairs(list or {}) do out[g.key] = true end
    return out
end

-- (26.53.32) Out of a dungeon: the steps in hand are those you went in with, some done in there. The step you were heading
-- for stays until the steps are gathered again, about a second later (N.AWAIT at most), instead of a route of old ones.
N.AWAIT = 10
-- Pure: does the plan wait for that gathering? since: GetTime() you came out (nil: it's in).
function N.Awaits(since, now) return since ~= nil and now - since < N.AWAIT and now >= since end

-- (26.53.97) Pure: the step first until now: the plan's; no plan just now (an error in one, or nothing to plan for a moment):
-- the last one that led. The next plan began from nothing then, and whatever was shortest went first. -> key or nil
function N.StepToKeep(route, last)
    local g = route and route[1] and route[1].goal
    return g and g.key or last and last.key or nil
end

-- (26.53.55) Everything a plan of the route reads: what goes first, what's kept, and the order. Made over frames when it
-- can be (N.StartRoute; rests: PlanJob.lua), all at once when the answer is needed on the next line. What you see isn't
-- touched here: N.NoteRoute below puts it up. from: the spot planned from. -> { result, shared, readAt, goals }
function N.PlanRoute(from, rests)
    -- On the party route, everyone follows the same route: one member
    -- plans it and the rest take that order and those spots (PartyHelp.lua).
    local made = { goals = goals, readAt = N.gatheredFrom, at = GetTime() }
    local shared = ns.partyHelp and ns.partyHelp.SharedPlan and ns.partyHelp:SharedPlan(from, goals)
    if shared then
        made.result, made.shared = shared, true
        -- (0.35.954) Your party's shared route asks the planner nothing: what was last asked first of a plan of
        -- your own isn't this plan's to keep (RouteWatch.lua blamed the planner 125 times in one party).
        if ns.routeWatch and ns.routeWatch.Forced then ns.routeWatch.Forced(nil) end
        return made
    end
    -- (0.35.763) The step first now stays first unless another order is clearly quicker (Planner.lua, P.KeepFirst).
    local opts = N:Options(nil, rests)
    -- (0.35.927) Just logged in or reloaded: the step first at logout is the one kept, by the same rule
    -- (LoginPromise.lua). A trip you spent your hearthstone on is kept by the costly margin.
    local LPm, loginKey, loginCostly = ns.loginPromise, nil, nil
    if opts and LPm and LPm.KeepNow then
        local okL, k, c = pcall(LPm.KeepNow, goals, time())
        if okL then loginKey, loginCostly = k, c end
    end
    local keepKey = loginKey or N.StepToKeep(plan, lastFirst)
    -- (26.52.101) What you put first was undone: the step that led before it is the one to keep, never the pick (Picks.lua).
    local back = N.keepBack
    N.keepBack = nil
    if back and not loginKey then keepKey = back.key end
    local owedCostly
    if ns.beside and not loginKey then
        local there = keysOf(goals)
        keepKey, owedCostly = ns.beside.KeepKey(keepKey, there)   -- (26.52.17: the trip put off for a step on its way)
    end
    if opts and keepKey and not (opts.picks and not opts.picks[keepKey]) then
        -- (26.53.97: another step asked first: this one is kept if that one turns out not to be able to.)
        if opts.first then opts.keepElse = keepKey else opts.keep = keepKey end
        -- (0.35.852) A costly first step (a flight, your hearthstone, a long walk out of the zone) needs a
        -- bigger margin to be replaced, and a new first step shows only once it has settled (RouteSettle.lua).
        if ns.routeSettle and ns.routeSettle.CostlyNow and plan and plan[1] and plan[1].goal and plan[1].goal.key == keepKey then
            local okC, why = pcall(ns.routeSettle.CostlyNow, plan[1], from)
            opts.keepCostly = okC and why or nil
        end
        if keepKey == loginKey then opts.keepCostly = opts.keepCostly or loginCostly end
        if owedCostly then opts.keepCostly = opts.keepCostly or owedCostly end
    end
    if opts and ns.routeSettle then opts.challenger = ns.routeSettle.Challenger end
    if opts then opts.main = true end   -- (the route's own plan, not a preview: LookAhead.lua)
    if ns.planner then ns.planner.beside = nil end   -- (this plan's: Beside.lua)
    if not rests then arrowMark("choosing: the plan's options (zones, flights priced)") end
    made.result = N.PlanWith(from, goals, opts, rests)
    return made
end

-- The plan is made: it's the route now, and everyone who keeps something about it is told.
function N.NoteRoute(from, ok, made)
    local result, shared, now = ok and made.result or nil, ok and made.shared or false, GetTime()
    N.planShared = shared and true or false
    local readAt = N.gatheredFrom
    if ok then readAt = made.readAt end
    if result and made.goals ~= goals then
        -- (The steps were gathered again while it was made: it's these steps' order now, and the next plan is due.)
        ns.planJob.Rekey(result, goals)
        N.planDirty = true
    end
    plan = result
    if ok and not shared and ns.partyHelp and ns.partyHelp.Publish then pcall(ns.partyHelp.Publish, ns.partyHelp, plan) end
    if ok and not shared then pcall(ns.roundTrip.Rows, plan) end   -- (26.53.9: a trip's steps across the sea, in their place)
    pcall(ns.trainStop.AfterPlan, plan)   -- (26.53.42: the trainer it goes to, by name)
    pcall(ns.craftBank.AfterPlan, plan)   -- (26.53.107: the bank, by its town)
    planAt, N.planNone = now, plan == nil or nil
    N.planReadAt = readAt   -- (0.35.826: the plan knows the game as it was then)
    N.planPos = { cont = from.cont, wx = from.wx, wy = from.wy }
    N.planVersion = N.planVersion + 1
    -- (0.35.631) Each change of first step is logged with the yards that decided it, so a
    -- reroute can be read back afterwards (the hearth spent on Thunder Bluff, then Ashenvale first).
    -- (0.35.706: which steps came and went since the plan before, for the change's record.)
    if ns.spread then ns.spread.Note(plan) end   -- (26.52.95: what's done on the way, before the first step is judged)
    if result and not shared and ns.routeWatch then pcall(ns.routeWatch.NotePlan, result) end
    if result and not shared then N.optionalKept = result.optionalKept end   -- (0.35.731)
    if result and not shared and ns.beside then pcall(ns.beside.After, ns.planner.beside, result, nil, keysOf(goals)); pcall(ns.beside.NoteCamp, ns.beside.camp) end   -- (26.52.17)
    if result and not shared then pcall(ns.logRoom.After, ns.planner.room, result) end   -- (your quest log's room)
    if result and N.zonePick then pcall(N.NotePicked, result) end   -- (26.52.17)
    if result and result[1] then pcall(N.NoteFirst, result, from) end
    -- (0.35.927) Did the step first at logout stay first? (LoginPromise.lua: the log, and a broken promise if not.)
    if result and result[1] and not shared and ns.loginPromise then pcall(ns.loginPromise.Weighed, result, from, time()) end
    -- (26.53.154) And what comes after the crossing, over the sea and back (WholeWay.lua). Last: all of the above is about what
    -- the planner was asked.
    if result and not shared then
        local okW, errW = pcall(ns.wholeWay.Rows, result, goals)
        if not okW then ns:Log("nav", "the whole way: " .. tostring(errW)) end
    end
end

-- (26.53.55) The route's plan as a job (PlanJob.lua). When the world changes under it (a gathering, a pick, anything that
-- wants another plan) it's dropped and begun again, N.REPLANS times in a row at most: then it's finished, shown, and the next one
-- begins. Something you did by hand always begins again: you're waiting for that one.
N.REPLANS = 3
-- aloft: planned from where your flight lands (AloftPlan.lua)
function N.StartRoute(from, aloft)
    local at = {}
    for k, v in pairs(from) do at[k] = v end
    from = at
    local hand, tries = N.planHand, N.planTries or 0
    local RS, LA, AP = ns.routeSettle, ns.lookAhead, ns.aloftPlan
    -- What a plan leaves behind for the next one, as it was before this one began.
    local kept = { back = N.keepBack, pending = RS and RS.pending, settling = LA and LA.settling, aloft = AP and AP.state }
    if type(kept.pending) == "table" then local c = {} for k, v in pairs(kept.pending) do c[k] = v end kept.pending = c end
    local function put()
        N.keepBack = N.keepBack or kept.back
        if RS then RS.pending = kept.pending end
        if LA then LA.settling = kept.settling end
    end
    if LA and LA.settling then local c = {} for k, v in pairs(LA.settling) do c[k] = v end LA.settling = c end
    N.planDirty, N.planHand = false, nil
    local steps = goals
    ns.planJob.Start({
        key = "route", hand = hand, aloft = aloft,
        run = function(rests) steps = goals; return N.PlanRoute(from, rests) end,
        stale = function()
            if not (N.planDirty or goals ~= steps) then return false end
            return N.planHand == true or tries < N.REPLANS
        end,
        undo = put,
        drop = function()
            N.planTries = tries + 1
            N.planDirty, N.planHand = true, N.planHand or hand
            if AP and AP.state and AP.state == kept.aloft then AP.state = nil end   -- (its one plan from the landing is still to be made)
            N.Poke()
        end,
        done = function(ok, made)
            N.planTries = nil
            if not ok then N.lastError = "planner: " .. tostring(made) end
            N.NoteRoute(from, ok, made)
            N.Poke()
        end,
    })
end

-- Pure: does a plan that's due wait for the fight you're in? You have a route, and didn't ask for another by hand;
-- since: how long it has waited.
function N.PlanWaits(fight, hand, have, since) return fight and have and not hand and since < N.LITE_GATHER end

-- how: nil = the route's plan is made over frames and this look goes by the one there is; "now" = it's needed on the next
-- line; "inline" = the caller is itself spread over frames and may be stopped in here (N.Sliced)
local function choose(p, how)
    -- "Do it where you stand" steps (e.g. crafting with no station) follow you.
    for _, goal in ipairs(goals) do
        if goal.anywhere then goal.points = { { cont = p.cont, wx = p.wx, wy = p.wy, map = p.map, x = p.x, y = p.y } } end
    end
    if not plan and ns.routeReady.Half() then N.plan = nil return nil end   -- (26.53.236: just loaded, not all read: no route from half the steps)
    if not anyReachable(p) then N.plan = nil return nil end
    if pinnedKey then
        for _, r in ipairs(rank(p)) do if r.goal.key == pinnedKey then return r end end
        pinnedKey = nil
    end

    -- Re-plan when something changed, or every 8 s only if you've moved 30+
    -- yards (standing still, the order can't change). Each plan is ~20-30 ms,
    -- enough to feel as a stutter, so it shouldn't run for nothing (/flow perf).
    local now = GetTime()
    local moved = not N.planPos or N.planPos.cont ~= p.cont
        or dist(p.wx, p.wy, N.planPos.wx, N.planPos.wy) > 30
    -- (0.35.1016) On a flight: planned once from where it lands, then held until you're down (AloftPlan.lua).
    -- pp: the spot planned from (the landing's on a flight, where you stand otherwise).
    local pp, aloft = p, false
    if ns.aloftPlan then
        local okA, sp, al = pcall(ns.aloftPlan.Before, p, plan ~= nil)
        if okA then pp, aloft = sp, al end
    end
    -- (N.planNone, 26.53.55: the last plan came back empty. "No plan yet" had it asked for again at every look.)
    local due = (N.planDirty or (not plan and not N.planNone) or (now - planAt > 8 and moved) or now - planAt > 60) and not N.Awaits(N.cameOutAt, now)
    local PJ = ns.planJob
    local job = PJ and PJ.Is("route")
    local fight = ns.InFight()
    if not fight then N.planHeld = nil end
    if ns.planner and ((aloft and pp ~= nil) or (not aloft and due)) then
        local spread = how == nil and PJ and PJ.On()
        if fight then N.planHeld = N.planHeld or now end
        if spread and job and (job.aloft or not aloft) then   -- (one is being made: it finds out by itself whether it has to begin again)
        elseif spread and not aloft and N.PlanWaits(fight, N.planHand, plan ~= nil, now - (N.planHeld or now)) then   -- (after the fight)
        elseif spread then
            N.planHeld = nil
            N.StartRoute(pp, aloft)
        else
            if job then PJ.Drop("route", true) end
            N.planDirty, N.planHand, N.planHeld = false, nil, nil
            local ok, made
            if how == "inline" then ok, made = PJ.Inline(function(rests) return N.PlanRoute(pp, rests) end)
            else ok, made = pcall(N.PlanRoute, pp) end
            arrowMark("choosing: the plan (route: order steps)")
            if not ok then N.lastError = "planner: " .. tostring(made) end
            N.NoteRoute(pp, ok, made)
            arrowMark("choosing: noting the plan (route record, party)")
        end
    end
    N.plan = plan
    -- (26.53.55) No route yet, or one of another continent, and one is being made: nothing to point at for that moment.
    if PJ and PJ.Is("route") and not (plan and plan[1] and plan[1].point.cont == p.cont) then return nil end
    if plan and plan[1] then
        local s = plan[1]
        local pt, d = s.point, dist(p.wx, p.wy, s.point.wx, s.point.wy)
        -- (0.35.861) The first row is an area's kills (Areas.lua): the nearest spot of any kind still to do,
        -- when it's clearly nearer than the one the planner picked (so it doesn't flicker between two).
        local AR = ns.areas
        local members = AR and AR.FoldOf and AR.FoldOf(plan).members[1]
        if members then
            local okN, _, np, nd = pcall(AR.Nearest, members, function(g) return N:NearestSpot(g, p) end)
            if okN and np and AR.Nearer(d, nd) then pt, d = np, nd end
        end
        return { goal = s.goal, point = pt, d = d, fold = members }
    end
    -- No plan (no planner, or it failed): the nearest step, of those that wait for no other (26.53.236).
    local ranked = N.Ready(rank(p), goals)
    if #ranked == 0 then return nil end
    -- Sticky: don't flip between goals unless the new one is clearly closer.
    if current then
        for _, r in ipairs(ranked) do
            if r.goal.key == current.goal.key then
                if ranked[1].score < r.score * 0.7 then return ranked[1] end
                return r
            end
        end
    end
    return ranked[1]
end

-- The profession steps' own route (N.profGoals), planned like the quest
-- route: again when something changed, or every 8 s once you've moved.
-- Returns { goal, point, d } for the faint arrow, or nil.
local profPlan, profPlanAt = nil, 0
-- (26.53.55) none: the last one came back empty (nothing of it on this continent). That read as "no plan yet", so it was planned
-- again at every look, twice a second, for as long as a profession had no step here: 327 orderings in three minutes.
function N.ProfDone(p, ok, result)
    profPlan = ok and result or nil
    N.profNone = profPlan == nil or nil
    if not ok then N.lastError = "profession route: " .. tostring(result) else pcall(ns.craftBank.AfterPlan, result) end
    profPlanAt = GetTime()
    N.profPos = { cont = p.cont, wx = p.wx, wy = p.wy }
end
-- The same profession steps, gathered again: its plan has the new ones.
function N.ProfRekey(list) if profPlan then ns.planJob.Rekey(profPlan, list) end end
local function chooseProf(p)
    local list = N.profGoals
    if not (ns.planner and list and #list > 0) then N.profPlan, profPlan = nil, nil return nil end
    for _, goal in ipairs(list) do
        if goal.anywhere then goal.points = { { cont = p.cont, wx = p.wx, wy = p.wy, map = p.map, x = p.x, y = p.y } } end
    end
    local now = GetTime()
    local moved = not N.profPos or N.profPos.cont ~= p.cont
        or dist(p.wx, p.wy, N.profPos.wx, N.profPos.wy) > 30
    if N.profDirty or (not profPlan and not N.profNone) or (now - profPlanAt > 8 and moved) or now - profPlanAt > 60 then
        local PJ = ns.planJob
        if not (PJ and PJ.On()) then
            N.profDirty = false
            N.ProfDone(p, pcall(ns.planner.Plan, ns.planner, p, list, {}))
        elseif not PJ.Is("professions") and not (ns.InFight() and profPlan) then
            N.profDirty = false
            PJ.Start({ key = "professions",
                run = function(rests) return N.PlanWith(p, N.profGoals or list, { due = rests and rests.due, breathe = rests and rests.breathe }, rests) end,
                done = function(ok, result)
                    if type(result) == "table" then PJ.Rekey(result, N.profGoals) end   -- (gathered again meanwhile)
                    N.ProfDone(p, ok, result)
                end })
        end
    end
    N.profPlan = profPlan
    local s = profPlan and profPlan[1]
    if not s then return nil end
    -- (0.35.616) In a step's area: the nearest spot that isn't resting (picked, or seen empty), as the main
    -- arrow does: "it keeps telling me to go to these locations with that secondary arrow, and there's
    -- nothing at any of them". The planner's one spot stayed the same whatever you found there.
    local pt = s.point
    if s.goal.area and N.NearestSpot then
        local np = N:NearestSpot(s.goal, p)
        if np then pt = np end
    end
    return { goal = s.goal, point = pt, d = dist(p.wx, p.wy, pt.wx, pt.wy) }
end

-- Where the minimap dot goes. It marks the step, never you:
--  * in a quest's area the dot goes away and the area itself shows (Flow's
--    cloud on the minimap, or the game's own quest zone when that's off);
--  * a "do it where you stand" step has no dot (its spot is wherever you are);
--  * once you're at a step the dot stays on the spot you reached, even if a
--    nearer spot of the same step turns up as you walk around.
-- choice: from choose(); here: arrived. Returns the point, or nil (no dot).
-- (0.35.984) The spot a step's arrow goes to, one choice for the arrow, the minimap dot and the world
-- map: its route spot, unless the arrow has gone on to the next group of its area (AreaHop.lua: a
-- group stood in a while with nothing there). "The arrow is telling me to go another 480 yards versus
-- the map. The mini map has the dot right here": the dot and the map stayed on the route's spot.
--   s: a plan entry or choice ({ goal, point })
function N.LeadSpot(s)
    if not s then return nil end
    local cur = ns.areaHop and ns.areaHop.cur
    if cur and cur.state == "go" and cur.point and s.goal and cur.key == s.goal.key then return cur.point end
    return s.point
end

N.dotHeld = {}
function N.DotPoint(choice, here)
    local held = N.dotHeld   -- key, point: the spot you arrived at
    if not choice then held.key, held.point = nil, nil return nil end
    local g = choice.goal
    if g.anywhere or (here and g.area) then return nil end
    if not here then held.key, held.point = nil, nil return N.LeadSpot(choice) end
    if held.key ~= g.key or not held.point then held.key, held.point = g.key, choice.point end
    return held.point
end

-- Your own waypoint (Waypoint.lua: Ctrl/Alt-click the map, /way, "Point the
-- arrow here"). It isn't a route step: while it's set the arrow points at it,
-- in the waypoint green, the map draws a green line to it, and the route
-- carries on unchanged underneath. It clears itself when you get there.
-- Returns { goal, point, d, waypoint = true } like choose(), or nil (none set,
-- or it's on another continent).
local wpGoal = { key = "user:wp", title = "Your waypoint", points = {}, kind = "waypoint" }
local wpCache = {}
function N.WaypointChoice(p)
    local w = ns.waypoint and ns.waypoint:Get()
    if not (w and w.map and w.x and p) then return nil end
    if wpCache.map ~= w.map or wpCache.x ~= w.x or wpCache.y ~= w.y then
        local cont, wx, wy = N:ToWorld(w.map, w.x, w.y)
        wpCache = { map = w.map, x = w.x, y = w.y, pt = wx and { map = w.map, x = w.x, y = w.y, cont = cont, wx = wx, wy = wy } }
    end
    local pt = wpCache.pt
    if not pt or pt.cont ~= p.cont then return nil end
    wpGoal.text = "Your waypoint" .. (w.note and (": " .. w.note) or "")
    wpGoal.details = { string.format("You set this at %.1f, %.1f.", w.x * 100, w.y * 100),
                       "Not part of the route: it clears when you get there (or the X in the Flow Router), then the arrow is back on the route." }
    wpGoal.points[1] = pt
    return { goal = wpGoal, point = pt, d = dist(p.wx, p.wy, pt.wx, pt.wy), waypoint = true }
end

-- (26.53.33) The step the arrow would lead to from `p`, by the route's own rules (your waypoint, what you put first, the
-- step kept first), and the whole order: the plan is made if the steps are new. For "What's next?" (InsideView.lua), so the
-- step it names is the one the arrow has when you come out.
-- inline (26.53.55): the caller's work is spread over frames (N.Sliced), and so is the plan's.
function N.NextFrom(p, inline)
    local routed = choose(p, inline and ns.planJob and ns.planJob.On() and "inline" or "now")
    return N.WaypointChoice(p) or routed, N.plan
end

-- Decide where the arrow points: a trail point along a known path, or the
-- goal itself. Returns wx, wy, how ("path"/"direct"), routeLength.
local lastRouteAt = 0
-- Entrances you've walked through (outdoors -> indoors), per continent.
function N:AddEntrance(p)
    local list = ns.db.nav.entrances or {}
    ns.db.nav.entrances = list
    for _, e in ipairs(list) do
        if e.cont == p.cont and dist(e.wx, e.wy, p.wx, p.wy) < 30 then return end
    end
    list[#list + 1] = { cont = p.cont, wx = floor(p.wx), wy = floor(p.wy), map = p.map }
end

-- Is a point inside (a cave or building)? Known once you've walked there:
-- an indoor trail point within 35 yd.
function N:Inside(cont, wx, wy)
    local g = graph(cont)
    if not g.indoor then return false end
    local n = nearestNode(cont, wx, wy, 35)
    return n ~= nil and g.indoor[n] == true
end

-- Nearest known entrance to a point (within 250 yd).
local function entranceNear(cont, wx, wy)
    local best, bestD
    for _, e in ipairs(ns.db.nav.entrances or {}) do
        if e.cont == cont then
            local d = dist(e.wx, e.wy, wx, wy)
            if d < 250 and (not bestD or d < bestD) then best, bestD = e, d end
        end
    end
    return best
end

-- Trails you've walked are used only where they help:
--   * always for a step inside a cave or building while you're outside
--     (straight at it leads on top of the cave): the trail in, or the entrance
--   * outdoors only with "Arrow follows paths you've walked" on, and only a
--     trail at most 1.5x the straight line (it used to take one up to 4x
--     longer, so the arrow wandered off along an old detour)
-- Otherwise the arrow points straight at the step.
local PATH_DETOUR = 1.5
-- (0.35.571) A path you walk again and again is a way you know: it may set off away from the
-- step and be up to this much longer (into Splintertree Post you walk round to its gate).
N.PATH_DETOUR_SURE = 2.5
N.SURE_WALKS = 3   -- walks through a point before it counts as a sure one
-- Pure: is a trail a sure one? Most of its points walked N.SURE_WALKS times or more.
--   nodes: point numbers; w: { [point] = walks } (nil: 1)
function N.SurePath(nodes, w)
    if type(nodes) ~= "table" or #nodes == 0 then return false end
    local sure = 0
    for _, n in ipairs(nodes) do if ((w and w[n]) or 1) >= N.SURE_WALKS then sure = sure + 1 end end
    return sure * 2 >= #nodes
end
local LOOKAHEAD = 35   -- yards: point at the furthest trail point this close, not the next one
function N.TrailWorthIt(trail, direct, inside, sure)
    return trail < direct * (inside and 20 or (sure and N.PATH_DETOUR_SURE) or PATH_DETOUR)
end
-- Along a trail: the furthest point (from idx on) within `ahead` yards of
-- you, so the arrow leads forward instead of back at a point you passed.
-- pts: { {x, y} }, returns an index.
function N.Carrot(pts, idx, px, py, ahead)
    local best = idx
    for i = idx, #pts do
        if dist(px, py, pts[i][1], pts[i][2]) <= ahead then best = i
        elseif i > idx + 1 then break end
    end
    return best
end

-- A trail is followed only while it heads roughly where the step is. A trail
-- up to half again as long as the straight line may set off well to one
-- side, or backwards to its nearest point, before it bends round: "the arrow
-- will point the wrong way for some time and then all of a sudden flip to
-- being right" (0.35.195; trails had become the default that day). In open
-- country the straight line is right; Flow can't see cliffs, so a trail that
-- leads off at a wide angle is more often an old wander than a way round.
-- Steps inside a cave keep their trail whatever its heading.
--   p: you; c: the trail point the arrow would lead to; t: the step
N.TRAIL_HEADING = 60   -- degrees between "along the trail" and "at the step", at most
N.TRAIL_NEAR = 8       -- a trail point this close says nothing about a heading
function N.TrailHeadingOk(px, py, cx, cy, tx, ty, maxDeg)
    local ax, ay, bx, by = cx - px, cy - py, tx - px, ty - py
    local la, lb = math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by)
    if la < N.TRAIL_NEAR or lb < 1 then return true end
    local cos = (ax * bx + ay * by) / (la * lb)
    return cos >= math.cos(math.rad(maxDeg or N.TRAIL_HEADING))
end
-- A trail turned down for its heading isn't worked out again for a while.
local trailOff = { key = nil, till = 0 }

-- "Arrow follows paths you've walked": on unless you turn it off (0.35.172;
-- it was off unless ticked). A trail is only taken when it's at most half
-- again as long as the straight line, so it bends round a cliff you've
-- walked round before without wandering off along an old detour.
function N.TrailsOn() return ns.db.nav.arrowPaths ~= false end

-- Where to walk now to reach one place (pt: { wx, wy }): along a trail
-- you've walked, by a cave's entrance, or straight. key: what the trail is
-- for (a step, or the gate on the way to it), so it's planned again when
-- that changes.
-- (0.35.731) Why the arrow took the way it did (N.howWhy), for the route record: "Stop the Screeching:
-- its way flipped between direct and path, 4 times" said nothing of why. And each place the choice could
-- bounce got some give: close to the step it goes straight under N.NEAR_IN yards and stays straight until
-- N.NEAR_OUT; a trail being followed, planned again after a stray step, is kept while it's up to
-- N.TRAIL_KEEP times the usual limit; a trail turned down for its heading stays down N.TRAIL_OFF_SECS.
N.NEAR_IN, N.NEAR_OUT = 80, 120
N.TRAIL_KEEP = 1.25
N.TRAIL_OFF_SECS = 120
N.howWhy = nil
-- (26.53.18) held: a trail was taken for the step only seconds ago (N.WAY_HOLD): it goes on to N.NEAR_HELD yards. "Close
-- by" was the one thing that broke the hold, and nearly every flip kept since 26.52.94 was it.
N.NEAR_HELD = 40
-- Pure: straight because it's close? d: yards; wasNear: it was straight for being close a moment ago.
function N.CloseEnough(d, wasNear, held)
    return d < (held and N.NEAR_HELD or wasNear and N.NEAR_OUT or N.NEAR_IN)
end
-- (26.52.12) Pure: the way the arrow leads along for a step. goal: the step; way: the quickest way to it
-- (Transit T.Way); foot: the quickest way that starts where you stand (T.WayOnFoot; nil when `way` doesn't
-- start with a cast). -> lead: the way whose flight master or zeppelin tower the arrow leads to (nil: on
-- foot to the step); jump: a way that starts with a cast, for the arrow's words ("Quicker: hearthstone to ...").
--   * A flight master or tower Flow has no spot for isn't a way (0.35.938).
--   * A way that starts with a cast (your hearthstone, a travel spell) is never walked toward, and the arrow
--     doesn't stay on the far step either: it leads along the way on foot, when that has a flight or zeppelin
--     in it, and the cast is offered in words. By Splintertree Post's flight master, the hearthstone came
--     ready and the arrow walked 7,400 yd through the Barrens to Freewind Post's flight master.
--   * A flight step is its flight master: walked to, never flown to (FlightStep.lua).
function N.ArrowWay(goal, way, foot)
    local function leads(w)
        return type(w) == "table" and (w.kind == "fly" or w.kind == "ride") and type(w.point) == "table" and w.point.wx ~= nil
    end
    local key = type(goal) == "table" and tostring(goal.key or "") or ""
    local flightStep = type(goal) == "table" and (goal.kind == "flight" or key:find("^fly:") ~= nil)
    if type(way) ~= "table" or (type(way.point) == "table" and not way.point.wx) then return nil, nil end
    if leads(way) then
        if flightStep then return nil, nil end
        return way, nil
    end
    if way.kind == "fly" or way.kind == "ride" then return nil, nil end   -- (no spot for its flight master)
    if not flightStep and ns.transit and ns.transit.CastFirst and ns.transit.CastFirst(way) and leads(foot) then return foot, way end
    return nil, way
end
-- (26.52.12) Pure: what the arrow says, where it leads and by which way, in one line, with the numbers and the
-- bracketed asides taken out (they change with every step you take). text, sub: the arrow's two lines; target:
-- N.ArrowTarget's answer; fly: N.fly; jump: N.jump; icon: N.travelAct (the hearthstone or a spell in the arrow's place).
-- Twice a player read "Splintertree Post" above the arrow where the saved data had no step from there: the
-- diagnostics couldn't say what was on screen. Now the log can.
function N.ArrowSaid(text, sub, target, fly, jump, icon)
    local function plain(s)
        return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%b()", ""):gsub("%d[%d,%.]*", "#"):gsub("%s+", " "))
    end
    local T = ns.transit
    local way = (type(fly) == "table" and string.format("%s %s to %s", fly.kind == "ride" and tostring(fly.name or "zeppelin") or "fly",
            tostring(fly.from), tostring(fly.to)))
        or "on foot"
    if type(jump) == "table" and T and T.Say then way = way .. "; offered: " .. T.Say(jump) end
    return string.format("\"%s\" / \"%s\" | to %s | way: %s%s", plain(text), plain(sub), tostring(target), way,
        type(icon) == "table" and (" | in the arrow's place: " .. tostring(icon.kind)) or "")
end
-- Logged when it changes (at most once in N.SAID_SECS for the same step, so a flicker shows as where it settled).
N.SAID_SECS, N.SAID_MAX = 3, 400
N.arrowSaid = { n = 0, at = -math.huge }
function N.NoteArrowSaid(key, said, now)
    local st = N.arrowSaid
    if said == st.said then return false end
    if st.key == key and now - st.at < N.SAID_SECS then return false end
    st.said, st.key, st.at, st.n = said, key, now, st.n + 1
    if st.n > N.SAID_MAX then return false end
    ns:Log("nav", "arrow says: " .. said)
    return true
end
-- From update(): the arrow as it stands now. frame: the arrow's; key: its step.
function N.SayNow(frame, key)
    return N.NoteArrowSaid(key, N.ArrowSaid(frame.text:GetText(), frame.sub:GetText(), N.ArrowTarget(N.ride, N.fly, N.via),
        N.fly, N.jump, N.travelAct), GetTime())
end
-- (0.35.936) Pure: what the arrow leads to for the step: someone who carries you ("ride"), a flight
-- master ("fly"), the first gate on the way (by its place), or the step itself.
function N.ArrowTarget(ride, fly, via)
    if ride then return "ride" end
    if fly then return "fly" end
    local gate = type(via) == "table" and type(via.points) == "table" and via.points[1] or nil
    if gate and gate.wx then return string.format("gate %d,%d", gate.wx, gate.wy) end
    return "step"
end
-- (0.35.936) Pure: how near a walked trail must be to start along it: N.TRAIL_START yards, and
-- N.TRAIL_START_KEEP for the step whose trail you were following when it was planned again. The
-- trail is planned again once you're 60 yd off it, and one was only picked up within 40: between
-- the two the arrow let go of a trail beside you and took it again a few steps on ("no trail near
-- you", direct and path).
N.TRAIL_START, N.TRAIL_START_KEEP = 40, 80
function N.TrailStart(had) return had and N.TRAIL_START_KEEP or N.TRAIL_START end
-- (0.35.954) Pure: are you through the way in? was: you were a moment ago; d: yards from it.
N.ENTRANCE_OUT = 60
function N.PastEntrance(was, d, arrived, out)
    return d <= (was and (out or N.ENTRANCE_OUT) or (arrived or ARRIVED))
end
local entrancePast
local nearKey
-- (26.52.7) A margin and a minimum hold on straight or a trail. "arrow: the arrow's way for one step flipped back
-- and forth" x124, still growing: with no trail being followed the way was weighed afresh every second, from
-- whichever trail point was nearest that second, so a trail 1266 yd long against 550 straight was "too long"
-- from one spot and taken from the next (Taiga Wisemane, 23 Dec 21:53), and a trail taken could be dropped the
-- next moment. Now: a trail taken after going straight for the step must be worth it by N.TRAIL_TAKE more than
-- the limit (a trail kept already has N.TRAIL_KEEP of give, so the two make a band, not a line), and once the way
-- has changed for a step it holds N.WAY_HOLD seconds, longer than the record's RW.HOW_SECS, before it changes
-- back, unless something certain decides it (close by, the way in, the trail's end, trails turned off).
N.WAY_HOLD = 12
N.TRAIL_TAKE = 1.15
-- The arrow's way for the step it last led to: { key, how, at } (at: when it last changed; -huge for the first).
local wayOf = { key = nil, how = nil, at = -math.huge }
-- Pure: take this trail? trail, direct: yards; had: a trail is being followed for this step; wasStraight: the
-- way for this step is straight now; heldSecs: seconds since its way last changed (nil: it hasn't). -> yes, and
-- why when that isn't the plain limit ("held": the hold decided; "margin": straight now, so the margin applies).
function N.TakeTrail(trail, direct, inside, sure, had, wasStraight, heldSecs)
    local held = (heldSecs or math.huge) < N.WAY_HOLD
    if had then
        if held then return true, "held" end
        return N.TrailWorthIt(trail / N.TRAIL_KEEP, direct, inside, sure), nil
    end
    if wasStraight and not inside then   -- (a step indoors keeps its trail in: 0.35.951)
        if held then return false, "held" end
        return N.TrailWorthIt(trail * N.TRAIL_TAKE, direct, inside, sure), "margin"
    end
    return N.TrailWorthIt(trail, direct, inside, sure), nil
end
-- Pure: does a trail lead toward the step for its first stretch? pts: { {x, y} } from where it starts; px, py:
-- you; tx, ty: the step. Weighed where the arrow would lead now (ahead yards on) and twice as far on: a trail
-- whose bend leads away a few steps on was taken, then dropped "at a wide angle" a moment later.
function N.TrailLeadsOk(pts, px, py, tx, ty, ahead)
    ahead = ahead or LOOKAHEAD
    for _, far in ipairs({ ahead, ahead * 2 }) do
        local i = N.Carrot(pts, 1, px, py, far)
        local q = pts[i]
        if q and not N.TrailHeadingOk(px, py, q[1], q[2], tx, ty) then return false end
    end
    return true
end
-- Pure: the way to keep after a step's arrow is worked out. -> the new record (a change of way for the same step
-- starts its hold; another step starts again with no hold).
function N.NextWay(was, key, how, now)
    if not (was and was.key == key) then return { key = key, how = how, at = -math.huge } end
    if was.how == how then return was end
    return { key = key, how = how, at = now }
end
function N.WayOf() return wayOf end
-- (26.53.18) Pure: would you be off this trail again in a moment? "direct: close by (after path: a trail you've walked;
-- before that direct: no trail to it; about 100 yd away)", six flips in a day: near a step a trail came within reach at
-- 100 yd or so, was taken, and at N.NEAR_IN the arrow went straight anyway. So a trail is worth turning onto only when it
-- leads for longer than a way holds (N.WAY_HOLD), at the speed you travel: mounted that's twice as far as on foot.
-- nodes: point numbers from where it starts; xs, ys: the points; px, py: you; tx, ty: the step. -> yes, the yards it leads
function N.TrailSoonOver(nodes, xs, ys, px, py, tx, ty, speed)
    local enough = math.max(tonumber(speed) or 0, N.RUN_SPEED) * N.WAY_HOLD
    local led, x, y = 0, px, py
    for _, n in ipairs(nodes or {}) do
        if dist(x, y, tx, ty) < N.NEAR_IN then break end
        led = led + dist(x, y, xs[n], ys[n])
        if led >= enough then return false, led end
        x, y = xs[n], ys[n]
    end
    return true, led
end
-- (26.52.38) Pure: is this trail no use to someone already going straight? One that would be walked in less than
-- the hold (N.TRAIL_SHORT yards) and is about as long as straight says nothing straight doesn't, and it ends in
-- seconds, so the arrow went straight, along it, and straight again: "Fly from Thunder Bluff to Ratchet: direct:
-- the trail ends here (after path: a trail you've walked)", at the flight master, 24 Dec 08:50. A step indoors has
-- neither the hold nor the margin above, so nothing else stopped it there. A short trail that goes round something
-- (a door on the other side) is clearly longer than straight, and is still taken.
N.TRAIL_SHORT, N.TRAIL_SAME = 90, 1.25
N.mustTrail = nil      -- (26.52.50) the step your trail is the only way to: a city walked into, no lift or gate learned
N.MUST_START = 300     -- yards to walk to that trail
function N.TrailTellsNothing(trail, direct, how)
    return how == "direct" and trail < N.TRAIL_SHORT and trail <= direct * N.TRAIL_SAME + SPACING
end
-- (26.52.47) With no trail being followed the arrow looked for one every second, and turned the same one down
-- every second ("too long", "no trail to it"): 5 ms of each second near Thunder Bluff on 26.52.40, where
-- 26.52.36, flying from there, spent 0.8. The dearer the last look, the longer until the next: a second for
-- each N.LOOK_PER points it went through, N.LOOK_MAX at most. A new step, another continent, a changed network
-- or a trail just left are looked at as before.
N.LOOK_PER, N.LOOK_MAX = 300, 12
N.looked = nil   -- the last look that found nothing to follow: { key, cont, gen, at, points, why }
-- Pure: seconds until a trail is looked for again (0: now)
function N.LookWait(last, key, cont, gen, now)
    if not last or last.key ~= key or last.cont ~= cont or last.gen ~= gen then return 0 end
    return math.max(0, last.at + math.min(N.LOOK_MAX, (last.points or 0) / N.LOOK_PER) - now)
end
-- No trail to follow: by the way in for a step indoors, else straight at it.
function N.Straight(p, pt, direct, key, inside)
    local e = inside and entranceNear(p.cont, pt.wx, pt.wy)
    if e then
        -- (0.35.954) Through the way in: straight on, and it stays so until you're well away from it again
        -- (N.PastEntrance). At ARRIVED yards exactly the arrow swapped between the way in and the step
        -- as you stood there ("entrance" and "direct", 13 Dec 10:59 and 12:04).
        local past = N.PastEntrance(entrancePast == key, dist(p.wx, p.wy, e.wx, e.wy))
        entrancePast = past and key or nil
        if not past then N.howWhy = "the way in" return e.wx, e.wy, "entrance", direct end
        N.howWhy = "past the way in"
    end
    return pt.wx, pt.wy, "direct", direct
end
-- (26.53.222) The search for a trail, a few ms a frame. "arrow + minimap (2/s): one run took 50 ms or more", 54 of its 60 ms the
-- trail (1 Jan): a search that finds no way looks at every point it can reach first, thousands of them, all in the arrow's own
-- turn. It begins at once, so a short one is done as before; a longer one goes on in the next frames (P.Spread), and until it's
-- done the arrow keeps the trail it's on, or points as it would without one. -> { key, cont, gen, td, must, over, got = { nodes, length, points, td } }
N.LOOK_ROW = "arrow: looking along your trails"
function N.LookForTrail(key, cont, s, t, td, pt, must, lean)
    local L = { key = key, cont = cont, gen = N.graphVersion[cont] or 0 }
    local function find(rest)
        if must then return { N.TrailToAny(cont, s, pt.wx, pt.wy, 80, rest, lean) } end
        local nodes, length, points = astar(cont, s, t, rest, lean)
        return { nodes, length, points, td }
    end
    L.must = must
    if not ns.planJob.On() then L.over, L.got = true, find() return L end
    local first = true
    L.job = ns.perf.Spread(N.LOOK_ROW, find, function(ok, got)
        L.over, L.got = true, ok and got or { nil, nil, N.LOOK_PER * N.LOOK_MAX }   -- (an error: told by P.Spread, and no trail for a while)
    end, function(_, go, h)
        if first then first = false; go() else ns.turns.Next(go, h) end
    end)
    return L
end
-- Is this the search for the way asked for now? One for another step, or along trails that have changed since, is dropped.
function N.StillLooking(key, cont, stale)
    local L = N.looking
    if not L then return nil end
    if stale and L.key == key and L.cont == cont and L.gen == (N.graphVersion[cont] or 0) then return L end
    if L.job then L.job.Stop() end
    N.looking = nil
    return nil
end

local function steerTo(p, pt, direct, key, inside)
    N.wayLooking = nil
    if not inside and not N.TrailsOn() then route = nil; N.howWhy = "trails off" return pt.wx, pt.wy, "direct", direct end
    local held = route ~= nil and route.goalKey == key and not route.ended and wayOf.key == key and wayOf.how == "path"
        and GetTime() - wayOf.at < N.WAY_HOLD
    if not inside and N.CloseEnough(direct, nearKey == key, held) then
        route, nearKey, N.howWhy = nil, key, "close by"
        return pt.wx, pt.wy, "direct", direct
    end
    nearKey = nil

    local now = GetTime()
    local stale, staleWhy = N.RouteStale(route, key, p.cont, graph(p.cont), N.graphVersion[p.cont])
    -- (26.52.16) A trail whose network changed under it numbers points that are gone or moved: dropped at
    -- once (the 1 s wait for a new one below would still have read it). N.NetworkChanged drops it first;
    -- this is for a network replaced without telling. A trail from another continent goes the same way.
    if staleWhy == "continent" then route = nil   -- (its numbers are another continent's points)
    elseif staleWhy == "step" then
        -- (26.52.38) The last step's trail isn't this one's: for up to a second, until the look below, the arrow
        -- led along it, and at its end said "the trail ends here" of a step it never went to.
        route = nil
        N.howWhy = "a new step: a trail is looked for in a moment"
    elseif staleWhy == "network" then
        ns:Log("nav", string.format("a trail to %s dropped: continent %s's network was replaced unannounced (last change: %s)",
            tostring(key), tostring(p.cont), tostring(N.netWhy[p.cont] or "none since the reload")))
        route = nil
    end
    if route and not stale then
        local g = graph(p.cont)
        local w = route.nodes[route.idx]
        -- Off the path? Re-plan (at most every 3s).
        if w and dist(p.wx, p.wy, g.x[w], g.y[w]) > 60 and (now - lastRouteAt > 3 or (N.looking and N.looking.key == key)) then stale = true end
    end
    local L = N.StillLooking(key, p.cont, stale)
    local had = route ~= nil and route.goalKey == key   -- (following one for this step: it keeps a little give)
    if not L and stale and now - lastRouteAt > 1 then
        lastRouteAt = now
        local gen = N.graphVersion[p.cont] or 0
        if not had and N.LookWait(N.looked, key, p.cont, gen, now) > 0 then
            N.howWhy = N.looked.why
            return N.Straight(p, pt, direct, key, inside)
        end
        N.looked = nil
        -- (26.52.50) Into a city by your own trails (Gates.lua G.CityWalked): the trail is the way, however long and
        -- however it starts, and you may have to walk to it. Straight at Thunder Bluff is a cliff.
        local must = N.mustTrail == key
        local s = not (trailOff.key == key and now < trailOff.till) and nearestNode(p.cont, p.wx, p.wy, must and N.MUST_START or N.TrailStart(had)) or nil
        local t, td = nearestNode(p.cont, pt.wx, pt.wy, 80)
        N.howWhy = (trailOff.key == key and now < trailOff.till) and "the trail led off at a wide angle"
            or (not s and "no trail near you") or (not t and "no trail near the step") or "no trail to it"
        if s and t and s ~= t then L = N.LookForTrail(key, p.cont, s, t, td, pt, must, N.KeptWay(key, p.cont, p.wx, p.wy)) else route = nil end
    end
    if L and not L.over then
        N.looking, N.wayLooking = L, true
        if not route then
            N.howWhy = "looking along your trails"
            return N.Straight(p, pt, direct, key, inside)
        end
    elseif L then
        N.looking = nil
        local must, gen = L.must, L.gen
        local nodes, length, points, td = L.got[1], L.got[2], L.got[3], L.got[4]
        if points == false then   -- (a drop was learned while it looked: looked for again in a moment, nothing chosen)
            N.wayLooking = true
            if not route then N.howWhy = "looking along your trails" end
        else
            route, N.howWhy = nil, "no trail to it"
            local sure = nodes and (must or N.SurePath(nodes, graph(p.cont).w))
            local trail = length and (length + (td or 0)) or nil
            -- (26.52.7) With a margin and a hold (N.TakeTrail), and only one that leads toward the step at first.
            local mine = wayOf.key == key
            local take, takeWhy = false, nil
            if nodes then
                take, takeWhy = N.TakeTrail(trail, direct, inside, sure, had, mine and wayOf.how ~= "path",
                    (mine and wayOf.at > -math.huge) and (now - wayOf.at) or nil)
                if must then take, takeWhy = true, nil end
            end
            local nothing = take and not had and N.TrailTellsNothing(trail, direct, mine and wayOf.how or nil)
            if nothing then take = false end
            local brief = false
            if take and not (had or inside or must) then
                local g = graph(p.cont)
                brief = N.TrailSoonOver(nodes, g.x, g.y, p.wx, p.wy, pt.wx, pt.wy, N.TravelSpeed())
                if brief then take = false end
            end
            local leads = true
            if take and not had and not inside and not sure then
                local g, pts = graph(p.cont), {}
                for i = 1, math.min(#nodes, 12) do pts[i] = { g.x[nodes[i]], g.y[nodes[i]] } end
                leads = N.TrailLeadsOk(pts, p.wx, p.wy, pt.wx, pt.wy)
            end
            if take and leads then
                route = { goalKey = key, cont = p.cont, nodes = nodes, idx = 1,
                          length = trail, sure = sure, gen = N.graphVersion[p.cont] or 0, xs = graph(p.cont).x,
                          swim = ns.water.Ahead(p.cont, graph(p.cont), nodes) }
                N.KeepWay(key, p.cont, graph(p.cont), nodes)
            elseif take then
                trailOff.key, trailOff.till = key, now + N.TRAIL_OFF_SECS
                N.howWhy = "the trail led off at a wide angle"
            elseif nothing then
                N.howWhy = "a short trail, no different from straight"
            elseif brief then
                N.howWhy = "a trail that ends, or comes close by, within seconds"
            elseif nodes and takeWhy == "held" then
                N.howWhy = string.format("kept straight: the way changed under %d s ago", N.WAY_HOLD)
            elseif nodes then
                N.howWhy = string.format("the trail is too long (%d yd against %d straight)%s", trail, direct,
                    takeWhy == "margin" and " [a trail taken after going straight needs a margin]" or "")
            end
            if not route then N.looked = { key = key, cont = p.cont, gen = gen, at = now, points = points, why = N.howWhy } end
        end
    end
    if not route then return N.Straight(p, pt, direct, key, inside) end

    local g = graph(p.cont)
    -- Advance along the path; also jump ahead if a later point is already closer.
    local bestIdx, bestD = route.idx, nil
    for i = route.idx, math.min(#route.nodes, route.idx + 6) do
        local n = route.nodes[i]
        local d = dist(p.wx, p.wy, g.x[n], g.y[n])
        if not bestD or d < bestD then bestIdx, bestD = i, d end
    end
    route.idx = bestIdx
    local n = route.nodes[route.idx]
    while n and dist(p.wx, p.wy, g.x[n], g.y[n]) < ARRIVED and route.idx < #route.nodes do
        route.idx = route.idx + 1
        n = route.nodes[route.idx]
    end
    -- (0.35.954) Once at the trail's end, straight in for as long as this trail is the one kept: at ARRIVED
    -- yards from its last point the arrow swapped between the trail and the step with each step you took
    -- ("direct: the trail ends here" and "path", three times in two seconds, 13 Dec 11:08 and 12:05).
    if route.ended or (route.idx >= #route.nodes and dist(p.wx, p.wy, g.x[n], g.y[n]) < ARRIVED) then
        route.ended = true
        N.howWhy = "the trail ends here"
        return pt.wx, pt.wy, "direct", direct   -- end of known trail: head straight in
    end
    -- Lead forward: the furthest trail point within LOOKAHEAD yards.
    local pts = {}
    for i = route.idx, math.min(#route.nodes, route.idx + 12) do
        local m = route.nodes[i]
        pts[#pts + 1] = { g.x[m], g.y[m] }
    end
    local ahead = route.idx + N.Carrot(pts, 1, p.wx, p.wy, LOOKAHEAD) - 1
    n = route.nodes[ahead] or n
    -- Leading well away from where the step is: not this trail. Straight at
    -- the step, and the trail isn't tried again for a while.
    -- (0.35.571: a sure path keeps its way even when it starts off away from the step.)
    -- (26.52.7) Not while the trail holds after a change of way (N.WAY_HOLD): it was checked to lead toward the
    -- step when it was taken (N.TrailLeadsOk), and a bend for a few steps isn't worth a flip.
    local holding = wayOf.key == key and wayOf.how == "path" and now - wayOf.at < N.WAY_HOLD
    if not inside and not route.sure and not holding and not N.TrailHeadingOk(p.wx, p.wy, g.x[n], g.y[n], pt.wx, pt.wy) then
        if trailOff.key ~= key then
            ns:Log("nav", string.format("a trail to %s (%d yd, %d straight) leads off at a wide angle: pointing straight at it",
                tostring(key), route.length or 0, direct or 0))
        end
        trailOff.key, trailOff.till = key, now + N.TRAIL_OFF_SECS
        route = nil
        N.howWhy = "the trail led off at a wide angle"
        return pt.wx, pt.wy, "direct", direct
    end
    N.howWhy = "a trail you've walked"
    return g.x[n], g.y[n], "path", route.length
end
N._steerTo = steerTo   -- (tests)
function N._LookNow() lastRouteAt = 0 end   -- (tests: not within a second of your own arrow's last look)
-- (26.52.50) The trail to a spot by whichever of the points near it can be reached: the bank in Thunder Bluff has a
-- few points beside it that no trail joins, and with only the nearest asked it was "no trail to it".
-- -> nodes, length, points looked at, yards from the trail's end to the spot
function N.TrailToAny(cont, s, x, y, radius, rest, lean)
    local g, near, looked = graph(cont), {}, 0
    for i = 1, #g.x do
        local d = dist(x, y, g.x[i], g.y[i])
        if d <= radius and i ~= s then near[#near + 1] = { i, d } end
    end
    table.sort(near, function(a, b) return a[2] < b[2] end)
    for i = 1, math.min(#near, N.TRAIL_ENDS) do
        local nodes, length, points = astar(cont, s, near[i][1], rest, lean)
        if points == false then return nil, nil, false, nil end   -- (the network changed while it stood still)
        looked = looked + (points or 0)
        if nodes then return nodes, length, looked, near[i][2] end
    end
    return nil, nil, looked, nil
end
N.TRAIL_ENDS = 12
-- The yards of swimming still to come on the trail the arrow follows (nil: none known).
function N.SwimAhead() return route and route.swim and route.swim[route.idx] or nil end

-- (0.35.785) Pure: the walk to a step, in yards, for weighing a flight against it: by the gates when
-- the step is in another region and Flow knows the way (via: Gates.Via's answer), else the straight
-- line. (0.35.814) A walled place Flow knows no way out of on foot (via.unknown: a druid who only ever
-- flew in and out of Thunder Bluff) counts the long way round, Gates.UnknownWalk, as the planner does.
-- It was the straight line: from the top of Thunder Bluff to Desolace, 1,840 yd "on foot" over the mesa
-- and the mountains beat the flight to Shadowprey (141% of that walk), and the arrow pointed at the cliff.
-- (26.51.25) Now one measure for every part of Flow that weighs a walk: Gates.lua G.Measure.
function N.GateWalk(direct, via)
    if ns.gates and ns.gates.Measure then return ns.gates.Measure(via, direct) end
    return direct
end
-- (26.52.21) THE walk to a step for every caller that weighs it against a flight, a ride or a cast: the arrow,
-- the flight step, the words of a flight (N.AirRoute) and the diagnostics (Gates.lua G.Estimate). Each worked its own from its
-- own straight line and G.Via; from Thunder Bluff's flight master the walk to one step read 22m 50s at the
-- arrow and 6m 25s at the flight step's look a minute later. -> yards, via, how (the kind and who asked, for
-- the "walk or fly" line); who: "the arrow", "the flight step", ...
N.walkSaid = {}   -- [who] = the last estimate's words, for "--- transit"
function N.WalkEstimate(p, pt, who)
    if not (p and pt and p.wx and pt.wx and p.cont == pt.cont) then return nil, nil, nil end
    local straight = dist(p.wx, p.wy, pt.wx, pt.wy)
    local G = ns.gates
    if not (G and G.Estimate) then return straight, nil, "the straight line" end
    local ok, yards, kind, via = pcall(G.Estimate, p, pt, straight)
    if not ok then return straight, nil, "the straight line (the estimate failed)" end
    local how = string.format("%s: %s, %d yd (straight %d)", tostring(who or "?"), tostring(kind), math.floor((yards or straight) + 0.5), math.floor(straight + 0.5))
    N.walkSaid[who or "?"] = how
    return yards or straight, via, how
end

-- Where the arrow points for this step. Returns wx, wy, how, yards:
--   "direct"    straight at the step
--   "path"      along a trail you've walked
--   "entrance"  to the way into the cave or building the step is in
--   "gate"      to the way into another region (Gates.lua: the lift up
--               Thunder Bluff, the pass into the next zone), then on
-- (0.35.949) The parts of "the way there" for /flow perf, on the arrow's own row: it was 50 ms at worst on
-- 0.35.945 and nothing said whether that was the travel spells, a ride, the gates, the flights or a trail.
-- (26.53.105) Only these parts, no "the way there" for all of them together beside them: the sum is always the longest, so
-- Flow Problems named it (39 ms of 65, 30 Dec) and never the part. What isn't a part of its own is "the rest".
local wayMark = ns.perf.Marker(N.ARROW_ROW)
local function steerTimed(p, pt, direct, key, inside)
    wayMark("the way: the rest (a flight master's gate, a giver's path, inside or not)")
    local wx, wy, how, len = steerTo(p, pt, direct, key, inside)
    -- (26.52.7: the way's hold; 26.53.222: where the arrow points while a trail is looked for is no way chosen)
    if not N.wayLooking then wayOf = N.NextWay(wayOf, key, how, GetTime()) end
    wayMark("the way: a trail you've walked (or straight)")
    return wx, wy, how, len
end
-- (0.35.951) "Is the step indoors while you're outside?" decides between two rules: a trail in (never
-- straight at a cave from on top of it), or straight at a step under N.NEAR_IN yards. The game's answer
-- to "are you indoors" changes back and forth in a doorway and under a half roof, so right at the step
-- the arrow went straight, along the trail, and straight again within seconds: every flip kept since
-- 0.35.936 was "direct: close by" against "path: a trail you've walked" with the step under 50 yd away
-- (Sovik in Orgrimmar, 13 Dec 09:23; Teleport: Moonglade, 12 Dec 22:29 and 22:42), and under 50 yd only
-- an indoor step is given a trail (neither step has a walking giver, the other way to one). Now the
-- answer for a step changes only once the new reading has
-- stood N.INSIDE_SECS, longer than the RW.HOW_SECS within which a change back counts as a flip.
-- Pure. h: { key, val, want, since } (kept between calls); reading: true / false now. -> the answer to go by
N.INSIDE_SECS = 12
function N.InsideHeld(h, key, now, reading, secs)
    if h.key ~= key then
        h.key, h.val, h.want, h.since = key, reading, nil, now
        return reading
    end
    if reading == h.val then h.want = nil return h.val end
    if h.want ~= reading then h.want, h.since = reading, now end
    if now - h.since >= (secs or N.INSIDE_SECS) then h.val, h.want = reading, nil end
    return h.val
end
local insideHeld = {}
-- (26.53.18) At a gate, the way in's rule (N.PastEntrance): from ARRIVED yards straight on to the step, and it stays so until you're
-- well away from the gate again. At exactly ARRIVED yards the arrow swapped between the gate and the step with each step
-- you took ("Kill Dalaran Shield Guard ...: direct and gate, 5 times", fighting beside one, 27 Dec 09:32 to 09:48).
-- was: the gate you were through a moment ago (nil: none); key: what the way is for. -> through it?, what to keep
function N.ThroughGate(was, key, gate, d)
    local id = string.format("%s:%d,%d", tostring(key), gate.wx, gate.wy)
    local past = N.PastEntrance(was == id, d)
    return past, past and id or nil
end
local gatePast
-- For the route record (RW.NoteHow): the why, with what the choice of rule went by.
function N.HowWhyFull(why, inside, lead)
    if not why then return nil end
    local bits = {}
    if inside then bits[#bits + 1] = inside end
    if lead then bits[#bits + 1] = "along the giver's path" end
    return #bits > 0 and (why .. " [" .. table.concat(bits, "; ") .. "]") or why
end
local function steer(p, choice)
    local pt = choice.point
    local direct = choice.d
    N.leadHint, N.howInside, N.wayLooking = nil, nil, nil
    wayMark()
    -- A step a cast away (Teleport: Moonglade): the panel and the arrow say so.
    local TS = ns.travelSpells
    if TS then
        local spell = TS.Spell(p, pt)
        N.port, N.portHint = spell and spell.name or nil, TS.Hint(p, pt)
    end
    -- Out of a zone someone carries you from (a druid in Moonglade): the
    -- arrow leads to them, and says who to talk to (Rides.lua).
    local RD = ns.rides
    local way, named
    wayMark("the way: a cast (your travel spells)")
    if RD then way, named = RD.Way(p, pt) end
    wayMark("the way: someone who carries you")
    N.ride, N.rideHint = way, RD and RD.HintOf(way or named) or nil
    if way then
        N.via, N.fly, N.jump = nil, nil, nil
        N.rideFor = choice.goal.flightFor or choice.goal.key   -- (26.53.184: taken, it holds this step first; a flight step's: the one it's for)
        local wx, wy, how, len = steerTimed(p, way.point, way.toNpc, choice.goal.key .. ":ride", false)
        if how == "path" then return wx, wy, "path", len end
        return wx, wy, "ride", way.toNpc
    end
    -- Quicker by flight (0.35.422): the arrow leads to the flight master, and
    -- says where to fly. It only said "by air" in small text and pointed
    -- straight at the step (Camp Taurajo to the Crossroads, on foot). A flight
    -- master inside a walled place only counts from inside it (Transit.lua).
    -- (0.35.424: the way may start with a cast instead, your hearthstone or a
    -- travel spell: then the arrow's line says so, N.jump, and the arrow stays
    -- on the step. A flight master inside a walled place you're outside of:
    -- by its gate. 26.52.12: unless a way that starts where you stand has a flight in it, N.ArrowWay.)
    N.fly, N.jump = nil, nil
    local TR = ns.transit
    -- (0.35.785) The walk the flight is weighed against goes by the gates, as the arrow would walk it.
    -- "I'm in Zoram'gar Outpost ... it's not telling me to use the Flight Master. And it has me going
    -- to do The Den, over in the Stonetalon Mountains, which means I'd have to walk all the way down
    -- through Ashenvale, around." The walk was priced as the straight line over the mountains (1299 yd,
    -- two minutes), while the arrow's own way on foot went by the Barrens (9,900 yd, 17 minutes): flying
    -- to Sun Rock Retreat never came close.
    -- (26.52.21) By the one walk estimate every caller uses (N.WalkEstimate), said on the "walk or fly" line.
    local walkYd, via, walkHow = N.WalkEstimate(p, pt, "the arrow")
    walkYd = walkYd or direct
    wayMark("the way: the gates between zones")
    local quickest = TR and TR.Way(p, pt, walkYd, walkHow) or nil
    -- (26.52.12) A way that starts with a cast: the arrow leads along the way that starts where you stand.
    local foot = quickest and TR.CastFirst and TR.CastFirst(quickest) and TR.WayOnFoot and TR.WayOnFoot(p, pt, walkYd) or nil
    wayMark("the way: walk or fly, weighed")
    local fly, jump = N.ArrowWay(choice.goal, quickest, foot)
    if jump then
        N.jump = jump
        N.jumpFor = choice.goal.key  -- (0.35.631: a hearthstone cast now holds this step first)
    end
    if fly then
        local target = fly.point
        local viaM = ns.gates and target.map and ns.gates.Via(p, target) or nil
        local gate = viaM and viaM.points and viaM.points[1]
        if gate then
            local past
            past, gatePast = N.ThroughGate(gatePast, choice.goal.key .. ":fly", gate, dist(p.wx, p.wy, gate.wx, gate.wy))
            if not past then target = gate end
        end
        local toMaster = (gate and viaM.yards) or dist(p.wx, p.wy, fly.point.wx, fly.point.wy)
        fly.toMaster = toMaster
        N.fly, N.via = fly, nil
        N.flyFor = choice.goal.key   -- (0.35.631: a flight taken now holds this step first, N.Commit)
        local wx, wy, how, len = steerTimed(p, target, dist(p.wx, p.wy, target.wx, target.wy), choice.goal.key .. ":fly", false)
        if how == "path" then return wx, wy, "path", len end
        return wx, wy, "fly", toMaster
    end
    -- The step is in another region: by a gate you've used, never straight
    -- through the cliff. The gate is where to walk to until you're through.
    -- (via: worked out above, for the walk the flight is weighed against.)
    -- A walled place with no way known on foot: a flight path is a way too.
    -- When flying from a flight master you know gets you nearer, the arrow
    -- leads to that flight master.
    N.mustTrail = via and via.walked and not (via.points and via.points[1]) and choice.goal.key or nil
    if via and via.unknown and not via.walked then
        local air = N.AirRoute(p, pt, direct)
        local node = air and ns.db.flights and ns.db.flights[air.from]
        if node and node.wx and node.cont == p.cont then
            via = ns.gates.WithAir(via, air, node, dist(p.wx, p.wy, node.wx, node.wy))
        end
    end
    N.via = via
    local gate = via and via.points[1]
    if gate then
        local toGate = dist(p.wx, p.wy, gate.wx, gate.wy)
        local past
        past, gatePast = N.ThroughGate(gatePast, choice.goal.key, gate, toGate)
        if not past then
            local wx, wy, how = steerTimed(p, gate, toGate, choice.goal.key .. ":gate", false)
            return wx, wy, how == "path" and "path" or "gate", via.yards
        end
    end
    -- (0.35.873) A walking giver's step where their path starts: along their path when it's on the way
    -- (you may meet them on it), WhoGives.lua WG.LeadFor.
    local WG = ns.whoGives
    if WG and WG.LeadFor and choice.goal.leadPath then
        local okL, lead, words = pcall(WG.LeadFor, choice.goal, p, pt)
        if okL and lead then
            N.leadHint = words
            local wx, wy, how = steerTimed(p, lead, dist(p.wx, p.wy, lead.wx, lead.wy), choice.goal.key .. ":lead", false)
            return wx, wy, how, direct
        end
    end
    -- A step inside a cave while you're outside: never straight at it (that
    -- leads on top of the cave). Follow a trail in, or head for the entrance.
    -- (0.35.951) Held (N.InsideHeld): the reading changes as you stand in a doorway, and with it the rule.
    local reading = (not (IsIndoors and IsIndoors()) and N:Inside(p.cont, pt.wx, pt.wy)) and true or false
    local inside = N.InsideHeld(insideHeld, choice.goal.key, GetTime(), reading)
    N.howInside = inside and (reading and "the step is indoors, you're outside" or "the step is indoors, you were outside a moment ago")
        or (reading and "the step is indoors, you've only just stepped out") or nil
    return steerTimed(p, pt, direct, choice.goal.key, inside)
end
-- (tests) The same for a made-up step, with nothing kept of it: your own trail and holds are as they were after.
function N._steer(p, choice)
    local r, w, h, g, L = route, wayOf, insideHeld, gatePast, N.looking
    local kept = N.kept
    route, wayOf, insideHeld, gatePast, N.looking, N.kept = nil, { at = -math.huge }, {}, nil, nil, nil
    local ok, err = pcall(steer, p, choice)
    route, wayOf, insideHeld, gatePast, N.looking, N.kept = r, w, h, g, L, kept
    if not ok then error(err, 0) end
end

-- The places a leg of the route passes between its two ends ({ cont, wx,
-- wy } each), or nil when it's a straight line. For the world map's dotted
-- path, which follows the way you'd really walk (0.35.172).
--   live: the leg from you to your next step: the arrow's own way now (the
--         trail it follows, the gate it heads for). Other legs: their gates.
N.LEG_POINTS = 60   -- at most this many trail points a leg (a long trail is thinned)

-- (0.35.571) Every leg on the world map along the paths you've walked, not just the
-- arrow's own ("I would really love to see our routes start suggesting that we walk those
-- paths. I don't want to see those as steps, but I do want to see the walking ants and the
-- arrow kind of pointing along those paths"). The same rules as the arrow's (at least 80 yd,
-- at most half again the straight line); each leg's trail is worked out once per network.
local legCache, legCacheN = {}, 0
N.LEG_CACHE = 200
-- wait (26.53.143): asked before a search for a leg not worked out yet; true: not now (-> nil: the caller knows it
-- isn't the answer, it said so). rest: the search is spread over frames (astar).
function N.TrailLeg(a, b, wait, rest)
    if not (a and b and a.wx and b.wx and a.cont and a.cont == b.cont and N.TrailsOn()) then return nil end
    local direct = dist(a.wx, a.wy, b.wx, b.wy)
    if direct < 80 then return nil end
    local g = graph(a.cont)
    local s, sd = nearestNode(a.cont, a.wx, a.wy, 40)
    local t, td = nearestNode(a.cont, b.wx, b.wy, 80)
    if not (s and t) or s == t then return nil end
    local key = table.concat({ a.cont, s, t, #g.x, N.graphVersion and N.graphVersion[a.cont] or 0 }, ":")
    local hit = legCache[key]
    if hit ~= nil then return hit or nil end
    if wait and wait() then return nil end
    local out = false
    local nodes, length, looked = astar(a.cont, s, t, rest)
    if looked == false then return nil end   -- (the network changed under it: asked again)
    if nodes and N.TrailWorthIt(length + (sd or 0) + (td or 0), direct, false, N.SurePath(nodes, g.w)) then
        out = {}
        local step = math.max(1, math.ceil(#nodes / N.LEG_POINTS))
        for i = 1, #nodes, step do out[#out + 1] = { cont = a.cont, wx = g.x[nodes[i]], wy = g.y[nodes[i]] } end
    end
    if legCacheN >= N.LEG_CACHE then legCache, legCacheN = {}, 0 end
    legCache[key], legCacheN = out, legCacheN + 1
    return out or nil
end

-- (0.35.610) How far b is from a along the paths you've walked, in yards (nil: your paths don't join
-- them), and how far it is by what it takes you: a swim counts as the dry ground you'd cover meanwhile (26.53.225). -> that,
-- the plain yards. "It's suggesting that I go into Stonetalon Mountains, and I don't even think there's a passage
-- through those mountains ... if it follows the path back, it would know that going back to Splintertree
-- Post, there's a repair person there." For Nearest... (Services.lua).
-- rest (26.53.291): called on the way, for a search spread over frames; its trails changed meanwhile: nil, as when they don't join.
function N.PathYards(a, b, rest)
    if not (a and b and a.wx and b.wx and a.cont and a.cont == b.cont and N.TrailsOn()) then return nil end
    local s, sd = nearestNode(a.cont, a.wx, a.wy, 60)
    local t, td = nearestNode(a.cont, b.wx, b.wy, 80)
    if not (s and t) then return nil end
    if s == t then return (sd or 0) + (td or 0), (sd or 0) + (td or 0) end
    local nodes, length, _, cost = astar(a.cont, s, t, rest)
    if not nodes then return nil end
    local off = (sd or 0) + (td or 0)
    return cost + off, length + off
end

-- (0.35.649) Pure: is a dotted way from a to b along these points one to draw? It must end near b and be
-- at most N.LEG_DETOUR times the straight line. "Paths going all over the place, marching ants ... I need
-- it going from me to my next stop": the arrow's trail ran far past a step 589 yd away. -> ok, its yards
N.LEG_DETOUR, N.LEG_END = 1.8, 120
function N.LegSane(a, b, pts)
    if not (a and b and a.wx and b.wx and pts and #pts > 0) then return true, 0 end
    local len, px, py = 0, a.wx, a.wy
    for _, p in ipairs(pts) do
        if p.wx then len = len + dist(px, py, p.wx, p.wy); px, py = p.wx, p.wy end
    end
    local tail = dist(px, py, b.wx, b.wy)
    local direct = dist(a.wx, a.wy, b.wx, b.wy)
    return tail <= N.LEG_END and (len + tail) <= math.max(direct * N.LEG_DETOUR, direct + 60), len + tail
end
N.legDropped = {}   -- (a field, not a local: this file is near the 200 locals a chunk may hold)
function N.LegVia(a, b, live, wait)
    local out
    if not live then out = N.TrailLeg(a, b, wait) end   -- (0.35.571: the other legs along your paths too)
    if live and route and N.how == "path"
        and not N.RouteStale(route, route.goalKey, route.cont, graph(route.cont), N.graphVersion[route.cont]) then
        local g = graph(route.cont)
        local n = #route.nodes - route.idx + 1
        local step = math.max(1, math.ceil(n / N.LEG_POINTS))
        out = {}
        for i = route.idx, #route.nodes, step do
            local node = route.nodes[i]
            out[#out + 1] = { cont = route.cont, wx = g.x[node], wy = g.y[node] }
        end
    end
    -- (0.35.649) A trail that doesn't end at this step, or wanders far round: the straight line instead.
    if out and #out > 0 then
        local ok, yards = N.LegSane(a, b, out)
        if not ok then
            local k = tostring(b and b.wx) .. ":" .. tostring(b and b.wy)
            if not N.legDropped[k] then
                N.legDropped[k] = true
                ns:Log("nav", string.format("map: the dotted way to a step %d yd off ran %d yd along trails (%s): drawn straight",
                    math.floor(dist(a.wx, a.wy, b.wx, b.wy)), math.floor(yards or 0), live and "the arrow's trail" or "a trail"))
            end
            out = nil
        end
    end
    -- To someone who carries you (a flight out of Moonglade): the walk ends
    -- at them; the rest is by air.
    if live and N.ride and N.ride.point then
        local pt, lastPt = N.ride.point, out and out[#out]
        out = out or {}
        if not lastPt or dist(lastPt.wx, lastPt.wy, pt.wx, pt.wy) > ARRIVED then
            out[#out + 1] = { cont = pt.cont, wx = pt.wx, wy = pt.wy }
        end
        return out
    end
    -- To a flight master (0.35.422): the walk ends at them too.
    if live and N.fly and N.fly.point then
        local pt, lastPt = N.fly.point, out and out[#out]
        out = out or {}
        if not lastPt or dist(lastPt.wx, lastPt.wy, pt.wx, pt.wy) > ARRIVED then
            out[#out + 1] = { cont = pt.cont, wx = pt.wx, wy = pt.wy }
        end
        return out
    end
    local via = ns.gates and ns.gates.Via(a, b)
    if via and via.points[1] then
        out = out or {}
        for _, gate in ipairs(via.points) do
            local lastPt = out[#out]
            -- (A trail that already ends at the gate: not twice.)
            if not lastPt or dist(lastPt.wx, lastPt.wy, gate.wx, gate.wy) > ARRIVED then
                out[#out + 1] = { cont = gate.cont, wx = gate.wx, wy = gate.wy }
            end
        end
    end
    -- Into a cave or building you've been in (and the leg isn't already a
    -- trail): through its entrance.
    if not out and b and b.wx and b.cont and N:Inside(b.cont, b.wx, b.wy)
        and not (a and a.wx and N:Inside(a.cont, a.wx, a.wy)) then
        local e = entranceNear(b.cont, b.wx, b.wy)
        if e then out = { { cont = e.cont, wx = e.wx, wy = e.wy } } end
    end
    return out
end

-- ". Hearthstone (Thunder Bluff) is about 4 min quicker": beside the arrow's
-- distance when the stone is ready and clearly the quicker way to this step
-- (Hearth.lua H:Saves). Asked every few seconds, not every update.
local hearthCue = { key = nil, at = 0, text = "" }
function N.HearthCue(key, pt, yards, now)
    if hearthCue.key == key and now - hearthCue.at < 3 then return hearthCue.text end
    local text = ""
    local H = ns.hearth
    if H and H.Saves and pt and pt.map and pt.x then
        local saving, bind = H:Saves(pt.map, pt.x, pt.y, yards)
        local cue = H.Cue(saving, bind)
        if cue then text = ". " .. cue end
    end
    hearthCue.key, hearthCue.at, hearthCue.text = key, now, text
    return text
end

-- " (by the way into Thunder Bluff, 340 yd)": beside the distance while the
-- arrow leads to a gate.
function N.GateText(via, yards)
    local gate = via and via.points and via.points[1]
    if not gate then return "" end
    if via.air then
        return string.format(" (to the flight master: fly %s to %s, %d yd)", via.air.from, via.air.to, yards or via.yards or 0)
    end
    local G = ns.gates
    -- (26.51.25) A way through several maps names the next one: "(by the way into Stonetalon Mountains, 8274 yd)".
    local nextMap = via.through and via.through[1] or via.to
    local into = (G and nextMap and G.Name(nextMap)) or nil
    return string.format(" (by the way %s, %d yd)", into and ("into " .. into) or "through", yards or via.yards or 0)
end

-- One line for the arrow's panel: how it's taking you there.
function N.HowText(how, via, ride, fly)
    if fly and fly.kind == "ride" then   -- (0.35.765)
        return string.format("Quicker by %s: the arrow takes you to its tower at %s. Ride to %s; the arrow goes on from there.",
            tostring(fly.name or "zeppelin"), tostring(fly.from), tostring(fly.to))
    end
    if fly then
        return string.format("Quicker by air: the arrow takes you to the flight master at %s. Fly to %s; the arrow goes on from there.",
            tostring(fly.from), tostring(fly.to))
    end
    if ride then
        return string.format("It's far from here: the arrow takes you to %s (%s).", ride.name, ride.how or "a ride out")
    end
    if how == "path" then return "Following a trail you've walked before." end
    if how == "entrance" then return "It's inside: the arrow takes you to the entrance first." end
    if how == "gate" then
        if via and via.air then
            return string.format("Flow knows no way there on foot yet, but a flight path is a way too: the arrow takes you to the flight master. Fly %s to %s.",
                via.air.from, via.air.to)
        end
        return "It's in another part of the map you can't walk straight into: the arrow takes you to the way in you've used before (a lift, a gate, a pass)."
    end
    if via and via.unknown and via.walked then
        return "Straight line for now: you've walked there before, but no trail of yours starts near here."
    end
    if via and via.unknown and via.open then
        -- (26.51.25) Two open zones Flow knows ways out of, none joined: Desolace and Mulgore.
        local G = ns.gates
        return string.format("Straight line: Flow knows no way on foot from %s to %s yet (they may not join here). It learns one the first time you cross on foot.",
            G and via.from and G.Name(via.from) or "here", G and via.to and G.Name(via.to) or "there")
    end
    if via and via.unknown then
        local G = ns.gates
        return string.format("Straight line: Flow doesn't know the way %s yet. It learns it the first time you go in on foot (or by lift).",
            (G and via.to and G.Walled(via.to) and ("into " .. G.Name(via.to))) or (G and via.from and ("out of " .. G.Name(via.from))) or "there")
    end
    return "Straight line: no known trail yet."
end

-- Changes whenever the arrow's way changes (a trail point passed, a gate
-- reached): the world map draws its path again then.
function N.PathStamp()
    local via = N.via
    return (N.how or "") .. (N.ride and (":ride:" .. N.ride.name) or "") .. (N.fly and (":fly:" .. tostring(N.fly.from)) or "")
        .. (route and (":" .. tostring(route.goalKey) .. ":" .. route.idx .. ":" .. #route.nodes) or "")
        .. ((via and via.points[1]) and (":g" .. #via.points .. ":" .. via.points[1].wx) or "")
end

-------------------------------------------------------------------------------
-- Arrow UI
-------------------------------------------------------------------------------

local frame, panel

-- The arrow's panel (left-click the arrow). Built so your eyes land on the
-- task first:
--   [hero]  a band in the route colour: step icon, TYPE in small caps,
--           the task in large white text, distance and direction on the right
--   then    quest name, objectives, details (small), the trip plan (smaller)
local function buildPanel(name)
    local f = CreateFrame("Frame", name or "FlowNavPanel", UIParent)
    f:SetSize(340, 140)
    f:SetFrameStrata("DIALOG")
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.04, 0.04, 0.07, 0.92)

    local h = CreateFrame("Frame", nil, f)
    h:SetPoint("TOPLEFT", 0, 0)
    h:SetPoint("TOPRIGHT", 0, 0)
    h:SetHeight(64)
    h.bg = h:CreateTexture(nil, "BACKGROUND")
    h.bg:SetAllPoints()
    h.bar = h:CreateTexture(nil, "BORDER")
    h.bar:SetPoint("TOPLEFT"); h.bar:SetPoint("BOTTOMLEFT"); h.bar:SetWidth(5)
    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(36, 36)
    h.icon:SetPoint("LEFT", 14, 0)
    h.label = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h.label:SetPoint("TOPLEFT", h.icon, "TOPRIGHT", 10, 2)
    h.dist = h:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    h.dist:SetPoint("TOPRIGHT", -10, -8)
    h.dist:SetJustifyH("RIGHT")
    h.task = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    h.task:SetPoint("TOPLEFT", h.label, "BOTTOMLEFT", 0, -3)
    h.task:SetPoint("RIGHT", -10, 0)
    h.task:SetJustifyH("LEFT")
    h.task:SetWordWrap(true)
    f.hero = h

    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 12, -8)
    f.text:SetPoint("RIGHT", -12, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetJustifyV("TOP")
    f:EnableMouse(true)
    f:SetScript("OnMouseUp", function(self) self:Hide() end)
    f:Hide()
    return f
end

-- Drag a panel (arrow panel, step card) by its title band. Once moved it
-- opens where you left it (saved as ns.db.nav[key]); right-click the title
-- to put it back where it opens by default (`home`, said in chat).
function N.Draggable(f, key, home)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    local h = f.hero
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() f:StartMoving() end)
    h:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local a, _, b, x, y = f:GetPoint()
        ns.db.nav[key] = { a, b, x, y }
        if ns.screenChange then ns.screenChange.AfterDrag(f) end   -- (0.35.547: the game keeps no copy of its own)
    end)
    h:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and ns.db.nav[key] then
            ns.db.nav[key] = nil
            ns:Print("back " .. home .. " next time it opens")
        end
    end)
    h:SetScript("OnEnter", function(self)
        if self.hinted then return end
        self.hinted = true   -- once per session: how to move it
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Drag the title to move this.", 1, 1, 1)
        GameTooltip:AddLine("Right-click the title to put it back " .. home .. ".", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Pure: how wide the band's distance line may be in a panel this wide (the icon's room on the left kept).
function N.HeroDistWidth(panelWidth) return math.max(80, (tonumber(panelWidth) or 340) - 70) end
-- Pure (0.35.795): the band's height for its label, task and distance line (0: none), stacked from the top:
-- 12 above the label, 3 between, the distance line 4 under the task, 10 below; never under 64.
function N.HeroHeight(labelH, taskH, distH)
    distH = tonumber(distH) or 0
    local h = 12 + (tonumber(labelH) or 0) + 3 + (tonumber(taskH) or 0) + 10
    if distH > 0 then h = h + distH + 4 end
    return math.max(64, math.ceil(h))
end
-- The coloured band at the top of the arrow panel and the step card.
local function fillHero(p, g, distText)
    local h = p.hero
    local c = ns.theme.route
    h.bg:SetColorTexture(c[1] * 0.35, c[2] * 0.35, c[3] * 0.35, 0.95)
    h.bar:SetColorTexture(c[1], c[2], c[3], 1)
    local kind = ns.theme.kinds[N:StopKind(g)]
    h.icon:SetTexture(kind and kind.icon or "Interface\\Icons\\INV_Misc_Map_01")
    h.label:SetText(((kind and kind.label) or "Next step"):upper())
    h.label:SetTextColor(c[1] + (1 - c[1]) * 0.5, c[2] + (1 - c[2]) * 0.5, c[3] + (1 - c[3]) * 0.5)
    local task = g.text or g.title or "Next step"
    if g.title and task:sub(1, #g.title + 2) == g.title .. ": " then task = task:sub(#g.title + 3) end
    -- (0.35.792) "These shoot off of the tooltip": the line under the task ("1872 yd ~5m 02s by air (fly Sun
    -- Rock Retreat, Stonetalon Mountains to Zoram'gar Outpost, Ashenvale)") was held by its right end only, so
    -- a long one ran out past the card's left edge. It gets the band's width (less the icon) and wraps.
    -- (0.35.795) "Still a mess": held at the band's bottom, its wrapped lines grew upward over the task
    -- ("Turn in: Parts for Kravel" under "10344 yd ~10m 42s by air ..."). Now it has a line of its own under
    -- the task, the icon and label are held from the band's top (where they sat in a 64-high band), each text
    -- is given its width before it's measured, and the band is as tall as the three stacked (N.HeroHeight).
    local w = N.HeroDistWidth(p:GetWidth())
    h.icon:ClearAllPoints()
    h.icon:SetPoint("TOPLEFT", 14, -14)
    h.task:SetWidth(w)
    h.task:SetText(task)
    h.dist:ClearAllPoints()
    h.dist:SetPoint("TOPRIGHT", h.task, "BOTTOMRIGHT", 0, -4)
    h.dist:SetWidth(w)
    h.dist:SetJustifyH("RIGHT")
    if h.dist.SetWordWrap then h.dist:SetWordWrap(true) end
    h.dist:SetText(distText or "")
    local distH = (distText ~= nil and distText ~= "") and h.dist:GetStringHeight() or 0
    h:SetHeight(N.HeroHeight(h.label:GetStringHeight(), h.task:GetStringHeight(), distH))
    return task
end
N._fillHero = fillHero   -- (tests)

-- The arrow's panel is a drawer beside the arrow (below it, a lip joins it
-- to the arrow's text). Click the arrow to open it, click again or its X to
-- close it; it opens and closes at once (no slide), follows your current
-- step, and stays open after a /reload until you close it. It opens on
-- whichever side of the arrow has room (N.DrawerSide): below, above near the
-- bottom of the screen, to the right or left at a screen edge. Ctrl-drag it
-- to give it a place of its own (the arrow's right-click menu puts it back).
-- (The step card, shared by the Flow Tracker and Router, is a separate window.)

-- Which side of the arrow the drawer opens on. Arrow at ax, ay (left,
-- bottom) of size aw x ah on a screen sw x sh; the drawer is dw x dh.
-- (Below the arrow, its text takes 38 more.)
function N.DrawerSide(ax, ay, aw, ah, sw, sh, dw, dh)
    local cx = ax + aw / 2
    if cx < dw / 2 + 8 then return "right" end          -- at the left edge
    if cx > sw - dw / 2 - 8 then return "left" end      -- at the right edge
    local roomBelow, roomAbove = ay - 38, sh - (ay + ah)
    if roomBelow >= dh + 8 then return "below" end
    if roomAbove >= dh + 8 then return "above" end
    return roomBelow >= roomAbove and "below" or "above"   -- (kept on screen either way)
end

local DRAWER_POINTS = {
    below = { "TOP", "BOTTOM", 0, -38 }, above = { "BOTTOM", "TOP", 0, 8 },
    right = { "TOPLEFT", "TOPRIGHT", 8, 0 }, left = { "TOPRIGHT", "TOPLEFT", -8, 0 },
}

-- Put the drawer where it opens: your spot (Ctrl-dragged), else beside the arrow.
local function placeDrawer(drawer, arrow)
    drawer:ClearAllPoints()
    local saved = ns.db.nav.drawerPoint
    if saved then
        drawer:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
        drawer.lip:Hide()
        return "yours"
    end
    local k = (arrow:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local side = N.DrawerSide((arrow:GetLeft() or 0) * k, (arrow:GetBottom() or 0) * k, arrow:GetWidth() * k, arrow:GetHeight() * k,
        UIParent:GetWidth(), UIParent:GetHeight(), drawer:GetWidth(), drawer:GetHeight())
    local p = DRAWER_POINTS[side]
    drawer:SetPoint(p[1], arrow, p[2], p[3], p[4])
    drawer.lip:SetShown(side == "below")
    return side
end
N._placeDrawer = placeDrawer   -- (tests)

local function makeDrawer(f)
    local BG = { 0.04, 0.04, 0.07, 0.92 }
    -- An X closes it, top right as on Flow's other views; a click on the
    -- arrow opens and closes it too. (0.35.139: no more pin, hover-open, pull
    -- tab or slide: it opens and closes at once, and stays open, following
    -- your steps and across a /reload, until you close it.)
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScript("OnClick", function() f:Fold(true) end)
    if f.hero and f.hero.dist then   -- (the X takes the top-right corner)
        f.hero.dist:ClearAllPoints()
        f.hero.dist:SetPoint("BOTTOMRIGHT", -10, 8)
    end
    f.lip = f:CreateTexture(nil, "BACKGROUND")
    f.lip:SetSize(90, 5)
    f.lip:SetPoint("BOTTOM", f, "TOP", 0, 0)
    f.lip:SetColorTexture(BG[1], BG[2], BG[3], BG[4])
    -- byYou: you closed it (the X or the arrow): it stays closed after a /reload.
    function f:Fold(byYou)
        if byYou then ns.db.nav.drawerOpen = nil end
        self:Hide()
    end
    -- Ctrl-drag: your own place for it (saved).
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if ns.MoveKeyDown() and not InCombatLockdown() then self:StartMoving(); self.dragging = true end   -- (0.35.608: never in a fight)
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.dragging = nil
        local a, _, r, x, y = self:GetPoint()
        ns.db.nav.drawerPoint = { a, r, x, y }
        if ns.screenChange then ns.screenChange.AfterDrag(self) end   -- (0.35.547)
        self.lip:Hide()
        ns:Print("the drawer stays here now (right-click the arrow: \"Drawer next to the arrow\" puts it back).")
    end)
end

N._makeDrawer = makeDrawer  -- (tests)

local function showPanel()
    if not (panel and panel:IsShown()) then GameTooltip:Hide() end   -- opening: the drawer replaces the tooltip
    if not current then return end
    if not panel then
        panel = buildPanel()
        makeDrawer(panel)
        ns.db.nav.panelPoint = nil   -- (it used to be draggable)
    end
    local g = current.goal
    local h = panel.hero
    local p = N:PlayerPos()
    local task = fillHero(panel, g, string.format("%d yd%s", current.d or 0, N.TravelText(p, current.point, current.d)))

    local lines = {}
    if g.title and g.title ~= task then lines[#lines + 1] = "|cffffd200" .. g.title .. "|r" end
    local air = N.AirRoute(p, current.point, current.d)
    if air then lines[#lines + 1] = string.format("Quicker by air: fly from %s to %s.", air.from, air.to) end
    if g.blockedBy then lines[#lines + 1] = "|cffff7070Blocked: " .. g.blockedBy .. "|r" end
    for _, l in ipairs(g.details or {}) do
        if not l:find("^Quest: ") and not l:find("^Objective: ") then lines[#lines + 1] = "|cffcccccc" .. l .. "|r" end
    end
    if N.portHint then lines[#lines + 1] = "|cff66ccff" .. N.portHint .. "|r" end
    if N.rideHint then lines[#lines + 1] = "|cff66ccff" .. N.rideHint .. "|r" end
    if N.leadHint then lines[#lines + 1] = "|cff66ccff" .. N.leadHint .. "|r" end   -- (0.35.873)
    -- Your hearthstone, when Flow's estimate says it's clearly the quicker
    -- way (against the ride, where there is one).
    local hs = ns.hearth and ns.hearth.Advice and current.point and current.point.map
        and ns.hearth:Advice(current.point.map, current.point.x, current.point.y, (N.ride and N.ride.yards) or current.d)
    if N.jump and not N.port then
        lines[#lines + 1] = "|cff66ccff" .. ns.transit.Hint(N.jump, N.FormatSeconds) .. "|r"
    elseif hs then
        lines[#lines + 1] = "|cff66ccff" .. hs .. "|r"
    end
    lines[#lines + 1] = "|cff888888" .. N.HowText(N.how, N.via, N.ride, N.fly) .. "|r"
    -- The whole trip, in the order Flow plans to do it.
    if N.plan and #N.plan > 1 then
        lines[#lines + 1] = " "
        lines[#lines + 1] = string.format("|cffffd200Then|r |cff888888(%d steps, about %d yd%s)|r",
            #N.plan - 1, ns.wholeWay.HeadYards(N.plan) or 0, N.plan.tailAt and " to the crossing" or "")
        local labels = N:PlanLabels(N.plan)
        for i, s in ipairs(N.plan) do
            if i > 1 and not s.along then
                if i > 10 then lines[#lines + 1] = "  ..."; break end
                lines[#lines + 1] = "  " .. N:FormatStop(i, s.goal, labels[i])
                    .. string.format(" |cff888888(+%d yd)|r", s.leg or 0)
            end
        end
        if N.plan.dropped and #N.plan.dropped > 0 then
            lines[#lines + 1] = "|cff888888Skipped as too far out of the way: " .. table.concat(N.plan.dropped, ", ") .. "|r"
        end
    end
    -- Things to pick up as you go, never a detour of their own.
    local onWay = ns.spread and ns.spread.List(N.plan) or {}
    if #onWay + #(N.alongGoals or {}) > 0 then
        lines[#lines + 1] = " "
        lines[#lines + 1] = "|cffffd200" .. ns.onYourWay.TITLE .. "|r |cff888888(do these when you meet them; no detour)|r"
        for _, a in ipairs(onWay) do lines[#lines + 1] = "  " .. ns.onYourWay.Row(a) end   -- (26.52.95)
        for _, a in ipairs(N.alongGoals or {}) do
            lines[#lines + 1] = "  " .. (a.rare and ns.onYourWay.Row(a) or "|cffcccccc" .. (a.text or a.title or "?") .. "|r")
        end
    end
    lines[#lines + 1] = " "
    lines[#lines + 1] = "|cff888888Right-click the arrow for options. Click the arrow or the ^ tab to fold this away.|r"
    panel.text:SetText(table.concat(lines, "\n"))
    panel:SetHeight(h:GetHeight() + N.TextHeight(panel) + 24)
    -- Placed when it opens (it's refreshed all the time while open): on the
    -- side of the arrow with room, or where you Ctrl-dragged it.
    if not panel:IsShown() then panel.side = placeDrawer(panel, frame) end
    panel:Show()
end

-------------------------------------------------------------------------------
-- Step card: Flow's small view of one step, opened by clicking it anywhere.
-- Same look as the arrow panel; it stays where it is (the Flow Router stays
-- open), and has links for the rarer things you might want instead.
-------------------------------------------------------------------------------

local card

-- A tooltip stand-in that collects FillTooltip's lines as coloured text.
local function textTooltip()
    local tt = { lines = {} }
    function tt:AddLine(text, r, g, b)
        text = text or ""
        if r then text = string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, text) end
        self.lines[#self.lines + 1] = text
    end
    return tt
end
N._textTooltip = textTooltip  -- (tests)

-- arm(link): called when the mouse comes over the link, for a link that
-- opens one of the game's own windows (MapOpen.lua puts a secure button over
-- it, so the game opens its window itself).
local function uiLink(parent, label, fn, arm)
    local b = CreateFrame("Button", nil, parent)
    b.flowLink = true   -- (TextFit.lua checks that its words stay inside the window and off the next link's)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("LEFT")
    b.text:SetText(label)
    b.text:SetTextColor(0.35, 0.7, 1)
    b.line = b:CreateTexture(nil, "ARTWORK")        -- underline: it's a link
    b.line:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -1)
    b.line:SetPoint("TOPRIGHT", b.text, "BOTTOMRIGHT", 0, -1)
    b.line:SetHeight(1)
    b.line:SetColorTexture(0.35, 0.7, 1, 0.6)
    b:SetSize(b.text:GetStringWidth() + 2, 14)
    b:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1); N:ClickCursor(true)
        if arm then pcall(arm, self) end
    end)
    b:SetScript("OnLeave", function(self) self.text:SetTextColor(0.35, 0.7, 1); N:ClickCursor(false) end)
    b:SetScript("OnClick", function() fn(); N:ClickCursor(false) end)
    return b
end
N._uiLink = uiLink   -- (tests)

-- (26.52.22) A link whose words, and click, follow Ctrl: the step card's "Open in Flow Quest Log" and "Add
-- to my custom route". One way for both. d:
--   words(ctrl)    its words
--   tip(ctrl)      its tooltip under them: both clicks named
--   arm(link)      Ctrl held with the mouse on it: a secure button goes over it (MapOpen.lua); nil: its own click
--   disarm(link)   Ctrl let go
-- link.over: the mouse is on it (a secure button over it takes the mouse, and says so itself).
-- Its tooltip opens above its window (under it, with no room above): the card stands where the game puts its
-- tooltips, and one there lay over the links whose words are changing.
N.LINK_TIP_ROOM = 110
function N.LinkTipAt(link, owner)
    local win = link:GetParent()
    GameTooltip:SetOwner(owner or link, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    if (UIParent:GetHeight() or 0) - (win:GetTop() or 0) >= N.LINK_TIP_ROOM then
        GameTooltip:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 0, 4)
    else
        GameTooltip:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 0, -4)
    end
    ns.TipOwn(GameTooltip, owner or link)
end
function N.FollowCtrl(link, d)
    link.states = d.states or { d.words(false), d.words(true) }   -- (measured by N.LayoutLinks: room for the longest)
    function link.Words(ctrl) link.text:SetText(d.words(ctrl and true or false)) end
    function link.Tip(owner)
        local ctrl = N.CtrlHeld()
        N.LinkTipAt(link, owner)
        GameTooltip:AddLine(d.words(ctrl), 1, 1, 1)
        GameTooltip:AddLine(d.tip(ctrl), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end
    -- Ctrl went down or up while its window is open.
    function link.Ctrl(ctrl)
        link.Words(ctrl)
        if ctrl and link.over and d.arm then pcall(d.arm, link)
        elseif not ctrl and d.disarm then pcall(d.disarm, link) end
        if link.over and GameTooltip:IsOwned(link) then link.Tip(link) end
    end
    link:HookScript("OnEnter", function(self)
        self.over = true
        if d.arm and N.CtrlHeld() then pcall(d.arm, self) end
        if self.over then self.Tip(self) end   -- (not once the secure button has the mouse: it shows it)
    end)
    link:HookScript("OnLeave", function(self)
        self.over = nil
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    link:HookScript("OnHide", function(self) self.over = nil end)
end

-- (26.52.22) "The text is running off of the background": the card's three links stood in one row whatever
-- their width, and the last grew when Ctrl went down. They're laid out by what fits, each with room for the
-- longest words it can have, so nothing moves, wraps or grows as Ctrl goes down and up.
N.LINK_GAP, N.LINK_LINE, N.LINK_H = 14, 4, 14   -- between two on a row; between rows; a row's least height
-- Pure: where links this wide go in a row `room` wide. -> { { row, x } ... }, how many rows
function N.LinkRows(widths, room, gap)
    gap = gap or N.LINK_GAP
    local out, row, x = {}, 1, 0
    for i, w in ipairs(widths) do
        if x > 0 and x + w > room then row, x = row + 1, 0 end
        out[i] = { row, x }
        x = x + w + gap
    end
    return out, #widths > 0 and row or 0
end
-- A link's width with the longest words it can have, and its height. Longer than `room` at full size (a large
-- font): a step smaller, else cut with "..." (its tooltip has the whole words), as buttons do (TextFit.lua).
function N.MeasureLink(link, room)
    local fs = link.text
    if fs.SetTextScale then fs:SetTextScale(1) end
    fs:SetWidth(0)
    local was, widest = fs:GetText(), 0
    for _, words in ipairs(link.states or { was }) do
        fs:SetText(words)
        widest = math.max(widest, fs:GetStringWidth() or 0)
    end
    fs:SetText(was)
    local scale, cut = 1, false
    if ns.textFit then scale, cut = ns.textFit.Plan(widest, room - 2) end
    if scale ~= 1 and fs.SetTextScale then fs:SetTextScale(scale) else cut = cut or widest > room - 2 end
    if cut then fs:SetWordWrap(false); fs:SetWidth(room - 2) end
    return math.min(math.ceil(widest * scale) + 2, room), math.max(N.LINK_H, math.ceil(fs:GetStringHeight() or 0) + 2)
end
-- Places the links shown (in this order) along the bottom of window f. -> how much height they take
function N.LayoutLinks(f, links)
    local pad = N.TEXT_PAD / 2
    local room = N.TextWidth(f:GetWidth())
    local widths, high = {}, 0
    for i, l in ipairs(links) do
        local w, h = N.MeasureLink(l, room)
        widths[i], high = w, math.max(high, h)
    end
    local at, rows = N.LinkRows(widths, room)
    for i, l in ipairs(links) do
        l:SetSize(widths[i], high)
        l:ClearAllPoints()
        l:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", pad + at[i][2], 10 + (rows - at[i][1]) * (high + N.LINK_LINE))
    end
    return rows > 0 and rows * high + (rows - 1) * N.LINK_LINE or 0
end

N.QUEST_LINK = "Open in Flow Quest Log"
N.QUEST_GAME = "Open in WoW's quest log"   -- (26.52.22: the same link with Ctrl held)
-- Pure: the quest link's words, and its tooltip's (both clicks; what Ctrl+click can do in a fight).
function N.QuestLinkLabel(ctrl) return ctrl and N.QUEST_GAME or N.QUEST_LINK end
function N.QuestLinkTip(fight)
    return "Click: Flow Quest Log, on this quest. Ctrl+click: WoW's own quest log, on this quest's full text"
        .. (fight and " (in a fight it can't be opened for you: Flow says which key does)." or ".")
end
-- Pure: how to read a quest in the game's log when Flow can't open it for you. key: your key for it (nil:
-- none); shown: the log is open already.
function N.LogWords(title, key, shown)
    local name = title and ("\"" .. tostring(title) .. "\"") or "the quest"
    if shown then return "click " .. name .. " in WoW's quest log to read it." end
    if key then return "press " .. key .. " for WoW's quest log, then click " .. name .. "." end
    return "click the Quest Log button on WoW's menu bar, then " .. name .. "."
end
-- Your key for the game's quest log, short, or nil.
function N.LogKey()
    local key = GetBindingKey and GetBindingKey("TOGGLEQUESTLOG")
    return key and ns.keyNames.Short(key) or nil
end
-- Ctrl+click on the quest link with no secure button over it (a fight, a client without the game's button):
-- the quest selected in the game's log, and how to open it said once. -> "game" | nil (not a quest's step)
function N.QuestInGame(goal)
    local id = goal and type(goal.key) == "string" and tonumber(goal.key:match("^(%d+):")) or nil
    if not id then return nil end
    N:OpenInGame(goal)
    local O = ns.mapOpen
    if O then O.NotArmed(id, InCombatLockdown() and "in a fight" or nil) end
    ns:Print(N.LogWords(goal.title, N.LogKey(), O and O.LogShown() or false))
    return "game"
end
-- The step card's quest link: Flow Quest Log on the step's quest. -> "flow" | "game" (the older way: the
-- game's quest log, selected) | nil (not a quest's step).
function N.QuestLink(goal)
    local id = goal and type(goal.key) == "string" and tonumber(goal.key:match("^(%d+):")) or nil
    if not id then return nil end
    local QR = ns.questReview
    if QR and QR.Select and pcall(QR.Select, id) then return "flow" end
    return N.QuestInGame(goal)
end
-- How tall a panel's text is, wrapped (0.35.390: "the tooltip doesn't go down
-- far enough when that text appears at the bottom; the background cuts it
-- right in half"). The text's width came from its two anchors, which the
-- game hadn't worked out yet when the height was asked for, so a long last
-- line was measured as one line. The width is set outright first.
N.TEXT_PAD = 24   -- 12 either side
-- Pure: the width the text gets in a panel this wide.
function N.TextWidth(panelWidth) return math.max(50, (panelWidth or 0) - N.TEXT_PAD) end
function N.TextHeight(panel)
    local text = panel.text
    text:SetWidth(N.TextWidth(panel:GetWidth()))
    if text.SetWordWrap then text:SetWordWrap(true) end
    return text:GetStringHeight() or 0
end

local function buildCard()
    local f = buildPanel("FlowStopCard")
    f:SetFrameStrata("FULLSCREEN_DIALOG")          -- above the world map
    f:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "FlowStopCard")         -- Esc closes it
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 2)
    f.close:SetScale(0.8)
    f.close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    N.Draggable(f, "cardPoint", "beside what you click")
    f.hero.dist:ClearAllPoints()
    f.hero.dist:SetPoint("BOTTOMRIGHT", -10, 8)
    -- (Held by its top left corner alone, its width set by N.TextHeight: its height can be capped to the screen.)
    f.text:ClearAllPoints()
    f.text:SetPoint("TOPLEFT", f.hero, "BOTTOMLEFT", 12, -8)
    -- "Show on map" and, with Ctrl held, the quest's link open the game's window
    -- (0.35.171): MapOpen.lua lets the game do the opening (its own
    -- button, clicked through a secure one), so Flow's code still never runs
    -- the map. Where that can't be (a fight, a client without those buttons)
    -- the link does what it did: selects, highlights, and says which key.
    -- (0.35.792) "When we click on a quest, I think the select in quest log should open up the Flow Quest
    -- Log": the quest's link opens Flow Quest Log (Quests/QuestReview.lua) with that quest marked, and the
    -- card steps aside so the log can be read. Without Flow Quest Log it does what it did (N.QuestLink).
    -- (26.52.22) Ctrl held: "Open in WoW's quest log", on the quest's full text (MapOpen.lua, the "log" kind).
    f.links = {
        quest = uiLink(f, N.QUEST_LINK, function()
            if N.CtrlHeld() then N.QuestInGame(f.goal)
            elseif N.QuestLink(f.goal) == "flow" then f:Hide() end
        end),
        map = uiLink(f, "Show on map", function()
            local g = f.goal
            if ns.mapOverlay then ns.mapOverlay:Focus(g.key, 20) end
            if not WorldMapFrame:IsShown() then ns:Print("press M: Flow highlights it on your map.") end
        end, function(self)
            return ns.mapOpen and ns.mapOpen.Arm(self, "map", nil, function()
                if ns.mapOverlay and f.goal then ns.mapOverlay:Focus(f.goal.key, 20) end
            end, nil, N.GoalMap(f.goal))
        end),
        -- (26.53.214) The step's entry for your custom route, in the menu's words (N.ADD_WORDS).
        first = uiLink(f, N.CustomAddLabel(false), function()
            -- (Across the sea: its zeppelin or boat is the next step, Crossings.lua. On your custom route already: off it.)
            N.CustomLink(f.goal).func()
            f:Hide()
        end),
    }
    -- Their words follow Ctrl while the card is open, and pointing at them names both clicks.
    N.FollowCtrl(f.links.first, { states = { N.ADD_WORDS.quest[1], N.ADD_WORDS.quest[2], N.ADD_WORDS.quest[3], ns.focus.OFF },
        words = function(ctrl) return f.goal and N.CustomLink(f.goal, ctrl).text or N.CustomAddLabel(ctrl) end,
        tip = function(ctrl) return f.goal and N.CustomLink(f.goal, ctrl).tip or N.CustomAddTip(nil, nil, ctrl) end })
    N.FollowCtrl(f.links.quest, { words = N.QuestLinkLabel, tip = function() return N.QuestLinkTip(InCombatLockdown()) end,
        arm = function(self)
            local O, g = ns.mapOpen, f.goal
            local id = g and tonumber(g.key:match("^(%d+):"))
            -- (The card steps aside once the quest's text is open, as it does for Flow Quest Log.)
            return O and O.Arm(self, "log", function() N:OpenInGame(g) end, function(got) if got == "text" then f:Hide() end end, id)
        end,
        disarm = function(self)
            local O = ns.mapOpen
            if O and O.ArmedOn(self) then O.Disarm(true) end
        end })
    N.OnCtrl(function(ctrl)
        if not f:IsShown() then return end
        for _, name in ipairs({ "quest", "first" }) do
            if f.links[name]:IsShown() then f.links[name].Ctrl(ctrl) end
        end
        if ns.textFit then ns.textFit.CheckLinks(f) end
    end)
    f:HookScript("OnHide", function() if ns.mapOpen then ns.mapOpen.Disarm(true) end end)
    return f
end

function N:ShowStop(goal, anchor)
    GameTooltip:Hide()   -- the card says it all: the hover tooltip would just cover it
    card = card or buildCard()
    if card:IsShown() and card.goal and card.goal.key == goal.key then card:Hide() return end  -- click again: close
    card.goal = goal
    local p = N:PlayerPos()
    local pt = N:Spot(goal, p)
    local d = (p and pt and pt.wx and pt.cont == p.cont) and dist(p.wx, p.wy, pt.wx, pt.wy)
    local task = fillHero(card, goal, d and string.format("%d yd%s", d, N.TravelText(p, pt, d)) or "")

    -- Body: what the tooltip says, minus the title and task the band shows.
    local tt = textTooltip()
    N:FillDetails(tt, goal)
    local body = {}
    if goal.title and goal.title ~= task then body[1] = "|cffffd200" .. goal.title .. "|r" end
    for i = 4, #tt.lines do body[#body + 1] = tt.lines[i] end
    card.text:SetText(table.concat(body, "\n"))

    -- Links under the text.
    local id = tonumber(goal.key:match("^(%d+):"))
    local inLog = id and questLogIndex(id)
    card.links.first.Words(N.CtrlHeld())   -- (Ctrl held as it opens: "Only this quest")
    card.links.quest.Words(N.CtrlHeld())
    card.links.quest:SetShown(inLog and true or false)
    local shown = {}
    for _, name in ipairs({ "quest", "map", "first" }) do
        if card.links[name]:IsShown() then shown[#shown + 1] = card.links[name] end
    end
    local linksH = N.LayoutLinks(card, shown)
    -- (The words are cut short, with "...", before the card grows taller than the screen: its links stay on it.)
    card.text:SetHeight(0)
    local textH = N.TextHeight(card)
    local most = math.max(40, UIParent:GetHeight() - 20 - card.hero:GetHeight() - 34 - linksH)
    if textH > most then card.text:SetHeight(most); textH = most end
    card:SetHeight(card.hero:GetHeight() + textH + 34 + linksH)
    card:ClearAllPoints()
    local saved = ns.db.nav.cardPoint
    -- Opened from the windowed world map (a pin, a Flow Router row): just above or below the map.
    local byMap = not saved and ns.mapTips and select(2, pcall(ns.mapTips.Place, card, anchor)) == true
    if saved then
        card:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])   -- where you dragged it
    -- Where WoW shows its tooltips (Edit Mode / interface options), else:
    elseif not byMap and not ns.PlaceAtTipSpot(card, anchor or UIParent) then
        if anchor and anchor.GetRight then
            -- Beside what you clicked, on whichever side has room.
            local right = anchor:GetRight() and anchor:GetRight() * anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
            if right and right + 350 > GetScreenWidth() then card:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -8, 0)
            else card:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0) end
        else
            card:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
        end
    end
    card:Show()
    if ns.textFit then ns.textFit.SweepSoon(card) end   -- (a link past its edge goes on Flow Problems)
end

-- Its first place again. (What stands in its place inside a dungeon goes along.)
function N.ArrowHome()
    local f = _G.FlowNavArrow
    ns.db.nav.point = nil
    if not f then return end
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "TOP", 0, -120)
    f.stackSig = nil
end
local function buildArrow()
    local f = CreateFrame("Button", "FlowNavArrow", UIParent)
    f:SetSize(N.ARROW_SIZE, N.ARROW_SIZE)
    f:SetFrameStrata("HIGH")
    local p = ns.db.nav.point
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else f:SetPoint("TOP", UIParent, "TOP", 0, -120) end
    -- (0.35.547: put back by Flow after login and when the screen changes: ScreenChange.lua.)
    if ns.Placed then
        ns.Placed(f, function()
            local q = ns.db.nav.point
            f:ClearAllPoints()
            if q then f:SetPoint(q[1], UIParent, q[2], q[3], q[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -120) end
            -- (0.35.597) A place kept from the corner (saved before): kept from the nearest edge from
            -- now on, the first time it's on the screen.
            if q and N.CornerKept(q) and N.OnScreen(f) and ns.PinToScreen then
                local okP, pin = pcall(ns.PinToScreen, f, "CENTER")
                if okP and type(pin) == "table" then
                    ns.db.nav.point = { pin[1], pin[2], pin[3], pin[4] }
                    ns:Log("screen", "the arrow's place is kept from the nearest edge now")
                end
            end
            N.KeepPlace(f)   -- (26.53.86, once: a place from when the arrow was bigger: ArrowFit.lua)
        end)
    end
    -- The faint profession needle sits under the main arrow (a lower frame
    -- level, a little see-through), its step name and distance in small grey
    -- text above, opposite the main arrow's text.
    f.prof = CreateFrame("Frame", nil, f)
    f.prof:SetAllPoints(f)
    f.prof:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
    f.prof:SetAlpha(0.85)
    f.prof.arrow = N:MakeProfArrow(f.prof)
    -- At the profession step: a faint see-through ring where the arrow was,
    -- with none of the main arrow's beam or bouncing icon (those mean "your
    -- main step").
    f.prof.ring = f.prof:CreateTexture(nil, "BACKGROUND", nil, 2)
    f.prof.ring:SetTexture(ART .. "ArrowRing")
    f.prof.ring:SetBlendMode("ADD")
    f.prof.ring:SetSize(HALO_W * N.ARROW_K, HALO_H * N.ARROW_K)
    f.prof.ring:SetPoint("CENTER", f.prof, "CENTER", 0, HALO_Y * N.ARROW_K)
    f.prof.ring:SetAlpha(N.PROF_RING_ALPHA)
    f.prof.ring:Hide()
    f.prof.text = f.prof:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.prof.text:SetPoint("BOTTOM", f, "TOP", 0, N.NeedleClearance(f))
    f.prof.text:SetWidth(260)
    f.prof.text:SetWordWrap(false)
    do local c = ns.theme.muted; f.prof.text:SetTextColor(c[1], c[2], c[3]) end
    f.prof:Hide()
    f.arrow = N:MakeArrow(f)
    N.arrowFrame = f
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.text:SetPoint("TOP", f, "BOTTOM", 0, -2)
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sub:SetPoint("TOP", f.text, "BOTTOM", 0, -2)
    -- The lines are stacked by length on one side of the arrow (N.LayoutLines),
    -- looked at a few times a second: any of them may change, and so may
    -- where the arrow is.
    f.linesDriver = CreateFrame("Frame", nil, f)
    do
        local acc = 1
        ns.perf.SetOnUpdate(f.linesDriver, function(_, dt)
            acc = acc + dt
            if acc < 0.2 then return end
            acc = 0
            pcall(N.LayoutLines, f)
        end)
    end
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    -- (0.35.480: Flow holds it itself, so it can jump onto the alignment lines
    -- while you drag: MoveGuides.lua. With the lines off, the game drags it.)
    local function savePlace()
        -- (0.35.597) Kept from the nearest edge, as the other frames: dragged without the alignment
        -- lines the game left it as a distance from the bottom-left corner, and on a smaller window
        -- (Remote Desktop, 01 Dec) it sat off the top of the screen.
        local pin = ns.PinToScreen and select(2, pcall(ns.PinToScreen, f, "CENTER"))
        if type(pin) == "table" then
            ns.db.nav.point = { pin[1], pin[2], pin[3], pin[4] }
        else
            local a, _, r, x, y = f:GetPoint()
            ns.db.nav.point = { a, r, x, y }
        end
        ns.db.nav.pointSize = N.ARROW_SIZE   -- (the size of the arrow this place is for: ArrowFit.lua)
        if ns.screenChange then ns.screenChange.AfterDrag(f) end   -- (0.35.547: the game keeps no copy of its own)
    end
    f.savePlace = savePlace   -- (26.53.33: moved by its view inside a dungeon: InsideView.lua)
    f.FlowEdgeYs = N.ArrowEdgeYs   -- (0.35.626: the magnet stops it at the screen's top and bottom edges)
    f:SetScript("OnDragStart", function(self)
        if not ns.MoveKeyDown() or InCombatLockdown() then return end   -- (0.35.608: never moved in a fight)
        local G = ns.guides
        local ok, held = pcall(function() return G and G.Hold and G.Hold(self, savePlace) end)
        if not (ok and held) then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        local G = ns.guides
        local ok, held = pcall(function() return G and G.Release and G.Release(self) end)
        if ok and held then return end
        self:StopMovingOrSizing()
        savePlace()
    end)
    f:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            -- Menu: this step, then route and order choices, clear all skips.
            local items = {}
            if current and current.follow then
                -- Following a party member (Follow.lua).
                items[#items + 1] = { title = true, text = current.goal.text or "Following" }
                items[#items + 1] = { text = "Stop following (back to the route)", func = function() ns.follow:Stop() end }
                items[#items + 1] = { sep = true }
            elseif current and current.waypoint then
                -- Following your own waypoint (not a route step).
                items[#items + 1] = { title = true, text = current.goal.text or "Your waypoint" }
                items[#items + 1] = { text = "Clear it (back to the route)", func = function()
                    if ns.waypoint then ns.waypoint:Clear() end
                    ns:Print("waypoint cleared: back to your route")
                end }
                items[#items + 1] = { sep = true }
            elseif current then
                local g = current.goal
                for _, it in ipairs(ns.stepMenu.AddProf(ns.stepMenu.Items(g), g)) do items[#items + 1] = it end   -- (26.53.42: one list)
                items[#items + 1] = { sep = true }
            end
            -- (0.35.609) The arrow's own settings, a section of their own here: its look and what it
            -- shows (N:ArrowMenuItems, N.TravelMenuItems), then every Flow setting about the arrow.
            -- (26.53.210) One pop-out with a heading for each part (N.ArrowRows, SettingsHomes.lua).
            if ns.settings and ns.settings.HomeSection then
                local okW, rows = pcall(ns.settings.HomeSection, "arrow", "Arrow")
                for _, it in ipairs(okW and rows or {}) do items[#items + 1] = it end
                -- (0.35.632: the profession steps' four ways are under Route, Professions, in the menu below:
                -- "arrow probably doesn't need those profession steps. Those can just go into the route options.")
            end
            -- ("The visibility options should show up in the right click menu from the arrow": Show, in the menu below,
            -- since 26.53.297; ShowMenu.lua.)
            for _, it in ipairs(ns.menu:RouteItems()) do items[#items + 1] = it end
            ns.menu:Open(items)
        elseif panel and panel:IsShown() then
            panel:Fold(true)
        else
            -- A click opens it; it stays open (across a /reload too) until
            -- you close it: the X, or another click on the arrow.
            showPanel()
            ns.db.nav.drawerOpen = true
        end
    end)
    -- The text under the arrow (step name, distance) clicks like the arrow:
    -- left = this panel, right = the menu.
    f.textHit = CreateFrame("Button", nil, f)
    f.textHit:SetPoint("TOP", f, "BOTTOM", 0, 0)
    f.textHit:SetSize(240, 34)
    f.textHit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.textHit:SetScript("OnClick", function(_, button) f:GetScript("OnClick")(f, button) end)
    -- Hover the arrow (or ring, or its text): the step's details, e.g. quest progress.
    local function tip(owner)
        if not current or (panel and panel:IsShown()) then return end   -- the drawer already shows it
        local line = ns.routeMode.toggle
        ns.Tip(owner, line and line:IsShown() and "ANCHOR_NONE" or "ANCHOR_BOTTOM")
        N.ClearOfLine(GameTooltip, f)   -- (somewhere, before its words; and where it fits once they're in, below)
        ns.stepTip.Keep(owner, tip)
        if N.arrived and not N.MoreHeld() then
            -- (The rest you're in the area for, as far as the overview has room.)
            local p, also, row = N:PlayerPos(), {}, {}
            for _, g in ipairs(ns.areas.MembersOf(N.plan, current.goal) or {}) do row[g] = true end
            for _, g in ipairs(goals) do
                if g ~= current.goal and not row[g] and N:InArea(g, p) then also[#also + 1] = ns.stepTip.Count(g.text or g.title or "?") end
            end
            ns.stepTip.Overview(GameTooltip, current.goal, { also = also, footer = true })
            GameTooltip:Show()
            N.ClearOfLine(GameTooltip, f)
            return
        end
        N:FillTooltip(GameTooltip, current.goal, not N.arrived and "Click: details and the trip. Right-click: options." or nil)
        -- In an area: every other quest step you're in the area for, with progress.
        if N.arrived then
            local p = N:PlayerPos()
            local first = true
            for _, g in ipairs(goals) do
                if g ~= current.goal and N:InArea(g, p) then
                    if first then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine("Also here", 1, 0.82, 0.25)
                        first = false
                    end
                    GameTooltip:AddLine(N:FormatStop(0, g, ""), 1, 1, 1, true)
                end
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("You're there. Click: details. Right-click: options.", 0.55, 0.55, 0.55, true)
        end
        GameTooltip:Show()
        N.ClearOfLine(GameTooltip, f)
    end
    -- Hovering shows a tooltip (not the drawer: a click opens that).
    local function leave() GameTooltip:Hide() end
    local function enter() ns.routeMode.Peek(); tip(f) end   -- (the line with the order's name comes up: RouteMode.lua)
    f:SetScript("OnEnter", enter)
    f:SetScript("OnLeave", leave)
    f.textHit:SetScript("OnEnter", enter)
    f.textHit:SetScript("OnLeave", leave)
    -- The faint arrow's text: left-click opens that step, right-click the
    -- arrow's menu, hover its details.
    f.prof.hit = CreateFrame("Button", nil, f.prof)
    f.prof.hit:SetPoint("BOTTOM", f, "TOP", 0, N.NeedleClearance(f) - 2)
    f.prof.hit:SetSize(240, 16)
    f.prof.hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.prof.hit:SetScript("OnClick", function(_, button)
        if button == "RightButton" then N.OpenProfMenu(ns.stepMenu.Now(f))   -- (26.53.42: that step's; it was the main arrow's)
        elseif N.profChoice then N:OpenStop(N.profChoice.goal) end
    end)
    f.prof.hit:SetScript("OnEnter", function(self)
        if not N.profChoice then return end
        ns.Tip(self, "ANCHOR_TOP")
        ns.stepTip.Keep(self)
        N:FillTooltip(GameTooltip, N.profChoice.goal, "Profession step (the faint arrow). Click: open it. Right-click: menu.")
        GameTooltip:Show()
    end)
    f.prof.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (0.35.600) "Now it makes me immediately want to move it": the small arrow beside the main one
    -- moves like every Flow element, Ctrl + drag, and keeps its place next to the main arrow (it goes
    -- where the main arrow goes). It takes the mouse only while Ctrl is held, so it never blocks a
    -- click on the world. Ctrl + right-click: back to where it starts.
    -- (Unreleased: docked, a Ctrl + drag on it moves both arrows; a Ctrl + right-drag pulls it away on its
    -- own: N.ProfDragWhat.)
    local drag = CreateFrame("Button", nil, f.prof)
    drag:SetAllPoints(f.prof)
    drag:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    drag:EnableMouse(false)
    f.prof.drag = drag
    -- (0.35.607) "I control-clicked the professions arrow, and it's now stuck under my mouse. I let go,
    -- control, it will not drop." The game's own drag let go only on a mouse-up the arrow heard, and it
    -- stopped hearing the mouse when Ctrl went up first. Now Flow moves it itself and lets go whenever
    -- the mouse button is up, whatever the keys, and at the start of a fight.
    local function cursorIn(frame)
        local x, y = GetCursorPosition()
        local s = frame:GetEffectiveScale() or 1
        return x / s, y / s
    end
    function drag.Finish()
        if not drag.moving then return end
        drag.moving = nil
        -- (0.35.612: held by the alignment lines: let go of them first. Their release calls this again,
        -- which returns at once: nothing is moving any more.)
        if drag.viaGuides then
            drag.viaGuides = nil
            if ns.guides and ns.guides.Release then pcall(ns.guides.Release, f.prof) end
        end
        -- (0.35.610: a drag frees it: kept where you let go on the screen, from the nearest edge.)
        local pin = ns.PinToScreen and select(2, pcall(ns.PinToScreen, f.prof, "CENTER"))
        if type(pin) == "table" then
            ns.db.nav.profFree, ns.db.nav.profFreeAt = true, { pin[1], pin[2], pin[3], pin[4] }
            if not N.testing then
                local s = ns.guides and ns.guides.lastSnap
                ns:Log("nav", string.format("the small profession arrow is Free: %s %.0f, %.0f; %s; %s", tostring(pin[2]), pin[3] or 0, pin[4] or 0, tostring(drag.how),
                    s and (s.x or s.y) and string.format("on a line: %s, %s", s.x and (s.xSrc and "the main arrow's middle" or ("the screen's " .. tostring(s.xLabel or "middle"))) or "no upright", s.y and (s.ySrc and "level with the main arrow" or "the screen's middle") or "no level") or "on no line"))
            end
        end
        ns.db.nav.profSideAt = nil
        N.PlaceProf(f, f.prof.side)
        f.stackSig = nil
    end
    -- It alone moves: held by the mouse button that took it (the right one pulls it away).
    local function moveAlone(button)
        local cx, cy = cursorIn(f)
        local hx, hy = f.prof:GetCenter()
        if not hx then return end
        drag.grab = { hx - cx, hy - cy }
        drag.button = button
        drag.moving = true
        -- (0.35.612) "The professions arrow should have snap": held by the alignment lines, as the main
        -- arrow is (MoveGuides.lua): it jumps onto the screen's middle, thirds and quarters and the main
        -- arrow's middle, and the line shows. With the lines off, Flow moves it itself (below).
        local G = ns.guides
        if G then G.lastSnap = nil end   -- (what this drag settles on, not the last one's)
        if G and G.On and G.On() and G.Hold then
            local okH, held = pcall(G.Hold, f.prof, function() drag.viaGuides = nil; drag.Finish() end, nil, button)
            if okH and held then drag.viaGuides = true end
            drag.how = (okH and held) and "held by the alignment lines" or ("moved by Flow (the lines didn't take it: " .. tostring(okH and "not on screen" or held) .. ")")
        else
            drag.how = "moved by Flow (alignment lines off)"
        end
    end
    -- The two arrows move as one: the main arrow's own Ctrl + drag (it carries the docked small one).
    local function groupDone()
        if not drag.group then return end
        drag.group = nil
        pcall(f:GetScript("OnDragStop"), f)
    end
    drag:SetScript("OnMouseDown", function(_, button)
        if not (ns.MoveKeyDown() and N.ProfTakesMouse(f.prof)) or InCombatLockdown() then return end
        local what = N.ProfDragWhat(button, N.ProfFree())
        if what == "group" then
            drag.group = true
            pcall(f:GetScript("OnDragStart"), f)
        elseif what == "alone" then
            moveAlone(button)
        elseif what == "pull" then
            -- (A right-press is a click, back beside the main arrow, until the mouse goes a few points.)
            local cx, cy = cursorIn(f)
            drag.press = { button = button, x = cx, y = cy }
        end
    end)
    drag:SetScript("OnClick", function(self, button)
        if drag.moving or drag.group or InCombatLockdown() then return end
        if button == "RightButton" then
            if ns.MoveKeyDown() then
                N.SetProfFree(false)   -- (Ctrl + right-click: Docked again, beside the main arrow)
            else
                N.OpenProfMenu(ns.stepMenu.Now(self))
            end
        elseif not ns.MoveKeyDown() and N.profChoice then
            N:OpenStop(N.profChoice.goal)
        end
    end)
    drag:SetScript("OnEnter", function(self)
        if InCombatLockdown() then return end
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("The profession arrow", 1, 0.82, 0)
        if N.profChoice then N:FillTooltip(GameTooltip, N.profChoice.goal) end
        GameTooltip:AddLine(N.ProfMoveTip(N.ProfFree()), 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    drag:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local held = false
    ns.perf.SetOnUpdate(drag, function()
        if drag.group and (InCombatLockdown() or not ns.hands.Mouse("LeftButton")) then groupDone() end
        local press = drag.press
        if press then
            if InCombatLockdown() or not ns.hands.Mouse(press.button) then
                drag.press = nil   -- (let go where it was: a click, which OnClick has had)
            else
                local cx, cy = cursorIn(f)
                if ns.PulledFar(cx - press.x, cy - press.y) then
                    drag.press = nil
                    moveAlone(press.button)
                end
            end
        end
        if drag.moving then
            if InCombatLockdown() or not ns.hands.Mouse(drag.button or "LeftButton") then
                drag.Finish()
            elseif not drag.viaGuides then   -- (the alignment lines move it themselves)
                local cx, cy = cursorIn(f)
                local fx, fy = f:GetCenter()
                if fx then
                    f.prof:ClearAllPoints()
                    f.prof:SetPoint("CENTER", f, "CENTER", cx + drag.grab[1] - fx, cy + drag.grab[2] - fy)
                end
            end
        end
        -- (Beside the main arrow it takes the mouse out of a fight: click, right-click, Ctrl + drag. The
        -- echo: slid out from under the main arrow, or Free; tucked under it, the main arrow has the mouse.)
        local now = (N.ProfTakesMouse(f.prof) and not InCombatLockdown()) or drag.moving or false
        if now ~= held then held = now; drag:EnableMouse(now) end
    end)
    ns:On("PLAYER_REGEN_DISABLED", function() drag.press = nil; pcall(groupDone); pcall(drag.Finish) end)
    f:Hide()
    return f
end

-- (0.35.607) The small profession arrow's own menu (right-click it): "I'm hoping that I can right-click
-- on it and select to put that text above it, and then I can move that to a different place on my
-- screen". What the profession steps are on, where its words go, and its place.
function N.ProfWordsAbove() return ns.db and ns.db.nav and ns.db.nav.profTextAbove == true end
-- (0.35.610) Docked or Free, the buttons' words: "maybe there should just be like a float or a dock kind
-- of option ... use that same terminology". Docked: beside the main arrow, moving with it. Free: where you
-- put it on the screen ("I'd like to be able to get that arrow to break apart"). A Ctrl + drag frees it.
function N.ProfFree() return ns.db and ns.db.nav and ns.db.nav.profFree == true end
-- (Unreleased) One rule for moving: "I would like everything to move when you do that. The only time the
-- secondary element ... would be if you had to hold control and right-click to drag the secondary item away
-- from the primary element." Pure: what a Ctrl + press on the small arrow does. button: the mouse button;
-- free: it's Free already. -> "group" (the main arrow moves, and it with it), "alone" (it moves by itself),
-- "pull" (a right-press: a drag pulls it away, a click docks it again), or nil.
function N.ProfDragWhat(button, free)
    if button == "RightButton" then return "pull" end
    if button ~= "LeftButton" then return nil end
    if free then return "alone" end
    return "group"
end
-- Pure: the small arrow's line on how it moves. free: it's Free.
function N.ProfMoveTip(free)
    local move = "Ctrl + drag: move both arrows. Ctrl + right-drag: pull this one away."
    if free then move = "Ctrl + drag: move it. Ctrl + right-click: back beside the main arrow." end
    return "Click: open its step. Right-click: menu. " .. move
end
function N.SetProfFree(on)
    ns.db.nav.profFree = on and true or nil
    if not on then ns.db.nav.profFreeAt = nil end
    local f = N.arrowFrame
    if f and f.prof then N.PlaceProf(f, f.prof.side); f.stackSig = nil end
end
-- (26.53.95) "It has on the minimap only, on the route, a faint needle ... and under that it says what to do with herbalism":
-- two questions. How the steps show is one entry of its own, named after the way in use; your professions are another.
--   skip: the profession the menu is about, whose rows are said already (StepMenu.lua).
N.PROF_HOW = "How profession steps show"
function N.ProfMenuItems(skip)
    local items = { { title = true, text = "Professions" } }
    local okC, mine = pcall(ns.profChoice.RouteMenuItems, skip)
    if okC and #mine > 0 then
        items[#items + 1] = { sep = true }
        items[#items + 1] = { title = true, text = skip and ns.stepMenu.OTHERS or ns.stepMenu.MINE }
        for _, it in ipairs(mine) do items[#items + 1] = it end
    end
    items[#items + 1] = { sep = true }
    items[#items + 1] = { title = true, text = N.PROF_HOW }
    for _, it in ipairs(N.ProfShowItems()) do items[#items + 1] = it end
    return items
end
-- The ways and Off, then the small arrow's own rows (Docked or Free, the step's name and where it goes), which are there
-- only while they do something.
function N.ProfShowItems()
    local cfg = ns.db.nav
    local items = {}
    for _, w in ipairs(N.PROF_WAYS) do
        local m = { w.mode, w.text }
        items[#items + 1] = { text = m[2], state = w.state, tip = w.tip, radio = true, stay = true, checked = N.ProfShow() == m[1],
            refresh = function(it) it.checked = N.ProfShow() == m[1] end,
            func = function() N:SetProfShow(m[1]) end }
    end
    -- (0.35.635) And off: none of the four ("there should be the off").
    items[#items + 1] = { text = "Off: no profession steps anywhere", state = "off", radio = true, stay = true, checked = N.ProfShow() == "off",
        tip = "They aren't on the route, the minimap or the map; training stays on your route (its tick is Trainers). Choose one of the ways above to have them back.",
        refresh = function(it) it.checked = N.ProfShow() == "off" end,
        func = function() if N:Includes("professions") then N:SetKind("professions", false) end end }
    -- (0.35.975: the echo has the small arrow's options: Docked or Free, its name.)
    local small = function() local s = N.ProfShow(); return s ~= "beside" and s ~= "echo" end
    local noName = function() local s = N.ProfShow(); return s ~= "beside" and s ~= "under" and s ~= "echo" end
    local function hideWhen(gone, it)   -- (there only while the way in use has it)
        local own = it.refresh
        function it.refresh(row) row.gone = gone(); if own then own(row) end end
        it.refresh(it)
        items[#items + 1] = it
    end
    hideWhen(noName, { rule = true })   -- (0.35.612: a line above and below Docked and Free)
    hideWhen(noName, { text = "The small profession arrow", disabled = true, caption = true })
    for _, d in ipairs({ { false, "Docked: beside the main arrow" }, { true, "Free: Ctrl + drag it anywhere" } }) do
        hideWhen(small, { text = d[2], radio = true, stay = true, indent = true,
            refresh = function(it) it.checked = N.ProfFree() == d[1] end,
            func = function() N.SetProfFree(d[1]) end })
    end
    hideWhen(small, { rule = true })
    -- (The needle's words too: the same switch, "Text under the faint profession arrow" before 0.35.626.)
    hideWhen(noName, { text = "Show its step's name", stay = true,
        refresh = function(it) it.checked = cfg.profArrowText ~= false end,
        func = function() cfg.profArrowText = (cfg.profArrowText == false) end })
    for _, w in ipairs({ { false, "The name under it" }, { true, "The name above it" } }) do
        hideWhen(small, { text = w[2], radio = true, stay = true, indent = true,
            refresh = function(it) it.checked = N.ProfWordsAbove() == w[1] end,
            func = function()
                cfg.profTextAbove = w[1] or nil
                local f = N.arrowFrame
                if f and f.prof then N.PlaceProf(f, f.prof.side); f.stackSig = nil end
            end })
    end
    return items
end
-- (0.35.975) The echo's own options (Docked or Free, its step's name) for the main arrow's menu: tucked
-- under the main arrow the echo takes no mouse, so its own right-click can't be reached there. Nothing
-- unless the echo is the way chosen.
function N.EchoMenuItems()
    local out = {}
    if N.ProfShow() ~= "echo" then return out end
    local on = false
    for _, it in ipairs(N.ProfShowItems()) do
        if it.caption and it.text == "The small profession arrow" then
            on = true
            out[#out + 1] = { rule = true }
            out[#out + 1] = { text = "The profession echo", disabled = true, caption = true }
        elseif on then
            out[#out + 1] = it
        end
    end
    return out
end
-- what: the step, mark or profession clicked (StepMenu.lua SM.Prof: its own entries first); nil: only how they show.
function N.OpenProfMenu(what)
    if not (ns.menu and ns.menu.Open) then return false end   -- (26.51.47: in a fight too, as every Flow menu: Menu.InFightOn)
    ns.menu:Open(ns.stepMenu.Prof(what), { fightOK = true })
    return true
end

-- (0.35.600) Pure: where the small profession arrow sits from the main one, in the main arrow's own
-- units: { dx, dy }. hx, hy / fx, fy: their centres; hs, fs: their effective scales.
function N.SideOffset(hx, hy, fx, fy, hs, fs)
    hs, fs = hs or 1, fs or 1
    return { hx * hs / fs - fx, hy * hs / fs - fy }
end

-- In a quest's area: within AREA yards of any of its spawn points (objective
-- steps only; a vendor or trainer is one spot).
local AREA = 45
function N:InArea(goal, p)
    if not (goal and goal.area and p) then return false end
    for _, pt in ipairs(goal.points or {}) do
        if pt.wx and pt.cont == p.cont and dist(p.wx, p.wy, pt.wx, pt.wy) < AREA then return true end
    end
    return false
end

-- The nearest spot in a step's area where its thing spawns (a Bundle of
-- Wood, a Prowler), skipping spots you looted in the last few minutes (the
-- arrow moves on to the next one). Returns the point and yards, or nil.
local SPOT_ON = 7                 -- yards: "you're on it" (ring)
local SPOT_REST = 240             -- seconds a looted spot is skipped (respawn)
local cleared = {}                -- "wx:wy" -> time looted
local function spotKey(pt) return math.floor(pt.wx) .. ":" .. math.floor(pt.wy) end
function N:NearestSpot(goal, p)
    if not (goal and goal.points and p) then return nil end
    local now, best, bestD = GetTime(), nil, nil
    for _, pt in ipairs(goal.points) do
        if pt.wx and pt.cont == p.cont then
            local c = cleared[spotKey(pt)]
            if not (c and now - c < SPOT_REST) then
                local d = dist(p.wx, p.wy, pt.wx, pt.wy)
                if not bestD or d < bestD then best, bestD = pt, d end
            end
        end
    end
    return best, bestD
end
-- Looting (a mob, a Bundle of Wood): the spot you're standing at is done for now.
function N.ClearSpotNear(p, goal)
    if not (p and goal) then return end
    local pt, d = N:NearestSpot(goal, p)
    if pt and d < 12 then cleared[spotKey(pt)] = GetTime() end
end
ns:On("LOOT_OPENED", function()
    local p = N:PlayerPos()
    if p and current and current.goal then N.ClearSpotNear(p, current.goal) end
    -- (0.35.616: the small arrow's step too: the herb you just picked rests there as well.)
    if p and N.profChoice and N.profChoice.goal then N.ClearSpotNear(p, N.profChoice.goal) end
end)

-- A herb or ore spot with nothing on it (0.35.259). "The minimap showed me
-- one, I went to it and there's nothing there: it should check the item's
-- actually there." Flow can't: an add-on isn't told which nodes are up (the
-- game's Find Herbs dots are its own), only where they can grow. So it does
-- the next best thing: once you've stood at a spot for a few seconds
-- without picking anything, that spot rests like a picked one and the arrow
-- goes on to the next.
N.EMPTY_YARDS, N.EMPTY_SECONDS = 15, 4
N.EMPTY_REST = 900   -- (0.35.616) seconds a spot seen empty is passed over
-- Pure: is this a step at herb or ore spots?
function N.GatherSpots(goal)
    if not goal then return false end
    return (goal.prof == "Herbalism" or goal.prof == "Mining") and (goal.kind == nil or goal.kind == "skill" or goal.kind == "gather")
end
-- Pure: has the spot you're at turned out empty? d: yards to it; since:
-- when you got within reach (nil: not yet); now.
function N.SpotEmpty(d, since, now)
    return d ~= nil and d < N.EMPTY_YARDS and since ~= nil and (now - since) >= N.EMPTY_SECONDS
end
local atSpot, atSince
local function watchSpot()
    local goal = current and current.goal
    -- (0.35.616: or the small profession arrow's step, when the main one isn't at herbs or ore.)
    if not N.GatherSpots(goal) then goal = N.profChoice and N.profChoice.goal end
    if not N.GatherSpots(goal) or InCombatLockdown() then atSpot = nil return end
    local p = N:PlayerPos()
    local pt, d = N:NearestSpot(goal, p)
    if not (pt and d and d < N.EMPTY_YARDS) then atSpot = nil return end
    local key, now = spotKey(pt), GetTime()
    if atSpot ~= key then atSpot, atSince = key, now return end
    if N.SpotEmpty(d, atSince, now) then
        cleared[key] = now + (N.EMPTY_REST - SPOT_REST)   -- (0.35.616: an empty one rests N.EMPTY_REST, not the 4 minutes a picked one does)
        atSpot = nil
        N.emptySpots = (N.emptySpots or 0) + 1
        ns:Log("nav", string.format("nothing at this %s spot: on to the next (%d so far this session)", tostring(goal.prof), N.emptySpots))
    end
end
ns.perf.Every(1, "herb and ore spots (1/s)", watchSpot, { outside = "last" })   -- (0.35.796: timed in /flow perf)

-- A nameplate on screen for one of the step's mobs / NPCs (goal.npcs): the
-- one nearest the middle of the screen. Returns { x, y (screen pixels), name }.
function N:VisibleTarget(goal)
    -- Forever doesn't let addons measure nameplates ("restricted regions"):
    -- after the first refusal, stop asking for this session.
    if N.platesRestricted then return nil end
    if not (goal and goal.npcs and C_NamePlate and C_NamePlate.GetNamePlates) then return nil end
    local want = {}
    for _, n in ipairs(goal.npcs) do want[n:lower()] = true end
    local cx, cy = GetScreenWidth() * UIParent:GetEffectiveScale() / 2, GetScreenHeight() * UIParent:GetEffectiveScale() / 2
    local best, bestD
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        local name = unit and A.Safe(UnitName(unit))
        if name and want[name:lower()] and not UnitIsDead(unit) then
            local okC, x, y = pcall(plate.GetCenter, plate)
            if not okC then N.platesRestricted = true return nil end
            if x then
                local s = plate:GetEffectiveScale()
                x, y = x * s, y * s
                local d = (x - cx) ^ 2 + (y - cy) ^ 2
                if not bestD or d < bestD then best, bestD = { x = x, y = y, name = name }, d end
            end
        end
    end
    return best
end

-- While you're dead: a red arrow to your corpse (as a ghost), or "Release
-- your spirit" before that. Returns true when it took over the arrow.
local CORPSE_RED = { 1, 0.2, 0.2 }
-- Pure: the corpse arrow's second line: how far, and about how long (0.35.445:
-- "when running back to your corpse, it should show an estimated time": it
-- only said the yards). speed: yards a second as you move now; standing
-- still, a ghost's run (N.GHOST_SPEED: a quarter faster than the living).
N.GHOST_SPEED = 8.75
function N.CorpseText(yards, speed, here)
    if here then return "Here: resurrect" end
    if not (type(speed) == "number" and speed > 0.5) then speed = N.GHOST_SPEED end
    local t = N.FormatSeconds((yards or 0) / speed)
    return string.format("%d yd%s", yards or 0, t ~= "" and (" " .. t) or "")
end
function N:ShowCorpse(p)
    frame.text:SetText("|cffff4040Your corpse|r")
    local pos = UnitIsGhost("player") and C_DeathInfo and C_DeathInfo.GetCorpseMapPosition
        and C_DeathInfo.GetCorpseMapPosition(p.map)
    if not pos then
        frame.sub:SetText(UnitIsGhost("player") and "On another map: follow the graveyard path" or "Release your spirit, then follow the red arrow")
        frame.arrow:Hide()
        frame:Show()
        return true
    end
    local x, y = pos:GetXY()
    local cont, wx, wy = N:ToWorld(p.map, x, y)
    if not wx then return false end
    local d = dist(p.wx, p.wy, wx, wy)
    local b = bearing(p, wx, wy)
    local facing = N.ArrowFacing()
    frame.arrow:SetVertexColor(CORPSE_RED[1], CORPSE_RED[2], CORPSE_RED[3])
    frame.arrow:SetArrived(d < ARRIVED * 2)
    if b and facing then frame.arrow:SetRotation(-(b + facing)); frame.arrow:Show() end
    frame.sub:SetText(N.CorpseText(d, ns.going.Speed(), d < ARRIVED * 2))
    if ns.minimapPin then
        pcall(ns.minimapPin.Update, ns.minimapPin, p, { cont = cont, wx = wx, wy = wy }, { text = "Your corpse" }, CORPSE_RED)
    end
    frame:Show()
    return true
end

-- The faint profession arrow: points straight at its step (no trails),
-- dark grey behind the main arrow, with its text above. Hidden at the
-- step (the text says "Here:"), and when it's off or nothing is due.
-- What the profession arrow shows: "ring" at its step, "off" while you are
-- on the main step's point (one thing to look at there) or it can't point,
-- else "arrow". Anywhere else in a main quest's area it still points.
function N.ProfArrowMode(mainHere, profHere, canPoint)
    if profHere then return "ring" end
    if mainHere or not canPoint then return "off" end
    return "arrow"
end

-- Standing on a step's point (not just inside its area).
function N.AtStopPoint(d)
    return d ~= nil and d < ARRIVED * 2
end

-- (0.35.586) The faint profession arrow beside the main one, down and to its right, instead of under
-- it: "I'd almost rather have a secondary option there so that the arrow can be a little down and to
-- the right, like offset. So a side-by-side arrow." Its words under it; the main arrow isn't shrunk.
-- (0.35.599) "The faint arrow on the side is terrible, make it so it is the exact same as the regular
-- arrow just a scaled down smaller version and a different color": beside, it's the main arrow itself
-- (your arrow style), at PROF_SIDE.scale, in ns.theme.profSide. Under the main arrow it stays the long
-- smoked-glass needle. Only the arrow is scaled: its words stay the size they are.
N.PROF_SIDE = { x = 0.8, y = -0.6, scale = 0.6 }   -- offset in the main arrow's widths/heights; its size
function N.ProfSide() return ns.db and ns.db.nav and ns.db.nav.profArrowSide == true end
-- (0.35.975, a contributor's, pull request 64; not checked in game yet) The echo, one more way to show
-- the profession arrow, only when you choose it (N.PROF_WAYS; ns.db.nav.profArrowEcho): "the same arrow
-- underneath that would point in different directions, but when it got close to pointing the same way, it
-- offset." The main arrow's own art at full size, violet and see-through, behind the main
-- arrow and pointing to the profession step. Within ECHO_SPREAD of the main arrow's heading it sits
-- tucked under it (ECHO_NEST down) and the main arrow keeps the mouse; past that it slides out below
-- (a gap under the main arrow) and has its own tooltip, click and menu. ECHO_BAND keeps it from
-- flapping at the edge: once slid it comes back only inside ECHO_SPREAD - ECHO_BAND, and once tucked
-- it slides only past ECHO_SPREAD + ECHO_BAND.
N.ECHO_NEST, N.ARROW_GAP, N.ECHO_ALPHA = 12 * N.ARROW_K, 8 * N.ARROW_K, 0.7
N.ECHO_SPREAD, N.ECHO_BAND = math.rad(30), math.rad(5)
N.ECHO_WORDS = 16   -- room kept for its step's name under it
function N.ProfEcho() return ns.db and ns.db.nav and ns.db.nav.profArrowEcho == true or false end
-- How the profession arrow is drawn, for N.PlaceProf: false (the needle under the main arrow), true (the
-- small arrow beside it) or "echo". Without the echo chosen, exactly N.ProfSide().
function N.ProfLook()
    if N.ProfEcho() then return "echo" end
    return N.ProfSide() and true or false
end
-- Pure: the angle between two bearings (radians), 0 to pi; nil when either is unknown.
function N.EchoSpread(a, b)
    if type(a) ~= "number" or type(b) ~= "number" then return nil end
    local d = math.abs(b - a) % (2 * math.pi)
    if d > math.pi then d = 2 * math.pi - d end
    return d
end
-- Pure: whether the echo slides out from under the main arrow. spread: from N.EchoSpread; was: the last
-- answer (nil: none yet). An unknown spread (no main bearing) slides it: there's nothing to tuck under.
function N.EchoSlid(spread, was)
    if type(spread) ~= "number" or spread ~= spread or spread == math.huge or spread == -math.huge then return true end
    local edge = N.ECHO_SPREAD
    if was == true then edge = edge - N.ECHO_BAND elseif was == false then edge = edge + N.ECHO_BAND end
    return math.abs(spread) > edge
end
-- Pure: how far down from the main arrow's middle the echo's middle sits. size: the main arrow's height.
function N.EchoDrop(size, slid)
    if slid then return (size or N.ARROW_SIZE) + N.ARROW_GAP end
    return N.ECHO_NEST
end
-- Whether the echo has the mouse: slid out, or Free (somewhere of its own). Tucked under, it's behind.
function N.EchoTakesMouse(h)
    return h ~= nil and h:IsShown() and (h.slid == true or N.ProfFree()) or false
end
-- Whether the profession arrow has the mouse (out of a fight): beside the main arrow always, as before
-- the echo; the echo by N.EchoTakesMouse; the needle never.
function N.ProfTakesMouse(h)
    if not h then return false end
    if h.side == "echo" then return N.EchoTakesMouse(h) end
    return h.side == true
end
-- Pure: the room the docked echo and its step's name take below the main arrow's bottom edge, which the
-- main arrow's own lines keep clear of (N.LayoutLines). The echo is the main arrow's size, so its bottom
-- is its drop below the main arrow's. words: the height kept for its name (0: no name).
function N.EchoRoom(size, slid, words)
    return N.EchoDrop(size, slid) + (words or 0) + 4
end
-- The docked echo's room under this arrow, nil when there's no echo there (not chosen, hidden, or Free).
function N.EchoRoomOf(f)
    local h = f and f.prof
    if not (h and h.side == "echo" and h:IsShown()) or N.ProfFree() then return nil end
    local named = h.text and h.text:IsShown() and (h.text:GetText() or "") ~= ""
    return N.EchoRoom(f:GetHeight() or N.ARROW_SIZE, h.slid, named and N.ECHO_WORDS or 0)
end
-- Pure: whether a drag of the profession arrow (or of both arrows by it) is going: nothing re-places it
-- then. drag: its drag button's state (moving, a right-press not yet a drag, the group, the alignment lines).
function N.ProfDragging(drag)
    return drag ~= nil and (drag.moving or drag.press ~= nil or drag.group or drag.viaGuides) and true or false
end
-- Pure: the echo's next state in updateProf. spread: N.EchoSpread; was: the last band answer; slid: where
-- it is now; dragging: N.ProfDragging. -> slid to draw, was to keep, place (true: N.PlaceProf now).
-- While a drag is going nothing moves: the answer is kept and placed at the first look after it.
function N.EchoStep(spread, was, slid, dragging)
    local want = N.EchoSlid(spread, was)
    local keep = nil
    if spread then keep = want end
    if dragging then return slid, keep, false end
    return want, keep, want ~= slid
end
-- The small arrow beside the main one, and the echo: a copy of the main arrow, made the first time it's wanted.
function N.ProfMini(h)
    if h.mini then return h.mini end
    local a = N:MakeArrow(h)
    a:ClearAllPoints()
    a:SetPoint("CENTER", h, "CENTER", 0, 0)
    N.ScaleArrow(a, N.PROF_SIDE.scale)   -- (N.PlaceProf sets it each time: the echo is full size)
    local c = ns.theme.profSide
    -- (Its colour at once: the modern arrow otherwise eases from orange over a second.)
    a.atOnce = true
    pcall(a.SetVertexColor, a, c[1], c[2], c[3])
    a.atOnce = nil
    a:Hide()
    h.mini = a
    return a
end
function N.PlaceProf(f, side)
    local h = f and f.prof
    if not h then return end
    h:ClearAllPoints()
    h.text:ClearAllPoints()
    h.hit:ClearAllPoints()
    h.needle = h.needle or h.arrow
    if side then
        local w, ht = f:GetWidth() or N.ARROW_SIZE, f:GetHeight() or N.ARROW_SIZE
        local echo = side == "echo"
        local S = echo and 1 or N.PROF_SIDE.scale
        h:SetScale(1)
        h:SetAlpha(1)   -- (the echo's see-through is on its art, below: its words stay full strength)
        h:SetSize(w * S, ht * S)
        -- (0.35.610: Free: where you put it on the screen; Docked: down and to the right of the main arrow.
        -- The echo, docked: straight down from the main arrow's middle, tucked or slid: N.EchoDrop.)
        local at = N.ProfFree() and ns.db.nav.profFreeAt
        local free = type(at) == "table" and at[1] and at[2] and tonumber(at[3]) and tonumber(at[4])
        if free then
            h:SetPoint(at[1], UIParent, at[2], at[3], at[4])
        elseif echo then
            h:SetPoint("CENTER", f, "CENTER", 0, -N.EchoDrop(ht, h.slid))
        else
            h:SetPoint("CENTER", f, "CENTER", w * N.PROF_SIDE.x, ht * N.PROF_SIDE.y)
        end
        -- (0.35.607: its words under it, or above it: its right-click menu. The docked echo's are always
        -- under it: above, they would lie on the main arrow.)
        if N.ProfWordsAbove() and (free or not echo) then
            h.text:SetPoint("BOTTOM", h, "TOP", 0, 2)
            h.hit:SetPoint("BOTTOM", h, "TOP", 0, 0)
        else
            h.text:SetPoint("TOP", h, "BOTTOM", 0, -2)
            h.hit:SetPoint("TOP", h, "BOTTOM", 0, 0)
        end
        local mini = N.ProfMini(h)
        N.ScaleArrow(mini, S)
        mini:SetAlpha(echo and N.ECHO_ALPHA or 1)
        if h.needle and h.needle ~= mini then h.needle:Hide() end
        h.arrow = mini
    else
        h:SetScale(1)
        h:SetAlpha(0.85)
        h:SetAllPoints(f)
        h.text:SetPoint("BOTTOM", f, "TOP", 0, N.NeedleClearance(f))
        h.hit:SetPoint("BOTTOM", f, "TOP", 0, N.NeedleClearance(f) - 2)
        if h.mini then h.mini:Hide() end
        h.arrow = h.needle or h.arrow
    end
    h.side = (side == "echo") and "echo" or (side and true or false)
end
-- (0.35.796) What the arrows point at and where the minimap dots go, from the
-- last full look (update, twice a second): between looks N.Aim turns the
-- arrows and moves the dots with you, ten times a second, for almost nothing.
-- One table, reused: no garbage.
N.aim = { on = false }
local function updateProf(p)
    local holder = frame.prof
    if not holder then return end
    local side = N.ProfLook()
    -- (Not while it's being dragged: it would jump out of your hand. The look after the drag does it.)
    if holder.side ~= side and not N.ProfDragging(holder.drag) then
        if side ~= "echo" then holder.slid, holder.was = nil, nil end
        N.PlaceProf(frame, side); frame.stackSig = nil
    end
    local choice = N:ProfPointerOn() and chooseProf(p) or nil
    N.profChoice = choice
    local aim = N.aim
    aim.profX, aim.profPin = nil, nil
    if ns.minimapPin and ns.minimapPin.UpdateProf then
        -- (26.52.64) Where, from ProfTarget.lua: the place the Flow Router's line names and the map shows.
        -- (0.35.619) On the minimap only: its pointer goes to the nearest herb or ore that still raises
        -- your skill, in the profession's colour ("maybe it's a profession arrow on the minimap too,
        -- showing where the next one is").
        -- (0.35.640: with a profession step too, when its herb is near: the ring of dots goes on that herb,
        -- not on the step's middle, "the black circle's masking it on one that's not there".)
        local pt, goal, color
        local okT, T = pcall(ns.profTarget.Now, choice or false)
        if okT and T and T.pointer then
            pt, goal, color = T.point, T.goal, T.spot and ns.nearby.COLOR[T.spot.prof] or nil
        end
        -- (0.35.698) On the minimap only there's no arrow: no violet ring on a spot in view.
        pcall(ns.minimapPin.UpdateProf, ns.minimapPin, p, pt, goal, color, N.ProfMode() == "minimap")
        -- (0.35.796: kept, so the dot follows you between these looks: N.Aim.)
        if pt then aim.profPin, aim.profPt, aim.profGoal, aim.profColor, aim.profMini = true, pt, goal, color, N.ProfMode() == "minimap" end
    end
    if not choice then holder:Hide(); N.SetOverNeedle(frame, false) return end
    -- (0.35.632) On the minimap only: no arrow of their own; the Flow Tracker names the step.
    if N.ProfMode() == "minimap" then holder:Hide(); N.SetOverNeedle(frame, false) return end
    local g, pt = choice.goal, choice.point
    local name = ns.craftFirst.Text(g) or "Profession step"
    local here = choice.d < ARRIVED * 2 or N:InArea(g, p)
    local b = bearing(p, pt.wx, pt.wy)
    local facing = N.ArrowFacing()
    -- (0.35.604: beside the main arrow it keeps pointing while you stand at your main step: only the
    -- needle under the main arrow would run across the ring there. The diagnostics said "mode off".)
    local mode = N.ProfArrowMode(N.arrivedSpot and not side, here, b and facing)
    holder.mode = mode
    -- The echo: tucked under the main arrow or slid out below, from how far apart the two point (with
    -- the last answer kept for the band; forgotten when either bearing is unknown).
    -- (0.35.975: only with the echo chosen, and never re-placed under a drag: N.EchoStep.)
    if holder.side == "echo" then
        local slid, was, place = N.EchoStep(N.EchoSpread(N.aim.mainB, b), holder.was, holder.slid, N.ProfDragging(holder.drag))
        holder.was = was
        if place then
            holder.slid = slid
            N.PlaceProf(frame, "echo")
            frame.stackSig = nil   -- (the main arrow's lines keep clear of where it is now: N.LayoutLines)
        end
    end
    if holder.ring then holder.ring:SetShown(mode == "ring") end
    -- Its bearing is its own, and it is kept current in every mode: at the
    -- profession step (the ring) and, under the main arrow, at the main
    -- step's point, the arrow itself stays hidden as it does today, but its
    -- heading is never the main arrow's and never a stale one, so the moment
    -- it shows again it is already pointing at its own step.
    if b and facing then holder.arrow:SetRotation(-(b + facing)) end
    aim.profX, aim.profY = pt.wx, pt.wy
    if mode == "arrow" then
        holder.arrow:Show()
        N.SetOverNeedle(frame, not side)   -- (beside it: the main arrow keeps its size)
    else
        holder.arrow:Hide()
        N.SetOverNeedle(frame, false)
    end
    if ns.db.nav.profArrowText ~= false then
        holder.text:SetText(here and ("Here: " .. name) or string.format("%s, %d yd%s", name, choice.d, N.TravelText(p, pt, choice.d)))
        holder.text:Show(); holder.hit:Show()
    else
        holder.text:Hide(); holder.hit:Hide()
    end
    holder:Show()
end
N._updateProf = updateProf   -- (tests)
-- The step the arrow is on, for a test: what it's given (nil: none) while fn runs, and yours again after.
function N._OnStep(choice, fn)
    local was, shown = current, N.current
    current, N.current = choice, choice
    local ok, err = pcall(fn)
    current, N.current = was, shown
    if not ok then error(err, 0) end
end

local function update()
    local cfg = ns.db.nav
    local mark = arrowMark
    mark()
    N.aim.on, N.aim.pin, N.aim.profX, N.aim.profPin, N.aim.mainB = false, nil, nil, nil, nil
    -- Route colour follows the order mode (purple / blue / orange): recolour on change.
    local order = ns.xpValue:Mode()
    if order ~= N.lastSorter then
        N.lastSorter = order
        ns.theme:UpdateRoute()
        if ns.mapOverlay and WorldMapFrame:IsShown() then pcall(ns.mapOverlay.Redraw, ns.mapOverlay) end
    end
    if not cfg.enabled then
        frame:Hide()
        if ns.minimapPin then ns.minimapPin:Hide() end
        if ns.routeMarks then pcall(ns.routeMarks.Clear) end
        return
    end
    -- New to Flow: no arrow until you start walking (Reveal.lua).
    -- (A made-up step stands in its place in Flow Edit Mode, here and wherever there's none to show: ArrowSample.lua.)
    if ns.reveal and not ns.reveal:Shown("arrow") then
        if not ns.arrowSample.Look(frame) then frame:Hide() end
        if ns.minimapPin then ns.minimapPin:Hide() end
        return
    end
    if ns.Paused() then   -- (its place is InsideView.lua's in there: it draws itself, by the dungeon's own events)
        if not ns.arrowSample.Look(frame) then frame:Hide() end
        if ns.minimapPin then ns.minimapPin:Hide() end
        return
    end
    local p = N:PlayerPos()
    if not p then
        if not ns.arrowSample.Look(frame) then frame:Hide() end
        return
    end
    if cfg.learn then
        record(p)
        ns.water.Track(p, GetTime())   -- (26.53.225: where the water is)
        mark("learning trails")
        -- (0.35.630) The walk itself, as walked, apart from the network (Walks.lua).
        if ns.walks then
            pcall(ns.walks.Note, p, (ns.going.Speed() or 0) > 0,
                ns.going.Air(), IsIndoors and IsIndoors() or false)
        end
        mark("walks")
        -- (Gates.lua: where you cross from one map into another on foot.)
        if ns.gates then ns.gates.Track(p, ns.going.Air()) end
        mark("gates")
    end
    -- On a flight, however it started (a flight map, or a word to someone who
    -- carries you): N.taxiTrip, for the arrow's words below.
    local onTaxi = ns.going.Flight() or false
    N.NoteTaxi(onTaxi, GetTime(), function() return ns.rides and ns.rides.Here(p) or nil end, ns.db.nav)
    if N.TripBegins(N.taxiTrip, onTaxi) then   -- (0.35.631: a flight holds its step; 0.35.880: a flight map's too)
        N.taxiTrip.begun = true
        pcall(N.FlightBegun)
    end
    mark("flights")

    -- Dead: the arrow turns red and points back to your corpse.
    if UnitIsDeadOrGhost("player") and N:ShowCorpse(p) then
        frame.sample = nil
        if frame.prof then frame.prof:Hide() end
        return
    end

    -- (26.53.151) Just logged in or reloaded: no step before the first ones are in (FirstWay.lua).
    local wait = ns.firstWay.Waits()
    local routed = not wait and choose(p) or nil   -- (keeps the route planned, waypoint or not)
    -- A party member you follow (Follow.lua), else your own waypoint, else the route.
    local choice = (ns.follow and ns.follow.Choice(p)) or N.WaypointChoice(p) or routed
    current = choice
    N.current = choice  -- for Flow Actions (Modules/Rotation/Actions.lua)
    mark("choosing the step")
    -- (With a step, the minimap dot is drawn below, once the arrow's colour is known.)
    if ns.minimapPin and not choice then pcall(ns.minimapPin.Update, ns.minimapPin, p, nil, nil) end
    -- Flow's (o) over the nameplates of the step's people and mobs: always the route's own names (RouteMarks.lua).
    if ns.routeMarks then pcall(ns.routeMarks.Check, choice) end
    if ns.firstWay.Say(frame, choice, wait) then frame.sample = nil return end
    if ns.arrowSample.Look(frame, choice) then return end
    if not choice then
        -- Nothing on this continent, but the dungeon run's steps are on the
        -- other one: say where, and how to get there (Dungeons.lua).
        local hint, sub = awayHint(p)
        if hint then
            frame.text:SetText(hint)
            frame.sub:SetText(sub or "")
            frame.arrow:Hide()
            frame:Show()
        elseif #goals == 0 and not ns.quests:Source() then
            frame.text:SetText("No directions yet")
            frame.sub:SetText("Install Questie + QuestieDB for quest locations")
            frame.arrow:Hide()
            frame:Show()
        else
            frame:Hide()
        end
        if frame.prof then frame.prof:Hide() end
        return
    end

    mark("nameplate marks")
    local wx, wy, how, length = steer(p, choice)
    mark()   -- (26.53.105: steer's own parts are on this row, "the way: ...")
    -- (0.35.708) The way the arrow takes changing back and forth for the same step: noted (RouteWatch.lua).
    -- (0.35.880) Not in the air: you aren't walking it (half the flips kept were on a flight, RW.HowCounts).
    -- (0.35.936) With what the arrow leads to (the step, a gate, a flight master): another target isn't a flip.
    if ns.routeWatch and ns.routeWatch.NoteHow and not N.wayLooking and ns.routeWatch.HowCounts(onTaxi) then
        -- (0.35.951) And with what chose the rule: indoors or not, a giver's path (N.HowWhyFull).
        pcall(ns.routeWatch.NoteHow, choice.goal.key, choice.goal.text, how, GetTime(), N.HowWhyFull(N.howWhy, N.howInside, N.leadHint ~= nil), N.ArrowTarget(N.ride, N.fly, N.via), choice.d, choice.point)   -- (26.52.7: the step's spot, RW.Moved)
    end
    -- (26.52.12) A flight step first and the arrow somewhere else for a few seconds: noted (FlightStep.lua FS.Guard).
    if ns.flightStep and ns.flightStep.Guard then
        pcall(ns.flightStep.Guard, N.plan and N.plan[1] and N.plan[1].goal, choice.goal.key, choice.goal.text,
            N.ArrowTarget(N.ride, N.fly, N.via), pinnedKey ~= nil or choice ~= routed, GetTime(), onTaxi)
    end
    -- In a kill or collect step's area: from group to group (AreaHop.lua).
    -- "go": the arrow points at the next group; "in": the ring, in a group.
    local hop
    if N.Hop then
        local okH, h = pcall(N.Hop, p, choice)
        hop = okH and type(h) == "table" and h or nil
    end
    if hop and hop.state == "go" then wx, wy, how, length = hop.wx, hop.wy, "hop", hop.d end
    N.how = how
    mark("area hop, route watch")
    local b = bearing(p, wx, wy)
    local facing = N.ArrowFacing()
    N.aim.mainB = b   -- (the profession echo measures its spread from it: updateProf)
    if b and facing then
        frame.arrow:SetRotation(-(b + facing))
        frame.arrow:Show()
    else
        frame.arrow:Hide()
    end
    N.aim.on, N.aim.x, N.aim.y = (wx and wy) and true or false, wx, wy

    local g = choice.goal
    -- Your own waypoint clears itself when you get there.
    if g.key == "user:wp" and choice.d < 10 and ns.waypoint then
        ns.waypoint:Clear()
        ns:Print("arrived at your waypoint")
    end
    -- Reaching a shared step clears it for the whole party.
    local partyId = g.key:match("^party:(.+)$")
    if partyId and choice.d < 15 and ns.party then
        ns.party:Done(partyId)
        ns:Print("reached a shared step: " .. (g.title or "?"))
    end
    -- (0.35.861: an area's row says what it is in short: "Kill Hatefury: 6 kinds (2 quests)", Areas.lua.)
    frame.text:SetText((choice.fold and ns.areas.FoldShort(choice.fold)) or g.text or g.title or "Next goal")
    -- A step with its own icon (craft here: the profession; use from your
    -- bags: a bag) shows it bouncing in the ring when you're there.
    if frame.arrow.SetCenterIcon then frame.arrow:SetCenterIcon(g.icon) end
    -- Arrived: at the step, or anywhere in a quest's area (near any spawn of
    -- its mobs / objects, not just the one point the route picked). Then the
    -- arrow is a pulsing ring - unless one of the quest's mobs or NPCs has a
    -- nameplate on screen: then the arrow points straight at it.
    local here = choice.d < ARRIVED * 2 or N:InArea(g, p)
    -- (0.35.861: an area's row: in the area of any of its kinds, Areas.lua.)
    if not here and choice.fold then
        for _, mg in ipairs(choice.fold) do if mg ~= g and N:InArea(mg, p) then here = true break end end
    end
    if hop then here = hop.state == "in" end   -- (a worked group isn't "here" any more: the arrow points on)
    N.arrived = here
    -- On the step's own point, not just somewhere in its area. A big area
    -- quest can have a profession step inside it (a node, a forge); that
    -- arrow should still point while you roam the area.
    N.arrivedSpot = N.AtStopPoint(choice.d)
    -- In the area it's the ring. (Pointing at the nearest Questie spawn spot
    -- was tried in 0.35.45: the spots are where things CAN spawn, not where
    -- they are, so the arrow jumped around and sent you back and forth.) The
    -- nearest spot is still used for one thing: standing on one makes the
    -- pillars wave.
    local _, spotD
    if here and g.area then _, spotD = N:NearestSpot(g, p) end
    if here then
        N.aim.on = false   -- (the ring, or a nameplate: nothing for N.Aim to turn)
        local tgt = N:VisibleTarget(choice.fold and { npcs = ns.areas.FoldNpcs(choice.fold) } or g)
        if tgt then
            local ax, ay = frame:GetCenter()
            local s = frame:GetEffectiveScale()
            frame.arrow:SetArrived(false)
            frame.arrow:SetRotation(atan2(-(tgt.x / s - ax), tgt.y / s - ay))
            frame.arrow:Show()
            frame.sub:SetText("There: " .. tgt.name)
        else
            frame.arrow:SetArrived(true)
            frame.arrow:Show()
            -- (0.35.807: at a flight step, what to do there: FlightStep.lua.)
            local flyTo = g.fly and g.fly.to and ns.transit and ns.transit.Text(g.fly, 0)
            -- (26.53.91: "Talk to Nerrist", "Open the mailbox": StepSay.lua.)
            local near = choice.d < ARRIVED * 2
            local say = near and not (hop or flyTo or choice.fold) and ns.stepSay.At(g, choice.point, g.text or g.title) or nil
            frame.sub:SetText((hop and hop.text) or flyTo or say or (near and "You're here" or "You're in the area"))
        end
    elseif how == "hop" then
        frame.sub:SetText(hop.text)
        frame.arrow:SetArrived(false)
    elseif N.ride then
        -- Who to talk to and how far they are (not the step's own distance:
        -- that's a flight away).
        frame.sub:SetText(ns.rides.Text(N.ride, how == "path" and length or N.ride.toNpc))
        frame.arrow:SetArrived(false)
    elseif N.fly then
        -- The flight master and how far they are (the step itself is a flight away).
        frame.sub:SetText(ns.transit.Text(N.fly, N.fly.toMaster))
        frame.arrow:SetArrived((N.fly.toMaster or 99) <= ns.transit.AT)
    else
        frame.sub:SetText(string.format("%d yd%s%s%s", choice.d,
            N.TravelText(p, choice.point, (how == "path" or how == "gate") and length or choice.d),
            (not facing and b) and (" " .. compass(b)) or "",
            how == "path" and string.format(" (trail, %d yd walk%s)", length, ns.water.Words(N.SwimAhead()))
                or (how == "entrance" and " (it's inside: entrance first)")
                or (how == "gate" and N.GateText(N.via, length)) or "")
            .. (N.port and (": cast " .. N.port) or "")
            .. ((N.jump and not N.port) and (". Quicker: " .. ns.transit.Say(N.jump)) or N.HearthCue(g.key, choice.point, choice.d, GetTime())))
        frame.arrow:SetArrived(false)
    end
    -- On a flight you can't steer: the arrow's two lines are the flight's
    -- (where to, landing in how long, and what comes after).
    local flyTitle, flySub = N.FlightNow(g.text or g.title)
    if flyTitle then
        frame.text:SetText(flyTitle)
        frame.sub:SetText(flySub)
    end
    mark("the arrow's words")
    -- A step that's a cast or a hearthstone away: that icon in the arrow's
    -- place, the arrow small beside it (TravelIcon.lua).
    if N.ShowTravel then pcall(N.ShowTravel, frame, g.key, choice.point, choice.d) end
    mark("travel icon")
    -- (26.52.12) What the arrow says, where it leads and by which way, logged as it changes.
    pcall(N.SayNow, frame, g.key)
    -- Right on the spot (on a spawn spot, or at the step itself): the pillars
    -- run a wave.
    if frame.arrow.SetWave then
        frame.arrow:SetWave(here and frame.arrow.arrived and ((spotD and spotD <= SPOT_ON) or choice.d < ARRIVED * 2))
    end
    local col
    if N:ArrowColorMode() == "distance" then
        -- Grey: in another zone; red far away to green close by; blue in the area.
        col = { N.ArrowColor(N.ArrowState(p, choice.point, here), choice.d) }
    else
        col = choice.waypoint and ns.theme.waypoint or ns.theme.route   -- your waypoint: green
    end
    frame.arrow:SetVertexColor(col[1], col[2], col[3])
    -- The world map's trail and target dot wear the same colour (MapOverlay).
    -- A new table only when the colour changes, so the map can tell.
    local ac = N.arrowColor
    if not (ac and ac[1] == col[1] and ac[2] == col[2] and ac[3] == col[3]) then N.arrowColor = col end
    N.arrowWaypoint = choice.waypoint and true or false
    -- The minimap dot: the arrow's colour, on the step (not on you).
    if ns.minimapPin then
        local aim, dot = N.aim, N.DotPoint(choice, here)
        pcall(ns.minimapPin.Update, ns.minimapPin, p, dot, g, col, here)
        aim.pin, aim.pinPt, aim.pinGoal, aim.pinCol, aim.pinHere = true, dot, g, col, here
    end
    mark("minimap dot")
    updateProf(p)
    mark("profession arrow")
    frame:Show()
    if panel and panel:IsShown() then showPanel()
    elseif ns.db.nav.drawerOpen and not N.drawerRestored then
        -- Open before the /reload: open again, once, now there's a step.
        N.drawerRestored = true
        showPanel()
    end
end

-- (0.35.796) Between full looks: the arrows turn as you turn and the minimap
-- dots move as you walk, from what the last look worked out (N.aim). A
-- position, a facing and a bearing: no route, no words, no garbage to speak of.
function N.Aim()
    local aim = N.aim
    if not (frame and frame:IsShown()) then return end
    if not (aim.on or aim.pin or aim.profX or aim.profPin) then return end
    local p = N:PlayerPos()
    if not p then return end
    local facing = N.ArrowFacing()
    if aim.on and facing and frame.arrow:IsShown() then
        local b = bearing(p, aim.x, aim.y)
        if b then frame.arrow:SetRotation(-(b + facing)) end
    end
    local holder = frame.prof
    if aim.profX and facing and holder and holder:IsShown() then
        local b = bearing(p, aim.profX, aim.profY)
        if b then holder.arrow:SetRotation(-(b + facing)) end
    end
    local MP = ns.minimapPin
    if MP and aim.pin then pcall(MP.Update, MP, p, aim.pinPt, aim.pinGoal, aim.pinCol, aim.pinHere) end
    if MP and aim.profPin and MP.UpdateProf then pcall(MP.UpdateProf, MP, p, aim.profPt, aim.profGoal, aim.profColor, aim.profMini) end
end

-- Pure: seconds between full looks of the arrow (the step, the way there, the
-- words, the minimap). It used to be every 0.1 s, 26 ms of every second and
-- 2.4 MB of garbage a second; turning and the dots don't wait for it (N.Aim).
-- moving: you're moving; fight: in a fight; lite: lite mode.
N.ARROW_EVERY = { moving = 0.5, still = 1.5, fight = 1, lite = 1 }
-- Look again on the next frame (the waypoint changed, a click that changes the step).
function N.Poke() N.poked = true end
-- Pure: a full look on this frame? poked: N.Poke; dirty: the route's steps
-- changed (N.planDirty); dirtyLooked: the last look left it dirty (nothing
-- here to plan: then the clock decides, not every frame); acc: seconds since
-- the last look; every: N.ArrowEvery.
function N.LookNow(poked, dirty, dirtyLooked, acc, every)
    if poked then return true end
    if dirty and not dirtyLooked then return true end
    return acc >= every
end
-- The route gathered again with no event to ask for it (was every 30 s).
N.QUIET_GATHER = 60
-- (0.35.936) Pure: is the gathering with no event due? acc: seconds since the last one of its kind;
-- sinceAny: seconds since any gathering finished. One that an event asked for a moment ago has read
-- everything this one would: it waits its minute from that one too.
function N.QuietDue(acc, sinceAny, every)
    every = every or N.QUIET_GATHER
    return acc > every and (sinceAny or math.huge) > every
end
function N.ArrowEvery(moving, fight, lite)
    local e = N.ARROW_EVERY
    if fight then return e.fight end
    if lite then return e.lite end
    return moving and e.moving or e.still
end

-------------------------------------------------------------------------------
-- Wiring
-------------------------------------------------------------------------------

-- busy: something changed (quest, level, item...) and the route is being
-- redone; the Flow Tracker spins its icon meanwhile. The quiet refresh every
-- 10 s doesn't count, or it would spin all the time.
-- The refresh gathers one step source per frame (~15 frames, a quarter
-- second), then plans in the frame after: all in one frame, a busy refresh
-- could take 30+ ms, a hitch you can see. A change that comes in while it
-- gathers gets one more refresh straight after.
local pendingCollect, gathering, again, busy = false, false, false, false
-- Why the refresh being gathered was asked for (an event, "every 30 s"...):
-- /flow perf lists each cause, how often and what its refreshes cost, so a
-- route that refreshes too often says what keeps asking.
local gatherWhy
local clock = debugprofilestop
function N.Busy() return busy end
function N.MarkAgain() if gathering then again, N.gatherLoud = true, true end end
local collectSoon
local function finishRefresh()
    pendingCollect, gathering, busy = false, false, false
    N.gatheredAt = GetTime()   -- (N.QuietDue)
    if again then again = false; collectSoon(false, "a change while gathering") end
end
-- One gathering, a source (or a piece of one) a call: -> false, or true and the steps once all have answered.
function N.Gatherer()
    local sources = {}
    for key, provider in ns:Each("navGoal") do sources[#sources + 1] = { key = key, provider = provider } end
    local list, i = {}, 0
    local slicing   -- (26.51.32) { key, step } while a source gathers a piece a frame
    local function piece()
        if slicing then
            local ok, done, found = N.SliceStep(slicing.key, slicing.step)
            if not ok or done then
                -- (an error ends the source, as a failing collect does: nothing of it is added; `done` is the error)
                local res = found
                if not ok then res = done end
                pcall(N.AddFound, slicing.key, ok, res, list)
                slicing = nil
            end
            return false
        end
        i = i + 1
        local s = sources[i]
        if not s then return true, list end
        local okS, sliced = false, nil
        if type(s.provider.slices) == "function" then okS, sliced = pcall(s.provider.slices) end
        if okS and type(sliced) == "function" then
            slicing = { key = s.key, step = sliced }
            return piece()   -- (its first piece in this frame, as a whole source was)
        end
        -- gatherFrom pcalls the source; this catches the rest, so a bad
        -- step can't leave the refresh stuck (no route updates ever again).
        local ok, err = pcall(gatherFrom, s.key, s.provider, list)
        if not ok and ns.db.rotation.debug then ns:Print("nav goal " .. s.key .. ": " .. tostring(err)) end
        return false
    end
    return piece
end
N.READY = 2   -- seconds a gathering waits for the verdicts on your bags at most
-- (26.53.66) Half the sources ask what's in your bags is for. After a corpse all of it is decided again, a few things a
-- frame: they'd have it decided whole, in the frame of whoever asks first. What you clicked for waits a moment at most.
-- (26.53.68) And then the rest is decided a thing at a time, not in the next source's frame (D.Settle). w: one gathering's
-- { hand = you asked for it, since = when it began to wait }; again(settled) goes on. -> true: they're all in, go on now
function N.BagsReady(w, again)
    local D = ns.disposition
    if not ns.planJob.On() or D.Warmed() then return true end
    w.since = w.since or GetTime()
    if w.hand then D.Hurry() end
    if GetTime() - w.since < (w.hand and 0.3 or N.READY) then ns.perf.Later(0, again) return false end
    local h = ns.perf.Spread(D.SETTLE_PERF, function(breathe) D.Settle(breathe) end, function() again(true) end)
    if w.hand then h.ms, h.hand = ns.planJob.HAND_MS, true end
    return false
end
-- (26.53.69) Pure: what a gathering knows of your quests: all of it up to when it began, but the quests to pick up only up
-- to when the look they came from began. "Why isn't it accepting this quest?": Mok'thardin's Enchantment was handed in,
-- the next look took two seconds, the steps were gathered meanwhile from the look before, and the route passed for having
-- read it all. pickupsFrom: Q:MissedFrom's as they were gathered (nil: the first look isn't over: it knows of none).
function N.KnowsFrom(readFrom, pickupsFrom) return math.min(readFrom, pickupsFrom or 0) end
local function collectSpread(w, settled)
    w = w or {}
    w.hand = w.hand or N.gatherHand
    if not settled and not N.BagsReady(w, function(s) collectSpread(w, s) end) then return end
    N.gatherHand = nil
    gathering = true
    -- (0.35.826) When this gathering began reading the game: a plan made from it knows every quest
    -- turned in or accepted before then (AutoTurnIn.lua waits for that before refusing a quest offer).
    local readFrom = GetTime()
    local why, spent = gatherWhy or "?", 0
    N.gatherQuiet, N.gatherLoud, N.planKept = not N.gatherLoud, nil, nil
    local piece = N.Gatherer()
    local function step(sure)
        if ns.Paused() then   -- (you went into a dungeon meanwhile: gathered when you're out)
            pendingCollect, gathering, again, busy, N.litePending = false, false, false, false, true
            return
        end
        -- (26.53.68) Your bags changed since the last source: the next one waits for the verdicts too (75 things in one frame).
        if not sure and not N.BagsReady(w, step) then return end
        local t0 = clock and clock()
        local done, list = piece()
        if not done then
            if t0 then spent = spent + clock() - t0 end
            ns.perf.Later(0, step)
            return
        end
        if t0 then spent = spent + clock() - t0 end
        N.CutSpread(list, function(ms)
            N.gatherBegan, N.gatheredFrom = readFrom, N.KnowsFrom(readFrom, N.pickupsFrom)
            if N.planKept then N.planReadAt = N.gatheredFrom end   -- (nothing it read then differs: the plan knows it too)
            if ns.perf and ns.perf.AddPart then ns.perf.AddPart("route: gather steps", why, spent + ms) end
            finishRefresh()
        end)
    end
    step()
end
N._collectSpread = collectSpread   -- (tests)
N.CUT_FIELDS = { "allSteps", "blockedGoals", "deferredGoals", "hiddenGoals", "zoneSummary", "zoneWork", "zoneWorking",
    "zoneLeftOut", "cityLeftOut", "alongGoals" }
-- The gathered steps cut to the route's, a few ms a frame. done(ms): it's over, whole or not.
function N.CutSpread(list, done)
    local h
    local clock_, at, slow = debugprofilestop or function() return 0 end, 0, nil
    local function fn(breathe)
        at = clock_()
        local was = {}
        for _, k in ipairs(N.CUT_FIELDS) do was[k] = N[k] end
        N:CollectSteps(list, function(what)
            local ms = clock_() - at
            if not slow or ms > slow.ms then slow = { ms = ms, what = what } end
            -- (What the views read stays the last gathering's till this one is whole.)
            local half = {}
            for _, k in ipairs(N.CUT_FIELDS) do half[k] = N[k] end
            for _, k in ipairs(N.CUT_FIELDS) do N[k] = was[k] end
            breathe()
            for _, k in ipairs(N.CUT_FIELDS) do N[k] = half[k] end
            at = clock_()
        end)
    end
    local function over(ok, err)
        N.collecting, N.cutSlow = nil, slow
        if not ok then
            ns:Log("nav", "the steps were cut in one go: " .. tostring(err))
            pcall(N.Collect, N, list)
        end
        done(h.spent)
    end
    h = ns.perf.Spread("route: gather steps", fn, over)
    -- (Something asked for the steps at once meanwhile, N:Collect: these are older. They're gathered once more, "again".)
    N.collecting = { Stop = function() h.Stop(); N.collecting = nil; done(h.spent) end }
end
-- Lite mode (a raid, a dungeon, a battleground): the route is gathered at
-- most every N.LITE_GATHER seconds, however many quest and bag events come
-- in (each gathering is some 60 ms of work). Pure: gather now, or later?
N.LITE_GATHER = 20
function N.LiteGather(lite, sinceLast, gap)
    if not lite then return "now" end
    return (sinceLast or math.huge) >= (gap or N.LITE_GATHER) and "now" or "later"
end
-- (0.35.796) A fight holds it too: the route is gathered when the fight ends,
-- or once it has waited N.LITE_GATHER seconds (a fight that goes on and on).
-- Lite mode counts from the last gathering; a fight from when it first held one.
-- -> busy (a fight or lite mode), seconds to weigh against the gap.
function N.GatherWait(fight, lite, now, lastAt, heldSince)
    if fight then return true, now - (heldSince or now) end
    return lite and true or false, now - (lastAt or -1000)
end
function N.GatherNow()
    if ns.Paused() then return "later" end   -- (in a dungeon or a raid: not at all, InsidePause.lua)
    if ns.startUp.Waits("route") then return "later" end   -- (just loaded: it stands in line, StartUp.lua)
    if ns.routeReady.TooEarly() then return "later" end    -- (26.53.244: it asks itself once your log and the quest data are read)
    local fight = ns.InFight and ns.InFight() or false
    if fight then N.heldSince = N.heldSince or GetTime() end
    local busyNow, since = N.GatherWait(fight, ns.Lite and ns.Lite(), GetTime(), N.liteGatherAt, N.heldSince)
    return N.LiteGather(busyNow, since)
end
collectSoon = function(quiet, why, secs, now)   -- (now: in a fight too, you asked for it)
    -- (Held, waiting or already gathering: what it was asked for isn't forgotten.)
    if not quiet and not ns.sameSteps.QUIET[why or ""] then N.gatherLoud = true end
    if ns.Paused() or not now and N.GatherNow() == "later" then
        N.litePending = true
        return
    end
    N.liteGatherAt, N.litePending, N.heldSince = GetTime(), nil, nil
    if not quiet then busy = true end
    if now then N.gatherHand = true end
    if pendingCollect then
        -- Waiting the 1 s: this change is picked up anyway. Gathering: the
        -- sources already read may be out of date, so go again after.
        if gathering and not quiet then again = true end
        return
    end
    pendingCollect = true
    gatherWhy = why or (quiet and "a minute with no event") or "?"
    ns.perf.Later(secs or 1, function() collectSpread() end)
end
local function scheduleCollect(why) collectSoon(false, why) end
-- (26.53.54) After a login or a /reload: the first gathering, when its turn comes (StartUp.lua). In a fight too: what's
-- begun there is the asking (N.GatherNow weighs the fight from then on), and a gathering takes a source a frame.
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) then return end
    ns.startUp.Queue("route", "route", function() scheduleCollect("PLAYER_ENTERING_WORLD") end, 1, { windows = { "FlowTracker" } })
end)
ns:Register("insidePause", "route", { went = function()
    N.cameOutAt = GetTime()
    scheduleCollect("out of a dungeon")
end })
-- Other modules: re-plan soon (throttled). `why` names the cause in /flow perf.
function N.RequestCollect(why) collectSoon(false, type(why) == "string" and why or "another part of Flow") end
-- (26.52.47) You ticked a kind of step on or off: from the next frame, one source a frame, so the route has it in
-- about a third of a second. It was gathered whole in the click: every source in one frame, over 100 ms with the
-- game standing still. In a fight or lite mode the gathering waits, and a click shouldn't. (26.53.55: a source a frame there
-- too, and for every other setting that gathered whole in its click.)
function N.Ticked(why)
    ns.routeChoices.Mark()
    ns.startUp.Need("route")
    if ns.Paused() then N.litePending = true return end
    N.planHand = true   -- (the plan after it is yours: it doesn't wait for the fight, PlanJob.lua)
    collectSoon(false, type(why) == "string" and why or "a tick in the route's kinds", 0, true)
end

-- (26.53.56) What a step was there to get is in your bags now (a key: NeedsFirst.lua): from the next frame, in a fight and in
-- a dungeon's lite mode too. It comes a few times an hour, and until then the arrow points back at whoever had it.
function N.GotIt(why)
    if ns.Paused() then N.litePending = true return end
    N.planHand = true
    collectSoon(false, why, 0, true)
end

-- Money changed: re-plan only when it crosses a skipped step's cost (so it
-- comes back) or drops below a planned step's cost (so it's skipped).
ns:On("PLAYER_MONEY", function()
    local money = GetMoney()
    for _, d in pairs(ns.db.nav.deferred or {}) do
        if d.cost and d.cost <= money then scheduleCollect("money") return end
    end
    for _, g in ipairs(goals or {}) do
        if g.cost and g.cost > money then scheduleCollect("money") return end
    end
end)

-- Per character: the steps you skipped, money-blocked steps, your Custom route
-- pick. (Trails, cave entrances and settings stay shared: they're the same
-- for everyone.) Steps hidden before the split stay hidden for everyone.
ns:PerCharacter("nav.hidden", { adopt = function(old) return old end })
ns:PerCharacter("nav.deferred")
ns:PerCharacter("nav.selectedKey")
ns:PerCharacter("nav.trip")   -- (0.35.631: the trip your hearthstone was spent on)
-- How many steps the map and the Flow Tracker show: each character's own, so
-- a new character always starts with "Next step only" (nothing saved = 1),
-- simple, whatever your other characters chose.
ns:PerCharacter("nav.stopsShown")
ns:PerCharacter("nav.stopsArea")
ns:PerCharacter("nav.areaMerged")
ns:On("PLAYER_LOGIN", function()
    local d = ns.db and ns.db.nav
    if not d then return end
    d.stopsShown, d.stopsArea, d.areaMerged = N.MergeArea(d.stopsShown, d.stopsArea, d.areaMerged)
end)

ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.graphs = saved.nav.graphs or {}
    if saved.nav.enabled == nil then saved.nav.enabled = true end
    if saved.nav.learn == nil then saved.nav.learn = true end
    -- Restore your Custom route's pick from before the reload ("selected" is
    -- the older name of "custom").
    N.loadedAt = GetTime()
    if saved.nav.sorter == "selected" then saved.nav.sorter = "custom" end
    -- 0.35.157: the three routes became one tick per kind of step. Once: your
    -- saved route (Quests only / Optimal / Completionist, professions on or
    -- off) becomes the same ticks.
    if saved.nav.kinds == nil then saved.nav.kinds = N.ModeKinds(saved.nav.mode or "optimal", saved.nav.professions) end
    -- (0.35.586) Professions "nodes only" for everyone, once: "professions on but no arrow ... the user
    -- will show the places to get their professions done on the minimap, but it will not impact the
    -- actual steps in the order ... I think that should almost be the default mode." Herbs and ore near
    -- you stay on the minimap and in the Flow Tracker (Crafting/Nearby.lua); tick Professions under Route
    -- includes to have its steps on the route again.
    if not saved.nav.profNodesOnly then
        saved.nav.profNodesOnly = true
        saved.nav.kinds = saved.nav.kinds or {}
        saved.nav.kinds.professions = false
        saved.nav.professions = false
    end
    -- The modern arrow came after "3D" was the default (and the old switch
    -- could only say 3D or flat): a saved "3D" moves to the modern one, once.
    if not saved.nav.arrowModern then
        saved.nav.arrowModern = true
        if saved.nav.arrowStyle == "3d" then saved.nav.arrowStyle = nil end
    end
    -- (0.35.632) "On the minimap only" was Professions taken off the route, so the steps vanished from
    -- the Flow Tracker too. It's now a way to show them (off the route, no arrow, named above your top
    -- step): those who had it get the new one, once.
    if not saved.nav.profShowV then
        saved.nav.profShowV = 1
        local kinds = saved.nav.kinds
        if not (kinds and kinds.professions == true) then
            saved.nav.kinds = kinds or {}
            saved.nav.kinds.professions = true
            saved.nav.professions = true
            saved.nav.profArrow, saved.nav.profMinimap, saved.nav.profArrowSide = true, true, false
        end
    end
    N.selection = ns.picks.Load(saved.nav)   -- (26.52.101: everything you put first)
    ns.theme:UpdateRoute()
    frame = buildArrow()
    frame:Hide()   -- (until its first look: as it's built, it points straight up)
    local acc, collectAcc, aimAcc = 0, 0, 0
    local dirtyLooked, resting = false, false
    local timedUpdate = ns.perf.Wrap(N.ARROW_ROW, update)
    ns.perf.PartsLabel(N.ARROW_ROW, "most in", 6)   -- (0.35.836: choosing the step is split in three, so six show)
    local timedAim = ns.perf.Wrap("arrow: turning (10/s)", N.Aim)
    local driver = CreateFrame("Frame")
    ns.perf.SetOnUpdate(driver, function(_, dt)
        acc, collectAcc, aimAcc = acc + dt, collectAcc + dt, aimAcc + dt
        -- (26.53.32) In a dungeon or a raid: one look, which puts the arrow away, and then nothing until you're out.
        if not ns.Paused() then resting = false
        elseif resting then return
        else resting, N.poked = true, true end
        -- Quiet refresh: events (quests, items, level, skills) already
        -- re-plan at once; this only catches what has no event. Every
        -- N.QUIET_GATHER s, and never in a fight or lite mode (0.35.796).
        local lite = ns.Lite and ns.Lite()
        local fight = ns.InFight and ns.InFight() or false
        if not lite and not fight and N.QuietDue(collectAcc, GetTime() - (N.gatheredAt or -1000)) then collectAcc = 0; collectSoon(true) end
        -- (What a fight or lite mode held back: once its gap has passed, or it has ended.)
        if N.litePending and N.GatherNow() == "now" then collectSoon(true, "held back in a fight or lite mode") end
        -- A full look every N.ArrowEvery seconds, or at once when the route
        -- or your waypoint changed; in between, N.Aim turns the arrows.
        local every = N.ArrowEvery((ns.going.Speed() or 0) > 0, fight, lite)
        if not N.LookNow(N.poked, N.planDirty, dirtyLooked, acc, every) then
            if aimAcc >= 0.1 then aimAcc = 0; pcall(timedAim) end
            return
        end
        acc, aimAcc, N.poked = 0, 0, nil
        -- (0.35.938: through Problems.lua's P.Call, which keeps who called what when it errors.)
        local ok, err
        if ns.problems and ns.problems.Call then ok, err = ns.problems.Call(timedUpdate) else ok, err = pcall(timedUpdate) end
        -- (Still dirty after a look: no steps here to plan. Don't look every frame for it.)
        dirtyLooked = N.planDirty and true or false
        if not ok then
            -- (0.35.787: and on the problems list, once a new error: Problems.lua P.Caught.)
            if err ~= N.lastError then ns:Log("nav", err); if ns.problems and ns.problems.Caught then pcall(ns.problems.Caught, err) end end
            N.lastError = err
            if ns.db.rotation.debug then ns:Print("nav: " .. tostring(err)) end
        end
    end, function() return resting and 0.25 or 0 end)   -- (26.53.88: in a dungeon it only looks whether you're out)
end)

for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "QUEST_ACCEPTED",
                      "QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP",
                      "SKILL_LINES_CHANGED", "TRAINER_CLOSED", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE" }) do
    ns:On(ev, function() scheduleCollect(ev) end)
end

-- The game fires QUEST_LOG_UPDATE for many things that change nothing: 25 of
-- 71 route refreshes in six minutes were this event, each about 22 ms with
-- the re-plan it sets off (/flow perf, 0.35.152). So the route refreshes
-- only when your log really differs: a quest added or gone, an objective's
-- count, a quest completed.
function N.LogSignature(entries)
    local parts = {}
    for _, q in ipairs(entries or {}) do
        parts[#parts + 1] = tostring(q.id) .. (q.complete and "!" or "")
        for _, o in ipairs(q.objectives or {}) do
            parts[#parts + 1] = tostring(o.text) .. (o.finished and "+" or "")
        end
    end
    return table.concat(parts, "|")
end
-- true when `sig` differs from the last one seen (nil: couldn't read the log: refresh).
local lastLog
function N.LogChanged(sig)
    if sig ~= nil and sig == lastLog then return false end
    lastLog = sig
    return true
end
ns:On("QUEST_LOG_UPDATE", function()
    if ns.Paused() then N.litePending = true return end   -- (gathered when you're out, whatever changed)
    ns.perf.Soon("route: did your log change?", function()
        local ok, sig = pcall(function() return N.LogSignature(ns.quests.LogEntries()) end)
        if N.LogChanged(ok and sig or nil) then scheduleCollect("QUEST_LOG_UPDATE") end
    end)
end)

ns.commands.nav = function(arg)
    arg = (arg or ""):lower()
    local cfg = ns.db.nav
    if arg == "on" or arg == "off" then
        cfg.enabled = (arg == "on")
        ns.insideView.Refresh()   -- (26.53.33: in a dungeon its view stands there)
        ns:Print("navigation arrow " .. arg)
    elseif arg:find("^frame") then
        local v = arg:match("^frame%s+(%a+)")
        if (v == "full" or v == "ring") and ns.minimapFrame then ns.minimapFrame.SetFrameStyle(v) end
        ns:Print("minimap frame style: " .. (ns.minimapFrame and ns.minimapFrame.FrameStyle(cfg) or "full") .. " (/flow nav frame full or ring)")
    elseif arg:find("^markers") then
        -- /flow nav markers dots|arrows: the minimap frame's groove markers (MinimapFrame.lua).
        local v = arg:match("^markers%s+(%a+)")
        if v == "dots" or v == "arrows" then
            cfg.minimapMarkers = v
            if ns.minimapFrame and ns.minimapFrame.MarkersChanged then ns.minimapFrame:MarkersChanged() end
        end
        ns:Print("minimap frame markers: " .. (cfg.minimapMarkers == "arrows" and "small arrows" or "dots") .. " (/flow nav markers dots|arrows)")
    elseif arg:find("^profarrow") then
        local v = arg:match("^profarrow%s+(%a+)")
        -- (0.35.975: "echo": the echo of the main arrow, not checked in game yet. "on" keeps the way you had.)
        if v == "echo" then N:SetProfArrowShown(true, "echo")
        elseif v == "on" and N.ProfShow() == "echo" then N:SetProfArrowShown(true, "echo")
        elseif v == "on" or v == "off" then N:SetProfArrowShown(v == "on", N.ProfShow() == "beside") end
        local state = "off (professions: " .. N.ProfShow() .. ")"
        if N.ProfArrowShown() then state = "on" .. (N.ProfShow() == "echo" and ": the echo of the main arrow (not checked in game yet)" or "") end
        ns:Print("faint profession arrow: " .. state .. " (/flow nav profarrow on|off|echo)")
    elseif arg:find("^professions") then
        local v = arg:match("^professions%s+(%a+)")
        N:SetKind("professions", v ~= "off")
        ns:Print("professions on the route: " .. (N:Includes("professions") and "on" or "off"))
    elseif arg:find("^include") then
        -- /flow nav include all|none, or <kind> on|off (the route menu's ticks).
        local what, v = arg:match("^include%s+(%S+)%s*(%a*)")
        if what == "all" or what == "none" then
            N:SetAllKinds(what == "all")
        elseif what then
            for _, k in ipairs(N.Kinds()) do
                if k.key:lower() == what then N:SetKind(k.key, v ~= "off") end
            end
        end
        local names = {}
        for _, k in ipairs(N.Kinds()) do names[#names + 1] = k.key .. (N:Includes(k.key) and " on" or " off") end
        ns:Print("route includes: " .. table.concat(names, ", ") .. ". /flow nav include all, none, or <kind> on / off")
    elseif arg:find("^sort") then
        -- Any registered route objective (XpValue.lua): /flow nav sort <key>.
        local key = arg:match("^sort%s+(%S+)")
        if key == "xp" then ns:Print(ns.xpValue.GONE)
        elseif key then
            ns.routeMode.Choose(key)
            local order = ns.routeMode.Order()
            ns:Print("route optimises for: " .. ((ns:Get("routeObjective", order or "") or select(2, ns.xpValue:Objective())).label or key))
        else
            ns:Print("route orders (now: " .. (ns.xpValue:Objective()) .. "):")
            for _, o in ipairs(ns.xpValue:List()) do print("  " .. o.key .. " - " .. o.label) end
            print("  /flow nav sort <key>")
        end
    elseif arg:find("^st[eo]ps") then
        -- How many upcoming steps the map and the Flow Tracker show.
        local v = arg:match("^st[eo]ps%s+(%S+)")
        local n = v and tonumber(v)
        if v == "area" then
            N:SetArea(true)
            ns:Print("steps on the map and in the Flow Tracker: " .. N:StopsShownLabel())
        elseif v == "all" or (n and n >= 1) then
            N:SetStopsShown(n)
            ns:Print("steps on the map and in the Flow Tracker: " .. N:StopsShownLabel())
        else
            ns:Print("steps shown: " .. N:StopsShownLabel() .. ". /flow nav steps area|1|3|5|10|all (any number works)")
        end
    elseif arg == "xp" or arg == "xp on" then ns:Print(ns.xpValue.GONE)
    elseif arg == "xp off" or arg == "distance" then
        ns.routeMode.Choose("distance")
        ns:Print("route sorting: shortest path")
    elseif arg == "skipped" or arg == "hidden" or arg == "unskip" or arg == "unhide" then
        -- Clear every skip (a step's right-click menu), or list the steps. (hidden, unhide: the words until 26.53.112.)
        local n = 0
        for _ in pairs(cfg.hidden or {}) do n = n + 1 end
        if arg == "skipped" or arg == "hidden" then
            ns:Print(n .. " skipped step(s):")
            for _, l in ipairs(N.HiddenLines(N.hiddenGoals, cfg.hidden)) do ns:Print(l) end
            ns:Print("/flow nav unskip clears every skip")
        else
            cfg.hidden = {}
            N.Ticked("steps you brought back")
            ns:Print(n .. " skipped step(s) back on the route.")
        end
    elseif arg == "arrow modern" or arg == "arrow 3d" or arg == "arrow flat" then
        N:SetArrowStyle(arg:match("^arrow (%w+)$"))
        ns:Print("arrow: " .. N:ArrowStyle())
    elseif arg == "arrowcolor distance" or arg == "arrowcolor route" or arg == "arrowcolor" then
        if arg ~= "arrowcolor" then N:SetArrowColorMode(arg:match("^arrowcolor (%a+)$")) end
        ns:Print("arrow colour: " .. (N:ArrowColorMode() == "distance"
            and "by distance (grey: another zone, orange to green: closing in, blue: in the area)"
            or "the route's colour (your waypoint green)") .. ". /flow nav arrowcolor distance or route")
    elseif arg == "why" then
        -- What the route is made of, and what Flow wanted but couldn't place.
        ns:Print(string.format("route: includes %s; Questie %s",
            N.KindsSummary(function(k) return N:Includes(k) end),
            ns.quests:Source() and ns.quests:Source().label or "not found"))
        local byProvider = {}
        for _, g in ipairs(goals) do
            local placed = g.points and #g.points > 0
            local b = byProvider[g.provider] or { n = 0, placed = 0 }
            b.n = b.n + 1
            if placed then b.placed = b.placed + 1 end
            byProvider[g.provider] = b
        end
        for prov, b in pairs(byProvider) do
            print(string.format("  %s: %d goal(s), %d with a location", prov, b.n, b.placed))
        end
        -- The quests-to-pick-up scan: what it looked at and why it left some out.
        local st = ns.quests.scanStats
        if not st then
            print("  quests to pick up: scan not finished yet")
        elseif st.failed then
            print("  quests to pick up: scan failed: " .. st.failed)
        else
            print(string.format("  quests to pick up: %d kept (%d not done, %d here, %d too high level, %d not for you, %d taken since, or wait for a lead-in)",
                #(ns.quests:Missed() or {}), st.scanned or 0, st.here or 0, st.level or 0, st.notDoable or 0, (st.kept or 0) - #(ns.quests:Missed() or {})))
        end
        local missing = {}
        for name in pairs(ns.places.missing or {}) do missing[#missing + 1] = name end
        if #missing > 0 then
            print("  couldn't find on the map: " .. table.concat(missing, ", "))
            print("  (talk to them once and Flow remembers where they stand)")
            table.sort(missing)
            for i = 1, math.min(3, #missing) do print("    " .. ns.places:Explain(missing[i])) end
        end
        -- Quests in your log Flow can't put on the route, and why (Goals.lua).
        for _, u in ipairs(ns.quests.unplaced or {}) do
            print(string.format("  can't place: %s [%s] - %s", tostring(u.title), tostring(u.id), u.why))
        end
        for _, e in ipairs(ns.quests.classSteps or {}) do
            print("  class quest: " .. ns.quests.ClassQuestLine(e))
        end
        -- How you leave where you are: a ride (Rides.lua), your hearthstone (Hearth.lua).
        if N.ride then print("  way out: " .. ns.rides.Text(N.ride)) elseif N.rideHint then print("  way out: " .. N.rideHint) end
        if ns.hearth and ns.hearth.Line then print("  " .. ns.hearth.Line()) end
        local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        print("  your map: " .. tostring(here) .. ", Elwynn zone lookup: " .. tostring(ns.quests:UiMapForArea(12)))
        print("  plan: " .. (N.plan and #N.plan or 0) .. " stop(s)")
        -- (0.35.427) Does the plan keep to your zones? Said here so a snapshot shows it.
        do
            local keys, finished = {}, {}
            -- (26.52.13: a finished quest's hand-in is planned wherever it is: not a fault.)
            for _, s in ipairs(N.plan or {}) do
                keys[#keys + 1] = s.goal.key
                -- (26.52.84: nor a quest in your log, which comes after your zones: P.HeldPlaces.)
                if s.goal.finished or ns.planner.Held(s.goal.key) then finished[s.goal.key] = true end
            end
            local fault = ns.planner.ZoneFault(keys, N.planHere, N.planAway, finished)
            print("  zones check: " .. (fault > 0 and string.format("WRONG: %d step(s) outside your zones are planned while steps inside them are left off", fault)
                or "the plan keeps to your zones"))
        end
        -- The route itself (also saved in the diagnostics for Claude to check).
        local free, max = ns.quests:FreeSlots()
        print(string.format("  quest log: %d free of %d; bound to %s", free, max, tostring(GetBindLocation and GetBindLocation())))
        for _, g in ipairs(N.blockedGoals or {}) do
            print(string.format("  blocked: %s - %s [%s]", tostring(g.text or g.title), tostring(g.blockedBy), g.key))
        end
        local nHidden = 0
        for _ in pairs(cfg.hidden or {}) do nHidden = nHidden + 1 end
        if nHidden > 0 then print(string.format("  skipped by you: %d step(s) (/flow nav unskip)", nHidden)) end
        local labels = N:PlanLabels(N.plan or {})
        local noWhy = {}
        for i, s in ipairs(N.plan or {}) do
            -- (26.52.63) Why each step is there, as its card says it (WhyHere.lua).
            local why, reasons = ns.whyHere.Plain(s.goal)
            if reasons == 0 then noWhy[#noWhy + 1] = tostring(s.goal.key) end
            if i <= 25 then
                print(string.format("  %s %s  +%d yd  [%s]", labels[i], s.goal.text or s.goal.title or "?", s.leg or 0, s.goal.key))
                print("      why: " .. why)
            elseif i == 26 then print("  ...") end
        end
        print("  why it's here: " .. (#noWhy > 0 and string.format("%d planned step(s) with no reason: %s", #noWhy, table.concat(noWhy, ", "))
            or "every planned step has a reason"))
        local p = N:PlayerPos()
        if p then print(string.format("  you: map %d at %.1f, %.1f", p.map, p.x * 100, p.y * 100)) end
        -- Objectives in your log that didn't make this plan: how far their
        -- nearest known spot is, how many spots Flow kept of the ones Questie
        -- knows, and why it isn't planned (26.52.84, WhyOff.lua).
        if p then
            local onRoute = {}
            for _, s in ipairs(N.plan or {}) do onRoute[s.goal.key] = true end
            for _, g in ipairs(goals) do
                if g.key:find("^%d+:%d+$") and not onRoute[g.key] then
                    local _, d = nearestPoint(g, p)
                    print(string.format("  not on this plan: %s  nearest spot %s, %d spot(s) of %s known  [%s]",
                        tostring(g.text or g.title), d and (math.floor(d) .. " yd") or "none here",
                        g.points and #g.points or 0, tostring(g.known or "?"), g.key))
                    print("      why not: " .. tostring((ns.whyOff.Of(g)) or ns.whyOff.NONE))
                end
            end
        end
    elseif arg == "quests" or arg == "optimal" or arg == "complete" then
        N:SetMode(arg)
        ns:Print(arg == "quests" and "following your current quests only"
            or arg == "complete" and "completionist: every quest in the zones you're questing in, any level, shortest order"
            or "following the optimal path (quests, pickups, trainers, skill-ups)")
    elseif arg == "learn" then
        cfg.learn = not cfg.learn
        ns:Print("trail learning " .. (cfg.learn and "on" or "off"))
    elseif arg == "forget" then
        for c in pairs(cfg.graphs) do N.NetworkChanged(c, "forgotten: /flow nav forget") end
        wipe(cfg.graphs); wipe(grids); route = nil; lastNode = nil
        ns:Print("forgot all learned trails")
    else
        local nodes = 0
        for _, g in pairs(cfg.graphs) do nodes = nodes + #g.x end
        ns:Print(string.format("%d goals, %d learned trail points. Last error: %s",
            #goals, nodes, tostring(N.lastError or "none")))
        print("  /flow nav on|off|learn|forget. Ctrl-drag the arrow to move it.")
    end
end

-- Timed for /flow perf.
N.CollectSteps = N.Collect   -- (untimed: for work that times itself, N.CutSpread)
N.Collect = ns.perf.Wrap("route: gather steps", N.Collect)
-- (0.35.936) Each cause's "worst" is one whole refresh, all its frames together (a source a frame,
-- then the plan: some 16 frames), never one frame's time, which is what the rows "gather: ..." and
-- this row's own worst say. The label says so: 63 ms "every 30 s" read as a hitch, and wasn't one.
ns.perf.PartsLabel("route: gather steps", "whole refreshes (each over some 16 frames, not one), after", 8)   -- (each cause: collectSpread)

-- A Flow window you can switch off (/flow nav off): the menus offer it back (Menu.lua).
-- The Flow menu's "Arrow" section: its style (one of three), its colour,
-- the faint profession arrow's text, and the drawer back beside it.
-- (0.35.626) inMenu: the arrow's own right-click menu, where the arrow's words go with its look
-- ("I think all those are kind of the same. They're controlling the actual arrow"), and the faint
-- arrow's words are with the profession arrow's options (N.ProfMenuItems), not here a second time.
function N:ArrowMenuItems(inMenu)
    local items = {}
    for _, st in ipairs(N.ARROW_STYLES) do
        items[#items + 1] = { text = st[2], radio = true, checked = N:ArrowStyle() == st[1], choice = "How the arrow looks",
            find = { "pointer", "needle", "style", "arrow look" },
            func = function() N:SetArrowStyle(st[1]) end }
    end
    items[#items + 1] = { text = "Colour by distance", checked = N:ArrowColorMode() == "distance", same = "Arrow colour by distance",
        tip = "Ticked: grey in another zone, orange to green as you close in, blue in the area. Not ticked: the route's colour.",
        func = function() N:SetArrowColorMode(N:ArrowColorMode() == "distance" and "route" or "distance") end }
    local cfg = ns.db.nav
    if inMenu then
        for _, s in ipairs(N.TEXT_SIDES) do
            items[#items + 1] = { text = s[2], stay = true, checked = N.TextSide() == s[1], tip = s[3],
                refresh = function(it) it.checked = N.TextSide() == s[1] end,
                func = function() N.SetTextSide(N.TextSide() ~= s[1] and s[1] or nil) end }
        end
        -- (0.35.975) Tucked under the main arrow the echo takes no mouse: its own options here too.
        for _, it in ipairs(N.EchoMenuItems()) do items[#items + 1] = it end
    end
    -- (Only once you've Ctrl-dragged the drawer somewhere of its own.)
    if cfg.drawerPoint then
        items[#items + 1] = { text = "Drawer next to the arrow (again)", func = function()
            cfg.drawerPoint = nil
            if panel and panel:IsShown() then panel.side = placeDrawer(panel, frame) end
        end }
    end
    return items
end

-- (26.53.210) The arrow's own menu (S.HOMES.arrow): how it looks first, then its text and the profession arrow, a part
-- each. The same rows as above, sorted; the arrow's ticks join them by their `under` (SettingsHomes.lua).
function N.ArrowRows()
    local first, text, echo = {}, { { title = true, text = "Its text" } }, { { title = true, text = "Profession arrow" } }
    local sides = {}
    for _, s in ipairs(N.TEXT_SIDES) do sides[s[2]] = true end
    for _, it in ipairs(N.TravelMenuItems()) do first[#first + 1] = it end
    local inEcho = false
    for _, it in ipairs(N:ArrowMenuItems(true)) do
        if it.rule then inEcho = true
        elseif sides[it.text] then text[#text + 1] = ns.settings.Shorten(it, it.text, it.tip)
        elseif it.text == "Drawer next to the arrow (again)" then first[#first + 1] = it
        elseif inEcho then if not it.caption then echo[#echo + 1] = it end
        else first[#first + 1] = it end
    end
    for _, part in ipairs({ text, echo }) do for _, it in ipairs(part) do first[#first + 1] = it end end
    return first
end

ns:Register("window", "arrow", { name = "Flow Arrow", short = "Arrow", order = 10,
    hidden = function() return ns.db.nav.enabled == false end,
    show = function() ns.commands.nav("on") end,
    hide = function() ns.commands.nav("off") end })

-- Its ticks (where each stands: SettingsHomes.lua).
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "route", topic = "travel.arrow",
        label = "Arrow colour by distance", synonyms = { "color" },
        tip = "Grey while the step is in another zone, red when it's far away turning yellow then green as you close in, blue once you're in its area. Off: the route's colour (purple / blue / orange), green for your own waypoint.",
        get = function() return N:ArrowColorMode() == "distance" end,
        set = function(on) N:SetArrowColorMode(on and "distance" or "route") end,
    })
    ns.settings:AddCheck({
        group = "route", topic = "travel.arrow",
        label = "Arrow follows paths you've walked", synonyms = { "roads", "tracks" },
        tip = "On (default): the arrow follows a path you've walked before when that's at most half again as long as the straight line (round a cliff, along a road), and the world map's dotted path bends with it. Into caves and buildings, and into places with their own way in, it always takes the way you've used. Off: straight at the step, except those.",
        get = function() return ns.db.nav.arrowPaths ~= false end,
        set = function(on) ns.db.nav.arrowPaths = on and true or false end,
    })
    ns.settings:AddCheck({
        group = "route", topic = "travel.arrow",
        label = "Faint profession arrow", editMode = true,
        editPlace = "Arrow", frame = function() return N.arrowFrame and N.arrowFrame.prof end,   -- edit mode: its own box
        note = "(puts Professions on the route)",
        tip = "Profession steps (training, skill-ups) get their own route and a faint dark grey arrow behind "
            .. "the main one, with their name above it. The main arrow then only takes you to quests. "
            .. "Off (default): profession steps are shown on the minimap only, and the Flow Tracker names the next one. "
            .. "The same choice as the Flow menu, Route includes, Professions.",
        get = function() return N.ProfArrowShown() end,
        -- (0.35.975: ticked with the echo chosen, it stays the echo.)
        set = function(on) N:SetProfArrowShown(on, N.ProfShow() == "echo" and "echo" or N.ProfShow() == "beside") end,
    })
    ns.settings:AddCheck({
        group = "route", topic = "travel.arrow",
        label = "Profession arrow beside the main one",
        note = "(down and to its right)",
        tip = "The faint profession arrow (ticking this turns it on) sits down and to the right of the main arrow, with its words under it, "
            .. "and the main arrow keeps its size. Off: a long faint needle under the main arrow.",
        get = function() return N.ProfShow() == "beside" end,
        set = function(on) N:SetProfArrowShown(true, on) end,
    })
    ns.settings:AddCheck({
        group = "route", topic = "travel.route",
        label = "Finish each zone before leaving it",
        note = "(the zone you're in, then the next one)",
        tip = "On: the route finishes one zone at a time: the one you're in, then the one you can be done with soonest (the way there plus two minutes for each quest of yours in it), on any continent. "
            .. "What's too hard, or waits for a group, a dungeon or a step elsewhere, doesn't keep you. What you started comes before new quests in other zones, and your quests in zones you didn't tick count too. "
            .. "Off (default): the zone you're in comes first and the rest is the shortest trip, with only the zones ticked in the Flow menu (Zones).",
        get = function() return N.ZonesFirstSet() end,
        set = function(on) N.SetZonesFirst(on) end,
    })
end
