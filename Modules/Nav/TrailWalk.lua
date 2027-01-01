-------------------------------------------------------------------------------
-- Flow - Nav/TrailWalk.lua
-- How far it is on the ground you've really walked, for every walk Flow weighs (26.53.25).
--
-- "Fly from Orgrimmar to Brackenwall Village" for Razorfen Downs, and is that right? "Verify by actual walking paths, not
-- straight lines." A walk between two zones was counted gate to gate in straight lines (Gates.lua G.Graph): Freewind Post to
-- Razorfen Downs 695 yd over the canyon's wall, where the ground you've walked is about 1,100, and Brackenwall Village to
-- it 1,711 where the road is about 2,350. So the flight was chosen on two numbers that were both wrong.
--
-- Now a leg of such a walk (to a gate, from one gate to the next, on from the last, and from the flight master you land
-- at) is the shortest way along your own walks, where they join its two ends:
--   * the ground: every walk kept as walked (Walks.lua) and the trail network (Nav.lua), as one net of points TW.SNAP
--     yards apart. Both, because the network is tidied and, once full, forgets what's walked least: the road from Camp
--     Taurajo south was gone from it. Indoors and outdoors are kept apart: the cave under a plateau isn't the plateau.
--   * drops (Drops.lua): never up a cliff, unless you've walked up that very stretch; so there and back can differ.
--   * "trail": both ends near a trail. "part": one end is off it, by up to TW.PART yards and half the straight line: that
--     gap straight, the rest along the trail. Neither: the straight line, as before.
--   * water you've swum (Water.lua, 26.53.225) counts as the dry ground you'd cover in the time the swim takes you.
--   * a winding questing trail doesn't make a walk absurd: TW.Bound.
--
-- A way learned at a spot where the map only flips is no way between two zones: on the plateau above Razorfen Downs the
-- map says Thousand Needles, and Flow had learned a "way" there, 197 yd from the real one. TW.Aside sets such a gate aside
-- (never deleted, and judged afresh each time): see there.
--
-- What it costs: nothing when a walk is asked for (a look-up). The net and the walks from every gate and flight master are
-- worked out a few seconds after login, TW.MS milliseconds a frame, never in a fight, and again after you've walked
-- TW.AGAIN_POINTS more (at most every TW.AGAIN_SECS) or learned a gate or flight path. Until it's ready, and while a new one
-- is worked out, the numbers are what they were.
-------------------------------------------------------------------------------

local _, ns = ...
local TW = {}
ns.trailWalk = TW

TW.SNAP = 8            -- yards: walked points this close are one spot
TW.NEAR = 80           -- yards from a spot to a trail that still counts as standing on it
TW.HUB_NEAR = 60       -- the same for a gate or a flight master
TW.PART = 500          -- yards: the longest gap to a trail walked in a straight line (and at most half the whole)
TW.WIND, TW.WIND_ADD = 1.5, 500   -- a trail counts for at most this many times the straight line, and these yards (28 Dec: of 105 walks
                                 -- between gates and flight masters, the ones by road are up to 1.5 times the line, short ones up to 1.9;
                                 -- only wanderings, round Dalaran and through Arathi, are longer: 3 to 7 times)
TW.BACK = 400          -- yards: what a gate that only leads back must be hiding before it's set aside
TW.BY = 500            -- yards: and the gate it leads back by is no further from it than this
TW.SAME_WAY = 30       -- yards: a way by another gate is "the same way" when it's no longer than this
TW.SAME = 15           -- yards: there and back differ by no more than this: one number is kept for both
TW.ANCHOR = 32         -- yards a square: one point of the net kept in each, to look a spot up by
TW.MS = 2.5            -- milliseconds a frame
TW.FIRST = 7           -- seconds after login
TW.LOOK = 20           -- seconds between looks at whether it's to be worked out again
TW.AGAIN_SECS, TW.AGAIN_POINTS = 600, 300
TW.SWIM_OFF = 0.2      -- how far what a swim counts for may drift before it's worked out again (a mount, Aquatic Form)

local floor, sqrt, min, max = math.floor, math.sqrt, math.min, math.max
local function dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return sqrt(dx * dx + dy * dy)
end
local function nothing() end

-- What's worked out: [continent] = TW.Work's answer. A new table each time one is added, so whoever keeps a number worked
-- out with it (Gates.lua) can see that it's another.
TW.built = {}

-------------------------------------------------------------------------------
-- Pure: the net
-------------------------------------------------------------------------------

local KEY = 65536
local function cellKey(cx, cy, indoor) return (cx * 100003 + cy) * 2 + (indoor and 1 or 0) end

-- Pure: walks and a trail network as one net. tracks: { "x,y:..." } (Walks.lua) or { { { x, y, indoor }, ... } };
--   net: { x, y, adj, indoor } or nil; allowed(ax, ay, bx, by, climbed): Drops.lua's, or nil; weigh(ax, ay, bx, by, yards) ->
--   what they count as: Water.lua's, or nil
-- -> { x, y, n, out = { [i] = { j, yards, ... } }, inn = the same the other way round, piece = { [i] = number } }
function TW.Net(tracks, net, allowed, snap, pause, weigh)
    snap, pause = snap or TW.SNAP, pause or nothing
    local X, Y, cells, n = {}, {}, {}, 0
    local function node(x, y, indoor)
        local cx, cy = floor(x / snap), floor(y / snap)
        local own = cellKey(cx, cy, indoor)
        local at = cells[own]
        if at then return at end
        -- (A square holds one point; a point just over its edge is that point too.)
        local best, bestD
        for i = cx - 1, cx + 1 do
            for j = cy - 1, cy + 1 do
                local o = cells[cellKey(i, j, indoor)]
                if o then
                    local d = dist(x, y, X[o], Y[o])
                    if d <= snap and (not bestD or d < bestD) then best, bestD = o, d end
                end
            end
        end
        if best then return best end
        n = n + 1
        X[n], Y[n], cells[own] = x, y, n
        return n
    end
    local nb, walked = {}, {}   -- joins, and which way each was walked
    local function join(a, b, went)
        if a == b then return end
        local ab, ba = a * KEY + b, b * KEY + a
        if walked[ab] == nil then
            walked[ab], walked[ba] = false, false
            nb[a], nb[b] = nb[a] or {}, nb[b] or {}
            nb[a][#nb[a] + 1] = b
            nb[b][#nb[b] + 1] = a
        end
        if went then walked[ab] = true end
    end
    local read, read_ = ns.walks and ns.walks.Read, 0
    for _, t in ipairs(tracks or {}) do
        local prev
        local function step(x, y, indoor)
            local here = node(x, y, indoor)
            if prev then join(prev, here, true) end
            prev = here
            read_ = read_ + 1
            if read_ % 25 == 0 then pause() end   -- (26.53.66: an hour's walk is one track)
        end
        if type(t) == "table" then for _, q in ipairs(t) do step(q[1], q[2], q[3]) end elseif read then read(t, step) end
        pause()
    end
    if net and net.x and net.adj then
        local mine = {}
        for i = 1, #net.x do
            mine[i] = node(net.x[i], net.y[i], net.indoor and net.indoor[i])
            if i % 25 == 0 then pause() end
        end
        for i = 1, #mine do   -- (points walked since the first look have no name here)
            for _, j in ipairs(net.adj[i] or {}) do if mine[j] then join(mine[i], mine[j], false) end end
            if i % 25 == 0 then pause() end
        end
    end
    local out, inn, piece, pieces = {}, {}, {}, 0
    for i = 1, n do out[i], inn[i] = {}, {} end
    for i = 1, n do
        local o = out[i]
        for k, j in ipairs(nb[i] or {}) do
            if k % 2 == 0 then pause() end
            if not allowed or allowed(X[i], Y[i], X[j], Y[j], walked[i * KEY + j]) then
                local d = dist(X[i], Y[i], X[j], Y[j])
                if weigh then d = weigh(X[i], Y[i], X[j], Y[j], d) end
                o[#o + 1], o[#o + 2] = j, d
                local r = inn[j]
                r[#r + 1], r[#r + 2] = i, d
            end
        end
        if i % 10 == 0 then pause() end
    end
    local stack, taken = {}, 0
    for i = 1, n do
        if not piece[i] then
            pieces = pieces + 1
            piece[i], stack[1] = pieces, i
            local top = 1
            while top > 0 do
                local a = stack[top]
                top = top - 1
                taken = taken + 1
                if taken % 50 == 0 then pause() end
                for _, b in ipairs(nb[a] or {}) do
                    if not piece[b] then piece[b] = pieces; top = top + 1; stack[top] = b end
                end
            end
        end
        if i % 25 == 0 then pause() end
    end
    return { x = X, y = Y, n = n, out = out, inn = inn, piece = piece, pieces = pieces }
end

-- Pure: the shortest yards along the net from some points (from: { [i] = yards already walked }) to all they reach.
--   links: net.out, or net.inn for the yards TO those points.
function TW.Spread(links, from, pause)
    pause = pause or nothing
    local best, heapN, heapD, size = {}, {}, {}, 0
    local function push(i, d)
        size = size + 1
        local at = size
        while at > 1 do
            local up = floor(at / 2)
            if heapD[up] <= d then break end
            heapN[at], heapD[at] = heapN[up], heapD[up]
            at = up
        end
        heapN[at], heapD[at] = i, d
    end
    for i, d in pairs(from) do best[i] = d; push(i, d) end
    local popped = 0
    while size > 0 do
        local i, d = heapN[1], heapD[1]
        local ln, ld = heapN[size], heapD[size]
        size = size - 1
        if size > 0 then
            local at = 1
            while true do
                local c = at * 2
                if c > size then break end
                if c < size and heapD[c + 1] < heapD[c] then c = c + 1 end
                if heapD[c] >= ld then break end
                heapN[at], heapD[at] = heapN[c], heapD[c]
                at = c
            end
            heapN[at], heapD[at] = ln, ld
        end
        if d <= best[i] then
            local l = links[i]
            for k = 1, #l, 2 do
                local j, nd = l[k], d + l[k + 1]
                local was = best[j]
                if not was or nd < was then best[j] = nd; push(j, nd) end
            end
        end
        popped = popped + 1
        if popped % 25 == 0 then pause() end
    end
    return best
end

-------------------------------------------------------------------------------
-- Pure: the walks from every gate and flight master
-------------------------------------------------------------------------------

-- A gate's or flight master's name here: its spot in whole yards.
function TW.HubKey(wx, wy) return floor(wx + 0.5) * 100003 + floor(wy + 0.5) end

-- hubs: { { wx, wy, a, b (a gate: its two zones), zone (a flight master: the zone it's in, or nil) } }
-- -> { hubs = { [key] = hub }, x, y, piece (the points kept to look a spot up by), cells,
--      to = { [key] = { [point] = yards from it to the hub } }, from = the other way round where that differs (false: no
--      way), aside = TW.Aside's, n }
function TW.Work(net, hubs, pause)
    pause = pause or nothing
    local w = { hubs = {}, x = {}, y = {}, piece = {}, cells = {}, to = {}, from = {}, n = net.n, pieces = net.pieces, near = {}, nearN = 0 }
    -- One point a square, for each piece of net in it.
    local at, squares, count = {}, {}, 0
    for i = 1, net.n do
        local k = cellKey(floor(net.x[i] / TW.ANCHOR), floor(net.y[i] / TW.ANCHOR))
        local here, new = squares[k], true
        if here then for _, a in ipairs(here) do if w.piece[a] == net.piece[i] then new = false end end end
        if new then
            count = count + 1
            at[count], w.x[count], w.y[count], w.piece[count] = i, net.x[i], net.y[i], net.piece[i]
            if here then here[#here + 1] = count else squares[k] = { count } end
            local c = cellKey(floor(net.x[i] / TW.NEAR), floor(net.y[i] / TW.NEAR))
            w.cells[c] = w.cells[c] or {}
            table.insert(w.cells[c], count)
        end
        if i % 25 == 0 then pause() end
    end
    w.points = count
    local list = {}
    for _, h in ipairs(hubs) do
        local k = TW.HubKey(h.wx, h.wy)
        local o = w.hubs[k]
        if not o then
            o = { wx = h.wx, wy = h.wy, key = k }
            w.hubs[k], list[#list + 1] = o, o
        end
        if h.a then o.a, o.b = h.a, h.b else o.flight, o.zone = true, h.zone end
    end
    -- Where each stands on each piece of net: its nearest point there, and how far off it is.
    for _, o in ipairs(list) do
        local node, gap = {}, {}
        for i = 1, net.n do
            local dx, dy = net.x[i] - o.wx, net.y[i] - o.wy
            if dx < TW.PART and dx > -TW.PART and dy < TW.PART and dy > -TW.PART then
                local d, p = sqrt(dx * dx + dy * dy), net.piece[i]
                if d <= TW.PART and (not gap[p] or d < gap[p]) then node[p], gap[p] = i, d end
            end
            if i % 25 == 0 then pause() end
        end
        o.node, o.gap = node, gap
    end
    for _, o in ipairs(list) do
        local start = {}
        for p, i in pairs(o.node) do start[i] = o.gap[p] end
        local to, mine = TW.Spread(net.inn, start, pause), {}
        for a = 1, count do
            local d = to[at[a]]
            if d then mine[a] = floor(d + 0.5) end
            if a % 25 == 0 then pause() end
        end
        w.to[o.key] = mine
        -- The other way round it's nearly always the same yards: only what a drop makes different is kept (false: no way).
        local from, other = TW.Spread(net.out, start, pause), {}
        for a = 1, count do
            local d = from[at[a]]
            d = d and floor(d + 0.5) or false
            local was = mine[a] or false
            if d ~= was and not (d and was and d - was <= TW.SAME and was - d <= TW.SAME) then other[a] = d end
            if a % 25 == 0 then pause() end
        end
        w.from[o.key] = other
        o.reach = {}   -- (and to every other gate and flight master, both of them on a trail)
        for _, q in ipairs(list) do
            for p, i in pairs(q.node) do
                local d = q ~= o and q.gap[p] <= TW.HUB_NEAR and o.gap[p] and o.gap[p] <= TW.HUB_NEAR and from[i]
                if d and (not o.reach[q.key] or d + q.gap[p] < o.reach[q.key]) then o.reach[q.key] = d + q.gap[p] end
            end
        end
        pause()
    end
    w.aside = TW.Aside(list, nil, pause)
    for _, o in ipairs(list) do o.node, o.reach = nil, nil end
    return w
end

-- Pure: which gates are no way between their two zones: { [key] = { [zone] = { by = key, extra = yards } } }.
-- "Is it indoors?" can't tell: a real tunnel is a cave with the map changing in it, and the false way that started this was
-- under open sky. What tells them apart is where the trails lead. A real way (a pass, a road, a tunnel) has the zone on its
-- far side: your trails go on from it to that zone's other gates and flight masters. Where the map only flipped (in a cave,
-- on a plateau), the "zone" is a patch with no way out but back: every trail from there to a place in that zone goes by
-- another gate of the zone you came from (back by the real way in, or round through a third zone). Such a gate is set aside
-- for that zone when the shortest of those ways is TW.BACK yards longer than the straight line it was counted as, and the
-- gate it leads back by is within TW.BY yards. So:
--   * no trail from it to any place in the zone: not known, and it counts as before;
--   * a second road into the zone, that you've only gone a little way along: its trails lead back too, but the first road is
--     far from it (two north of Tarren Mill, 950 yd from the way by Dalaran), so it stays: no gate goes on a doubt;
--   * two gates a few yards apart on one road: the way by the other one is no detour, so both stay;
--   * of two that point at each other one stays; the worst is judged first;
--   * a city's gates have rules of their own (Gates.lua) and aren't judged.
-- Set aside: a leg on that side counts along your trails whatever they come to; with none, as the straight line and the
-- detour (TW.AsideYards). So no place is lost if it's wrong, and once you walk on from it into the zone it counts again.
function TW.Aside(list, walled, pause)
    pause = pause or nothing
    walled = walled or function(r) return ns.gates and ns.gates.Walled and ns.gates.Walled(r) end
    local found = {}
    for _, g in ipairs(list) do
        if g.a and g.reach and not walled(g.a) and not walled(g.b) then
            for _, zone in ipairs({ g.a, g.b }) do
                local other = zone == g.a and g.b or g.a
                local least, by, open = nil, {}, false
                for _, x in ipairs(list) do
                    local inZone = x ~= g and (x.zone == zone or (x.a and (x.a == zone or x.b == zone) and x.a ~= other and x.b ~= other))
                    local d = inZone and g.reach[x.key]
                    if d then
                        pause()
                        local back, backD
                        for _, h in ipairs(list) do
                            if h ~= g and h ~= x and h.a and (h.a == other or h.b == other) then
                                local u, v, off = g.reach[h.key], h.reach[x.key], dist(g.wx, g.wy, h.wx, h.wy)
                                if u and v and u + v <= d + TW.SAME_WAY and off <= TW.BY and (not back or off < backD) then back, backD = h, off end
                            end
                        end
                        if not back then open = true break end
                        by[back] = true
                        local extra = d - dist(g.wx, g.wy, x.wx, x.wy)
                        if not least or extra < least then least = extra end
                    end
                end
                if least and not open and least > TW.BACK then found[#found + 1] = { g = g, zone = zone, by = by, extra = least } end
            end
        end
    end
    table.sort(found, function(p, q) if p.extra ~= q.extra then return p.extra > q.extra end return p.g.key < q.g.key end)
    local aside = {}
    for _, f in ipairs(found) do
        local by
        for _, h in ipairs(list) do
            local out = aside[h.key]
            if f.by[h] and not by and not (out and out[f.zone]) then by = h end
        end
        if by then
            aside[f.g.key] = aside[f.g.key] or {}
            aside[f.g.key][f.zone] = { by = by.key, extra = floor(f.extra) }
        end
    end
    return aside
end

-------------------------------------------------------------------------------
-- Pure: one leg
-------------------------------------------------------------------------------

-- What a trail counts for, beside the straight line: never less, and never more than TW.WIND times it and TW.WIND_ADD
-- yards. You wander as you quest, and where the only trail between two spots goes by every camp of a zone, the way you'd
-- take is shorter than that and nobody knows how much. Real detours (down a mesa, round a canyon) fit under it. It's a limit, not a switch: a trail a yard longer never brings the straight line back.
function TW.Bound(yards, straight)
    return max(straight, min(yards, straight * TW.WIND + TW.WIND_ADD))
end

-- Pure: a leg from a gate that's set aside, with no trail to go by: the straight line and the way round, which is all it
-- hides at most, and no more than the line again (a spot in the patch itself, just past the gate, is near).
function TW.AsideYards(straight, extra) return straight + min(straight, extra or 0) end

-- The points near a spot: { point, yards off, ... }, the nearest first: all within TW.NEAR, and further off the nearest of
-- each other piece of net, to TW.PART. Kept by spot (in whole yards).
TW.NEAR_KEEP = 500
local function near(w, x, y)
    local k = TW.HubKey(x, y)
    local got = w.near[k]
    if got then return got end
    local found, piece, reach = {}, {}, math.ceil(TW.PART / TW.NEAR)
    local cx, cy = floor(x / TW.NEAR), floor(y / TW.NEAR)
    for i = cx - reach, cx + reach do
        for j = cy - reach, cy + reach do
            for _, a in ipairs(w.cells[cellKey(i, j)] or {}) do
                local d = dist(x, y, w.x[a], w.y[a])
                if d <= TW.NEAR then
                    found[#found + 1] = { a, d }
                elseif d <= TW.PART then
                    local p = w.piece[a]
                    if not piece[p] or d < piece[p][2] then piece[p] = { a, d } end
                end
            end
        end
    end
    for _, e in pairs(piece) do found[#found + 1] = e end
    table.sort(found, function(p, q) if p[2] ~= q[2] then return p[2] < q[2] end return p[1] < q[1] end)
    local flat = {}
    for i, e in ipairs(found) do flat[i * 2 - 1], flat[i * 2] = e[1], e[2] end
    if w.nearN >= TW.NEAR_KEEP then w.near, w.nearN = {}, 0 end
    w.near[k], w.nearN = flat, w.nearN + 1
    return flat
end

-- From a spot to a hub (or from the hub to it: back = true) -> yards, "trail" | "part"; nil when no trail helps.
local function toHub(w, hub, x, y, straight, back)
    local to, from = w.to[hub.key], back and w.from[hub.key] or nil
    if not to then return nil end
    local best, on, onOff
    local pts = near(w, x, y)
    for i = 1, #pts, 2 do
        local a, off1 = pts[i], pts[i + 1]
        if on and off1 > onOff + TW.ANCHOR then break end
        local d = from and from[a]
        if d == nil then d = to[a] end
        if d then
            local off = hub.gap[w.piece[a]] or 0
            -- (The nearest point that leads there says which trail you're on; one a square further may be the way you're going.)
            if off1 <= TW.NEAR and off <= TW.HUB_NEAR then
                if not on then on, onOff = d + off1, off1 elseif d + off1 < on then on = d + off1 end
            end
            if off1 + off <= min(TW.PART, straight / 2) and (not best or d + off1 < best) then best = d + off1 end
        end
    end
    if on then return max(straight, on), "trail" end
    if best then return max(straight, best), "part" end
    return nil
end

-- Pure: one leg on foot, between two spots of which at least one is a gate or a flight master w knows.
-- -> yards along your trails, "trail" (all of it) or "part"; nil: no trail joins them (the straight line, as ever)
function TW.LegOf(w, ax, ay, bx, by, straight)
    if not w then return nil end
    local yards, kind
    local hub = w.hubs[TW.HubKey(bx, by)]
    if hub then yards, kind = toHub(w, hub, ax, ay, straight, false) end
    if kind ~= "trail" then
        local hub2 = w.hubs[TW.HubKey(ax, ay)]
        if hub2 then
            local y2, k2 = toHub(w, hub2, bx, by, straight, true)
            if y2 and (k2 == "trail" or not yards or y2 < yards) then yards, kind = y2, k2 end
        end
    end
    return yards, kind
end

-- What's worked out for a continent, or nil: then it's worked out next (TW.Due), for a trip across the sea.
function TW.Of(cont)
    local w = TW.built[cont]
    if not w and cont ~= nil then TW.wanted = TW.wanted or {}; TW.wanted[cont] = true end
    return w
end

-- (Two spots in one zone are a straight line apart, as ever: only the gates' and flight masters' walks are known. But where a
-- flight lands is one of those, and "fly to Camp Taurajo, then walk" was 2,395 yd over the hills beside flights whose walk
-- was measured.) -> yards, kind; nil: neither spot is a flight point, or no trail
function TW.FromLanding(a, b, straight)
    local w = TW.built[a.cont]
    if not w then return nil end
    local function lands(s)
        local h = w.hubs[TW.HubKey(s.wx, s.wy)]
        return h and h.flight
    end
    if not (lands(a) or lands(b)) then return nil end
    local yards, kind = TW.LegOf(w, a.wx, a.wy, b.wx, b.wy, straight)
    if not yards then return nil end
    return TW.Bound(yards, straight), kind
end

-------------------------------------------------------------------------------
-- Working it out, a little a frame
-------------------------------------------------------------------------------

TW.stats = { runs = 0, slices = 0, slowest = 0 }
local job          -- { co, cont, ms, slices, t0, points }
local jobStart     -- when this slice began
local clock = debugprofilestop or function() return 0 end
TW.ROW = "walked ways (a little a frame, now and then)"
TW.stage = nil     -- what this slice ended in, a part of its row (26.53.143: a slice of 64 ms, and nothing said of what)

local function pause()
    if job and job.co and coroutine.running() == job.co and clock() - jobStart >= (TW.share or TW.MS) then coroutine.yield() end
end

local function hubsOf(cont)
    local list, G = {}, ns.gates
    for _, g in ipairs(G.All()) do
        if g.cont == cont then list[#list + 1] = { wx = g.wx, wy = g.wy, a = g.a, b = g.b } end
    end
    local near1 = list[1] and list[1].a   -- (a zone of this continent, for the game to look on)
    for _, f in pairs(ns.db.flights or {}) do
        if type(f) == "table" and f.wx and f.cont == cont then
            local map = near1 and G.MapOf({ cont = cont, wx = f.wx, wy = f.wy }, near1) or nil
            list[#list + 1] = { wx = f.wx, wy = f.wy, zone = map and G.Region(map) or nil }
        end
    end
    return list
end
-- What the last one was worked out from: how many gates and flight points, and how many points walked.
local function madeOf(cont)
    local gates, flights = 0, 0
    for _, g in ipairs(ns.gates.All()) do if g.cont == cont then gates = gates + 1 end end
    for _, f in pairs(ns.db.flights or {}) do if type(f) == "table" and f.cont == cont then flights = flights + 1 end end
    local c = ns.db.nav.walks and ns.db.nav.walks[cont]
    return gates * 1000 + flights, (ns.walks and ns.walks.stats.kept or 0), c and #c.tracks or 0
end

local function work(cont)
    local c, net = ns.db.nav.walks and ns.db.nav.walks[cont], ns.db.nav.graphs and ns.db.nav.graphs[cont]
    local tracks = {}
    for i, t in ipairs(c and c.tracks or {}) do tracks[i] = t.s end   -- (a walk under way goes on in a string of its own)
    -- The network is read over several frames and a tidy puts other tables in its place: these stay as they are.
    local old = net and net.x and { x = net.x, y = net.y, adj = net.adj, indoor = net.indoor } or nil
    local allowed = ns.drops and ns.drops.EdgeTest and ns.drops.EdgeTest(cont) or nil
    TW.stage = "your trails made one network"
    local water = ns.water.For(cont) and ns.water.Weight() or nil
    local network = TW.Net(tracks, old, allowed, nil, pause, ns.water.Weigher(cont))
    TW.stage = "from each gate and flight master along them"
    local w = TW.Work(network, hubsOf(cont), pause)
    w.at, w.water = GetTime(), water
    w.hubsOf, w.kept = madeOf(cont)
    -- The ways between the zones, made ready with it, so the first question after it doesn't pay for them.
    TW.stage = "the ways between the zones"
    if ns.gates.Ready then w.ways = ns.gates.Ready(cont, w, pause) end
    return w
end

local function done(cont, w)
    local all = {}
    for k, v in pairs(TW.built) do all[k] = v end
    -- The first of this session: a flight chosen on straight lines in the seconds before isn't one to stay with (T.stays).
    if not all[cont] and ns.transit then ns.transit.stays, ns.transit.staysN = {}, 0 end
    all[cont] = w
    TW.built = all
    if TW.wanted then TW.wanted[cont] = nil end
    TW.stats.runs = TW.stats.runs + 1
    if ns.nav then ns.nav.planDirty = true end
end

-- All at once (tests, tools).
function TW.BuildNow(cont) done(cont, work(cont)) end

function TW.Busy() return job ~= nil end

-- Pure: is it to be worked out again? w: what there is (nil: nothing); hubs, kept: madeOf now.
-- water: what a yard of water counts for now (nil: none known).
function TW.Stale(w, hubs, kept, now, water)
    if not w then return true end
    if w.hubsOf ~= hubs then return true end
    if now - (w.at or 0) < TW.AGAIN_SECS then return false end
    if water and math.abs(water / (w.water or 1) - 1) > TW.SWIM_OFF then return true end
    return kept - (w.kept or 0) >= TW.AGAIN_POINTS
end

-- The continent to work on now, or nil: where you are first, then one that was asked about.
function TW.Due()
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    local here = p and p.cont
    if not (ns.db and ns.db.nav and ns.gates) then return nil end
    if here ~= nil and TW.Stale(TW.built[here], madeOf(here), (select(2, madeOf(here))), GetTime(), ns.water.For(here) and ns.water.Weight()) then return here end
    for cont in pairs(TW.wanted or {}) do
        local walks, graphs = ns.db.nav.walks, ns.db.nav.graphs
        if not TW.built[cont] and ((walks and walks[cont]) or (graphs and graphs[cont])) then return cont end
    end
    return nil
end

local driver
function TW.Slice()
    if not job then driver:Hide() return end
    if ns.InFight() then return end
    if ns.Paused() then driver:Hide() return end   -- (in a dungeon: goes on when you're out)
    jobStart, TW.share = clock(), ns.turns.Share(TW.MS)
    local ok, w = coroutine.resume(job.co)
    local ms = clock() - jobStart
    job.ms, job.slices = job.ms + ms, job.slices + 1
    ns.perf.AddPart(TW.ROW, TW.stage, ms)
    if ms > job.slowest then job.slowest, job.slowestIn = ms, TW.stage end
    if not ok then
        TW.lastError = tostring(w)
        ns:Log("nav", "walked ways: not worked out: " .. TW.lastError)
        ns.problems.Job(TW.ROW, w, job.co)
        TW.failed = (TW.failed or 0) + 1
        job = nil
    elseif coroutine.status(job.co) == "dead" then
        local cont, j = job.cont, job
        job = nil
        w.ms, w.slices, w.slowest, w.slowestIn, w.secs = j.ms, j.slices, j.slowest, j.slowestIn, GetTime() - j.t0
        done(cont, w)
        ns:Log("nav", string.format("walked ways: continent %s worked out in %.0f ms over %d frames (%.0f s), the longest %.1f ms (%s)",
            tostring(cont), w.ms, w.slices, w.secs, w.slowest, tostring(w.slowestIn)))
    end
    if not job then driver:Hide() end
end
function TW.Start()
    if job or (TW.failed or 0) >= 3 or ns.InFight() or ns.Paused() then return false end
    local cont = TW.Due()
    if cont == nil then return false end
    job = { co = coroutine.create(function() return work(cont) end), cont = cont, ms = 0, slices = 0, slowest = 0, t0 = GetTime() }
    driver:Show()
    return true
end

ns:Register("insidePause", "walked ways", { went = function() if driver and job then driver:Show() end end })
ns:OnLoad(function()
    driver = CreateFrame("Frame")
    driver:Hide()
    ns.perf.SetOnUpdate(driver, ns.turns.Worker(function() return driver:IsShown() end,
        ns.perf.Wrap(TW.ROW, TW.Slice), { slack = 1 }))
    ns.perf.After(TW.FIRST, function()
        TW.Start()
        ns.perf.Every(TW.LOOK, "walked ways: work them out again?", TW.Start, { calm = true, lite = true, outside = true })
    end)
end)

-- A self-test starts with none of your trails worked out: a made-up gate on a real continent would be measured by them.
ns:Register("testAside", "walked ways", { of = function() return TW end, empty = { "built" }, keep = { "wanted" } })

-------------------------------------------------------------------------------
-- The diagnostics (/flow gates says which are set aside)
-------------------------------------------------------------------------------
function TW.Lines()
    local G, out = ns.gates, {}
    for cont, w in pairs(TW.built) do
        local hubs, on = 0, 0
        for _, h in pairs(w.hubs) do
            hubs = hubs + 1
            for _, d in pairs(h.gap) do if d <= TW.HUB_NEAR then on = on + 1 break end end
        end
        out[#out + 1] = string.format("  continent %s: %d points of ground you've walked in %d pieces; %d of %d gates and flight masters on them%s", tostring(cont),
            w.n, w.pieces, on, hubs, w.ms and string.format("; worked out in %.0f ms over %d frames, the longest %.1f ms (%s)", w.ms, w.slices, w.slowest, tostring(w.slowestIn)) or "")
        for k, zones in pairs(w.aside) do
            local h = w.hubs[k]
            for zone, s in pairs(zones) do
                local by = w.hubs[s.by]
                out[#out + 1] = string.format("    set aside: %s <-> %s at %d, %d: from there your trails lead into %s only back by the way at %d, %d (%d yd round)",
                    G.Name(h.a), G.Name(h.b), h.wx, h.wy, G.Name(zone), by.wx, by.wy, s.extra)
            end
        end
    end
    if #out == 0 then out[1] = "  not worked out yet: walks between zones go gate to gate in straight lines" end
    if job then out[#out + 1] = string.format("  working on continent %s now (%.0f ms so far)", tostring(job.cont), job.ms) end
    if TW.lastError then out[#out + 1] = "  error: " .. TW.lastError end
    table.insert(out, 1, "Flow walked ways: walks between zones, along the ground you've walked (TrailWalk.lua)")
    return out
end
