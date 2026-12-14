-- The flight network as the game flies it (0.35.625).
--
-- "Make it work like you were at a flight master ... click on the one, and
-- then they can hover over any other one, and it shows the route that it's
-- going to take from flight master A to B to C to D." Flow's world map drew
-- a straight line between any two flight paths you have (Zoram'gar to Sun
-- Rock), but the game flies that one through the Crossroads. Each time you
-- open a flight map the game says, for every place you can fly to, the stops
-- on the way (GetNumRoutes, TaxiGetNodeSlot). Flow keeps:
--   ns.db.flightRoutes (per character, it depends on the paths you have):
--     [from][to] = { from, stop, ..., to }, the game's own answer;
--   ns.db.flightHops (the whole account, it's the game's map): [a][b] = true
--     for each two flight masters a flight goes between without a stop.
-- From another flight master than the ones you've opened a map at, the route
-- is the shortest way over the connections Flow has seen, through flight
-- paths you have (marked a guess). The world map (MapFlights.lua) draws it,
-- and flight times (Nav.lua N.FlightSeconds) are guessed along it.

local _, ns = ...
local FN = {}
ns.flightNet = FN

ns:OnLoad(function(saved)
    saved.flightHops = saved.flightHops or {}
    saved.flightRoutes = saved.flightRoutes or {}
    saved.flightHopSeen = saved.flightHopSeen or {}   -- (0.35.959) [FN.HopKey(a, b)] = { at, by, check, secs, guess, long }: FN.Learn, FN.NoteFlown
end)
ns:PerCharacter("flightRoutes")

FN.gen = 0   -- bumped when Flow learns something: the kept answers are worked out again

local function dist(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end

-- Pure: remember what one flight map said. hops, routes: the saved tables;
-- from: the flight master whose map it is; list: { [to] = { from, ..., to } }.
-- The row of `from` is replaced (the game's answer now), connections only
-- added. -> how many connections were new
-- (0.35.959) seen, meta: how each connection was read (saved.flightHopSeen, FN.HopKey): when, at which flight
-- map, and whether the game's two answers for that route agreed (meta.check[to], FN.PathOf). What a
-- flight of it took (rec.secs, rec.guess, rec.long: FN.NoteFlown) is kept across readings.
function FN.Learn(hops, routes, from, list, seen, meta)
    if not (hops and routes and from and type(list) == "table") then return 0 end
    local new = 0
    local function link(a, b)
        if a == b then return end
        hops[a] = hops[a] or {}
        if not hops[a][b] then hops[a][b] = true; new = new + 1 end
    end
    local row = {}
    for to, path in pairs(list) do
        if type(path) == "table" and #path >= 2 and path[1] == from and path[#path] == to then
            local copy = {}
            for i, name in ipairs(path) do copy[i] = name end
            row[to] = copy
            local check = meta and meta.check and meta.check[to] or nil
            for i = 1, #path - 1 do
                link(path[i], path[i + 1]); link(path[i + 1], path[i])
                if seen and path[i] ~= path[i + 1] then
                    local k = FN.HopKey(path[i], path[i + 1])
                    local rec = seen[k] or {}
                    rec.at, rec.by, rec.check = meta and meta.at or 0, from, check or "one"
                    seen[k] = rec
                end
            end
        end
    end
    routes[from] = row
    return new
end

-- Pure: one name for a connection, whichever way it's flown.
function FN.HopKey(a, b)
    if tostring(b) < tostring(a) then a, b = b, a end
    return tostring(a) .. ">" .. tostring(b)
end

-- Pure: is a connection unconfirmed, and why? (0.35.959) "Kargath > Undercity direct", "Crossroads > Camp
-- Mojache direct": saved as one hop, doubted by the player. The reader saves what the game answers
-- (under the numbering the log names, a one-hop answer ending at the place asked for), so whether
-- such a hop is the game's real flight isn't known yet; two things can tell, and a connection that
-- fails either isn't used for a chain (FN.Shown's rule 3) until a flight of it fits:
--   * the game says each hop twice, where it starts and where it ends: they must join up (FN.PathOf);
--   * flown, it takes about as long as a straight flight of its length (FN.FlownVerdict).
-- rec: seen[FN.HopKey(a, b)] -> nil | "differs" | "long"
function FN.Doubt(rec)
    if type(rec) ~= "table" then return nil end
    if rec.long then return "long" end
    if rec.check == "differs" and not rec.secs then return "differs" end
    return nil
end
FN.DOUBT = {
    differs = "the game's two answers for its route didn't join up",
    long = "flown, it took far longer than a straight flight",
}

-- Pure: a flight over one connection against a straight flight of its length. secs: what it took;
-- guess: yards / the flight rate + taking off and landing. Flights wind, and the rate is an average
-- of the flights themselves, so only a gross miss counts (a stop left out adds a fifth or so, which
-- this can't tell: the ratio is kept for the diagnostics, where many of them side by side can).
FN.LONG, FN.LONG_SECS = 1.5, 30
function FN.FlownVerdict(secs, guess)
    if type(secs) ~= "number" or type(guess) ~= "number" or guess <= 0 then return nil end
    return (secs > guess * FN.LONG + FN.LONG_SECS) and "long" or "fits", secs / guess
end

-- Pure: keep what a flight over one connection took. -> the verdict, or nil when it isn't one hop Flow has
function FN.NoteFlown(seen, hops, from, to, secs, guess)
    if not (seen and hops and from and to and hops[from] and hops[from][to]) then return nil end
    local verdict = FN.FlownVerdict(secs, guess)
    if not verdict then return nil end
    local k = FN.HopKey(from, to)
    local rec = seen[k] or {}
    rec.secs, rec.guess = math.floor(secs + 0.5), math.floor(guess + 0.5)
    rec.long = (verdict == "long") or nil
    seen[k] = rec
    return verdict
end

-- Pure: the stops from one flight master to another.
--   routes, hops: as above; pos(name) -> { cont, wx, wy } of a flight path you
--   have (nil: you don't have it, no route goes through it).
-- -> { from, ..., to }, "game" (what the game said at `from`, or at `to` the
-- other way) | "guess" (the shortest way over the connections seen); or nil.
function FN.Path(from, to, routes, hops, pos, skip)
    if not (from and to) or from == to then return nil end
    local row = routes and routes[from]
    if row and row[to] then return row[to], "game" end
    local back = routes and routes[to] and routes[to][from]
    if back then
        local out = {}
        for i = #back, 1, -1 do out[#out + 1] = back[i] end
        return out, "game"
    end
    if not (hops and pos) then return nil end
    local a, b = pos(from), pos(to)
    if not (a and b and a.cont == b.cont) then return nil end
    -- Dijkstra over the connections between flight paths you have, in yards.
    local best, prev, done = { [from] = 0 }, {}, {}
    while true do
        local u, ud
        for name, d in pairs(best) do
            if not done[name] and (not ud or d < ud) then u, ud = name, d end
        end
        if not u or u == to then break end
        done[u] = true
        local pu = pos(u)
        for v in pairs(hops[u] or {}) do
          if not (skip and skip(u, v)) then   -- (0.35.959: an unconfirmed connection, FN.Doubt)
            local pv = not done[v] and pos(v)
            if pu and pv and pv.cont == pu.cont then
                local d = ud + dist(pu.wx, pu.wy, pv.wx, pv.wy)
                if not best[v] or d < best[v] then best[v], prev[v] = d, u end
            end
          end
        end
    end
    if not best[to] then return nil end
    local out, at = {}, to
    while at do
        table.insert(out, 1, at)
        at = prev[at]
    end
    return out, "guess"
end

-- Pure: the yards flown along a route (each stretch in a straight line), or
-- nil when a stop's place isn't known.
function FN.Yards(path, pos)
    if not (path and #path >= 2) then return nil end
    local total = 0
    for i = 1, #path - 1 do
        local a, b = pos(path[i]), pos(path[i + 1])
        if not (a and b and a.cont == b.cont) then return nil end
        total = total + dist(a.wx, a.wy, b.wx, b.wy)
    end
    return total
end

-- Pure: a flight master's short name ("Crossroads" of "Crossroads, The Barrens").
local function short(name) return (tostring(name or "?"):match("^([^,]+)")) end
FN.Short = short

-- Pure: the stops on the way in words: "direct", "via Crossroads",
-- "via Crossroads and Camp Taurajo", "via Crossroads, Camp Taurajo and Ratchet".
function FN.Via(path)
    if not (path and #path >= 2) then return nil end
    if #path == 2 then return "direct" end
    local mid = {}
    for i = 2, #path - 1 do mid[#mid + 1] = short(path[i]) end
    if #mid == 1 then return "via " .. mid[1] end
    return "via " .. table.concat(mid, ", ", 1, #mid - 1) .. " and " .. mid[#mid]
end

-- Pure: the whole route, "Zoram'gar Outpost > Crossroads > Sun Rock Retreat".
function FN.Line(path)
    local out = {}
    for i, name in ipairs(path or {}) do out[i] = short(name) end
    return table.concat(out, " > ")
end

-- Where a flight path you have is (nil: you don't have it).
local function posNow(name)
    local f = ns.db and ns.db.flights and ns.db.flights[name]
    return (type(f) == "table" and f.wx) and f or nil
end
FN.Pos = posNow

-- The route between two flight paths you have, kept until Flow learns
-- something (the planner asks for the same pairs many times a plan).
local kept, keptBy = {}, {}
function FN.Route(from, to)
    if not (from and to and ns.db) then return nil end
    -- (0.35.949: told by what changed, FN.Learned below; it built a text of five parts on every ask.)
    if FN.Learned(keptBy) then kept = {} end
    local k = from .. ">" .. to
    local c = kept[k]
    if c == nil then
        local path, how = FN.Path(from, to, ns.db.flightRoutes, ns.db.flightHops, posNow, FN.SkipNow)
        c = path and { path = path, how = how, yards = FN.Yards(path, posNow) } or false
        kept[k] = c
    end
    if not c then return nil end
    return c.path, c.how, c.yards
end

-------------------------------------------------------------------------------
-- Can you fly from one flight path of yours to another? (0.35.943)
--
-- "Flow just told me to use my Moonglade portal and fly to Org, but I don't
-- have the connecting flight path!" A Horde druid has Moonglade's flight path
-- from level 10; its only flights go to Everlook and Bloodvenom Post, and until
-- one of those is learned nothing joins it to the rest. Flow flew through it
-- all the same, for two reasons:
--   * the flight map's own mark for a place ("reachable": Nav.lua N.LearnReach)
--     turned out to mean "you have this flight path", not "you can fly there
--     from here": six flight maps said Moonglade could be reached, while none
--     of them had a route to it and Moonglade's own had routes to Everlook and
--     Bloodvenom Post alone (the saved data of 12 Dec);
--   * with nothing said, two flight paths within N.HOP yards counted as joined
--     (Moonglade is 5,200 yd from Splintertree Post).
-- What the game does say truly is its routes (GetNumRoutes, read above): a
-- route exists exactly when flight paths you have join the two. So, in order:
--   1. a route the flight map showed between them (at either end): yes;
--   2. a flight map read at one end, whole, since you last learned a flight
--      path, with no route to the other: no;
--   3. a chain of connections the game has drawn, through flight paths you
--      have: yes;
--   4. a flight you've flown (its time is kept): yes;
--   5. the game has shown something at either end, and none of the above: no
--      (what isn't shown costs the walk, never a flight);
--   6. no flight map read at either end yet (data from before 0.35.824): the
--      old guess, a chain of flight paths of yours each within N.HOP yards.
-------------------------------------------------------------------------------
ns:OnLoad(function(saved) saved.flightRead = saved.flightRead or {} end)
ns:PerCharacter("flightRead")   -- [from] = { at, known = flight paths you had, routes = places with a route, bad = routes that didn't add up }

FN.WHY = {
    route = "the flight map showed this route",
    chain = "over connections the flight maps have shown, through flight paths you have",
    flown = "you've flown it",
    noroute = "its flight map showed no route between them",
    unseen = "no flight map has shown a way between them",
    guess = "a guess (no flight map read at either end yet): flight paths of yours near enough to join",
    far = "no flight map read at either end yet, and no flight path of yours near enough joins them",
    cont = "not on one continent",
}

-- Pure: is one reading still the game's answer? meta: ns.db.flightRead[from]; knownN: the flight paths you have now.
function FN.Fresh(meta, knownN)
    return type(meta) == "table" and (meta.routes or 0) > 0 and (meta.bad or 0) == 0 and meta.known == knownN
end

-- Pure: the rule above. o: { routes, hops, pos(name), read, knownN, flown(a, b), near(a, b) }
-- -> true | false, why (a key of FN.WHY)
function FN.Shown(from, to, o)
    if not (from and to) or from == to then return false, "unseen" end
    o = o or {}
    local routes, hops = o.routes or {}, o.hops or {}
    local a, b = o.pos and o.pos(from), o.pos and o.pos(to)
    if a and b and a.cont ~= b.cont then return false, "cont" end
    if (routes[from] and routes[from][to]) or (routes[to] and routes[to][from]) then return true, "route" end
    local read = o.read or {}
    if FN.Fresh(read[from], o.knownN) or FN.Fresh(read[to], o.knownN) then return false, "noroute" end
    if FN.Path(from, to, nil, hops, o.pos, o.skip) then return true, "chain" end
    if o.flown and o.flown(from, to) then return true, "flown" end
    local function spoken(name) return (routes[name] and next(routes[name]) ~= nil) or (hops[name] and next(hops[name]) ~= nil) or false end
    if spoken(from) or spoken(to) then return false, "unseen" end
    if o.near and o.near(from, to) then return true, "guess" end
    return false, "far"
end

-- The same for you now, kept until Flow learns something (the planner asks for the same pairs many times a plan).
-- (0.35.949) Until then, and no shorter: every answer was dropped each 30 s whatever had happened, and
-- whoever priced a way next worked a thousand pairs out again in one frame (the arrow's "the way there",
-- 50 ms, x22 by 13 Dec: T.Hubs asks every pair of your flight paths). Everything an answer goes by
-- counts a change (FN.gen, N.flightGen) or is another table (a character, a test's stand-in), so
-- "learned something" is told exactly (FN.Learned). As a backstop an answer older than FN.CAN_KEEP is
-- still worked out again when asked, but only FN.CAN_AGAIN of them in one frame.
FN.CAN_KEEP = 300
FN.CAN_AGAIN = 24
local canKept = {}
local seenBy = {}   -- what the kept answers went by
-- Has anything the answers go by changed since the last ask? which: its own list of what was seen.
function FN.Learned(which)
    local db, N = ns.db, ns.nav
    local a, b = FN.gen, N and N.flightGen or 0
    if which[1] == a and which[2] == b and which[3] == db.flights and which[4] == db.flightRoutes and which[5] == db.flightHops
        and which[6] == db.flightRead and which[7] == db.flightTimes then return false end
    which[1], which[2], which[3], which[4], which[5], which[6], which[7] = a, b, db.flights, db.flightRoutes, db.flightHops, db.flightRead, db.flightTimes
    return true
end
-- Pure: work a kept answer out again? age: seconds since it was; again: how many were this frame.
function FN.CanStale(age, again, keep, most)
    return age > (keep or FN.CAN_KEEP) and again < (most or FN.CAN_AGAIN)
end
local function canOpts()
    local db, N = ns.db, ns.nav
    local n = 0
    for _, f in pairs(db.flights or {}) do if type(f) == "table" and f.wx then n = n + 1 end end
    local times = db.flightTimes or {}
    return { routes = db.flightRoutes, hops = db.flightHops, pos = posNow, read = db.flightRead, knownN = n, skip = FN.SkipNow,
             flown = function(x, y) return times[x .. ">" .. y] ~= nil or times[y .. ">" .. x] ~= nil end,
             near = function(x, y) return N and N.FlightJoined and N.FlightJoined(x, y) or false end }
end
FN.Opts = canOpts
FN.canStats = { asked = 0, worked = 0, dropped = 0, again = 0 }   -- (diagnostics: FN.Lines)
local againAt, againN = nil, 0
function FN.CanFly(from, to)
    if not (from and to and ns.db) then return false, "unseen" end
    local st = FN.canStats
    st.asked = st.asked + 1
    if FN.Learned(seenBy) then canKept = {}; st.dropped = st.dropped + 1 end
    local now = GetTime and GetTime() or 0
    if againAt ~= now then againAt, againN = now, 0 end
    local row = canKept[from]
    if not row then row = {}; canKept[from] = row end
    local c = row[to]
    if c and FN.CanStale(now - c.at, againN) then
        c, againN = nil, againN + 1
        st.again = st.again + 1
    end
    if not c then
        local can, why = FN.Shown(from, to, canOpts())
        c = { can = can, why = why, at = now }
        row[to] = c
        st.worked = st.worked + 1
    end
    return c.can, c.why
end

-- Pure: did the route count on a flight this flight map doesn't offer? stepKey: the route's first step
-- ("fly:Moonglade>Orgrimmar, Durotar", FlightStep.lua); here: the flight master whose map was read;
-- list: its routes. -> the place it named, or nil. Noted as a problem (Problems.lua), so the next
-- such case shows in the diagnostics by itself.
function FN.Refused(stepKey, here, list)
    if type(stepKey) ~= "string" or type(list) ~= "table" or not here then return nil end
    local from, to = stepKey:match("^fly:(.-)>(.+)$")
    if from == here and to and next(list) ~= nil and not list[to] then return to end
    return nil
end

-- Pure: the flight paths you have that nothing joins to any other of yours, each with what its own flight
-- map showed. names: yours, sorted; can(a, b) -> true | false; routes: ns.db.flightRoutes; has(name)
-- -> { "Moonglade (its flight map showed routes only to Everlook, Bloodvenom Post: not yours yet)" }
function FN.Alone(names, can, routes, has)
    local out = {}
    for _, a in ipairs(names or {}) do
        local joined = false
        for _, b in ipairs(names) do
            if a ~= b and can(a, b) then joined = true break end
        end
        if not joined and #names > 1 then
            local tos = {}
            for to in pairs(routes and routes[a] or {}) do if not (has and has(to)) then tos[#tos + 1] = short(to) end end
            table.sort(tos)
            out[#out + 1] = short(a) .. (#tos > 0 and (" (its flight map showed routes only to " .. table.concat(tos, ", ") .. ": not yours yet)")
                or " (no flight map has shown a way to it)")
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Reading the open flight map.
-------------------------------------------------------------------------------

-- -> { [to] = { here, ..., to } }, here, why (nil list: the reason, for the log)
-- (0.35.685) Which numbering the game's route questions use. Every flight map read so far gave "0
-- connection(s): 10 didn't add up, e.g. Thunder Bluff (slot 1): 1 hop(s), the game named slots 4":
-- a one-stop flight's stop IS where it goes, so the game counts its places in another order than the
-- one Flow took its names from. The places are numbered three ways (the old flight-map list, the new
-- one's own slot numbers, the new one's order); Flow reads the routes with each and keeps the
-- numbering under which they add up, and says which in the log. (0.35.824: the numbering wasn't
-- it; Flow read each hop's start as its stop. See FN.PathOf.)
function FN.NameTables()
    local tables, here = {}, nil
    local map = GetTaxiMapID and GetTaxiMapID()
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and map then
        local st = Enum and Enum.FlightPathState
        local ok, list = pcall(C_TaxiMap.GetAllTaxiNodes, map)
        local bySlot, byOrder = {}, {}
        for i, n in ipairs(ok and list or {}) do
            if n.name then
                if n.slotIndex then bySlot[n.slotIndex] = n.name end
                byOrder[i] = n.name
            end
            if st and n.state == st.Current then here = n.name end
        end
        if next(bySlot) then tables[#tables + 1] = { how = "the new flight map's slot numbers", names = bySlot } end
        if next(byOrder) then tables[#tables + 1] = { how = "the new flight map's order", names = byOrder } end
    end
    if NumTaxiNodes and TaxiNodeName then
        local ok, count = pcall(NumTaxiNodes)
        local old = {}
        for i = 1, (ok and tonumber(count)) or 0 do
            local name = TaxiNodeName(i)
            if name then old[i] = name end
            if not here and TaxiNodeGetType and TaxiNodeGetType(i) == "CURRENT" then here = name end
        end
        if next(old) then table.insert(tables, 1, { how = "the old flight-map list", names = old }) end
    end
    return tables, here
end

function FN.ReadRoutes()
    local tables, here = FN.NameTables()
    if not here then return nil, nil, "the flight master you're at isn't on the map" end
    if not (GetNumRoutes and TaxiGetNodeSlot) then return nil, here, "this client has no GetNumRoutes / TaxiGetNodeSlot" end
    local best
    for _, t in ipairs(tables) do
        local out, why, good, sure = FN.ReadWith(t.names, here)
        if not best or good > best.good or (good == best.good and (sure or 0) > best.sure) then best = { out = out, why = why, good = good, sure = sure or 0, how = t.how, seen = FN.lastSeen } end
    end
    if not best then return nil, here, "the flight map lists no places" end
    FN.lastSeen = best.seen   -- (0.35.943: of the numbering kept, for FN.Fresh)
    return best.out, here, best.why .. "; numbered by " .. best.how
end

-- Pure: one route's stops from the game's answers. hopSlot(hop, start) is TaxiGetNodeSlot(slot, hop,
-- start): with true it names where that hop of the flight STARTS, with false where it ENDS (the game's
-- own flight map draws each hop from the one to the other). (0.35.824) From 0.35.625 Flow read the
-- `true` answer as the stop, so a direct flight's "stop" was the place you stood ("Orgrimmar (slot 2):
-- 1 hop(s), the game named slots 1") and no route ever added up: Flow had learned no flight route on
-- Forever. The ends are read first; the starts only if the ends don't add up (a client that answers
-- the other way round). -> path or nil, and the slots the game named, for the diagnostics
-- (0.35.959) Both answers are read every time and a third value says whether they join up: "same" (each
-- hop starts where the one before ended, the first at `here`), "differs", or "one" (the other answer
-- wasn't given). A route is kept either way, as before; "differs" marks its connections unconfirmed
-- (FN.Doubt), and the numbering under which more routes join up is the one kept (FN.ReadRoutes: by
-- "adds up" alone every numbering scored the same, the last hop ending at the slot asked for).
function FN.PathOf(names, here, name, n, hopSlot)
    local said, read = {}, {}
    for _, start in ipairs({ false, true }) do
        local slots, shown = {}, {}
        for hop = 1, n do
            local s = hopSlot(hop, start)
            slots[hop] = s
            shown[#shown + 1] = tostring(s)
        end
        read[start] = slots
        said[#said + 1] = (start and "starts " or "ends ") .. table.concat(shown, ",")
    end
    local text = table.concat(said, "; ")
    for _, start in ipairs({ false, true }) do
        local ends, starts = read[start], read[not start]
        local path = { here }
        for hop = 1, n do
            local stop = ends[hop] and names[ends[hop]]
            if path and stop then path[#path + 1] = stop else path = nil end
        end
        if path and path[#path] == name then
            local check, any = "same", false
            for hop = 1, n do
                local s = starts[hop]
                if s ~= nil then
                    any = true
                    local want = (hop == 1) and here or names[ends[hop - 1]]
                    if names[s] ~= want then check = "differs" end
                end
            end
            return path, text, any and check or "one"
        end
    end
    return nil, text
end

-- The routes from `here` to every place, with one numbering of the places. -> list, why, how many added up
function FN.ReadWith(names, here)
    local out, bad, checks, sure, differ = {}, 0, {}, 0, 0
    -- (0.35.645) What the game answered, for the diagnostics: the two flight maps read so far gave no
    -- routes at all, and the log had moved on before the reason could be read.
    local seen = { places = 0, routes = 0, example = nil }
    for slot, name in pairs(names) do
        if name ~= here then
            seen.places = seen.places + 1
            local ok, n = pcall(GetNumRoutes, slot)
            n = ok and tonumber(n) or 0
            if n > 0 then
                seen.routes = seen.routes + 1
                local path, said, check = FN.PathOf(names, here, name, n, function(hop, start)
                    local ok2, s = pcall(TaxiGetNodeSlot, slot, hop, start)
                    return ok2 and s or nil
                end)
                if path then out[name] = path; checks[name] = check; if check == "same" then sure = sure + 1 elseif check == "differs" then differ = differ + 1; seen.differs = seen.differs or string.format("%s (slot %s): %s", tostring(name), tostring(slot), said) end else
                    bad = bad + 1
                    seen.example = seen.example or string.format("%s (slot %s): %d hop(s), the game named slots: %s", tostring(name), tostring(slot), n, said)
                end
            elseif not seen.zero then
                seen.zero = string.format("%s (slot %s): GetNumRoutes said %s", tostring(name), tostring(slot), ok and tostring(n) or "an error")
            end
        end
    end
    seen.bad, seen.check, seen.sure, seen.differ = bad, checks, sure, differ
    FN.lastSeen = seen
    local why = string.format("%d place(s) on the map, %d with a route from the game%s%s", seen.places, seen.routes,
        bad > 0 and string.format("; %d didn't add up, e.g. %s", bad, seen.example) or "",
        (seen.routes == 0 and seen.zero) and ("; e.g. " .. seen.zero) or "")
    if differ > 0 then why = why .. string.format("; %d route(s) whose starts and ends didn't join up, e.g. %s", differ, tostring(seen.differs)) end
    return out, why, seen.routes - bad, sure - differ
end

-- Pure: the log line of one reading.
function FN.Note(here, list, why, newHops)
    if not list then return string.format("routes at %s: not read (%s)", tostring(here or "?"), tostring(why or "?")) end
    local direct, stops, sample = 0, 0, nil
    local names = {}
    for to in pairs(list) do names[#names + 1] = to end
    table.sort(names)
    for _, to in ipairs(names) do
        local path = list[to]
        if #path == 2 then direct = direct + 1 else
            stops = stops + 1
            sample = sample or (short(to) .. " " .. FN.Via(path))
        end
    end
    return string.format("routes at %s: %d places, %d direct, %d with stops%s; %d new connection(s)%s", short(here),
        direct + stops, direct, stops, sample and (" (" .. sample .. ")") or "", newHops or 0, why and ("; " .. why) or "")
end

ns:On("TAXIMAP_OPENED", function()
    -- (A moment later: the flight map fills its list as it opens.)
    local function read()
        local ok, list, here, why = pcall(FN.ReadRoutes)
        if not ok then local line = "routes: error reading the flight map: " .. tostring(list); ns:Log("flight", line); ns.db.flightReadLast = { at = time(), line = line } return end
        local new = 0
        if list and here then
            new = FN.Learn(ns.db.flightHops, ns.db.flightRoutes, here, list, ns.db.flightHopSeen, { at = time(), check = (FN.lastSeen or {}).check })
            -- (0.35.943) What this reading is worth later (FN.Fresh): the flight paths you had, the routes it gave.
            local seen, n = FN.lastSeen or {}, 0
            for _, f in pairs(ns.db.flights or {}) do if type(f) == "table" and f.wx then n = n + 1 end end
            ns.db.flightRead = ns.db.flightRead or {}
            ns.db.flightRead[here] = { at = time(), known = n, routes = seen.routes or 0, bad = seen.bad or 0, differ = seen.differ or 0 }
            FN.gen = FN.gen + 1
            if ns.nav then ns.nav.planDirty = true end   -- (a flight the route counted on may not be one)
            local cur = ns.nav and ns.nav.current
            if FN.Refused(cur and cur.goal and cur.goal.key, here, list) and ns.problems and ns.problems.Note then
                ns.problems.Note("route", "flight", "the route's flight step named a flight its flight map doesn't offer (see flight routes)")
            end
        end
        local line = FN.Note(here, list, why, new)
        ns:Log("flight", line)
        -- (0.35.641) Kept for the diagnostics: the log had moved on before anyone could read it.
        ns.db.flightReadLast = { at = time(), line = line }
    end
    if C_Timer then C_Timer.After(0.1, read) else read() end
end)


-- (0.35.959) For you now: is this connection unconfirmed (FN.Doubt)? A chain doesn't go over one.
function FN.SkipNow(a, b)
    local seen = ns.db and ns.db.flightHopSeen
    return (seen and FN.Doubt(seen[FN.HopKey(a, b)]) ~= nil) or false
end

-- (0.35.959) Landed (Nav.lua N.Landed): a flight over one connection is weighed against a straight flight.
function FN.Landed(from, to, secs)
    local N, db = ns.nav, ns.db
    local a, b = posNow(from), posNow(to)
    if not (N and db and a and b and a.cont == b.cont) then return end
    local guess = dist(a.wx, a.wy, b.wx, b.wy) / (db.flightRate or N.FLIGHT_RATE or 24) + (N.FLIGHT_OVERHEAD or 10)
    local k = FN.HopKey(from, to)
    local was = FN.Doubt(db.flightHopSeen[k])
    local verdict = FN.NoteFlown(db.flightHopSeen, db.flightHops, from, to, secs, guess)
    if not verdict then return end
    if FN.Doubt(db.flightHopSeen[k]) ~= was then FN.gen = FN.gen + 1; N.planDirty = true end
    ns:Log("flight", string.format("flown %s to %s, one connection: %d s against %d s for a straight flight (%s)", short(from), short(to),
        math.floor(secs), math.floor(guess), verdict))
    if verdict == "long" and ns.problems and ns.problems.Note then
        ns.problems.Note("route", "flight", "a flight the flight map showed as direct took far longer than a straight flight (see flight routes)")
    end
end

-- Pure: the lines of the diagnostics on how the connections were read. names: your flight paths,
-- sorted; read: ns.db.flightRead; hops, seen: the saved tables; knownN; fmt(at) -> a date
function FN.SeenLines(names, read, hops, seen, knownN, fmt)
    local out, maps = {}, {}
    for _, name in ipairs(names or {}) do
        local m = read and read[name]
        if type(m) == "table" then
            maps[#maps + 1] = string.format("%s %s (%d route(s)%s%s, %d flight path(s) then: %s)", short(name), fmt and fmt(m.at or 0) or tostring(m.at),
                m.routes or 0, (m.bad or 0) > 0 and (", " .. m.bad .. " didn't add up") or "", (m.differ or 0) > 0 and (", " .. m.differ .. " didn't join up") or "",
                m.known or 0, FN.Fresh(m, knownN) and "says no for what it didn't show" or "too old or not whole to say no")
        end
    end
    out[#out + 1] = string.format("  flight maps of yours with a record of their reading (%d of %d; one read before 0.35.943 has none until it's opened again): %s",
        #maps, #(names or {}), #maps > 0 and table.concat(maps, "; ") or "none")
    local n, same, one, none, doubt, flown = 0, 0, 0, 0, {}, {}
    for a, row in pairs(hops or {}) do
        for b in pairs(row) do
            if tostring(a) < tostring(b) then
                n = n + 1
                local rec = seen and seen[FN.HopKey(a, b)]
                if not rec or not rec.check then none = none + 1 elseif rec.check == "same" then same = same + 1 elseif rec.check == "one" then one = one + 1 end
                local why = FN.Doubt(rec)
                if why then doubt[#doubt + 1] = string.format("%s - %s (%s; read at %s)", short(a), short(b), FN.DOUBT[why], short(rec.by)) end
                if rec and rec.secs and rec.guess and rec.guess > 0 then
                    flown[#flown + 1] = { r = rec.secs / rec.guess, text = string.format("%s - %s %.2f (%d s / %d s)", short(a), short(b), rec.secs / rec.guess, rec.secs, rec.guess) }
                end
            end
        end
    end
    table.sort(doubt)
    out[#out + 1] = string.format("  connections: %d; the game's starts and ends joined up for %d, only one answer for %d, no record of the reading for %d (saved before 0.35.959: opened again, a flight map records them); unconfirmed, not used for a chain: %s",
        n, same, one, none, #doubt > 0 and table.concat(doubt, "; ") or "none")
    table.sort(flown, function(x, y) if x.r ~= y.r then return x.r > y.r end return x.text < y.text end)
    local top = {}
    for i = 1, math.min(#flown, 10) do top[i] = flown[i].text end
    out[#out + 1] = string.format("  connections flown, time against a straight flight, longest first (%d; one that stands out has a stop the map didn't show): %s",
        #flown, #top > 0 and table.concat(top, "; ") or "none yet")
    return out
end
-- For the diagnostics: what Flow knows of the network.
function FN.Counts()
    local hops, from = 0, 0
    for _, row in pairs(ns.db.flightHops or {}) do for _ in pairs(row) do hops = hops + 1 end end
    for _ in pairs(ns.db.flightRoutes or {}) do from = from + 1 end
    return hops / 2, from
end

-- (0.35.641) For the diagnostics: what's known of the routes, and the last flight map read.
function FN.Lines()
    local hops, from = FN.Counts()
    local last = ns.db.flightReadLast
    local out = { string.format("Flow: flight routes: read from %d flight map(s), %d connection(s); last read: %s", from, hops,
        last and string.format("%s %s", date("%d %b %H:%M", last.at or 0), tostring(last.line)) or "none yet (open a flight map at a flight master)") }
    -- (0.35.943) By which rule each pair of your flight paths counts as a flight or not, and the ones nothing joins.
    local names = {}
    for name, f in pairs(ns.db.flights or {}) do if type(f) == "table" and f.wx then names[#names + 1] = name end end
    table.sort(names)
    local o = canOpts()
    local fresh = 0
    for _, name in ipairs(names) do if FN.Fresh(o.read and o.read[name], o.knownN) then fresh = fresh + 1 end end
    local by, no = {}, {}
    for i, a in ipairs(names) do
        for j = i + 1, #names do
            local b = names[j]
            local pa, pb = posNow(a), posNow(b)
            if pa and pb and pa.cont == pb.cont then
                local can, why = FN.CanFly(a, b)
                by[why] = (by[why] or 0) + 1
                if not can and #no < 12 then no[#no + 1] = string.format("%s - %s (%s)", short(a), short(b), why) end
            end
        end
    end
    local parts = {}
    for _, why in ipairs({ "route", "chain", "flown", "guess", "noroute", "unseen", "far" }) do
        if by[why] then parts[#parts + 1] = string.format("%s %d", why, by[why]) end
    end
    out[#out + 1] = string.format("  a flight is planned only where the game has shown it: %d flight path(s) of yours, %d of their flight maps read since you last learned one; pairs on one continent: %s",
        #names, fresh, #parts > 0 and table.concat(parts, ", ") or "none")
    for _, why in ipairs({ "route", "chain", "flown", "guess", "noroute", "unseen", "far" }) do
        if by[why] then out[#out + 1] = string.format("    %s: %s", why, FN.WHY[why]) end
    end
    local alone = FN.Alone(names, function(a, b) return (FN.CanFly(a, b)) end, ns.db.flightRoutes, function(name) return posNow(name) ~= nil end)
    out[#out + 1] = "  flight paths of yours that nothing joins to the rest: " .. (#alone > 0 and table.concat(alone, "; ") or "none")
    if #no > 0 then out[#out + 1] = "  not flown, e.g.: " .. table.concat(no, "; ") end
    -- (0.35.959) How fresh each reading is, and how each connection was read and flown (FN.Doubt).
    for _, l in ipairs(FN.SeenLines(names, o.read, ns.db.flightHops, ns.db.flightHopSeen, o.knownN, function(at) return date("%d %b %H:%M", at) end)) do out[#out + 1] = l end
    -- (0.35.949) How the kept answers did this session: worked out afresh only when something was learned.
    local st = FN.canStats
    out[#out + 1] = string.format("  \"can you fly there\" this session: asked %d time(s), worked out %d; all dropped %d time(s) (something learned: a flight map read, a flight path, a flight flown); %d worked out again for age (over %d s, at most %d a frame)",
        st.asked, st.worked, st.dropped, st.again, FN.CAN_KEEP, FN.CAN_AGAIN)
    return out
end
