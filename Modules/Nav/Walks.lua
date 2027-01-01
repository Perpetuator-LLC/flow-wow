-------------------------------------------------------------------------------
-- Flow - Nav/Walks.lua
-- Every walk, kept as you walked it (0.35.630).
--
-- "It's really weird that the Barrens was like an area I spent a tremendous
-- amount of time running around, and I can barely see the paths ... We do
-- want to keep all this data, because if we change the algorithm, we want to
-- test different algorithms. So somehow keep the raw data."
--
-- Flow's trail network (Nav.lua: points, joins, how often each was walked) is
-- tidied where it lies: tracks walked close together become one, straight runs
-- are thinned. That's what the arrow needs, but what you walked is gone after
-- it. And until 0.35.550 a continent held 6,000 points and then learned
-- nothing more: Kalimdor filled up in Mulgore and the Barrens, so most of the
-- Barrens and all of Stonetalon were never kept.
--
-- This keeps the walks themselves, apart from the network, never tidied:
--   ns.db.nav.walks[continent] = { tracks = { { t = when, s = "x,y:..." } }, n = points, names = { "map:sub-zone" } }
-- A track is where you went, a point every few yards: its first point in
-- whole yards, then each step as two characters (how far east-west and
-- north-south, -44..44 yards each); a ' marks going in or out of doors. A
-- track ends at a flight, a teleport or another continent. The oldest go first
-- once a continent holds Walks.MAX_POINTS (several hundred hours of walking).
-- (26.53.170) The game gives an add-on no height, so a track also says what it does know: what the place is called, at each
-- change (the hall and the city under it have other names), and how long it took, once a minute and after a stand (a lift).
-- "~" or ":" and two characters: W.Mark. Tracks from before have none and read as they did.
-- Anything that turns walks into paths can be run again on them (a better way
-- to join tracks, tools\path-lab.ps1 offline).
-------------------------------------------------------------------------------

local _, ns = ...
local W = {}
ns.walks = W

W.STEP = 6              -- yards between kept points
W.JUMP = 45             -- a longer step is a teleport or a flight: a new track
W.TRACK_POINTS = 200    -- points per track (a long walk is several tracks, each starting where the last ended)
W.MAX_POINTS = 150000   -- per continent; the oldest tracks go first
W.CODES = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!#$%&()*+,-./;<=>?@[]^_`{|}"
W.RANGE = (#W.CODES - 1) / 2   -- 44: a step's reach each way
W.INDOOR = "'"
-- (26.53.170) What the game calls the place, and the time: a mark and two characters each, which older tracks don't have.
W.NAME, W.TIME = "~", ":"
W.MINUTE, W.STOOD = 60, 8   -- seconds: a time mark this often while you walk, and after a stand this long (a lift, a fight)
W.BIG = #W.CODES * #W.CODES - 1   -- the biggest number two characters hold (7920)
W.NAMES = 2000                    -- names a continent holds at most

local codeOf, valueOf = {}, {}
for i = 1, #W.CODES do
    local c = W.CODES:sub(i, i)
    codeOf[i - 1 - W.RANGE] = c
    valueOf[c] = i - 1 - W.RANGE
end

local floor = math.floor
local function round(v) return floor(v + 0.5) end

-------------------------------------------------------------------------------
-- Pure: writing and reading a track
-------------------------------------------------------------------------------

-- A new track's text, starting at x, y.
function W.Start(x, y, indoor)
    return string.format("%d,%d:", round(x), round(y)) .. (indoor and W.INDOOR or "")
end

-- One step (whole yards, each within W.RANGE) as text.
function W.Step(dx, dy)
    return codeOf[dx] .. codeOf[dy]
end

-- Pure: a mark with its number as text (kind: W.NAME or W.TIME), and the number of the mark at s[i] (nil: not one).
function W.Mark(kind, v)
    v = math.max(0, math.min(W.BIG, round(v)))
    return kind .. codeOf[floor(v / #W.CODES) - W.RANGE] .. codeOf[v % #W.CODES - W.RANGE]
end
function W.MarkOf(s, i)
    local a, b = valueOf[s:sub(i + 1, i + 1)], valueOf[s:sub(i + 2, i + 2)]
    return a and b and (a + W.RANGE) * #W.CODES + b + W.RANGE or nil
end

-- Pure: the steps from (ax, ay) to (bx, by), whole yards, each within reach
-- (a long one is cut in equal parts). -> { { dx, dy } }
function W.Steps(ax, ay, bx, by)
    local dx, dy = round(bx) - round(ax), round(by) - round(ay)
    local parts = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy)) / W.RANGE))
    local out, px, py = {}, 0, 0
    for i = 1, parts do
        local tx, ty = round(dx * i / parts), round(dy * i / parts)
        out[#out + 1] = { tx - px, ty - py }
        px, py = tx, ty
    end
    return out
end

-- Pure: a track's points. -> { { x, y, indoor, name, secs } } or nil (not a track)
--   name: the number of the place's name (c.names), nil where none is kept; secs: since the last time mark, where there is one
function W.Decode(s)
    local out = {}
    local ok = W.Read(s, function(x, y, indoor, name, secs) out[#out + 1] = { x, y, indoor, name, secs } end)
    return ok and out or nil
end

-- Pure (26.53.25): the same points, one call each: fn(x, y, indoor, name, secs). No table a point: TrailWalk.lua reads every
-- walk you've kept at once. -> true, or nil (not a track)
function W.Read(s, fn)
    if type(s) ~= "string" then return nil end
    local x, y, rest = s:match("^(%-?%d+),(%-?%d+):()")
    if not x then return nil end
    x, y = tonumber(x), tonumber(y)
    local indoor, name, secs, first, i, n = false, nil, nil, true, rest, #s
    while i <= n do
        local c = s:sub(i, i)
        if c == W.INDOOR then
            if first and i > rest then first = false; fn(x, y, indoor, name) end   -- (right at the start: it began indoors)
            indoor = not indoor
            i = i + 1
        elseif c == W.NAME or c == W.TIME then
            local v = W.MarkOf(s, i)
            if not v then break end
            if c == W.NAME then name = v else secs = v end
            i = i + 3
        else
            if first then first = false; fn(x, y, indoor, name) end
            local dx, dy = valueOf[c], valueOf[s:sub(i + 1, i + 1)]
            if not (dx and dy) then break end
            x, y = x + dx, y + dy
            fn(x, y, indoor, name, secs)
            secs = nil
            i = i + 2
        end
    end
    if first then fn(x, y, indoor, name) end
    return true
end

-- Pure: how many points a track holds (without reading it all).
function W.Count(s)
    local rest = type(s) == "string" and s:match(":(.*)$")
    if not rest then return 0 end
    local _, toggles = rest:gsub(W.INDOOR, "")
    local _, marks = rest:gsub("[~:]", "")
    return 1 + floor((#rest - toggles - marks * 3) / 2)
end

-- Pure: drops the oldest tracks until the continent holds at most `max`
-- points. -> how many tracks went
function W.Trim(c, max)
    local gone = 0
    while (c.n or 0) > max and #c.tracks > 1 do
        local t = table.remove(c.tracks, 1)
        c.n = (c.n or 0) - W.Count(t.s)
        gone = gone + 1
    end
    return gone
end

-------------------------------------------------------------------------------
-- Keeping your walks (Nav.lua's tick calls W.Note ten times a second)
-------------------------------------------------------------------------------
local cur   -- { cont, track (the saved table), x, y, indoor, points }
W.stats = { kept = 0, tracks = 0, trimmed = 0 }

local function store(cont)
    local all = ns.db.nav.walks
    local c = all[cont]
    if not c then c = { tracks = {}, n = 0 }; all[cont] = c end
    return c
end

-- (26.53.170) Pure: a place's name as its number in a continent's list (c.names), written in when it's new.
--   -> number, or nil (no name, or the list is full)
function W.NameOf(c, name)
    if not name then return nil end
    c.names = c.names or {}
    for i, known in ipairs(c.names) do if known == name then return i end end
    if #c.names >= W.NAMES then return nil end
    c.names[#c.names + 1] = name
    return #c.names
end
-- What the game calls the place you're at: its map's number and its sub-zone ("1458:The Trade Quarter"), or nil. The halls
-- over the Undercity are another map than the city under them, and a city's floors often have sub-zones of their own.
function W.PlaceName()
    local map = C_Map and C_Map.GetBestMapForUnit and ns.api.Safe(C_Map.GetBestMapForUnit("player"))
    local sub = GetSubZoneText and ns.api.Safe(GetSubZoneText())
    if not map then return nil end
    return tostring(map) .. ":" .. (type(sub) == "string" and sub or "")
end

local function begin(p, indoor)
    local c = store(p.cont)
    local t = { t = time(), s = W.Start(p.wx, p.wy, indoor) }
    c.tracks[#c.tracks + 1] = t
    c.n = (c.n or 0) + 1
    cur = { cont = p.cont, track = t, x = round(p.wx), y = round(p.wy), indoor = indoor, points = 1 }
    W.stats.tracks = W.stats.tracks + 1
    local gone = W.Trim(c, W.MAX_POINTS)
    if gone > 0 then
        W.stats.trimmed = W.stats.trimmed + gone
        if not W.toldTrim then
            W.toldTrim = true
            ns:Log("nav", string.format("walks: continent %s holds %d points: the %d oldest track(s) went", tostring(p.cont), W.MAX_POINTS, gone))
        end
    end
end

-- Pure: should the walk being kept end here? moving: you move; aloft: on a flight
-- or flying; d: yards from its last point (nil: no walk kept).
function W.Breaks(aloft, sameCont, d)
    if aloft or not sameCont then return true end
    return d ~= nil and d > W.JUMP
end

function W.End() cur = nil end

-- Pure: the marks that go before the next step: a new name's, and the time's when a minute is gone or you stood still.
--   k: the walk being kept ({ name, marked = when the last time mark was, last = when the last point was }); name: the
--   place's number now (nil: not known); now: seconds. Brings k up to date. -> text ("" for none)
function W.Marks(k, name, now)
    local out = ""
    if name and name ~= k.name then
        k.name = name
        out = W.Mark(W.NAME, name)
    end
    if now and k.marked and (now - k.marked >= W.MINUTE or now - (k.last or now) >= W.STOOD) then
        out = out .. W.Mark(W.TIME, now - k.marked)
        k.marked = now
    end
    k.last = now
    return out
end

-- p: Nav's PlayerPos (cont, wx, wy); moving, aloft, indoor as the game says; name, now: for the tests (else W.PlaceName(), GetTime()).
function W.Note(p, moving, aloft, indoor, name, now)
    if not (p and p.cont and p.wx and p.wy) then return end
    if not (ns.db.nav and ns.db.nav.walks) then return end
    if aloft then cur = nil return end
    if not moving then return end
    indoor = indoor and true or false
    local d = cur and math.sqrt((p.wx - cur.x) ^ 2 + (p.wy - cur.y) ^ 2) or nil
    if not cur or W.Breaks(false, cur.cont == p.cont, d) then begin(p, indoor) return end
    if d < W.STEP and indoor == cur.indoor then return end
    local c = store(p.cont)
    -- A full track: the next starts where this one ends.
    if cur.points >= W.TRACK_POINTS then
        begin({ cont = cur.cont, wx = cur.x, wy = cur.y }, cur.indoor)
    end
    -- (The name is asked for only here, where a point is kept: every W.STEP yards.)
    local okN, place = true, name
    if place == nil then okN, place = pcall(W.PlaceName) end
    now = now or GetTime()
    cur.marked = cur.marked or now
    local add = { W.Marks(cur, W.NameOf(c, okN and place or nil), now) }
    if indoor ~= cur.indoor then add[#add + 1] = W.INDOOR; cur.indoor = indoor end
    local steps = W.Steps(cur.x, cur.y, p.wx, p.wy)
    for _, st in ipairs(steps) do add[#add + 1] = W.Step(st[1], st[2]) end
    cur.track.s = cur.track.s .. table.concat(add)
    cur.x, cur.y = round(p.wx), round(p.wy)
    cur.points = cur.points + #steps
    c.n = (c.n or 0) + #steps
    W.stats.kept = W.stats.kept + #steps
end

-- Every point of a continent's walks, track by track: fn(points, track) for each.
function W.Each(cont, fn)
    local c = ns.db.nav.walks and ns.db.nav.walks[cont]
    for _, t in ipairs(c and c.tracks or {}) do
        local pts = W.Decode(t.s)
        if pts then fn(pts, t) end
    end
end

ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.walks = saved.nav.walks or {}
end)

-------------------------------------------------------------------------------
-- How much of each zone is known (the diagnostics): "the Barrens 600 points,
-- Mulgore 1,800" says at once where Flow's trails are thin.
-------------------------------------------------------------------------------

-- Pure: how many points fall in each box. boxes: { { name, x0, x1, y0, y1 } },
-- each(fn) calls fn(x, y) for every point. -> { [name] = count }
-- (26.52.104) Boxes are looked up by the square a point is in: a continent has some 25 zones and you some 40,000
-- points, a million comparisons in one frame. Each square knows the boxes that reach into it; the count is the same.
W.SQUARE = 200   -- yards
function W.InBoxes(boxes, each)
    local out, squares, size, floor = {}, {}, W.SQUARE, math.floor
    for _, b in ipairs(boxes) do out[b[1]] = 0 end
    each(function(x, y)
        local sx, sy = floor(x / size), floor(y / size)
        local key = sx * 100000 + sy
        local near = squares[key]
        if not near then
            near = {}
            for _, b in ipairs(boxes) do
                if b[2] <= (sx + 1) * size and b[3] >= sx * size and b[4] <= (sy + 1) * size and b[5] >= sy * size then near[#near + 1] = b end
            end
            squares[key] = near
        end
        for _, b in ipairs(near) do
            if x >= b[2] and x <= b[3] and y >= b[4] and y <= b[5] then out[b[1]] = out[b[1]] + 1 end
        end
    end)
    return out
end

-- The zones of the continent you're on, as boxes in world yards.
local function zoneBoxes()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo and C_Map.GetMapChildrenInfo and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local map = C_Map.GetBestMapForUnit("player")
    local info = map and C_Map.GetMapInfo(map)
    local guard = 0
    while info and info.mapType and info.mapType > 2 and info.parentMapID and guard < 8 do
        info = C_Map.GetMapInfo(info.parentMapID)
        guard = guard + 1
    end
    if not (info and info.mapType == 2) then return nil end
    local boxes, cont = {}, nil
    local okK, kids = pcall(C_Map.GetMapChildrenInfo, info.mapID, 3)
    for _, z in ipairs(okK and kids or {}) do
        local ok1, c1, a = pcall(C_Map.GetWorldPosFromMapPos, z.mapID, CreateVector2D(0, 0))
        local ok2, _, b = pcall(C_Map.GetWorldPosFromMapPos, z.mapID, CreateVector2D(1, 1))
        if ok1 and ok2 and a and b then
            local ax, ay = a:GetXY()
            local bx, by = b:GetXY()
            cont = cont or c1
            boxes[#boxes + 1] = { z.name, math.min(ax, bx), math.max(ax, bx), math.min(ay, by), math.max(ay, by) }
        end
    end
    return boxes, cont, info.name
end

function W.Lines()
    local out = { "Flow walks: kept as walked, never tidied (Walks.lua; the paths on the map are made from Flow's trail network)" }
    local all = ns.db.nav and ns.db.nav.walks or {}
    for cont, c in pairs(all) do
        local oldest = c.tracks[1] and c.tracks[1].t
        out[#out + 1] = string.format("  continent %s: %d track(s), %d points, since %s", tostring(cont), #c.tracks, c.n or 0,
            oldest and date("%d %b %H:%M", oldest) or "-")
    end
    if not next(all) then out[#out + 1] = "  none yet (kept from 0.35.630 on)" end
    out[#out + 1] = string.format("  this session: %d point(s) in %d track(s), %d old track(s) dropped", W.stats.kept, W.stats.tracks, W.stats.trimmed)
    local okB, boxes, cont, contName = pcall(zoneBoxes)
    if okB and boxes and #boxes > 0 then
        local g = ns.db.nav.graphs and ns.db.nav.graphs[cont]
        local both, at = ns.diag.Once("walks " .. tostring(cont), function()
            return { W.InBoxes(boxes, function(fn) if g and g.x then for i = 1, #g.x do fn(g.x[i], g.y[i]); if i % 500 == 0 then ns.diag.Rest() end end end end),
                     W.InBoxes(boxes, function(fn) W.Each(cont, function(pts) for _, q in ipairs(pts) do fn(q[1], q[2]) end; ns.diag.Rest() end) end) }
        end)
        local net, walked = both[1], both[2]
        table.sort(boxes, function(a, b) return (net[a[1]] or 0) > (net[b[1]] or 0) end)
        local parts = {}
        for _, b in ipairs(boxes) do
            if (net[b[1]] or 0) > 0 or (walked[b[1]] or 0) > 0 then
                parts[#parts + 1] = string.format("%s %d/%d", b[1], net[b[1]] or 0, walked[b[1]] or 0)
            end
        end
        out[#out + 1] = string.format("  %s by zone (trail network points / walk points; a zone's box overlaps its neighbours%s): %s", tostring(contName), at and ("; counted at " .. at) or "",
            #parts > 0 and table.concat(parts, ", ") or "nothing")
    end
    return out
end
