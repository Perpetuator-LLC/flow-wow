-------------------------------------------------------------------------------
-- Flow - Nav/HearthWhere.lua
-- Which inn your hearthstone is worth most at (Hearthstone suggestions).
--
-- "Should we also have a checkmark in the route options for `Hearthstone suggestions` where flow could suggest
-- the optimal place for me to place my hearth? should I put it in TB when I get there since heading to STV
-- afterwards?" Flying to Thunder Bluff before crossing the sea, with 22 of 28 quests done next in the Eastern
-- Kingdoms. Until now the step was only ever about the inn of the zone you stood in.
--
-- What a hearthstone saves on a step is the way there from wherever else your route has you, less the cast and
-- the way there from the inn. So for every inn you can use, over the steps ahead (your route's and the ones that
-- wait across the sea):
--     saves = the way to the step without the stone - (the cast + the way from the inn)
-- "Without the stone" is by what you really have: on foot by the ways between zones, the flights the game has
-- shown you, zeppelins and boats, and your own travel spells and rides (Crossings.lua C.Onward, Transit.lua
-- T.Cost, Rides.lua). That's why an inn a spell of yours already gives you is worth little: a druid gets back to
-- Thunder Bluff by Teleport: Moonglade and the druids' flight, so the stone would save next to nothing there.
-- (A shaman's Astral Recall goes to the same home, more often: it changes no inn's place on the list.)
--
-- And now and then you go somewhere that isn't on the list (to train, to sell, home by the stone you have): the way
-- back from there counts too, taken from your home now. Without it, somebody whose every step is round the Crossroads
-- with their home still in Mulgore was told the stone "saves little" there.
--
-- Steps sooner on your way count more than later ones; a finished quest's hand-in counts half (you go there once).
-- A city or a hub town (bank, flight master, boat) goes before a village that's otherwise about as good.
--
-- W.Matrix, W.Rank and W.Better are pure: the steps and the travel answers come in. W.Look asks the game, a piece
-- a frame (Nav.lua N.Sliced, through the hearth step's own slices), and its answer is kept until your steps,
-- your home, or where you are change (W.Fresh).
-------------------------------------------------------------------------------

local _, ns = ...
local W = {}
ns.hearthWhere = W

local dist = ns.api.Dist

W.ROUND = 3000        -- yards, straight: a step this close to an inn is "round it"
W.PLACE = 400         -- steps this close together are one place to go to
W.PLACES = 14         -- places weighed at most (the rest join the nearest of them)
W.SOON = 6000         -- yards of travel from where you start: a step that far counts half
W.READY, W.PICKUP, W.LATER = 0.5, 0.5, 0.5   -- a finished hand-in, a quest to pick up, a step in a zone you haven't ticked
W.CAST = 140          -- the hearthstone's cast and loading screen, in running yards (20 s)
W.RIDE = 240          -- seconds: a zeppelin or boat and the usual wait (as the Grom'gol zeppelin's, Crossings.lua)
W.TRIP = 0.5          -- a trip away (to train, to sell, by the stone you have): counts as this share of all your steps
W.HUB = 1.15          -- a city's or hub town's share more
W.ON_WAY = 1500       -- yards of travel from where you land (or are): an inn further is out of your way
W.BESIDE = 800        -- yards of travel from you: an inn that close is one you are at, whatever zone it is in
W.SLICE_MS = 3        -- milliseconds a frame it may take of the route's refresh
W.MANY = 5            -- steps round an inn that say you're questing from it, whatever you've accepted there
W.KEEP = 60           -- seconds an answer is kept while you travel (four times as far)
W.MOVED = 500         -- yards you may move before it's asked again

-- Pure: a step whose quest is done and only has to be handed in, or that is a quest to pick up. (What it waits for by its
-- own: the order a crossing puts on it for a plan, Crossings.lua C.Order, isn't the quest's.)
function W.Ready(g)
    if g.key:find("^pickup:") then return true end
    if g.finished then return true end
    local deps = g.deps
    if g.crossDeps ~= nil and deps == g.crossDeps then deps = g.crossBase end
    return g.key:find("^%d+:done$") ~= nil and #(deps or {}) == 0
end
-- Pure: how much a step says about where you'll be, or nil when it says nothing. later: in a zone you haven't ticked.
function W.Weight(g, later)
    if type(g) ~= "table" or type(g.key) ~= "string" or g.optional or g.along then return nil end
    -- (A step that's only held because it, or what it waits for, is across the sea is still ahead: N.HoldForAway.)
    if g.blockedBy and not (g.awayRoot or g.awayHeld) then return nil end
    local w
    if g.key:find("^%d+:done$") then w = W.Ready(g) and W.READY or 1
    elseif g.key:find("^%d+:") or g.key:find("^dungeon:") then w = 1
    elseif g.key:find("^pickup:") then w = W.PICKUP end
    return w and later and w * W.LATER or w
end

-- Pure: the steps as places to go to. steps: { { key, w, pt = { cont, wx, wy, map }, ready, city } }
-- -> { { pt, w, n = steps, keys } }, the ones that count most first
function W.Places(steps, reach, most)
    local list = {}
    for _, s in ipairs(steps or {}) do list[#list + 1] = s end
    table.sort(list, function(a, b) if a.w ~= b.w then return a.w > b.w end return a.key < b.key end)
    local out = {}
    for _, s in ipairs(list) do
        local at, d
        for _, p in ipairs(out) do
            if p.pt.cont == s.pt.cont then
                local yd = dist(p.pt.wx, p.pt.wy, s.pt.wx, s.pt.wy)
                if (yd <= (reach or W.PLACE) or #out >= (most or W.PLACES)) and (not d or yd < d) then at, d = p, yd end
            end
        end
        if not at and #out < (most or W.PLACES) + 4 then   -- (a continent's first place, past the most)
            at = { pt = s.pt, w = 0, n = 0, keys = {} }
            out[#out + 1] = at
        end
        if at then
            at.w, at.n = at.w + s.w, at.n + 1
            at.keys[#at.keys + 1] = s.key
        end
    end
    return out
end

-- Pure but for `pause` (N.Sliced's; nil: in one go): what each step's place costs without the stone, and from each inn.
--   inns: { { key, spot = { cont, wx, wy, map } } }; cost(a, b) -> yards of running, or nil (no way known)
--   trip: the spot a trip away starts back from (your home now), or nil
--   -> { base = { [place] = yards }, from = { [inn key] = { [place] = yards } } }
function W.Matrix(inns, places, cost, pause, trip)
    local m, all = { base = {}, from = {} }, 0
    for _, p in ipairs(places) do all = all + p.w end
    for j, p in ipairs(places) do
        local sum, share = 0, 0
        for k, q in ipairs(places) do
            if j ~= k then
                local yd = cost(q.pt, p.pt)
                if yd then sum, share = sum + yd * q.w, share + q.w end
                if pause then pause() end
            end
        end
        local back = trip and cost(trip, p.pt)
        if back then sum, share = sum + back * all * W.TRIP, share + all * W.TRIP end
        m.base[j] = share > 0 and sum / share or nil
    end
    for _, inn in ipairs(inns) do
        local row = {}
        for j, p in ipairs(places) do
            row[j] = cost(inn.spot, p.pt)
            if pause then pause() end
        end
        m.from[inn.key] = row
    end
    return m
end

-- Pure: the inns, best first. steps, places, m: as above; start: { [place] = yards from where you start } (nil: all
-- count alike); reach: { [inn key] = yards from where you start }.
-- -> { { key, inn, score, round = steps round it, open = those outside a city, saves = yards saved on them, reach } }
function W.Rank(inns, steps, places, m, start, reach)
    local out = {}
    for _, inn in ipairs(inns) do
        local row, score = m.from[inn.key] or {}, 0
        for j, p in ipairs(places) do
            -- (One place alone: the way there from where you start.)
            local base, from = m.base[j] or (start and start[j]), row[j]
            if base and from then
                local gain = base - (W.CAST + from)
                if gain > 0 then
                    local far = start and (start[j] or W.SOON * 3) or 0
                    score = score + gain * p.w / (1 + far / W.SOON)
                end
            end
        end
        local e = { key = inn.key, inn = inn, round = 0, open = 0, reach = reach and reach[inn.key] or nil }
        local sum, n = 0, 0
        local placeOf = {}
        for j, p in ipairs(places) do for _, k in ipairs(p.keys) do placeOf[k] = j end end
        for _, s in ipairs(steps) do
            if s.pt.cont == inn.spot.cont and dist(s.pt.wx, s.pt.wy, inn.spot.wx, inn.spot.wy) <= W.ROUND then
                e.round = e.round + 1
                if not s.city then e.open = e.open + 1 end
                local j = placeOf[s.key]
                local base = j and (m.base[j] or (start and start[j]))
                if base and row[j] then sum, n = sum + math.max(0, base - W.CAST - row[j]), n + 1 end
            end
        end
        e.saves = n > 0 and sum / n or 0
        e.score = score * (inn.hub and W.HUB or 1)
        out[#out + 1] = e
    end
    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.key < b.key
    end)
    return out
end
-- Pure: an inn's line of that list.
function W.Of(ranked, key)
    for i, e in ipairs(ranked or {}) do if e.key == key then return e, i end end
end

-- Pure: is it worth moving your home from `home` to `here` (lines of W.Rank; home nil: not an inn Flow can weigh)?
-- o: { min = yards it must save, least = steps round it, times = how clear the lead, near = yards between the two
-- (nil: unknown or far), promised = the crossing's card named this inn }
-- -> true, or false and why
function W.Better(here, home, o)
    local H = ns.hearth
    local least, times = o.least or H.LEAD_MIN, o.times or H.LEAD_TIMES
    if not here then return false, "Flow can't weigh it (no steps ahead, or no way known to them)" end
    if here.round < least then
        return false, string.format("only %d of your steps ahead %s round it (%d needed)", here.round, here.round == 1 and "is" or "are", least)
    end
    -- "It's kind of weird to quest in a city": a city's steps are errands, so it takes more of them outside it.
    if here.inn.city and here.open < H.CITY_STEPS then
        return false, string.format("only %d of your steps ahead are round it outside the city (a city's inn needs %d)", here.open, H.CITY_STEPS)
    end
    if here.saves < (o.min or 0) then
        return false, "it would save you little: you get back there without it"
    end
    local mine = home and home.score or 0
    if o.near and o.near <= H.CITY_REACH and home then
        -- Two inns next door to each other: the city or hub town, never back and forth.
        if home.inn.hub and not here.inn.hub then return false, "your home is a bigger town close by" end
        if here.inn.hub and not home.inn.hub and here.score >= mine * 0.8 then return true end
    end
    if o.promised then times = 1 end
    if here.score < mine * times then
        return false, here.score <= mine and "your home saves you more" or "not clearly better than your home"
    end
    return true
end

-- Pure: the one line on a crossing's card. e: the inn's line of W.Rank.
function W.CrossingLine(e)
    return string.format("Set your hearthstone in %s when you get there: %d of your steps %s round it.", tostring(e.inn.town), e.round, e.round == 1 and "is" or "are")
end
-- Pure: why this inn, what it saves, what you'd lose: the step's card. home: your home's line (or nil); bind: what
-- the game calls your home; fmt(seconds) -> words.
function W.CardLines(e, home, bind, speed, fmt)
    local out = { string.format("%d of your steps ahead %s round %s%s.", e.round, e.round == 1 and "is" or "are", tostring(e.inn.town),
        e.inn.hub and ", a town with a bank and ways to travel" or "") }
    if e.saves > 0 and speed and speed > 0 then
        out[#out + 1] = string.format("Coming from elsewhere, the hearthstone here saves about %s on the way to one of them.", (tostring(fmt(e.saves / speed)):gsub("^~", "")))
    end
    local where = tostring(home and home.inn.town or bind or "your inn")
    if home then out[#out + 1] = string.format("%s, your home now: %s left there.", where, home.round == 0 and "no steps" or (home.round .. (home.round == 1 and " step" or " steps")))
    else out[#out + 1] = string.format("Your home now: %s.", where) end
    return out
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------

-- The travel answers: cost(a, b) -> yards of running between two spots ({ cont, wx, wy, map }), across the sea by the
-- crossings you may take, and by your own travel spells; nil when nothing Flow knows joins them. Asked once a pair.
-- on(land, t) -> { yards } (C.OnwardFn); list: C.List(); lands: where your travel spells land; rideYards: a crossing's.
-- (26.53.33) The second thing it gives is the crossing that way takes ({ cr = its entry, to = the end you land at }), or nil.
function W.CostFn(on, list, lands, rideYards, castYards)
    local kept = {}
    local function ground(a, b)
        if a.cont ~= b.cont then return nil end
        local row = kept[a]
        if not row then row = {}; kept[a] = row end
        if row[b] == nil then
            local ok, way = pcall(on, a, b)
            row[b] = ok and type(way) == "table" and tonumber(way.yards) or dist(a.wx, a.wy, b.wx, b.wy)
        end
        return row[b]
    end
    return function(a, b)
        local best, by = ground(a, b), nil
        if not best then
            for _, e in ipairs(list or {}) do
                for i = 1, 2 do
                    local board, land = i == 1 and e.a or e.b, i == 1 and e.b or e.a
                    if board and land and board.cont == a.cont and land.cont == b.cont then
                        local yd = ground(a, board) + rideYards + ground(land, b)
                        if not best or yd < best then best, by = yd, { cr = e.cr, to = e.cr and (i == 1 and e.cr.b or e.cr.a) or nil } end
                    end
                end
            end
        end
        for _, l in ipairs(lands or {}) do
            local g = ground(l, b)
            if g and (not best or castYards + g < best) then best, by = castYards + g, nil end
        end
        return best, by
    end
end

local function spotOf(pt)
    local N = ns.nav
    if not (N and N.ToWorld and pt and pt.map) then return nil end
    local ok, cont, wx, wy = pcall(N.ToWorld, N, pt.map, pt.x, pt.y)
    return ok and cont ~= nil and wx and { cont = cont, wx = wx, wy = wy, map = pt.map } or nil
end

-- The inns you can use, each with its spot: the ones Flow knows by name and those you've learned (P:Points gives
-- no place for the other faction's).
W.INNS_KEEP = 600   -- seconds
local innSpots, innAt = nil, 0
function W.Inns(pause)
    local now = GetTime()
    if innSpots and now - innAt < W.INNS_KEEP then return innSpots end
    local out, seen = {}, {}
    for key, inn in ns:Each("innkeeper") do
        local ok, pts = pcall(ns.places.Points, ns.places, inn.name)
        local spot = ok and pts and spotOf(pts[1])
        if spot and not seen[inn.name] then
            seen[inn.name] = true
            out[#out + 1] = { key = key, name = inn.name, town = inn.town, zone = inn.zone, city = inn.city, hub = inn.city or inn.hub or nil, spot = spot }
        end
        if pause then pause() end   -- (a name can take the quest data a moment)
    end
    table.sort(out, function(a, b) return a.key < b.key end)
    innSpots, innAt = out, now
    return out
end
function W.Forget() innSpots, W.now = nil, nil end

-- The steps ahead: your route's, and the ones that wait for a crossing. -> { { key, w, pt, ready, city, text } }
function W.Steps()
    local N = ns.nav
    local me = N and N.PlayerPos and N:PlayerPos()
    local out, seen = {}, {}
    local function add(list)
        for _, g in ipairs(list or {}) do
            local pt
            for _, p in ipairs(type(g) == "table" and g.points or {}) do
                local s = p.wx and p.cont ~= nil and p or spotOf(p)
                if s then pt = s break end
            end
            if pt and not seen[g.key] then
                local zone = pt.map and N.ZoneOf and N.ZoneOf(pt.map) or nil
                local later = me and pt.cont == me.cont and zone and N.ZoneOn and not N.ZoneOn(zone)
                local w = W.Weight(g, later)
                if w then
                    seen[g.key] = true
                    out[#out + 1] = { key = g.key, w = w, ready = W.Ready(g) or nil, pt = { cont = pt.cont, wx = pt.wx, wy = pt.wy, map = pt.map },
                                      city = N.IsCity and N.IsCity(zone) or nil }
                end
            end
        end
    end
    add(N and N:Goals())
    local waiting = {}   -- (a new quest that waits doesn't count: LeanLog.lua)
    for _, g in ipairs(N and N.blockedGoals or {}) do if not g.leanHeld then waiting[#waiting + 1] = g end end
    add(waiting)
    return out
end

-- Pure: what an answer was worked out for, as one word: the steps and what each counts, your home, the flights you
-- know, the crossings on your route (C.last).
function W.Sig(steps, bind, gen, crossings)
    local keys = {}
    for _, s in ipairs(steps) do keys[#keys + 1] = s.key .. "=" .. s.w end
    for _, g in ipairs(crossings or {}) do
        if g.toCont ~= nil then keys[#keys + 1] = "to" .. tostring(g.toCont) .. ":" .. tostring(g.crossing or (g.cast and g.cast.spell)) end
    end
    table.sort(keys)
    return tostring(bind) .. "|" .. tostring(gen) .. "|" .. table.concat(keys, ",")
end
-- Pure: is a kept answer still good? now: seconds; me: your spot.
function W.Fresh(kept, sig, now, me)
    if not (type(kept) == "table" and kept.sig == sig and me and kept.me and kept.me.cont == me.cont) then return false end
    local moved = dist(kept.me.wx, kept.me.wy, me.wx, me.wy)
    local age = now - kept.at
    return age < W.INNS_KEEP and (moved <= W.MOVED or (age < W.KEEP and moved <= W.MOVED * 4))
end

-- Work it out: { sig, at, me, home, ranked (from where you stand), over = { [continent] = ranked from where your
-- crossing lands } }. pause: N.Sliced's.
function W.Look(pause)
    local N, H, C, T = ns.nav, ns.hearth, ns.crossings, ns.transit
    local me = N and N.PlayerPos and N:PlayerPos()
    if not (me and me.wx and me.cont ~= nil and C and C.OnwardFn) then return nil end
    local steps = W.Steps()
    local bind = GetBindLocation and GetBindLocation() or nil
    local FN = ns.flightNet
    local sig = W.Sig(steps, bind, FN and FN.gen, C.last)
    if W.Fresh(W.now, sig, GetTime(), me) then return W.now end
    local out = { sig = sig, at = GetTime(), me = { cont = me.cont, wx = me.wx, wy = me.wy, map = me.map }, bind = bind, home = H:Home(bind), steps = steps, ranked = {}, over = {} }
    if #steps == 0 then W.now = out return out end
    local speed = (N.RUN_SPEED or 7)
    local lands = {}
    local okS, mine = pcall(function() return ns.travelSpells.Mine() end)
    for _, s in ipairs(okS and mine or {}) do lands[#lands + 1] = spotOf({ map = s.map, x = 0.5, y = 0.5 }) end
    local list = C.List()
    local cost = W.CostFn(C.OnwardFn(), list, lands, W.RIDE * speed, (T.CAST + T.LOAD) * speed)
    -- Only inns with a step of yours round them can win; and your home, to weigh them against.
    local inns = {}
    for _, inn in ipairs(W.Inns(pause)) do
        local near = inn.key == out.home
        for _, s in ipairs(steps) do
            if near then break end
            near = s.pt.cont == inn.spot.cont and dist(s.pt.wx, s.pt.wy, inn.spot.wx, inn.spot.wy) <= W.ROUND
        end
        if near then inns[#inns + 1] = inn end
    end
    if pause then pause() end
    local places = W.Places(steps)
    -- The trip away: back from your home now; a home Flow has no place for, from the city nearest you.
    local trip, tripD
    for _, inn in ipairs(W.Inns()) do
        if inn.key == out.home then trip = inn.spot break end
        local d = inn.city and inn.spot.cont == me.cont and dist(me.wx, me.wy, inn.spot.wx, inn.spot.wy)
        if d and (not tripD or d < tripD) then trip, tripD = inn.spot, d end
    end
    local m = W.Matrix(inns, places, cost, pause, trip)
    local function rankFrom(spot)
        local start, reach = {}, {}
        for j, p in ipairs(places) do start[j] = cost(spot, p.pt); if pause then pause() end end
        for _, inn in ipairs(inns) do reach[inn.key] = cost(spot, inn.spot); if pause then pause() end end
        return W.Rank(inns, steps, places, m, start, reach)
    end
    out.ranked = rankFrom(out.me)
    -- Where each crossing on your route lands.
    for _, g in ipairs(C.last or {}) do
        if g.toCont ~= nil then
            local land
            for _, e in ipairs(list) do
                if e.key == g.crossing then land = (e.a.cont == g.toCont and e.a) or (e.b.cont == g.toCont and e.b) or nil end
            end
            if g.cast and g.cast.kind == "spell" then
                for i, s in ipairs(okS and mine or {}) do if s.name == g.cast.spell then land = lands[i] end end
            end
            if land then out.over[g.toCont] = rankFrom(land) end
        end
    end
    W.now = out
    return out
end

-- Pure: of the steps you go to quest at (not a finished hand-in, not inside a city) within W.ROUND of either inn, how
-- many are nearer `here`, how many nearer `home` (lines of W.Rank; home nil: none). H.Nearer does the counting.
function W.Work(steps, here, home)
    local goals = {}
    for _, s in ipairs(steps) do
        if not s.ready and not s.city then goals[#goals + 1] = { key = "0:1", points = { s.pt } } end
    end
    return ns.hearth.Nearer(goals, here, home, function(e, pt)
        if not e or e.inn.spot.cont ~= pt.cont then return nil end
        local d = dist(e.inn.spot.wx, e.inn.spot.wy, pt.wx, pt.wy)
        return d <= W.ROUND and d or nil
    end, W.ROUND)
end

local function round1(yd) return yd and string.format("%d", math.floor(yd / 10 + 0.5) * 10) or "?" end
-- How many yards two inns are apart (nil: another continent).
local function apart(a, b)
    return a and b and a.inn.spot.cont == b.inn.spot.cont and dist(a.inn.spot.wx, a.inn.spot.wy, b.inn.spot.wx, b.inn.spot.wy) or nil
end
W.Apart = apart
-- Is the inn `key` clearly better than your home, by the answer kept? ranked: the list to go by (nil: from where you
-- stand). -> its line, your home's line, true / false, why
function W.Judge(key, ranked, promised)
    local now, H, N = W.now, ns.hearth, ns.nav
    if not now then return nil, nil, false, "not worked out yet" end
    ranked = ranked or now.ranked
    local here, home = W.Of(ranked, key), now.home and W.Of(ranked, now.home) or nil
    local ok, why = W.Better(here, home, { min = H.MIN_SAVE * (N.RUN_SPEED or 7), near = apart(here, home), promised = promised })
    return here, home, ok, why
end

-- The best inn you'd come by where a crossing lands: the line for its card. -> the inn's line, or nil and why
function W.ForCrossing(cont)
    local now = W.now
    local ranked = now and now.over[cont]
    if not ranked then return nil, "not worked out yet" end
    local said
    for _, e in ipairs(ranked) do
        if e.inn.spot.cont == cont and e.key ~= now.home and e.reach and e.reach <= W.ON_WAY then
            local _, _, ok, why = W.Judge(e.key, ranked)
            if ok then return e end
            said = said or string.format("%s: %s", tostring(e.inn.town), tostring(why))
        end
    end
    return nil, said or "no inn with steps of yours round it close to where you land"
end

-- The crossing step's card (Crossings.lua asks every "crossingNote"). What it named is remembered: once you're
-- there, the step for that inn keeps the word.
ns:Register("crossingNote", "hearthstone", function(goals)
    local H = ns.hearth
    if not (H and H.On() and ns.nav:Includes("hearth")) then return end
    for _, g in ipairs(goals or {}) do
        if g.toCont ~= nil and g.details then
            local e = W.ForCrossing(g.toCont)
            if e then
                g.details[#g.details + 1] = W.CrossingLine(e)
                ns.db.hearth.promised = { key = e.key, at = time() }
            end
        end
    end
end)
W.PROMISE = 3 * 3600   -- seconds the crossing's word stands
function W.Promised(key)
    local p = ns.db and ns.db.hearth and ns.db.hearth.promised
    return type(p) == "table" and p.key == key and time() - (p.at or 0) <= W.PROMISE
end
ns:PerCharacter("hearth.promised")

-- The diagnostics' "hearthstone" section: the best three inns with their numbers, and why there's a step or not.
function W.Lines()
    local H = ns.hearth
    local out = { H.Line() }
    out[#out + 1] = "  suggestions: " .. (H.On() and "on" or "off") .. "; the step: " .. (H.offered and "offered for " .. tostring(H.offered.key) or "none" .. (H.why and "" or " (no inn beside you that isn't your home)"))
    local now = W.now
    if not now then out[#out + 1] = "  the inns: not worked out yet" return out end
    local function list(title, ranked)
        out[#out + 1] = string.format("  %s, %d step%s ahead:%s", title, #now.steps, #now.steps == 1 and "" or "s", #ranked == 0 and " no inn has steps round it" or "")
        local shown = 0
        for i, e in ipairs(ranked) do
            if shown < 3 or e.key == now.home then
                shown = shown + 1
                local _, _, ok, why = W.Judge(e.key, ranked, W.Promised(e.key))
                out[#out + 1] = string.format("    %d. %s%s: %d round it (%d outside a city), saves ~%s yd to one of them, score %d, %s yd away%s", i, tostring(e.inn.town),
                    e.key == now.home and " (your home)" or "", e.round, e.open, round1(e.saves), math.floor(e.score), round1(e.reach),
                    e.key == now.home and "" or (ok and "; clearly better than your home" or "; no: " .. tostring(why)))
            end
        end
    end
    list("from where you are", now.ranked)
    for cont, ranked in pairs(now.over) do
        list("from where you'd land in " .. tostring(ns.crossings.NAMES[cont] or cont), ranked)
        local e, why = W.ForCrossing(cont)
        out[#out + 1] = "    on the crossing's card: " .. (e and W.CrossingLine(e) or "nothing (" .. tostring(why) .. ")")
    end
    local p = ns.db.hearth.promised
    if type(p) == "table" then out[#out + 1] = "  named on a crossing's card: " .. tostring(p.key) .. (W.Promised(p.key) and "" or " (long ago)") end
    return out
end
