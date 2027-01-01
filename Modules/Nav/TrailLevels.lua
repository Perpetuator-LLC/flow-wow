-------------------------------------------------------------------------------
-- Flow - Nav/TrailLevels.lua
-- Trails that cross on the map but not in the world: a bridge over a road, a tunnel, a hall over a cellar (26.53.170).
--
-- "If you see that one path is always north to south, and the other path is east to west, and they cross, you kind of know that
-- the user never really seems to be able to go north to west ... so maybe there's a bridge and a tunnel there ... If a user ever
-- traverses from one to the other, then we know these are actually part of the same path."
--
-- The game gives an add-on no height. What tells is the order you walked in (Walks.lua keeps it): round a spot, each time you came
-- through is a pass, from where you came into the circle to where you left it.
--   * Two passes that share an end of the circle are one way, and so is everything reached from there: one real turn from the
--     one onto the other makes them the same ground, for good.
--   * Ways that are left apart, and go through each other, are believed to be on two levels when there's enough to go by:
--     TL.Judge. "Nobody turned here" is weak after one pass each and strong after many. What counts most is how narrow a way is:
--     measured on 83,000 points of real walks (docs/ARCHITECTURE.md), a bridge is walked in one line, 1 to 1.5 yd wide over
--     64 yd, every time; a road over open ground is 3 to 17. So a road crossed by one wander stays as it was.
--   * "cross": they cross in a circle of 32 yd. "over": they lie on the same line for a stretch, one over the other, and part
--     at both ends (the hall over the Undercity's passage): a wider circle, and only with three passes each or more.
--   * Where the game's own names for the place differ all the way along the two (kept from 26.53.170 on), one pass each will do.
-- The walks are never changed. What's found is kept in ns.db.nav.levels[continent]; only ground walked since the last time
-- is looked at again, in the background (never in a fight or a dungeon). The world map draws the less walked of two such
-- ways in another colour round the crossing (MapPaths.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local TL = {}
ns.trailLevels = TL

TL.RECIPE = 1          -- another number: everything is looked at again
TL.GAP = 8             -- yards: a walk's points are made at most this far apart
TL.SPOT = 8            -- yards: a spot to look at in each square this big that you've walked in
TL.CROSS = { r = 32, core = 9, ends = 11 }   -- yards: the circle, how near its middle a pass must come, how near two ends are one
TL.OVER = { { r = 48, core = 6, ends = 10 }, { r = 56, core = 6, ends = 10 } }
TL.ALONG = 24          -- yards "over" ways lie on the same line, at least
TL.APART = 8           -- yards between the ends of two "over" ways, at least
TL.LINE = 3            -- yards: this near a line is on it
TL.CHANCE = 0.8        -- of a pass going straight on where it could have turned
TL.SURE = 0.25         -- the doubt left at most for two ways to be believed apart
TL.MANY = 12           -- passes counted at most
TL.NARROW, TL.NARROW_N, TL.NARROW_K = 2, 4, 0.25   -- a way this narrow (yards), walked this often: this much of the doubt is left
TL.INDOORS_K, TL.LOOP_K, TL.NAMES_K = 0.5, 0.4, 0.1
TL.LOOP = 500          -- yards: a walk that comes through its own track again within this went round a loop
TL.SAME = 24           -- yards: two finds this near are one
TL.EXTRA = 48          -- yards past where it meets the first a second way is kept and drawn, either way
TL.FADE = 24           -- yards at each end over which its colour goes back to the usual one
TL.LINES = 4           -- lines kept of one way at most
TL.MS = 2.5            -- milliseconds a frame
TL.FIRST, TL.LOOK = 25, 30        -- seconds after login; between looks at whether there's more to do
TL.AGAIN = 300         -- new points before the new ground is looked at

local floor, sqrt, min, max, abs = math.floor, math.sqrt, math.min, math.max, math.abs
local huge = math.huge
local function nothing() end
local function dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return sqrt(dx * dx + dy * dy)
end
local GRID = 16
local function key(i, j) return i * 100003 + j end
local function spotKey(x, y) return key(floor(x / TL.SPOT), floor(y / TL.SPOT)) end
TL._SpotKey = spotKey   -- (tests)

-------------------------------------------------------------------------------
-- Pure: the walks, whole again and even, and a grid to look them up by
-------------------------------------------------------------------------------
-- One number a point in the grid: the walk's and the point's in it.
local PER = 262144

-- tracks: { "x,y:..." or { { x, y, indoor, name } } }, in the order walked. near(x, y): only points there are kept (nil: all).
-- -> { walks = { { x, y, ind, name, at (place in the whole walk), id, n } }, grid }
function TL.Index(tracks, near, pause)
    pause = pause or nothing
    local W = ns.walks
    local ix = { walks = {}, grid = {} }
    local lastX, lastY, whole, id = nil, nil, false, 0
    local cur, at, count
    local function put(x, y, ind, name)
        at = at + 1
        if near and not near(x, y) then cur = nil return end
        if not cur then
            cur = { x = {}, y = {}, ind = {}, name = {}, at = {}, id = id, n = 0 }
            ix.walks[#ix.walks + 1] = cur
        end
        local n = cur.n + 1
        cur.n, cur.x[n], cur.y[n], cur.ind[n], cur.name[n], cur.at[n] = n, x, y, ind or false, name or false, at
        local k = key(floor(x / GRID), floor(y / GRID))
        local cell = ix.grid[k]
        if not cell then cell = {}; ix.grid[k] = cell end
        cell[#cell + 1] = #ix.walks * PER + n
    end
    for _, t in ipairs(tracks) do
        count = 0
        local px, py
        local function step(x, y, ind, name)
            count = count + 1
            if count == 1 then
                -- (A full track goes on in the next one: one walk.)
                if not (whole and lastX == x and lastY == y) then cur, at, id = nil, 0, id + 1; put(x, y, ind, name) end
            else
                local n = max(1, math.ceil(dist(px, py, x, y) / TL.GAP))
                for k = 1, n do put(px + (x - px) * k / n, py + (y - py) * k / n, ind, name) end
            end
            px, py = x, y
            if count % 25 == 0 then pause() end
        end
        if type(t) == "table" then for _, q in ipairs(t) do step(q[1], q[2], q[3], q[4]) end elseif W then W.Read(t, step) end
        lastX, lastY, whole = px, py, W and count >= W.TRACK_POINTS or false
        pause()
    end
    return ix
end

-------------------------------------------------------------------------------
-- Pure: the ways round one spot
-------------------------------------------------------------------------------
-- How far a spot is from a piece of line, and the place on it that's nearest.
local function toSeg(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local u = len2 > 0 and ((px - ax) * dx + (py - ay) * dy) / len2 or 0
    u = u < 0 and 0 or u > 1 and 1 or u
    local x, y = ax + u * dx, ay + u * dy
    return dist(px, py, x, y), x, y
end
-- Yards from a point to a pass.
local function toPass(x, y, p)
    local w, best = p.w, huge
    for i = p.s + 1, p.e do
        local d = toSeg(x, y, w.x[i - 1], w.y[i - 1], w.x[i], w.y[i])
        if d < best then best = d end
    end
    return best
end
local function toWay(x, y, way)
    local best = huge
    for _, p in ipairs(way) do best = min(best, toPass(x, y, p)) end
    return best
end

-- The passes through a circle: { w (its walk), s, e (its first and last point there) }.
local function passes(ix, x, y, r)
    local by, ids, reach = {}, {}, math.ceil(r / GRID)
    local gi, gj = floor(x / GRID), floor(y / GRID)
    for i = gi - reach, gi + reach do
        for j = gj - reach, gj + reach do
            for _, v in ipairs(ix.grid[key(i, j)] or {}) do
                local id, n = floor(v / PER), v % PER
                local w = ix.walks[id]
                if dist(x, y, w.x[n], w.y[n]) <= r then
                    if not by[id] then by[id] = {}; ids[#ids + 1] = id end
                    by[id][#by[id] + 1] = n
                end
            end
        end
    end
    table.sort(ids)
    local out = {}
    for _, id in ipairs(ids) do
        local l = by[id]
        table.sort(l)
        local s, e = l[1], l[1]
        for k = 2, #l + 1 do
            if l[k] and l[k] <= e + 2 then e = l[k]
            else
                out[#out + 1] = { w = ix.walks[id], s = s, e = e }
                s, e = l[k], l[k]
            end
        end
    end
    return out
end

-- The one name the game had all along a pass, or nil (none kept, or it changed).
local function nameOf(p)
    local name = p.w.name[p.s]
    for i = p.s + 1, p.e do if p.w.name[i] ~= name then return nil end end
    return name or nil
end

-- The ways round a spot: passes that share an end of the circle, and what's reached from those, are one way.
--   k: TL.CROSS or one of TL.OVER -> { { pass, ... } }, the most walked first; only passes that go through the middle
function TL.At(ix, x, y, k)
    local list, ends, up = passes(ix, x, y, k.r), {}, {}
    local function top(i)
        while up[i] ~= i do up[i] = up[up[i]]; i = up[i] end
        return i
    end
    for n, p in ipairs(list) do
        local w = p.w
        up[n], p.name, p.near = n, nameOf(p), huge
        for i = p.s, p.e do
            local d = dist(x, y, w.x[i], w.y[i])
            if d < p.near then p.near, p.mid = d, i end
        end
        -- (A walk that began or ended inside has no end there.) An end: where, which way it heads out, and its pass.
        local function put(i, from)
            local hx, hy = w.x[i] - w.x[from], w.y[i] - w.y[from]
            local len = max(0.01, sqrt(hx * hx + hy * hy))
            ends[#ends + 1] = { w.x[i], w.y[i], hx / len, hy / len, w.ind[i], n, p.name }
        end
        p.came, p.left = p.s > 1, p.e < w.n
        if p.came then put(p.s, min(w.n, p.s + 2)) end
        if p.left then put(p.e, max(1, p.e - 2)) end
    end
    for i = 1, #ends do
        local a = ends[i]
        for j = i + 1, #ends do
            local b = ends[j]
            if a[5] == b[5] and not (a[7] and b[7] and a[7] ~= b[7]) then
                local d = dist(a[1], a[2], b[1], b[2])
                -- (and they head the same way, within about 50 degrees; 70 when they're the same spot)
                if d <= k.ends and a[3] * b[3] + a[4] * b[4] > (d <= 4 and 0.36 or 0.62) then up[top(a[6])] = top(b[6]) end
            end
        end
    end
    local ways, of = {}, {}
    for n, p in ipairs(list) do
        local w = p.w
        if p.came and p.left and p.near <= k.core and dist(w.x[p.s], w.y[p.s], w.x[p.e], w.y[p.e]) > k.r * 0.9 then
            local c = top(n)
            if not of[c] then of[c] = { first = n }; ways[#ways + 1] = of[c] end
            table.insert(of[c], p)
        end
    end
    table.sort(ways, function(a, b) if #a ~= #b then return #a > #b end return a.first < b.first end)
    return ways
end

-- A direction as a number that grows all the way round (0 to 4).
local function round4(dx, dy)
    local s = abs(dx) + abs(dy)
    if s == 0 then return 0 end
    return dy >= 0 and 1 - dx / s or 3 + dx / s
end
-- Do most passes of the one go through the other's (its two ends on both sides of it)?
function TL.GoThrough(a, b, x, y)
    local yes, all = 0, 0
    for _, p in ipairs(a) do
        local wp = p.w
        local p1, p2 = round4(wp.x[p.s] - x, wp.y[p.s] - y), round4(wp.x[p.e] - x, wp.y[p.e] - y)
        if p1 > p2 then p1, p2 = p2, p1 end
        for _, q in ipairs(b) do
            local w = q.w
            local q1, q2 = round4(w.x[q.s] - x, w.y[q.s] - y), round4(w.x[q.e] - x, w.y[q.e] - y)
            all = all + 1
            if (q1 > p1 and q1 < p2) ~= (q2 > p1 and q2 < p2) then yes = yes + 1 end
        end
    end
    return yes / all >= 0.6
end

-- How wide a way is walked: yards its passes lie from the one in their middle. Also that pass.
function TL.Width(way)
    if #way < 2 then return huge, way[1] end
    local best, mid = huge, way[1]
    for t = 1, min(4, #way) do
        local sum, n = 0, 0
        for k, p in ipairs(way) do
            if k ~= t then
                for i = p.s, p.e do sum, n = sum + min(20, toPass(p.w.x[i], p.w.y[i], way[t])) ^ 2, n + 1 end
            end
        end
        local d = sqrt(sum / n)
        if d < best then best, mid = d, way[t] end
    end
    return best, mid
end
-- How often one walk went through both: round a loop and through its own track, on the way in and on the way out.
local function loops(a, b)
    local n = 0
    for _, p in ipairs(a) do
        for _, q in ipairs(b) do
            if p.w.id == q.w.id and abs(p.w.at[p.s] - q.w.at[q.s]) * TL.GAP < TL.LOOP then n = n + 1 end
        end
    end
    return n
end
local function allIndoors(way)
    for _, p in ipairs(way) do if not p.w.ind[p.mid] then return false end end
    return true
end
-- The game's names all along the two, and never the same one?
local function namesApart(a, b)
    local has = {}
    for _, p in ipairs(a) do if not p.name then return false end; has[p.name] = true end
    for _, p in ipairs(b) do if not p.name or has[p.name] then return false end end
    return true
end
-- Yards of the second way that lie on the first's line (a pass, on the whole), and how near their ends come.
local function alongside(a, b)
    local sum, near = 0, huge
    for _, q in ipairs(b) do
        local w = q.w
        for i = q.s + 1, q.e do
            if toWay((w.x[i] + w.x[i - 1]) / 2, (w.y[i] + w.y[i - 1]) / 2, a) <= TL.LINE then
                sum = sum + dist(w.x[i], w.y[i], w.x[i - 1], w.y[i - 1])
            end
        end
        for _, p in ipairs(a) do
            local o = p.w
            near = min(near, dist(o.x[p.s], o.y[p.s], w.x[q.s], w.y[q.s]), dist(o.x[p.s], o.y[p.s], w.x[q.e], w.y[q.e]),
                dist(o.x[p.e], o.y[p.e], w.x[q.s], w.y[q.s]), dist(o.x[p.e], o.y[p.e], w.x[q.e], w.y[q.e]))
        end
    end
    return sum / #b, near
end

-- The doubt that two ways are apart (1: nothing known, 0: sure), and the words for it. nil: they don't meet that way, or
-- there isn't enough to go by, and they stay one as before.
function TL.Judge(a, b, x, y, over)
    local na, nb = min(#a, TL.MANY), min(#b, TL.MANY)
    local doubt = TL.CHANCE ^ (na + nb - 2)
    local why = { string.format("walked %d and %d times, never from one to the other", #a, #b) }
    local names = namesApart(a, b)
    if names then doubt = doubt * TL.NAMES_K; why[#why + 1] = "the game has two names for them" end
    if over then
        if nb < 3 and not names then return nil end
        if doubt > TL.SURE then return nil end
        local along, near = alongside(a, b)
        if along < TL.ALONG or near < TL.APART then return nil end
        why[#why + 1] = string.format("on one line for %d yd, apart at both ends", floor(along + 0.5))
        return doubt, why
    end
    -- (The least the doubt can come to: most spots end here, before anything is measured.)
    if doubt * TL.NARROW_K * TL.INDOORS_K * TL.LOOP_K > TL.SURE or not TL.GoThrough(a, b, x, y) then return nil end
    local narrow = false
    for _, way in ipairs({ a, b }) do
        if #way >= TL.NARROW_N and not narrow then
            local wide = TL.Width(way)
            if wide < TL.NARROW then
                narrow, doubt = true, doubt * TL.NARROW_K
                why[#why + 1] = string.format("one of them always the same line, %.1f yd wide", wide)
            end
        end
    end
    local indoors, loop = allIndoors(a) and allIndoors(b), loops(a, b) >= 2
    if indoors then doubt = doubt * TL.INDOORS_K; why[#why + 1] = "indoors" end
    if loop then doubt = doubt * TL.LOOP_K; why[#why + 1] = "a loop gone round in and out" end
    if not (names or narrow or nb >= 3 or indoors and loop) or doubt > TL.SURE then return nil end
    return doubt, why
end

-------------------------------------------------------------------------------
-- Pure: every crossing
-------------------------------------------------------------------------------

-- Where a second way's pass meets the first way: its points from first to last there. Crossing: the one in the middle; one
-- over the other: the longest stretch on the same line.
local function meets(p, first, over)
    if not over then return p.mid, p.mid end
    local w, s, e, from = p.w, p.mid, p.mid, nil
    for i = p.s, p.e + 1 do
        if i <= p.e and toWay(w.x[i], w.y[i], first) <= TL.LINE then from = from or i
        elseif from then
            if i - 1 - from > e - s then s, e = from, i - 1 end
            from = nil
        end
    end
    return s, e
end
-- A way as lines to keep: its middle pass, then others that go elsewhere, each a track as Walks.lua writes them. The first
-- way in the circle; the second (first: the way it meets) as far as the two can be taken for one another.
local function linesOf(way, most, first, over)
    local _, mid = TL.Width(way)
    local picked, out = { mid }, {}
    for _, p in ipairs(way) do
        if #picked >= most then break end
        if p ~= mid then
            for i = p.s, p.e do
                if toWay(p.w.x[i], p.w.y[i], picked) > 6 then picked[#picked + 1] = p break end
            end
        end
    end
    local W = ns.walks
    for n, p in ipairs(picked) do
        local w, s, e = p.w, p.s, p.e
        if first then
            s, e = meets(p, first, over)
            local a, b = 0, 0
            while s > 1 and a < TL.EXTRA do a = a + dist(w.x[s], w.y[s], w.x[s - 1], w.y[s - 1]); s = s - 1 end
            while e < w.n and b < TL.EXTRA do b = b + dist(w.x[e], w.y[e], w.x[e + 1], w.y[e + 1]); e = e + 1 end
        end
        local text, px, py = { W.Start(w.x[s], w.y[s], false) }, w.x[s], w.y[s]
        for i = s + 1, e do
            for _, st in ipairs(W.Steps(px, py, w.x[i], w.y[i])) do text[#text + 1] = W.Step(st[1], st[2]) end
            px, py = w.x[i], w.y[i]
        end
        out[n] = table.concat(text)
    end
    return out
end

-- Enough points round a spot for it to be worth a look: most of what you've walked, you've walked once.
local function busy(ix, x, y, reach, least)
    local n, gi, gj = 0, floor(x / GRID), floor(y / GRID)
    for i = gi - reach, gi + reach do
        for j = gj - reach, gj + reach do
            local cell = ix.grid[key(i, j)]
            n = n + (cell and #cell or 0)
            if n >= least then return true end
        end
    end
    return false
end

-- Every crossing believed to be one way over another.
--   ix: TL.Index; only: { [spot] = true } (TL.Spots), or nil for all
--   -> { { x, y, r, over = true or nil, na, nb, sure = 0..100, why, a = { line }, b = { line } } }, a: the more walked way
function TL.Find(ix, only, pause)
    pause = pause or nothing
    local found, seen, named = {}, {}, false
    for _, w in ipairs(ix.walks) do if w.name[w.n] then named = true end end
    local function try(x, y, k, over)
        local ways = TL.At(ix, x, y, k)
        for i = 1, #ways do
            for j = i + 1, #ways do
                local doubt, why = TL.Judge(ways[i], ways[j], x, y, over)
                if doubt then found[#found + 1] = { x = x, y = y, k = k, over = over, a = ways[i], b = ways[j], doubt = doubt, why = why, n = #found } end
                pause()
            end
        end
    end
    for _, w in ipairs(ix.walks) do
        for i = 1, w.n do
            local s = spotKey(w.x[i], w.y[i])
            if not seen[s] and (not only or only[s]) then
                seen[s] = true
                local x, y = (floor(w.x[i] / TL.SPOT) + 0.5) * TL.SPOT, (floor(w.y[i] / TL.SPOT) + 0.5) * TL.SPOT
                if busy(ix, x, y, 1, named and 4 or 10) then
                    try(x, y, TL.CROSS, nil)
                    if busy(ix, x, y, 0, named and 2 or 6) then
                        for _, k in ipairs(TL.OVER) do pause(); try(x, y, k, true) end
                    end
                end
                pause()
            end
            if i % 25 == 0 then pause() end
        end
    end
    table.sort(found, function(p, q)
        if p.k.r ~= q.k.r then return p.k.r < q.k.r end
        if p.doubt ~= q.doubt then return p.doubt < q.doubt end
        return p.n < q.n
    end)
    local out = {}
    for _, f in ipairs(found) do
        if not TL.Near(out, f.x, f.y) then
            out[#out + 1] = { x = f.x, y = f.y, r = f.k.r, over = f.over, na = #f.a, nb = #f.b, sure = floor((1 - f.doubt) * 100 + 0.5),
                why = table.concat(f.why, "; "), a = linesOf(f.a, TL.LINES), b = linesOf(f.b, TL.LINES, f.a, f.over) }
        end
        pause()
    end
    return out
end

-- The crossing of a list a spot belongs to, or nil.
function TL.Near(list, x, y)
    for _, c in ipairs(list) do
        if dist(c.x, c.y, x, y) <= max(TL.SAME, c.r * 0.75) then return c end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Pure: only what's new
-------------------------------------------------------------------------------
-- The spots a walk over these points can change, and what has to be read to look at them.
--   -> { [spot] = true }, near(x, y)
local WIDE = 64
function TL.Spots(points)
    local only, cells, reach = {}, {}, 0
    for _, k in ipairs(TL.OVER) do reach = max(reach, k.r) end
    local n, m = math.ceil(reach / TL.SPOT), math.ceil((2 * reach + GRID) / WIDE)
    local done = {}
    for _, p in ipairs(points) do
        local i, j = floor(p[1] / TL.SPOT), floor(p[2] / TL.SPOT)
        if not done[key(i, j)] then
            done[key(i, j)] = true
            for a = i - n, i + n do for b = j - n, j + n do only[key(a, b)] = true end end
        end
        local ci, cj = floor(p[1] / WIDE), floor(p[2] / WIDE)
        if not done[-key(ci, cj)] then
            done[-key(ci, cj)] = true
            for a = ci - m, ci + m do for b = cj - m, cj + m do cells[key(a, b)] = true end end
        end
    end
    return only, function(x, y) return cells[key(floor(x / WIDE), floor(y / WIDE))] end
end

-- The points walked since the last time. tracks: { { t, s } }; seen: { t, n } (the last track then and its points), or nil
--   -> { { x, y } }, or nil for all of them; and what to keep as seen
function TL.New(tracks, seen)
    local W, last = ns.walks, tracks[#tracks]
    local now = last and { t = last.t, n = W.Count(last.s) } or nil
    if not (seen and seen.t) then return nil, now end
    local out = {}
    for i = #tracks, 1, -1 do
        local t = tracks[i]
        if (t.t or 0) < seen.t then break end
        local n, from = 0, t.t == seen.t and seen.n or 0
        W.Read(t.s, function(x, y)
            n = n + 1
            if n >= from then out[#out + 1] = { x, y } end
        end)
    end
    return out, now
end

-- What was kept and what was found now, as one list. joined: spots once believed apart that a walk has joined since: never
-- parted again, also when a continent's oldest walks go and that one with them.
--   kept: { crossing }; found: TL.Find's; only: the spots looked at (nil: all); ix: the index they were looked at with
--   -> the list, how many were joined
function TL.Merge(kept, found, only, joined, ix)
    local out, gone = {}, 0
    for _, c in ipairs(kept or {}) do
        if only and not only[spotKey(c.x, c.y)] then out[#out + 1] = c
        elseif not TL.Near(found, c.x, c.y) then
            -- (Two ways still, only less sure: it goes, and may come back.)
            local k = TL.CROSS
            for _, o in ipairs(TL.OVER) do if c.over and o.r == c.r then k = o end end
            local ways = TL.At(ix, c.x, c.y, k)
            if #ways == 1 and #ways[1] >= 2 then
                joined[#joined + 1] = { c.x, c.y }
                gone = gone + 1
            end
        end
    end
    for _, c in ipairs(found) do
        local once = false
        for _, j in ipairs(joined) do if dist(c.x, c.y, j[1], j[2]) <= TL.SAME then once = true end end
        if not once and not TL.Near(out, c.x, c.y) then out[#out + 1] = c end
    end
    return out, gone
end

-------------------------------------------------------------------------------
-- Pure: how the two look on the map
-------------------------------------------------------------------------------
TL.COLOURS = 3        -- colours there are (ns.theme.walkedOver)
TL.NEXT_TO = 150      -- yards: crossings this near each other have different ones
TL.SHADES = 4         -- steps from the colour back to the usual one
TL.BESIDE = 12        -- yards: a join of the network this near a way's line runs along it (tracks join within 16)
TL.PIECE = 4          -- yards: lines are cut in pieces this long
TL.STRAIGHT = 0.6     -- yards: pieces this near one straight line are drawn as one
TL.BREAK = 3.5        -- yards: where the second way passes the first, it stops this far from it on both sides

-- A kept line's points: { x1, y1, x2, y2, ... }
local function pointsOf(text)
    local out = {}
    ns.walks.Read(text, function(x, y) out[#out + 1], out[#out + 2] = x, y end)
    return out
end
-- How far a spot is from some lines, the way the nearest piece runs (a unit vector), and the nearest place on it.
local function toLines(lines, x, y)
    local best, bx, by, nx, ny = huge, 0, 0, x, y
    for _, l in ipairs(lines) do
        for i = 1, #l - 3, 2 do
            local d, px, py = toSeg(x, y, l[i], l[i + 1], l[i + 2], l[i + 3])
            if d < best then best, bx, by, nx, ny = d, l[i + 2] - l[i], l[i + 3] - l[i + 1], px, py end
        end
    end
    local len = max(0.01, sqrt(bx * bx + by * by))
    return best, bx / len, by / len, nx, ny
end
TL._pointsOf, TL._toLines = pointsOf, toLines   -- (tests, the lab)

-- Which colour each crossing of a list has: never the same as one near it. -> { 1..TL.COLOURS }
function TL.Colours(list)
    local out = {}
    for i, c in ipairs(list) do
        local used = {}
        for j = 1, i - 1 do
            if dist(c.x, c.y, list[j].x, list[j].y) <= TL.NEXT_TO then used[out[j]] = (used[out[j]] or 0) + 1 end
        end
        local best = 1
        for n = 2, TL.COLOURS do if (used[n] or 0) < (used[best] or 0) then best = n end end
        out[i] = best
    end
    return out
end

-- Does a piece of trail (from a to b) belong to the second of two ways, and not to the first?
--   a, b: the two ways' lines as points
function TL.OfSecond(a, b, ax, ay, bx, by)
    local mx, my = (ax + bx) / 2, (ay + by) / 2
    local dx, dy = bx - ax, by - ay
    local len = max(0.01, sqrt(dx * dx + dy * dy))
    local db, bdx, bdy = toLines(b, mx, my)
    if db > TL.BESIDE then return false end
    local da, adx, ady = toLines(a, mx, my)
    local withA, withB = abs(dx * adx + dy * ady) / len, abs(dx * bdx + dy * bdy) / len
    if withB < 0.75 then return false end
    return da > db + 2 or withA < 0.75 and withB > withA
end

-- Pieces that go on from one another in one shade and (nearly) straight, as one: a line on the map each, so the fewer the better.
--   pieces: { { ax, ay, bx, by, walked, colour, shade } } in order, added to out
local function addStraight(pieces, out)
    local cur, mids = nil, nil
    for _, q in ipairs(pieces) do
        local on = cur and cur[7] == q[7] and cur[3] == q[1] and cur[4] == q[2]
        if on then
            mids[#mids + 1] = { q[1], q[2] }
            for _, m in ipairs(mids) do if toSeg(m[1], m[2], cur[1], cur[2], q[3], q[4]) > TL.STRAIGHT then on = false end end
        end
        if on then cur[3], cur[4] = q[3], q[4]
        else cur, mids = q, {}; out[#out + 1] = q end
    end
end

-- What the map draws otherwise: joins of the network (g) left out, as they run along a second way, and that way's own lines.
-- A join that only goes along it for a part is left out too, and what's left of it at its ends is among the lines, led onto the
-- second way's: no gap where the colour ends, and no crumbs.
--   -> { hide = { [a * 8192 + b] = true }, lines = { { ax, ay, bx, by, walked, colour, shade } } } (shade: 0, the usual colour,
--   to TL.SHADES), or nil (nothing to change)
function TL.Paint(g, list, pause)
    pause = pause or nothing
    if not (list and #list > 0) then return nil end
    local out, colours = { hide = {}, lines = {} }, TL.Colours(list)
    for n, c in ipairs(list) do
        local a, b, far = {}, {}, c.r + TL.EXTRA + TL.BESIDE
        for i, l in ipairs(c.a) do a[i] = pointsOf(l) end
        for i, l in ipairs(c.b) do b[i] = pointsOf(l) end
        local walked, cuts = c.nb, {}
        for i = 1, #(g and g.x or {}) do
            if g.x[i] and abs(g.x[i] - c.x) <= far and abs(g.y[i] - c.y) <= far then
                for _, j in ipairs(g.adj[i] or {}) do
                    local at = i < j and i * 8192 + j
                    if at and g.x[j] and not out.hide[at] then
                        local ax, ay, dx, dy = g.x[i], g.y[i], g.x[j] - g.x[i], g.y[j] - g.y[i]
                        local parts, on, first, last = max(1, math.ceil(sqrt(dx * dx + dy * dy) / TL.PIECE)), 0, nil, nil
                        for k = 1, parts do
                            local p, q = (k - 1) / parts, k / parts
                            if TL.OfSecond(a, b, ax + dx * p, ay + dy * p, ax + dx * q, ay + dy * q) then
                                on, first, last = on + 1, first or p, q
                            end
                        end
                        -- (Most of a join, or a good piece of a long one: a corner that touches it is none of its.)
                        if on * TL.PIECE >= min(12, parts * TL.PIECE * 0.6) then
                            local w = min(g.w and g.w[i] or 1, g.w and g.w[j] or 1)
                            out.hide[at], walked = true, max(walked, w)
                            cuts[#cuts + 1] = { i, ax + dx * first, ay + dy * first, w }
                            cuts[#cuts + 1] = { j, ax + dx * last, ay + dy * last, w }
                        end
                    end
                end
                pause()
            end
            if i % 200 == 0 then pause() end
        end
        for _, q in ipairs(cuts) do
            local i, x, y, shown = q[1], q[2], q[3], false
            for _, j in ipairs(g.adj[i] or {}) do
                if not out.hide[min(i, j) * 8192 + max(i, j)] then shown = true end
            end
            -- (A point of the first way's as well: that's the crossing itself, where the two don't meet.)
            if shown and toLines(a, g.x[i], g.y[i]) > TL.BESIDE then
                local d, _, _, nx, ny = toLines(b, x, y)
                if dist(g.x[i], g.y[i], x, y) > 0.5 then out.lines[#out.lines + 1] = { g.x[i], g.y[i], x, y, q[4], colours[n], 0 } end
                if d > 0.5 and d <= TL.BESIDE + TL.PIECE then out.lines[#out.lines + 1] = { x, y, nx, ny, q[4], colours[n], 0 } end
            end
            pause()
        end
        for _, l in ipairs(b) do
            local long, at, pieces, instead = 0, 0, {}, false
            -- (Only in the place of something: a walk the network has forgotten would hang in the air.)
            for _, q in ipairs(cuts) do instead = instead or toLines({ l }, q[2], q[3]) <= TL.BESIDE + TL.PIECE end
            for i = 1, instead and #l - 3 or 0, 2 do long = long + dist(l[i], l[i + 1], l[i + 2], l[i + 3]) end
            for i = 1, instead and #l - 3 or 0, 2 do
                local ax, ay, bx, by = l[i], l[i + 1], l[i + 2], l[i + 3]
                local parts = max(1, math.ceil(dist(ax, ay, bx, by) / TL.PIECE))
                for k = 1, parts do
                    local x1, y1 = ax + (bx - ax) * (k - 1) / parts, ay + (by - ay) * (k - 1) / parts
                    local x2, y2 = ax + (bx - ax) * k / parts, ay + (by - ay) * k / parts
                    local mx, my = (x1 + x2) / 2, (y1 + y2) / 2
                    local d, adx, ady = toLines(a, mx, my)
                    local len = max(0.01, dist(x1, y1, x2, y2))
                    local across = abs((x2 - x1) * adx + (y2 - y1) * ady) / len < 0.85
                    at = at + len
                    if not (d < TL.BREAK and across) then
                        local shade = max(1, min(TL.SHADES, math.ceil(TL.SHADES * min(at, long - at) / TL.FADE)))
                        pieces[#pieces + 1] = { x1, y1, x2, y2, walked, colours[n], shade }
                    end
                end
            end
            addStraight(pieces, out.lines)
            pause()
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Kept: ns.db.nav.levels[continent] = { v = TL.RECIPE, seen, list = { crossing }, joined = { { x, y } }, at }
-------------------------------------------------------------------------------
TL.gen = 0          -- goes up when a list changes (the map's drawing)
TL.stats = { runs = 0 }
local job, driver
local clock, jobStart = debugprofilestop or function() return 0 end, 0

function TL.Of(cont)
    local all = ns.db and ns.db.nav and ns.db.nav.levels
    local c = all and (all[cont] or all[tostring(cont)])
    return c and c.v == TL.RECIPE and c or nil
end
function TL.List(cont) local c = TL.Of(cont); return c and c.list or nil end

local function pause()
    if job and coroutine.running() == job.co and clock() - jobStart >= (TL.share or TL.MS) then coroutine.yield() end
end

local function work(cont)
    local kept, tracks, texts = TL.Of(cont), {}, {}
    for i, t in ipairs(ns.db.nav.walks[cont].tracks) do tracks[i], texts[i] = { t = t.t, s = t.s }, t.s end   -- (a walk under way goes on in a string of its own)
    local points, seen = TL.New(tracks, kept and kept.seen)
    local only, near
    if points then only, near = TL.Spots(points) end
    pause()
    local ix = TL.Index(texts, near, pause)
    local found = TL.Find(ix, only, pause)
    local joined = {}
    for i, j in ipairs(kept and kept.joined or {}) do joined[i] = j end
    local list, gone = TL.Merge(kept and kept.list, found, only, joined, ix)
    return { v = TL.RECIPE, seen = seen, list = list, joined = joined, at = time() }, gone, points and #points
end

-- All at once (tests, tools).
function TL.BuildNow(cont)
    local c = work(cont)
    ns.db.nav.levels[cont] = c
    TL.gen = TL.gen + 1
    return c
end

-- Pure: is there enough new to look again? c: what's kept (nil: nothing); walked: points kept this session now and at the last look
function TL.Due(c, walked, atLast)
    if not c then return true end
    return walked - (atLast or 0) >= TL.AGAIN
end

function TL.Start()
    if job or not driver or (TL.failed or 0) >= 3 or ns.InFight() or ns.Paused() then return false end
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    local cont = p and p.cont
    local walks = cont and ns.db.nav.walks and ns.db.nav.walks[cont]
    if not (walks and walks.tracks and #walks.tracks > 0) then return false end
    TL.walked = TL.walked or {}
    local now = ns.walks.stats.kept
    -- (The first look of a session takes in what the last one walked after its own last look.)
    if TL.walked[cont] and not TL.Due(TL.Of(cont), now, TL.walked[cont]) then return false end
    TL.walked[cont] = now
    job = { co = coroutine.create(function() return work(cont) end), cont = cont, ms = 0, slices = 0, slowest = 0, t0 = GetTime() }
    driver:Show()
    return true
end

function TL.Slice()
    if not job then driver:Hide() return end
    if ns.InFight() then return end
    if ns.Paused() then driver:Hide() return end   -- (in a dungeon: goes on when you're out)
    jobStart, TL.share = clock(), ns.turns.Share(TL.MS)
    local ok, c, gone, new = coroutine.resume(job.co)
    local ms = clock() - jobStart
    job.ms, job.slices, job.slowest = job.ms + ms, job.slices + 1, max(job.slowest, ms)
    if not ok then
        TL.failed, TL.lastError = (TL.failed or 0) + 1, tostring(c)
        ns:Log("nav", "trail levels: not worked out: " .. TL.lastError)
        job = nil
    elseif coroutine.status(job.co) == "dead" then
        local j = job
        job = nil
        ns.db.nav.levels[j.cont] = c
        TL.gen = TL.gen + 1
        TL.stats.runs = TL.stats.runs + 1
        TL.stats.last = string.format("continent %s: %s looked at in %.0f ms over %d frames (%.0f s), the longest %.1f ms: %d crossing(s) believed apart%s",
            tostring(j.cont), new and (new .. " new point(s)") or "every walk", j.ms, j.slices, GetTime() - j.t0, j.slowest, #c.list,
            gone > 0 and string.format(", %d joined by a walk since", gone) or "")
        ns:Log("nav", "trail levels: " .. TL.stats.last)
    end
    if not job then driver:Hide() end
end

ns:Register("insidePause", "trail levels", { went = function() if driver and job then driver:Show() end end })
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.levels = saved.nav.levels or {}
    driver = CreateFrame("Frame")
    driver:Hide()
    ns.perf.SetOnUpdate(driver, ns.turns.Worker(function() return driver:IsShown() end,
        ns.perf.Wrap("trail levels", TL.Slice), { slack = 1 }))
    ns.perf.After(TL.FIRST, function()
        TL.Start()
        ns.perf.Every(TL.LOOK, "trail levels: anything new?", TL.Start, { calm = true, lite = true, outside = true })
    end)
end)

-------------------------------------------------------------------------------
-- The diagnostics ("trail levels")
-------------------------------------------------------------------------------
TL.SAY_NEAR, TL.SAY_MOST = 600, 12   -- yards round you; lines at most
function TL.Lines()
    local out = { "Flow trail levels: trails that cross on the map but not in the world (TrailLevels.lua); the map draws the second one in another colour" }
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    for cont in pairs(ns.db.nav.levels or {}) do
        local c = TL.Of(cont)
        if c then
            out[#out + 1] = string.format("  continent %s: %d believed apart, %d joined since by a walk", tostring(cont), #c.list, #(c.joined or {}))
            local near = {}
            for _, x in ipairs(c.list) do
                local d = p and p.cont == cont and dist(p.wx, p.wy, x.x, x.y) or huge
                near[#near + 1] = { x, d }
            end
            table.sort(near, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1].x < b[1].x end)
            for i, e in ipairs(near) do
                local x = e[1]
                if e[2] <= TL.SAY_NEAR and i <= TL.SAY_MOST then
                    out[#out + 1] = string.format("    %d,%d (%d yd from you), %s, %d%% sure: %s", floor(x.x), floor(x.y), floor(e[2]),
                        x.over and "one over the other" or "crossing", x.sure, x.why)
                end
            end
        end
    end
    if #out == 1 then out[2] = "  not worked out yet" end
    if TL.stats.last then out[#out + 1] = "  last: " .. TL.stats.last end
    if job then out[#out + 1] = string.format("  working on continent %s now (%.0f ms so far)", tostring(job.cont), job.ms) end
    if TL.lastError then out[#out + 1] = "  error: " .. TL.lastError end
    return out
end
