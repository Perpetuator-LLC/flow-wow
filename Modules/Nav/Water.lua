-------------------------------------------------------------------------------
-- Flow - Nav/Water.lua
-- Which of the ground you've walked is water, and what a swim costs you (26.53.225).
--
-- "There's 2 routes around this mountain. One I can go down and have to swim for half of it. The other one I can just run
-- around, and they're about the same. I presume with my mount, riding is going to be much faster than swimming."
--
-- The trail search went by the quickest each stretch was ever covered in. On 1 January that said little: of 13,000 timed
-- stretches, those walked nine times or more read 12 yards a second and up (84 of 100 yards), which nobody rode: points move
-- as trails are joined, and the shortest of many rough times wins. So now a way counts by what it takes you now:
--   * dry ground: its length, at the speed of your long walks (N.TripSpeed). Dearer only where covering it took longer than its
--     length on foot at the best of times (N.EdgeCost). An old time on foot says nothing against a road.
--   * water: its length at your swimming speed (WA.Speed), which is learned from your swims, Aquatic Form with them.
-- Both are averages. The moment you mount, or step into the water, changes nothing.
--
-- Where the water is: by place, in squares of WA.CELL yards, kept with the trails (ns.db.nav.graphs[cont].water), only those
-- that are water. Not by stretch: trails are thinned, joined, cleaned and renumbered, and the ground under them stays. It
-- serves the walks kept as walked (TrailWalk.lua) as well.
--   * A square you swim through is water. One you go through with ground under you (a bridge, walking on water) is dry from
--     then on. In the air, or dead, nothing is learned.
--   * Ways walked before 26.53.225 count as dry until they're swum again. Their times can't tell: a swim in Aquatic Form
--     is 7.1 yards a second and a run is 7.0; a plain swim, 4.7, reads like a walk with a stop in it.
-------------------------------------------------------------------------------

local _, ns = ...
local WA = {}
ns.water = WA
local N, A = ns.nav, ns.api

WA.CELL = 16          -- yards a square
WA.NEAR = 128         -- yards a square of the quick look-up "is there water about here?"
WA.REACH = 48         -- yards: no stretch of a trail reaches further than this
WA.SWUM, WA.DRY = 6, 4   -- yards swum in a square that make it water; yards on your feet that make it dry
WA.JUMP = 45          -- yards between two looks: a teleport
WA.SWIM = 4.722       -- yards a second: the game's usual swimming speed
WA.SLOWEST, WA.FASTEST = 3.5, 20   -- slower is paddling back, or a snare
WA.LONG, WA.FIRST, WA.KEEP = 40, 30, 1000   -- yards: a swim this long counts; counted before you've swum any; remembered
WA.LEAST, WA.MOST = 0.7, 4         -- a yard of water counts as this many on dry ground
WA.TELL = 50          -- yards of swimming still to come that the arrow's line says
WA.BAND = 24          -- yards either side of a way that are still that way

ns:PerCharacter("nav.swimSpeed")

local floor, ceil, sqrt, min, max = math.floor, math.ceil, math.sqrt, math.min, math.max
local function dist(ax, ay, bx, by) return sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end
local key = N.GridKey
local function square(x, y) return key(floor(x / WA.CELL), floor(y / WA.CELL)) end
WA.Square = square

-------------------------------------------------------------------------------
-- How fast you swim
-------------------------------------------------------------------------------

-- Pure: yards a second. t: { y, s } (yards swum, and the seconds) or nil
function WA.SpeedOf(t)
    local y, s = tonumber(t and t.y) or 0, tonumber(t and t.s) or 0
    if y <= 0 or s <= 0 then return WA.SWIM end
    return (WA.FIRST + y) / (WA.FIRST / WA.SWIM + s)
end
function WA.Speed() return WA.SpeedOf(ns.db and ns.db.nav and ns.db.nav.swimSpeed) end
-- Pure: a yard of water in yards of dry ground. trip, swim: yards a second
function WA.WeightOf(trip, swim) return max(WA.LEAST, min(WA.MOST, trip / swim)) end
function WA.Weight() return WA.WeightOf(N.TripSpeed(), WA.Speed()) end

-- Pure: one look, `secs` after the last. st: the swim so far; swims: you're in the water and out of a fight.
-- -> yards, seconds to learn, or nil
function WA.Swim(st, swims, speed, secs)
    if not swims then st.sy, st.ss = nil, nil return nil end
    if speed < WA.SLOWEST or speed > WA.FASTEST then return nil end
    local was = st.sy or 0
    st.sy, st.ss = was + speed * secs, (st.ss or 0) + secs
    if st.sy < WA.LONG then return nil end
    if was < WA.LONG then return st.sy, st.ss end
    return speed * secs, secs
end

-------------------------------------------------------------------------------
-- Where it is
-------------------------------------------------------------------------------

-- Pure: one look at where you are. st: kept between looks; swim: you're swimming. -> a square you've just left and what it
-- was ("water" or "dry"), or nil (not left yet, or only touched)
function WA.Look(st, cont, x, y, swim)
    local k = square(x, y)
    local d = st.cont == cont and st.x and dist(x, y, st.x, st.y) or nil
    if not d or d > WA.JUMP then st.cont, st.x, st.y, st.k, st.wet, st.dry = cont, x, y, k, 0, 0 return nil end
    st.x, st.y = x, y
    local left, what
    if k ~= st.k then
        d = d / 2   -- (half of it in each)
        if swim then st.wet = st.wet + d else st.dry = st.dry + d end
        left, what = st.k, st.dry >= WA.DRY and "dry" or st.wet >= WA.SWUM and "water" or nil
        st.k, st.wet, st.dry = k, 0, 0
    end
    if swim then st.wet = st.wet + d else st.dry = st.dry + d end
    if what then return left, what end
end

-- The quick look-up: the big squares with water in or near them. Made when it's first asked for.
local near = {}   -- [continent] = { cells = the saved table it's made from, big = { [square] = true } }
local function addNear(big, k)
    local cy = (k + N.CELL_ROW / 2) % N.CELL_ROW - N.CELL_ROW / 2
    local x, y = (k - cy) / N.CELL_ROW * WA.CELL, cy * WA.CELL
    for _, ax in ipairs({ x - WA.REACH, x + WA.CELL + WA.REACH }) do
        for _, ay in ipairs({ y - WA.REACH, y + WA.CELL + WA.REACH }) do big[key(floor(ax / WA.NEAR), floor(ay / WA.NEAR))] = true end
    end
end
-- What a search goes by: { cells, big, weight }, or nil where you've never swum (nothing more to ask then).
function WA.For(cont)
    local g = ns.db and ns.db.nav and ns.db.nav.graphs and ns.db.nav.graphs[cont]
    local cells = g and g.water
    if not cells or next(cells) == nil then return nil end
    local o = near[cont]
    if not o or o.cells ~= cells then
        o = { cells = cells, big = {} }
        for k in pairs(cells) do addNear(o.big, k) end
        near[cont] = o
    end
    o.weight = WA.Weight()
    return o
end
function WA.Learn(cont, k, what)
    local g = N._graph(cont)
    if what == "dry" then
        if g.water then g.water[k] = nil end
        return
    end
    g.water = g.water or {}
    if g.water[k] then return end
    g.water[k] = true
    local o = near[cont]
    if o and o.cells == g.water then addNear(o.big, k) end
end

-- Could a stretch that starts here be in the water?
function WA.Near(o, x, y) return o.big[key(floor(x / WA.NEAR), floor(y / WA.NEAR))] end
-- Pure: how much of a stretch of d yards is water, 0 to 1
function WA.Share(cells, ax, ay, bx, by, d)
    local n = max(1, ceil(d / WA.CELL))
    local wet = 0
    for i = 1, n do
        local u = (i - 0.5) / n
        if cells[square(ax + (bx - ax) * u, ay + (by - ay) * u)] then wet = wet + 1 end
    end
    return wet / n
end

-- For TrailWalk.lua: a stretch's yards, a swim counted as the dry ground you'd cover in that time. nil: no water known.
function WA.Weigher(cont)
    local o = WA.For(cont)
    if not o then return nil end
    local cells, more = o.cells, o.weight - 1
    return function(ax, ay, bx, by, d)
        if not WA.Near(o, ax, ay) then return d end
        return d * (1 + WA.Share(cells, ax, ay, bx, by, d) * more)
    end
end

-- From every look of the arrow's (twice a second as you move; Nav.lua's update). now: GetTime()
local st, last = {}, nil
function WA.Track(p, now)
    local secs = last and now - last or 0
    last = now
    local swim, speed = ns.going.Swimming(), ns.going.Speed() or 0
    if swim == nil or ns.going.Air() or (UnitIsDeadOrGhost and A.Safe(UnitIsDeadOrGhost("player"))) then st = {} return end
    if speed <= 0 then return end
    local k, what = WA.Look(st, p.cont, p.wx, p.wy, swim)
    if what then WA.Learn(p.cont, k, what) end
    if secs <= 0 or secs > 3 then return end
    local y, s = WA.Swim(st, swim and not ns.InFight(), speed, secs)
    if y then
        local t = N.TripAdd(ns.db.nav.swimSpeed, y, s)
        if t.y > WA.KEEP then t.s = t.s * WA.KEEP / t.y; t.y = WA.KEEP end
        ns.db.nav.swimSpeed = t
    end
end

-------------------------------------------------------------------------------
-- A way
-------------------------------------------------------------------------------

-- The yards still to swim from each point of a way to its end (nil: none). nodes: point numbers of network g
function WA.Ahead(cont, g, nodes)
    local o = WA.For(cont)
    if not o then return nil end
    local out, sum = {}, 0
    out[#nodes] = 0
    for i = #nodes - 1, 1, -1 do
        local a, b = nodes[i], nodes[i + 1]
        if WA.Near(o, g.x[a], g.y[a]) then
            local d = dist(g.x[a], g.y[a], g.x[b], g.y[b])
            sum = sum + d * WA.Share(o.cells, g.x[a], g.y[a], g.x[b], g.y[b], d)
        end
        out[i] = sum
    end
    return sum > 0 and out or nil
end
-- Pure: the arrow's words for the swimming still to come: ", a swim: 200 yd", or nothing for a ford
function WA.Words(yards)
    if not yards or yards < WA.TELL then return "" end
    return string.format(", a swim: %d yd", floor(yards / 10 + 0.5) * 10)
end

-- The ground a way goes over, WA.BAND yards either side: { [square] = true }. xs, ys: its points
function WA.Band(xs, ys)
    local out, r = {}, ceil(WA.BAND / WA.CELL)
    local function put(x, y)
        local cx, cy = floor(x / WA.CELL), floor(y / WA.CELL)
        for i = cx - r, cx + r do for j = cy - r, cy + r do out[key(i, j)] = true end end
    end
    for i = 1, #xs do
        put(xs[i], ys[i])
        if xs[i + 1] then
            local n = ceil(dist(xs[i], ys[i], xs[i + 1], ys[i + 1]) / WA.CELL)
            for k = 1, n - 1 do put(xs[i] + (xs[i + 1] - xs[i]) * k / n, ys[i] + (ys[i + 1] - ys[i]) * k / n) end
        end
    end
    return out
end

-- (For the diagnostics.) The way from point s to t, and the next best: the best one when the ground of the first counts
-- three times. -> { nodes, yards, cost (yards at your usual speed), swim }, the next best or nil
WA.OTHER, WA.SAME = 3, 0.8   -- what the first way counts then; a way this much on the same ground isn't another
function WA.Ways(cont, s, t, rest)
    local g = N._graph(cont)
    local function of(nodes, yards, cost)
        local ahead = WA.Ahead(cont, g, nodes)
        return { nodes = nodes, yards = yards, cost = cost, swim = ahead and ahead[1] or 0 }
    end
    local nodes, yards, _, cost = N._astar(cont, s, t, rest)
    if not nodes then return nil end
    local first, xs, ys = of(nodes, yards, cost), {}, {}
    for i, n in ipairs(nodes) do xs[i], ys[i] = g.x[n], g.y[n] end
    local band = WA.Band(xs, ys)
    nodes, yards = N._astar(cont, s, t, rest, { cells = band, by = WA.OTHER })
    if not nodes then return first end
    local same = 0
    for i = 2, #nodes do
        local a, b = nodes[i - 1], nodes[i]
        if band[square(g.x[a], g.y[a])] and band[square(g.x[b], g.y[b])] then same = same + dist(g.x[a], g.y[a], g.x[b], g.y[b]) end
    end
    if same > yards * WA.SAME then return first end
    return first, of(nodes, yards, N.WayCost(cont, nodes))
end

-------------------------------------------------------------------------------
-- The diagnostics ("--- paths")
-------------------------------------------------------------------------------

-- How much of a continent's trails is water: "; water 260 of 190,400 yd", "" for none
function WA.NetWords(cont, g)
    local o = WA.For(cont)
    if not o then return "; no water known" end
    local wet, all = 0, 0
    for a, list in pairs(g.adj or {}) do
        local isNear = WA.Near(o, g.x[a], g.y[a])
        for _, b in ipairs(list) do
            if a < b and g.x[b] then
                local d = dist(g.x[a], g.y[a], g.x[b], g.y[b])
                all = all + d
                if isNear then wet = wet + d * WA.Share(o.cells, g.x[a], g.y[a], g.x[b], g.y[b], d) end
            end
        end
    end
    return string.format("; water %d of %d yd", wet, all)
end
local function say(name, w)
    return string.format("    %s: %d yd, %s, %s", name, w.yards, N.FormatSeconds(w.cost / N.TripSpeed()),
        w.swim >= 1 and string.format("%d yd of it a swim", w.swim) or "no swim Flow knows of")
end
function WA.Lines()
    local t = ns.db and ns.db.nav and ns.db.nav.swimSpeed
    local out = { string.format("  a way counts by the time it takes you: dry ground at %.1f yd a second, water at %.1f (%s): a yard of water is %.2f of dry ground",
        N.TripSpeed(), WA.Speed(), t and (tonumber(t.y) or 0) > 0 and string.format("your swims, the last %d yd", floor(t.y)) or "the game's usual, no long swim seen yet", WA.Weight()) }
    local p, c = N:PlayerPos(), N.current
    local pt = c and c.point
    if not (p and pt and pt.wx and pt.cont == p.cont) then
        out[2] = "  the step you're on: none on this continent"
        return out
    end
    out[2] = string.format("  the step you're on, %s: %d yd straight; the arrow goes %s (%s)", tostring(c.goal and c.goal.key), dist(p.wx, p.wy, pt.wx, pt.wy),
        tostring(N.how), tostring(N.howWhy))
    local s, sd = N.NearestPoint(p.cont, p.wx, p.wy, 150)
    local e, ed = N.NearestPoint(p.cont, pt.wx, pt.wy, 80)
    if not (s and e) then
        out[3] = s and "    no trail of yours within 80 yd of it" or "    no trail of yours within 150 yd of you"
        return out
    end
    out[3] = string.format("    your trails: one %d yd from you, one %d yd from it", sd, ed)
    local first, other = WA.Ways(p.cont, s, e, ns.diag.Rest)
    if not first then
        local m, g, best = N.noPath, N._graph(p.cont), nil
        for n in pairs(m and m.g == g and m.seen or {}) do
            local d = g.x[n] and dist(g.x[n], g.y[n], pt.wx, pt.wy)
            if d and (not best or d < best) then best = d end
        end
        out[#out + 1] = "    they don't join (or only up a drop)" .. (best and string.format(": from you they come within %d yd of it", best) or "")
        return out
    end
    out[#out + 1] = say("the best way", first)
    out[#out + 1] = other and say("the next best", other) or "    the next best: no other way of yours joins the two"
    return out
end

ns:Register("testAside", "water", { of = function() return ns.db.nav end, none = { "swimSpeed" } })
ns:Register("testAside", "the way you're on", { of = function() return N end, none = { "kept" } })
