-------------------------------------------------------------------------------
-- Flow - Nav/WholeWay.lua
-- The whole way in order, zone by zone, over the sea and back (26.53.154).
--
-- "My intent was to finish the zone, finish this area before I leave it. And the separation between continents, I don't
-- really want that ... We're just optimizing one continent. Traveling between continents is no real big deal."
-- Until now a crossing waited for the steps on this side, whatever lay over there, and the steps over there weren't on the
-- route at all: "Hearthstone to Grom'gol (47 steps wait in the Eastern Kingdoms)". The zone is the only thing finished
-- before leaving now. A zeppelin, a boat, the hearthstone or a flight is travel that costs time, and nothing more.
--
--   1. The order of the zones (WW.Arrange): the one being finished, then each time the one you can be done with soonest: the
--      way there plus two minutes for each quest of yours in it (FZ.Score). Measured against eight other rules: the numbers
--      are in docs/proposals/FLOW-PLAN.md.
--   2. That order cut into legs, one for each stay on a continent (WW.Legs), and every step put in one (WW.Assign): its
--      zone's, or for a step outside those zones the leg it costs least in. A step waits for a leg, never for a continent.
--   3. The first leg is the planner's, as ever (Planner.lua), the crossing at its end (Crossings.lua C.Order). The legs after
--      it are put behind it (WW.Tail): zone by zone, the nearest next, each crossing a row of its own.
--
-- The order is kept from one gathering to the next (WW.Arrange's `was`, saved): a zone that's done drops out, one that's new
-- is put where it adds the least way, and the rest stay where they are. So the route doesn't turn from one side of the sea
-- to the other while you walk. It's made anew when another zone is being finished.
-------------------------------------------------------------------------------

local _, ns = ...
local WW = {}
ns.wholeWay = WW

WW.RIDE = 1700      -- yards of running a zeppelin or boat is worth, the usual wait for it in it (4 minutes)
WW.PRICED = 6       -- zones whose way is priced for each place in the order, the nearest first
WW.SPOTS = 4        -- places of a step that count as the way, for what's done in passing (one with 80 is an area)
WW.HERE = 150       -- yards: a quest to pick up this near is taken now, wherever it's done
WW.STAYS = 1.5      -- once a step is on this side of the crossing, it stays there until it costs this many times as much

local dist = ns.api.Dist
local NONE = {}
local function yards(a, b) return dist(a.wx, a.wy, b.wx, b.wy) end

-------------------------------------------------------------------------------
-- Pure: the order of the zones
-------------------------------------------------------------------------------
-- there: { [zone] = its continent }, the zones with something to do; was: the order until now, a list of zones;
-- o: { head = the zone being finished (first, wherever it is), cont = your continent, cost(from, zone) -> yards (from: a zone,
--   or nil for where you stand), work(zone) -> quests in it, near(from, zone) -> yards, a quick guess }
-- -> a list of zones, whether it was made anew
function WW.Arrange(there, was, o)
    local list, have = {}, {}
    for _, z in ipairs(was or NONE) do if there[z] ~= nil and not have[z] then list[#list + 1] = z; have[z] = true end end
    local anew = #list == 0 or (o.head ~= nil and there[o.head] ~= nil and list[1] ~= o.head)
    if not anew and o.head == nil and there[list[1]] ~= o.cont then
        -- (Over the sea by a way of your own: what's on this side now comes first again.)
        if o.moved then for _, c in pairs(there) do if c == o.cont then anew = true end end end
    end
    local left = {}
    for z in pairs(there) do if anew or not have[z] then left[#left + 1] = z end end
    table.sort(left)
    if anew then
        list = {}
        local from
        if o.head and there[o.head] ~= nil then
            list[1], from = o.head, o.head
            for i, z in ipairs(left) do if z == o.head then table.remove(left, i) break end end
        end
        while #left > 0 do
            local guess = {}
            for _, z in ipairs(left) do guess[z] = ns.finishZone.Score(o.work(z), o.near(from, z)) end
            table.sort(left, function(a, b) if guess[a] ~= guess[b] then return guess[a] < guess[b] end return a < b end)
            local pick, best
            for i = 1, math.min(#left, WW.PRICED) do
                local s = ns.finishZone.Score(o.work(left[i]), o.cost(from, left[i]))
                if not best or s < best then pick, best = i, s end
            end
            from = table.remove(left, pick)
            list[#list + 1] = from
        end
        return list, true
    end
    -- New ones: each where it adds the least way, never before the one being finished.
    for _, z in ipairs(left) do
        local at, best
        for i = (o.head and there[o.head] ~= nil) and 2 or 1, #list + 1 do
            local a, b = list[i - 1], list[i]
            local more = o.near(a, z) + (b and (o.near(z, b) - o.near(a, b)) or 0)
            if not best or more < best then at, best = i, more end
        end
        table.insert(list, at, z)
    end
    return list, false
end

-- Pure: the order in legs. here: the zone you're in, when it's to be done before you leave it whatever the order says
-- (the setting off). -> { { cont, zones = { zone, ... } }, ... }; the first is always your continent's, empty or not.
function WW.Legs(list, there, cont, here)
    local legs = { { cont = cont, zones = {} } }
    if here and there[here] == cont then legs[1].zones[1] = here else here = nil end
    for _, z in ipairs(list) do
        if z ~= here then
            if there[z] ~= legs[#legs].cont then legs[#legs + 1] = { cont = there[z], zones = {} } end
            table.insert(legs[#legs].zones, z)
        end
    end
    return legs
end

-------------------------------------------------------------------------------
-- Pure: every step in a leg
-------------------------------------------------------------------------------
local function softDep(g, key) return g.softDeps and g.softDeps[key] end
-- A step with a leg of its own: one with a place, that isn't part of the way to another and doesn't follow you.
function WW.Counts(g)
    return type(g.key) == "string" and g.toCont == nil and not g.before and not g.anywhere and not g.blockedBy and not g.optional
        and type(g.points) == "table" and #g.points > 0 and not ns.roundTrip.Owns(g.key)
end
-- goals: the route's steps; legs: WW.Legs' (a leg is added for a continent that has none left); o: { me, board = where the
--   crossing is boarded (nil: a cast), contOf(step) -> its continent, nil when it has a place on yours; zoneOf(step);
--   stays(step) -> bool: you're on your way to it, or chose it; was = { [key] = true } the ones on this side until now;
--   order = { [key] = rank } your own order }
-- -> { [key] = leg }, { [key] = its zone's place in the order }, { [key] = true } on this side, but waiting for a step over there,
--   { [key] = the place it can't come before }: a hand-in whose quest is done in a later zone than its own goes where it's least way
function WW.Assign(goals, legs, o)
    local FZ, C = ns.finishZone, ns.crossings
    local me, leg, rank, least, byKey, list, cont = o.me, {}, {}, {}, {}, {}, {}
    local legOf, rankOf, n = {}, {}, 0
    for i, l in ipairs(legs) do for _, z in ipairs(l.zones) do n = n + 1; legOf[z], rankOf[z] = i, n end end
    for _, g in ipairs(goals) do
        -- (A quest's things in your bank come out at a bank on the way, in whichever leg needs them: WW.Fetch. Not if you chose it.)
        if WW.Counts(g) and (not g.toHand or o.order and o.order[g.key] or o.stays(g)) then
            list[#list + 1], byKey[g.key] = g, g
            cont[g.key] = o.contOf(g)
            if cont[g.key] == nil then cont[g.key] = me.cont end
        end
    end
    -- The first leg on a continent from leg i on; one is added at the end when there's none.
    local function from(c, i)
        for k = i, #legs do if legs[k].cont == c then return k end end
        legs[#legs + 1] = { cont = c, zones = {} }
        return #legs
    end
    local function back() for k = 2, #legs do if legs[k].cont == me.cont then return true end end return false end
    -- Does a step here wait, in the end, for one over there?
    local over = {}
    local function waits(g)
        if over[g.key] ~= nil then return over[g.key] end
        over[g.key] = false   -- (two that wait for each other)
        for _, key in ipairs(not g.finished and g.deps or NONE) do
            local d = byKey[key]
            if d and not softDep(g, key) and (cont[key] ~= me.cont or waits(d)) then over[g.key] = true break end
        end
        return over[g.key]
    end
    local spots, rest = { me, o.board }, {}
    local function spot(g)
        local at, d
        for _, pt in ipairs(g.points) do
            if pt.wx and pt.cont == me.cont then
                local yd = yards(me, pt)
                if not d or yd < d then at, d = pt, yd end
            end
        end
        return at
    end
    for _, g in ipairs(list) do
        local key, z = g.key, o.zoneOf(g)
        local quest, new = FZ.QuestOf(key)
        local mine = cont[key] == me.cont
        local k = z and legOf[z]
        if k and legs[k].cont ~= cont[key] then k = nil end
        if k and quest then rank[key] = rankOf[z] end
        if mine and not waits(g) and (k == 1 or o.stays(g)) then
            leg[key] = 1
            local at = quest and spot(g)
            if at then spots[#spots + 1] = at end
        elseif mine and not waits(g) then rest[#rest + 1] = { g = g, k = k, quest = quest, new = new }
        elseif mine then leg[key] = false   -- (after what it waits for: below)
        else leg[key] = k and k > 1 and k or from(cont[key], 2) end
    end
    -- On this side and in none of this leg's zones: now when it costs less than later. Later is a detour there too when the
    -- way comes back here anyway; else it's the whole way back.
    local returns = back()
    for _, r in ipairs(rest) do
        local g, near = r.g, math.huge
        for _, pt in ipairs(g.points) do
            if pt.wx and pt.cont == me.cont then
                for _, s in ipairs(spots) do near = math.min(near, yards(s, pt)) end
            end
        end
        local most = r.new and 2 * WW.HERE or returns and (g.finished and FZ.HAND_IN or not g.milestone and FZ.ON_WAY) or C.RIDE_BACK
        if near ~= math.huge and 2 * near <= most * (o.was and o.was[g.key] and WW.STAYS or 1) then leg[g.key] = 1
        else leg[g.key] = r.k and r.k > 1 and r.k or false; r.late = not leg[g.key] end
    end
    for _, r in ipairs(rest) do if r.late then leg[r.g.key] = from(me.cont, 2) end end
    -- An errand that a step of this leg needs on this side is done for it, wherever it lies. Another zone's quest step isn't: the
    -- one that waits for it comes after that zone (below), unless you chose it.
    local function pull(g, all)
        for _, key in ipairs(not g.finished and g.deps or NONE) do
            local d = byKey[key]
            if d and leg[key] ~= 1 and not softDep(g, key) and not waits(d) and (all or not FZ.QuestOf(key)) then leg[key] = 1; pull(d, all) end
        end
    end
    for _, g in ipairs(list) do if leg[g.key] == 1 then pull(g, o.stays(g)) end end
    -- Your own order: each in the first leg on its continent that isn't before the last one's.
    if o.order and next(o.order) then
        local own = {}
        for _, g in ipairs(list) do if o.order[g.key] and not waits(g) then own[#own + 1] = g end end
        table.sort(own, function(a, b) if o.order[a.key] ~= o.order[b.key] then return o.order[a.key] < o.order[b.key] end return a.key < b.key end)
        local at = 1
        for _, g in ipairs(own) do
            at = from(cont[g.key], at)
            leg[g.key] = at
        end
    end
    -- And never before what it waits for.
    for _ = 1, #list do
        local changed = false
        for _, g in ipairs(list) do
            for _, key in ipairs(not g.finished and g.deps or NONE) do
                if byKey[key] and not softDep(g, key) then
                    local d = leg[key] or 1
                    if not leg[g.key] or d > leg[g.key] then
                        local k = from(cont[g.key], math.max(d, over[g.key] and 2 or 1))
                        if k ~= leg[g.key] then leg[g.key] = k; changed = true end
                    end
                    local r = rank[key] or least[key]
                    if r and r > (rank[g.key] or least[g.key] or r) then rank[g.key], least[g.key] = nil, r; changed = true end
                end
            end
        end
        if not changed then break end
    end
    for _, g in ipairs(list) do if not leg[g.key] then leg[g.key] = from(cont[g.key], 2) end end
    return leg, rank, over, least
end

-------------------------------------------------------------------------------
-- Pure: the legs after the first, in order
-------------------------------------------------------------------------------
-- The steps of one leg from a spot: zone by zone, the nearest next, nothing before what it waits for. steps: { { goal,
-- rank, least, own } }; -> { { goal, point, leg = yards } }, the last spot
function WW.Walk(steps, from)
    local left, there = {}, {}
    for _, s in ipairs(steps) do
        -- (One spot each, the nearest to where you come in: a step can have 80.)
        local at, d
        for _, pt in ipairs(s.goal.points) do
            if pt.wx and pt.cont == from.cont then
                local yd = yards(from, pt)
                if not d or yd < d then at, d = pt, yd end
            end
        end
        if at then left[#left + 1] = { s = s, at = at }; there[s.goal.key] = true end
    end
    -- A step outside the zones goes with the one it lies nearest.
    for _, e in ipairs(left) do
        e.rank = e.s.rank
        if not e.rank then
            local best
            for _, f in ipairs(left) do
                local yd = f.s.rank and f.s.rank >= (e.s.least or 0) and yards(e.at, f.at)
                if yd and (not best or yd < best) then best, e.rank = yd, f.s.rank end
            end
        end
        e.rank = e.rank or e.s.least or 0
    end
    local out = {}
    while #left > 0 do
        local pick, best
        for pass = 1, 2 do   -- (2: what's left waits for each other)
            for i, e in ipairs(left) do
                local ready = true
                for _, key in ipairs(pass == 1 and not e.s.goal.finished and e.s.goal.deps or NONE) do
                    if there[key] and not softDep(e.s.goal, key) then ready = false break end
                end
                if ready then
                    local yd, b = yards(from, e.at), best
                    local own, rank = e.s.own or math.huge, e.rank
                    if not b or own < b.own or own == b.own and (rank < b.rank or rank == b.rank and yd < b.yd) then
                        pick, best = i, { own = own, rank = rank, yd = yd }
                    end
                end
            end
            if pick then break end
        end
        local e = table.remove(left, pick)
        there[e.s.goal.key] = nil
        out[#out + 1] = { goal = e.s.goal, point = e.at, leg = best.yd }
        from = e.at
    end
    return out, from
end

-- The way over from a spot to another continent. list: C.List's; spells: { { spell, land } } that land there;
-- aim: the first spot over there. -> { cr, from, to, board, land } | { spell, land }, yards; nil: none
function WW.Over(from, aim, list, spells)
    local best, by
    for _, e in ipairs(list or NONE) do
        for i = 1, 2 do
            local board, land = i == 1 and e.a or e.b, i == 1 and e.b or e.a
            if board.cont == from.cont and land.cont == aim.cont then
                local yd = yards(from, board) + WW.RIDE + yards(land, aim)
                if not best or yd < best then
                    best, by = yd, { key = e.key, cr = e.cr, from = i == 1 and e.cr.a or e.cr.b, to = i == 1 and e.cr.b or e.cr.a, board = board, land = land }
                end
            end
        end
    end
    for _, s in ipairs(spells or NONE) do
        if s.land.cont == aim.cont and from.cont ~= aim.cont then
            local yd = ns.crossings.CAST_YARDS + yards(s.land, aim)
            if not best or yd < best then best, by = yd, { spell = s.spell, land = s.land } end
        end
    end
    return by, best
end

-- legs: from the second on, { { cont, steps = { { goal, rank, own } }, to = its first zone's name } }; at: where the first
-- crossing lands; over(from, aim) -> WW.Over's. -> the rows, the keys no way leads to
function WW.Tail(legs, at, over)
    local rows, lost = {}, {}
    local shut
    for i, l in ipairs(legs) do
        if #l.steps > 0 and not shut then
            if at.cont ~= l.cont then
                -- (To the first zone to do over there, not to whichever step was gathered first.)
                local aim, rank, own
                for _, s in ipairs(l.steps) do
                    local r, mine = s.rank or s.least or math.huge, s.own or math.huge
                    if not aim or mine < own or mine == own and r < rank then
                        for _, pt in ipairs(s.goal.points) do if pt.wx and pt.cont == l.cont then aim, rank, own = pt, r, mine break end end
                    end
                end
                local way = aim and over(at, aim)
                if way then
                    local row = WW.Row(way, at, l, i)
                    rows[#rows + 1] = row
                    at = way.land
                else shut = true end
            end
            if not shut then
                local walked, last = WW.Walk(l.steps, at)
                for _, r in ipairs(walked) do rows[#rows + 1] = r end
                at = last
            end
        end
        if shut then for _, s in ipairs(l.steps) do lost[#lost + 1] = s.goal.key end end
    end
    return rows, lost
end
-- The row of a crossing further on. It can't be picked or moved: it's made again with each route (goal.whole).
function WW.Row(way, at, l, i)
    local C = ns.crossings
    local text, points
    if way.spell then
        text = "Cast " .. tostring(way.spell)
        points = { { cont = at.cont, wx = at.wx, wy = at.wy, map = at.map, x = at.x, y = at.y } }
    else
        text = C.RideWords(way.cr.how, way.to.name)
        local x, y = C.Share(way.from.x, way.from.y)
        points = { { cont = way.board.cont, wx = way.board.wx, wy = way.board.wy, map = way.from.map, x = x, y = y } }
    end
    points[1].lands = way.land
    return { goal = { key = string.format("cross:%s:%d", tostring(l.cont), i), kind = "merchant", provider = "crossing", whole = true, toCont = l.cont, land = way.land,
            crossing = way.key, weight = 1, points = points, title = "Crossing", text = C.For(text, l.to), because = C.Because(l.to, l.cont),
            details = { way.cr and string.format("Board at %s; it lands at %s.", tostring(way.from.place or way.from.name), tostring(way.to.place or way.to.name)) or "A travel spell of yours.",
                "Your hearthstone isn't counted on here: the route uses it once." } },
        point = points[1], leg = way.cr and yards(at, way.board) or 0 }
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
-- nav.finishing.order = { list of zones }, .side = the continent you were on then. (Kept with the zone being finished.)
local function store()
    local n = ns.db.nav
    n.finishing = n.finishing or {}
    return n.finishing
end

-- The way between two zones: priced once a session (zones don't move), on your continent and the other.
local between, flights = {}, -1
function WW.Forget() between = {} end
-- rows: FZ.Tally's; here(row) -> yards from where you stand. -> cost(from, zone), near(from, zone) for WW.Arrange
function WW.CostFn(me, rows, here)
    local way, list
    local function spotOf(z) return z and rows[z] and rows[z].spots[1] or nil end
    local function crossed(a, b)
        list = list or ns.crossings.List()
        local _, yd = WW.Over(a, b, list)
        return yd or ns.crossings.RIDE_BACK
    end
    local function near(from, z)
        local a, b = from and spotOf(from) or me, spotOf(z)
        if not (a and b) then return ns.crossings.RIDE_BACK end
        return a.cont == b.cont and yards(a, b) or crossed(a, b)
    end
    local function cost(from, z)
        if not from then return here(rows[z]) end
        local a, b = spotOf(from), spotOf(z)
        if not (a and b) or a.cont ~= b.cont then return near(from, z) end
        local n = 0
        for _ in pairs(ns.db.flights or NONE) do n = n + 1 end
        if n ~= flights then between, flights = {}, n end
        local key = from .. ">" .. z
        if not between[key] then
            way = way or ns.finishZone.WayFn()
            between[key] = way(a, b)
        end
        return between[key]
    end
    return cost, near
end

WW.order = nil   -- { list, there = { [zone] = cont }, rows, head, here, name(zone) } of the last gathering
WW.way = nil     -- { x = the crossing's step, legs, leg, rank, over, land, first = the next zone } of the route's steps
WW.side = nil    -- { [key] = true } the steps on this side in the last judging

-- From FZ.Hold, each gathering. rows: FZ.Tally's; o: { head = the zone being finished (nil: none is), here = the zone you're in,
-- new = quests to pick up count as something to do, me, cost = the way from where you stand }
function WW.Order(rows, o)
    WW.order = nil
    local there, cities = {}, ns.nav.IsCity
    local function work(z) return rows[z].n + (o.new and rows[z].new or 0) end
    for z, r in pairs(rows) do
        if (work(z) > 0 or z == o.head) and not cities(z) and r.spots[1] and r.spots[1].wx then there[z] = r.spots[1].cont end
    end
    local s = store()
    local cost, near = WW.CostFn(o.me, rows, o.cost)
    local was = s.order
    local list, anew = WW.Arrange(there, was, { head = o.head, cont = o.me.cont, moved = s.side ~= nil and s.side ~= o.me.cont, cost = cost, near = near, work = work })
    -- (What's away for a moment keeps its place: at a login your quests come in a few at a time.)
    if anew then s.order = { unpack(list) }
    elseif #list > 0 then
        local has, all = {}, {}
        for _, z in ipairs(list) do has[z] = true end
        local i = 1
        for _, z in ipairs(was) do
            if not has[z] then all[#all + 1] = z
            else
                while list[i] and list[i] ~= z do all[#all + 1] = list[i]; i = i + 1 end
                all[#all + 1] = z; i = i + 1
            end
        end
        while list[i] do all[#all + 1] = list[i]; i = i + 1 end
        s.order = all
    end
    s.side = o.me.cont
    WW.order = { list = list, there = there, rows = rows, head = o.head, here = o.here, cost = cost, work = work }
    return list
end
-- What comes after the zone being finished: { { zone, n, yards } }, the way from the one before it.
function WW.After()
    local w, out = WW.order, {}
    if not w then return out end
    for i, z in ipairs(w.list) do
        if z ~= w.head then out[#out + 1] = { zone = z, n = w.rows[z].n, yards = w.cost(w.list[i - 1], z) } end
    end
    return out
end
-- The zone a crossing to a continent goes for, by the last order: its steps choose which crossing (C.Waiting).
function WW.Target(cont)
    for _, z in ipairs(WW.order and WW.order.list or NONE) do if WW.order.there[z] == cont then return z end end
    return nil
end

-- Pure: what's done in passing (a bank, a trainer: no leg of its own), near the way of this stay and waiting for nothing of a
-- later leg: before the crossing. The planner had it after the crossing, where the way comes back later, and there it has no row:
-- "Bank: put 9 stack(s) away", 50 yd off the way, was off the route without a word (26.53.162). Only what's near: one far off
-- would bend the order of all the others before it's left out.
-- o: { leg, over (WW.Assign's), contOf, me, board = where the crossing is boarded (nil: a cast) } -> keys
function WW.Passing(goals, o)
    local P, byKey, late, out, spots = ns.planner, {}, {}, {}, { o.me, o.board }
    for _, g in ipairs(goals) do
        if type(g.key) == "string" then byKey[g.key] = g end
        if o.leg[g.key] == 1 then for i = 1, math.min(#g.points, WW.SPOTS) do spots[#spots + 1] = g.points[i] end end
    end
    local function near(g)
        local most = P.OptionalLimit(P.DetourOf(g), true) / 2   -- (there and back; the planner weighs it exactly)
        for _, pt in ipairs(g.points) do
            if pt.wx and pt.cont == o.me.cont then
                for _, s in ipairs(spots) do if s.wx and s.cont == pt.cont and yards(s, pt) <= most then return true end end
            end
        end
        return false
    end
    local function later(g)
        if late[g.key] ~= nil then return late[g.key] end
        late[g.key] = false   -- (two that wait for each other)
        for _, key in ipairs(g.deps or NONE) do
            local d = byKey[key]
            if d and (d.toCont ~= nil or o.over[key] or (o.leg[key] or 1) ~= 1 or o.contOf(d) ~= nil or later(d)) then late[g.key] = true break end
        end
        return late[g.key]
    end
    for _, g in ipairs(goals) do
        if type(g.key) == "string" and (g.optional or g.trainWhen == "passing") and o.leg[g.key] == nil and g.toCont == nil and not g.before and not g.anywhere and not g.blockedBy
            and not g.toHand and type(g.points) == "table" and #g.points > 0 and not ns.roundTrip.Owns(g.key) and o.contOf(g) == nil and not later(g) and near(g) then
            out[#out + 1] = g.key
        end
    end
    return out
end

-- From C.Judge, on the route's own steps: which come before the crossing. -> C.Order's hold for each crossing step
function WW.Judge(goals, me)
    WW.way = nil
    local N, w = ns.nav, WW.order
    local xs = {}
    for _, g in ipairs(goals) do if g.toCont ~= nil and type(g.key) == "string" and g.key:find("^cross:") then xs[#xs + 1] = g end end
    if #xs == 0 then return end
    local list, there = w and w.list or {}, w and w.there or {}
    local legs = WW.Legs(list, there, me.cont, w and not w.head and ns.db.nav.zoneFirst ~= false and w.here or nil)
    local function contOf(g)
        local ok, c = pcall(N.AwayCont, g, me.cont)
        return ok and c or nil
    end
    local under = ns.finishZone.Under()
    local head, here = w and w.head, N.ZoneOf(me.map)
    local function zoneOf(g) return ns.finishZone.ZoneOf(g, N.ZoneOf, head, here) end
    local own = ns.picks.Keys(goals)
    -- Which crossing is the next one: the first leg over there.
    local function next1() for i = 2, #legs do for _, x in ipairs(xs) do if x.toCont == legs[i].cont then return x end end end end
    local x = next1()
    local o = { me = me, board = x and not x.cast and x.points[1] or nil, contOf = contOf, zoneOf = zoneOf, was = WW.side, order = own,
        stays = function(g) return under[g.key] == true or (tonumber(g.urgentYards) or 0) > 0 or ns.routeMode.Ask("stays", g) == true end }
    local leg, rank, over, least = WW.Assign(goals, legs, o)
    x = x or next1() or xs[1]
    local first = legs[2] and legs[2].zones[1]
    WW.way = { x = x, legs = legs, leg = leg, rank = rank, least = least, over = over, land = x.land, order = own, me = me }
    WW.side = {}
    for key, i in pairs(leg) do if i == 1 then WW.side[key] = true end end
    local hold = { keys = {}, far = {}, farList = {}, over = over, n = 0 }
    for _, g in ipairs(goals) do
        if leg[g.key] == 1 then hold.keys[#hold.keys + 1] = g.key
        elseif leg[g.key] and contOf(g) == nil then
            hold.far[g.key] = true
            hold.farList[#hold.farList + 1] = g.key
        end
    end
    hold.n = #hold.farList
    hold.passing = WW.Passing(goals, { leg = leg, over = over, contOf = contOf, me = me, board = o.board })
    hold.why = first and string.format("%s is the sooner done, and the route comes back for the rest", tostring(N.ZoneNameOf(first))) or "the route comes back for the rest"
    for _, c in ipairs(xs) do
        if c == x then c.hold = hold
        else
            -- (A third continent: after the next crossing.)
            local keys = { x.key }
            for _, k in ipairs(hold.keys) do keys[#keys + 1] = k end
            c.hold = { keys = keys, far = {}, farList = {}, over = {}, n = 0, why = hold.why }
        end
    end
end

-- What the steps of the legs after the first look like, as a string: the same, and their rows are too.
local function sigOf(legs, at)
    local out = { string.format("%s:%.0f:%.0f", tostring(at.cont), at.wx, at.wy) }
    for _, l in ipairs(legs) do
        out[#out + 1] = "|" .. tostring(l.cont)
        for _, s in ipairs(l.steps) do
            local p = s.goal.points[1]
            out[#out + 1] = string.format("%s/%d/%.0f/%s/%s", s.goal.key, #s.goal.points, p and p.wx or 0, tostring(s.rank or s.least), tostring(s.own))
        end
    end
    return table.concat(out, " ")
end
local kept = {}   -- { sig, rows, lost }

-- Quest things to take out of the bank that only a step after the crossing needs: at the bank that costs least on the way
-- there, on that side (BankFetch.lua's rule; the planner has done the ones its own part needs). land: where the crossing lands.
function WW.Fetch(plan, goals, me, land)
    local BF, on = ns.bankFetch, {}
    for _, s in ipairs(plan) do on[s.goal.key] = true end
    local over = plan[plan.tailAt - 1].point
    local function lands(pt) return pt == over and land or pt.lands or pt end
    for _, g in ipairs(goals) do
        if g.toHand and not on[g.key] and not g.blockedBy and BF.NeededAt(plan, g.key) then
            local at, bank, cost = BF.Place(plan, g, me, { lands = lands, far = function(a, b) return yards(lands(a), b) end })
            if at and at >= plan.tailAt then
                table.insert(plan, at, { goal = g, point = bank, tail = true })
                local cum = plan[at - 1].cum or 0
                for i = at, #plan do
                    if i <= at + 1 then plan[i].leg = yards(lands(plan[i - 1].point), plan[i].point) end
                    cum = cum + plan[i].leg
                    plan[i].cum = cum
                end
                if plan.left then plan.left[g.key] = nil end
                for _, r in ipairs(BF.last) do if r.key == g.key then r.at, r.bank, r.cost = at, bank, cost end end
            end
        end
    end
end

-- The route's plan is made: what it has after the crossing is put in its leg, and the legs after the first come behind it.
-- (Also for a plan that's kept while its steps are gathered again.) plan: changed in place.
function WW.Rows(plan, goals)
    local w = WW.way
    if type(plan) ~= "table" then return end
    for i = #plan, 1, -1 do if plan[i].tail then table.remove(plan, i) end end
    plan.tailAt, plan.headCum = nil, nil
    if not (w and w.land and w.land.wx) then return end
    local cut
    for i, s in ipairs(plan) do if s.goal.key == w.x.key then cut = i break end end
    if not cut then return end
    -- After the crossing in the planner's order: a step that follows you comes before it, the rest go in their leg.
    local put, onHead = {}, {}
    for i = #plan, cut + 1, -1 do
        local s = table.remove(plan, i)
        if s.goal.anywhere then table.insert(plan, cut, s); cut = cut + 1 else put[s.goal.key] = true end
    end
    for _, s in ipairs(plan) do onHead[s.goal.key] = true end
    plan.behind = plan.behind or {}   -- (kept with the plan: it's put together again when the steps are gathered)
    for key in pairs(put) do plan.behind[key] = true end
    plan.headCum = plan[cut] and plan[cut].cum
    local legs, at = {}, {}
    for i = 2, #w.legs do legs[i - 1] = { cont = w.legs[i].cont, steps = {}, to = w.legs[i].zones[1] and ns.nav.ZoneNameOf(w.legs[i].zones[1]) or nil } end
    for _, g in ipairs(goals) do
        local k = w.leg[g.key]
        if k and not onHead[g.key] then
            if k == 1 and put[g.key] then   -- (you've set off: what was still to do here comes with the next stay here)
                for i = 2, #w.legs do if w.legs[i].cont == w.legs[1].cont then k = i break end end
                if k == 1 then
                    if not at.back then legs[#legs + 1] = { cont = w.legs[1].cont, steps = {} }; at.back = #legs + 1 end
                    k = at.back
                end
            end
            if k > 1 then table.insert(legs[k - 1].steps, { goal = g, rank = w.rank[g.key], least = w.least[g.key], own = w.order and w.order[g.key] or nil }) end
        end
    end
    local sig = sigOf(legs, w.land)
    if kept.sig ~= sig then
        local C = ns.crossings
        local list, spells = C.List(), {}
        for _, s in ipairs(C.Spells()) do spells[#spells + 1] = s end
        local rows, lost = WW.Tail(legs, w.land, function(a, b) return WW.Over(a, b, list, spells) end)
        kept = { sig = sig, rows = rows, lost = lost }
    end
    local byKey, cum = {}, plan.headCum or 0
    for _, g in ipairs(goals) do byKey[g.key] = g end
    if #kept.rows > 0 then plan.tailAt = #plan + 1 end
    for _, r in ipairs(kept.rows) do
        cum = cum + r.leg
        plan[#plan + 1] = { goal = byKey[r.goal.key] or r.goal, point = r.point, leg = r.leg, cum = cum, tail = true }
        if plan.left then plan.left[r.goal.key] = nil end
    end
    if plan.left then for _, key in ipairs(kept.lost) do plan.left[key] = { code = "sea" } end end
    if plan.tailAt then WW.Fetch(plan, goals, w.me, w.land) end
    WW.NoteOff(plan, goals, w)
    if ns.areas then ns.areas.Unfold(plan) end
end
-- Pure: what the planner had behind the crossing, or belongs in a later leg, and has no row after all says so (WhyOff.lua).
function WW.NoteOff(plan, goals, w)
    local on = {}
    for _, s in ipairs(plan) do on[s.goal.key] = true end
    for _, g in ipairs(goals) do
        local key = g.key
        if on[key] then
            if plan.left and plan.left[key] and plan.left[key].code == "over" then plan.left[key] = nil end
        elseif (plan.behind and plan.behind[key] or (w.leg[key] or 0) > 1) and not (plan.left and plan.left[key]) then
            plan.left = plan.left or {}
            plan.left[key] = { code = "over", key = w.x.key }
        end
    end
end
-- Pure: the plan up to where the legs after the first begin: what the planner made, for whoever compares two of them.
function WW.HeadYards(plan)
    local last = plan and plan[#plan]
    return plan and tonumber(plan.headCum) or last and tonumber(last.cum) or nil
end

-------------------------------------------------------------------------------
-- Words
-------------------------------------------------------------------------------
-- Why a step comes where it does, when it's in another zone than the one being finished. Pure.
--   i: { to = its zone's name, from = the zone being finished, done = it's a finished quest's hand-in, more = others in the same zone }
function WW.Why(i)
    if not (i.to and i.from) or i.to == i.from then return nil end
    local more = i.more > 0 and string.format(", one trip with %d other%s there", i.more, i.more == 1 and "" or "s") or ""
    if i.done then return string.format("It's handed in in %s: after the rest of %s%s.", i.to, i.from, more) end
    return string.format("It's in %s: after the rest of %s%s.", i.to, i.from, more)
end
function WW.WhyOf(goal)
    local w, FZ, N = WW.order, ns.finishZone, ns.nav
    local quest, new = FZ.QuestOf(goal.key)
    local head = w and (w.head or w.here)
    if not (quest and not new and head and w.there[head] ~= nil and (w.rows[head].n > 0 or w.rows[head].new > 0)) then return nil end
    local z = FZ.ZoneOf(goal, N.ZoneOf, head)
    local r = z and z ~= head and w.there[z] ~= nil and w.rows[z]
    if not r then return nil end
    return WW.Why({ to = N.ZoneNameOf(z), from = N.ZoneNameOf(head), done = goal.finished and goal.key:find(":done$") ~= nil, more = r.n - (r.ids[quest] and 1 or 0) })
end
ns:Register("stepNote", "whole way", { order = 6, lines = function(goal)
    local line = WW.WhyOf(goal)
    return line and { line } or nil
end })

-- For the diagnostics ("--- zones").
function WW.Lines()
    local w, N = WW.order, ns.nav
    if not w then return {} end
    local names = {}
    for i, z in ipairs(w.list) do names[i] = string.format("%s %d%s", tostring(N.ZoneNameOf(z)), w.work(z), i > 1 and w.there[z] ~= w.there[w.list[i - 1]] and " (over the sea)" or "") end
    local out = { "  the whole way: " .. (#names > 0 and table.concat(names, " > ") or "no zone has anything of yours to do") }
    local p, x = N.plan, WW.way
    if x then
        out[#out + 1] = string.format("    %s after %d step(s) here; %d row(s) after it%s", tostring(x.x.text), x.x.hold and #x.x.hold.keys or 0, p and p.tailAt and #p - p.tailAt + 1 or 0,
            #(kept.lost or NONE) > 0 and string.format(", no way to %d", #kept.lost) or "")
    end
    return out
end

ns:Register("testAside", "whole way", { of = function() return WW end, none = { "order", "way", "side" } })
