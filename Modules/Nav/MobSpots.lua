-- Every place a step's mob can be, at once, and the path a patrolling mob walks (0.35.986).
--
-- "I'm riding around looking for this Rok'Alim the Pounder ... I hover over it, and it just shows
-- one little dot, and that is not enough information. I need to see all the areas that this guy's
-- in. It just keeps shifting. When I get to one, it moves to the other. I'd like to see all the
-- areas, or if it's a patrol, I'd like to see the route that it's in."
--
-- For the step you're on, and the one you point at in the Flow Tracker or Flow Router:
--   * the world map and the minimap show every spot of the step: the lead spot as before (the
--     route's pin, where the arrow goes), the others as smaller pins, and the ones you've been to
--     without finding it (AreaHop's worked groups) dimmed;
--   * a mob whose quest data has waypoints (Questie's `waypoints`: its patrol) gets its path drawn
--     as a line, with a chevron at each leg's middle for the way it walks, and back to its start
--     when the path is a loop;
--   * a step with many spots gets one padded outline round them all: the ground to ride through;
--   * the arrow, near a patrol, goes to the nearest point of the path, not from end to end:
--     "On its path: 120 yd" (AreaHop.lua asks MS.Patrol first);
--   * the tooltip says "Rok'Alim the Pounder (elite): seen at 2 places, patrols between them",
--     and how many you've checked (registry "stepNote").
-- Flow can't see what's alive: these are where it can be.

local _, ns = ...
local N = ns.nav
if not N then return end
local MS = {}
ns.mobSpots = MS

MS.PIN_MAX = 30        -- spots drawn as pins (more: the area's discs and outline say it)
MS.HULL_MIN = 6        -- spots from which the whole area gets one outline
MS.HULL_PAD = 40       -- yards round the outermost spots
MS.LOOP_YARDS = 60     -- a path whose ends are this close is a loop
MS.ON_PATH = 45        -- yards from the path: you're on it (the arrow's ring)
MS.NEAR_PATH = 900     -- yards: nearer than this, the arrow goes to the path, not by the route
MS.MAX_POINTS = 240    -- path points read (a mob can have many patrols)
MS.SIZE_OTHER = 7      -- map pin sizes (the lead keeps the route's own pin)
MS.SIZE_BEEN = 6

local dist = ns.api.Dist
local function same(a, b) return a ~= nil and b ~= nil and (a == b or (a.wx ~= nil and a.wx == b.wx and a.wy == b.wy)) end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------

-- Pure: the step's spots as pins: the lead one first ("lead"), then the others, each "spot" or
-- "been" (you've been there without finding it).
--   points: the step's; lead: the spot the arrow goes to (N.LeadSpot); been(pt) -> true
--   -> { { pt, kind } }, how many "been"
function MS.Pins(points, lead, been, max)
    local out, nBeen, leadAt = {}, 0, nil
    for i, pt in ipairs(points or {}) do
        if same(pt, lead) then leadAt = i break end
    end
    if leadAt then out[1] = { pt = points[leadAt], kind = "lead" } end
    for i, pt in ipairs(points or {}) do
        if #out >= (max or MS.PIN_MAX) then break end
        if i ~= leadAt then
            local b = been and been(pt) and true or false
            if b then nBeen = nBeen + 1 end
            out[#out + 1] = { pt = pt, kind = b and "been" or "spot" }
        end
    end
    return out, nBeen
end

-- Pure: the quest data's waypoints of an NPC as paths of world points, in the data's order (the
-- order it walks). Questie: { [zone] = { path, ... } }, each path { {x, y}, ... } (0-100), or a zone
-- with one flat path.
--   toWorld(zone, x, y) -> cont, wx, wy, map (nil: can't place); max: points read
--   -> { { { cont, wx, wy, map, x, y }, ..., loop = bool } }, how many points
function MS.Paths(waypoints, toWorld, max)
    local out, n = {}, 0
    if type(waypoints) ~= "table" then return out, 0 end
    local zones = {}
    for zone in pairs(waypoints) do zones[#zones + 1] = zone end
    table.sort(zones, function(a, b) return tostring(a) < tostring(b) end)
    for _, zone in ipairs(zones) do
        local paths = waypoints[zone]
        if type(paths) == "table" then
            local list = paths
            if type(paths[1]) == "table" and type(paths[1][1]) == "number" then list = { paths } end   -- (one flat path)
            for _, path in ipairs(list) do
                local one = {}
                for _, c in ipairs(type(path) == "table" and path or {}) do
                    if n >= (max or MS.MAX_POINTS) then break end
                    if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and c[1] >= 0 and c[2] >= 0 then
                        local cont, wx, wy, map = toWorld(zone, c[1] / 100, c[2] / 100)
                        if wx then
                            one[#one + 1] = { cont = cont, wx = wx, wy = wy, map = map, x = c[1] / 100, y = c[2] / 100 }
                            n = n + 1
                        end
                    end
                end
                if #one >= 2 then
                    local a, b = one[1], one[#one]
                    one.loop = #one >= 3 and a.cont == b.cont and dist(a.wx, a.wy, b.wx, b.wy) <= MS.LOOP_YARDS or false
                    out[#out + 1] = one
                end
            end
        end
    end
    return out, n
end

-- Pure: the legs of a path to draw, in the order it walks: { { a, b } }, and back to the start
-- when it's a loop (unless the ends already meet).
function MS.Legs(path)
    local out = {}
    for i = 1, #(path or {}) - 1 do out[#out + 1] = { path[i], path[i + 1] } end
    if path and path.loop and #path >= 3 then
        local a, b = path[#path], path[1]
        if not (a.wx == b.wx and a.wy == b.wy) then out[#out + 1] = { a, b } end
    end
    return out
end

-- Pure: a chevron for a leg, the way it walks: its tip at the middle, two arms back from it.
--   ax, ay, bx, by: the leg (any units); size: arm length -> tipX, tipY, l1x, l1y, l2x, l2y (nil: too short)
function MS.Chevron(ax, ay, bx, by, size)
    local dx, dy = bx - ax, by - ay
    local len = math.sqrt(dx * dx + dy * dy)
    if len < (size or 1) * 2 then return nil end
    local ux, uy = dx / len, dy / len
    local mx, my = (ax + bx) / 2 + ux * size / 2, (ay + by) / 2 + uy * size / 2
    local s = size or 1
    -- Arms at 35 degrees back from the way it walks.
    local c, sn = math.cos(math.rad(145)), math.sin(math.rad(145))
    local l1x, l1y = mx + (ux * c - uy * sn) * s, my + (ux * sn + uy * c) * s
    local l2x, l2y = mx + (ux * c + uy * sn) * s, my + (-ux * sn + uy * c) * s
    return mx, my, l1x, l1y, l2x, l2y
end

-- Pure: the nearest point of a set of paths to you (world yards, same continent only).
--   -> { cont, wx, wy }, yards, path index, leg index (nil: no path on this continent)
function MS.Nearest(paths, x, y, cont)
    local best, bestD, bestP, bestL
    for pi, path in ipairs(paths or {}) do
        for li, leg in ipairs(MS.Legs(path)) do
            local a, b = leg[1], leg[2]
            if cont == nil or a.cont == cont then
                local dx, dy = b.wx - a.wx, b.wy - a.wy
                local len2 = dx * dx + dy * dy
                local t = len2 > 0 and (((x - a.wx) * dx + (y - a.wy) * dy) / len2) or 0
                if t < 0 then t = 0 elseif t > 1 then t = 1 end
                local px, py = a.wx + dx * t, a.wy + dy * t
                local d = dist(x, y, px, py)
                if not bestD or d < bestD then best, bestD, bestP, bestL = { cont = a.cont, wx = px, wy = py }, d, pi, li end
            end
        end
    end
    return best, bestD, bestP, bestL
end

-- Pure: one outline round points ({ x, y } in any flat units), padded by pad: the convex hull of a
-- ring round each. hullFn: the map's own (MapOverlay's monotone chain).
function MS.Outline(pts, pad, hullFn)
    if not hullFn or #(pts or {}) == 0 then return {} end
    local ring = {}
    for _, p in ipairs(pts) do
        for k = 0, 11 do
            local a = k * math.pi / 6
            ring[#ring + 1] = { p[1] + pad * math.cos(a), p[2] + pad * math.sin(a) }
        end
    end
    return hullFn(ring)
end

-- Pure: which drawing a step gets: "path" (waypoints), "spots" (a few pins), "area" (pins and one
-- outline round many), "none".
function MS.Drawing(nSpots, nPathPoints)
    if (nPathPoints or 0) >= 2 then return "path" end
    if (nSpots or 0) >= MS.HULL_MIN then return "area" end
    if (nSpots or 0) >= 2 then return "spots" end
    return "none"
end

-- Pure: the tooltip's line for a step's mob.
--   name; rank word (nil: normal); nSpots: places it's seen; walks: has waypoints; checked: spots
--   you've been to without finding it
function MS.Line(name, rankWord, nSpots, walks, checked)
    if not name then return nil end
    local who = rankWord and string.format("%s (%s)", name, rankWord) or name
    local s
    if walks and (nSpots or 0) >= 2 then
        s = string.format("%s: seen at %d places, patrols between them (its path is on your map)", who, nSpots)
    elseif walks then
        s = string.format("%s: walks a path (shown on your map)", who)
    elseif (nSpots or 0) >= 2 then
        s = string.format("%s: seen at %d places (all on your map)", who, nSpots)
    else
        return nil
    end
    if (checked or 0) > 0 and (nSpots or 0) >= 2 then
        s = s .. string.format(". Checked %d of %d", math.min(checked, nSpots), nSpots)
    end
    return s
end

-- Pure: the arrow's line near a patrol.
function MS.ArrowText(yards, on)
    if on then return "On its path: walk along it" end
    return string.format("On its path: %d yd", math.floor((yards or 0) + 0.5))
end

-------------------------------------------------------------------------------
-- The quest data
-------------------------------------------------------------------------------

local cache = {}   -- [npc id] = { id, name, rank, spawns, wpRaw, paths, nPath } or false
MS._cache = cache   -- (tests)

-- The one mob a step is about: its id (nil: none, or several).
function MS.MobOf(goal)
    if type(goal) ~= "table" or not goal.area then return nil end
    local ids = goal.mobIds
    if type(ids) == "table" and #ids == 1 then return ids[1] end
    return nil
end

local function toWorld(zone, x, y)
    local Q = ns.quests
    local map = Q and Q.UiMapForArea and Q:UiMapForArea(zone)
    if not map then return nil end
    local cont, wx, wy = N:ToWorld(map, x, y)
    return cont, wx, wy, map
end

-- What the quest data says of an NPC (read once).
function MS.Npc(id, get)
    if not id then return nil end
    if cache[id] ~= nil then return cache[id] or nil end
    local Q = ns.quests
    local npc = get and get(id) or (Q and Q.QuestieGet and Q:QuestieGet("GetNPC", id))
    if type(npc) ~= "table" then cache[id] = false return nil end
    local wpRaw = 0
    for _, paths in pairs(type(npc.waypoints) == "table" and npc.waypoints or {}) do
        for _, path in ipairs(type(paths) == "table" and paths or {}) do
            if type(path) == "table" then wpRaw = wpRaw + ((type(path[1]) == "number") and 1 or #path) end
        end
    end
    local okP, paths, nPath = pcall(MS.Paths, npc.waypoints, toWorld)
    local zones = {}
    for zone, list in pairs(type(npc.spawns) == "table" and npc.spawns or {}) do
        zones[#zones + 1] = string.format("%s:%d", tostring(zone), type(list) == "table" and #list or 0)
    end
    table.sort(zones)
    local e = { id = id, name = npc.name, rank = npc.rank, spawns = ns.quests and ns.quests.SpawnCount and ns.quests.SpawnCount(npc.spawns) or 0,
                zones = table.concat(zones, " "), wpRaw = wpRaw, paths = okP and paths or {}, nPath = okP and nPath or 0 }
    cache[id] = e
    return e
end

-- The step's patrol paths (nil: none).
function MS.PathsOf(goal)
    local e = MS.Npc(MS.MobOf(goal))
    if e and e.nPath >= 2 then return e.paths, e end
    return nil, e
end

-- Been there without finding it (AreaHop's worked groups).
function MS.Been(goal, pt)
    local H = ns.areaHop
    return H and H.Been and goal and H.Been(goal.key, pt) or false
end
local function been(goal)
    return function(pt) return MS.Been(goal, pt) end
end

-------------------------------------------------------------------------------
-- The arrow near a patrol (AreaHop.lua's tick asks this first)
-------------------------------------------------------------------------------

-- -> the hop for the arrow ({ state, key, wx, wy, d, point, text }), or nil (no path, or far away).
function MS.Patrol(goal, p)
    if not (goal and p and p.wx) then return nil end
    local paths = MS.PathsOf(goal)
    if not paths then return nil end
    local pt, d = MS.Nearest(paths, p.wx, p.wy, p.cont)
    if not pt or d > MS.NEAR_PATH then return nil end
    if d <= MS.ON_PATH then
        return { state = "in", key = goal.key, patrol = true, text = MS.ArrowText(d, true) }
    end
    return { state = "go", key = goal.key, patrol = true, wx = pt.wx, wy = pt.wy, d = math.floor(d + 0.5), point = pt,
             text = MS.ArrowText(d, false) }
end

-------------------------------------------------------------------------------
-- The world map (MapOverlay.lua calls MapBegin, Map for the step you're on and the one you point
-- at, then MapEnd: the pins come from one pool, the lines from the map's own)
-------------------------------------------------------------------------------

local mapPins, nMapPins, oldMapPins = {}, 0, 0
MS.lastDrawing = {}   -- [goal key] = the drawing used (diagnostics)

function MS.MapBegin() oldMapPins, nMapPins = nMapPins, 0 end
function MS.MapEnd()
    for i = nMapPins + 1, oldMapPins do if mapPins[i] then mapPins[i]:Hide() end end
end

local function mapPin(host, c, x, y, size, color, alpha, goal, pt)
    nMapPins = nMapPins + 1
    local f = mapPins[nMapPins]
    if not f then
        f = CreateFrame("Button", nil, host)
        f.tex = f:CreateTexture(nil, "ARTWORK")
        f.tex:SetAllPoints()
        f.tex:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        f.ring = f:CreateTexture(nil, "BACKGROUND")
        f.ring:SetPoint("CENTER")
        f.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        f.ring:SetVertexColor(0, 0, 0, 0.8)
        f:SetScript("OnEnter", function(self)
            if not self.goal then return end
            ns.Tip(self, "ANCHOR_CURSOR")
            -- What to look for there, as the area round it says (AreaTip.lua); a herb or vein: that one's own lines.
            local spot = self.pt and self.pt.spot or self.goal.nearby
            local fill = self.pt and self.pt.fill or self.goal.fill   -- (26.52.108: beasts to skin, ProfDrawer.lua)
            if fill then fill(GameTooltip)
            elseif spot and ns.markTip then ns.markTip.Node(GameTooltip, spot)
            elseif not (ns.areaTip and ns.areaTip.FillMap(GameTooltip, self)) then ns.nav:FillTooltip(GameTooltip, self.goal) end
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave", function() GameTooltip:Hide() end)
        mapPins[nMapPins] = f
    end
    f.goal, f.pt = goal, pt
    f:SetFrameStrata(host:GetFrameStrata())
    f:SetFrameLevel(host:GetFrameLevel() + 4)
    f:SetSize(size, size)
    f.ring:SetSize(size + 3, size + 3)
    f.tex:SetVertexColor(color[1], color[2], color[3], alpha)
    f:ClearAllPoints()
    f:SetPoint("CENTER", c, "TOPLEFT", x * c:GetWidth(), -y * c:GetHeight())
    f:Show()
    return f
end
MS._MapPins = function() return mapPins, nMapPins end   -- (tests)

-- c: the map canvas; mapID; goal; entry: its plan entry; color: the step's; M: the map module
-- (its host frame, line, toMap and hull).
function MS.Map(c, mapID, goal, entry, color, M)
    if not (goal and goal.area and goal.points and M and M.Host and M.Host()) then return end
    local host = M.Host()
    local toMap, line = M._toMapRaw, M._line
    local w, h = c:GetWidth(), c:GetHeight()
    local paths = MS.PathsOf(goal)
    local nPath = 0
    for _, path in ipairs(paths or {}) do nPath = nPath + #path end
    local how = MS.Drawing(#goal.points, nPath)
    MS.lastDrawing[goal.key] = how
    local dim = ns.theme and (ns.theme.changed or ns.theme.muted) or { 0.6, 0.6, 0.6 }
    -- Every spot: the lead keeps the route's own pin; the others smaller; been there dimmed.
    local lead = N.LeadSpot(entry)
    for _, pin in ipairs((MS.Pins(goal.points, lead, been(goal), (goal.nearby or goal.fill) and #goal.points or nil))) do
        if pin.kind ~= "lead" then
            local x, y = toMap(pin.pt, mapID)
            if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                if pin.kind == "been" then mapPin(host, c, x, y, MS.SIZE_BEEN, dim, 0.55, goal, pin.pt)
                else mapPin(host, c, x, y, MS.SIZE_OTHER, color, 0.95, goal, pin.pt) end
            end
        end
    end
    -- Many spots: one outline round them all, the ground to ride through.
    -- (Not herbs, ore or beasts to skin: each spot is a place of its own, with nothing to ride through between them.)
    if how == "area" and M._hull and not (goal.nearby or goal.fill) then
        local pts, yardsPx
        pts = {}
        for _, pt in ipairs(goal.points) do
            local x, y = toMap(pt, mapID)
            if x then pts[#pts + 1] = { x * w, y * h } end
        end
        local okW, width = pcall(C_Map.GetMapWorldSize, mapID)
        yardsPx = (okW and width and width > 0) and (w / width) or 0.5
        local edge = MS.Outline(pts, MS.HULL_PAD * yardsPx, M._hull)
        for i = 1, #edge do
            local a, b = edge[i], edge[i % #edge + 1]
            line(c, a[1] / w, a[2] / h, b[1] / w, b[2] / h, color, 0.45)
        end
    end
    -- A patrol: its path, the way it walks.
    for _, path in ipairs(paths or {}) do
        for _, leg in ipairs(MS.Legs(path)) do
            local ax, ay = toMap(leg[1], mapID)
            local bx, by = toMap(leg[2], mapID)
            if ax and bx then
                line(c, ax, ay, bx, by, color, 0.95)
                local tx, ty, l1x, l1y, l2x, l2y = MS.Chevron(ax * w, ay * h, bx * w, by * h, 6)
                if tx then
                    line(c, tx / w, ty / h, l1x / w, l1y / h, color, 0.95)
                    line(c, tx / w, ty / h, l2x / w, l2y / h, color, 0.95)
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- The minimap (MinimapPin.lua calls Mini after its clouds: the step you're on and the one you
-- point at)
-------------------------------------------------------------------------------

local miniPins, nMiniPins, oldMiniPins = {}, 0, 0
local miniLines, nMiniLines, oldMiniLines = {}, 0, 0
function MS.MiniBegin() oldMiniPins, nMiniPins, oldMiniLines, nMiniLines = nMiniPins, 0, nMiniLines, 0 end
function MS.MiniEnd()
    for i = nMiniPins + 1, oldMiniPins do if miniPins[i] then miniPins[i]:Hide() end end
    for i = nMiniLines + 1, oldMiniLines do if miniLines[i] then miniLines[i]:Hide() end end
end
MS._MiniCounts = function() return nMiniPins, nMiniLines end   -- (tests)

-- Pure: a segment clipped to a circle round 0, 0 (the round minimap). -> x1, y1, x2, y2 or nil
function MS.ClipCircle(x1, y1, x2, y2, r)
    local dx, dy = x2 - x1, y2 - y1
    local a = dx * dx + dy * dy
    local function inside(x, y) return x * x + y * y <= r * r end
    if inside(x1, y1) and inside(x2, y2) then return x1, y1, x2, y2 end
    if a == 0 then return nil end
    local b = 2 * (x1 * dx + y1 * dy)
    local cc = x1 * x1 + y1 * y1 - r * r
    local disc = b * b - 4 * a * cc
    if disc < 0 then return nil end
    local sq = math.sqrt(disc)
    local t1, t2 = (-b - sq) / (2 * a), (-b + sq) / (2 * a)
    local s, e = math.max(0, t1), math.min(1, t2)
    if s >= e then return nil end
    return x1 + dx * s, y1 + dy * s, x1 + dx * e, y1 + dy * e
end

local function miniLine(host, x1, y1, x2, y2, color, alpha)
    nMiniLines = nMiniLines + 1
    local l = miniLines[nMiniLines]
    if not l then l = host:CreateLine(nil, "ARTWORK"); miniLines[nMiniLines] = l end
    l:SetThickness(2)
    l:SetColorTexture(color[1], color[2], color[3], alpha)
    l:SetStartPoint("CENTER", Minimap, x1, y1)
    l:SetEndPoint("CENTER", Minimap, x2, y2)
    l:Show()
end
local function miniPin(host, x, y, size, color, alpha)
    nMiniPins = nMiniPins + 1
    local t = miniPins[nMiniPins]
    if not t then
        t = host:CreateTexture(nil, "ARTWORK")
        t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        miniPins[nMiniPins] = t
    end
    t:SetVertexColor(color[1], color[2], color[3], alpha)
    t:SetSize(size, size)
    t:ClearAllPoints()
    t:SetPoint("CENTER", Minimap, "CENTER", x, y)
    t:Show()
end

-- p: you; goal; color; host: the minimap's area frame; toMini(p, wx, wy) -> x, y; level: as its cloud's
-- (MinimapPin.lua, P.LEVELS: "dim" while another step's is pointed at)
MS.DIM = 0.4
function MS.Mini(p, goal, color, host, toMini, level)
    if not (p and goal and goal.area and goal.points and host and toMini and Minimap) then return end
    local radius = Minimap:GetWidth() / 2
    local solid = level == "dim" and MS.DIM or 1
    local square = ns.areaShapes.Square()
    local dim = ns.theme and (ns.theme.changed or ns.theme.muted) or { 0.6, 0.6, 0.6 }
    local lead = N.LeadSpot({ goal = goal, point = N.current and N.current.goal == goal and N.current.point or nil })
    for _, pin in ipairs((MS.Pins(goal.points, lead, been(goal)))) do
        local pt = pin.pt
        if pin.kind ~= "lead" and pt.wx and pt.cont == p.cont then
            local x, y = toMini(p, pt.wx, pt.wy)
            if x and ns.areaShapes.InMap(x, y, radius - 3, square) then
                if pin.kind == "been" then miniPin(host, x, y, 5, dim, 0.6 * solid) else miniPin(host, x, y, 6, color, 0.95 * solid) end
            end
        end
    end
    for _, path in ipairs(MS.PathsOf(goal) or {}) do
        for _, leg in ipairs(MS.Legs(path)) do
            local a, b = leg[1], leg[2]
            if a.cont == p.cont then
                local ax, ay = toMini(p, a.wx, a.wy)
                local bx, by = toMini(p, b.wx, b.wy)
                if ax and bx then
                    local x1, y1, x2, y2 = MS.ClipCircle(ax, ay, bx, by, radius - 2)
                    if x1 then miniLine(host, x1, y1, x2, y2, color, 0.9 * solid) end
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- The tooltip (every step's: the Flow Tracker, the arrow, the map pin)
-------------------------------------------------------------------------------

function MS.Checked(goal)
    local b, n = been(goal), 0
    for _, pt in ipairs(goal and goal.points or {}) do if b(pt) then n = n + 1 end end
    return n
end

ns:Register("stepNote", "mobSpots", { order = 15, lines = function(goal)
    local id = MS.MobOf(goal)
    if not id then return nil end
    local e = MS.Npc(id)
    if not e then return nil end
    local nSpots = math.max(e.spawns or 0, #(goal.points or {}))
    local line = MS.Line(e.name, ns.quests and ns.quests.RankWord and ns.quests.RankWord(e.rank), nSpots, e.nPath >= 2, MS.Checked(goal))
    return line and { line } or nil
end })

-------------------------------------------------------------------------------
-- Diagnostics ("area spots", AreaHop.lua's SpotLines adds these)
-------------------------------------------------------------------------------

function MS.DiagLines(goal)
    local id = MS.MobOf(goal)
    if not id then return { "  mob spots: not one mob (" .. tostring(goal and goal.mobIds and #goal.mobIds or 0) .. " in the step)" } end
    local e = MS.Npc(id)
    if not e then return { string.format("  mob spots: npc %s: the quest data has nothing", tostring(id)) } end
    local nPaths = #(e.paths or {})
    local loops = 0
    for _, path in ipairs(e.paths or {}) do if path.loop then loops = loops + 1 end end
    return { string.format("  mob spots: npc %d %s rank %s: spawns %d (zones %s); waypoints %d in the data, %d placed in %d path(s), %d loop(s); drawing: %s; checked %d",
        id, tostring(e.name), tostring(e.rank), e.spawns or 0, e.zones ~= "" and e.zones or "none", e.wpRaw or 0, e.nPath or 0, nPaths, loops,
        tostring(MS.lastDrawing[goal.key] or MS.Drawing(#(goal.points or {}), e.nPath)), MS.Checked(goal)) }
end

-- `/flow mob <npc id>`: what the quest data says of an NPC's spawns and path.
ns.commands.mob = function(arg)
    local id = tonumber(arg)
    if not id then ns:Print("/flow mob <npc id>: its spawns and patrol path from the quest data") return end
    cache[id] = nil
    local e = MS.Npc(id)
    if not e then ns:Print("npc " .. id .. ": the quest data has nothing") return end
    ns:Print(string.format("npc %d %s: spawns %d (zones %s); waypoints %d, %d placed in %d path(s)", id, tostring(e.name), e.spawns or 0,
        e.zones ~= "" and e.zones or "none", e.wpRaw or 0, e.nPath or 0, #(e.paths or {})))
end
