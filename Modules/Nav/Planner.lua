-- Trip planner: orders ALL your nearby goals into one trip instead of just
-- chasing the nearest one. It answers questions like "turn in the bandanas
-- first, or go to the trainers first?" and "grab that quest before heading
-- out so I don't have to come back".
--
-- Steps: every goal with a location on your continent (quest objectives,
-- turn-ins, quests to pick up, trainers, gathering/fishing). Rules:
--   * a quest's turn-in comes after that quest's objectives (goal.deps)
--   * optional steps (goal.optional) stay only if they cost less than
--     OPTIONAL_DETOUR extra yards, i.e. they're roughly on the way
--   * a step with many possible spots (mob spawns) uses whichever spot is
--     closest to where you'll be at that point in the trip
--   * a kill or collect step whose spots lie in several groups is visited
--     group by group (0.35.329): each of its nearest groups is a visit of
--     its own in the order, so the trip threads through the groups of
--     several quests instead of counting each quest as one spot
--   * finish this zone before leaving it: steps in another zone wait until
--     this zone's are done (Nav.lua decides which: quests too low or too
--     high for you don't hold you here, and a step just over the border or
--     your class trainer is a short trip that doesn't wait)
-- Method: greedy nearest-first, then improved by moving single steps and
-- reversing segments while the trip gets shorter (and still obeys the rules).
-- This is a travelling-salesman problem with ordering rules, solved with a
-- standard heuristic (nearest neighbour, then relocate and 2-opt moves).
-- Distances are straight lines; the arrow then follows learned trails (A*).

local _, ns = ...
local P = {}
ns.planner = P

local MAX_STOPS = 30          -- nearest goals considered per plan
-- Only the first steps get the slow polish (improve() costs ~n^3); the rest
-- of the trip is nearest-next from there. It's planned again as you go, so
-- the far end gets polished by the time you reach it. 14 = what the whole
-- plan used to be, so a plan costs no more than before (/flow perf).
local IMPROVE_HEAD = 14
local MAX_POINTS = 25         -- spots per step considered (nearest to you)
local OPTIONAL_DETOUR = 250   -- yards an optional step may add
local MAX_PASSES = 6
-- Finish this area: steps within AREA yards of you come before the rest,
-- unless going elsewhere first saves at least AREA_SAVE yards or
-- AREA_SAVE_FRAC of the trip (whichever is more). Quests to pick up count
-- as the area out to AREA_PICKUP: their objectives are usually close by.
local AREA, AREA_PICKUP = 300, 600
local AREA_SAVE, AREA_SAVE_FRAC = 400, 0.25

local sqrt = math.sqrt
local function dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return sqrt(dx * dx + dy * dy)
end

-- Options for the plan being built (set by P:Plan):
--   first = goal key that must be the first step (your choice)
--   tour  = { [key] = true } steps that must all come before anything else
--           (e.g. "pick up all these quests first")
--   here  = { [key] = true } this zone's steps you should finish first
--   away  = { [key] = true } steps in another zone: they wait until every
--           `here` step is done
--   near  = { [key] = true } the area around you (set by P:Plan): the rest
--           waits until these are done
--   areaFirst = true/false: the area rule on or off (nil: off)
--   air   = function(a, b) -> yards: the trip from spot a to spot b by
--           flight (the walks to and from the flight masters plus the
--           flight, as the yards you'd run in that time), nil if none.
--           Steps are then picked by the time they take, not the straight
--           line (Nav sets it: N.TravelYards).
--   port  = function(a, b) -> yards: spot b is one cast away from spot a (a
--           travel spell you know: TravelSpells.lua), nil when it isn't.
--   walk  = function(a, b) -> yards: the walk from spot a to spot b when it
--           goes by a gate (two spots in different regions: Gates.lua), nil
--           when it's the straight line.
--   legs  = function(a, b, d) -> yards, "exact" | "area": the trip from spot
--           a to spot b as you've travelled it (Legs.lua), nil when Flow has
--           learned nothing about it. "exact": you made this trip, and what
--           it took is the answer. "area": trips between these two
--           neighbourhoods took that much longer than the straight line.
--   keep  = key: the step first in the last plan; it stays first unless another order is clearly
--           quicker (P.KeepFirst); keepCostly = true: it's a costly one to start (a flight, a
--           crossing, your hearthstone, a dungeon, a long walk out of the zone), so the margin is
--           P.COSTLY_FRAC and P.COSTLY_YARDS (0.35.852, RouteSettle.lua)
--   keepElse = key: the same step when another is asked first ("first"): the one to keep if that one can't go first
--   release = true: a travel step asked first (by Flow, not your pick) may be let go when the
--           route without it is clearly quicker (the costly margin) and that has settled
--   by    = why "first" was asked (N:Options); a hold can't put a spread-out step first, your own pick can (Spread.lua)
--   challenger = function(key) -> may key take over the first step now? (the settling window,
--           RouteSettle.lua RS.Challenger; nil key: none this plan)
--   beside = what the steps beside you may go before (Beside.lua B.Opts); only the route's own plan sets it
--   room  = your quest log's room (LogRoom.lua LR.Opts); the same
--   (set by P:Plan: after = the step a travel step asked first leads to: it comes straight after it)
--   due, breathe (26.53.55): the plan is made a few ms a frame (PlanJob.lua). due() -> is this frame's share
--           used up? breathe() then stops here until the next frame. Nil: all of it now.
local OPT = {}

-- A flight never beats a short walk: below this the straight line is the
-- answer (and the flight sum isn't worked out).
local AIR_MIN = 300

-- (0.35.831) How many distances one plan asks for, and of those how many asked the flights (OPT.air)
-- and the trips you've made (OPT.legs): "route: order steps" took 45 ms a plan, worst 211, and its
-- parts alone can't say whether that's many cheap answers or a few dear ones. Said beside its parts
-- in /flow perf (P.AskedWords).
P.asked = { far = 0, air = 0, legs = 0 }
P.ASK_WARN = 4000   -- (0.35.836) distances one plan may ask before it's noted as a problem
P.askedMost = { far = 0, air = 0, legs = 0 }
local asked = P.asked

-- (26.51.31) The time the distances take, by kind, a plan at a time: said under "route: order steps" in
-- /flow perf beside the parts ("the distances: ..."; they are inside "the cut" and "ordering the steps", not
-- more). A plan of 1,700 distances took 66 ms and the parts couldn't say whether the asking or the ordering
-- was the cost, nor which kind of asking.
P.farMs = { all = 0, legs = 0, walk = 0, air = 0 }
local farMs = P.farMs
local farClock = debugprofilestop or function() return 0 end
-- How far it is from spot a to spot b in running yards: the straight line,
-- or by flight when that's quicker.
local farInner
local quick = true   -- (26.53.55) how this plan asks: farQuick, or farInner (each ask timed, and in a pcall of its own)
-- (26.52.50) A spot you leave by a flight or zeppelin (lands: where it puts you down; flown: the ride, in yards you'd
-- run in that time): the next leg starts where you land. The plan stood you at the flight master, so with "Fly from
-- Freewind Post to Thunder Bluff" first the bank next was Gadgetzan's, that made a flight from Camp Taurajo, whose
-- nearest bank was Thunder Bluff's, and the two flights took turns once a minute (24 Dec, 10:17 to 10:23).
-- (26.53.55) The asks one by one took a good part of a plan by themselves: each in its own pcall with the clock read
-- twice, five an answer, for what costs less than that. A plan asks straight; one plan in P.TIMED_EVERY is timed kind by
-- kind for /flow perf, and one that ends in an error is made again with the pcalls, so a kind that fails is left out
-- as before (P:Plan, below).
P.TIMED_EVERY = 12
local function farQuick(a, b)
    asked.far = asked.far + 1
    local O = OPT
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    local d = sqrt(dx * dx + dy * dy)
    if O.legs then
        asked.legs = asked.legs + 1
        local yards, how = O.legs(a, b, d)
        if type(yards) == "number" then
            if how == "exact" then return yards end
            if yards > d then d = yards end
        end
    end
    if a.map ~= b.map then
        if O.port then
            local t = O.port(a, b)
            if type(t) == "number" and t < d then return t end
        end
        if O.ride then
            local t = O.ride(a, b)
            if type(t) == "number" and t < d then return t end
        end
        if O.walk then
            local w = O.walk(a, b)
            if type(w) == "number" and w > d then d = w end
        end
    end
    if O.air and d > AIR_MIN then
        asked.air = asked.air + 1
        local t = O.air(a, b)
        if type(t) == "number" and t < d then return t end
    end
    return d
end
local function far(a, b)
    if quick then
        local on = a.lands
        if on then return (a.flown or 0) + farQuick(on, b) end
        return farQuick(a, b)
    end
    local t0 = farClock()
    local on = a.lands
    local d = on and (a.flown or 0) + farInner(on, b) or farInner(a, b)   -- (each answer it asks for is in a pcall of its own)
    farMs.all = farMs.all + farClock() - t0
    return d
end
function farInner(a, b)
    asked.far = asked.far + 1
    local d = dist(a.wx, a.wy, b.wx, b.wy)
    -- A trip you've made (0.35.350): what it took you is the answer, flight,
    -- gate, cliff and all. One between the same two neighbourhoods: the
    -- straight line, stretched as those trips were (never shortened: the
    -- flight and the travel spell below still get their say).
    if OPT.legs then
        asked.legs = asked.legs + 1
        local t0 = farClock()
        local ok, yards, how = pcall(OPT.legs, a, b, d)
        farMs.legs = farMs.legs + farClock() - t0
        if ok and type(yards) == "number" then
            if how == "exact" then return yards end
            if yards > d then d = yards end
        end
    end
    -- A cast away (a druid's Teleport: Moonglade): near, however far it is on foot.
    if OPT.port and a.map ~= b.map then
        local ok, t = pcall(OPT.port, a, b)
        if ok and type(t) == "number" and t < d then return t end
    end
    -- Out of a zone someone carries you from (a druid in Moonglade: the
    -- flight to Thunder Bluff): to them, the ride, and on from the landing.
    if OPT.ride and a.map ~= b.map then
        local ok, t = pcall(OPT.ride, a, b)
        if ok and type(t) == "number" and t < d then return t end
    end
    -- On different maps (one up on Thunder Bluff, one at its foot; the next
    -- zone): the walk goes by a gate, not through the cliff (Gates.lua).
    if OPT.walk and a.map ~= b.map then
        local t0 = farClock()
        local ok, w = pcall(OPT.walk, a, b)
        farMs.walk = farMs.walk + farClock() - t0
        if ok and type(w) == "number" and w > d then d = w end
    end
    if OPT.air and d > AIR_MIN then
        asked.air = asked.air + 1
        local t0 = farClock()
        local ok, t = pcall(OPT.air, a, b)
        farMs.air = farMs.air + farClock() - t0
        if ok and type(t) == "number" and t < d then return t end
    end
    return d
end
-- (26.51.31) The distances' time for one plan, as parts of its row. Pure but for P.AddPart (passed in).
--   ms: { all, legs, walk, air }; add(row, part, ms)
P.FAR_PARTS = { all = "the distances, in all", walk = "the distances: the walk by the ways between maps",
                air = "the distances: flights, casts and rides", legs = "the distances: your own trips" }
function P.FarParts(ms, add, row)
    for _, k in ipairs({ "all", "walk", "air", "legs" }) do
        if (ms[k] or 0) > 0 then add(row, P.FAR_PARTS[k], ms[k]) end
        ms[k] = 0
    end
end
-- (for the tests)
function P._Far(a, b, opts)
    local keep, was = OPT, quick
    OPT, quick = opts or {}, false   -- (an ask that errors is left out)
    local d = far(a, b)
    OPT, quick = keep, was
    return d
end

-- Finish the zone first: an away step may not come while a here step is left.
local function waits(key, hereLeft)
    return hereLeft and OPT.away and OPT.away[key] and not (OPT.tour and OPT.tour[key]) and key ~= OPT.first and key ~= OPT.after
end

-- (26.53.154) The zones after this one, in their order (FZ.Ranks): a step waits while one of an earlier zone is left. What you put
-- first, and a step in none of them, never does.
local function rankOf(key)
    if not OPT.ranks or (OPT.here and OPT.here[key]) or key == OPT.first or key == OPT.after or (OPT.tour and OPT.tour[key]) then return nil end
    return OPT.ranks[key]
end

-- (0.35.852: the step a travel step asked first leads to is forced too: it comes straight after it.)
local function forced(key) return OPT.first == key or (OPT.after ~= nil and OPT.after == key) or (OPT.tour and OPT.tour[key]) end
-- (0.35.852) A step that always makes the cut: forced, or the step first in the last plan and the
-- step it leads to (else the step shown first could fall out of the 30 nearest and be dropped unweighed).
local function inCut(key) return forced(key) or (OPT.keep ~= nil and key == OPT.keep) or (OPT.keepAfter ~= nil and key == OPT.keepAfter)
    or (OPT.keepElse ~= nil and key == OPT.keepElse) end

-- Finish the area first: a step outside it waits while an area step is left
-- (your own pick and milestones like class training never wait).
local function waitsArea(s, nearLeft)
    return nearLeft and OPT.near and not OPT.near[s.key] and not forced(s.key) and not s.goal.milestone
end

-- The nearest spot of step s from `from` (you, or a spot of another step),
-- and how far. The polish below asks this same question thousands of times
-- per plan (every order it tries walks the whole trip), so each answer is
-- worked out once per plan and kept. Same answer as looking every time.
local nearPt, nearD = {}, {}
local rest   -- (26.53.55: below; a plan made a little a frame stops here for this one)
local function nearest(from, s)
    local m = nearPt[from]
    if m then
        local best = m[s]
        if best then return best, nearD[from][s] end
    else
        m = {}
        nearPt[from], nearD[from] = m, {}
    end
    local best, bd
    for _, pt in ipairs(s.points) do
        local d = far(from, pt)
        if not bd or d < bd then best, bd = pt, d end
    end
    m[s], nearD[from][s] = best, bd
    rest()
    return best, bd
end

-- What a yard of the leg to step s counts for: the step's own weight, times how far out it is (goal.farMul,
-- NearFirst.lua). (26.52.95) from: the farMul of the step the leg starts at. The leg back from a far step counts
-- as far as the leg out: only the legs out did, so with three heads to take 70 yards away it was "cheaper" to
-- walk 820 yards to a hand-in first and come back for them.
local function weightOf(s, from)
    local g = s.goal
    local far = g.farMul or 1
    return (g.weight or 1) * (far > from and far or from)
end
local function farOf(s) return s and s.goal.farMul or 1 end

local dk = {}   -- (candidates: each spot's distance from you)
local function byNear(a, b) return dk[a] < dk[b] end
local NONE = {}

-- Is spot b near spot a only by a travel spell (a druid's Teleport:
-- Moonglade), not on foot?
local function byPort(a, b)
    if not (OPT.port and a.map ~= b.map) then return false end
    local ok, t = pcall(OPT.port, a, b)
    return ok and type(t) == "number" and t < dist(a.wx, a.wy, b.wx, b.wy)
end

-- Pure: of a step's spots, the ones to consider. A spot that's only near by
-- a travel spell is no place for an errand that can be done on foot: with
-- full bags, the "nearest" merchant was the one in Moonglade, one cast away
-- and 10,000 yards from everything else on the route (found by
-- tools\route-check.ps1, 0.35.198). So when some of a step's spots are
-- reached on foot, the ones reached only by the spell are left out. A step
-- whose every spot is there (the class quest in Moonglade) keeps them.
--   pts: the spots; ported(pt) -> it's near only by a travel spell
function P.OnFoot(pts, ported)
    local walk = {}
    for _, pt in ipairs(pts) do
        if not ported(pt) then walk[#walk + 1] = pt end
    end
    if #walk == 0 or #walk == #pts then return pts end
    return walk
end

-- Pure: a step's place in the cut: chosen steps, then milestones and kept
-- hand-ins, then the rest, and last the steps that wait for your zones.
-- Pure: a profession's next tier (its trainer, or the book: "train:First
-- Aid") is never dropped as too far. 0.35.512: "I also do not see buy Expert
-- First Aid on the route at all." A plan takes the 30 nearest steps; the
-- book's seller is 4,600 yards off in another zone, and it was 27th of 30 in
-- one snapshot and gone with two more quests picked up. Like class training,
-- it keeps a place, where its distance puts it.
function P.KeepsPlace(key)
    return type(key) == "string" and key:find("^train:") ~= nil
end
function P.CutRank(isForced, special, waits)
    if isForced then return 3 end
    if special then return 2 end
    return waits and 0 or 1
end

-- (26.52.84) Quests you hold before quests you could take. "What stays for after is what's already in your log"
-- (0.35.427) was the rule for the zones you haven't picked, but the 30 went by nearness and zone alone: eighteen
-- quests to pick up came onto the route six seconds after a login, and two quests in the log went off it, one of
-- them handed over by Flow itself two hours before. So up to P.HELD_PLACES steps of quests in your log that miss
-- the cut take the places of the farthest quests to pick up, never of one within AREA_PICKUP yards (you're there
-- now), a dungeon run's, or a chosen one. The plan is no longer for it, and the order still finishes your zones first.
P.HELD_PLACES = 8
function P.Held(key) return type(key) == "string" and key:find("^%d+:") ~= nil end
local function gives(s)
    return s.key:find("^pickup:") ~= nil and s.near > AREA_PICKUP and s.goal.provider ~= "dungeon"
        and not (inCut(s.key) or s.goal.keep or s.goal.milestone)
end
-- stops: every step in the cut's order; keptKeys: { [key] = true } those in the cut, changed here
-- -> { [key] = true } the held steps let in, or nil when nothing changed
function P.HeldPlaces(stops, keptKeys)
    local byKey, giving = {}, {}
    for _, s in ipairs(stops) do
        byKey[s.key] = s
        if keptKeys[s.key] and gives(s) then giving[#giving + 1] = s end   -- (the farthest last: they go first)
    end
    local let, used = nil, 0
    for _, s in ipairs(stops) do
        if #giving == 0 or used >= P.HELD_PLACES then break end
        if P.Held(s.key) and not keptKeys[s.key] and not s.key:find(":done$") then
            -- With what it needs first (Cozzle's Key before the blueprints), or not at all.
            local need, seen, i = { s }, { [s.key] = true }, 1
            while need[i] do
                for _, dep in ipairs(need[i].goal.deps or NONE) do
                    if byKey[dep] and not keptKeys[dep] and not seen[dep] then
                        seen[dep] = true
                        need[#need + 1] = byKey[dep]
                    end
                end
                i = i + 1
            end
            if #need <= #giving and used + #need <= P.HELD_PLACES then
                for _, n in ipairs(need) do
                    keptKeys[table.remove(giving).key] = nil
                    keptKeys[n.key] = true
                    let = let or {}
                    let[n.key] = true
                end
                used = used + #need
            end
        end
    end
    return let
end

-- (26.52.84) Why each step isn't on the plan being made: { [key] = { code, ... } } (WhyOff.lua words them).
-- "Flow has a step for it but it isn't on the route and nothing says why": every place that leaves one out writes here.
local leftOff, heldIn = {}, nil

-------------------------------------------------------------------------------
-- A plan made a few milliseconds a frame (26.53.55). "The game just kind of pauses and glitches ... feels like
-- lag, but I know I'm not lagging": an order of 45 steps held one frame for 100 to 550 ms. PlanJob.lua makes the
-- route's plan with OPT.due and OPT.breathe, and the work stops wherever rest() is called once the frame's share
-- is used up. What this file keeps while it plans is put aside for as long as it stands still, so a preview on the
-- map, or whoever reads the last plan's words (P.steady, P.room ...), finds it as if nothing was being planned.
-- Never inside a pcall, a sort or a string.gsub: Lua 5.1 can't stop there. So a plan made this way has none, and
-- one that ends in an error is made again in one go, with them (P:Plan; PlanJob.lua).
-------------------------------------------------------------------------------
local fromAt, costAt = {}, {}   -- (prefix, below)
local planT0, doing, planMark = nil, nil, nil
local WORDS = { "steady", "keepWhy", "room", "travelHold", "firstRefused", "firstAt", "hubMoves", "beside", "led" }   -- (P's own, a plan's answers)
local asides = {}
-- Another file's state while a plan is made: take() -> it, leaving it as between plans; back(it).
function P.Aside(take, back) asides[#asides + 1] = { take = take, back = back } end
local function capture()
    local k = { opt = OPT, pt = nearPt, d = nearD, left = leftOff, held = heldIn, from = fromAt, cost = costAt, quick = quick, t0 = planT0, doing = doing,
                far = asked.far, air = asked.air, legs = asked.legs, camp = ns.beside and ns.beside.camp }
    for _, w in ipairs(WORDS) do k[w] = P[w] end
    for i, a in ipairs(asides) do k[i] = a.take() end
    OPT, nearPt, nearD, leftOff, heldIn, fromAt, costAt = {}, {}, {}, {}, nil, {}, {}
    return k
end
local function install(k)
    OPT, nearPt, nearD, leftOff, heldIn, fromAt, costAt = k.opt, k.pt, k.d, k.left, k.held, k.from, k.cost
    quick, planT0, doing = k.quick, k.t0, k.doing
    asked.far, asked.air, asked.legs = k.far, k.air, k.legs
    if ns.beside then ns.beside.camp = k.camp end
    for _, w in ipairs(WORDS) do P[w] = k[w] end
    for i, a in ipairs(asides) do a.back(k[i]) end
end
local outside   -- what was there before this plan: there again while it stands still
-- Safe to stop here? opts: another file's own (LookAhead.lua weighs a plan that's already made); nil: this plan's.
function rest(opts)
    local o = opts or OPT
    if not (o.due and o.due()) then return end
    if doing then planMark(doing) end
    local mine, was = capture(), outside
    if planT0 then mine.spent = debugprofilestop() - planT0 end
    if was then install(was) end
    o.breathe()
    was = was and capture()
    install(mine)
    outside = was
    if mine.spent then planT0 = debugprofilestop() - mine.spent end   -- (the time it stood still isn't the plan's)
    if doing then planMark() end
end
P.Rest = function(opts) return rest(opts) end
-- Around a whole job (PlanJob.lua): from here on there's something to put back; and it's over (or was dropped, or failed).
-- The plan starts on tables of its own: with those outside, a plan made while it stood still wrote over its sums.
function P.JobBegins() outside = capture() end
function P.JobOver() outside = nil; OPT, doing = {}, nil end

local function candidates(p, goals)
    leftOff, heldIn = {}, nil
    local stops = {}
    for _, g in ipairs(goals) do
        -- This step's spots on your continent, nearest first, at most MAX_POINTS.
        local pts, n = {}, 0
        for _, pt in ipairs(g.points or NONE) do
            if pt.wx and pt.cont == p.cont then
                n = n + 1
                pts[n] = pt
            end
        end
        if n > 1 and OPT.port then
            pts = P.OnFoot(pts, function(pt) return byPort(p, pt) end)
            n = #pts
        end
        local ds = {}
        for i = 1, n do
            ds[i] = far(p, pts[i])
            if i % 2 == 0 then rest() end   -- (a spot never asked about before costs most of all)
        end
        rest()
        for i = 1, n do dk[pts[i]] = ds[i] end   -- (after the last stop: another plan uses dk too)
        if n > 0 then
            if n > 1 then table.sort(pts, byNear) end
            local near = dk[pts[1]]
            for i = 1, n do dk[pts[i]] = nil end
            for i = n, MAX_POINTS + 1, -1 do pts[i] = nil end
            stops[#stops + 1] = { goal = g, key = g.key, points = pts, near = near, cut = pts }
        else
            local any = false
            for _, pt in ipairs(g.points or NONE) do if pt.wx and pt.cont ~= nil then any = true break end end
            leftOff[g.key] = { code = any and "sea" or "place" }
        end
    end
    -- Chosen steps always make the cut, then milestones (class training: it
    -- changes every fight after it), then the rest by (weighted) nearness.
    -- A milestone is never dropped as "too far", but it doesn't jump the
    -- queue either: its weight puts it where it costs the least detour.
    table.sort(stops, function(a, b)
        -- (goal.keep: a finished quest's hand-in that frees bag slots while
        -- your bags are nearly full, QuestBags.lua, 0.35.344. With 130 quests
        -- to pick up nearer by it never made the 30, and its items stayed.)
        -- (0.35.427: and a step that waits for your zones, OPT.away, comes after
        -- every step that doesn't. The cut went by nearness alone: at the
        -- Crossroads with The Barrens ticked, eighteen quests to pick up in
        -- Durotar were nearer than the Barrens steps they were meant to wait
        -- for, took their places among the 30, and the route was Durotar.)
        local away = OPT.away
        local fa = P.CutRank(inCut(a.key), a.goal.milestone or a.goal.keep or P.KeepsPlace(a.key), away and away[a.key])
        local fb = P.CutRank(inCut(b.key), b.goal.milestone or b.goal.keep or P.KeepsPlace(b.key), away and away[b.key])
        if fa ~= fb then return fa > fb end
        return a.near * weightOf(a, 1) < b.near * weightOf(b, 1)
    end)

    local kept, keptKeys, allKeys = {}, {}, {}
    for _, s in ipairs(stops) do allKeys[s.key] = true end
    for i = 1, #stops do
        -- (26.52.13: and every finished quest's hand-in, in its own place: neither its XP nor its distance leaves it out.)
        if i <= MAX_STOPS or inCut(stops[i].key) or stops[i].goal.keep or stops[i].goal.finished
            or stops[i].goal.toCont ~= nil then   -- (26.52.39: and a crossing: what waits for it can be dozens of steps)
            kept[#kept + 1] = stops[i]; keptKeys[stops[i].key] = true
        end
    end
    heldIn = P.HeldPlaces(stops, keptKeys)
    if heldIn then
        kept = {}
        for _, s in ipairs(stops) do if keptKeys[s.key] then kept[#kept + 1] = s end end
    end
    -- Turn-ins follow their quest: when every objective of a quest made the
    -- cut, its turn-in comes too, even past MAX_STOPS (a few extra at most),
    -- so the route finishes what it starts instead of stopping at the last
    -- objective.
    local extra = 0
    for i = 1, #stops do
        local s = stops[i]
        local deps = s.goal.deps
        if not keptKeys[s.key] and deps and #deps > 0 and extra < 8 then
            local all = true
            for _, dep in ipairs(deps) do
                if allKeys[dep] and not keptKeys[dep] then all = false end
            end
            if all then kept[#kept + 1] = s; keptKeys[s.key] = true; extra = extra + 1 end
        end
    end
    -- A chosen step or a milestone (class training) that needs another step
    -- first (Needs.lua: train after the Bear Form quest) pulls that step in,
    -- rather than being left out for it: a few extra at most, and the steps
    -- those need in turn. (0.35.142: training could vanish from the route
    -- when the quest it waits for was too far for the cut.)
    local byKey = {}
    for _, s in ipairs(stops) do byKey[s.key] = s end
    local pulled, changed = 0, true
    while changed and pulled < 8 do
        changed = false
        for _, s in ipairs(kept) do
            if forced(s.key) or s.goal.milestone or s.goal.finished or s.pulled then
                for _, dep in ipairs(s.goal.deps or {}) do
                    local d = byKey[dep]
                    if d and not keptKeys[dep] and pulled < 8 then
                        d.pulled = true
                        kept[#kept + 1] = d; keptKeys[dep] = true
                        pulled, changed = pulled + 1, true
                    end
                end
            end
        end
    end
    -- A turn-in whose objectives didn't make the cut would be planned too
    -- early; leave it out until they're in range.
    local out = {}
    for _, s in ipairs(kept) do
        local ok = true
        for _, dep in ipairs(s.goal.deps or {}) do
            if allKeys[dep] and not keptKeys[dep] and not s.goal.finished and s.goal.toCont == nil then
                ok = false
                leftOff[s.key] = { code = "after", key = dep }
            end
        end
        if ok then out[#out + 1] = s end
    end
    for _, s in ipairs(stops) do
        if not keptKeys[s.key] then
            local dep
            for _, d in ipairs(s.goal.deps or NONE) do if allKeys[d] and not keptKeys[d] then dep = d break end end
            leftOff[s.key] = dep and { code = "after", key = dep }
                or { code = (OPT.away and OPT.away[s.key]) and "zones" or "far", most = MAX_STOPS }
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Group visits (0.35.329). "As it is planning the next route, is it smart
-- enough to consider all the clouds, or does it only consider one or two of
-- the points in the quest? I would prefer the former."
--
-- A kill or collect step was one visit to one spot (whichever of its spots
-- was nearest to where you'd be). Ten boars aren't at one spot: you work one
-- group, then the next. So such a step now becomes up to MAX_VISITS visits,
-- one for each of its nearest groups of spots, as many as what's left to get
-- is likely to need (PER_GROUP a group). Each visit is ordered like any
-- step, so another quest's group that lies between two of them comes in
-- between. The step is still one line on your route (at its first visit);
-- what depends on it (the turn-in) comes after its last visit.
-- Flow can't see what's alive: how many a group yields is a guess, and the
-- plan is made again as you go.
-------------------------------------------------------------------------------
P.GROUP_YARDS = 60     -- spots this close to a group's middle are one group
P.PER_GROUP = 4        -- what one group is taken to yield
P.MAX_VISITS = 3       -- visits planned for one step
P.MAX_EXTRA = 8        -- extra visits in one plan (the order's size is what costs time)
P.GROUP_SPOTS = 60     -- a step's nearest spots looked at

function P.GroupsOn() return not (ns.db and ns.db.nav and ns.db.nav.groupVisits == false) end

-- Pure: spots into groups, in the order given (nearest first: so the groups
-- come out nearest first too). -> { { x, y, points = { pt } } }
function P.Groups(points, yards)
    local out = {}
    for _, pt in ipairs(points or NONE) do
        local home
        for _, grp in ipairs(out) do
            if dist(pt.wx, pt.wy, grp.x, grp.y) <= (yards or P.GROUP_YARDS) then home = grp break end
        end
        if not home then
            home = { x = pt.wx, y = pt.wy, points = {} }
            out[#out + 1] = home
        end
        local n = #home.points
        home.x, home.y = (home.x * n + pt.wx) / (n + 1), (home.y * n + pt.wy) / (n + 1)
        home.points[n + 1] = pt
    end
    return out
end

-- Pure: how many visits a step gets. left: how many are still to get (nil:
-- not known); groups: how many groups its spots lie in.
function P.VisitsFor(left, groups)
    if (groups or 0) < 2 then return 1 end
    local want = left and math.ceil(left / P.PER_GROUP) or 2
    return math.max(1, math.min(want, P.MAX_VISITS, groups))
end

-- Splits the kept steps' kill and collect steps into visits (in place).
-- to: { [key] = where it's handed in } for the spread-out ones among them (Spread.lua): their groups go by what
-- they cost on the way there, not only by which is nearest.
local function expand(p, stops, to)
    local N = ns.nav
    local extra, n = 0, #stops
    for i = 1, n do
        local s = stops[i]
        local goal = s.goal
        rest()
        if extra < P.MAX_EXTRA and goal.area and goal.points and #goal.points > 1
            and not (N and N.GatherSpots and N.GatherSpots(goal)) then
            local pts = {}
            for _, pt in ipairs(goal.points) do
                if pt.wx and pt.cont == p.cont then pts[#pts + 1] = pt end
            end
            for _, pt in ipairs(pts) do dk[pt] = dist(p.wx, p.wy, pt.wx, pt.wy) end
            table.sort(pts, byNear)
            for j = #pts, P.GROUP_SPOTS + 1, -1 do dk[pts[j]] = nil; pts[j] = nil end
            local groups = P.Groups(pts)
            local lead = to and to[s.key]
            if lead then groups = ns.spread.Groups(goal, lead.shape, groups, p, lead.to) end
            local visits = math.min(P.VisitsFor(goal.left, #groups), 1 + (P.MAX_EXTRA - extra))
            if visits >= 2 then
                if lead then s.near = dist(p.wx, p.wy, groups[1].x, groups[1].y) end
                for j = 1, visits do
                    local grp = groups[j]
                    for k = #grp.points, MAX_POINTS + 1, -1 do grp.points[k] = nil end
                    if j == 1 then
                        s.points, s.visit, s.gx, s.gy = grp.points, 1, grp.x, grp.y
                    else
                        stops[#stops + 1] = { goal = goal, key = s.key, points = grp.points, near = dk[grp.points[1]] or s.near,
                                              visit = j, gx = grp.x, gy = grp.y }
                        extra = extra + 1
                    end
                end
            end
            for _, pt in ipairs(pts) do dk[pt] = nil end
        end
    end
    return extra
end
P._expand = function(p, stops) return expand(p, stops) end   -- (tests)
-- (tests) The steps that make the cut, as keys in a set.
P._cut = function(p, goals, opts)
    local keep = OPT
    OPT = opts or {}
    nearPt, nearD = {}, {}
    local ok, stops = pcall(candidates, p, goals)
    OPT = keep
    local set = {}
    for _, s in ipairs(ok and stops or {}) do set[s.key] = true end
    return set, ok
end
-- Pure: is the plan against your zones? How many of its steps wait for your
-- zones (away) while a step of your zones (here) isn't on it at all.
--   planKeys: { key, ... } the plan in order; here, away: { [key] = true }
--   finished: { [key] = true } the hand-ins of finished quests: planned wherever they are, so never a step that
--   should have waited. (26.52.63) They were left out of planKeys, and one in your zones then read as "not on the
--   plan": "WRONG: 10 step(s) outside your zones are planned" of a route that was right.
function P.ZoneFault(planKeys, here, away, finished)
    if not (here and away) then return 0 end
    local on, waiting = {}, 0
    for _, k in ipairs(planKeys or {}) do
        on[k] = true
        if away[k] and not (finished and finished[k]) then waiting = waiting + 1 end
    end
    if waiting == 0 then return 0 end
    for k in pairs(here) do
        if not on[k] then return waiting end
    end
    return 0
end

-- Walks an order from your position. Returns weighted cost, legs, points.
-- (The legs are straight yards, what the route shows; the cost counts flights.)
local function walk(p, order)
    local from, total = p, 0
    local legs, pts = {}, {}
    for i, s in ipairs(order) do
        local best, bd = nearest(from, s)
        local on = from.lands or from
        legs[i], pts[i] = dist(on.wx, on.wy, best.wx, best.wy), best
        total = total + bd * weightOf(s, farOf(order[i - 1]))
        from = best
    end
    return total, legs, pts
end

-- The same weighted cost, without the lists (the polish only needs this).
-- limit (0.35.836): stop adding once the cost has reached it (the caller
-- only wants to know it's no better); nil: the whole cost.
local function cost(p, order, limit)
    local from, total = p, 0
    for i = 1, #order do
        local s = order[i]
        local best, bd = nearest(from, s)
        total = total + bd * weightOf(s, farOf(order[i - 1]))
        if limit and total >= limit then return total end
        from = best
    end
    return total
end

-- The walk alone, without the weights (Beside.lua: what coming back costs).
local function yardsOf(p, order)
    local from, total = p, 0
    for i = 1, #order do
        local best, bd = nearest(from, order[i])
        total, from = total + bd, best
    end
    return total
end

-- (0.35.836) "route: order steps" took 43 ms a plan, 26 of them in ordering the steps: the polish below
-- walked the whole trip for every order it tried, a few thousand walks a plan. Two things make a try
-- cheap without changing what's chosen: the steps before the first one a try changed are where they
-- were, so their part of the cost (and where they leave you) is kept from the order as it stands
-- (fromAt, costAt), and a try stops adding once it can't beat the best (costFrom's limit). The rules
-- (valid) are only checked for a try that is shorter.
-- (fromAt, costAt: above rest(), which puts them aside.)
-- The order's cost, keeping where each step starts from and the cost before it.
local function prefix(p, order)
    local from, total = p, 0
    for k = 1, #order do
        fromAt[k], costAt[k] = from, total
        local s = order[k]
        local best, bd = nearest(from, s)
        total = total + bd * weightOf(s, farOf(order[k - 1]))
        from = best
    end
    return total
end
-- The cost of an order whose steps before `start` are as they were at the last prefix().
local function costFrom(order, start, limit)
    local from, total = fromAt[start], costAt[start]
    local was = farOf(order[start - 1])
    for k = start, #order do
        local s = order[k]
        local best, bd = nearest(from, s)
        total = total + bd * weightOf(s, was)
        if total >= limit then return total end
        from, was = best, s.goal.farMul or 1
    end
    return total
end
-- A limit is only safe when no step's weight is below 0 (the cost then never falls as it's added up).
local function noneBelow(order)
    for i = 1, #order do
        if (order[i].goal.weight or 1) < 0 then return false end
    end
    return true
end

local posOf = {}   -- (valid: each step's place in the order; reused)
local function valid(order)
    local pos = posOf
    for k in pairs(pos) do pos[k] = nil end
    -- (A step with several visits: its place is its last one, so what waits
    -- for it waits for all of them. Your own first pick goes by its first.)
    local firstAt, afterAt
    for i, s in ipairs(order) do
        pos[s.key] = i
        if not firstAt and s.key == OPT.first then firstAt = i end
        if not afterAt and OPT.after ~= nil and s.key == OPT.after then afterAt = i end
    end
    if OPT.first and firstAt and firstAt ~= 1 then return false end
    -- (0.35.852) A travel step asked first: the step it leads to straight after it.
    if OPT.after and afterAt and firstAt and afterAt ~= firstAt + 1 then return false end
    local lastTour, firstOther = 0, math.huge
    for i, s in ipairs(order) do
        for _, dep in ipairs(s.goal.deps or {}) do
            if pos[dep] and pos[dep] > i then return false end
        end
        if OPT.tour then
            if OPT.tour[s.key] or s.key == OPT.first or (OPT.after ~= nil and s.key == OPT.after) then lastTour = i
            elseif i < firstOther then firstOther = i end
        end
    end
    if lastTour >= firstOther then return false end
    -- (26.52.101) What you put first, in its order (Picks.lua): the last clicked, then the earlier ones.
    if OPT.lead then
        local at = 0
        for _, s in ipairs(order) do
            local n = OPT.lead[s.key]
            if n and s.key ~= OPT.first and s.key ~= OPT.after then
                if n < at then return false end
                at = n
            end
        end
    end
    -- This zone's steps before the next zone's.
    if OPT.here and OPT.away then
        local lastHere, firstAway = 0, math.huge
        for i, s in ipairs(order) do
            if OPT.here[s.key] then lastHere = i
            elseif waits(s.key, true) and i < firstAway then firstAway = i end
        end
        if lastHere > firstAway then return false end
    end
    if OPT.ranks then
        local at = 0
        for _, s in ipairs(order) do
            local r = rankOf(s.key)
            if r then if r < at then return false end at = r end
        end
    end
    -- The area around you before the rest.
    if OPT.near then
        local lastNear, firstFar = 0, math.huge
        for i, s in ipairs(order) do
            if OPT.near[s.key] then lastNear = i
            elseif waitsArea(s, true) and i < firstFar then firstFar = i end
        end
        if lastNear > firstFar then return false end
    end
    return true
end
P._valid = function(order, opt) local old = OPT; OPT = opt or {}; local r = valid(order); OPT = old; return r end   -- (tests)

local function greedy(p, stops)
    local remaining, order, left = {}, {}, {}
    for _, s in ipairs(stops) do remaining[#remaining + 1] = s end
    local from = p   -- where you are at this point of the trip
    while #remaining > 0 do
        for k in pairs(left) do left[k] = nil end
        local tourLeft, firstLeft, hereLeft, nearLeft, afterLeft = false, false, false, false, false
        for _, s in ipairs(remaining) do
            left[s.key] = true
            if OPT.tour and OPT.tour[s.key] then tourLeft = true end
            if s.key == OPT.first then firstLeft = true end
            if OPT.after ~= nil and s.key == OPT.after then afterLeft = true end
            if OPT.here and OPT.here[s.key] then hereLeft = true end
            if OPT.near and OPT.near[s.key] then nearLeft = true end
        end
        local zone   -- (OPT.ranks: the earliest zone with a step left)
        if OPT.ranks then
            for _, s in ipairs(remaining) do local r = rankOf(s.key); if r and (not zone or r < zone) then zone = r end end
        end
        local turn   -- (OPT.lead: whose turn it is among what you put first)
        if OPT.lead then
            for _, s in ipairs(remaining) do
                local n = OPT.lead[s.key]
                if n and (not turn or n < turn) then turn = n end
            end
        end
        local bestI, bestScore
        for i, s in ipairs(remaining) do
            local ready = true
            if turn and s.key ~= OPT.first and s.key ~= OPT.after and (OPT.lead[s.key] or math.huge) > turn then ready = false end
            for _, dep in ipairs(s.goal.deps or {}) do if left[dep] then ready = false end end
            -- Your chosen step first, then the rest of the tour, then the others.
            if firstLeft and s.key ~= OPT.first then ready = false end
            -- (0.35.852: a travel step asked first, then the step it leads to, before anything else.)
            if not firstLeft and afterLeft and #order > 0 and s.key ~= OPT.after then ready = false end
            if tourLeft and not (OPT.tour[s.key] or s.key == OPT.first or s.key == OPT.after) then ready = false end
            if waits(s.key, hereLeft) then ready = false end   -- this zone first
            if zone and (rankOf(s.key) or 0) > zone then ready = false end   -- then the next
            if waitsArea(s, nearLeft) then ready = false end   -- this area first
            if ready then
                local _, bd = nearest(from, s)
                local score = bd * weightOf(s, farOf(order[#order]))
                if not bestScore or score < bestScore then bestI, bestScore = i, score end
            end
        end
        if not bestI then bestI = 1 end  -- broken deps: don't loop forever
        local s = table.remove(remaining, bestI)
        order[#order + 1] = s
        from = nearest(from, s)
    end
    return order
end

local function copy(t) local c = {} for i, v in ipairs(t) do c[i] = v end return c end

local function reverse(o, i, j)
    for k = 0, math.floor((j - i) / 2) do o[i + k], o[j - k] = o[j - k], o[i + k] end
end

-- Tries each change in place and undoes it unless it's kept (no copy of
-- the whole trip per try). Keeps the first change that saves over a yard,
-- then carries on from there, until a pass finds nothing (or MAX_PASSES).
local huge = math.huge
-- (26.52.95) Steps standing together (a farm's three named mobs, a camp's hand-ins) also move as one: moved one
-- at a time each move makes the trip longer, so with the farm 70 yards away the trip began at a lookout 1,270 off.
P.RUN_YARDS = 150
-- The end of the run of steps that starts at i, by where the last prefix() had each done; i itself for none.
local function runEnd(order, i)
    local e = i
    while e + 2 <= #order do   -- (fromAt[k + 1] is where step k is done; the last step's isn't kept)
        local a, b = fromAt[e + 1], fromAt[e + 2]
        if a.cont ~= b.cont or dist(a.wx, a.wy, b.wx, b.wy) > P.RUN_YARDS then break end
        e = e + 1
    end
    return e
end
-- Moves the steps i..e so that they start at place j of what's left, in place.
local moving = {}
local function moveRun(order, i, e, j)
    local len = e - i + 1
    for k = 1, len do moving[k] = table.remove(order, i) end
    for k = len, 1, -1 do table.insert(order, j, moving[k]); moving[k] = nil end
end
local function improve(p, order)
    local n = #order
    local limited = noneBelow(order)
    local best = prefix(p, order)
    for _ = 1, MAX_PASSES do
        local improved = false
        -- Move one step elsewhere.
        for i = 1, n do
            rest()
            for j = 1, n do
                if i ~= j then
                    local s = table.remove(order, i)
                    table.insert(order, j, s)
                    local keep = false
                    local c = costFrom(order, i < j and i or j, limited and best - 1 or huge)
                    if c < best - 1 and valid(order) then
                        best, improved, keep = c, true, true
                        prefix(p, order)
                    end
                    if not keep then table.remove(order, j); table.insert(order, i, s) end
                end
            end
        end
        -- Move the steps that stand together, all of them.
        do
            local i = 1
            while i < n do
                local e = runEnd(order, i)
                local len = e - i + 1
                if len >= 2 and len < n then
                    for j = 1, n - len + 1 do
                        if j ~= i then
                            moveRun(order, i, e, j)
                            local c = costFrom(order, i < j and i or j, limited and best - 1 or huge)
                            if c < best - 1 and valid(order) then
                                best, improved = c, true
                                prefix(p, order)
                                break
                            end
                            moveRun(order, j, j + len - 1, i)
                        end
                    end
                end
                i = e + 1
            end
        end
        -- Reverse a segment.
        for i = 1, n - 1 do
            rest()
            for j = i + 1, n do
                reverse(order, i, j)
                local keep = false
                local c = costFrom(order, i, limited and best - 1 or huge)
                if c < best - 1 and valid(order) then
                    best, improved, keep = c, true, true
                    prefix(p, order)
                end
                if not keep then reverse(order, i, j) end
            end
        end
        if not improved then break end
    end
    return order
end
P._cost = function(p, order, opts)   -- (tests; opts: the options to price it with, else the last plan's)
    local keep = OPT
    if opts then OPT = opts end
    nearPt, nearD = {}, {}
    local ok, c = pcall(cost, p, order)
    OPT = keep
    if not ok then error(c, 0) end
    return c
end
-- (tests) The polish on an order (in place), with these options; and how many distances it asked.
P._improve = function(p, order, opts)
    local keep = OPT
    OPT = opts or {}
    nearPt, nearD = {}, {}
    asked.far = 0
    local ok, err = pcall(improve, p, order)
    OPT = keep
    nearPt, nearD = {}, {}
    if not ok then error(err, 0) end
    return order, asked.far
end

-- (0.35.731) An optional step on the route keeps its place until it costs clearly more; one off it comes
-- back only when it clearly costs less. In Thousand Needles "Learn the flight path: Brakkar" and "...:
-- Shyn" came and went with every few steps you walked (their detour hovered round the limit), and each
-- time the route's first step changed with them (7 changes, the route record). Pure: the yards an
-- optional step may add. kept: it was on the route's last plan.
P.OPTIONAL_KEEP, P.OPTIONAL_JOIN = 1.6, 0.8
function P.OptionalLimit(base, kept)
    return base * (kept and P.OPTIONAL_KEEP or P.OPTIONAL_JOIN)
end
-- (A plan with nothing to go by, the first or a preview: the limit as it always was.)
-- (26.51.28) A step may carry its own limit, goal.detour (yards): what it's worth going out of your way
-- for (the XP-bonus food: XpBonuses.lua XB.WorthYards).
function P.DetourOf(goal)
    local d = type(goal) == "table" and tonumber(goal.detour) or nil
    return (d and d >= 0) and d or OPTIONAL_DETOUR
end
local function limitFor(s)
    local base = P.DetourOf(s.goal)
    if not OPT.kept then return base end
    return P.OptionalLimit(base, OPT.kept[s.key] == true)
end

-- (26.51.28) A step there only for another (goal.helps = that step's key: the bank visit that takes a
-- craft's materials out, CraftBank.lua) is weighed with it, never alone: both stay or both go. One whose
-- step isn't in the order at all has nothing to help.
-- (26.53.107) Or for several (goal.serves = { [key] = true }: the one bank visit for all your crafts): while one of them is left.
local function helped(order, s)
    local h, all = s.goal.helps, s.goal.serves
    if not (h or all) then return nil end
    for _, o in ipairs(order) do if o.key == h or (all and all[o.key]) then return true end end
    return false
end
-- Is x there for `key` only? (nothing else it serves is in the order)
local function onlyFor(order, x, key)
    local all = x.goal.serves
    if not (all and all[key]) then return x.goal.helps == key end
    for _, o in ipairs(order) do if o.key ~= key and all[o.key] then return false end end
    return true
end
-- (26.53.107) What waits for a step leaves the route with it. A bank too far for a craft that's only worth a small way was
-- dropped alone, and the craft that waited for it came first, "Make 3 Goblin Deviled Clams", its clams still in the bank.
-- -> { [key] = true } of what waits for `key` in the order, and what waits for that; false: one of them has to be done
--    (it isn't optional, or was asked for), so the step stays; nil: nothing waits
local function waiters(order, key)
    local out, changed = nil, true
    while changed do
        changed = false
        for _, x in ipairs(order) do
            if x.key ~= key and not (out and out[x.key]) then
                for _, dep in ipairs(x.goal.deps or NONE) do
                    if (dep == key or (out and out[dep])) and not (x.goal.softDeps and x.goal.softDeps[dep]) then
                        if not x.goal.optional or forced(x.key) then return false end
                        out = out or {}
                        out[x.key], changed = true, true
                        break
                    end
                end
            end
        end
    end
    return out
end
-- Drop optional steps that add more than their limit (limitFor: OPTIONAL_DETOUR as it stood).
local function prune(p, order)
    local dropped = {}
    local i = 1
    while i <= #order do
        rest()
        local s = order[i]
        local h = helped(order, s)
        local wait = s.goal.optional and not forced(s.key) and h ~= true and waiters(order, s.key)
        if s.goal.optional and not forced(s.key) and h ~= true and wait ~= false then
            local o = copy(order)
            table.remove(o, i)
            -- (and the optional steps there only for it, wherever they stand)
            local earlier, gone = 0, {}
            for j = #o, 1, -1 do
                local x = o[j]
                if x.goal.optional and not forced(x.key) and onlyFor(order, x, s.key) then
                    table.remove(o, j)
                    gone[#gone + 1] = x.key
                    if j < i then earlier = earlier + 1 end
                end
            end
            -- What waits for it isn't there to hide its way: a cook at the bank's own fire made a bank 2,700 yd off look free.
            local base, short = order, o
            if wait then
                base, short = {}, {}
                for _, x in ipairs(order) do if not wait[x.key] then base[#base + 1] = x end end
                for _, x in ipairs(o) do if not wait[x.key] then short[#short + 1] = x else gone[#gone + 1] = x.key end end
            end
            local _, withLegs = walk(p, base)
            local _, withoutLegs = walk(p, short)
            local with, without = 0, 0
            for _, l in ipairs(withLegs) do with = with + l end
            for _, l in ipairs(withoutLegs) do without = without + l end
            local far = h == false or with - without > limitFor(s)
            -- (What waits for it goes too; each stands after it, so `earlier` is as it was.)
            if far and valid(short) then
                dropped[#dropped + 1] = s.goal.text or s.goal.title or s.key
                leftOff[s.key] = h == false and { code = "after", key = s.goal.helps or s.goal.before } or { code = "detour", yards = limitFor(s) }
                for _, k in ipairs(gone) do leftOff[k] = { code = "after", key = s.key } end
                order = short
                i = i - earlier
            else
                i = i + 1
            end
        else
            i = i + 1
        end
    end
    return order, dropped
end

-- The area around you (OPT.near): steps within AREA yards (quest pickups
-- AREA_PICKUP) that aren't in another zone. A step whose quest objectives
-- are outside the area isn't in it (it can't be finished here). nil when
-- the area is empty or is everything (no rule needed).
local function areaSet(stops)
    local near, keyed, far = {}, {}, false
    for _, s in ipairs(stops) do
        keyed[s.key] = true
        local r = s.key:find("^pickup:") and AREA_PICKUP or AREA
        if s.near <= r and not (OPT.away and OPT.away[s.key]) then near[s.key] = true end
    end
    local changed = true
    while changed do
        changed = false
        for _, s in ipairs(stops) do
            if near[s.key] then
                for _, dep in ipairs(s.goal.deps or NONE) do
                    if keyed[dep] and not near[dep] then near[s.key], changed = nil, true break end
                end
            end
        end
    end
    for _, s in ipairs(stops) do
        if not near[s.key] and not forced(s.key) and not s.goal.milestone then far = true end
    end
    if not (next(near) and far) then return nil end
    return near
end

-- Keep the free order (leaving the area early) only when it saves a lot:
-- free and kept are the two trips' costs.
function P.AreaKeepsFree(free, kept)
    return free < kept - math.max(AREA_SAVE, AREA_SAVE_FRAC * kept)
end

-- Nearest-next, then polished (the near part only on a long trip).
-------------------------------------------------------------------------------
-- One trip to a hub (0.35.510). Only the first IMPROVE_HEAD steps get the
-- polish; the rest is nearest-next, and nearest-next strands hand-ins. Seen
-- on a 32-step route: three quests handed in at Sun Rock Retreat, then the
-- Boulderslide Ravine objectives a thousand yards on, then four more steps
-- further and further away, and at last 2,178 yards back to Sun Rock to hand
-- Boulderslide Ravine in. The shortest order found for the same steps was
-- 15% shorter: Boulderslide first, then everything at Sun Rock in one visit.
--
-- So, over the whole order: a step that waits for others (a hand-in) and
-- lands on a spot the trip has already been to (within P.HUB yards) is tried
-- at that earlier visit instead, with the steps it waits for moved in front
-- of the visit. Kept only when the rules still hold and the whole trip is
-- shorter. A handful of tries, each one walk of the order: nothing like the
-- polish's cost.
-------------------------------------------------------------------------------
-- (0.35.511, from the next snapshot: the people of Sun Rock Retreat stand up
-- to 190 yards apart, so 60 yards saw no hub there; and the same route went
-- to Thunder Bluff twice, for a trainer and later for the bank, the auction
-- house and a hand-in. So: 200 yards, and any step at a place the trip has
-- already been to is tried at that visit, not only a hand-in.)
P.HUB = 200          -- yards: two steps this close are at the same hub
P.HUB_ROUNDS = 10    -- moves kept in one plan at most
-- Pure: the order with the step at j moved to right after the one at h, and
-- the steps at `late` (places between h and j, in order) moved in front of h.
function P.HubMove(order, h, j, late)
    local moved, out = {}, {}
    for _, i in ipairs(late or {}) do moved[i] = true end
    for i = 1, h - 1 do out[#out + 1] = order[i] end
    for _, i in ipairs(late or {}) do out[#out + 1] = order[i] end
    out[#out + 1] = order[h]
    out[#out + 1] = order[j]
    for i = h + 1, #order do
        if i ~= j and not moved[i] then out[#out + 1] = order[i] end
    end
    return out
end
local function hubFix(p, order)
    local limited = noneBelow(order)
    for _ = 1, P.HUB_ROUNDS do
        local base, _, pts = walk(p, order)
        local better
        for j = 3, #order do
            rest()
            local t = order[j]
            local deps = t.goal.deps
            if pts[j] then
                -- The last earlier step at the same spot.
                local h
                for i = j - 2, 1, -1 do
                    if pts[i] and dist(pts[i].wx, pts[i].wy, pts[j].wx, pts[j].wy) <= P.HUB then h = i break end
                end
                if h then
                    local want, late = {}, {}
                    for _, d in ipairs(deps or {}) do want[d] = true end
                    for i = h + 1, j - 1 do
                        if want[order[i].key] then late[#late + 1] = i end
                    end
                    local try = P.HubMove(order, h, j, late)
                    -- (0.35.836: the cost first, stopping at the limit; the rules only for a shorter one.)
                    if cost(p, try, limited and base - 1 or nil) < base - 1 and valid(try) then better = try break end
                end
            end
        end
        if not better then break end
        order = better
        P.hubMoves = (P.hubMoves or 0) + 1
    end
    return order
end

local function buildOrder(p, stops)
    local order = greedy(p, stops)
    if #order > IMPROVE_HEAD then
        -- Polish the near part, then carry on nearest-next from its last step.
        local head, rest = {}, {}
        for i, s in ipairs(order) do
            if i <= IMPROVE_HEAD then head[#head + 1] = s else rest[#rest + 1] = s end
        end
        head = improve(p, head)
        local _, _, pts = walk(p, head)
        local last = pts[#pts]
        order = head
        for _, s in ipairs(greedy(last, rest)) do order[#order + 1] = s end
    else
        order = improve(p, order)
    end
    return order
end
local function build(p, stops)
    local order = buildOrder(p, stops)
    if OPT.due then return hubFix(p, order) end   -- (no pcall in a plan that may stand still: rest, above)
    local ok, fixed = pcall(hubFix, p, order)
    if ok and type(fixed) == "table" and #fixed == #order then return fixed end
    return order
end

-- Pure: the same visits with each group's brought together (Areas.lua,
-- 0.35.431). When the order reaches the first visit of a group, the group's
-- other visits follow it at once, in the order they had. One that waits for
-- a step still further on (a dep that's in the order and hasn't come yet)
-- stays where it was. Returns `order` itself when nothing moves.
--   order: { visit, ... } each with .key; groupOf(visit) -> a group or nil;
--   depsOf(visit) -> { key, ... } or nil
function P.Together(order, groupOf, depsOf)
    local n = #order
    local present, placed, taken, out = {}, {}, {}, {}
    for _, s in ipairs(order) do present[s.key] = true end
    local function ready(s)
        for _, d in ipairs(depsOf(s) or {}) do
            if present[d] and not placed[d] then return false end
        end
        return true
    end
    local function put(i)
        taken[i] = true
        out[#out + 1] = order[i]
        placed[order[i].key] = true
    end
    for i = 1, n do
        if not taken[i] then
            put(i)
            local g = groupOf(order[i])
            if g ~= nil then
                local again = true
                while again do
                    again = false
                    for j = i + 1, n do
                        if not taken[j] and groupOf(order[j]) == g and ready(order[j]) then
                            put(j)
                            again = true
                        end
                    end
                end
            end
        end
    end
    for i = 1, n do
        if out[i] ~= order[i] then return out end
    end
    return order
end

-- Pure: can `first` go first? It's among the stops, and nothing it waits for is still among them.
function P.FirstReady(first, stops)
    local keys, mine = {}, nil
    for _, s in ipairs(stops or NONE) do
        keys[s.key] = true
        if s.key == first then mine = s end
    end
    if not mine then return false end
    for _, dep in ipairs(mine.goal and mine.goal.deps or NONE) do
        if keys[dep] and dep ~= first then return false end
    end
    return true
end

-- (0.35.909) Pure: what to ask first in place of a step that waits for another (P.FirstReady false): the
-- first step it waits for that's on the route and ready, through what that one waits for in turn (a few
-- deep). -> key or nil. Asked first by a flight (held: flight) at Camp Taurajo, The Corrupter waited for the
-- flight on to Thunder Bluff; the ask was dropped, the step 14 yd away went first, the flight step (made for
-- the route's first step) left with it, the ask came back: the first step flipped every minute (x15). Kept
-- through what it waits for, the promise holds: the flight first, then The Corrupter.
function P.ReadyDep(first, stops)
    local byKey = {}
    for _, s in ipairs(stops or NONE) do byKey[s.key] = byKey[s.key] or s end
    local seen = {}
    local function walk(key, depth)
        if depth > 4 or seen[key] then return nil end
        seen[key] = true
        local s = byKey[key]
        for _, dep in ipairs(s and s.goal and s.goal.deps or NONE) do
            if dep ~= key and byKey[dep] then
                if P.FirstReady(dep, stops) then return dep end
                local r = walk(dep, depth + 1)
                if r then return r end
            end
        end
        return nil
    end
    return walk(first, 1)
end

-- (26.52.101) Pure: what you put first brings the steps it waits for with it (a hand-in its objectives), or the
-- order would do those and then turn to something else before the one you asked for.
--   picks, lead: { [key] = its place among what you put first } (lead nil: only one); tour: the steps that go
--   before all others -> tour, lead (as they came when nothing they need is on the route)
function P.WithNeeds(picks, tour, lead, stops)
    if not picks then return tour, lead end
    local byKey = {}
    for _, s in ipairs(stops or NONE) do byKey[s.key] = byKey[s.key] or s end
    local places, more = {}, false
    for key, n in pairs(lead or picks) do places[key] = n end
    local function need(key, n, depth)
        local s = byKey[key]
        if not s or depth > 6 then return end
        for _, dep in ipairs(s.goal and s.goal.deps or NONE) do
            if dep ~= key and byKey[dep] and (places[dep] == nil or places[dep] > n) then
                places[dep], more = n, true
                need(dep, n, depth + 1)
            end
        end
    end
    for key, n in pairs(picks) do need(key, n, 1) end
    if not more then return tour, lead end
    local all = {}
    for key in pairs(tour or NONE) do all[key] = true end
    for key in pairs(places) do all[key] = true end
    return all, places
end

-- (0.35.863) Pure: why the step first in the last plan (keep) was or wasn't weighed for keeping this
-- plan. A broken promise of theme "other" (Desolace: Turn in: Sceptre of Light gave way to Accept:
-- Bodyguard for Hire as Shipping Label came in) couldn't say whether this rule ran at all.
-- asked: a step asked first (OPT.first); firstKey: the best order's first step; stops: this plan's.
-- -> nil (nothing to keep), or { key, code, text }: code "asked" (another step was asked first), "first"
-- (it's first anyway), "cut" (it isn't among the steps planned), "waits" (it waits for another step
-- planned: text names it), "weighed" (P.KeepFirst decides: P.steady says how).
-- (26.53.72) goals: all the steps there were to plan from; left: why each left out was (leftOff). Not planned is then
-- told apart: "gone" (no such step any more, or no place for it here), "after" (it waits for one that isn't planned), or
-- the cut itself. Three flight steps had gone and were counted as cut, which a step you're heading to never is.
function P.KeepWhy(keep, asked, firstKey, stops, goals, left)
    if not keep then return nil end
    if asked then return { key = keep, code = "asked", text = "another step was asked first (" .. tostring(asked) .. ")" } end
    if firstKey == keep then return { key = keep, code = "first" } end
    local keys, mine = {}, nil
    for _, s in ipairs(stops or NONE) do
        keys[s.key] = s
        if s.key == keep then mine = s end
    end
    if not mine then
        local there = goals == nil
        for _, g in ipairs(goals or NONE) do if g.key == keep then there = true break end end
        local off = left and left[keep]
        if not there then
            local why = ns.travelPromise.GoneWhy(keep)
            return { key = keep, code = "gone", text = "there was no such step any more" .. (why and (": " .. why) or "") }
        elseif off and (off.code == "sea" or off.code == "place") then
            return { key = keep, code = "gone", text = off.code == "sea" and "its places are all on another continent" or "no place is known for it" }
        elseif off and off.code == "after" then
            return { key = keep, code = "after", dep = off.key, text = "it waited for a step that isn't planned (" .. tostring(off.key) .. ")" }
        end
        return { key = keep, code = "cut", text = "it wasn't among the steps planned (the cut to the nearest" .. (off and (": " .. tostring(off.code)) or "") .. ")" }
    end
    local g = mine.goal or NONE
    for _, dep in ipairs(g.deps or NONE) do
        local d = keys[dep]
        if d and dep ~= keep then
            local soft = type(g.softDeps) == "table" and g.softDeps[dep]
            return { key = keep, code = "waits", dep = dep, text = "it waited for " .. tostring(d.goal and d.goal.text or dep)
                .. (soft and " (put before it: an escort, a pickup on its way, a hand-in that opens a quest in the same place, or one that makes room in your quest log)" or "") }
        end
    end
    return { key = keep, code = "weighed" }
end

-- (26.53.97) The first step is settled once the keep-first rule has answered, and what the plan does after that keeps it.
-- "Finish this area first" made the whole order again after the rule: with Nezzliok first anyway (nothing to weigh), 430
-- yards walked towards him and 584 to go, a quest to pick up came within its 600 yards and went first, unweighed and
-- unsaid (30 Dec, 23:15). Three passes may still put another step first, each by a rule of its own that asks whether
-- you're on your way: an optional step that's no longer worth it, room in your quest log, the steps beside you.
-- Which one did is in P.led: { by, from, to } (the last to do it), for the route record.
P.PASSES = {
    area = "finishing this area first", drop = "an optional step that costs too much now left the route",
    together = "an area's steps were put together", room = "a hand-in that makes room in your quest log went first",
    beside = "the steps beside you went first", along = "a step done on the way went first",
}
-- Pure: what the keep-first rule answered about the step first until now, in words: never nothing. kw: P.keepWhy; steady:
-- P.steady; led: P.led; key: that step.
function P.KeepWords(key, kw, steady, led)
    if type(kw) ~= "table" or kw.key ~= key then return "not asked: no step to keep (the first plan, or an order you chose yourself)" end
    local said
    if kw.code == "first" then said = "it was first by itself, nothing to weigh"
    elseif kw.code == "weighed" then
        said = type(steady) == "table" and steady.key == key and P.SteadyWords(steady) or "weighed, the answer not kept"
    else said = "no: " .. tostring(kw.text or kw.code) end
    if type(led) == "table" and led.from == key then
        said = said .. "; then " .. tostring(P.PASSES[led.by] or led.by)
    elseif kw.code == "first" or (kw.code == "weighed" and type(steady) == "table" and steady.key == key and steady.kept) then
        said = said .. "; the plan was changed after it was made"
    end
    return said
end

-- (0.35.763) The step first now stays first unless another order is clearly quicker.
-- "The map arrow keeps showing us where we're going, and then when we get close to it, it changes
-- it ... it was telling us to go there and then do a flight ... before we even got into the town, it
-- had changed the arrow again." Wharfmaster Dizzywig in Ratchet had been first for four minutes; then
-- Blackfathom Deeps (6067 yd) came onto the route and went first, left again 27 s later, and Brakkar's
-- flight path (6527 yd) did the same a minute on. A far step at the edge of what's planned comes and
-- goes as you move, and each time it came, the order that was a few yards shorter took over. The
-- minute's settling (RouteWatch.lua) only keeps a step that has just become first.
-- Pure: keep the old first step? newCost: the best order's cost; keptCost: the cost with the old step
-- first (same units: weighted yards).
P.KEEP_FRAC = 0.15    -- a new first step must make the trip this much shorter...
P.KEEP_YARDS = 200    -- ...and this many yards more
function P.KeepFirst(newCost, keptCost, frac, yards)
    if type(newCost) ~= "number" or type(keptCost) ~= "number" then return false end
    return keptCost <= newCost * (1 + (frac or P.KEEP_FRAC)) + (yards or P.KEEP_YARDS)
end
-- (0.35.852) A costly first step (a flight, a crossing, your hearthstone, a dungeon, a long walk out of
-- the zone: RouteSettle.lua RS.Costly) is replaced only when the other order saves this much: walking
-- to a flight master and being sent elsewhere at the last moment costs far more than a few yards.
P.COSTLY_FRAC = 0.4
P.COSTLY_YARDS = 1000
-- (26.53.291) The same rule for a step that's put into the plan once it's made (BankFetch.lua, ShopAhead.lua), and was the first one
-- until now. Each had a few yards of its own instead (400, 150), so what had led for minutes was let go at the next plan.
-- opts: the plan's (keepCostly, challenger); out: the plan without it; goal: the step; best, kept: the yards it costs at its
-- cheapest place and as the first step. Asked once a plan. -> does it stay first? (P.keepWhy and P.steady say how it went)
function P.StaysFirst(opts, out, goal, best, kept)
    local lead, total = out[1] and out[1].goal, out[#out] and out[#out].cum or 0
    local costly, settling = opts.keepCostly, nil
    local keep = P.KeepFirst(total + best, total + kept, costly and P.COSTLY_FRAC or nil, costly and P.COSTLY_YARDS or nil)
    if opts.challenger then
        if keep then pcall(opts.challenger, nil)
        else
            local allowed, plans = opts.challenger(lead and lead.key)
            if not allowed then keep, settling = true, plans or 1 end
        end
    end
    P.keepWhy = { key = goal.key, code = "weighed" }
    P.NoteSteady({ kept = keep, key = goal.key, keptText = goal.text or goal.key, newKey = lead and lead.key, newText = lead and (lead.text or lead.key),
        newCost = total + best, keptCost = total + kept, costly = costly, settling = settling })
    return keep
end
-- What the rule answered, in the log as it changes.
function P.NoteSteady(steady)
    local was = P.steady
    if not (was and was.key == steady.key and was.newKey == steady.newKey and was.kept == steady.kept and (was.settling ~= nil) == (steady.settling ~= nil)) then
        ns:Log("nav", "steady: " .. tostring(P.SteadyWords(steady)))
    end
    P.steady = steady
end
-- Pure: the step a travel step (a flight, a zeppelin or boat) leads to: its goal.before, or nil.
function P.LeadsTo(goal)
    if type(goal) ~= "table" or not goal.before then return nil end
    local key = tostring(goal.key or "")
    if goal.kind == "flight" or goal.flightFor or key:find("^fly:") or key:find("^ride:") or key:find("^cross:") then return goal.before end
    return nil
end
-- Pure: can `after` go straight after `first`? It's among the stops, and nothing it waits for but
-- `first` is still among them.
function P.AfterReady(after, first, stops)
    local keys, mine = {}, nil
    for _, s in ipairs(stops or NONE) do
        keys[s.key] = true
        if s.key == after then mine = s end
    end
    if not mine then return false end
    for _, dep in ipairs(mine.goal and mine.goal.deps or NONE) do
        if keys[dep] and dep ~= first and dep ~= after then return false end
    end
    return true
end
-- Pure: a travel step let go goes just before the step it leads to (it's taken on the way there, not
-- walked to first). order: visits ({ key }); -> a new order, or `order` when nothing moves.
function P.TravelLater(order, travelKey, forKey)
    local from, to
    for i, s in ipairs(order or NONE) do
        if s.key == travelKey and not from then from = i end
        if s.key == forKey and not to then to = i end
    end
    if not (from and to and from < to - 1) then return order end
    local out = {}
    for i, s in ipairs(order) do
        if i == to then out[#out + 1] = order[from] end
        if i ~= from then out[#out + 1] = s end
    end
    return out
end
-- Pure: the words for the diagnostics. s: P.steady.
function P.SteadyWords(s)
    if type(s) ~= "table" then return nil end
    local saves = math.floor((s.keptCost or 0) - (s.newCost or 0) + 0.5)
    if s.kept and s.settling then
        return string.format("kept %s first while %s settles: it has won %d plan(s) of the %d it needs (it would save %d yd of %d)",
            tostring(s.keptText), tostring(s.newText), s.settling, ns.routeSettle and ns.routeSettle.CONFIRM_PLANS or 3, saves, math.floor((s.keptCost or 0) + 0.5))
    end
    if s.kept then
        local frac, yards = P.KEEP_FRAC, P.KEEP_YARDS
        if s.costly then frac, yards = P.COSTLY_FRAC, P.COSTLY_YARDS end
        return string.format("kept %s first: %s first would save only %d yd of %d (a change needs %d%% and %d yd%s)",
            tostring(s.keptText), tostring(s.newText), saves, math.floor((s.keptCost or 0) + 0.5), math.floor(frac * 100 + 0.5), yards,
            s.costly and (", it's " .. tostring(s.costly)) or "")
    end
    return string.format("%s first now, over %s: it saves %d yd of %d", tostring(s.newText), tostring(s.keptText), saves, math.floor((s.keptCost or 0) + 0.5))
end

-- (0.35.831) Parts of one plan for /flow perf: "route: order steps" took 45 ms a plan, worst 211 ms, and
-- nothing said which part. Each part is timed from the end of the one before.
P.PERF = "route: order steps"
planMark = ns.perf.Marker(P.PERF)
-- This part of the plan is done; the next one's name. (rest() adds up the time a part takes over its frames.)
P.PARTS = { cut = "the cut: every spot's distance from you", visits = "visits to groups of spots", order = "ordering the steps",
            keep = "keeping the first step", area = "this area first", drop = "dropping optional steps", room = "room in the quest log",
            beside = "steps beside you first", along = "spread-out steps on the way", last = "the rest (together, the lines)" }
local function part(nextOne)
    planMark(doing)
    doing = nextOne
end
-- Pure: the words beside the parts. last, most: { far, air, legs } (the last plan; the most in one plan).
function P.AskedWords(last, most)
    return string.format("most in (distances asked: %d last plan, %d of them by flight, %d by your trips; most in one plan %d, %d, %d)",
        last.far or 0, last.air or 0, last.legs or 0, most.far or 0, most.air or 0, most.legs or 0)
end
-- Returns the trip: { { goal, point, leg, cum }, ..., dropped = { text } }
-- (0.35.949) The slow plans, kept (the last P.SLOW_KEEP, in the saved data: the log rolls over). The ordering
-- is one piece of work in one frame; spreading it over frames is a job of its own (the planner's answer
-- is used the moment it's asked for), and what to cut first depends on which plans are the slow ones:
-- how many steps made the cut, how many distances they asked and of what kind, and what was asked of it.
P.SLOW_MS, P.SLOW_KEEP = 40, 8
-- Pure: one slow plan in words. r: { ms, steps, visits, far, air, legs, first, asked, keep, tour, here, at }
function P.SlowLine(r)
    local asks = {}
    if r.asked then asks[#asks + 1] = "asked first: " .. tostring(r.asked) end
    if r.keep then asks[#asks + 1] = "kept first if close: " .. tostring(r.keep) end
    if r.tour then asks[#asks + 1] = "a tour of " .. tostring(r.tour) end
    if r.here then asks[#asks + 1] = tostring(r.here) .. " step(s) of this zone first" end
    return string.format("%s: %.0f ms; %d step(s) in the cut, %d visit(s) planned; %d distances (%d asked the flights, %d your trips); first: %s%s",
        tostring(r.at or "?"), r.ms or 0, r.steps or 0, r.visits or 0, r.far or 0, r.air or 0, r.legs or 0, tostring(r.first or "none"),
        #asks > 0 and ("; " .. table.concat(asks, ", ")) or "")
end
local function countOf(t) local n = 0 for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end return n > 0 and n or nil end
function P.NoteSlow(ms, steps, visits, ask, opt, first)
    local nav = ns.db and ns.db.nav
    if not nav or (ns.tests and ns.tests.running) then return nil end
    nav.slowPlans = nav.slowPlans or {}
    local r = { ms = ms, steps = steps, visits = visits, far = ask.far, air = ask.air, legs = ask.legs, first = first,
                asked = opt.first, keep = opt.keep, tour = countOf(opt.tour), here = countOf(opt.here), at = date and date("%d %b %H:%M") or nil,
                version = ns.tests and ns.tests.Version and ns.tests.Version() or nil }
    table.insert(nav.slowPlans, 1, r)
    for i = #nav.slowPlans, P.SLOW_KEEP + 1, -1 do nav.slowPlans[i] = nil end
    return r
end
function P.SlowLines()
    local list = ns.db and ns.db.nav and ns.db.nav.slowPlans or {}
    local out = { string.format("Flow: plans that took %d ms or more (the last %d kept; ordering the steps is one frame's work): %s", P.SLOW_MS, P.SLOW_KEEP,
        #list == 0 and "none kept" or tostring(#list)) }
    for _, r in ipairs(list) do out[#out + 1] = "  " .. P.SlowLine(r) .. (r.version and (" (Flow " .. tostring(r.version) .. ")") or "") end
    return out
end
local PARTS = P.PARTS
local function makePlan(p, goals, opts)
    planT0 = debugprofilestop and debugprofilestop() or nil
    asked.far, asked.air, asked.legs = 0, 0, 0
    if not quick then for k in pairs(farMs) do farMs[k] = 0 end end   -- (26.51.31: this plan's own)
    planMark()
    doing = PARTS.cut
    P.firstRefused = nil   -- (this plan's own, below)
    P.keepWhy = nil        -- (the same)
    P.room = nil           -- (the same: LogRoom.lua)
    P.led = nil            -- (the same: which later pass put another step first)
    OPT = {}   -- (a copy: the area rule adds to it)
    for k, v in pairs(opts or {}) do OPT[k] = v end
    OPT.near = nil
    nearPt, nearD = {}, {}   -- the nearest-spot answers are for this plan only
    -- (0.35.852) A travel step first (asked for, or first in the last plan): the step it leads to comes
    -- straight after it, so the flight to Thunder Bluff keeps Thunder Bluff next (RouteSettle.lua).
    local function leadsTo(key)
        if not key then return nil end
        for _, g in ipairs(goals or NONE) do if g.key == key then return P.LeadsTo(g) end end
        return nil
    end
    OPT.after = leadsTo(OPT.first)
    OPT.keepAfter = (not OPT.first) and leadsTo(OPT.keep) or nil
    -- (26.53.97) The step asked first can't go first: the one first until now is kept by its own rule, as if nothing was asked.
    -- It wasn't weighed at all then, and any step could take its place.
    local function keepInstead()
        OPT.keep, OPT.keepElse = OPT.keepElse, nil
        OPT.keepAfter = leadsTo(OPT.keep)
    end
    local challenged   -- (the settling window was asked this plan)
    local stops = candidates(p, goals)
    part(PARTS.visits)
    if #stops == 0 then doing = nil return nil end
    OPT.tour, OPT.lead = P.WithNeeds(OPT.picks, OPT.tour, OPT.lead, stops)
    -- (26.52.95) The steps spread all over an area are done on the way through its fixed ones: out of the order here,
    -- and what's left of them goes back in behind those (Spread.lua).
    local SP, along, spreads, keptAlong = ns.spread, nil, nil, nil
    if SP then
        stops, along, spreads = SP.Take(stops, p.cont, { first = OPT.first, by = OPT.by, tour = OPT.tour, away = OPT.away, picks = OPT.picks, rest = rest })
        if along then
            if OPT.first and along[OPT.first] then
                P.firstRefused = { key = OPT.first, along = true, at = GetTime and GetTime() or 0 }
                OPT.first, OPT.after = nil, nil
                keepInstead()
            end
            if OPT.after and along[OPT.after] then OPT.after = nil end
            if OPT.keep and along[OPT.keep] then keptAlong, OPT.keep, OPT.keepAfter = OPT.keep, nil, nil end
        end
    end
    local to   -- (the spread-out ones the arrow does lead to)
    for _, a in ipairs(spreads or NONE) do
        if not (along and along[a.key]) then to = to or {}; to[a.key] = a end
    end
    if OPT.groups ~= false and P.GroupsOn() then expand(p, stops, to) end
    -- (0.35.836) The cut has already found each step's nearest spot from you (its spots are sorted by
    -- that): kept as the answer to "nearest from you", so it isn't asked again. Not for a step split
    -- into visits (its spots are a group's now).
    do
        local m, md = {}, {}
        nearPt[p], nearD[p] = m, md
        for _, s in ipairs(stops) do
            if s.cut and s.points == s.cut and s.points[1] then m[s], md[s] = s.points[1], s.near end
        end
    end
    part(PARTS.order)
    -- (0.35.719) A step asked to go first that still waits for another step on the route (or isn't on
    -- it): no step could ever be "ready", and the greedy pass fell back to whichever was listed first:
    -- "the route was asked to start with one step (arrived) and started with another", six times in a
    -- session. Then it isn't forced, and the route is planned as it would be without it.
    -- (0.35.909) Unless what it waits for can go first: then that does (P.ReadyDep), and a travel step
    -- holds the step it leads to next, as when asked for itself.
    if OPT.first and not P.FirstReady(OPT.first, stops) then
        local via = P.ReadyDep(OPT.first, stops)
        P.firstRefused = { key = OPT.first, via = via, at = GetTime and GetTime() or 0 }
        OPT.first = via
        OPT.after = via and leadsTo(via) or nil
        if not via and OPT.keepElse then
            keepInstead()
            if along and along[OPT.keep] then keptAlong, OPT.keep, OPT.keepAfter = OPT.keep, nil, nil end
        end
    end
    if OPT.after and not (OPT.first and P.AfterReady(OPT.after, OPT.first, stops)) then OPT.after = nil end
    local order = build(p, stops)
    part(PARTS.keep)
    if not quick and ns.perf and ns.perf.AddPart then P.FarParts(farMs, ns.perf.AddPart, P.PERF) end
    -- (0.35.852) A travel step Flow asked first holds the step it leads to next. It's let go only when the
    -- route without it is clearly quicker (the costly margin) and that has settled (OPT.challenger), and
    -- never when it was your own pick or you're at it (OPT.release unset). A step near you that it put off
    -- is offered on its card instead ("Also here", P.travelHold.also).
    P.travelHold = nil
    if OPT.after then
        local hold = { key = OPT.first, forKey = OPT.after }
        local tFirst, tAfter = OPT.first, OPT.after
        OPT.first, OPT.after = nil, nil
        local free = build(p, stops)
        OPT.first, OPT.after = tFirst, tAfter
        -- The step the free order would do instead: its first that isn't the travel step, if that comes
        -- before the step the travel step leads to (the flight first, then a quest by the flight master,
        -- is the same change).
        local f1
        for _, s in ipairs(free) do
            if s.key == tAfter then break end
            if s.key ~= tFirst then f1 = s break end
        end
        if f1 then
            local keptCost, freeCost = cost(p, order), cost(p, free)
            hold.freeKey, hold.freeText = f1.key, f1.goal and f1.goal.text or f1.key
            hold.keptCost, hold.freeCost = keptCost, freeCost
            local better = OPT.release and not P.KeepFirst(freeCost, keptCost, P.COSTLY_FRAC, P.COSTLY_YARDS)
            local settled = false
            if better then
                challenged = true
                settled = not OPT.challenger or OPT.challenger(f1.key)
            end
            if settled then
                order, hold.released = P.TravelLater(free, tFirst, tAfter), true
                OPT.first, OPT.after = nil, nil
                -- (for RouteWatch: a shorter order took over, theme "cost")
                P.steady = { kept = false, key = tFirst, keptText = tFirst, newKey = f1.key, newText = hold.freeText,
                             newCost = freeCost, keptCost = keptCost, costly = "a trip" }
                ns:Log("nav", string.format("travel: %s let go: %s first saves %d yd of %d", tostring(tFirst), tostring(hold.freeText),
                    math.floor(keptCost - freeCost + 0.5), math.floor(keptCost + 0.5)))
            elseif type(f1.near) == "number" and f1.near <= (ns.routeSettle and ns.routeSettle.ALSO_YARDS or 600) then
                hold.also = { key = f1.key, text = hold.freeText, yards = f1.near }
            end
        end
        P.travelHold = hold
    end
    -- (0.35.763) The step first in the last plan stays first unless this order is clearly quicker
    -- (P.KeepFirst). It's then planned as asked-for, so the rest of the plan keeps it first too.
    P.keepWhy = P.KeepWhy(OPT.keep or OPT.keepElse, OPT.first, order[1] and order[1].key, stops, goals, leftOff)   -- (0.35.863, for RouteWatch)
    if P.travelHold and P.travelHold.released then P.keepWhy = { key = P.travelHold.key, code = "weighed" } end   -- (by the costly margin, above)
    if keptAlong then P.keepWhy = { key = keptAlong, code = "along", text = "it's done on the way to the steps that have one place" } end
    local keptFirst
    if OPT.keep and not OPT.first and order[1] and order[1].key ~= OPT.keep and P.FirstReady(OPT.keep, stops) then
        local newCost = cost(p, order)
        OPT.first = OPT.keep
        OPT.after = OPT.keepAfter and P.AfterReady(OPT.keepAfter, OPT.keep, stops) and OPT.keepAfter or nil
        local alt = build(p, stops)
        local keptCost = cost(p, alt)
        -- (0.35.852) A costly step first needs the bigger margin; a travel step always is one.
        local costly = OPT.keepCostly or (OPT.after and "a trip") or nil
        local fits = alt[1] and alt[1].key == OPT.keep and valid(alt)
        local keep = fits and P.KeepFirst(newCost, keptCost, costly and P.COSTLY_FRAC or nil, costly and P.COSTLY_YARDS or nil)
        -- (0.35.852) The settling window: the new first step shows once it has won a few plans in a row.
        local settling
        if fits and not keep and OPT.challenger then
            challenged = true
            local allowed, plans = OPT.challenger(order[1].key)
            if not allowed then keep, settling = true, plans or 1 end
        end
        local keptText
        for _, s in ipairs(alt) do if s.key == OPT.keep then keptText = s.goal and s.goal.text break end end
        P.NoteSteady({ kept = keep and true or false, key = OPT.keep, keptText = keptText or OPT.keep,
            newKey = order[1].key, newText = order[1].goal and order[1].goal.text or order[1].key,
            newCost = newCost, keptCost = keptCost, costly = costly, settling = settling })
        if not fits then P.keepWhy = { key = OPT.keep, code = "unfit", text = "no order that starts with it keeps the other rules" } end
        if keep then order, keptFirst = alt, true
        else OPT.first, OPT.after = nil, nil end
    elseif OPT.keep and not OPT.first and order[1] and order[1].key == OPT.keep and OPT.keepAfter
        and P.AfterReady(OPT.keepAfter, OPT.keep, stops) and not (order[2] and order[2].key == OPT.keepAfter) then
        -- (0.35.852) A travel step first by itself: the step it leads to straight after it.
        OPT.first, OPT.after = OPT.keep, OPT.keepAfter
        local alt = build(p, stops)
        if alt[1] and alt[1].key == OPT.keep and valid(alt) then order, keptFirst = alt, true
        else OPT.first, OPT.after = nil, nil end
    end
    if OPT.challenger and not challenged then pcall(OPT.challenger, nil) end   -- (the step shown won: settling starts again)
    -- (26.53.97) The rule has answered: whoever is first now stays it for what comes after (P.PASSES).
    local own   -- (it's first by itself: an optional one is dropped by its own rule, unless you're on your way to it)
    local lead = order[1] and order[1].key
    if lead and P.keepWhy and not OPT.first and (P.keepWhy.code == "first" or P.keepWhy.code == "weighed") then
        own = true
        OPT.first, keptFirst = lead, true
        if lead == OPT.keep and OPT.keepAfter and order[2] and order[2].key == OPT.keepAfter then OPT.after = OPT.keepAfter end
    end
    local function passed(by)
        local key = order[1] and order[1].key
        if key == lead then return end
        if P.led then P.led.to = key else P.led = { by = by, from = lead, to = key } end
        lead = key
    end
    local function onYourWay(s)
        if not OPT.beside then return false end
        local pt = nearest(p, s)
        return OPT.beside.going(s.key, dist(p.wx, p.wy, pt.wx, pt.wy)) and true or false
    end
    part(PARTS.area)
    -- Finish this area: if the best trip leaves the area before it's done,
    -- plan one that doesn't, and keep that unless it costs a lot more.
    -- Off unless asked for: the arrow follows the shortest whole trip, not whatever is closest (on by default, it sent you to the
    -- near steps first). (26.53.154: its setting is gone; finishing the zone is FinishZone.lua's.)
    if OPT.areaFirst then
        OPT.near = areaSet(stops)
        if OPT.near and not valid(order) then
            local inArea = build(p, stops)
            if P.AreaKeepsFree(cost(p, order), cost(p, inArea)) then OPT.near = nil
            else order = inArea end
        end
    end
    passed("area")
    local dropped
    part(PARTS.drop)
    if own and order[1].goal.optional and not onYourWay(order[1]) then
        local first, after = OPT.first, OPT.after
        OPT.first, OPT.after = nil, nil
        order, dropped = prune(p, order)
        if order[1] and order[1].key == first then OPT.first, OPT.after = first, after else keptFirst = nil end
    else order, dropped = prune(p, order) end
    passed("drop")
    part(PARTS.last)
    -- The steps of an area are done together (Areas.lua, 0.35.431): kept only
    -- when the order still obeys every rule it obeyed before.
    do
        local okT, together = pcall(P.Together, order, function(s) return s.goal and s.goal.areaGroup end,
            function(s) return s.goal and s.goal.deps end)
        if okT and together ~= order and valid(together) then order = together end
    end
    passed("together")
    -- Your quest log's room: hand-ins that make some come earlier while it's short, and no accept without a slot (LogRoom.lua).
    -- The step first until now gives way unless it was asked for, it's a costly one, or you're on your way to it.
    local function try(fn, ...)   -- (rest, above: no pcall in a plan that may stand still)
        if OPT.due then return true, fn(...) end
        return pcall(fn, ...)
    end
    if OPT.room then
        part(PARTS.room)
        local o, first = OPT.room, OPT.first
        local key = first or OPT.keep
        local ahead = key and order[1] and order[1].key == key and order[1] or nil
        local after = OPT.after or key == OPT.keep and OPT.keepAfter or nil
        local hold = ahead and (first and not keptFirst or after or key == OPT.keep and OPT.keepCostly) and true or false
        if ahead and not hold then hold = onYourWay(ahead) end
        if ahead and not hold then OPT.first = nil end
        local okR, new, info = try(ns.logRoom.Order, order, { have = o.have, max = o.max, short = o.short, own = o.own, on = o.on, opens = o.opens,
            me = p, leg = nearest, rest = rest, valid = valid, from = hold and (after and order[2] and order[2].key == after and 3 or 2) or 1 })
        if okR then
            order, P.room = new, info
            for _, k in ipairs(info.dropped) do leftOff[k] = { code = "full" } end
            if order[1] and order[1].key == first then OPT.first = first else OPT.first, OPT.after = nil, nil end
        else
            ns:Log("nav", "log room: " .. tostring(new))
            OPT.first = first
        end
        passed("room")
        part(PARTS.last)
    end
    -- (26.52.17) A long way off first, and steps beside you the plan would come back for: those first (Beside.lua).
    if OPT.beside and ns.beside then
        part(PARTS.beside)
        local o = OPT.beside
        local okB, before, info, camp = try(ns.beside.Order, order, {
            -- (26.52.66) Where a trip leaves from: the first flight master or tower of its way, when that's how it goes.
            me = p, leg = nearest,
            leave = function(from, pt, d)
                if not OPT.air then return nil end
                local okA, t, _, _, place = pcall(OPT.air, from.lands or from, pt)
                if okA and type(t) == "number" and type(place) == "table" and place.wx and not place.landing and t <= d * 1.5 then return place end
                return nil
            end,
            yards = function(s) local _, d = nearest(p, s) return d end,
            straight = function(s) local pt = nearest(p, s) return dist(p.wx, p.wy, pt.wx, pt.wy) end,
            cost = function(list) return yardsOf(p, list) end,
            leads = P.LeadsTo, going = o.going, town = o.town, leaving = o.leaving, hold = o.hold, held = o.held, by = o.by, active = o.active, tour = OPT.tour, here = OPT.here, away = OPT.away })
        if not okB then ns:Log("nav", "beside: " .. tostring(before)) before, info = order, nil end
        if OPT.picks and before ~= order and not valid(before) then before, info, camp = order, nil, nil end   -- (what you put first keeps its place)
        order, P.beside, ns.beside.camp = before, info, okB and camp or nil
        if info and info.at == 1 then OPT.first, OPT.after = nil, nil end   -- (what was asked first comes after them)
        passed("beside")
        part(PARTS.last)
    end
    local _, legs, pts = walk(p, order)
    local onWay
    if along then
        part(PARTS.along)
        order, onWay = SP.Place(order, pts, p, along, { here = OPT.here, detour = OPTIONAL_DETOUR, rest = rest })
        passed("along")
        _, legs, pts = walk(p, order)
        for key, a in pairs(onWay) do if a.off then leftOff[key] = { code = "along" } end end
        SP.Undo()
        part(PARTS.last)
    end
    -- One line a step, at its first visit; its later visits ride on it
    -- (entry.visits) and on plan.hops, the groups in the order they're
    -- planned (the arrow leads from one to the next: AreaHop.lua).
    local plan, cum, seen = { dropped = dropped, hops = {}, optionalKept = {}, left = leftOff, held = heldIn, along = onWay, spreads = to }, 0, {}
    for i, s in ipairs(order) do
        cum = cum + legs[i]
        if s.goal.optional then plan.optionalKept[s.key] = true end   -- (0.35.731: for the next plan's limitFor)
        local e = seen[s.key]
        if not e then
            e = { goal = s.goal, point = pts[i], leg = legs[i], cum = cum, along = s.along }
            plan[#plan + 1] = e
            seen[s.key] = e
        else
            e.visits = e.visits or { e.point }
            e.visits[#e.visits + 1] = pts[i]
        end
        if s.visit then plan.hops[#plan.hops + 1] = { key = s.key, wx = s.gx, wy = s.gy, visit = s.visit } end
    end
    -- (0.35.731) "The route was asked to start with one step and started with another" (12 times, no case
    -- left in the record to read): where the asked-for step ended up in this plan, for the route record.
    P.firstAt = nil
    if keptFirst then OPT.first = nil end   -- (kept by P.KeepFirst, not asked for)
    if OPT.first then
        local at
        for i, e in ipairs(plan) do if e.goal and e.goal.key == OPT.first then at = i break end end
        P.firstAt = { key = OPT.first, at = at, dropped = (not at) and #(dropped or NONE) or nil }
    end
    nearPt, nearD = {}, {}
    part(nil)
    local most = P.askedMost
    for k, v in pairs(asked) do if v > (most[k] or 0) then most[k] = v end end
    -- (0.35.836) A plan that asks this many distances is a slow one coming back (6,839 in one plan before
    -- 0.35.836): noted with the problems, once with a count.
    if asked.far > P.ASK_WARN and ns.problems and ns.problems.Note then
        pcall(ns.problems.Note, "perf", P.PERF, "one plan asked over " .. P.ASK_WARN .. " distances")
    end
    -- (26.51.31) And how many walks between maps came from the ones kept between plans (G.PlanWalk); 12 parts:
    -- the plan's own and the distances' four.
    local ws = ns.gates and ns.gates.walkStats
    if ns.perf.PartsLabel then
        ns.perf.PartsLabel(P.PERF, P.AskedWords(asked, most) .. (ws and string.format("; walks between maps since the reload: %d asked, %d worked out",
            ws.asked, ws.worked) or ""), 12)
    end
    -- (0.35.949) A slow plan says what it was: "one run took 50 ms or more" x21 named no plan.
    local took = planT0 and debugprofilestop and (debugprofilestop() - planT0) or 0
    if took >= P.SLOW_MS then pcall(P.NoteSlow, took, #stops, #plan, asked, OPT, plan[1] and plan[1].goal and plan[1].goal.key) end
    return plan
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "route", topic = "travel.route",
        label = "Plan a visit to each group of a quest's mobs",
        note = "(not just its nearest spot)",
        tip = "A kill or collect step whose spots lie in several groups is planned as a visit to each of its nearest groups (up to three), so the route "
            .. "threads through the groups of several quests. Off: each such step counts as one spot, as it used to.",
        get = function() return P.GroupsOn() end,
        set = function(on)
            ns.db.nav.groupVisits = on and true or false
            if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("group visits") end
        end,
    })
end

local turn = 0
local function straight(p, goals, opts)
    turn = turn + 1
    quick = turn % P.TIMED_EVERY ~= 0 and not (opts and opts.careful)
    if not quick or (opts and opts.due) then return makePlan(p, goals, opts) end   -- (one made over frames: PlanJob.lua makes a failed one again)
    local ok, out = pcall(makePlan, p, goals, opts)
    if ok then return out end
    quick = false
    return makePlan(p, goals, opts)
end

-- Timed for /flow perf. (One made over frames is timed a frame at a time, on the same row: PlanJob.lua. The timer is an xpcall.)
local timed = ns.perf.Wrap(P.PERF, straight)
function P.Plan(_, p, goals, opts)
    if opts and opts.due then return straight(p, goals, opts) end
    return timed(p, goals, opts)
end
