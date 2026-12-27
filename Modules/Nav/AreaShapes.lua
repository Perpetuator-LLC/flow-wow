-------------------------------------------------------------------------------
-- Flow - Nav/AreaShapes.lua
-- The shape of a step's area, and whether a place is in it: one answer for the
-- minimap's clouds (MinimapPin.lua), what they say when you point at them
-- (AreaTip.lua) and the world map's.
--
-- A step's spots that lie close together are one patch: the outline round a
-- circle of SH.YARDS at each of them. It's worked out in the world's own yards,
-- once for each step, and kept until its spots change; the minimap only moves,
-- turns and scales it. (It was worked out again in pixels five times a second,
-- from the spots in view, so a patch also changed shape as a spot came over the
-- minimap's edge.)
-------------------------------------------------------------------------------

local _, ns = ...
local SH = {}
ns.areaShapes = SH

SH.YARDS = 45     -- the circle round a spot (the arrow's ring, the world map's discs)
SH.CORE = 0.62    -- the brighter middle of a patch, as a share of it
SH.GAP = 3        -- spots within this many circles' radii of each other are one patch
SH.KEEP = 60      -- shapes kept

-------------------------------------------------------------------------------
-- The minimap and the world (pure)
-------------------------------------------------------------------------------

-- Yards east and south of you -> pixels right and up of the minimap's middle.
-- scale: pixels a yard; c, s: a rotating minimap's turn (1, 0: north is up).
function SH.ToMini(east, south, scale, c, s)
    local x, y = east * scale, -south * scale
    if c ~= 1 or s ~= 0 then return x * c - y * s, x * s + y * c end
    return x, y
end
-- And back: pixels from the middle -> yards east and south of you.
function SH.FromMini(x, y, scale, c, s)
    if c ~= 1 or s ~= 0 then x, y = x * c + y * s, -x * s + y * c end
    return x / scale, -y / scale
end
-- Is a place on the minimap you see? radius: half its width; square: its shape.
function SH.InMap(x, y, radius, square)
    if square then return x >= -radius and x <= radius and y >= -radius and y <= radius end
    return x * x + y * y <= radius * radius
end
-- Is the player's minimap square? (An add-on that makes it so says it with GetMinimapShape.)
function SH.Square()
    if not GetMinimapShape then return false end
    local ok, shape = pcall(GetMinimapShape)
    return ok and shape == "SQUARE" or false
end

-- Is x, y in a convex outline ({ {x, y}, ... } in order, either way round)?
function SH.Inside(poly, x, y)
    local m, side = #poly, 0
    if m < 3 then return false end
    for i = 1, m do
        local a, b = poly[i], poly[i < m and i + 1 or 1]
        local cross = (b[1] - a[1]) * (y - a[2]) - (b[2] - a[2]) * (x - a[1])
        if cross > 0 then
            if side < 0 then return false end
            side = 1
        elseif cross < 0 then
            if side > 0 then return false end
            side = -1
        end
    end
    return true
end

-------------------------------------------------------------------------------
-- A step's shape
-------------------------------------------------------------------------------

local function circle(ring, x, y, r)
    for k = 0, 11 do
        local a = k * math.pi / 6
        ring[#ring + 1] = { x + r * math.cos(a), y + r * math.sin(a) }
    end
end

local byGoal = setmetatable({}, { __mode = "k" })   -- [goal] = its shape (a goal is made again with each route)
local byKey, nKeys = {}, 0
SH.builds = 0   -- (tests, diagnostics)

local function sum(points)
    local s = 0
    for _, pt in ipairs(points) do s = s + (pt.wx or 0) * 7 + (pt.wy or 0) end
    return s
end

-- A step's shape: { points, n, x1, x2, y1, y2 per continent (box), patches = { [cont] = { patch } } }, or nil.
-- The patches are only worked out when they're first asked for (SH.Patches).
function SH.Of(goal)
    if not (goal and goal.area and goal.points) then return nil end
    local e = byGoal[goal]
    if e and e.points == goal.points and e.n == #goal.points then return e end
    local key, total = goal.key, sum(goal.points)
    e = key and byKey[key]
    if not (e and e.n == #goal.points and e.sum == total) then
        e = { n = #goal.points, sum = total, box = {}, patches = {}, separate = goal.separate }
        for _, pt in ipairs(goal.points) do
            if pt.wx and pt.wy and pt.cont then
                local b = e.box[pt.cont]
                if not b then e.box[pt.cont] = { pt.wx, pt.wx, pt.wy, pt.wy }
                else
                    b[1], b[2] = math.min(b[1], pt.wx), math.max(b[2], pt.wx)
                    b[3], b[4] = math.min(b[3], pt.wy), math.max(b[4], pt.wy)
                end
            end
        end
        if key then
            if byKey[key] == nil then nKeys = nKeys + 1 end
            if nKeys > SH.KEEP then byKey, nKeys = {}, 1 end
            byKey[key] = e
        end
    end
    e.points = goal.points
    byGoal[goal] = e
    return e
end

-- Its patches on a continent: { { edge = outline, core = the smaller one, x, y (middle), r (how far it reaches) } }.
function SH.Patches(goal, cont)
    local e = SH.Of(goal)
    if not e or cont == nil then return nil end
    if e.patches[cont] ~= nil then return e.patches[cont] or nil end
    local M = ns.mapOverlay
    if not (M and M._hull and M._clusters) then return nil end
    SH.builds = SH.builds + 1
    local pts = {}
    for _, pt in ipairs(goal.points) do
        if pt.wx and pt.wy and pt.cont == cont then pts[#pts + 1] = { pt.wx, pt.wy } end
    end
    local out = {}
    -- (Herb and ore spots: a disc each, 0.35.622.)
    local groups
    if e.separate then
        groups = {}
        for i, q in ipairs(pts) do groups[i] = { q } end
    else
        groups = M._clusters(pts, SH.YARDS * SH.GAP)
    end
    for _, group in ipairs(groups) do
        local ring = {}
        for _, q in ipairs(group) do circle(ring, q[1], q[2], SH.YARDS) end
        local edge = M._hull(ring)
        local cx, cy, r = 0, 0, 0
        for _, v in ipairs(edge) do cx, cy = cx + v[1], cy + v[2] end
        cx, cy = cx / #edge, cy / #edge
        local core = {}
        for i, v in ipairs(edge) do
            core[i] = { cx + (v[1] - cx) * SH.CORE, cy + (v[2] - cy) * SH.CORE }
            r = math.max(r, math.sqrt((v[1] - cx) ^ 2 + (v[2] - cy) ^ 2))
        end
        out[#out + 1] = { edge = edge, core = core, x = cx, y = cy, r = r }
    end
    e.patches[cont] = #out > 0 and out or false
    return e.patches[cont] or nil
end

-- Is a place in a step's area? (Makes no tables once the step's shape is known.)
function SH.Hit(goal, cont, wx, wy)
    local e = SH.Of(goal)
    local b = e and e.box[cont]
    if not b then return false end
    local r = SH.YARDS
    if wx < b[1] - r or wx > b[2] + r or wy < b[3] - r or wy > b[4] + r then return false end
    for _, p in ipairs(SH.Patches(goal, cont) or {}) do
        if (wx - p.x) ^ 2 + (wy - p.y) ^ 2 <= p.r * p.r and SH.Inside(p.edge, wx, wy) then return true end
    end
    return false
end

-- The step's spot nearest a place, and how far (nil: none on this continent).
function SH.Nearest(goal, cont, wx, wy)
    local best, bestD
    for _, pt in ipairs(goal and goal.points or {}) do
        if pt.wx and pt.wy and pt.cont == cont then
            local d = (pt.wx - wx) ^ 2 + (pt.wy - wy) ^ 2
            if not bestD or d < bestD then best, bestD = pt, d end
        end
    end
    return best, bestD and math.sqrt(bestD)
end

-- Yards from a place to a patrol's path (MobSpots.lua's paths), nil: no path on this continent.
local function legYards(a, b, x, y)
    local dx, dy = b.wx - a.wx, b.wy - a.wy
    local len2 = dx * dx + dy * dy
    local t = len2 > 0 and ((x - a.wx) * dx + (y - a.wy) * dy) / len2 or 0
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    return math.sqrt((a.wx + dx * t - x) ^ 2 + (a.wy + dy * t - y) ^ 2)
end
function SH.PathYards(paths, cont, x, y)
    local best
    for _, path in ipairs(paths or {}) do
        local n = #path
        for i = 1, n do
            local a = path[i]
            local b = path[i + 1] or (path.loop and n >= 3 and path[1]) or nil
            if b and a.cont == cont and b.cont == cont then
                local d = legYards(a, b, x, y)
                if not best or d < best then best = d end
            end
        end
    end
    return best
end

function SH._Forget() byKey, nKeys = {}, 0; byGoal = setmetatable({}, { __mode = "k" }) end   -- (tests)
