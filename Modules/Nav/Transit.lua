-------------------------------------------------------------------------------
-- Flow - Nav/Transit.lua
-- The quickest way from you to your next step, over a small travel graph
-- (0.35.422; the hearthstone, teleports and the planner: 0.35.424).
--
-- "It is just telling me to walk up to Crossroads instead of to fly ... these
-- mistakes should not happen." At Camp Taurajo, with both flight paths known
-- and a hand-in at the Crossroads next, Flow knew the flight was quicker: the
-- small text by the arrow said "by air" and the hover card said "Quicker by
-- air". The arrow itself still pointed straight at the Crossroads. Only a
-- step behind a wall with no way known on foot ever sent it to a flight
-- master. And the flight it knew of was always "the flight master nearest you
-- to the one nearest the step", which isn't always the quickest pair.
--
-- "That should also include Hearthstone, if it's available, Moonglade
-- teleport. If they're a mage, should have their teleports set up in there
-- ... is it faster to get there with the Hearthstone? Is it faster to get
-- there with flight? ... using the Hearthstone, then the flight."
--
-- So one leg (from a spot to a spot) is a graph of its own:
--   places: you, the step, every flight master you know, the inn your
--           hearthstone is set to, where each travel spell you know lands;
--   ways:   on foot (you -> the step, you -> a flight master, a place -> the
--           step, a landing -> a flight master), by flight (a flight master
--           -> another), by a cast (your hearthstone: you -> your inn, when
--           it's ready; a travel spell: from anywhere -> where it lands).
-- Each way costs its seconds, and the quickest way through is found by
-- Dijkstra's algorithm (T.Shortest). So "hearthstone, then fly" is found
-- when that's the quickest, not only "walk" or "fly".
--
-- The arrow (T.Way): when the quickest way starts with a flight, it leads to
-- the flight master and says where to fly. When it starts with a cast, the
-- arrow's line says so ("Quicker: hearthstone to Camp Taurajo, then fly Camp
-- Taurajo to Crossroads"); Flow never casts for you. After each hop it's
-- worked out again from where you stand.
--
-- The order of your steps (T.PlanCost, the planner's `air`): the same places
-- and ways, solved once a plan between every pair of places, so the trip
-- between two steps is priced by the quickest flights and travel spells, not
-- by the nearest flight masters. Your hearthstone isn't in that: it's one use
-- an hour, and the planner prices each trip on its own.
--
-- Not here: boats and zeppelins to another continent (they're steps of their
-- own, Crossings.lua). The rides out of Moonglade (Rides.lua) are ways of the
-- arrow's leg since 0.35.960 (T.Carries), not of the planner's hubs. A crossing
-- that stays on one continent (Grom'gol to Undercity, 0.35.765) is a way here:
-- its two towers are places (dock = true) you walk to and from, and the ride
-- between them is a way of its own (T.Shuttles).
-------------------------------------------------------------------------------

local _, ns = ...
local T = {}
ns.transit = T

T.SAVES = 0.8        -- a flight (or travel spell) is only the way when it takes less than this share of the walk
T.AT = 15            -- yards: this near a flight master you're at them
T.LEAVE = 1.3        -- the walk out of a walled place is this much longer than the straight line
T.CAST, T.LOAD = 10, 10               -- seconds: a cast, and a guess at the loading screen
T.HEARTH_SAVE, T.HEARTH_SHARE = 120, 0.25   -- your hearthstone: only when it saves 2 minutes and a quarter of the trip
T.NEAR = 3           -- the planner tries this many places nearest each end of a trip
T.YOU, T.STEP = "@you", "@step"
T.CLOSE = 0.05       -- (26.53.25) the flight chosen for a step stays while no other is more than this share quicker

local sqrt, huge = math.sqrt, math.huge
local function dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return sqrt(dx * dx + dy * dy)
end

-- Pure: the quickest way from one place to another (Dijkstra).
--   ways: { { a = place, b = place, sec = seconds, kind = "walk" | "fly" | "hearth" | "cast" } }, one direction each
--   -> seconds, { the ways taken, in order }; nil when there's no way.
-- ban: { [place] = true }, places not to pass through (nil: none)
function T.Shortest(ways, from, to, ban)
    local out = {}
    for _, w in ipairs(ways or {}) do
        if type(w.sec) == "number" and w.sec >= 0 and w.a ~= nil and w.b ~= nil then
            local list = out[w.a]
            if not list then list = {}; out[w.a] = list end
            list[#list + 1] = w
        end
    end
    local best, by, done = { [from] = 0 }, {}, {}
    while true do
        local at, sec
        for place, s in pairs(best) do
            if not done[place] and (not sec or s < sec) then at, sec = place, s end
        end
        if at == nil then return nil end
        if at == to then break end
        done[at] = true
        for _, w in ipairs(out[at] or {}) do
            local s = sec + w.sec
            if not done[w.b] and (best[w.b] == nil or s < best[w.b]) and not (ban and ban[w.b]) then best[w.b], by[w.b] = s, w end
        end
    end
    local path, at = {}, to
    while at ~= from do
        local w = by[at]
        table.insert(path, 1, w)
        at = w.a
    end
    return best[to], path
end

-- Pure: the walk from a spot to a place, in yards, or nil when there's none.
-- A flight master inside a walled place (Thunder Bluff on its bluff) is only
-- a walk away from spots inside it, unless the place says how far the way in
-- is (m.fromYou: yards by the gate, or false for no way known).
local function walkIn(spot, m, own)
    if m.cont ~= spot.cont then return nil end
    if own ~= nil then return own or nil end
    if m.walled and m.walled ~= spot.region then return nil end
    return dist(spot.wx, spot.wy, m.wx, m.wy)
end
-- Pure: the walk on from a place to a spot. Out of a walled place: longer
-- than the straight line (the gate, the lift).
local function walkOut(m, spot)
    if m.cont ~= spot.cont then return nil end
    local d = dist(m.wx, m.wy, spot.wx, spot.wy)
    if m.walled and m.walled ~= spot.region then return d * T.LEAVE end
    return d
end

-- Pure: the ways of one leg.
--   p, pt: you and the step ({ cont, wx, wy, region = the walled place it's in });
--   places: { { name, cont, wx, wy, walled, landing = true for where a cast lands (else a flight master),
--               onward = false when no flight leaves from there } };
--   speed: yards a second on the ground; flightSec(from, to) -> seconds or nil;
--   walkYd: the walk from you to the step (a trail's length, else the straight line);
--   extra: more ways ({ a, b, sec, kind }), or nil (T.JumpWays makes the casts)
function T.Edges(p, pt, places, speed, flightSec, walkYd, extra, onFoot)
    local ways = {}
    speed = (type(speed) == "number" and speed > 0) and speed or 7
    -- (0.35.685) onFoot(a, b, yards): the walk as you've learned it goes (T.OnFoot); nil: as given.
    local function foot(a, b, d) if onFoot and d then return onFoot(a, b, d) end return d end
    if p.cont == pt.cont then
        ways[#ways + 1] = { a = T.YOU, b = T.STEP, kind = "walk", sec = (walkYd or foot(p, pt, dist(p.wx, p.wy, pt.wx, pt.wy))) / speed }
    end
    for _, m in ipairs(places or {}) do
        if not m.landing then
            local d = walkIn(p, m, m.fromYou)
            if d and m.fromYou == nil then d = foot(p, m, d) end
            if d then ways[#ways + 1] = { a = T.YOU, b = m.name, kind = "walk", sec = d / speed } end
        end
        local on = walkOut(m, pt)
        if on then on = foot(m, pt, on) end
        if on then ways[#ways + 1] = { a = m.name, b = T.STEP, kind = "walk", sec = on / speed } end
        for _, n in ipairs(places) do
            if n ~= m and not n.landing and not n.dock and not m.dock then
                if not m.landing then
                    local sec = n.cont == m.cont and flightSec(m.name, n.name)
                    if type(sec) == "number" then ways[#ways + 1] = { a = m.name, b = n.name, kind = "fly", sec = sec } end
                elseif m.onward ~= false then
                    -- From where a cast lands, on foot to a flight master there.
                    local d = walkIn({ cont = m.cont, wx = m.wx, wy = m.wy, region = m.walled }, n)
                    if d then ways[#ways + 1] = { a = m.name, b = n.name, kind = "walk", sec = d / speed } end
                end
            end
        end
    end
    -- (0.35.765) A zeppelin tower: walked to from a flight master or where a cast lands, and from it on
    -- foot to a flight master (the ride itself comes in `extra`, T.ShuttleWays).
    for _, m in ipairs(places or {}) do
        if m.dock then
            for _, n in ipairs(places) do
                if n ~= m and not n.dock then
                    local d = walkIn({ cont = n.cont, wx = n.wx, wy = n.wy, region = n.walled }, m)
                    if d then ways[#ways + 1] = { a = n.name, b = m.name, kind = "walk", sec = d / speed } end
                    if not n.landing then
                        local d2 = walkIn({ cont = m.cont, wx = m.wx, wy = m.wy, region = m.walled }, n)
                        if d2 then ways[#ways + 1] = { a = m.name, b = n.name, kind = "walk", sec = d2 / speed } end
                    end
                end
            end
        end
    end
    for _, w in ipairs(extra or {}) do ways[#ways + 1] = w end
    return ways
end

-- Pure (0.35.765): the zeppelins on one continent as places and ways.
--   list: { { key, how, sec, a = { name, place, cont, wx, wy, walled }, b = ... } } (the ends on the map already)
--   -> places ({ name = "@ride:key:a", dock = true, ... }), ways (the rides, both directions)
function T.ShuttleWays(list)
    local places, ways = {}, {}
    for _, s in ipairs(list or {}) do
        local a, b = s.a, s.b
        if a and b and a.wx and b.wx and a.cont == b.cont then
            local na, nb = "@ride:" .. s.key .. ":a", "@ride:" .. s.key .. ":b"
            places[#places + 1] = { name = na, cont = a.cont, wx = a.wx, wy = a.wy, walled = a.walled, dock = true, title = a.name, place = a.place }
            places[#places + 1] = { name = nb, cont = b.cont, wx = b.wx, wy = b.wy, walled = b.walled, dock = true, title = b.name, place = b.place }
            local sec = tonumber(s.sec) or 240
            ways[#ways + 1] = { a = na, b = nb, kind = "ride", sec = sec, name = s.how or "zeppelin", from = a.name, to = b.name }
            ways[#ways + 1] = { a = nb, b = na, kind = "ride", sec = sec, name = s.how or "zeppelin", from = b.name, to = a.name }
        end
    end
    return places, ways
end

-- Pure: the casts as ways.
--   jumps: { { to = place name, sec, kind = "hearth" | "cast", name = what to cast or where to,
--              from = "you" (your hearthstone: once) | "any" (a travel spell: from anywhere) } }
function T.JumpWays(places, jumps)
    local ways = {}
    for _, j in ipairs(jumps or {}) do
        ways[#ways + 1] = { a = T.YOU, b = j.to, kind = j.kind, sec = j.sec, name = j.name }
        if j.from == "any" then
            for _, m in ipairs(places or {}) do
                if m.name ~= j.to then ways[#ways + 1] = { a = m.name, b = j.to, kind = j.kind, sec = j.sec, name = j.name } end
            end
        end
    end
    return ways
end

-- (0.35.788) Pure: the quickest way from you to the step that isn't all walking: a flight, a ride, a cast
-- or the hearthstone somewhere in it. -> seconds, { the ways taken, in order }; nil when there's none.
-- "I'm in Zoram'gar Outpost ... it's not telling me to use the Flight Master." The walk itself was
-- priced by the gates (9,935 yd round by the Barrens), but a walk to the flight master you stood at and
-- on from there was priced as the straight line over the mountains (1,315 yd), and that, all walking,
-- came out quickest, so the flight to Sun Rock was never weighed ("nothing else comes close"). The walk
-- is walkSec, measured as you'd really walk it; the legs here only count as part of another way.
-- Each place is there twice: before anything but walking ("@you"), and after ("@you+").
-- (26.53.97) So a flight out and straight back was a way too, the cheapest one where you and the step both have the same
-- flight master nearest: "quickest other way: fly Grom'gol to Grom'gol, 5m 27s", two flights to end where you began. A
-- way passes no place twice: such a one is left out, and the quickest that doesn't is looked for.
-- worth: seconds (nil: any): when even the one that comes back takes this long, no other is worth looking for.
-- Pure: the first place a way comes back to, or nil.
function T.Twice(path)
    local seen = {}
    for i, w in ipairs(path) do
        if i == 1 then seen[w.a] = true end
        if seen[w.b] then return w.b end
        seen[w.b] = true
    end
    return nil
end
T.BACK_TRIES = 4   -- places left out one after another at most
function T.ShortestNotOnFoot(ways, worth)
    local layered = {}
    for _, w in ipairs(ways or {}) do
        if w.kind == "walk" then
            layered[#layered + 1] = { a = w.a, b = w.b, sec = w.sec, orig = w }
            layered[#layered + 1] = { a = w.a .. "+", b = w.b .. "+", sec = w.sec, orig = w }
        else
            layered[#layered + 1] = { a = w.a, b = w.b .. "+", sec = w.sec, orig = w }
            layered[#layered + 1] = { a = w.a .. "+", b = w.b .. "+", sec = w.sec, orig = w }
        end
    end
    local function find(ban, tries)
        local total, path = T.Shortest(layered, T.YOU, T.STEP .. "+", ban)
        if not total then return nil end
        local out = {}
        for i, w in ipairs(path) do out[i] = w.orig end
        local twice = T.Twice(out)
        if not twice then return total, out end
        if tries >= T.BACK_TRIES or (worth and total >= worth) then return nil end
        -- (Any way that passes it once does so either before its first flight or after it.)
        local best, by
        for _, place in ipairs({ twice, twice .. "+" }) do
            local b = { [place] = true }
            for k in pairs(ban or {}) do b[k] = true end
            local sec, p2 = find(b, tries + 1)
            if sec and (not best or sec < best) then best, by = sec, p2 end
        end
        return best, by
    end
    return find(nil, 0)
end

-- Pure (26.53.25): the same way with another flight from the same flight master, on foot from where it lands: the quickest
-- one, or the one to `want`. ways: T.Edges; path, total: the quickest way of all (T.ShortestNotOnFoot).
-- -> { from, to, sec, hops } or nil (no flight at the end of it, or no other)
-- To Razorfen Downs from Orgrimmar, Freewind Post and Brackenwall Village are 13 seconds apart in seven and a half
-- minutes: the log said the one and not that there was another, and a change of speed could turn the route round.
function T.OtherFlight(ways, path, total, want)
    local first
    for i, w in ipairs(path) do if w.kind == "fly" then first = i break end end
    local n = #path
    if not first or n <= first or path[n].kind ~= "walk" or path[n].b ~= T.STEP then return nil end
    local tail = 0
    for i = first, n do
        if i < n and path[i].kind ~= "fly" then return nil end
        tail = tail + path[i].sec
    end
    local from, to, on = path[first].a, path[n].a, {}
    for _, w in ipairs(ways) do
        if w.kind == "walk" and w.b == T.STEP and (not on[w.a] or w.sec < on[w.a].sec) then on[w.a] = w end
    end
    local best, fly
    for _, w in ipairs(ways) do
        if w.kind == "fly" and w.a == from and w.b ~= to and on[w.b] and (want == nil or w.b == want) then
            local sec = w.sec + on[w.b].sec
            if not best or sec < best then best, fly = sec, w end
        end
    end
    if not fly then return nil end
    local hops = {}
    for i = 1, first - 1 do hops[i] = path[i] end
    hops[first], hops[first + 1] = fly, on[fly.b]
    return { from = from, to = fly.b, sec = total - tail + best, hops = hops }
end

-- Pure: the quickest way for this leg when it isn't simply walking, or nil
-- when walking is the way (or about as quick: it has to take less than
-- `saves` of the walk; a way with your hearthstone in it has to save
-- T.HEARTH_SAVE seconds and T.HEARTH_SHARE of the walk, or it's left out).
--   -> { sec, walkSec, kind = the first hop that isn't a walk ("fly" | "hearth" | "cast"),
--        from, to = the first and last flight master flown between (nil: no flight),
--        hops = { the ways, in order } }
-- (26.53.25) stay: the flight chosen for this step before ({ from, to }): it stays the way while it's a flight from the
-- same flight master and no other is more than T.CLOSE quicker.
function T.Plan(p, pt, places, speed, flightSec, walkYd, saves, extra, onFoot, stay)
    if not (p and pt and p.wx and pt.wx and p.cont ~= nil and pt.cont ~= nil) then return nil end
    speed = (type(speed) == "number" and speed > 0) and speed or 7
    if p.cont == pt.cont then walkYd = walkYd or dist(p.wx, p.wy, pt.wx, pt.wy) end
    if onFoot and walkYd then walkYd = onFoot(p, pt, walkYd) end
    local walkSec = walkYd and (walkYd / speed) or huge
    local ways = T.Edges(p, pt, places, speed, flightSec, walkYd, extra, onFoot)
    T.lastBest, T.lastWalkSec = nil, walkSec
    for _ = 1, 2 do
        -- (0.35.788) Only ways with something other than walking in them: the walk is walkSec.
        local total, path = T.ShortestNotOnFoot(ways, walkSec * (saves or T.SAVES))
        if not total then return nil end
        local first, from, to, hearth
        for _, w in ipairs(path) do
            if w.kind ~= "walk" then first = first or w end
            -- (0.35.765) A zeppelin first: where it goes from and to (the arrow leads to its tower).
            if w == first and w.kind == "ride" then from, to = w.from, w.to end
            if w.kind == "fly" and first.kind ~= "ride" then from = from or w.a; to = w.b end
            if w.kind == "hearth" then hearth = true end
        end
        if not first then return nil end
        local saving = walkSec - total
        if hearth and not (saving >= T.HEARTH_SAVE and saving >= walkSec * T.HEARTH_SHARE) then
            -- Not worth the hour's wait: the quickest way without it.
            local kept = {}
            for _, w in ipairs(ways) do if w.kind ~= "hearth" then kept[#kept + 1] = w end end
            ways = kept
        else
            local other, kept = T.OtherFlight(ways, path, total), nil
            if stay and other and stay.from == other.from and stay.to ~= to then
                local same = stay.to == other.to and other or T.OtherFlight(ways, path, total, stay.to)
                if same and same.sec <= total * (1 + T.CLOSE) then
                    other, kept = { from = other.from, to = path[#path].a, sec = total }, true
                    path, total, to = same.hops, same.sec, same.to
                end
            end
            -- (0.35.685: kept for the log, taken or not: "it didn't tell me to fly from Sun Rock".)
            T.lastBest = { sec = total, walkSec = walkSec, kind = first.kind, from = from, to = to, name = first.name,
                           other = other and { to = other.to, sec = other.sec } or nil, kept = kept }
            if total >= walkSec * (saves or T.SAVES) then return nil end
            return { sec = total, walkSec = walkSec, kind = first.kind, from = from, to = to, hops = path,
                     dock = first.kind == "ride" and first.a or nil, name = first.name }
        end
    end
    return nil
end

-- Pure: a way in words: "hearthstone to Camp Taurajo, then fly Camp Taurajo to Crossroads".
function T.Say(way)
    local parts, flyFrom, flyTo = {}, nil, nil
    local function flush()
        if flyFrom then parts[#parts + 1] = string.format("fly from %s to %s", tostring(flyFrom), tostring(flyTo)) end
        flyFrom, flyTo = nil, nil
    end
    for _, w in ipairs(way and way.hops or {}) do
        if w.kind == "fly" then
            flyFrom, flyTo = flyFrom or w.a, w.b
        else
            flush()
            if w.kind == "hearth" then parts[#parts + 1] = "hearthstone to " .. tostring(w.name or "your inn")
            elseif w.kind == "ride" then parts[#parts + 1] = string.format("%s from %s to %s", tostring(w.name or "zeppelin"), tostring(w.from), tostring(w.to))
            elseif w.kind == "carry" then parts[#parts + 1] = "talk to " .. tostring(w.name) .. (w.say and (" (" .. tostring(w.say) .. ")") or (w.to and (" (a ride to " .. tostring(w.to) .. ")") or ""))   -- (0.35.960)
            elseif w.kind == "cast" then parts[#parts + 1] = "cast " .. tostring(w.name or "your travel spell") end
        end
    end
    flush()
    return table.concat(parts, ", then ")
end

-- Pure: the arrow's line while it leads you to a flight master.
function T.Text(way, yards)
    if not way then return "" end
    yards = math.floor((yards or 0) + 0.5)
    if way.kind == "ride" then   -- (0.35.765)
        local what = tostring(way.name or "zeppelin")
        if yards <= T.AT then return string.format("Take the %s to %s", what, tostring(way.to)) end
        return string.format("%d yd to the %s at %s: ride to %s", yards, what, tostring(way.from), tostring(way.to))
    end
    if yards <= T.AT then return string.format("Talk to the flight master: fly to %s", tostring(way.to)) end
    return string.format("%d yd to the flight master: fly from %s to %s", yards, tostring(way.from), tostring(way.to))
end

-- Pure: the card's line about it.
function T.Hint(way, fmtSeconds)
    if not way then return nil end
    fmtSeconds = fmtSeconds or tostring
    local walk = way.walkSec and way.walkSec < huge and (", not " .. fmtSeconds(way.walkSec) .. " on foot") or ""
    if way.kind == "fly" then
        return string.format("Quicker by air (%s%s): the arrow takes you to the flight master at %s. Fly to %s.",
            fmtSeconds(way.sec), walk, tostring(way.from), tostring(way.to))
    end
    if way.kind == "ride" then   -- (0.35.765)
        return string.format("Quicker by %s (%s%s): the arrow takes you to its tower at %s. Ride to %s, then: %s.",
            tostring(way.name or "zeppelin"), fmtSeconds(way.sec), walk, tostring(way.from), tostring(way.to), T.Say(way))
    end
    if way.kind == "carry" then return string.format("Quicker (%s%s): %s.", fmtSeconds(way.sec), walk, T.Say(way)) end   -- (0.35.960)
    return string.format("Quicker (%s%s): %s. Your call: Flow never casts it for you.", fmtSeconds(way.sec), walk, T.Say(way))
end

-- Pure: the walled place a flight master is in, by their name ("Thunder Bluff,
-- Mulgore"), or nil. walled: { { region = map, name = "Thunder Bluff" } }
function T.WalledOf(name, walled)
    name = tostring(name)
    for _, w in ipairs(walled or {}) do
        if type(w.name) == "string" and w.name ~= "" and name:sub(1, #w.name) == w.name then return w.region end
    end
    return nil
end

-- The walled place a map is in, or nil for the open.
local function regionOf(map)
    local G = ns.gates
    if not (G and G.Region and map) then return nil end
    local r = G.Region(map)
    return (r and G.Walled(r) and r) or nil
end

-- The flight masters you know, as a list (each with the walled place it's in).
function T.Masters()
    local walled, G = {}, ns.gates
    if G and G.Name then
        for region in ns:Each("walledMap") do walled[#walled + 1] = { region = region, name = G.Name(region) } end
    end
    local list = {}
    for name, n in pairs(ns.db and ns.db.flights or {}) do
        if type(n) == "table" and n.wx then
            list[#list + 1] = { name = name, cont = n.cont, wx = n.wx, wy = n.wy, walled = T.WalledOf(name, walled) }
        end
    end
    return list
end

-- Where the travel spells you know land, and the casts that take you there.
--   -> places (to add to the flight masters), jumps
function T.Spells()
    local places, jumps = {}, {}
    local TS, N = ns.travelSpells, ns.nav
    if not (TS and TS.Mine and N) then return places, jumps end
    local ok, mine = pcall(TS.Mine)
    for _, s in ipairs(ok and mine or {}) do
        local cont, wx, wy = N:ToWorld(s.map, 0.5, 0.5)
        if cont and wx then
            local name = "@spell:" .. s.name
            places[#places + 1] = { name = name, cont = cont, wx = wx, wy = wy, landing = true, walled = regionOf(s.map),
                                    onward = s.fly ~= false }
            jumps[#jumps + 1] = { to = name, sec = T.CAST + T.LOAD, kind = "cast", name = s.name, from = "any" }
        end
    end
    return places, jumps
end

-- (0.35.765) The zeppelins and boats that stay on one continent, from the crossings you may take
-- (Crossings.lua, C.List: your faction's, their ends corrected from your own trips). -> places, ways
function T.Shuttles()
    local C = ns.crossings
    if not (C and C.List) then return {}, {} end
    local ok, all = pcall(C.List)
    local list = {}
    for _, e in ipairs(ok and all or {}) do
        local cr = e.cr
        if e.a and e.b and e.a.cont == e.b.cont and cr and cr.a and cr.b then
            local function spot(at, def)
                return { name = def.name, place = def.place, cont = at.cont, wx = at.wx, wy = at.wy, walled = regionOf(def.map) }
            end
            list[#list + 1] = { key = e.key, how = cr.how, sec = cr.sec, a = spot(e.a, cr.a), b = spot(e.b, cr.b) }
        end
    end
    return T.ShuttleWays(list)
end

-- (0.35.960) Pure: someone who carries you (Rides.lua: the druids' flight out of Moonglade) as places and a
-- way of this graph. "Cast, ride, then fly" was priced for the route (0.35.943: Crossings.lua
-- C.Onward, Rides.lua R.Way's way on) but the arrow's "Quicker: ..." line couldn't offer it: a ride
-- wasn't a way here, so a cast to Moonglade ended in a walk across Kalimdor and lost. Priced as the
-- route prices it (R.Cost): the talk and take-off, and the flight at R.SPEEDUP times a run.
--   list: { { name, say, toName, npc = { cont, wx, wy, walled }, land = { cont, wx, wy, walled } } }
--   speed: yards a second on the ground; talk: yards the talk is worth; speedup: how much faster it flies
--   -> places ({ name = "@carry:Name:a" where they stand, ":b" where you land; dock = true }), ways (one way only)
function T.CarryWays(list, speed, talk, speedup)
    local places, ways = {}, {}
    speed = (type(speed) == "number" and speed > 0) and speed or 7
    for _, r in ipairs(list or {}) do
        local a, b = r.npc, r.land
        if a and b and a.wx and b.wx and a.cont == b.cont then
            local na, nb = "@carry:" .. tostring(r.name) .. ":a", "@carry:" .. tostring(r.name) .. ":b"
            places[#places + 1] = { name = na, cont = a.cont, wx = a.wx, wy = a.wy, walled = a.walled, dock = true, title = r.name }
            places[#places + 1] = { name = nb, cont = b.cont, wx = b.wx, wy = b.wy, walled = b.walled, dock = true, title = r.toName }
            ways[#ways + 1] = { a = na, b = nb, kind = "carry", sec = ((talk or 40) + dist(a.wx, a.wy, b.wx, b.wy) / (speedup or 4.5)) / speed,
                                name = r.name, say = r.say, to = r.toName }
        end
    end
    return places, ways
end

-- The ones that carry you (your class and faction, Rides.lua R.Mine), where Flow knows where they stand. -> places, ways
function T.Carries(speed)
    local R = ns.rides
    if not (R and R.Mine) then return {}, {} end
    local ok, mine = pcall(R.Mine)
    local list = {}
    for _, r in ipairs(ok and mine or {}) do
        local function spot(s) return { cont = s.cont, wx = s.wx, wy = s.wy, walled = regionOf(s.map) } end
        list[#list + 1] = { name = r.name, say = r.say, toName = r.toName, npc = spot(r.npc), land = spot(r.land) }
    end
    return T.CarryWays(list, speed, R.TALK, R.SPEEDUP)
end

-- Your hearthstone: the inn it's set to and the cast, when Flow knows the inn
-- and the game says how long is left on it. -> place, jump; or nil and why.
function T.Hearth()
    local H, N = ns.hearth, ns.nav
    if not (H and H.BindPoint and H.CooldownLeft and N) then return nil, "no hearthstone module" end
    local okB, p, bind = pcall(H.BindPoint, H)
    if not (okB and p) then return nil, "Flow doesn't know the inn it's set to" end
    local okC, left = pcall(H.CooldownLeft, H)
    if not okC or type(left) ~= "number" then return nil, "you carry none, or the game won't say its cooldown" end
    local cont, wx, wy = N:ToWorld(p.map, p.x, p.y)
    if not (cont and wx) then return nil, "its inn has no place on the map" end
    return { name = "@inn", cont = cont, wx = wx, wy = wy, landing = true, walled = regionOf(p.map) },
           { to = "@inn", sec = left + T.CAST + T.LOAD, kind = "hearth", name = bind, from = "you" }, left
end

-- (0.35.685) A walk as you've learned it goes: what your own trips between those spots (or those
-- neighbourhoods) took, when that's longer than the straight line (Legs.lua, which the route's order
-- already used). The arrow's "walk or fly" priced every walk as the straight line: from Sun Rock
-- Retreat that's over the mountains into Ashenvale, and a flight saved too little to be offered.
-- (26.51.25) And by the ways between maps, for a leg between two open zones (Gates.lua G.OpenWalk): the walk
-- to a flight master in the next zone, or on from where you land, as the arrow counts a walk.
function T.OnFoot(a, b, d)
    if not d then return d end
    local out = d
    local G = ns.gates
    if G and G.OpenWalk then
        local okG, g = pcall(G.OpenWalk, a, b, d)
        if okG and type(g) == "number" and g > out then out = g end
    end
    local L = ns.legs
    if not (L and L.Yards and L.On and L.On()) then return out end
    local ok, yards = pcall(L.Yards, a, b, d)
    if ok and type(yards) == "number" and yards > out then return yards end
    return out
end

-- Pure: the log line of one walk-or-fly choice. best: T.lastBest (nil: no other way); fmt(seconds) -> text.
-- (26.52.21) how: what the walk is and who asked ("the arrow: by the ways between zones"), said after it.
function T.ChoiceLine(walkSec, best, saves, fmt, taken, how)
    fmt = fmt or function(s) return string.format("%d s", math.floor(s)) end
    saves = saves or T.SAVES
    local said = how and string.format(" [the walk: %s]", how) or ""
    if not best then return string.format("walk or fly: on foot %s, the quickest way (nothing else comes close)%s", fmt(walkSec or 0), said) end
    local what = (best.kind == "fly" and string.format("fly %s to %s", tostring(best.from), tostring(best.to)))
        or (best.kind == "ride" and string.format("%s %s to %s", tostring(best.name or "zeppelin"), tostring(best.from), tostring(best.to)))
        or tostring(best.kind)
    -- (26.52.86) Standing on the flight master's own spot the walk is a hair over nothing, and the share a number the game's %d
    -- refuses ("integer overflow"): under a second counts as one.
    local share = (walkSec and walkSec > 0) and math.floor(best.sec / math.max(1, walkSec) * 100 + 0.5) or 0
    -- (26.53.25) The next best flight and its time: two that are close say so.
    local other = best.other and string.format("; the next best flight: to %s, %s%s", tostring(best.other.to), fmt(best.other.sec),
        best.kept and string.format(" (the one chosen before stays: no more than %d%% between them)", math.floor(T.CLOSE * 100 + 0.5)) or "") or ""
    return string.format("walk or fly: on foot %s; quickest other way: %s, %s (%d%% of the walk; Flow takes it under %d%%): %s%s%s",
        fmt(walkSec or 0), what, fmt(best.sec), share, math.floor(saves * 100 + 0.5), taken and "taken" or "walking", other, said)
end

-- Logged once a step's spot, and again when the walk to it changes by more than T.WALK_CHANGE (26.52.21: from
-- Thunder Bluff the walk to the same step read 22m 50s, then 6m 25s a minute later, and only the first was
-- certain to be logged; now each change is, with what the walk was and who asked, at most every T.WALK_NOTE_SECS).
T.WALK_CHANGE, T.WALK_NOTE_SECS = 0.25, 10
-- Pure: log this choice? noted: { key, walkSec, at } (the last logged); -> true when it's a new spot, or the
-- same spot's walk changed by more than T.WALK_CHANGE and the last line is T.WALK_NOTE_SECS old.
-- (26.53.25) Or the flight is to somewhere else than the one last logged (to).
function T.NoteAgain(noted, key, walkSec, now, to)
    if not (noted and noted.key == key) then return true end
    if to and noted.to and to ~= noted.to then return now - (noted.at or -math.huge) >= T.WALK_NOTE_SECS end
    local was, is = tonumber(noted.walkSec), tonumber(walkSec)
    if not (was and is) then return false end
    local changed = math.abs(is - was) > T.WALK_CHANGE * math.max(was, is, 1)
    return changed and now - (noted.at or -math.huge) >= T.WALK_NOTE_SECS
end
T.noted = {}
function T.NoteChoice(pt, way, best, how)
    if not (pt and pt.wx) then return end
    -- (Once a place, 100 yards across: a step that moves as you do, the nearest of a mob's spots, isn't a new choice.)
    local key = string.format("%d:%d", math.floor(pt.wx / 100), math.floor(pt.wy / 100))
    local N = ns.nav
    local walkSec = (way and way.walkSec) or (best and best.walkSec) or T.lastWalkSec
    local now = GetTime()
    if not T.NoteAgain(T.noted, key, walkSec, now, best and best.to) then return end
    T.noted = { key = key, walkSec = walkSec, at = now, to = best and best.to }
    T.notedAt = key
    T.lastChoice = T.ChoiceLine(walkSec, best, nil, N and N.FormatSeconds, way ~= nil, how)
    ns:Log("nav", T.lastChoice)
end

-- (26.53.25) The flight chosen for a step's spot, by the spot (100 yards across): T.Plan's `stay`.
T.stays, T.staysN = {}, 0
local function stayKey(pt) return tostring(pt.cont) .. ":" .. math.floor(pt.wx / 100) .. ":" .. math.floor(pt.wy / 100) end
local function noteStay(key, way)
    if not (way and way.from and way.to and way.kind ~= "ride") then return end
    if not T.stays[key] then
        if T.staysN >= 60 then T.stays, T.staysN = {}, 0 end
        T.staysN = T.staysN + 1
    end
    T.stays[key] = { from = way.from, to = way.to }
end
ns:Register("testAside", "flight choice", { of = function() return T end, empty = { "stays" }, keep = { "staysN" } })

-- The quickest way for the leg from p to pt now, or nil: T.Plan over what
-- you know. (Not while you're on a flight: then you're already on your way.)
-- (26.52.12) onFoot: only ways that start where you stand: no hearthstone and no travel spell (T.WayOnFoot).
function T.Now(p, pt, walkYd, speed, onFoot, how)
    local N = ns.nav
    if not (N and p and pt and pt.wx) then return nil end
    if UnitOnTaxi and UnitOnTaxi("player") then return nil end
    local places = T.Masters()
    local jumps = {}
    if not onFoot then
        local landings
        landings, jumps = T.Spells()
        for _, l in ipairs(landings) do places[#places + 1] = l end
        local inn, cast = T.Hearth()
        if inn then places[#places + 1] = inn; jumps[#jumps + 1] = cast end
    end
    local docks, rides = T.Shuttles()   -- (0.35.765: the zeppelin from Grom'gol to Undercity)
    for _, d in ipairs(docks) do places[#places + 1] = d end
    -- (0.35.960) And someone who carries you: "cast Teleport: Moonglade, then the druids' flight, then fly".
    local speedNow = speed or N.TripSpeed()
    local stands, carries = T.Carries(speedNow)
    for _, d in ipairs(stands) do places[#places + 1] = d end
    if #places < 2 and #jumps == 0 then return nil end
    p.region, pt.region = regionOf(p.map), regionOf(pt.map)
    -- A flight master inside a walled place you're outside of: by its gate, when Flow knows one.
    local G = ns.gates
    for _, m in ipairs(places) do
        if not m.landing and m.walled and m.walled ~= p.region and G and G.Via and p.map then
            local via = G.Via(p, { cont = m.cont, wx = m.wx, wy = m.wy, map = m.walled })
            m.fromYou = (via and via.points and via.points[1] and via.yards) or false
        end
    end
    local extra = T.JumpWays(places, jumps)
    for _, r in ipairs(rides) do extra[#extra + 1] = r end
    for _, r in ipairs(carries) do extra[#extra + 1] = r end
    -- (The way on foot leaves the diagnostics' last choice as the arrow's own: T.lastBest is put back.)
    local best, walkSec = T.lastBest, T.lastWalkSec
    local spot = stayKey(pt)
    local way = T.Plan(p, pt, places, speedNow, N.FlightSeconds, walkYd, nil, extra, T.OnFoot, T.stays[spot])
    noteStay(spot, way)
    if onFoot then T.lastBest, T.lastWalkSec = best, walkSec else T.NoteChoice(pt, way, T.lastBest, how) end
    if way and (way.kind == "fly" or way.kind == "ride") then
        local at = way.kind == "ride" and way.dock or way.from
        for _, m in ipairs(places) do
            if m.name == at then way.point = { cont = m.cont, wx = m.wx, wy = m.wy, map = m.walled } end
        end
    end
    return way
end

-- The same, kept a second for each step's spot (the arrow asks ten times a second).
local kept = setmetatable({}, { __mode = "k" })
-- (26.52.21) how: the walk's kind and who asks, for the log (N.WalkEstimate).
function T.Way(p, pt, walkYd, how)
    if not (p and pt) then return nil end
    local now = GetTime()
    local c = kept[pt]
    if c and now - c.at < 1 and math.abs((c.yd or 0) - (walkYd or 0)) < 30 then return c.way or nil end
    -- (26.53.66) The same leg, only a second older: in a frame with room for it (Turns.lua), a second more at most.
    if c and now - c.at < 2 and math.abs((c.yd or 0) - (walkYd or 0)) < 30 and ns.planJob.On() and ns.turns.Full(T.wayCost) then return c.way or nil end
    local t0 = debugprofilestop and debugprofilestop() or 0
    -- (0.35.794) Timed on its own row ("the game locks up every 2 or 3 seconds": the arrow's row had grown
    -- to 2.8 ms a call and 2.4 MB a second of memory, and couldn't say which part of it).
    if not T.timedNow then T.timedNow = ns.perf and ns.perf.Wrap and ns.perf.Wrap("arrow: walk or fly (1/s)", T.Now) or T.Now end
    local ok, way = pcall(T.timedNow, p, pt, walkYd, nil, nil, how)
    way = ok and way or nil
    T.wayCost = math.max(debugprofilestop and debugprofilestop() - t0 or 0, (T.wayCost or 0) * 0.8)
    kept[pt] = { at = now, yd = walkYd, way = way or false }
    return way
end

-- (26.52.12) Pure: does this way start with a cast you'd make (your hearthstone, a travel spell)? Flow
-- never casts for you, so the arrow can't lead along it: it leads along T.WayOnFoot instead.
function T.CastFirst(way)
    return type(way) == "table" and (way.kind == "hearth" or way.kind == "cast") or false
end

-- (26.52.12) The quickest way that starts where you stand: on foot, a flight, a zeppelin, someone who
-- carries you; no hearthstone and no travel spell. Kept a second for each spot, as T.Way.
-- "The text above my arrow says fly to Thunder Bluff, but the arrow's not routing me to the flight
-- master." By Splintertree Post's flight master, the hearthstone came ready: "hearthstone to Freewind
-- Post, then fly" became the quickest way, the flight step became Freewind Post's (7,400 yd away), and
-- the arrow walked there through the Barrens. The arrow leads along this way; the cast is offered.
local keptOnFoot = setmetatable({}, { __mode = "k" })
function T.WayOnFoot(p, pt, walkYd)
    if not (p and pt) then return nil end
    local now = GetTime()
    local c = keptOnFoot[pt]
    if c and now - c.at < 1 and math.abs((c.yd or 0) - (walkYd or 0)) < 30 then return c.way or nil end
    local ok, way = pcall(T.Now, p, pt, walkYd, nil, true)
    way = ok and way or nil
    keptOnFoot[pt] = { at = now, yd = walkYd, way = way or false }
    return way
end

-------------------------------------------------------------------------------
-- The planner: what a trip between two steps costs, by the same ways.
-------------------------------------------------------------------------------

-- Pure: the quickest seconds between every pair of places (flights, the walk
-- from where a cast lands to a flight master, and casts from anywhere).
--   -> D, where D[i][j] is seconds from places[i] to places[j] (math.huge: no way)
--   breathe (26.53.55): called between its rounds, for a plan worked out a little a frame (Planner.lua)
function T.Hubs(places, speed, flightSec, jumps, rides, breathe)
    local n, D = #places, {}
    local index = {}
    for i, m in ipairs(places) do index[m.name] = i end
    for i = 1, n do
        local row, m = {}, places[i]
        for j = 1, n do
            local o, sec = places[j], huge
            if i == j then sec = 0
            elseif not o.landing then
                if m.dock or o.dock then   -- (0.35.765) on foot to or from a zeppelin tower
                    local d = walkIn({ cont = m.cont, wx = m.wx, wy = m.wy, region = m.walled }, o)
                    if d then sec = d / speed end
                elseif not m.landing then
                    local f = o.cont == m.cont and flightSec(m.name, o.name)
                    if type(f) == "number" then sec = f end
                elseif m.onward ~= false then
                    local d = walkIn({ cont = m.cont, wx = m.wx, wy = m.wy, region = m.walled }, o)
                    if d then sec = d / speed end
                end
            end
            row[j] = sec
        end
        D[i] = row
        if breathe then breathe() end
    end
    for _, r in ipairs(rides or {}) do   -- (0.35.765) the zeppelin rides
        local i, j = index[r.a], index[r.b]
        if i and j and r.sec < D[i][j] then D[i][j] = r.sec end
    end
    for _, jmp in ipairs(jumps or {}) do
        local j = jmp.from == "any" and index[jmp.to]
        if j then
            for i = 1, n do if i ~= j and jmp.sec < D[i][j] then D[i][j] = jmp.sec end end
        end
    end
    for k = 1, n do
        if breathe then breathe() end
        local Dk = D[k]
        for i = 1, n do
            local Di = D[i]
            local ik = Di[k]
            if ik < huge then
                for j = 1, n do
                    local s = ik + Dk[j]
                    if s < Di[j] then Di[j] = s end
                end
            end
        end
    end
    return D
end

-- Pure: the few places nearest a spot, by what the walk costs.
--   walk(m) -> yards or nil; -> { { i = index, sec } }, at most `keep`
function T.Nearest(places, walk, speed, keep)
    local out = {}
    for i, m in ipairs(places) do
        local d = walk(m)
        if d then
            local sec, at = d / speed, #out + 1
            while at > 1 and out[at - 1].sec > sec do at = at - 1 end
            if at <= keep then
                table.insert(out, at, { i = i, sec = sec })
                out[keep + 1] = nil
            end
        end
    end
    return out
end

-- Pure: the seconds from spot a to spot b by the places, or nil when there's no such way.
--   fromA: T.Nearest of the flight masters by the walk from a, plus the casts ({ i, sec });
--   toB: T.Nearest of all places by the walk on to b
--   -> seconds, and (0.35.943) the places it goes in and out by (indexes; in by a cast: cast = true)
function T.Through(fromA, toB, D)
    local best, bx, by
    for _, x in ipairs(fromA) do
        local row = D[x.i]
        for _, y in ipairs(toB) do
            if x.i ~= y.i or x.cast then
                local s = x.sec + row[y.i] + y.sec
                if s < huge and (not best or s < best) then best, bx, by = s, x, y end
            end
        end
    end
    return best, bx, by
end

-- (26.52.66) A place of the travel graph as a spot with its map, for the walk to it (Gates.lua G.PlanWalk keeps the
-- walks by the spot): one spot a place, kept. near: a map on the same continent. Its map stays unknown when the game can't say.
local placeSpots = {}
function T.PlaceSpot(m, near)
    local s = placeSpots[m.name]
    if not (s and s.cont == m.cont and s.wx == m.wx and s.wy == m.wy) then
        s = { cont = m.cont, wx = m.wx, wy = m.wy, map = m.map }
        placeSpots[m.name] = s
    end
    if not s.map and ns.gates and ns.gates.MapOf then s.map = ns.gates.MapOf(s, near) end
    return s
end

-- The planner's answer for one plan (Planner: air): the trip from spot a to
-- spot b by flights and travel spells, as the yards you'd run in that time;
-- nil when you know nothing to travel by. The places are solved once; each
-- spot's nearest places are worked out once.
-- (26.53.33) noCast: by flights and zeppelins alone, for a way whose own cast is told apart (WaysOut.lua).
--
-- (26.53.55) Which places lie nearest a spot, and how many yards off, is kept from one plan to the next: it doesn't
-- change while you play, and working it out again for every spot of every plan was the dearest part of ordering the
-- route (a third of it). Kept by the spot's own place, since a gather makes the spot tables new. All forgotten
-- when the places change (a flight path learned, another spell) or a way between maps does (what G.PlanWalk goes by).
T.SPOTS_KEPT = 5000   -- spots kept at most; you move, so each plan brings one more
-- (By flights and zeppelins alone, noCast, there are other places: kept apart.)
local spotsKept = { [true] = { n = 0 }, [false] = { n = 0 } }
local PLACE_FIELDS = { "name", "cont", "wx", "wy", "walled", "landing", "map" }
-- Pure: are these the same places, in the same order?
function T.SamePlaces(a, b)
    if not (a and b) or #a ~= #b then return false end
    for i = 1, #a do
        local x, y = a[i], b[i]
        for k = 1, #PLACE_FIELDS do
            local f = PLACE_FIELDS[k]
            if x[f] ~= y[f] then return false end
        end
    end
    return true
end
-- What a kept answer was worked out with: the ways learned, and the functions they're read through.
local function waysNow()
    local G, N = ns.gates or {}, ns.nav or {}
    return { G.walkGen or false, G.PlanWalk or false, G.Region or false, G.Touching or false, G.Between or false, G.Walled or false,
             N.SpotMap or false, ns.trailWalk and ns.trailWalk.built or false }
end
local function keptSpots(places, noCast)
    local ways, k = waysNow(), spotsKept[noCast]
    local good = k.places ~= nil and k.n <= T.SPOTS_KEPT and T.SamePlaces(k.places, places)
    for i = 1, #ways do good = good and k.ways[i] == ways[i] end
    if not good then
        k = { n = 0, places = places, ways = ways, from = {}, to = {} }
        spotsKept[noCast] = k
    end
    return k
end
T._Kept = function(noCast) return spotsKept[noCast == true] end   -- (tests)
-- A spot's row in the kept answers (its map, then its place), made when it's new.
local function keptRow(side, pt)
    local m = side[pt.map or 0]
    if not m then m = {}; side[pt.map or 0] = m end
    local x = m[pt.wx]
    if not x then x = {}; m[pt.wx] = x end
    local y = x[pt.wy]
    if not y then y = {}; x[pt.wy] = y end
    return y
end
function T.PlanCost(noCast, breathe)
    local N = ns.nav
    local places = T.Masters()
    local masters = #places
    local landings, jumps = {}, {}
    if not noCast then landings, jumps = T.Spells() end
    for _, l in ipairs(landings) do places[#places + 1] = l end
    local docks, rides = T.Shuttles()   -- (0.35.765)
    for _, d in ipairs(docks) do places[#places + 1] = d end
    if masters < 2 and #jumps == 0 and #rides == 0 then return nil end
    local speed = N.TripSpeed()
    local D = T.Hubs(places, speed, N.FlightSeconds, jumps, rides, breathe)
    local index = {}
    for i, m in ipairs(places) do
        index[m.name] = i
        for j = 1, #places do D[i][j] = D[i][j] * speed end   -- (in yards from here on, as the spots' lists are)
    end
    local casts = {}
    for _, j in ipairs(jumps) do
        if j.from == "any" and index[j.to] then casts[#casts + 1] = { i = index[j.to], yd = j.sec * speed } end
    end
    local kept = keptSpots(places, noCast and true or false)
    local from, to = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
    -- (26.52.66) The walk to a flight master, and on from one, goes by the ways between zones, as every other walk of the
    -- plan does. It was the straight line: from the Alterac side of the hills Tarren Mill's flight master was 840 yd
    -- off and the quest givers beside him 1,551 (the pass), so flying out from there looked 700 yd shorter than stopping.
    local walk = ns.gates and ns.gates.PlanWalk and ns.gates.PlanWalk() or nil
    local function byWays(pt, s, list, onward)
        if not (walk and pt.map) or s.region then return end
        for _, e in ipairs(list) do
            local m = places[e.i]
            local at = m and not m.walled and T.PlaceSpot(m, pt.map) or nil
            if at and at.map then   -- (26.53.25: in one zone too: from where a flight lands your trails are known)
                local ok, yards
                if onward then ok, yards = pcall(walk, at, pt) else ok, yards = pcall(walk, pt, at) end
                if ok and type(yards) == "number" then e.yd = math.max(e.yd, yards) end
            end
        end
    end
    -- The few places nearest a spot: { { i, yd } }. onward: from them on to the spot, else from the spot to them.
    local function nearestOf(pt, onward)
        local row = keptRow(onward and kept.to or kept.from, pt)
        local list = row[pt.cont or 0]
        if list then return list end
        local s = { cont = pt.cont, wx = pt.wx, wy = pt.wy, region = regionOf(pt.map) }
        list = T.Nearest(places, onward and function(m) return walkOut(m, s) end
            or function(m) return (not m.landing) and walkIn(s, m) or nil end, 1, T.NEAR)
        for _, e in ipairs(list) do e.yd, e.sec = e.sec, nil end   -- (asked at a yard a second: yards)
        byWays(pt, s, list, onward)
        row[pt.cont or 0] = list
        kept.n = kept.n + 1
        return list
    end
    local nc = #casts
    return function(a, b)
        if not (a and b and a.wx and b.wx) then return nil end
        local fa = from[a]
        if not fa then fa = nearestOf(a, false); from[a] = fa end
        local tb = to[b]
        if not tb then tb = nearestOf(b, true); to[b] = tb end
        -- (T.Through, in yards and with nothing made: this is asked a few thousand times a plan.)
        local best, bx, by, byCast = huge, nil, nil, false
        local nb = #tb
        for k = 1, #fa do
            local x = fa[k]
            local i, yd, Di = x.i, x.yd, D[x.i]
            for q = 1, nb do
                local y = tb[q]
                if y.i ~= i then
                    local s = yd + Di[y.i] + y.yd
                    if s < best then best, bx, by = s, i, y.i end
                end
            end
        end
        for k = 1, nc do
            local x = casts[k]
            local i, yd, Di = x.i, x.yd, D[x.i]
            for q = 1, nb do
                local y = tb[q]
                local s = yd + Di[y.i] + y.yd
                if s < best then best, bx, by, byCast = s, i, y.i, true end
            end
        end
        if best == huge then return nil end
        -- (0.35.943) Also the first and last place of the way (a flight master's name; "@spell:..." for a
        -- cast, "@ride:..." for a zeppelin tower), for the words of a way on (T.OnwardWords).
        -- (26.52.66: and the first place itself, nil for a cast: where you leave from, Beside.lua.)
        return best, places[bx].name, places[by].name, not byCast and places[bx] or nil
    end
end

-- (0.35.943) The same answer, kept a few seconds for the parts of Flow that price a way on from where
-- something lands (a cast across the sea: Crossings.lua; a ride: Rides.lua) between plans.
T.KEEP_COST = 5
local costKept = { at = -100, fn = nil, key = nil }
function T.Cost()
    local now = GetTime and GetTime() or 0
    local FN = ns.flightNet
    local key = tostring(FN and FN.gen) .. ":" .. tostring(ns.nav and ns.nav.flightGen) .. ":" .. tostring(ns.db and ns.db.flights)
    if costKept.key ~= key or now - costKept.at > T.KEEP_COST then
        local ok, fn = pcall(T.PlanCost)
        costKept.fn, costKept.at, costKept.key = ok and fn or nil, now, key
    end
    return costKept.fn
end

-- Pure: a way by the travel graph in words, from the places it goes in and out by:
-- "fly Freewind Post to Orgrimmar"; nil when it isn't a flight between two flight masters.
function T.OnwardWords(from, to)
    if type(from) ~= "string" or type(to) ~= "string" or from == to then return nil end
    if from:sub(1, 1) == "@" or to:sub(1, 1) == "@" then return nil end
    local function short(name) return (name:match("^([^,]+)")) end
    return string.format("fly %s to %s", short(from), short(to))
end

-- /flow transit: the way to your next step, place by place.
function T.Lines()
    local N = ns.nav
    local cur = N and N.current
    local p = N and N:PlayerPos()
    local places = T.Masters()
    local masters = #places
    local landings, jumps = T.Spells()
    local inn, cast, left = T.Hearth()
    local out = { string.format("Flow: travel: %d flight master(s), %d travel spell(s); hearthstone: %s", masters, #landings,
        inn and (tostring(cast.name) .. (left > 0 and string.format(", %s left", N.FormatSeconds(left)) or ", ready")) or ("not counted (" .. tostring(cast) .. ")")) }
    -- (0.35.943) Which flights count is in "flight routes" (FlightNet.lua FN.Lines): a flight is planned
    -- only where the game has shown it. This line listed what the flight maps marked "unreachable"
    -- (0.35.765), which turned out to mean "not yours when the map was read", and was stale by the next
    -- flight path you learned.
    out[#out + 1] = "  which flights count: the \"flight routes\" section of the diagnostics"
    if not (cur and cur.point and p) then
        out[#out + 1] = "  no next step to travel to"
        for _, said in pairs(N.walkSaid or {}) do out[#out + 1] = "  last walk estimate: " .. said end
        return out
    end
    for _, l in ipairs(landings) do places[#places + 1] = l end
    if inn then places[#places + 1] = inn; jumps[#jumps + 1] = cast end
    local docks, rides = T.Shuttles()
    for _, d in ipairs(docks) do places[#places + 1] = d end
    if #rides > 0 then
        local names = {}
        for i = 1, #rides, 2 do names[#names + 1] = string.format("%s %s <-> %s", tostring(rides[i].name), tostring(rides[i].from), tostring(rides[i].to)) end
        out[#out + 1] = "  on this continent too: " .. table.concat(names, ", ")
    end
    local speed = N.TripSpeed()
    if N.TripLine then out[#out + 1] = N.TripLine() end
    out[#out + 1] = string.format("  to your next step: %d yd in a straight line, at %.1f yd a second", cur.d or 0, speed)
    -- (0.35.738) The walk the hearthstone is weighed against: along your paths when they join (TravelIcon.lua).
    local walk = ns.nav.HearthWalk and ns.nav.HearthWalk()
    if walk then out[#out + 1] = string.format("  the walk the hearthstone is weighed against: %d yd (your paths, or the straight line); it must save %d s and a quarter of the trip", walk, (ns.hearth and ns.hearth.MIN_SAVE) or 0) end
    p.region, cur.point.region = regionOf(p.map), regionOf(cur.point.map)
    local extra = T.JumpWays(places, jumps)
    for _, r in ipairs(rides) do extra[#extra + 1] = r end
    local stands, carries = T.Carries(speed)   -- (0.35.960: someone who carries you is a way too)
    for _, d in ipairs(stands) do places[#places + 1] = d end
    for _, r in ipairs(carries) do
        extra[#extra + 1] = r
        out[#out + 1] = string.format("  someone who carries you: %s (%s), %s", tostring(r.name), tostring(r.say or r.to), N.FormatSeconds(r.sec))
    end
    -- (0.35.788) The walk as the arrow weighs it: by the gates (N.GateWalk), then your paths; and the
    -- quickest way that isn't all walking, beside it. This section said "1315 yd in a straight line" and
    -- "walk: you -> the step" while the arrow's walk went 9,935 yd round by the Barrens.
    -- (26.52.21) By the one estimate every caller uses (N.WalkEstimate), with its kind.
    local est, via, estHow
    if N.WalkEstimate then est, via, estHow = N.WalkEstimate(p, cur.point, "the diagnostics") end
    local walkYd = T.OnFoot(p, cur.point, est or cur.d) or cur.d or 0
    if estHow then out[#out + 1] = "  the walk's estimate: " .. estHow end
    for who, said in pairs(N.walkSaid or {}) do
        if who ~= "the diagnostics" then out[#out + 1] = "  last walk estimate: " .. said end
    end
    out[#out + 1] = string.format("  the walk: %d yd (%s), %s", walkYd, (via and via.unknown and via.walked) and "your trails lead there"
        or (via and via.unknown) and "no known way on foot: the long way round"
        or (via and via.yards) and ("by the ways between zones, " .. (ns.gates and ns.gates.HowWords and ns.gates.HowWords(via.how) or "")) or "your paths, or the straight line", N.FormatSeconds(walkYd / speed))
    -- (26.51.25) Which way on foot: "via Stonetalon Mountains, The Barrens into Mulgore, 8274 yd" (Gates.lua G.ViaWords).
    local G = ns.gates
    local words = via and G and G.ViaWords and G.ViaWords(via, G.Name)
    if words then
        out[#out + 1] = string.format("  on foot: %s%s", words, (via.yards and not (via.unknown and not via.points[1])) and string.format(", %d yd", via.yards) or "")
    else
        out[#out + 1] = string.format("  on foot: no way between maps to pass (the same map, or one Flow has never seen you walk out of)%s",
            cur.point.map and "" or "; the step has no map of its own, so Flow places it by its world yards")
    end
    local ways = T.Edges(p, cur.point, places, speed, N.FlightSeconds, walkYd, extra, T.OnFoot)
    local total, path = T.ShortestNotOnFoot(ways)
    if not total then out[#out + 1] = "  no other way than walking (no flight, ride or cast reaches it)" else
        out[#out + 1] = "  the quickest other way:"
        for _, w in ipairs(path) do
            out[#out + 1] = string.format("    %s: %s -> %s, %s", w.kind, w.a == T.YOU and "you" or tostring(w.a),
                w.b == T.STEP and "the step" or tostring(w.b), N.FormatSeconds(w.sec))
        end
        out[#out + 1] = string.format("  in all %s (%d%% of the walk; taken under %d%%)", N.FormatSeconds(total),
            math.floor(total / math.max(1, walkYd / speed) * 100 + 0.5), math.floor(T.SAVES * 100 + 0.5))
        local other = T.OtherFlight(ways, path, total)
        if other then out[#out + 1] = string.format("  the next best flight: to %s, %s in all", tostring(other.to), N.FormatSeconds(other.sec)) end
    end
    local way = T.Now(p, cur.point, walkYd, nil, nil, estHow)
    out[#out + 1] = (way and way.kind == "fly" and ("  the arrow: to the flight master at " .. tostring(way.from) .. ", then fly to " .. tostring(way.to)))
        or (way and way.kind == "ride" and ("  the arrow: to the " .. tostring(way.name) .. " at " .. tostring(way.from) .. ", then: " .. T.Say(way)))
        or (way and ("  the arrow's line: quicker: " .. T.Say(way)))
        or "  the arrow: straight to the step (nothing saves enough)"
    -- (26.52.12) A way that starts with a cast: the arrow leads along the way that starts where you stand.
    if T.CastFirst(way) then
        local foot = T.Now(p, cur.point, walkYd, nil, true)
        local lead = N.ArrowWay and N.ArrowWay(cur.goal, way, foot)
        out[#out + 1] = lead and string.format("  the arrow (it never walks toward a cast): to the %s at %s, then: %s",
                lead.kind == "ride" and tostring(lead.name or "zeppelin") or "flight master", tostring(lead.from), T.Say(lead))
            or "  the arrow (it never walks toward a cast): on foot to the step (no way that starts where you stand has a flight in it)"
    end
    if T.lastChoice then out[#out + 1] = "  last choice: " .. T.lastChoice end
    return out
end
ns.commands.transit = function() for _, l in ipairs(T.Lines()) do print(l) end end
