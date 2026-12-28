-------------------------------------------------------------------------------
-- Flow - Nav/TripSpeed.lua
-- How fast you travel, for weighing one way against another (26.53.26).
--
-- The same spot in Orgrimmar, the same step in Razorfen Downs: at 13:21 the flight was to Brackenwall Village, at 13:29 to
-- Freewind Post. Nothing had changed but the last speed Flow saw you move at (N.TravelSpeed): Travel Form once, a few steps on
-- foot the next time. A longer walk after the flight counts for less the faster you are, so a few steps chose the flight.
--
-- N.TripSpeed() is the speed of your long walks: the yards you covered over the seconds they took you. It's learned from what
-- you do, so it's right for a mount, Travel Form, Ghost Wolf, Aspect of the Cheetah or none of them, with no list of classes.
--   * What counts (N.TripCounts): moving at a run or faster, outdoors, on your own feet or mount, alive and out of a fight.
--   * Only a walk of N.TRIP_LONG yards without a stop of N.TRIP_STOP seconds counts, and then all of it: stepping about a town
--     or from mob to mob says nothing of how you travel.
--   * The last N.TRIP_KEEP yards or so matter: a hundred yards move it by a twentieth of the difference, a new mount shows in
--     a few minutes' ride. Until you've walked any: a run (N.RUN_SPEED).
-- Every choice between ways goes by it: walk or fly and which flight, the route's order, the hearthstone, a trip to train.
-- The time shown to your next step stays the speed you move at now (N.FormatTravel).
-- Kept for each character: ns.db.nav.tripSpeed = { y = yards, s = seconds }.
-------------------------------------------------------------------------------

local _, ns = ...
local N, A = ns.nav, ns.api

N.TRIP_LONG = 100    -- yards: a walk this long says how you travel
N.TRIP_STOP = 3      -- seconds standing (or not counting) that end a walk
N.TRIP_KEEP = 2000   -- yards remembered: older ones fade
N.TRIP_FIRST = 100   -- yards at a run counted before you've walked any
N.TRIP_MOST = 40     -- yards a second: faster is no walk

ns:PerCharacter("nav.tripSpeed")

-- Pure: the speed. t: { y, s } or nil; run: yards a second on foot.
function N.TripSpeedOf(t, run)
    local y, s = tonumber(t and t.y) or 0, tonumber(t and t.s) or 0
    if y <= 0 or s <= 0 then return run end
    return (N.TRIP_FIRST + y) / (N.TRIP_FIRST / run + s)
end
function N.TripSpeed() return N.TripSpeedOf(ns.db and ns.db.nav and ns.db.nav.tripSpeed, N.RUN_SPEED) end

-- Pure: some yards and the seconds they took, added to t; what's over N.TRIP_KEEP fades. -> t
function N.TripAdd(t, yards, secs)
    t = t or {}
    t.y, t.s = (tonumber(t.y) or 0) + yards, (tonumber(t.s) or 0) + secs
    if t.y > N.TRIP_KEEP then t.s = t.s * N.TRIP_KEEP / t.y; t.y = N.TRIP_KEEP end
    return t
end

-- Pure: does this moment say how you travel? now: { speed, taxi, dead, fight, swim, indoor }. (Slower than a run is a stroll,
-- a step back or a snare: nothing you'd choose.)
function N.TripCounts(now, run)
    local v = now.speed
    return type(v) == "number" and v >= run * 0.95 and v <= N.TRIP_MOST
        and not (now.taxi or now.dead or now.fight or now.swim or now.indoor) and true or false
end

-- Pure: one look, `secs` after the last. walk: the walk so far, { y, s, still }, changed. -> yards, seconds to learn, or nil
function N.TripLook(walk, now, secs, run)
    if not N.TripCounts(now, run) then
        walk.still = (walk.still or 0) + secs
        if now.fight or now.taxi or now.dead or walk.still >= N.TRIP_STOP then walk.y, walk.s = 0, 0 end
        return nil
    end
    walk.still = 0
    local was = walk.y or 0
    walk.y, walk.s = was + now.speed * secs, (walk.s or 0) + secs
    if walk.y < N.TRIP_LONG then return nil end
    if was < N.TRIP_LONG then return walk.y, walk.s end   -- (long enough now: all of it)
    return now.speed * secs, secs
end

local walk, last = {}, nil
local function yes(fn, ...) return fn and A.Safe(fn(...)) and true or false end
local function look()
    local at = GetTime()
    local secs = last and at - last or 0
    last = at
    if secs <= 0 or secs > 3 or not (ns.db and ns.db.nav) then return end   -- (a loading screen, a stall)
    local taxi = yes(UnitOnTaxi, "player") or yes(IsFlying)
    local y, s = N.TripLook(walk, { speed = A.Safe(GetUnitSpeed("player")), taxi = taxi, dead = yes(UnitIsDeadOrGhost, "player"),
        fight = yes(InCombatLockdown), swim = yes(IsSwimming), indoor = yes(IsIndoors) }, secs, N.RUN_SPEED)
    if y then ns.db.nav.tripSpeed = N.TripAdd(ns.db.nav.tripSpeed, y, s) end
end
ns:OnLoad(function() ns.perf.Every(1, "travel speed: your long walks (1/s)", look, { outside = "last" }) end)

-- For the diagnostics ("--- transit").
function N.TripLine()
    local t = ns.db and ns.db.nav and ns.db.nav.tripSpeed
    return string.format("  ways are weighed at %.1f yd a second: %s; you last moved at %.1f", N.TripSpeed(),
        t and (tonumber(t.y) or 0) > 0 and string.format("your long walks, the last %d yd", math.floor(t.y)) or "a run, no long walk seen yet", N.TravelSpeed())
end

ns:Register("testAside", "travel speed", { of = function() return ns.db.nav end, none = { "tripSpeed" } })
