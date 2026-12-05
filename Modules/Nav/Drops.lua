-------------------------------------------------------------------------------
-- Flow - Nav/Drops.lua
-- Drops: ground you can go down but not back up (0.35.728).
--
-- "I just went off of the cliff of the mountain, and that is like a one-way
-- direction ... it would be good if we were paying attention to that and
-- actually analyzing the pathing, since we have the sequential data
-- directional ... maybe there's a cliff there or some kind of drop down where
-- you can go one way but can't come back the other."
--
-- The game gives an add-on no height (UnitPosition's is always 0), so a cliff
-- can't be seen in where you walked. Direction alone isn't enough either: on
-- the first count (2026-12-04) a quarter of the stretches walked three times
-- or more had only ever been walked one way (out on foot, back by flight).
-- What gives a cliff away is the fall. A jump is in the air well under a
-- second; walking off a cliff or a ledge takes longer. So while you're on the
-- ground Flow watches whether you're falling, and a fall of D.SECS or more is
-- kept as a drop: where it started (the top) and where you landed (the
-- bottom), in world yards:
--   ns.db.nav.drops[continent] = { { tx, ty, bx, by, secs, n, t, water } }
-- (shared by every character: the ground is the same for all).
--
-- The arrow's trail search (Nav.lua, astar) never takes a join that goes up a
-- drop, and doesn't go down one that would hurt (D.HURT seconds of falling,
-- unless you landed in water). Going down a short drop is allowed: it's often
-- the quicker way. A fall from before 0.35.728 wasn't seen, so each drop is
-- learned the next time anyone walks off it.
-- On the world map (with the walked paths shown) a drop is a small arrowhead
-- pointing down it. The diagnostics ("drops") list them, say whether this
-- client can tell Flow you're falling, and count the stretches walked many
-- times one way and never back: evidence to check against the drops later,
-- not a rule.
-------------------------------------------------------------------------------

local _, ns = ...
local D = {}
ns.drops = D

D.SECS = 1.0        -- seconds of falling that make a drop (a jump on flat ground is about 0.7)
D.HURT = 1.8        -- seconds: a fall this long hurts (about 30 yards): not taken going down either
D.NEAR = 5          -- yards: a join this close to a drop crosses it
D.MERGE = 8         -- yards: a fall whose top and bottom are both this near a kept drop is that drop again
D.MIN_RUN = 3       -- yards: a drop with less ground between top and bottom has no direction to go by
D.MAX = 500         -- drops kept per continent (the oldest go)
D.CELL = 64         -- yards a cell of the search's lookup
D.COS = 0.5         -- a join within 60 degrees of a drop's direction goes along it
D.TICK = 0.1        -- seconds between looks at whether you're falling

local sqrt, floor, max, min = math.sqrt, math.floor, math.max, math.min

-------------------------------------------------------------------------------
-- Pure: the geometry
-------------------------------------------------------------------------------

-- Distance from point (px, py) to the segment (ax, ay)-(bx, by).
function D.PointSeg(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local u = len2 > 0 and ((px - ax) * dx + (py - ay) * dy) / len2 or 0
    u = max(0, min(1, u))
    local qx, qy = ax + u * dx - px, ay + u * dy - py
    return sqrt(qx * qx + qy * qy)
end

local function cross(ax, ay, bx, by, cx, cy) return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax) end

-- Distance between two segments (0 when they cross).
function D.SegSeg(ax, ay, bx, by, cx, cy, dx, dy)
    local d1, d2 = cross(cx, cy, dx, dy, ax, ay), cross(cx, cy, dx, dy, bx, by)
    local d3, d4 = cross(ax, ay, bx, by, cx, cy), cross(ax, ay, bx, by, dx, dy)
    if ((d1 > 0 and d2 < 0) or (d1 < 0 and d2 > 0)) and ((d3 > 0 and d4 < 0) or (d3 < 0 and d4 > 0)) then return 0 end
    return min(D.PointSeg(ax, ay, cx, cy, dx, dy), D.PointSeg(bx, by, cx, cy, dx, dy),
               D.PointSeg(cx, cy, ax, ay, bx, by), D.PointSeg(dx, dy, ax, ay, bx, by))
end

-- Pure: may the trail search go from (ax, ay) to (bx, by), given one drop?
--   -> "up" (it climbs the drop), "hurts" (down a drop that hurts), or nil (fine)
function D.Blocks(ax, ay, bx, by, d)
    local vx, vy = d[3] - d[1], d[4] - d[2]          -- top -> bottom
    local run = sqrt(vx * vx + vy * vy)
    if run < D.MIN_RUN then return nil end            -- (straight down: no way to tell up from down)
    local ex, ey = bx - ax, by - ay
    local len = sqrt(ex * ex + ey * ey)
    if len < 0.5 then return nil end
    if D.SegSeg(ax, ay, bx, by, d[1], d[2], d[3], d[4]) > D.NEAR then return nil end
    local cos = (ex * vx + ey * vy) / (len * run)
    if cos <= -D.COS then return "up" end
    if cos >= D.COS and (d[5] or 0) >= D.HURT and not d[8] then return "hurts" end
    return nil
end

-------------------------------------------------------------------------------
-- Pure: keeping drops
-------------------------------------------------------------------------------

-- Pure: one more fall into a continent's list: the same drop again (n + 1,
-- the longest fall kept), or a new one; the oldest go past `cap`.
--   drop: { tx, ty, bx, by, secs, water }; now: time(). -> the drop kept, true when new
function D.Merge(list, drop, now, cap)
    for _, d in ipairs(list) do
        local dt = sqrt((d[1] - drop[1]) ^ 2 + (d[2] - drop[2]) ^ 2)
        local db = sqrt((d[3] - drop[3]) ^ 2 + (d[4] - drop[4]) ^ 2)
        if dt <= D.MERGE and db <= D.MERGE then
            d[6] = (d[6] or 1) + 1
            if (drop[5] or 0) > (d[5] or 0) then d[5] = drop[5] end
            d[7] = now
            if not drop[6] then d[8] = nil end   -- (once landed on dry ground, it may hurt)
            return d, false
        end
    end
    local r = function(v) return floor(v * 10 + 0.5) / 10 end
    local d = { r(drop[1]), r(drop[2]), r(drop[3]), r(drop[4]), floor((drop[5] or 0) * 100 + 0.5) / 100, 1, now, drop[6] and true or nil }
    list[#list + 1] = d
    while #list > (cap or D.MAX) do table.remove(list, 1) end
    return d, true
end

-- Pure: one look at whether you're falling. st: this watcher's state ({} to
-- start); falling: the game says you fall; now: GetTime(); pos: where you are
-- ({ cont, wx, wy }, nil: not known); aloft: on a flight or flying; swim:
-- swimming. -> a finished drop ({ cont, tx, ty, bx, by, secs, water }) or nil
function D.Look(st, falling, now, pos, aloft, swim)
    if aloft then st.at = nil return nil end
    if falling then
        if not st.at and not swim and pos and pos.wx then
            st.at, st.cont, st.x, st.y = now, pos.cont, pos.wx, pos.wy
        end
        return nil
    end
    if not st.at then return nil end
    local secs = now - st.at
    local cont, x, y = st.cont, st.x, st.y
    st.at = nil
    if secs < D.SECS or not (pos and pos.wx) or pos.cont ~= cont then return nil end
    return { cont = cont, tx = x, ty = y, bx = pos.wx, by = pos.wy, secs = secs, water = swim and true or nil }
end

-------------------------------------------------------------------------------
-- The search's lookup: drops by cell, made again when the list changes
-------------------------------------------------------------------------------
D.gen = 0
local grids = {}   -- [cont] = { gen, cells = { [key] = { drop, ... } } }

local function list(cont)
    local all = ns.db and ns.db.nav and ns.db.nav.drops
    return all and (all[cont] or all[tostring(cont)]) or nil
end
D.List = list

local function cellKey(i, j) return i * 100003 + j end

-- Pure: a lookup of drops by cell (each drop in every cell near it).
function D.Grid(drops)
    local cells, pad = {}, D.NEAR + D.CELL
    for _, d in ipairs(drops or {}) do
        local x0, x1 = floor((min(d[1], d[3]) - pad) / D.CELL), floor((max(d[1], d[3]) + pad) / D.CELL)
        local y0, y1 = floor((min(d[2], d[4]) - pad) / D.CELL), floor((max(d[2], d[4]) + pad) / D.CELL)
        for i = x0, x1 do
            for j = y0, y1 do
                local k = cellKey(i, j)
                cells[k] = cells[k] or {}
                table.insert(cells[k], d)
            end
        end
    end
    return cells
end

-- Pure: may the search take the join (ax, ay) -> (bx, by)? cells: D.Grid.
function D.Allowed(cells, ax, ay, bx, by)
    local seen
    local function check(x, y)
        local here = cells[cellKey(floor(x / D.CELL), floor(y / D.CELL))]
        for _, d in ipairs(here or {}) do
            if not (seen and seen[d]) then
                seen = seen or {}
                seen[d] = true
                if D.Blocks(ax, ay, bx, by, d) then return false end
            end
        end
        return true
    end
    if not check(ax, ay) then return false end
    -- (A join longer than a cell's padding: its end and middle are looked up too.)
    if (bx - ax) ^ 2 + (by - ay) ^ 2 > D.CELL * D.CELL then
        if not check(bx, by) or not check((ax + bx) / 2, (ay + by) / 2) then return false end
    end
    return true
end

-- For the trail search: a test for one continent's joins, or nil when there's
-- no drop there (the search then costs nothing more).
function D.EdgeTest(cont)
    local l = list(cont)
    if not (l and #l > 0) then return nil end
    local gr = grids[cont]
    if not (gr and gr.gen == D.gen and gr.n == #l) then
        gr = { gen = D.gen, n = #l, cells = D.Grid(l) }
        grids[cont] = gr
    end
    local cells = gr.cells
    return function(ax, ay, bx, by) return D.Allowed(cells, ax, ay, bx, by) end
end

-------------------------------------------------------------------------------
-- Watching for falls
-------------------------------------------------------------------------------
D.state = {}
D.stats = { falls = 0, kept = 0, short = 0 }

-- Keeps a finished drop (from D.Look). -> the drop kept
function D.Keep(f)
    if not (f and f.cont and ns.db and ns.db.nav) then return nil end
    ns.db.nav.drops = ns.db.nav.drops or {}
    local all = ns.db.nav.drops
    all[f.cont] = all[f.cont] or {}
    local d, new = D.Merge(all[f.cont], { f.tx, f.ty, f.bx, f.by, f.secs, f.water }, time(), D.MAX)
    D.gen = D.gen + 1
    D.stats.kept = D.stats.kept + 1
    ns:Log("walk", string.format("fell %.1f s at %d,%d (continent %s)%s: %s", f.secs, floor(f.tx), floor(f.ty), tostring(f.cont),
        f.water and ", into water" or "", new and "a new drop: the arrow won't lead back up it" or ("a drop known already, seen " .. (d[6] or 1) .. " times")))
    return d
end

function D.CanTell() return type(IsFalling) == "function" end

local function yes(v)
    local R = ns.rotation
    if R and R.Yes then return R.Yes(v, false) and true or false end
    return v and true or false
end

function D.Tick()
    if not D.CanTell() then return end
    local falling = yes(IsFalling())
    local st = D.state
    if not falling and not st.at then return end   -- (the usual case: nothing more to ask)
    local aloft = (UnitOnTaxi and yes(UnitOnTaxi("player"))) or (IsFlying and yes(IsFlying())) or false
    local swim = IsSwimming and yes(IsSwimming()) or false
    local N = ns.nav
    local pos = N and N.PlayerPos and N:PlayerPos() or nil
    local wasFalling = st.at ~= nil
    local f = D.Look(st, falling, GetTime(), pos, aloft, swim)
    if wasFalling and not st.at and not falling then
        D.stats.falls = D.stats.falls + 1
        if not f then D.stats.short = D.stats.short + 1 end
    end
    if f then D.Keep(f) end
end

ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.drops = saved.nav.drops or {}
    local acc = 0
    local driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc < D.TICK then return end
        acc = 0
        pcall(D.Tick)
    end)
end)

-------------------------------------------------------------------------------
-- On the world map: an arrowhead down each drop (drawn with the walked paths)
-------------------------------------------------------------------------------
D.HEAD = 9          -- pixels of the arrowhead's wings (at the map's own scale)
D.HEAD_THICK = 2.5

-- Pure: the lines of an arrow from (ax, ay) to (bx, by) in pixels: the shaft
-- and two wings at the bottom end. -> { { x1, y1, x2, y2 } x3 } or nil
function D.Arrow(ax, ay, bx, by, head)
    local dx, dy = bx - ax, by - ay
    local len = sqrt(dx * dx + dy * dy)
    if len < 0.01 then return nil end
    local ux, uy = dx / len, dy / len
    head = head or D.HEAD
    if len < head * 1.5 then   -- (a short drop on a big map: drawn at least this long, round its middle)
        local mx, my, half = (ax + bx) / 2, (ay + by) / 2, head * 0.75
        ax, ay, bx, by = mx - ux * half, my - uy * half, mx + ux * half, my + uy * half
    end
    local c, s = 0.866, 0.5   -- wings 30 degrees off the shaft
    local w1x, w1y = -(ux * c - uy * s), -(uy * c + ux * s)
    local w2x, w2y = -(ux * c + uy * s), -(uy * c - ux * s)
    return { { ax, ay, bx, by }, { bx, by, bx + w1x * head, by + w1y * head }, { bx, by, bx + w2x * head, by + w2y * head } }
end

local mapLines, nMap = {}, 0
function D.Draw(host, canvas, mapID, cont, scale)
    for i = 1, nMap do mapLines[i]:Hide() end
    nMap = 0
    local l = list(cont)
    if not (host and canvas and l and #l > 0 and C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return 0 end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    scale = scale or 1
    local col = ns.theme.drop or { 1, 0.45, 0.2 }
    for _, d in ipairs(l) do
        local ok1, _, p1 = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(d[1], d[2]), mapID)
        local ok2, _, p2 = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(d[3], d[4]), mapID)
        if ok1 and ok2 and p1 and p2 then
            local ax, ay = p1:GetXY()
            local bx, by = p2:GetXY()
            if ax >= 0 and ax <= 1 and ay >= 0 and ay <= 1 then
                local arrow = D.Arrow(ax * w, ay * h, bx * w, by * h, D.HEAD / scale)
                for _, seg in ipairs(arrow or {}) do
                    nMap = nMap + 1
                    local ln = mapLines[nMap]
                    if not ln then ln = host:CreateLine(nil, "OVERLAY"); mapLines[nMap] = ln end
                    ln:SetThickness(D.HEAD_THICK / scale)
                    ln:SetColorTexture(col[1], col[2], col[3], 0.95)
                    ln:SetStartPoint("TOPLEFT", canvas, seg[1], -seg[2])
                    ln:SetEndPoint("TOPLEFT", canvas, seg[3], -seg[4])
                    ln:Show()
                end
            end
        end
    end
    return nMap
end
function D.HideMap() for i = 1, nMap do mapLines[i]:Hide() end nMap = 0 end

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------

-- Pure: stretches walked many times one way and never back. tracks: a list of
-- point lists ({ { x, y, indoor } }); cell: yards; least: how many times.
--   -> how many, how many stretches walked `least` times or more, the top few { key, times }
function D.OneWay(tracks, cell, least)
    local dir, floor_ = {}, floor
    for _, pts in ipairs(tracks) do
        local prev
        for _, q in ipairs(pts) do
            if not q[3] then
                local k = floor_(q[1] / cell) .. ":" .. floor_(q[2] / cell)
                if prev and k ~= prev then
                    local e = prev .. ">" .. k
                    dir[e] = (dir[e] or 0) + 1
                end
                prev = k
            else
                prev = nil
            end
        end
    end
    local one, busy, top, seen = 0, 0, {}, {}
    for e, f in pairs(dir) do
        local a, b = e:match("^(.-)>(.*)$")
        local back = b .. ">" .. a
        local u = a < b and e or back
        if not seen[u] then
            seen[u] = true
            local r = dir[back] or 0
            if f + r >= least then
                busy = busy + 1
                if r == 0 or f == 0 then
                    one = one + 1
                    top[#top + 1] = { r == 0 and e or back, max(f, r) }
                end
            end
        end
    end
    table.sort(top, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[1] < y[1] end)
    for i = #top, 6, -1 do top[i] = nil end
    return one, busy, top
end
D.ONEWAY_CELL, D.ONEWAY_LEAST = 12, 4

function D.Lines()
    local out = { string.format("Flow drops (a fall of %.1f s or more: the arrow won't lead back up it): the game can tell Flow you're falling: %s",
        D.SECS, D.CanTell() and "yes" or "NO (IsFalling missing: no drops can be learned)") }
    local all = ns.db and ns.db.nav and ns.db.nav.drops or {}
    local any = false
    for cont, l in pairs(all) do
        if #l > 0 then
            any = true
            out[#out + 1] = string.format("  continent %s: %d drop(s)", tostring(cont), #l)
            for i = #l, max(1, #l - 4), -1 do
                local d = l[i]
                out[#out + 1] = string.format("    %d,%d -> %d,%d: %.1f s, seen %d time(s), last %s%s", floor(d[1]), floor(d[2]), floor(d[3]), floor(d[4]),
                    d[5] or 0, d[6] or 1, d[7] and date("%d %b %H:%M", d[7]) or "-", d[8] and ", into water" or "")
            end
        end
    end
    if not any then out[#out + 1] = "  none yet (learned from 0.35.728 on, each the next time it's walked off)" end
    out[#out + 1] = string.format("  this session: %d fall(s), %d kept as drops, %d too short", D.stats.falls, D.stats.kept, D.stats.short)
    local N, W = ns.nav, ns.walks
    local p = N and N.PlayerPos and N:PlayerPos()
    if p and p.cont and W and W.Each then
        local tracks = {}
        W.Each(p.cont, function(pts) tracks[#tracks + 1] = pts end)
        local one, busy, top = D.OneWay(tracks, D.ONEWAY_CELL, D.ONEWAY_LEAST)
        local parts = {}
        for _, t in ipairs(top) do
            local a, b = t[1]:match("^(.-)>(.*)$")
            local ai, aj = a:match("^(-?%d+):(-?%d+)$")
            local bi, bj = b:match("^(-?%d+):(-?%d+)$")
            parts[#parts + 1] = string.format("%d,%d -> %d,%d x%d", (tonumber(ai) + 0.5) * D.ONEWAY_CELL, (tonumber(aj) + 0.5) * D.ONEWAY_CELL,
                (tonumber(bi) + 0.5) * D.ONEWAY_CELL, (tonumber(bj) + 0.5) * D.ONEWAY_CELL, t[2])
        end
        out[#out + 1] = string.format("  walked %d+ times one way and never back (continent %s, %d-yd squares): %d of %d stretches%s", D.ONEWAY_LEAST,
            tostring(p.cont), D.ONEWAY_CELL, one, busy, #parts > 0 and (": " .. table.concat(parts, "; ")) or "")
    end
    return out
end

ns.commands.drops = function()
    for i, l in ipairs(D.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
