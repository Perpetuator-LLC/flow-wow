-------------------------------------------------------------------------------
-- Flow - Nav/Carried.lua
-- You brought yourself somewhere else: your hearthstone by your own choice, a mage's portal, a summons, a flight you picked (26.53.291).
--
-- On 1 Jan a druid in Arathi used the hearthstone without being told to and stood in Stranglethorn Vale, with 25 steps to do there.
-- For half a minute Flow took the Vale for a zone they were walking through (FocusPick.lua FK.Area) and went on planning Arathi's route
-- from there: first on it was a flight to Booty Bay, for the bank before a hand-in back in Arathi. By the time the Vale's steps came
-- in, the flight was a step they had set off for, and it stayed.
--
-- Nobody walks 5,000 yards in a few seconds. So a place you couldn't have walked to since you last stood somewhere is one you were
-- carried to, and when the route hadn't asked for it (N.Commit: the trip a hearthstone, a flight or a crossing was used for) you chose
-- it. Then the zone counts as the one you're in at once: in Auto (FK.Area) and with a zone being finished (FinishZone.lua FZ.Look,
-- FZ.Settled). Not as a ghost, and not out of a dungeon by its own door (you come out where you went in).
-------------------------------------------------------------------------------

local _, ns = ...
local CA = {}
ns.carried = CA

CA.FAR = 600      -- yards at least
CA.SPEED = 25     -- and more than this many a second, on the fastest mount there is and a bit
CA.SLACK = 15     -- seconds: a trip the route asked for, noted this long before you were last seen on the ground, is this one
CA.ground = nil   -- { cont, wx, wy, at = GetTime(), wall = time() } where you last stood
CA.own = nil      -- { zone, since = time(), yards } the place you were carried to, while you're in its zone
CA.aloft = nil    -- seen in the air or aboard since then

-- Pure: were you carried from a to b? secs: between the two; aloft: you were seen in the air or aboard in between -> bool, yards (nil: another continent)
function CA.Jumped(a, b, secs, aloft)
    if not (a and b) then return false end
    if a.cont ~= b.cont then return true end
    local yards = ns.api.Dist(a.wx, a.wy, b.wx, b.wy)
    return yards > CA.FAR + (aloft and 0 or secs * CA.SPEED), yards
end
-- Pure: did the route ask for it? trip: N.trip; ride: the crossing you're on (Crossings.lua); round: a trip there and back is under way
function CA.Asked(trip, ride, round, since)
    return round or type(trip) == "table" and (trip.at or 0) >= since or type(ride) == "table" and ride.boardedAt ~= nil
end

-- Where you are now: asked by whoever is about to judge by it (Auto every 2 s, Leaving.lua every 5). Cheap.
function CA.Look()
    local N = ns.nav
    if ns.dungeonLeft.Ghost() then CA.ground = nil return end
    if ns.going.Flight() or ns.aloftPlan.aboard then CA.aloft = true return end
    local p = N:PlayerPos()
    if not (p and p.wx and p.cont ~= nil and p.map) then return end
    local zone, now, was = N.ZoneOf(p.map), GetTime(), CA.ground
    local jumped, yards = CA.Jumped(was, p, was and now - was.at or 0, CA.aloft)
    if jumped then
        local since = was.wall - CA.SLACK
        CA.own = zone and { zone = zone, since = since, yards = yards } or nil
        ns:Log("nav", string.format("carried: to %s, %s%s", tostring(zone and N.ZoneNameOf(zone)), yards and math.floor(yards) .. " yd" or "over the sea",
            CA.Here(zone) and ", by your own choice: it's the zone you're in now" or ", as the route asked"))
    elseif CA.own and CA.own.zone ~= zone then CA.own = nil end
    CA.aloft = nil
    CA.ground = { cont = p.cont, wx = p.wx, wy = p.wy, at = now, wall = time() }
end
-- Did you bring yourself to this zone (and not because the route asked)?
function CA.Here(zone)
    local own = CA.own
    if not own or zone == nil or own.zone ~= zone then return false end
    return not CA.Asked(ns.nav.trip, ns.crossings.ride, ns.roundTrip.Rec() ~= nil, own.since)
end
ns:Register("testAside", "carried", { of = function() return CA end, none = { "ground", "own", "aloft" } })
