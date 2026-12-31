-------------------------------------------------------------------------------
-- Flow - Nav/Crossings.lua
-- Crossing to another continent: zeppelins and boats as a step (0.35.369).
--
-- "All these current quest items are just telling me I need to go across a
-- continent ... I'd like an arrow to show me the fastest way to get across.
-- There's this concept already in the code base [gates] to pinpoint the
-- locations between zones ... and now we need intercontinental travel
-- gateways."
--
-- Gates.lua knows the ways between zones you walk through, and Flow knows
-- flights. A step across the sea was only ever a locked row with a sentence
-- ("Zeppelin from the tower outside Orgrimmar ..."). A crossing is the third
-- kind of way: a place you board on this continent and a place you land on
-- the other.
--
--   ns:Register("crossing", key, {
--       how = "zeppelin" | "boat", faction = "Horde" | "Alliance" | nil (anyone),
--       a = { name = "Orgrimmar", map = uiMapID, x = 50.8, y = 13.6 },
--       b = { name = "Undercity", map = uiMapID, x = 60.7, y = 58.8 } })
--
-- While steps of yours wait on another continent, the route gets one step a
-- continent: "Zeppelin to Undercity (3 steps wait in the Eastern Kingdoms)",
-- at the boarding place. Which crossing: the one that makes the trip
-- shortest, from where you stand to the boarding place plus from the landing
-- to the nearest of those steps. It's weighted to come after what's left to
-- do here; on a custom route whose line continues across the sea it's the
-- step the arrow leads to. Route includes has a tick for it.
--
-- Where the platforms are: the spots below are Classic's, good to within a
-- few dozen yards, and WoW: Forever may have moved some. So Flow corrects
-- them from you: when the continent changes under you close to a boarding
-- place Flow knows, where you stood becomes that boarding place and where
-- you appear becomes the landing (kept for all your characters).
-------------------------------------------------------------------------------

local _, ns = ...
local C = {}
ns.crossings = C

C.WEIGHT = 2.5       -- after the steps here (the planner: distance x weight)
C.NEAR = 250         -- yards from a boarding place: a continent change here corrects it
C.NAMES = { [0] = "the Eastern Kingdoms", [1] = "Kalimdor" }

-- (The classic map numbers: Durotar 1411, Tirisfal Glades 1420, Stranglethorn
-- Vale 1434, The Barrens 1413, Wetlands 1437, Dustwallow Marsh 1445, Darkshore 1439.)
ns:Register("crossing", "org-uc", { how = "zeppelin", faction = "Horde",
    a = { name = "Orgrimmar", place = "the zeppelin tower outside Orgrimmar", map = 1411, x = 50.8, y = 13.6 },
    b = { name = "Undercity", place = "the zeppelin tower outside Undercity", map = 1420, x = 60.7, y = 58.8 } })
ns:Register("crossing", "org-gromgol", { how = "zeppelin", faction = "Horde",
    a = { name = "Orgrimmar", place = "the zeppelin tower outside Orgrimmar", map = 1411, x = 50.6, y = 12.6 },
    b = { name = "Grom'gol", place = "the zeppelin tower at Grom'gol Base Camp", map = 1434, x = 31.5, y = 29.8 } })
ns:Register("crossing", "ratchet-bootybay", { how = "boat",
    a = { name = "Ratchet", place = "the dock at Ratchet", map = 1413, x = 63.7, y = 38.6 },
    b = { name = "Booty Bay", place = "the dock at Booty Bay", map = 1434, x = 25.9, y = 73.1 } })
ns:Register("crossing", "theramore-menethil", { how = "boat", faction = "Alliance",
    a = { name = "Theramore", place = "the dock at Theramore", map = 1445, x = 71.6, y = 56.4 },
    b = { name = "Menethil Harbor", place = "the dock at Menethil Harbor", map = 1437, x = 5.0, y = 63.5 } })
ns:Register("crossing", "auberdine-menethil", { how = "boat", faction = "Alliance",
    a = { name = "Auberdine", place = "the dock at Auberdine", map = 1439, x = 32.4, y = 43.8 },
    b = { name = "Menethil Harbor", place = "the dock at Menethil Harbor", map = 1437, x = 4.6, y = 57.1 } })

-- (0.35.765) A crossing can stay on one continent: then it's never the way to another continent (C.Best
-- only takes one that lands on another), but a way of the travel planner (Transit.lua, T.Shuttles), and
-- a step while the way to your next step starts with it (C.RideStep, 0.35.768). "It's telling
-- me to go from Booty Bay all the way up to Undercity ... Isn't there a place I need to pick up a
-- zeppelin in the middle of that?" Grom'gol's other tower goes to Undercity.
--   sec (optional): the ride and the usual wait for it, for the travel planner. A guess: Classic's
--   runs take about two minutes, one leaving every few.
ns:Register("crossing", "gromgol-uc", { how = "zeppelin", faction = "Horde", sec = 240,
    a = { name = "Grom'gol", place = "the zeppelin tower at Grom'gol Base Camp", map = 1434, x = 31.6, y = 29.1 },
    b = { name = "Undercity", place = "the zeppelin tower outside Undercity", map = 1420, x = 61.6, y = 59.2 } })

function C.On() return not (ns.db and ns.db.nav and ns.db.nav.crossings == false) end

local dist = ns.api.Dist

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- May you use it? (A faction's own, or anyone's.)
function C.Usable(cr, faction)
    return type(cr) == "table" and (cr.faction == nil or cr.faction == faction)
end

-- The best crossing from where you stand to steps on another continent.
--   list: { { key, cr, a = { cont, wx, wy }, b = { cont, wx, wy } } } (both
--         ends in world yards; a crossing works both ways)
--   me: { cont, wx, wy }; targets: { { cont, wx, wy } } on the other continent
--   -> { key, cr, from (the end you board at), to (where you land), board,
--        land (their world spots), yards } or nil when none joins the two
--   onward (0.35.943, optional): C.OnwardFn's answer, the way on from a landing as you can really
--   travel it; without it the straight line. The crossing kept also says: near (the yards on), on (that
--   way: C.Onward) and target (the step it's nearest to).
function C.Best(list, me, targets, onward)
    local best
    for _, e in ipairs(list or {}) do
        for _, way in ipairs({ { "a", "b" }, { "b", "a" } }) do
            local board, land = e[way[1]], e[way[2]]
            if board and land and board.cont == me.cont and land.cont ~= me.cont then
                local near, on, target = C.NearestOn(land, targets, onward)
                if near then
                    local yards = dist(me.wx, me.wy, board.wx, board.wy) + near
                    if not best or yards < best.yards then
                        best = { key = e.key, cr = e.cr, from = e.cr[way[1]], to = e.cr[way[2]], board = board, land = land, yards = yards,
                                 near = near, on = on, target = target }
                    end
                end
            end
        end
    end
    return best
end

-------------------------------------------------------------------------------
-- The way on from where a crossing or a cast lands (0.35.943)
--
-- "Flow just told me to use my Moonglade portal and fly to Org, but I don't
-- have the connecting flight path!" In Dun Morogh, with one step left in
-- Orgrimmar and the hearthstone ready and set to Freewind Post, the route said
-- "Cast Teleport: Moonglade". Each way across was measured by the straight line
-- from where it lands to the nearest step: Moonglade is 6,200 yd from Orgrimmar
-- and Freewind Post 7,300, so the teleport won. But from Freewind Post it's a
-- flight, and from Moonglade this druid could fly nowhere. Now the way on is
-- priced as the route prices any trip: the walk (by the ways between zones),
-- the flights you can take from there (Transit.lua, which flies only what the
-- game has shown: FlightNet.lua FN.Shown), or someone who carries you (the
-- druids' flight out of Moonglade, Rides.lua), whichever is least. And the step
-- says which it counts on: "Cast Teleport: Moonglade, then the druids' flight
-- to Thunder Bluff".
-------------------------------------------------------------------------------
C.PRICE = 12        -- the steps nearest a landing (by the straight line) whose way on is priced
C.THEN_MIN = 500    -- yards on foot from a landing worth a word in the step's text

-- Pure: the way on from a landing to a step. land, t: { cont, wx, wy, map };
--   walk(a, b) -> yards by the ways between zones (Gates.lua G.PlanWalk); air(a, b) -> yards, the first
--   and last place of the way (Transit.lua T.PlanCost); ride(a, b) -> a ride's way (Rides.lua R.Way).
--   -> { yards, how = "foot" | "fly" | "ride", foot = the walk, from, to (fly), ride (the way) }
function C.Onward(land, t, walk, air, ride)
    local foot = dist(land.wx, land.wy, t.wx, t.wy)
    local maps = land.map and t.map and land.map ~= t.map
    if walk and maps then
        local ok, w = pcall(walk, land, t)
        if ok and type(w) == "number" and w > foot then foot = w end
    end
    local best = { yards = foot, how = "foot", foot = foot }
    if air then
        local ok, yd, from, to = pcall(air, land, t)
        if ok and type(yd) == "number" and yd < best.yards then best = { yards = yd, how = "fly", foot = foot, from = from, to = to } end
    end
    if ride and maps then
        local ok, w = pcall(ride, land, t)
        if ok and type(w) == "table" and type(w.yards) == "number" and w.yards < best.yards then best = { yards = w.yards, how = "ride", foot = foot, ride = w } end
    end
    return best
end
-- The same with what you know now: a function (land, t) -> the way on.
-- noCast (26.53.33): with none of your travel spells in it (Transit.lua T.PlanCost).
function C.OnwardFn(noCast)
    local T, G, RD = ns.transit, ns.gates, ns.rides
    local air
    if noCast then air = T.PlanCost(true) else air = T and T.Cost and T.Cost() or nil end
    local walk = G and G.PlanWalk and G.PlanWalk() or nil
    local ride = RD and RD.Way and function(a, b)
        if noCast then return (RD.Way(a, b, nil, nil, nil, nil, air or false)) end
        return (RD.Way(a, b))
    end or nil
    return function(land, t) return C.Onward(land, t, walk, air, ride) end
end
-- Pure: the step a landing is nearest to, by the way on. -> yards, the way (C.Onward), the step's spot
--   targets: { { cont, wx, wy, map, text } }; onward: as above (nil: the straight line)
function C.NearestOn(land, targets, onward, keep)
    local list = {}
    for _, t in ipairs(targets or {}) do
        if t.cont == land.cont and t.wx then list[#list + 1] = { t = t, d = dist(land.wx, land.wy, t.wx, t.wy) } end
    end
    if #list == 0 then return nil end
    table.sort(list, function(x, y) return x.d < y.d end)
    if not onward then return list[1].d, { yards = list[1].d, how = "foot", foot = list[1].d }, list[1].t end
    local best, way, target
    for i = 1, math.min(#list, keep or C.PRICE) do
        local ok, w = pcall(onward, land, list[i].t)
        if not (ok and type(w) == "table" and type(w.yards) == "number") then w = { yards = list[i].d, how = "foot", foot = list[i].d } end
        if not best or w.yards < best then best, way, target = w.yards, w, list[i].t end
    end
    return best, way, target
end
-- Pure: the way on in words, for the step's own text: "the druids' flight to Thunder Bluff",
-- "fly Freewind Post to Orgrimmar", "6200 yd on foot"; nil for a short walk.
--   flyWords(from, to) -> "fly A to B" (Transit.lua T.OnwardWords)
function C.ThenWords(on, flyWords)
    if type(on) ~= "table" then return nil end
    if on.how == "ride" and on.ride then
        local r = on.ride
        local words = tostring(r.say or ("a ride to " .. tostring(r.toName or "there")))
        local fly = r.onFrom and flyWords and flyWords(r.onFrom, r.onTo) or nil
        return fly and (words .. ", then " .. fly) or words
    end
    if on.how == "fly" then return (flyWords and flyWords(on.from, on.to)) or "a flight from there" end
    if (on.yards or 0) >= C.THEN_MIN then return string.format("%d yd on foot", math.floor((on.yards or 0) / 100 + 0.5) * 100) end
    return nil
end
-- Pure: the same leg by leg, for the step's details and the diagnostics; each flight with why it counts.
--   canFly(from, to) -> true | false, the reason in words
function C.OnwardLine(on, flyWords, canFly)
    if type(on) ~= "table" then return "the way on isn't known" end
    local function fly(from, to)
        local words = flyWords and flyWords(from, to) or nil
        if not words then return "by a flight or a cast from there" end
        local _, why = false, nil
        if canFly then _, why = canFly(from, to) end
        return words .. (why and (" (" .. tostring(why) .. ")") or "")
    end
    if on.how == "ride" and on.ride then
        local r = on.ride
        return string.format("%d yd to %s, %s%s; worth %d yd of running in all (on foot %d)", math.floor(r.toNpc or 0), tostring(r.name),
            tostring(r.say or r.how or "a ride"), r.onFrom and (", then " .. fly(r.onFrom, r.onTo)) or ", then on foot", math.floor(on.yards or 0), math.floor(on.foot or 0))
    end
    if on.how == "fly" then
        return string.format("%s; worth %d yd of running in all (on foot %d)", fly(on.from, on.to), math.floor(on.yards or 0), math.floor(on.foot or 0))
    end
    return string.format("%d yd on foot (no flight or ride from there that you can take is quicker)", math.floor(on.yards or 0))
end

-- How early the crossing comes (the planner: distance x weight; under 1 is
-- "worth going out of your way for", over 1 "leave it for later").
-- 0.35.372: "I'm already in Orgrimmar ... once I get over there and turn
-- those in, I can just hearth back to the Crossroads. Why did the router not
-- optimize like that?" Because the crossing was always weighted to come
-- last (2.5), wherever you stood: the planner counted the walk to the tower
-- and nothing of the way back. Now:
--   you're near the boarding place and your hearthstone is ready: first
--   (the way back costs a cast);
--   near it without a hearthstone: with the rest, by its distance;
--   far from it: after what's left here, as before.
-- (0.35.773) "The way back costs a cast" only when your hearthstone is set on THIS continent. Off the
-- Grom'gol zeppelin in Tirisfal, with the Undercity, Silverpine and Tarren Mill still to do and the
-- hearthstone set to Freewind Post in Kalimdor, the zeppelin to Orgrimmar came first: the stone would
-- have left you in Kalimdor, and these steps a zeppelin away again. C.HearthBack.
C.CLOSE = 800       -- yards to the boarding place that count as "you're there anyway"
C.W_NOW, C.W_NEAR = 0.5, 1.1
function C.Weight(yardsToBoard, hearthReady)
    if not yardsToBoard or yardsToBoard > C.CLOSE then return C.WEIGHT end
    return hearthReady and C.W_NOW or C.W_NEAR
end
-- (26.52.39) The weight only prices the way there; what the crossing waits for is C.Holds, below.

-------------------------------------------------------------------------------
-- A cast in place of the crossing (0.35.379)
--
-- "One of my shortcuts is to jump over and go back to Kalimdor using my
-- hearthstone and Crossroads. We also have the Moonglade teleport." Your
-- hearthstone (ready, and set on the continent your steps wait on) and a
-- travel spell you know (TravelSpells.lua) are ways across too. Each way is
-- measured the same: what it costs you here, plus the run from where it lands
-- to the nearest of your steps there. The shortest is the step.
--   zeppelin or boat: the run to its boarding place;
--   a cast: C.CAST_YARDS (ten seconds standing still).
-- A cast's step is where you stand and comes after what's left to do on this
-- continent (unless you picked it with "Go here next"); the arrow shows the
-- cast's icon and your Flow key casts it (TravelIcon.lua).
-------------------------------------------------------------------------------
C.CAST_YARDS = 120
-- Pure: the best cast to `cont`: { cast, yards, near } or nil.
--   casts: { { kind = "hearth" | "spell", spell, name, land = { cont, wx, wy } } }
--   onward (0.35.943, optional): the way on from where it lands as you can really travel it
--   (C.OnwardFn); without it the straight line. -> the best, and every cast weighed ({ cast, yards,
--   near, on = the way on, target = the step it's nearest to }), for the diagnostics
function C.BestCast(casts, cont, targets, onward)
    local best, all = nil, {}
    for _, ca in ipairs(casts or {}) do
        if ca.land and ca.land.cont == cont then
            local near, on, target = C.NearestOn(ca.land, targets, onward)
            if near then
                local e = { cast = ca, yards = C.CAST_YARDS + near, near = near, on = on, target = target }
                all[#all + 1] = e
                if not best or e.yards < best.yards then best = e end
            end
        end
    end
    return best, all
end
-- Pure: does the cast beat the ride? (No ride: yes.)
function C.CastWins(castYards, rideYards)
    if not castYards then return false end
    return rideYards == nil or castYards < rideYards
end
-- Pure: "Hearthstone to The Crossroads (95 steps wait in Kalimdor)".
--   thenWords (0.35.943): the way on from where it lands (C.ThenWords), so you see what Flow counts on:
--   "Cast Teleport: Moonglade, then the druids' flight to Thunder Bluff (1 step waits in Kalimdor)"
function C.CastText(cast, n, continent, thenWords)
    local how = cast.kind == "hearth" and ("Hearthstone to " .. tostring(cast.name or "your inn")) or ("Cast " .. tostring(cast.spell))
    if thenWords and thenWords ~= "" then how = how .. ", then " .. thenWords end
    return string.format("%s (%d step%s wait%s in %s)", how, n, n == 1 and "" or "s", n == 1 and "s" or "", tostring(continent or "another continent"))
end
-- Pure: the steps to do first, here: every step with a place on this continent.
--   awayOf(goal) -> the continent it's on when that isn't yours, else nil
function C.HereKeys(goals, awayOf)
    local out = {}
    for _, g in ipairs(goals or {}) do
        if type(g.key) == "string" and not g.key:find("^cross:") and not g.blockedBy and not g.optional
            and type(g.points) == "table" and #g.points > 0 and awayOf(g) == nil then
            out[#out + 1] = g.key
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- What a crossing waits for (26.52.39)
--
-- "It doesn't seem like we're optimizing our flow or finishing our areas." In Thunder Bluff, with four steps
-- 700 yd away in Mulgore (a zone the player had picked to finish first), the route took the boat from Ratchet
-- first. The hearthstone was ready and set to this continent, and since 0.35.773 only a crossing WITHOUT that
-- way back waited for the steps here; with it there was nothing but C.WEIGHT. And a weight can't say "last":
-- it multiplies the way INTO the step, so it says "board from where the way there is shortest". The flight
-- master to Ratchet is in Thunder Bluff, so going now was cheap, and coming back up from Mulgore first cost
-- that way 2.5 times over. The hearthstone's cast was the only price of coming back for what was left.
--
-- Now a crossing (a ride or a cast) waits for the steps here, whatever your hearthstone does. A step on this
-- continent holds it when
--   it's near you (C.HOLD_NEAR), or in a zone you picked to finish first, whatever its level;
--   or, elsewhere, doing it on the way to the boarding place costs no more than coming back for it.
-- A step further than that is let go, and comes after the crossing, only when
--   many steps wait over there for each one like it (C.MANY, C.MANY_EACH);
--   or, outside your picked zones, you stand by the boarding place with the way back ready (0.35.372), or
--   the crossing is the way to a zone you picked;
--   and it isn't beside one that holds: you're there anyway, so one place isn't split in two (26.53.138).
-- A step that waits for one let go is let go with it. Not while the crossing is your own pick, nor once
-- you've set off for it (C.SetOff): the route keeps its promises. The flight to the boat waits with it.
--
-- Judged on the route's own steps once they're all gathered (Nav.lua N:Collect), and put on the steps when a
-- plan is made (N:Options), so a pick counts at once.
-------------------------------------------------------------------------------
C.HOLD_NEAR = 1000      -- yards from you, straight: a step here comes before leaving the continent
C.MANY, C.MANY_EACH = 12, 5   -- steps waiting over there: this many, and this many for each far one here
C.RIDE_BACK = 3400      -- yards of running that two rides are worth (the way back without your hearthstone)
C.HOLD_PRICE = 24       -- steps whose way is priced, the furthest first; the rest hold

-- Pure: which steps hold a crossing. cross: its step (waits: how many wait over there; waitsPicked: some of them
-- in a picked zone; cast); goals: the route's; o = { me, awayOf(goal), picked(goal), way(a, b) -> yards, inn (your
-- hearthstone's spot when it brings you back here, or nil); ask(goal, spot, yards) -> true: it waits for this one, false:
-- this one comes after, nil: the rule above says (FinishZone.lua) }
-- -> { keys = the steps it waits for, far = { [key] = true } let go, farList = keys, n (steps far of themselves) }
-- Pure: the yards coming back for a step at `at` costs once you've crossed.
function C.BackYards(cross, board, inn, at, way)
    if inn and not (cross.cast and cross.cast.kind == "hearth") then return C.CAST_YARDS + way(inn, at) end
    return C.RIDE_BACK + (board and way(board, at) or 0)
end
function C.Holds(cross, goals, o)
    local me, board = o.me, not cross.cast and cross.points and cross.points[1] or nil
    local steps, byKey, maybe, far, n = {}, {}, {}, {}, 0
    local spots = {}   -- where each step here is done
    for _, key in ipairs(C.HereKeys(goals, o.awayOf)) do byKey[key] = true end
    for _, g in ipairs(goals or {}) do
        -- (A travel step is part of the way to another; one that follows you is nowhere to come back to. What's taken out
        -- of the bank for a hand-in goes with that hand-in: BankFetch.lua.)
        if byKey[g.key] and not g.before and not g.anywhere and not g.toHand then
            local at, d
            for _, pt in ipairs(g.points) do
                if pt.wx and pt.cont == me.cont then
                    local yd = dist(me.wx, me.wy, pt.wx, pt.wy)
                    if not d or yd < d then at, d = pt, yd end
                end
            end
            if at then
                steps[#steps + 1], spots[g.key] = g, at
                local say
                if o.ask then say = o.ask(g, at, d) end
                if say == false then far[g.key] = true; n = n + 1
                elseif say == nil and d > C.HOLD_NEAR and not (o.stays and o.stays(g)) then maybe[#maybe + 1] = { g = g, at = at, d = d, picked = o.picked(g) and true or false } end
            end
        end
    end
    local waiting = cross.waits or 0
    local many = waiting >= C.MANY
    local close = board ~= nil and o.inn ~= nil and dist(me.wx, me.wy, board.wx, board.wy) <= C.CLOSE
    if many or close or cross.waitsPicked then
        table.sort(maybe, function(a, b) if a.d ~= b.d then return a.d > b.d end return a.g.key < b.g.key end)
        local toBoard = board and o.way(me, board) or 0
        local distant = {}
        for i = 1, math.min(#maybe, C.HOLD_PRICE) do
            local m = maybe[i]
            local detour = o.way(me, m.at) + (board and o.way(m.at, board) or 0) - toBoard
            if detour > C.BackYards(cross, board, o.inn, m.at, o.way) then distant[#distant + 1] = m end
        end
        many = many and waiting >= C.MANY_EACH * #distant
        local go = {}
        for _, m in ipairs(distant) do
            if many or (not m.picked and (close or cross.waitsPicked)) then far[m.g.key] = true; go[#go + 1] = m end
        end
        -- (26.53.138) Desolace had five quests to pick up before the hearthstone to Grom'gol and three after it, some 11 minutes of
        -- way back: each was weighed as if you came from here for it alone. From a step you do first anyway, it's there and back.
        local again = #go > 0
        while again do
            again = false
            for i = #go, 1, -1 do
                local m, best, by = go[i], C.HOLD_NEAR, nil
                for _, s in ipairs(steps) do
                    local d = not far[s.key] and spots[s.key] and dist(spots[s.key].wx, spots[s.key].wy, m.at.wx, m.at.wy)
                    if d and d <= best then best, by = d, spots[s.key] end
                end
                if by and 2 * o.way(by, m.at) <= C.BackYards(cross, board, o.inn, m.at, o.way) then
                    far[m.g.key] = nil
                    table.remove(go, i)
                    again = #go > 0
                end
            end
        end
        n = n + #go
    end
    local changed = n > 0
    while changed do
        changed = false
        for _, g in ipairs(steps) do
            if not far[g.key] then
                for _, dep in ipairs(g.deps or {}) do
                    if far[dep] then far[g.key] = true; changed = true break end
                end
            end
        end
    end
    local out = { keys = {}, far = far, farList = {}, n = n }
    for _, g in ipairs(steps) do
        local list = far[g.key] and out.farList or out.keys
        list[#list + 1] = g.key
    end
    return out
end

-- Pure: have you set off for the crossing `key`? first, by: the step N:Options puts first, and why; goals: the
-- route's; lead: the last plan's first step's key; going: you're under way to it (Beside.lua B.GoingNow).
function C.SetOff(key, goals, first, by, lead, going)
    local function to(k)
        if k == nil then return false end
        if k == key then return true end
        for _, g in ipairs(goals or {}) do if g.key == k then return g.before == key end end
        return false
    end
    if first == key then return by ~= "settling" end
    -- (At the flight master of the flight to it: only with the flight map open or right beside them.)
    if first ~= nil and to(first) and (by == "frozen" or by == "you picked it") then return true end
    return going == true and to(lead)
end

-- Pure: when the crossing comes, for its card. state: "picked" | "off" | "waits"; hold: C.Holds' answer (or nil);
-- textOf(key) -> a step's words; waiting: how many wait over there; continent: in words.
function C.WhenWords(state, hold, textOf, waiting, continent)
    if state == "picked" then return "You picked it: it's your next step." end
    if state == "off" then return "You've set off for it, so it stays first." end
    local function named(keys)
        local out = {}
        for i = 1, math.min(#keys, 2) do out[i] = tostring(textOf(keys[i]) or keys[i]) end
        local more = #keys - #out
        return table.concat(out, more > 0 and ", " or " and ") .. (more > 0 and string.format(" and %d more", more) or "")
    end
    local keys, far = hold and hold.keys or {}, hold and hold.farList or {}
    local s
    if #keys > 0 then
        s = string.format("It waits for %d step%s here first: %s. Its ^ in the Flow Router puts it first.", #keys, #keys == 1 and "" or "s", named(keys))
    else
        s = #far > 0 and "Nothing near you is left to do first." or "Nothing is left to do here first."
    end
    if #far > 0 and hold.why then
        s = s .. string.format(" It comes before %s: %s.", named(far), hold.why)
    elseif #far > 0 then
        s = s .. string.format(" It comes before %s: going there first is further than coming back for %s, and %d step%s wait%s in %s.",
            named(far), #far == 1 and "it" or "them", waiting or 0, waiting == 1 and "" or "s", waiting == 1 and "s" or "", tostring(continent or "another continent"))
    end
    return s
end

-- What the steps' deps were before a plan put a crossing's on them: a source may keep its steps from one gather
-- to the next, so they're taken off again before anything reads them.
local function undo(g)
    if g.crossDeps ~= nil then
        if g.deps == g.crossDeps then g.deps = g.crossBase or nil end
        g.crossDeps, g.crossBase = nil, nil
    end
end
local function add(g, keys)
    local out, has = {}, {}
    for _, d in ipairs(g.deps or {}) do out[#out + 1] = d; has[d] = true end
    for _, k in ipairs(keys) do if not has[k] and k ~= g.key then out[#out + 1] = k; has[k] = true end end
    g.crossBase, g.crossDeps = g.deps or false, out
    g.deps = out
end
function C.Undo(goals) for _, g in ipairs(goals or {}) do if type(g) == "table" then undo(g) end end end

-- Pure but for the steps it changes: puts each crossing's order on the steps for one plan.
--   off(key) -> have you set off for it (or picked it)?; first: the step asked first, whatever its reason
-- -> { [key] = true } the steps that come after a crossing (nil: none), { [key] = true } the crossings, and the
--    travel steps to them, that wait for something (nil: none)
function C.Order(goals, off, first)
    C.Undo(goals)
    local later, held
    for _, x in ipairs(goals or {}) do
        local h = x.hold
        if type(h) == "table" and x.toCont ~= nil and not off(x.key) then
            if #h.keys > 0 then
                add(x, h.keys)
                held = held or {}
                held[x.key] = true
                for _, g in ipairs(goals) do
                    if g.before == x.key then add(g, h.keys); held[g.key] = true end
                end
            end
            if #h.farList > 0 and not (first and h.far[first]) then
                later = later or {}
                for _, g in ipairs(goals) do
                    if h.far[g.key] and not later[g.key] then add(g, { x.key }); later[g.key] = true end
                end
            end
        end
    end
    return later, held
end

-- From N:Collect, on the route's steps: what each crossing waits for.
function C.Judge(goals)
    local N = ns.nav
    local me = N and N.PlayerPos and N:PlayerPos()
    if not (me and me.wx and me.cont ~= nil) then return end
    local on, inn, zones
    for _, x in ipairs(goals or {}) do
        if x.toCont ~= nil and type(x.key) == "string" and x.key:find("^cross:") then
            if not on then
                on = C.OnwardFn()
                inn = C.InnHere(me.cont)
                zones = N.ZonesFirstOn() and N.SelectedZones() or nil
            end
            local o = { me = me, inn = inn,
                awayOf = function(g)
                    local ok, away = pcall(N.AwayCont, g, me.cont)
                    if not ok then return true end
                    return away
                end,
                picked = function(g) return C.InZones(g, zones, me.cont) end,
                stays = function(g) return ns.routeMode.Ask("stays", g) == true end,   -- (26.52.85: Focus's area is done first)
                way = function(a, b)
                    local ok, w = pcall(on, a, b)
                    return ok and type(w) == "table" and tonumber(w.yards) or dist(a.wx, a.wy, b.wx, b.wy)
                end }
            local FZ = ns.finishZone   -- ("Finish the selected zones first": new quests don't hold it, started ones by their way)
            o.ask = FZ.Ask(x, goals, o)
            x.hold = C.Holds(x, goals, o)
            x.hold.why = o.ask and FZ.WhyFar() or nil
        end
    end
end
-- Pure but for the map: is a step in one of these zones ({ [zone] = true }), on this continent (nil: any)?
function C.InZones(goal, zones, cont)
    if not zones then return false end
    for _, pt in ipairs(goal.points or {}) do
        if (cont == nil or pt.cont == nil or pt.cont == cont) and pt.map then
            local z = ns.nav.ZoneOf(pt.map)
            if z and zones[z] then return true end
        end
    end
    return false
end

-- From N:Options, before a plan. sel: a preview's or your choice; first, by: the step put first, and why; main: the
-- route's own plan. -> first and by as they stand now, the steps that come after a crossing, what waits (C.Order)
function C.ForPlan(goals, sel, first, by, main)
    local N, B = ns.nav, ns.beside
    local states = {}
    local function state(key)
        if states[key] then return states[key] end
        local s = "waits"
        if sel and (sel.first == key or (main and ns.picks.Is(key))) then s = "picked"
        elseif not main then s = C.offNow and C.offNow[key] and "off" or "waits"
        else
            local lead = N.plan and N.plan[1] and N.plan[1].goal and N.plan[1].goal.key or nil
            local going = B and lead and B.GoingNow(lead) or false
            if C.SetOff(key, goals, first, by, lead, going) then s = by == "you picked it" and first == key and "picked" or "off" end
        end
        states[key] = s
        return s
    end
    local later, held = C.Order(goals, function(key) return state(key) ~= "waits" end, first)
    if first and held and held[first] then first, by = nil, nil end
    if main then
        C.offNow = {}
        local texts
        for _, x in ipairs(goals) do
            if x.hold and x.whenAt and x.details then
                if not texts then texts = {} for _, g in ipairs(goals) do texts[g.key] = g.text or g.title end end
                local s = state(x.key)
                C.offNow[x.key] = s ~= "waits" or nil
                x.details[x.whenAt] = C.WhenWords(s, x.hold, function(k) return texts[k] end, x.waits, C.NAMES[x.toCont])
            end
        end
    end
    return first, by, later, held
end

-- Why a crossing is on the route, for its card (WhyHere.lua). Pure.
function C.Because(n, cont)
    return string.format("%d step%s of your route %s in %s.", n, n == 1 and "" or "s", n == 1 and "waits" or "wait", C.NAMES[cont] or "another continent")
end
-- The step's words: "Zeppelin to Undercity (3 steps wait in the Eastern Kingdoms)".
function C.Text(how, toName, n, continent)
    local ride = how == "boat" and "Boat" or "Zeppelin"
    return string.format("%s to %s (%d step%s wait%s in %s)", ride, tostring(toName), n, n == 1 and "" or "s", n == 1 and "s" or "", tostring(continent or "another continent"))
end

-- The quests whose steps wait over there: { [questID] = true } (a custom
-- route keeps the crossing when one of its lines needs it: Focus.lua).
function C.QuestsOf(goals)
    local out = {}
    for _, g in ipairs(goals or {}) do
        local id = type(g.key) == "string" and tonumber(g.key:match("^pickup:(%d+)$") or g.key:match("^(%d+):"))
        if id then out[id] = true end
    end
    return out
end

-- A continent change close to a boarding place: that end and the landing,
-- corrected. ends: { [key] = { a = { cont, wx, wy }, b = ... } } (changed in
-- place); list: as C.Best; before, after: { cont, wx, wy }. -> the key, or nil
function C.Learn(ends, list, before, after, near)
    if not (before and after and before.cont ~= nil and after.cont ~= nil and before.cont ~= after.cont) then return nil end
    local bestKey, bestSide, bestD
    for _, e in ipairs(list or {}) do
        for _, side in ipairs({ "a", "b" }) do
            local p = e[side]
            local other = e[side == "a" and "b" or "a"]
            if p and other and p.cont == before.cont and other.cont == after.cont then
                local d = dist(p.wx, p.wy, before.wx, before.wy)
                -- (Two crossings can share a tower, Orgrimmar's: the one whose
                -- landing is nearest to where you appeared is the one you took.)
                local score = d + dist(other.wx, other.wy, after.wx, after.wy)
                if d <= (near or C.NEAR) and (not bestD or score < bestD) then bestKey, bestSide, bestD = e.key, side, score end
            end
        end
    end
    if not bestKey then return nil end
    ends[bestKey] = ends[bestKey] or {}
    ends[bestKey][bestSide] = { cont = before.cont, wx = before.wx, wy = before.wy }
    ends[bestKey][bestSide == "a" and "b" or "a"] = { cont = after.cont, wx = after.wx, wy = after.wy }
    return bestKey
end

-------------------------------------------------------------------------------
-- The crossings you can use, in world yards
-------------------------------------------------------------------------------
-- Pure: a spot's x, y as shares of its map (0..1). The crossings above are
-- written the way players read coordinates (50.8, 13.6); the game's maps
-- count 0.508, 0.136. 0.35.499: they were handed over as written, so every
-- tower and dock lay a hundred maps away: the zeppelin step had no dot on
-- the map, "Go here next" pointed nowhere near it, and which zeppelin it
-- named (Grom'gol, for steps by Undercity) was chance.
function C.Share(x, y)
    x, y = tonumber(x), tonumber(y)
    if not (x and y) then return nil end
    if x > 1 or y > 1 then return x / 100, y / 100 end
    return x, y
end
local function world(spot)
    local N = ns.nav
    if not (N and N.ToWorld and spot and spot.map) then return nil end
    local sx, sy = C.Share(spot.x, spot.y)
    local ok, cont, wx, wy = pcall(N.ToWorld, N, spot.map, sx, sy)
    if ok and cont ~= nil and wx then return { cont = cont, wx = wx, wy = wy } end
    return nil
end

function C.List()
    local out = {}
    local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
    local learned = (ns.db and ns.db.nav and ns.db.nav.crossingEnds) or {}
    for key, cr in ns:Each("crossing") do
        if C.Usable(cr, faction) then
            local l = learned[key] or {}
            -- (0.35.943: each end with its map, for the way on from it: C.Onward. A copy: l.a is saved data.)
            local function at(known, def)
                local w = known or world(def)
                return w and { cont = w.cont, wx = w.wx, wy = w.wy, map = def.map } or nil
            end
            local a, b = at(l.a, cr.a), at(l.b, cr.b)
            if a and b then out[#out + 1] = { key = key, cr = cr, a = a, b = b, learned = (l.a or l.b) and true or false } end
        end
    end
    table.sort(out, function(x, y) return x.key < y.key end)
    return out
end

-- Your steps that wait on another continent, by continent:
-- { [cont] = { goals = { goal }, targets = { { cont, wx, wy } } } }
-- Pure: the steps that wait on each other continent, from lists in order of
-- say: the steps on your route first, and a later list (held steps, steps
-- off a custom route) only for a continent the earlier ones have nothing on.
-- 0.35.497: "the next step is Zeppelin to Grom'gol, which I'm wondering why":
-- the dungeon's quests were round Undercity, but the crossing went by the
-- one step nearest any landing, and counted steps that weren't on the route.
--   contOf(goal) -> the other continent its place is on, or nil
--   -> { [cont] = { goals = {}, targets = { { cont, wx, wy } } } }
function C.Gather(lists, contOf)
    local by, seen, filled = {}, {}, {}
    for _, list in ipairs(lists or {}) do
        local now = {}
        for _, g in ipairs(list) do
            if type(g.key) == "string" and not seen[g.key] and g.provider ~= "crossing" and not g.optional
                and not (ns.roundTrip and ns.roundTrip.Owns(g.key)) then   -- (26.53.9: nor one you go to and come straight back from)
                seen[g.key] = true
                local cont = contOf(g)
                if cont ~= nil and not filled[cont] then
                    now[cont] = true
                    local e = by[cont] or { goals = {}, targets = {} }
                    by[cont] = e
                    e.goals[#e.goals + 1] = g
                    for _, pt in ipairs(g.points or {}) do
                        -- (0.35.943: with its map and the step's words, for the way on to it: C.Onward.)
                        if pt.wx and pt.cont == cont and #e.targets < 60 then
                            e.targets[#e.targets + 1] = { cont = cont, wx = pt.wx, wy = pt.wy, map = pt.map, text = g.text or g.title or g.key }
                        end
                    end
                end
            end
        end
        for cont in pairs(now) do filled[cont] = true end
    end
    return by
end
function C.Waiting(me)
    local N = ns.nav
    return C.Gather({ N:Goals() or {}, N.blockedGoals or {}, ns.focus and ns.focus.all or {} }, function(g)
        if g.leanHeld then return nil end   -- (a new quest that waits is no reason to cross: LeanLog.lua)
        local ok, cont = pcall(N.AwayCont, g, me.cont)
        return ok and cont or nil
    end)
end

ns:Register("navGoal", "crossing", {
    collect = function()
        if not C.On() then return nil end
        local N = ns.nav
        local me = N and N.PlayerPos and N:PlayerPos()
        if not (me and me.cont ~= nil and me.wx) then return nil end
        local list = C.List()
        local casts = C.Casts(me)
        if #list == 0 and #casts == 0 then return nil end
        local goals = {}
        -- (0.35.943) The way on from each landing, as you can really travel it; and what was weighed, for the diagnostics.
        local okO, onward = pcall(C.OnwardFn)
        onward = okO and onward or nil
        local T, FN = ns.transit, ns.flightNet
        local flyWords = T and T.OnwardWords or nil
        local function canFly(from, to)
            if not (FN and FN.CanFly) then return nil end
            local can, why = FN.CanFly(from, to)
            return can, FN.WHY and FN.WHY[why] or why
        end
        local weighed = {}
        -- (26.52.39) Is any step over there in a zone you picked to finish first? (C.Holds)
        local zones = N.ZonesFirstOn and N.ZonesFirstOn() and N.SelectedZones() or nil
        local function picksWait(over, cont)
            for _, g in ipairs(over) do if C.InZones(g, zones, cont) then return true end end
            return false
        end
        -- (26.52.39) Quests for dungeons over there that are given on this side, too far for steps of their own.
        local function seaLine(details, cont)
            local DG = ns.dungeons
            local okS, _, far = pcall(function() return DG:SeaPicks() end)
            local list = {}
            for _, s in ipairs(okS and far or {}) do if s.cont == cont then list[#list + 1] = s end end
            details[#details + 1] = DG and DG.SeaLine(list, DG.QuestInfo) or nil
        end
        for cont, e in pairs(C.Waiting(me)) do
            local best = C.Best(list, me, e.targets, onward)
            local byCast, tried = C.BestCast(casts, cont, e.targets, onward)
            local won = (byCast and C.CastWins(byCast.yards, best and best.yards)) and byCast or nil
            for _, c in ipairs(tried or {}) do
                weighed[#weighed + 1] = string.format("to %s, %s: %d yd for the cast + %d on to %s: %s%s", C.NAMES[cont] or tostring(cont),
                    c.cast.kind == "hearth" and ("hearthstone to " .. tostring(c.cast.name)) or tostring(c.cast.spell), C.CAST_YARDS, math.floor(c.near),
                    tostring(c.target and c.target.text or "the nearest step"), C.OnwardLine(c.on, flyWords, canFly), c == won and " [chosen]" or "")
            end
            if best then
                weighed[#weighed + 1] = string.format("to %s, %s %s to %s: %d yd to board + %d on to %s: %s%s", C.NAMES[cont] or tostring(cont),
                    tostring(best.cr.how), tostring(best.from.name), tostring(best.to.name), math.floor(best.yards - (best.near or 0)), math.floor(best.near or 0),
                    tostring(best.target and best.target.text or "the nearest step"), C.OnwardLine(best.on, flyWords, canFly), won and "" or " [chosen]")
            end
            if byCast and C.CastWins(byCast.yards, best and best.yards) then
                -- (0.35.379) Your hearthstone or a travel spell is the shorter way over.
                local n, ca = #e.goals, byCast.cast
                local key = "cross:" .. tostring(cont)
                local picked = N.selection and N.selection.first == key
                local details = ns.handIns.CrossingLines(e.goals, C.NAMES[cont])   -- (26.52.13: the finished quests over there by name)
                details[#details + 1] = ca.kind == "hearth"
                    and string.format("Your hearthstone is ready and set to %s, about %d yd from the nearest of them.", tostring(ca.name), byCast.near)
                    or string.format("%s lands about %d yd from the nearest of them.", tostring(ca.spell), byCast.near)
                -- (0.35.943) What Flow counts on from there, leg by leg.
                details[#details + 1] = string.format("From there to %s: %s.", tostring(byCast.target and byCast.target.text or "the nearest of them"),
                    C.OnwardLine(byCast.on, flyWords, canFly))
                details[#details + 1] = best and string.format("Shorter than the %s from %s (about %d yd of running against %d).", tostring(best.cr.how), tostring(best.from.name), byCast.yards, best.yards)
                    or "No zeppelin or boat joins them from here."
                seaLine(details, cont)
                details[#details + 1] = C.WhenWords(picked and "picked" or "waits")   -- (said again by each plan: C.ForPlan)
                goals[#goals + 1] = {
                    key = key, kind = "merchant", weight = 1, toCont = cont,
                    land = ca.land,
                    cast = { kind = ca.kind, spell = ca.spell, text = ca.kind == "hearth" and ("Use your hearthstone (" .. tostring(ca.name) .. ")") or ("Cast " .. tostring(ca.spell)) },
                    points = { { cont = me.cont, wx = me.wx, wy = me.wy, map = me.map, x = me.x, y = me.y } },
                    title = "Crossing", text = C.CastText(ca, n, C.NAMES[cont], C.ThenWords(byCast.on, flyWords)),
                    whyFor = e.goals[1] and e.goals[1].key, because = C.Because(n, cont),
                    details = details, whenAt = #details, forQuests = C.QuestsOf(e.goals),
                    waits = n, waitsPicked = picksWait(e.goals, cont),
                }
            elseif best then
                local n = #e.goals
                local details = ns.handIns.CrossingLines(e.goals, C.NAMES[cont])   -- (26.52.13: the finished quests over there by name)
                details[#details + 1] = string.format("Board at %s; it lands at %s. It comes by every few minutes.", tostring(best.from.place or best.from.name), tostring(best.to.place or best.to.name))
                details[#details + 1] = string.format("From there to %s: %s.", tostring(best.target and best.target.text or "the nearest of them"),
                    C.OnwardLine(best.on, flyWords, canFly))
                local toBoard = dist(me.wx, me.wy, best.board.wx, best.board.wy)
                local weight = C.Weight(toBoard, C.HearthBack(me.cont))
                local key = "cross:" .. tostring(cont)
                local picked = N.selection and N.selection.first == key
                details[#details + 1] = C.WhenWords(picked and "picked" or "waits")   -- (said again by each plan: C.ForPlan)
                local whenAt = #details
                seaLine(details, cont)
                details[#details + 1] = "The boarding place is corrected from where you actually board."
                goals[#goals + 1] = {
                    key = key, kind = "merchant", crossing = best.key, weight = weight, toCont = cont,
                    whenAt = whenAt, waits = n, waitsPicked = picksWait(e.goals, cont),
                    points = { { cont = best.board.cont, wx = best.board.wx, wy = best.board.wy, map = best.from.map,
                                 x = (C.Share(best.from.x, best.from.y)), y = select(2, C.Share(best.from.x, best.from.y)) } },
                    land = best.land,
                    title = "Crossing", text = C.Text(best.cr.how, best.to.name, n, C.NAMES[cont]),
                    landFor = C.NearestTo(e.goals, best.land),   -- (0.35.775: held first once you land there, C.Tick)
                    whyFor = C.NearestTo(e.goals, best.land), because = C.Because(n, cont),
                    details = details, forQuests = C.QuestsOf(e.goals),
                }
            end
        end
        -- (0.35.768) A zeppelin on this continent that the way to your next step starts with: a step at its tower.
        local okR, ride = pcall(C.RideStep, me)
        if okR and ride then goals[#goals + 1] = ride end
        C.last, C.weighed = goals, weighed
        -- What else has a word for a crossing's card (HearthWhere.lua: where to set your hearthstone over there).
        for _, note in ns:Each("crossingNote") do pcall(note, goals) end
        return goals
    end,
})

-- (0.35.768) "Can we draw a dot and actually give it a step to get on the zeppelin there? It looks like
-- the line goes there. I just don't see it stopping there with a step circle." The travel planner
-- (Transit.lua) led the arrow to Grom'gol's tower for the Undercity, but the route had no step there.
-- Now, while the quickest way to the route's next step starts with a zeppelin or boat that stays on this
-- continent, the route gets "Zeppelin to Undercity" at its tower. It goes once the ride is no longer the
-- way (you've landed, or the next step changed). Walking to the tower first is the short order, so the
-- planner puts it first by itself.
-- Pure: the step. key: the crossing's; cr: its registry entry; from, to: the ends (cr.a / cr.b) in the
-- direction you'd ride; spot: the tower in world yards ({ cont, wx, wy }); target: the step it's for.
-- land (26.52.50): where it puts you down ({ cont, wx, wy, map }): the plan goes on from there.
function C.RideGoal(key, cr, from, to, spot, target, land)
    local how = tostring(cr.how or "zeppelin")
    local sx, sy = C.Share(from.x, from.y)
    local forText = target and tostring(target.text or target.title or target.key) or "your next step"
    return {
        key = "ride:" .. key, kind = "merchant", crossing = key, weight = 1,
        points = { { cont = spot.cont, wx = spot.wx, wy = spot.wy, map = from.map, x = sx, y = sy, lands = land,
                     flown = land and (tonumber(cr.sec) or 0) * 7 or nil } },
        title = "Crossing", text = string.format("%s to %s", how:sub(1, 1):upper() .. how:sub(2), tostring(to.name)),
        details = { string.format("Board at %s; it lands at %s. It comes by every few minutes.", tostring(from.place or from.name), tostring(to.place or to.name)),
                    string.format("Quicker than walking to your next step: %s.", forText),
                    "It leaves the route once you've landed." },
        forStep = target and target.key or nil,
        before = target and target.key or nil,   -- (0.35.769: the step it's for waits for it, Nav.lua N.ApplyBefore)
    }
end
-- Pure: the crossing and the end you board at, from the travel planner's tower name ("@ride:gromgol-uc:a").
function C.RideOf(dock)
    local key, side = tostring(dock or ""):match("^@ride:(.+):([ab])$")
    return key, side
end
function C.RideStep(me)
    local N, T = ns.nav, ns.transit
    if not (N and T and T.Way and N.plan and me) then return nil end
    -- (0.35.852: the step a zeppelin step leading the plan was made for, as a flight's: FlightStep.lua FS.Target.)
    local TP = ns.travelPromise
    local gone, wentFor = TP.Kept("ride:", me)   -- (26.53.72: the one you've gone for)
    local target = wentFor or ns.flightStep and ns.flightStep.Target(N.plan)
    if not (target and target.point and target.point.wx and target.point.cont == me.cont) then return nil end
    -- (26.52.50) By the one walk estimate every caller uses (N.WalkEstimate). With none given the walk was the straight
    -- line, so the log said "on foot ~1m 41s: walking" of the bank in the same second the flight step read 6 minutes.
    local walk, how
    if N.WalkEstimate then
        local w, _, h = N.WalkEstimate(me, target.point, "the zeppelin step")
        walk, how = w, h
    end
    local ok, way = pcall(T.Way, me, target.point, walk, how)
    way = ok and way or nil
    local key, side
    if way and way.kind == "ride" and way.dock and way.point then key, side = C.RideOf(way.dock) end
    if gone and gone.key ~= "ride:" .. tostring(key) then
        local was, speed = C.ride, N.TripSpeed()
        local ride = was and gone.key == "ride:" .. was.key and ns:Get("crossing", was.key)
        if not ride then TP.End("you've ridden it, or it isn't known any more")
        elseif not TP.Worth(TP.Seconds(me, was.board, tonumber(ride.sec) or 0, was.land, target.point, speed),
            TP.OtherSec(way, walk and walk / speed), speed) then TP.End("another way there is clearly quicker")
        else key, side, way = was.key, was.side, { point = was.board } end
    end
    if not key then return nil end
    local cr = key and ns:Get("crossing", key)
    if not (cr and cr.a and cr.b) then return nil end
    -- (0.35.775) Remembered: board at this tower and land at the other, and the step it's for stays first (C.Tick).
    local land
    for _, e in ipairs(C.List()) do if e.key == key then land = e[side == "a" and "b" or "a"] end end
    if land then
        local was = C.ride
        C.ride = { key = key, side = side, forStep = target.goal.key, board = way.point, land = land,
                   boardedAt = was and was.key == key and was.boardedAt or nil }
    end
    return C.RideGoal(key, cr, cr[side], cr[side == "a" and "b" or "a"], way.point, target.goal, land)
end
-- The casts that cross from where you are: your hearthstone (ready, bound on
-- another continent) and the travel spells you know that land on one.
function C.Casts(me)
    local out = {}
    local H, TS = ns.hearth, ns.travelSpells
    if H and H.BindPoint and C.HearthReady() and ns.api.Count(H.ITEM) > 0 then
        local ok, p, bind = pcall(H.BindPoint, H)
        local land = ok and p and world(p) or nil
        if land then land.map = p.map end   -- (0.35.943: for the way on from it, C.Onward)
        if land and land.cont ~= me.cont then out[#out + 1] = { kind = "hearth", name = bind, land = land } end
    end
    if TS and TS.Mine then
        local ok, mine = pcall(TS.Mine)
        for _, s in ipairs(ok and mine or {}) do
            local land = world({ map = s.map, x = 0.5, y = 0.5 })
            if land then land.map = s.map end
            if land and land.cont ~= me.cont then out[#out + 1] = { kind = "spell", spell = s.name, name = s.name, land = land } end
        end
    end
    return out
end
-- The cast a crossing step stands for ({ kind, spell, text }), or nil: a ride.
function C.CastOf(key)
    for _, g in ipairs(C.last or {}) do
        if g.key == key then return g.cast end
    end
    return ns.roundTrip and ns.roundTrip.CastOf(key) or nil
end
-- Is your hearthstone ready (and set somewhere)? The way back from across the sea.
function C.HearthReady()
    local H = ns.hearth
    if not (H and H.CooldownLeft) then return false end
    local ok, left = pcall(H.CooldownLeft, H)
    return ok and left ~= nil and left <= 60
end
-- (0.35.773) Pure: does your hearthstone bring you back here? ready: C.HearthReady(); bindCont: the continent
-- its inn is on (nil: not known); here: yours.
function C.HearthBackPure(ready, bindCont, here)
    return ready == true and bindCont ~= nil and bindCont == here
end
-- Your hearthstone's spot, when it brings you back here ({ cont, wx, wy, map }), or nil.
function C.InnHere(here)
    local H = ns.hearth
    if not (H and H.BindPoint) then return nil end
    local ok, p = pcall(H.BindPoint, H)
    local w = ok and p and world(p) or nil
    if not C.HearthBackPure(C.HearthReady(), w and w.cont, here) then return nil end
    w.map = p.map
    return w
end
function C.HearthBack(here) return C.InnHere(here) ~= nil end

-- "Go here next" on a step across the sea (0.35.372: "they just don't even
-- have points ... if we can make it so that those do, then I can hit go here
-- next on them, and you can use the gateways to get me there"). The step
-- itself can't be walked to, but its crossing can: its quest line joins your
-- custom route and the crossing becomes the next step.
-- The continent a step waits on, when that isn't yours (nil: it's here).
function C.AwayOf(goal)
    local N = ns.nav
    local me = N and N.PlayerPos and N:PlayerPos()
    if not (goal and me and me.cont ~= nil) then return nil end
    local ok, cont = pcall(N.AwayCont, goal.awayRoot or goal, me.cont)
    return ok and cont or nil
end
-- Pure: the crossing step for a continent among the route's, or nil.
function C.StepFor(cont, steps)
    for _, g in ipairs(steps or {}) do
        if g.toCont == cont then return g end
    end
end
function C.CanLead(goal)
    if goal and ns.roundTrip and ns.roundTrip.Leads(goal.key) then return true end   -- (26.53.9: a trip there and back)
    local cont = C.AwayOf(goal)
    return cont ~= nil and C.StepFor(cont, C.last) ~= nil
end
function C.Lead(goal)
    if goal and ns.roundTrip and ns.roundTrip.Leads(goal.key) then ns.nav:Select(ns.roundTrip.GO) return true end
    local cont = C.AwayOf(goal)
    local step = cont ~= nil and C.StepFor(cont, C.last) or nil
    if not step then return false end
    if ns.focus and ns.focus.AddKey then ns.focus.AddKey(goal.key, goal.text or goal.title) end
    ns.nav:Select(step.key)
    ns:Print(string.format("%s is across the sea: %s is your next step.", tostring(goal.text or goal.title or "That step"), tostring(step.text)))
    return true
end

ns:Register("routeKind", "crossings", { order = 66, default = true,
    label = "Crossing to another continent (zeppelins, boats)", short = "crossings",
    tip = "While steps of yours wait on another continent, a step at the zeppelin tower or the dock that gets you there, after the steps near you and in the zones you picked. "
        .. "Off: those steps are only listed as locked, with how to cross.",
    match = function(g) return g.provider == "crossing" end })

-------------------------------------------------------------------------------
-- Correcting the boarding places from where you board
-------------------------------------------------------------------------------
local lastPos
-- (0.35.775) Travelled for: the step a zeppelin or boat was taken for stays first once you land, as one a
-- flight or your hearthstone was used for does (Nav.lua N.Commit). Off the Grom'gol zeppelin at the
-- Undercity, the route turned to the zeppelin to Orgrimmar instead (RouteWatch.lua: a broken promise,
-- theme "crossing"). Pure: the key of the step nearest a spot. goals: steps; spot: { cont, wx, wy }.
function C.NearestTo(goals, spot)
    if not spot then return nil end
    local best, bestD
    for _, g in ipairs(goals or {}) do
        for _, pt in ipairs(g.points or {}) do
            if pt.wx and pt.cont == spot.cont then
                local d = dist(spot.wx, spot.wy, pt.wx, pt.wy)
                if not bestD or d < bestD then best, bestD = g.key, d end
            end
        end
    end
    return best
end
C.BOARD, C.LANDED, C.RIDE_MAX = 120, 300, 900   -- yards at a tower, yards from the landing, seconds a ride may take
-- Pure: what a zeppelin on this continent says now. ride: C.ride; p: you; now: GetTime().
-- -> "boarded", "landed", or nil
function C.RideState(ride, p, now)
    if not (type(ride) == "table" and p and p.wx) then return nil end
    local function near(s, r) return s and s.cont == p.cont and dist(p.wx, p.wy, s.wx, s.wy) <= r end
    if ride.boardedAt and now - ride.boardedAt <= C.RIDE_MAX and near(ride.land, C.LANDED) then return "landed" end
    if near(ride.board, C.BOARD) then return "boarded" end
    return nil
end
function C.Tick()
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    if not (p and p.cont ~= nil and p.wx) then return end
    local before = lastPos
    lastPos = { cont = p.cont, wx = p.wx, wy = p.wy }
    -- A zeppelin on this continent: at its tower, then at the other end.
    local state = C.RideState(C.ride, p, GetTime())
    if state == "boarded" then C.ride.boardedAt = GetTime()
    elseif state == "landed" then
        if N.Commit and C.ride.forStep then N.Commit(C.ride.forStep, "zeppelin", time()) end
        C.ride = nil
    end
    if not before or before.cont == p.cont then return end
    ns.db.nav.crossingEnds = ns.db.nav.crossingEnds or {}
    local key = C.Learn(ns.db.nav.crossingEnds, C.List(), before, lastPos)
    if key then
        ns:Log("nav", string.format("crossing %s: boarding place and landing corrected from this trip", key))
        if N.RequestCollect then N.RequestCollect("crossed to another continent") end
    end
    -- (26.53.9) On a trip there and back: its own step stays first (RoundTrip.lua), not one of those that wait over there.
    if ns.roundTrip.Now(p) == "out" then return end
    -- To another continent: the step nearest where the crossing lands stays first (0.35.775).
    for _, g in ipairs(C.last or {}) do
        if g.toCont == p.cont and g.landFor and N.Commit then N.Commit(g.landFor, g.cast and "hearthstone" or "crossing", time()) break end
    end
end
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.crossingEnds = saved.nav.crossingEnds or {}
    ns.perf.Every(1, "crossings: boarding (1/s)", C.Tick, { outside = true })   -- (0.35.796: timed in /flow perf)
end)

function C.Lines()
    local list = C.List()
    local out = { string.format("crossings you can use: %d%s", #list, C.On() and "" or " (off)") }
    for _, e in ipairs(list) do
        out[#out + 1] = string.format("  %s: %s %s <-> %s%s", e.key, tostring(e.cr.how), tostring(e.cr.a.name), tostring(e.cr.b.name), e.learned and " (corrected from a trip of yours)" or "")
    end
    for _, g in ipairs(C.last or {}) do out[#out + 1] = "  on your route: " .. tostring(g.text) .. (g.cast and " (a cast)" or "") end
    local me = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if me and me.cont ~= nil then
        local names = {}
        for _, ca in ipairs(C.Casts(me)) do names[#names + 1] = (ca.kind == "hearth" and "hearthstone to " or "") .. tostring(ca.name) end
        out[#out + 1] = "  casts that cross from here: " .. (#names > 0 and table.concat(names, ", ") or "none (hearthstone not ready, or set on this continent; no travel spell that lands across the sea)")
    end
    -- (0.35.943) Every way across that was weighed at the last look, with the way on it was priced by.
    out[#out + 1] = "  weighed at the last look (the cost here + the way on from the landing, in yards of running):" .. (#(C.weighed or {}) == 0 and " nothing" or "")
    for _, l in ipairs(C.weighed or {}) do out[#out + 1] = "    " .. l end
    if #(C.last or {}) == 0 then out[#out + 1] = "  nothing of yours waits on another continent (or no crossing joins them)" end
    return out
end
ns.commands.crossings = function(arg)
    arg = (arg or ""):lower()
    if arg == "forget" then
        wipe(ns.db.nav.crossingEnds)
        ns:Print("forgot the corrected boarding places")
        return
    end
    for i, l in ipairs(C.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow crossings forget (the corrected boarding places)")
end
ns:Register("help", "crossings", { order = 38, title = "Crossing to another continent", lines = {
    "While steps of yours wait on another continent, your route gets a step at the zeppelin tower or dock that gets you there, by the crossing that makes the whole trip shortest.",
    "It waits for the steps near you and in the zones you picked, even with your hearthstone ready for the way back. A step far off on this continent comes after it when going there first is further than coming back and many steps wait over there. The step's card says which, and \"Go here next\" on it goes now.",
    "When your hearthstone (ready, and set over there) or a travel spell such as Teleport: Moonglade gets you nearer your steps than the zeppelin would, the step is that cast: the arrow shows its icon and your Flow key casts it.",
    "Nearer means by the way on from where it lands, as you can really travel it: on foot, by flights the game has shown you, or the druids' flight out of Moonglade. The step says which: \"Cast Teleport: Moonglade, then the druids' flight to Thunder Bluff\".",
    "The boarding places are Classic's and may be a little off: Flow corrects each from where you actually board. /flow crossings lists them. Route includes has a tick for the step.",
} })
