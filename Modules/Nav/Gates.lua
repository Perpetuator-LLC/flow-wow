-- Gates: the ways between places you can't walk between in a straight line.
--
-- WoW gives add-ons no map of walkable ground and, on Forever, no heights.
-- Seen from above, a spot on top of Thunder Bluff and a spot at its foot are
-- a few yards apart; on foot they're a lift ride apart. Zones are the same
-- on a bigger scale: Mulgore and the Barrens touch along a mountain range
-- with one pass through it. A straight arrow walks you into the cliff.
--
-- What Flow does know is which MAP a spot is on (Thunder Bluff has its own),
-- and where you yourself crossed from one map to the next on foot. Those
-- crossings are gates:
--   * learned: each time you walk (or ride a lift) from one map into another
--     the spot is kept, per continent, for all your characters;
--   * registered, for ones worth shipping with Flow:
--       ns:Register("navGate", key, { cont, wx, wy, a = uiMapID, b = uiMapID })
--
-- A REGION is a zone, or a walled map:
--   ns:Register("walledMap", uiMapID, { why })
-- a city on a mesa or behind walls. Into a walled map there is never a
-- straight line: Flow goes by a gate when it knows one, and says so when it
-- doesn't yet. A gate into a walled map is only learned on the way IN (you
-- can leave a mesa by falling off it).
--
-- Who uses it:
--   the arrow (Nav.lua steer)   a step in another region: the trail you've
--                               walked there, else the nearest gate, then on
--   the planner (opts.walk)     the walk between two spots goes by the gate,
--                               so steps on the bluff are done together
--   the world map (N.LegVia)    the dotted path bends through the gate
--   walk or fly (Transit.lua),  (26.51.25) every walk is counted by one measure,
--   the hearthstone (Hearth),   G.Measure: through as many maps as lie between
--   the flight step             (G.Route, the shortest chain of ways), or the
--                               long way round when no chain joins them
--                               (26.53.25) each leg of that chain is as long as
--                               the ground you've walked, where it joins the
--                               leg's ends (TrailWalk.lua), else a straight line
--
-- Toward one travel graph (flights, rides, casts and the gates together): the
-- gates are already one here, G.Graph, a node per way crossed in one direction.
--
-- /flow gates lists what's known (also in the diagnostics).

local _, ns = ...
local G = {}
ns.gates = G

G.SAME = 60       -- a crossing this close to a known gate of the same two regions is that gate
G.MAX_STEP = 60   -- yards between two looks at where you are: more is a teleport, not a walk
G.MAX = 300       -- gates kept

local floor, sqrt, huge = math.floor, math.sqrt, math.huge
local function dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return sqrt(dx * dx + dy * dy)
end
local function between2(a, b) return dist(a.wx, a.wy, b.wx, b.wy) end

-- The capital cities, by the game's map numbers (Thunder Bluff's seen in
-- play: "your map: 1456"). Each is walled off from the zone around it.
-- zone: the one zone it stands in (0.35.494). A way on foot out of a city
-- leads into that zone and no other: one "between Thunder Bluff and the
-- Barrens" was learned at the inn, where a hearthstone landed.
ns:Register("walledMap", 1456, { why = "Thunder Bluff: on a mesa, lifts only", lift = true, zone = 1412 })
ns:Register("walledMap", 1454, { why = "Orgrimmar: behind walls, gates only", zone = 1411 })
ns:Register("walledMap", 1458, { why = "Undercity: underground, lifts and the sewers", zone = 1420 })
ns:Register("walledMap", 1453, { why = "Stormwind: behind walls, gates only", zone = 1429 })
ns:Register("walledMap", 1455, { why = "Ironforge: inside a mountain, gates only", zone = 1426 })
ns:Register("walledMap", 1457, { why = "Darnassus: on Teldrassil, a portal", zone = 1438 })

-------------------------------------------------------------------------------
-- Regions
-------------------------------------------------------------------------------

local regionOf = {}   -- [uiMapID] = region (a map number), or false (none: a continent, the world)

function G.Walled(region) return region ~= nil and ns:Get("walledMap", region) ~= nil end
-- Reached only by lift (`lift = true`): a way in is learned only from a ride.
function G.LiftOnly(region)
    local w = region ~= nil and ns:Get("walledMap", region)
    return (w and w.lift == true) or false
end

-- The region a map belongs to: itself when it's walled, else its zone. nil
-- for a continent or world map (nothing to say about those).
function G.Region(map)
    if not map then return nil end
    local r = regionOf[map]
    if r == nil then
        -- A walled map, or a map inside one (a cave under the city): that city.
        local m = map
        for _ = 1, 6 do
            if ns:Get("walledMap", m) then r = m break end
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
            if not (info and info.parentMapID and info.parentMapID ~= 0) then break end
            m = info.parentMapID
        end
        if not r then
            r = (ns.nav and ns.nav.ZoneOf and ns.nav.ZoneOf(map)) or map
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(r)
            local zoneType = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
            if info and (info.mapType or zoneType) < zoneType then r = false end
        end
        regionOf[map] = r or false
    end
    return r or nil
end

function G.Name(region)
    local info = region and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(region)
    return info and info.name or ("map " .. tostring(region))
end

-------------------------------------------------------------------------------
-- Pure parts (the tests pass their own lists in)
-------------------------------------------------------------------------------

-- Is a crossing from one region into another one to learn? Into a walled
-- place: yes. Out of one into the open on foot: no (you can leave a city by
-- jumping off its wall, which is no way in). A place only lifts reach
-- (liftOnly: either end is one): only when you rode a lift (rode), not when
-- the map flipped as you walked along its edge, and then in EITHER
-- direction: a lift goes both ways. (Until 0.35.184 riding down out of
-- Thunder Bluff taught nothing: a druid who flew in and rode the lift down
-- still had no way up.)
function G.Learnable(from, to, walledFrom, walledTo, liftOnly, rode)
    if not (from and to) or from == to then return false end
    if liftOnly then return rode == true end
    if walledFrom and not walledTo then return false end
    return true
end

-- Can there be a way on foot between these two regions at all? A walled
-- city touches only the zone it stands in (zoneOf(city) -> that zone, nil
-- for anything else), or another city (the tram). Pure.
function G.Sane(a, b, zoneOf)
    local za, zb = zoneOf(a), zoneOf(b)
    if za and za ~= b and not zb then return false end
    if zb and zb ~= a and not za then return false end
    return true
end
function G.ZoneOf(region)
    local w = region ~= nil and ns:Get("walledMap", region)
    return w and w.zone or nil
end

-- Is this crossing a new gate, or one already known (the same two regions,
-- within G.SAME yards)?
function G.IsNew(list, cont, wx, wy, a, b)
    for _, g in ipairs(list) do
        if g.cont == cont and ((g.a == a and g.b == b) or (g.a == b and g.b == a))
            and dist(g.wx, g.wy, wx, wy) < G.SAME then return false end
    end
    return true
end

-- The gates to pass from spot a (in region ra) to spot b (in rb), as
-- { points = { gate, ... }, yards, through = { region, ... } }: the shortest
-- chain of ways between maps Flow knows, however many maps lie between
-- (through: the ones passed on the way, in order). nil: none known.
--   between(r1, r2) -> gates between two regions (no longer needed: kept so
--   callers and tests stay as they were); touching(r) -> gates of one
-- (26.51.25) It went through at most one map in between. "It's telling me to go cook one Brilliant
-- Smallfish at Thunder Bluff ... it's showing me a route like I should run, through the mountains":
-- from Desolace, Mulgore is three maps away on foot (Stonetalon Mountains, the Barrens), so no way was
-- found and the walk counted as the straight line, 1,208 yd over the mountains, where the way Flow had
-- learned is about 8,000. Now the ways form a graph and the walk is its shortest path.
--
-- Pure. The crossings of one continent as a graph: each way crossed in one direction is a node
-- ("through this gate into that map"); from it you can walk, in a straight line inside the map you're
-- in, to any other gate of that map. All the shortest walks between nodes are worked out at once.
--   list: gates { cont, wx, wy, a, b } -> { nodes = { { g, into, from } }, D = { [i][j] = yards }, nx = { [i][j] = next } }
-- (26.53.25) leg(a, b, zone) -> yards, "trail" | "part" | nil: how far one leg inside a zone is (G.LegsOf: along your own
-- trails); without it the straight line. Then the graph is worked out twice: by any legs (D), and by the ones that are your
-- trails all the way (T), so a way you've walked whole isn't beaten by a straight line that only looks shorter (G.Chain).
local function allPairs(D, nx, n, pause)
    for k = 1, n do
        local Dk = D[k]
        for i = 1, n do
            local Di = D[i]
            local ik = Di[k]
            if ik < huge then
                local nxi = nx[i]
                for j = 1, n do
                    local d = ik + Dk[j]
                    if d < Di[j] then Di[j], nxi[j] = d, nxi[k] end
                end
            end
        end
        if pause then pause() end
    end
end
function G.Graph(list, leg, pause)
    local nodes = {}
    for _, g in ipairs(list or {}) do
        if g.a and g.b and g.a ~= g.b and g.wx then
            nodes[#nodes + 1] = { g = g, into = g.b, from = g.a }
            nodes[#nodes + 1] = { g = g, into = g.a, from = g.b }
        end
    end
    local n, D, nx = #nodes, {}, {}
    local T, nt, kinds = leg and {} or nil, leg and {} or nil, leg and {} or nil
    for i = 1, n do
        local row, nrow, s = {}, {}, nodes[i]
        local trow, tnrow, krow = {}, {}, {}
        for j = 1, n do
            local t = nodes[j]
            trow[j] = huge
            if i == j then row[j], nrow[j], trow[j], tnrow[j] = 0, j, 0, j
            elseif t.g ~= s.g and t.from == s.into then
                local d, kind
                if leg then d, kind = leg(s.g, t.g, s.into) end
                row[j], nrow[j], krow[j] = d or between2(s.g, t.g), j, kind
                if kind == "trail" then trow[j], tnrow[j] = d, j end
            else row[j] = huge end
        end
        D[i], nx[i] = row, nrow
        if leg then T[i], nt[i], kinds[i] = trow, tnrow, krow end
        if pause then pause() end
    end
    allPairs(D, nx, n, pause)
    if leg then allPairs(T, nt, n, pause) end
    return { nodes = nodes, D = D, nx = nx, T = T, nt = nt, kinds = kinds, leg = leg, ends = {}, endsN = 0 }
end

-- The ways out of (or into) the zone a spot is in, with how far each is: { node, yards, kind, ... }. Kept for the spot: the
-- route's order asks about each of its steps with every other. (back: from the gate to the spot.)
G.ENDS_KEEP = 2000
local function ends(graph, spot, zone, back)
    local TW = ns.trailWalk
    local key = graph.leg and TW and (TW.HubKey(spot.wx, spot.wy) * 2 + (back and 1 or 0))
    local kept = key and graph.ends[key]
    if kept and kept.zone == zone and kept.wx == spot.wx and kept.wy == spot.wy and kept.cont == spot.cont then return kept end
    local out = { zone = zone, wx = spot.wx, wy = spot.wy, cont = spot.cont }
    for i, s in ipairs(graph.nodes) do
        if (back and s.into == zone) or (not back and s.from == zone and s.g.cont == spot.cont) then
            local d, kind
            if graph.leg then
                if back then d, kind = graph.leg(s.g, spot, zone) else d, kind = graph.leg(spot, s.g, zone) end
            else d = between2(spot, s.g) end
            local n = #out
            out[n + 1], out[n + 2], out[n + 3] = i, d, kind or false
        end
    end
    if key then
        if graph.endsN >= G.ENDS_KEEP then graph.ends, graph.endsN = {}, 0 end
        graph.ends[key], graph.endsN = out, graph.endsN + 1
    end
    return out
end

-- The way through that's your trails all along is taken while it's no longer than this many times the shortest way by any
-- legs: a straight line is what a walk is at best, and real ground is seldom half as long again.
G.TRAIL_FIRST = 1.5
-- Pure: the shortest way through a graph (G.Graph) from spot a in region ra to spot b in rb.
-- -> { points, yards, through } or nil; (26.53.25) with trails also how = "trail" (all of it along your trails), "part"
-- (some of it) or "lines" (none), and first, last: the kind of its first and its last leg
function G.Chain(graph, a, b, ra, rb)
    if not (graph and a and b and a.wx and b.wx) or ra == rb then return nil end
    local nodes = graph.nodes
    local from, to = ends(graph, a, ra, false), ends(graph, b, rb, true)
    local function shortest(D, trails)
        local bestD, bs, bt
        for x = 1, #from, 3 do
            local toS, row = from[x + 1], D[from[x]]
            if toS < huge and (not trails or from[x + 2] == "trail") then
                for y = 1, #to, 3 do
                    local j = to[y]
                    if row[j] < huge and (not trails or to[y + 2] == "trail") then
                        local d = toS + row[j] + to[y + 1]
                        if d < huge and (not bestD or d < bestD) then bestD, bs, bt = d, x, y end
                    end
                end
            end
        end
        return bestD, bs, bt
    end
    local yards, x, y = shortest(graph.D)
    local nx = graph.nx
    if graph.T then
        local walked, wx, wy = shortest(graph.T, true)
        if walked and (not yards or walked <= yards * G.TRAIL_FIRST) then yards, x, y, nx = walked, wx, wy, graph.nt end
    end
    if not yards then return nil end
    local first, last = from[x + 2] or nil, to[y + 2] or nil
    local points, through, i, stop = {}, {}, from[x], to[y]
    local all, some = first == "trail" and last == "trail", (first or last) and true or false
    for _ = 1, #nodes do
        points[#points + 1] = nodes[i].g
        if i == stop then break end
        through[#through + 1] = nodes[i].into
        local on = nx[i][stop]
        local kind = graph.kinds and graph.kinds[i][on] or nil
        if kind ~= "trail" then all = false end
        if kind then some = true end
        i = on
    end
    local out = { points = points, yards = yards, through = through }
    if graph.leg then out.how, out.first, out.last = all and "trail" or some and "part" or "lines", first, last end
    return out
end

-- The gates of the maps joined to ra by the ways Flow knows, on one continent (touching(r) -> gates),
-- and a key for that set (its smallest region and its size). Pure.
function G.Component(ra, cont, touching)
    local seen, list, queue, inList, low = { [ra] = true }, {}, { ra }, {}, ra
    local qi = 1
    while queue[qi] do
        local r = queue[qi]
        qi = qi + 1
        for _, g in ipairs(touching(r) or {}) do
            if g.cont == cont and not inList[g] then
                inList[g] = true
                list[#list + 1] = g
                for _, o in ipairs({ g.a, g.b }) do
                    if o and not seen[o] then
                        seen[o] = true
                        queue[#queue + 1] = o
                        if o < low then low = o end
                    end
                end
            end
        end
    end
    return list, string.format("%s:%s:%d", tostring(cont), tostring(low), #list)
end

-- Each set of ways is made a graph once (G.Forget starts again; a stand-in touching, as the tests pass,
-- has its own).
local graphs = setmetatable({}, { __mode = "k" })
local waysOf   -- (below: the ways by your trails, or nil)
function G.Route(a, b, ra, rb, _, touching)
    if not (a and b and a.wx and b.wx and ra and rb) or ra == rb then return nil end
    local mine = waysOf(a.cont, touching) or graphs[touching]
    if not mine then mine = { comp = {} }; graphs[touching] = mine end
    -- (Which gates join ra is kept too: the arrow and the walk-or-fly choice ask several times a second.)
    local ck = tostring(a.cont) .. ":" .. tostring(ra)
    local comp = mine.comp[ck]
    if not comp then
        local list, key = G.Component(ra, a.cont, touching)
        comp = { list = list, key = key }
        mine.comp[ck] = comp
    end
    if #comp.list == 0 then return nil end
    local graph = mine[comp.key]
    if not graph then graph = G.Graph(comp.list, mine.leg); mine[comp.key] = graph end
    return G.Chain(graph, a, b, ra, rb)
end

-- A walled place with no whole way known: at least its own nearest gate
-- (out of it, or into it), then straight on. nil: it has no gate yet.
function G.Partial(a, b, walled, touching)
    local best, bestD
    for _, g in ipairs(touching(walled) or {}) do
        if g.cont == a.cont then
            local d = between2(a, g) + between2(g, b)
            if not bestD or d < bestD then best, bestD = g, d end
        end
    end
    return best and { points = { best }, yards = bestD, partial = true } or nil
end

-------------------------------------------------------------------------------
-- The gates Flow knows
-------------------------------------------------------------------------------

local function store()
    ns.db.nav.gates = ns.db.nav.gates or {}
    return ns.db.nav.gates
end

local index   -- { by = { [pair key] = { gates } }, touching = { [region] = { gates } }, n }
local function pairKey(a, b)
    if a > b then a, b = b, a end
    return a * 100000 + b
end
local function build()
    index = { by = {}, touching = {}, n = 0, all = {} }
    -- (0.35.494) Ways that can't be: forgotten, and said in the log.
    local list = store()
    for i = #list, 1, -1 do
        local g = list[i]
        local a, b = G.Region(g.a), G.Region(g.b)
        if a and b and a ~= b and not G.Sane(a, b, G.ZoneOf) then
            table.remove(list, i)
            ns:Log("nav", string.format("forgot the way between %s and %s at %d, %d: a city only opens into its own zone (a hearthstone or a flight landed there)",
                G.Name(a), G.Name(b), g.wx or 0, g.wy or 0))
        end
    end
    local function add(g)
        local a, b = G.Region(g.a), G.Region(g.b)
        if not (g.cont and g.wx and g.wy and a and b) or a == b then return end
        local e = { cont = g.cont, wx = g.wx, wy = g.wy, a = a, b = b }
        local k = pairKey(a, b)
        index.by[k] = index.by[k] or {}
        table.insert(index.by[k], e)
        for _, r in ipairs({ a, b }) do
            index.touching[r] = index.touching[r] or {}
            table.insert(index.touching[r], e)
        end
        index.n = index.n + 1
        index.all[index.n] = e
    end
    for _, g in ipairs(store()) do add(g) end
    for _, g in ns:Each("navGate") do add(g) end
end
function G.Between(a, b)
    if not index then build() end
    return index.by[pairKey(a, b)]
end
function G.Touching(r)
    if not index then build() end
    return index.touching[r]
end
function G.Count()
    if not index then build() end
    return index.n
end
function G.All()   -- every gate, its two sides as regions
    if not index then build() end
    return index.all
end

-- (26.53.25) How long a leg is by the ground you've walked (TrailWalk.lua). w: what was worked out for its continent.
-- -> leg(a, b, zone) -> yards, "trail" | "part" | nil (the straight line). A gate that's no way into this zone
-- (TW.Aside) counts along your trails whatever they come to; with none, the straight line and the way round.
function G.LegsOf(w)
    local TW = ns.trailWalk
    local function aside(s, zone)
        local z = w.aside[TW.HubKey(s.wx, s.wy)]
        return z and z[zone]
    end
    return function(a, b, zone)
        local straight = between2(a, b)
        local yards, kind = TW.LegOf(w, a.wx, a.wy, b.wx, b.wy, straight)
        local out = aside(a, zone) or aside(b, zone)
        if out then return yards or TW.AsideYards(straight, out.extra), kind end
        if yards then return TW.Bound(yards, straight), kind end
        return straight, nil
    end
end
-- The ways of one continent with those legs, kept with what they were worked out from. Not when other gates are asked
-- about (touching: a test's own), which know nothing of your trails.
local ownTouching = G.Touching
function waysOf(cont, touching)
    local w = touching == ownTouching and ns.trailWalk and ns.trailWalk.Of(cont) or nil
    if not w then return nil end
    if not index then build() end
    if not (w.ways and w.ways.index == index) then w.ways = { index = index, comp = {}, leg = G.LegsOf(w) } end
    return w.ways
end
-- The same, all made at once while the trails are worked out (TrailWalk.lua, a little a frame): the first walk asked about
-- doesn't pay for them.
function G.Ready(cont, w, pause)
    if not index then build() end
    local ways = { index = index, comp = {}, leg = G.LegsOf(w) }
    for r in pairs(index.touching) do
        local list, key = G.Component(r, cont, ownTouching)
        ways.comp[tostring(cont) .. ":" .. tostring(r)] = { list = list, key = key }
        if #list > 0 and not ways[key] then ways[key] = G.Graph(list, ways.leg, pause) end
    end
    return ways
end
-- Two spots with no way between zones to pass (one zone): the straight line, but from where a flight lands along your
-- trails, as the other flights' walks are counted (TW.FromLanding). -> yards, kind; nil: the straight line
function G.FromLanding(a, b, straight)
    local TW = ns.trailWalk
    if not TW or G.Touching ~= ownTouching then return nil end
    return TW.FromLanding(a, b, straight)
end
function G.Forget()   -- (after a change to the list)
    index = nil
    G.walkGen = (G.walkGen or 0) + 1   -- (26.51.31: the planner's kept walks, G.PlanWalk)
    for k in pairs(graphs) do graphs[k] = nil end
end

-- Pure: has region r a way on foot into another open map (not a walled city) on this continent?
-- touching(r) -> gates. Flow has seen you leave it, so it knows something of its ways out.
function G.HasExit(r, cont, touching)
    for _, g in ipairs(touching(r) or {}) do
        local o = (g.a == r) and g.b or g.a
        if g.cont == cont and o and o ~= r and not G.Walled(o) then return true end
    end
    return false
end

-- The map of a spot that has only world yards (a cooking fire found before fires kept their map):
-- the zone under it, worked out from a map near it (Nav.lua N.SpotMap). nil: can't tell.
function G.MapOf(spot, near)
    if spot.map then return spot.map end
    local N = ns.nav
    if not (N and N.SpotMap and near and spot.cont and spot.wx) then return nil end
    local ok, map = pcall(N.SpotMap, spot.cont, spot.wx, spot.wy, near)
    return ok and map or nil
end

-- (26.52.50) Have you walked into (or out of) a city Flow has learned no lift or gate of? Your trails say. "It is
-- telling me to fly from Freewind Post to TB", standing 700 yd from Thunder Bluff's bank, a walk the player had made:
-- a way into Thunder Bluff is learned only from a ride on a lift that Flow recognised, none had been, and with "no
-- way known" the walk was guessed at 3,612 yd, so a hearthstone and a flight won.
-- Pure: does the trail network join a spot in the city to one well outside it?
--   g: { x, y, adj }; starts: the points by the city's flight master; outside(x, y); into: from outside in (false: out);
--   allowed(ax, ay, bx, by): Drops.lua's (no way up a cliff), or nil
function G.TrailOut(g, starts, outside, into, allowed)
    local seen, queue, qi = {}, {}, 1
    for _, n in ipairs(starts or {}) do if not seen[n] then seen[n] = true; queue[#queue + 1] = n end end
    while queue[qi] do
        local a = queue[qi]
        qi = qi + 1
        local ax, ay = g.x[a], g.y[a]
        if outside(ax, ay) then return true end
        for _, b in ipairs(g.adj[a] or {}) do
            local bx, by = g.x[b], g.y[b]
            if bx and not seen[b] and (not allowed or (into and allowed(bx, by, ax, ay)) or (not into and allowed(ax, ay, bx, by))) then
                seen[b] = true
                queue[#queue + 1] = b
            end
        end
    end
    return false
end
G.CITY_OUT = 50      -- yards past the edge of the city's map that count as outside it
G.CITY_START = 60    -- yards from the city's flight master where its trails are looked for
G.CITY_AGAIN = 60    -- seconds before a "no" is looked at again, when you've walked since
local cityWalks = {}   -- [city .. in/out] = { val, x, ver, drops, n, at }
function G.CityWalked(city, into)
    local N, db = ns.nav, ns.db
    if not (city and N and N.ToWorld and db and db.nav and db.nav.graphs and type(db.flights) == "table") then return false end
    local ok0, c0, x0, y0 = pcall(N.ToWorld, N, city, 0, 0)
    local ok1, _, x1, y1 = pcall(N.ToWorld, N, city, 1, 1)
    local g = ok0 and ok1 and c0 and x1 and db.nav.graphs[c0]
    if not (g and g.x and g.adj) then return false end
    local key = city .. (into and ":in" or ":out")
    local k, now = cityWalks[key], GetTime()
    local ver, drops = N.graphVersion and N.graphVersion[c0] or 0, ns.drops and ns.drops.gen
    if k and k.x == g.x and k.ver == ver and k.drops == drops and (k.val or k.n == #g.x or now - k.at < G.CITY_AGAIN) then return k.val end
    local name, at = G.Name(city), nil
    for n, f in pairs(db.flights) do
        if type(f) == "table" and f.wx and f.cont == c0 and tostring(n):sub(1, #name) == name then at = f end
    end
    local val = false
    if at then
        local lx, hx, ly, hy = math.min(x0, x1) - G.CITY_OUT, math.max(x0, x1) + G.CITY_OUT, math.min(y0, y1) - G.CITY_OUT, math.max(y0, y1) + G.CITY_OUT
        local starts = {}
        for i = 1, #g.x do if dist(g.x[i], g.y[i], at.wx, at.wy) <= G.CITY_START then starts[#starts + 1] = i end end
        val = G.TrailOut(g, starts, function(x, y) return x < lx or x > hx or y < ly or y > hy end, into,
            ns.drops and ns.drops.EdgeTest and ns.drops.EdgeTest(c0) or nil)
    end
    if (k and k.val or false) ~= val then
        G.walkGen = (G.walkGen or 0) + 1   -- (the planner's kept walks went by the other answer)
        ns:Log("nav", string.format("%s: your trails %s %s", name, val and "lead" or "no longer lead", into and "in on foot" or "out on foot"))
    end
    cityWalks[key] = { val = val, x = g.x, ver = ver, drops = drops, n = #g.x, at = now }
    return val
end

-- From spot a to spot b ({ cont, wx, wy, map }): the gates on the way.
--   nil                        a straight line: the same region, or two open
--                              zones Flow can't say anything about (it has never
--                              seen you walk out of one of them)
--   { points, yards, through } through these gates, in order (through: the maps passed on the way)
--   { points, yards, partial } a walled place: its nearest gate, then straight
--   { points = {}, unknown }   no way known: a walled place Flow knows no way into (or out of) yet,
--                              or (26.51.25, open = true) two open zones Flow knows ways out of, none of
--                              them joined: Desolace and Mulgore touch along a mountain range with no pass
--   { points, yards, unknown } a walled place with no way in known: the way to the zone it stands in
-- (26.51.25) A spot with no map of its own is placed by its world yards (G.MapOf).
-- (26.52.21) The two spots' maps and regions, as G.Via places them (a spot with no map by its world yards).
-- -> ra, rb (nil: a spot Flow can't place on a zone or city)
function G.Regions(a, b)
    local am, bm = a.map, b.map
    if not (am or bm) then am, bm = G.MapOf(a, G.hereMap), G.MapOf(b, G.hereMap)
    elseif not am then am = G.MapOf(a, bm) elseif not bm then bm = G.MapOf(b, am) end
    return am and G.Region(am) or nil, bm and G.Region(bm) or nil
end
-- (G.Via: the ways from a to b, as described above.)
function G.Via(a, b)
    if not (a and b and a.wx and b.wx and a.cont == b.cont) then return nil end
    local ra, rb = G.Regions(a, b)
    if not ra or not rb or ra == rb then return nil end
    local r = G.Route(a, b, ra, rb, G.Between, G.Touching)
    local wa, wb = G.Walled(ra), G.Walled(rb)
    if not r and (wa or wb) then
        r = (wa and G.Partial(a, b, ra, G.Touching)) or (wb and G.Partial(a, b, rb, G.Touching))
        if not r then
            -- No way into (or out of) the city yet: at least the way to (or from) the zone it stands in,
            -- so the walk counts the maps between, not only the mesa.
            r = { points = {}, unknown = true }
            -- (26.52.50: walked: your trails lead in (or out), though no lift or gate was learned.)
            r.walked = (not wa or G.CityWalked(ra, false)) and (not wb or G.CityWalked(rb, true)) or nil
            local zb, za = wb and G.ZoneOf(rb), wa and G.ZoneOf(ra)
            local into = zb and zb ~= ra and G.Route(a, b, ra, zb, G.Between, G.Touching) or nil
            local out = not into and za and za ~= rb and G.Route(a, b, za, rb, G.Between, G.Touching) or nil
            local leg = into or out
            if leg then
                r.points, r.yards, r.through, r.how = leg.points, leg.yards, leg.through, leg.how
                -- (26.53.25: your trails join the city to that way: its lift or gate is in them.)
                r.byTrail = (into and leg.last == "trail") or (out and leg.first == "trail") or nil
                if into then r.through[#r.through + 1] = zb else table.insert(r.through, 1, za) end
            end
        end
    elseif not r and G.HasExit(ra, a.cont, G.Touching) and G.HasExit(rb, a.cont, G.Touching) then
        r = { points = {}, unknown = true, open = true }
    end
    if r then r.from, r.to = ra, rb end
    return r
end

-- Pure (26.51.25): THE walk, in yards, from the straight line and G.Via's answer. The arrow, the
-- choice between walking and a flight (Transit.lua), the hearthstone (Hearth.lua) and the route's
-- order (G.PlanWalk) all count a walk by this, so they agree.
--   no way through (nil): the straight line;
--   through gates: their yards (never less than the straight line);
--   no way known: the long way round (G.UnknownWalk);
--   (26.52.21) a city whose own way out isn't learned, with the ways from its zone to the step known: those
--   ways and G.CITY_EXIT for the lift or gate out. From Thunder Bluff's flight master to Braug Dimspirit in
--   Stonetalon (23 Dec 23:54) it counted 3 x 2,697 + 1,500 = 9,591 yd, 22m 50s, where the way down the lift and
--   through the pass Flow had learned into Stonetalon is about 2,713 yd and the lift.
G.CITY_EXIT = 500   -- yards for a city's way out (or in) that Flow hasn't learned: a lift, a ramp, a gate
function G.Measure(via, straight)
    if type(straight) ~= "number" then return straight end
    if via and via.unknown then
        local known = tonumber(via.yards)
        if known and known > 0 then return math.max(straight, known + (via.byTrail and 0 or G.CITY_EXIT)) end
        if via.walked then return straight + G.CITY_EXIT end   -- (26.52.50: you've walked it: the city's own way, not a guess three times as far)
        return G.UnknownWalk(straight)
    end
    local yards = via and tonumber(via.yards)
    if yards and yards > straight then return yards end
    return straight
end

-- (26.52.21) THE walk estimate, with what kind it is, for every caller that weighs a walk against another way
-- (the arrow, the flight step, the flight panel, the diagnostics: Nav.lua N.WalkEstimate). Never the bare
-- straight line out of a walled city: a spot Flow can't place, seen from inside one, is the long way round.
-- -> yards, kind (words for the log), via (G.Via's answer)
G.CITY_NEAR = 400   -- yards: a spot this near a city you stand in may be in it
-- Pure (26.53.25): what a way's yards were measured along, in words (via.how, G.Chain).
function G.HowWords(how)
    return (how == "trail" and "along your trails") or (how == "part" and "part along your trails, the rest in straight lines")
        or "gate to gate in straight lines"
end
function G.Estimate(a, b, straight)
    if not (a and b and a.wx and b.wx and a.cont == b.cont) then return straight, "not on one continent", nil end
    straight = straight or between2(a, b)
    local via = G.Via(a, b)
    local yards = G.Measure(via, straight)
    if via then
        local known = tonumber(via.yards)
        if via.unknown and via.open then return yards, "no way joins the two zones: the long way round", via end
        if via.unknown and known and known > 0 then
            if via.byTrail then return yards, "the city's way out isn't learned, but your trails lead there: the ways from its zone, " .. G.HowWords(via.how), via end
            return yards, string.format("the city's way out isn't learned: the ways from its zone and %d yd (%s)", G.CITY_EXIT, G.HowWords(via.how)), via
        end
        if via.unknown and via.walked then return yards, string.format("your trails lead into the city: straight and %d yd", G.CITY_EXIT), via end
        if via.unknown then return yards, "no way into the city known: the long way round", via end
        if via.partial then return yards, "the city's nearest way, then straight", via end
        return yards, "by the ways between zones, " .. G.HowWords(via.how), via
    end
    local landed, kind = G.FromLanding(a, b, straight)
    if landed then return landed, "from the flight master, " .. G.HowWords(kind), nil end
    local ra, rb = G.Regions(a, b)
    if ra and rb and ra == rb then return yards, "one zone or city: the straight line", nil end
    if ra and rb then return yards, "two zones, no way out of one learned: the straight line", nil end
    local inCity = (ra and G.Walled(ra)) or (rb and G.Walled(rb))
    if inCity and straight > G.CITY_NEAR then
        return G.UnknownWalk(straight), "a spot Flow can't place, from a city: the long way round", nil
    end
    return yards, "a spot Flow can't place on a map: the straight line", nil
end

-- The walk from spot a to spot b: yards (G.Measure), the way (G.Via), the straight line. nil: not on one continent.
function G.Walk(a, b)
    if not (a and b and a.wx and b.wx and a.cont == b.cont) then return nil end
    local straight = between2(a, b)
    local via = G.Via(a, b)
    return (not via and G.FromLanding(a, b, straight)) or G.Measure(via, straight), via, straight
end

-- A leg between two open zones (the walk to a flight master, on from where you land; Transit.lua):
-- by the ways between them. A leg in or out of a walled city keeps d (Transit prices those itself).
function G.OpenWalk(a, b, d)
    if not d then return d end
    local via = G.Via(a, b)
    if not via then return G.FromLanding(a, b, d) or d end
    if G.Walled(via.from) or G.Walled(via.to) then return d end
    return G.Measure(via, d)
end

-- Pure: the way on foot in words, for the diagnostics. name(region) -> its name.
--   "via Stonetalon Mountains, The Barrens into Mulgore", "no known way on foot from Desolace to Mulgore"
function G.ViaWords(via, name)
    if not via then return nil end
    name = name or tostring
    local names = {}
    for _, r in ipairs(via.through or {}) do names[#names + 1] = name(r) end
    local into = via.to and name(via.to) or "there"
    if via.walked and not (via.points and via.points[1]) then
        return string.format("by your own trails %s", G.Walled(via.to) and ("into " .. into) or ("out of " .. (via.from and name(via.from) or "here")))
    end
    if via.unknown and not (via.points and via.points[1]) then
        return string.format("no known way on foot from %s to %s", via.from and name(via.from) or "here", into)
    end
    if via.unknown and G.Walled(via.from) then
        return string.format("no known way out of %s yet, then via %s", name(via.from), table.concat(names, ", "))
    end
    if via.unknown then
        return string.format("via %s, then no known way into %s", table.concat(names, ", "), into)
    end
    if via.partial then
        return string.format("by the nearest way %s, then straight", G.Walled(via.from) and ("out of " .. name(via.from)) or ("into " .. into))
    end
    if #names == 0 then return "by the way into " .. into end
    return string.format("via %s into %s", table.concat(names, ", "), into)
end

-- The planner's answer for one plan: the walk between two spots when it goes
-- by a gate or no way is known (G.Measure), else nil (the straight line).
-- The planner asks about the same pairs of spots over and over in one plan:
-- each pair is worked out once.
-- (0.35.514) A walled place with no way known on foot (you've only ever
-- flown or hearthed into Thunder Bluff): the planner took the straight line,
-- 980 yards from the top of the bluff to a troll camp in Stonetalon, through
-- the mesa and a mountain range. So the route went to Thunder Bluff for a
-- trainer in the middle of Stonetalon's steps and "walked" on from there,
-- and came out 23% longer than the shortest order. With no way known the
-- walk is now counted as a long way round, G.UnknownWalk, so a flight (which
-- the planner prices by its real time) is what it plans with.
G.UNKNOWN_TIMES, G.UNKNOWN_ADD = 3, 1500
-- Pure: the yards counted for a walk in or out of a walled place Flow knows
-- no way into, from the straight line between the two spots.
function G.UnknownWalk(straight)
    return (straight or 0) * G.UNKNOWN_TIMES + G.UNKNOWN_ADD
end
-- (26.51.31) Kept from one plan to the next, not only within one: "route: order steps" asked 400 to 1,700
-- distances a plan (41 to 66 ms, four plans a minute), and the walk between the same two spots by the same
-- ways came out the same each time. An answer is kept for those two spot tables while each is where it was
-- (its place and map), no way has been learned or forgotten since (G.Forget bumps G.walkGen), and the ways
-- are read through the same functions (G.Region, G.Touching, G.Between, N.SpotMap: a test's stand-ins are
-- other ways). Two spots with no map are placed by the map you're on (G.Via): worked out each time, as before.
-- (26.52.10) Kept by PLACE, not by spot table: a quest's spots are new tables at every gather of the route
-- (Goals.lua), about one a plan, so the walks kept for the old tables were never asked again: 7,314 of 7,891
-- walks worked out again on 26.52.4, and a plan of 33 steps (29 waiting across the sea) took 87 ms. A place is
-- its continent, map and spot; the same place gives the same walk whichever table it came in.
G.walkGen = 0
G.WALK_KEEP_MAX = 40000   -- walks kept at most; more and they're all forgotten and asked again
local walkKept = { n = 0 }   -- [place a] = { [place b] = yards or false }, with what they were worked out with
local placeOf = setmetatable({}, { __mode = "k" })   -- [spot table] = { wx, wy, map, cont, key }
G.walkStats = { asked = 0, worked = 0 }
local function walkYards(a, b)
    -- (26.51.25: by G.Measure, as the arrow and the walk-or-fly choice count it)
    local via = G.Via(a, b)
    if via then return G.Measure(via, between2(a, b)) end
    return a.cont == b.cont and a.wx and b.wx and G.FromLanding(a, b, between2(a, b)) or false   -- (one number, not its kind too)
end
-- Pure: a spot's place, as a key (the same spot, the same key; any part different, another key).
function G.PlaceKey(s)
    return tostring(s.cont) .. "|" .. tostring(s.map) .. "|" .. tostring(s.wx) .. "|" .. tostring(s.wy)
end
local function placeKey(s)
    local p = placeOf[s]
    if p and p.wx == s.wx and p.wy == s.wy and p.map == s.map and p.cont == s.cont then return p.key end
    p = { wx = s.wx, wy = s.wy, map = s.map, cont = s.cont, key = G.PlaceKey(s) }
    placeOf[s] = p
    return p.key
end
-- Pure: are the kept walks still good? head: what they were worked out with (the ways learned, and the
-- functions they were read through: a test's stand-ins are other ways).
-- (26.53.25) And your walked ways as they were worked out then (TrailWalk.lua TW.built: another table each time).
function G.WalkKeptGood(head, gen, region, touching, between, spotMap, trails)
    return head ~= nil and head.gen == gen and head.r == region and head.t == touching and head.b == between and head.s == spotMap
        and head.w == trails
end
function G.PlanWalk()
    return function(a, b)
        local st = G.walkStats
        st.asked = st.asked + 1
        if not (a.map or b.map) then st.worked = st.worked + 1 return walkYards(a, b) or nil end
        local spotMap = ns.nav and ns.nav.SpotMap
        local trails = ns.trailWalk and ns.trailWalk.built
        if not G.WalkKeptGood(walkKept.head, G.walkGen, G.Region, G.Touching, G.Between, spotMap, trails) or walkKept.n > G.WALK_KEEP_MAX then
            walkKept = { n = 0, head = { gen = G.walkGen, r = G.Region, t = G.Touching, b = G.Between, s = spotMap, w = trails } }
        end
        local ka, kb = placeKey(a), placeKey(b)
        local row = walkKept[ka]
        if not row then row = {}; walkKept[ka] = row end
        local yards = row[kb]
        if yards == nil then
            st.worked = st.worked + 1
            yards = walkYards(a, b)
            row[kb] = yards
            walkKept.n = walkKept.n + 1
        end
        return yards or nil
    end
end
G._WalkYards = walkYards   -- (tests: the answer worked out each time)

-------------------------------------------------------------------------------
-- Learning them as you walk
-------------------------------------------------------------------------------

-- You crossed from one map to another on foot: keep the spot. rode: you
-- stood still on the map while it happened (a lift carried you).
function G.Learn(fromMap, toMap, p, rode)
    local a, b = G.Region(fromMap), G.Region(toMap)
    if not G.Learnable(a, b, G.Walled(a), G.Walled(b), G.LiftOnly(a) or G.LiftOnly(b), rode) then return false end
    if not G.Sane(a, b, G.ZoneOf) then return false end
    local list = store()
    if #list >= G.MAX or not G.IsNew(list, p.cont, p.wx, p.wy, a, b) then return false end
    list[#list + 1] = { cont = p.cont, wx = floor(p.wx), wy = floor(p.wy), a = a, b = b }
    G.Forget()
    ns:Log("nav", string.format("learned a way from %s into %s%s", G.Name(a), G.Name(b), rode and " (a lift)" or ""))
    if ns.nav then ns.nav.planDirty = true end
    return true
end

-- A lift, or a walk? On a lift you stand still on the map while it carries
-- you up, and the map changes under you. Walking along the rim of Thunder
-- Bluff the game's map flips between Mulgore and Thunder Bluff too: four
-- "ways in" were learned in twenty minutes on a mesa with two lifts, and a
-- spot under a bridge is no way up (0.35.175). So into a lift-only place a
-- way is learned only when you rode. Pure:
--   stillSince: when you last stopped moving (nil while moving)
--   lastSpan, endedAt: how long your last standstill was, and when it ended
G.RIDE_STILL = 1.5   -- standing this long as the map changes: riding
G.RIDE_SPAN = 3      -- or a standstill this long...
G.RIDE_AFTER = 2.5   -- ...that ended this short a while ago (you stepped off)
G.STILL_SPEED = 1    -- yards a second: slower than this is standing
function G.Rode(now, stillSince, lastSpan, endedAt)
    if stillSince and now - stillSince >= G.RIDE_STILL then return true end
    return (lastSpan or 0) >= G.RIDE_SPAN and now - (endedAt or -math.huge) <= G.RIDE_AFTER
end

-- Called with where you are, several times a second (Nav.lua). carried: on
-- a flight path or flying, which is no walk. now: the clock (tests pass it).
-- (0.35.494: after a jump, a hearthstone or a portal, the game's map and
-- your position don't change in the same moment: for G.SETTLE seconds a map
-- that changes under you while you stand is no lift.)
G.SETTLE = 5
local last
local still = { since = nil, lastSpan = 0, endedAt = -math.huge }
local settleUntil = 0
function G.Track(p, carried, now)
    now = now or GetTime()
    if not p then settleUntil = 0 end
    if not p or carried then
        last, still.since, still.lastSpan, still.endedAt = nil, nil, 0, -math.huge
        return
    end
    if last and last.cont == p.cont then
        local moved = dist(p.wx, p.wy, last.wx, last.wy)
        local dt = math.max(now - (last.t or now), 0.01)
        if moved / dt < G.STILL_SPEED then
            still.since = still.since or now
        else
            if still.since then still.lastSpan, still.endedAt = now - still.since, now end
            still.since = nil
        end
        if moved > G.MAX_STEP then settleUntil = now + G.SETTLE end
        if last.map ~= p.map and moved <= G.MAX_STEP and now >= settleUntil then
            G.Learn(last.map, p.map, p, G.Rode(now, still.since, still.lastSpan, still.endedAt))
        end
    end
    G.hereMap = p.map   -- (26.51.25: for placing two spots that have no map, G.Via)
    last = last or {}
    last.cont, last.wx, last.wy, last.map, last.t = p.cont, p.wx, p.wy, p.map, now
end
-------------------------------------------------------------------------------
-- /flow gates
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
-- Ways by air (0.35.182: "flow gates should include flight paths"). A
-- flight path is a way between maps like a lift is: you came into Thunder
-- Bluff by air, and Flow said it knew no way in or out.
--   * /flow gates lists the flight masters Flow knows and the people who
--     carry you (Rides.lua), beside the ways on foot.
--   * A walled place with no way known on foot: when flying from a flight
--     master you know gets you nearer the step, that flight master is the
--     gate. The arrow leads there and says where to fly.
-------------------------------------------------------------------------------

-- Pure: a way that was "unknown" (no gate on foot), by air.
--   via: { points = {}, unknown = true, from, to } from G.Via
--   air: { from = "Thunder Bluff", to = "Crossroads" } (Nav's AirRoute), or nil
--   node: where the `from` flight master stands { cont, wx, wy }; yards: from you to it
-- -> via, now { points = { node }, yards, air = air } (no longer unknown); or via as it was
function G.WithAir(via, air, node, yards)
    if not (via and via.unknown and air and air.from and air.to and node and node.wx) then return via end
    via.points = { { cont = node.cont, wx = node.wx, wy = node.wy } }
    via.yards = yards or 0
    via.air = { from = air.from, to = air.to }
    via.unknown = nil
    return via
end

-- Pure: the lines about ways by air for /flow gates.
--   flights: { [name] = spot } (ns.db.flights); rides: { { name, how, mine } }
function G.AirLines(flights, rides)
    local names = {}
    for name in pairs(flights or {}) do names[#names + 1] = name end
    table.sort(names)
    local out = {}
    if #names == 0 then
        out[1] = "flight paths: none known yet. Talk to a flight master: Flow learns every flight path on their map."
    else
        out[1] = string.format("flight paths: %d known (a way in and out of a walled place too): %s", #names, table.concat(names, "; "))
    end
    for _, r in ipairs(rides or {}) do
        if r.mine then out[#out + 1] = string.format("ride: %s (%s)", r.name, r.how or "a ride") end
    end
    return out
end

function G.Lines()
    local out = {}
    for _, g in ipairs(store()) do
        out[#out + 1] = string.format("%s <-> %s at %d, %d (continent %s)", G.Name(g.a), G.Name(g.b), g.wx, g.wy, tostring(g.cont))
    end
    return out
end

ns.commands.gates = function(arg)
    arg = (arg or ""):lower()
    if arg == "forget" then
        wipe(store())
        G.Forget()
        ns:Print("forgot the ways between maps you've walked")
        return
    end
    local lines = G.Lines()
    ns:Print(string.format("ways between maps Flow has learned from your walking: %d (it learns one each time you walk or ride from one map into another)", #lines))
    for _, l in ipairs(lines) do print("  " .. l) end
    if ns.trailWalk then for _, l in ipairs(ns.trailWalk.Lines()) do print("  " .. l) end end
    -- Ways by air: the flight masters you know, and the people who carry you.
    local rides = {}
    if ns.rides then
        local _, class = UnitClass("player")
        local faction = UnitFactionGroup and UnitFactionGroup("player")
        for _, r in ipairs(ns.rides.List()) do
            rides[#rides + 1] = { name = r.name, how = r.how,
                mine = (not r.class or r.class == class) and (not r.faction or r.faction == faction) }
        end
    end
    for _, l in ipairs(G.AirLines(ns.db.flights, rides)) do print("  " .. l) end
    local p = ns.nav and ns.nav:PlayerPos()
    if p then
        local r = G.Region(p.map)
        print(string.format("  you: %s%s", r and G.Name(r) or "no region", G.Walled(r) and " (walled: in and out only by a gate)" or ""))
    end
    print("  /flow gates forget")
end

ns:Register("help", "gates", { order = 36, title = "Ways between maps", lines = {
    "Flow learns where you cross from one map into another on foot (a lift up Thunder Bluff, a pass between zones) and sends the arrow, the route and the map's path through them.",
    "/flow gates: the ones it knows. /flow gates forget.",
} })

-- Ways into a lift-only place learned before 0.35.175 may be spots where the
-- map flipped as you walked its rim, not lifts: forgotten once, and learned
-- again the next time you ride up.
ns:OnLoad(function(saved)
    local nav = saved.nav
    if not nav or (nav.gatesRule or 1) >= 2 then return end
    nav.gatesRule = 2
    local kept, dropped = {}, 0
    for _, g in ipairs(nav.gates or {}) do
        if G.LiftOnly(g.a) or G.LiftOnly(g.b) then dropped = dropped + 1 else kept[#kept + 1] = g end
    end
    nav.gates = kept
    G.Forget()
    if dropped > 0 then
        ns:Log("nav", string.format("forgot %d way(s) into lift-only places learned before the lift rule: ride a lift up once more", dropped))
    end
end)

-- (0.35.794) Timed on its own row: the arrow asks it ten times a second, and when the game stuttered the
-- arrow's row couldn't say which part of it had grown.
if ns.perf and ns.perf.Wrap then G.Via = ns.perf.Wrap("gates: the way through (arrow, planner)", G.Via) end
