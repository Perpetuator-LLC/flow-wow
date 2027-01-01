-- Before you leave a zone: what's still to train or level here.
--
-- "I'm about to leave Mulgore and Flow should know that, because the route
-- is showing us that: make sure all trainings and professions that need to
-- happen in this area are met before we go on. I'd hate to get to the
-- Crossroads and realise my Herbalism or Skinning wasn't high enough."
-- (0.35.199)
--
-- When your next step is in another zone than the one you stand in, Flow
-- says once, in chat, what Flow Improvements still lists about training and
-- professions: spells to train, professions behind your level, a profession
-- tier to buy. It says it again only after you've been somewhere else.
-- It tells you; it doesn't hold the route back (Flow can't know which of
-- them you mean to do).
--
-- And the quests you leave behind: "I have all of these unfinished quests spread all over". With "Finish the selected
-- zones first" on, a line when you set off from a zone with quests of yours you could do now (FinishZone.lua FZ.Left): as
-- your hearthstone or a teleport starts casting, on a flight of L.LONG yards or more, and aboard a zeppelin or boat.
-- Once a departure. On an errand of the route's (a vendor, a trainer, a trip there and back) it says you'll be back.

local _, ns = ...
local L = {}
ns.leaving = L

L.MAX = 6   -- lines at most

-- Pure: is an improvement about training or a profession?
function L.Counts(item)
    if type(item) ~= "table" or type(item.text) ~= "string" then return false end
    if item.away then return false end   -- (26.52.82: class training that isn't worth a trip, or not yet: nothing to do here)
    for _, what in ipairs(item.improves or {}) do
        if what == "Professions" then return true end
    end
    if item.goalKey == "train:class" or (type(item.goalKey) == "string" and item.goalKey:find("^train:")) then return true end
    return item.text:find("^Train ") ~= nil
end

-- Pure: the lines to say. items: Flow Improvements, in its order.
function L.Checklist(items, max)
    local out = {}
    for _, it in ipairs(items or {}) do
        if L.Counts(it) and #out < (max or L.MAX) then out[#out + 1] = it.text end
    end
    return out
end

-- Pure: say it now? here / next: the zone you're in and your next step's
-- (nil: unknown); said: the zone it was last said for.
function L.Due(here, next, said)
    if not (here and next) or here == next then return false end
    return said ~= here
end

local said   -- the zone the list was last given for
function L.Check()
    local N = ns.nav
    if not (N and N.plan and N.plan[1] and N.ZoneOf) or InCombatLockdown() then return false end
    local p = N:PlayerPos()
    local pt = N.plan[1].point
    local here, next = p and N.ZoneOf(p.map), pt and N.ZoneOf(pt.map)
    -- (Back in a zone after being away: it may be said again.)
    if here and said and said ~= here and here == next then said = nil end
    if not L.Due(here, next, said) then return false end
    said = here
    local Adv = ns.advisor
    local ok, shown = pcall(function() return Adv and Adv.Shown and (Adv:Shown()) or {} end)
    local lines = L.Checklist(ok and shown or {})
    -- (0.35.594) Not what Flow Improvements' own list just said in chat (at login they came a second apart).
    if Adv and Adv.SaidRecently then
        local keep = {}
        for _, l in ipairs(lines) do if not Adv.SaidRecently(l) then keep[#keep + 1] = l end end
        lines = keep
    end
    if #lines == 0 then return false end
    ns:Print(string.format("your next step is in %s. Still to do before you leave %s:", N.ZoneNameOf(next), N.ZoneNameOf(here)))
    for i, l in ipairs(lines) do print("  " .. i .. ". " .. l) end
    print("  (Flow Improvements has the link to each.)")
    if Adv and Adv.NoteSaid then Adv.NoteSaid(lines) end
    return true
end
-------------------------------------------------------------------------------
-- The quests you leave behind
-------------------------------------------------------------------------------
L.LONG = 3000     -- yards, straight: a flight to another zone this far is leaving
L.AGAIN = 600     -- seconds: a cast that was broken off and begun again is the same departure
L.ground = nil    -- { zone, cont, wx, wy } where you last stood
L.gone = nil      -- { zone, at } the departure that was told
L.ride = nil      -- the flight or crossing looked at already

local dist = ns.api.Dist

-- Pure: the line. n: quests of yours to do now there; back: the route brings you back
function L.GoneWords(name, n, back)
    local quests = n == 1 and "1 quest" or n .. " quests"
    if back then return string.format("Leaving %s on an errand: the route brings you back after it, for %s you can do there now.", name, quests) end
    return string.format("Leaving %s with %s you can do now.", name, quests)
end
-- Pure: is this a departure? how: "cast" | "flight" | "crossing"; from: L.ground; dest: { zone, cont, wx, wy } (nil: not known)
function L.Leaves(how, from, dest)
    if not from then return false end
    if not dest then return true end
    if dest.zone ~= nil and dest.zone == from.zone then return false end
    if how ~= "flight" or dest.cont ~= from.cont or not (dest.wx and from.wx) then return true end
    return dist(from.wx, from.wy, dest.wx, dest.wy) >= L.LONG
end
-- Pure: does going to dest bring you nearer to the errand that's next on the route? goal, pt: that step and its place
function L.Errand(goal, pt, from, dest, zoneOf)
    if not (pt and dest and dest.wx and pt.wx and ns.finishZone.IsErrand(goal)) then return false end
    if pt.cont ~= dest.cont or pt.map and zoneOf(pt.map) == from.zone then return false end
    return from.cont ~= pt.cont or dist(dest.wx, dest.wy, pt.wx, pt.wy) < dist(from.wx, from.wy, pt.wx, pt.wy)
end

-- You set off. -> the line that was said, or nil
function L.Depart(how, dest)
    local N, FZ, from, now = ns.nav, ns.finishZone, L.ground, GetTime()
    if not L.Leaves(how, from, dest) then return nil end
    if L.gone and L.gone.zone == from.zone and now - L.gone.at < L.AGAIN then return nil end
    local n, name = FZ.Left(from.zone)
    if not n then return nil end
    L.gone = { zone = from.zone, at = now }
    local next = ns.flightStep.Target(N.plan)
    local back = FZ.now.zone == from.zone and L.Errand(next and next.goal, next and next.point, from, dest, N.ZoneOf)
    local line = L.GoneWords(name, n, back)
    local wait = not back and ns.forNow.LeaveWords(from.zone)   -- (ForNow.lua: and those that could be dropped for now)
    if wait then line = line .. " " .. wait end
    ns:Print(line)
    return line
end
-- Where you are, every few seconds: on the ground, or carried off.
function L.Look()
    local N = ns.nav
    if (ns.inside.Where()) then return end
    local p = N:PlayerPos()
    local onTaxi = ns.going.Flight() or false
    local ab = not onTaxi and ns.aloftPlan.aboard or nil
    local trip = onTaxi and N.taxiTrip or nil
    local id = trip and trip.start or ab and ab.at or nil
    if id and id ~= L.ride then
        L.ride = id
        local spot = trip and ns.aloftPlan.Landing(trip, ns.db.flights) or ab and ab.spot or nil
        L.Depart(trip and "flight" or "crossing", spot and { zone = spot.map and N.ZoneOf(spot.map) or nil, cont = spot.cont, wx = spot.wx, wy = spot.wy, map = spot.map })
    end
    local zone = p and p.map and N.ZoneOf(p.map) or nil
    if not (onTaxi or ab) and zone then
        L.ground = { zone = zone, cont = p.cont, wx = p.wx, wy = p.wy }
        if L.gone and L.gone.zone ~= zone then L.gone = nil end
    end
    ns.carried.Look()
    ns.finishZone.Look(zone, onTaxi or ab ~= nil, GetTime())
end
-- Where a spell takes you: { zone, cont, wx, wy }, or nil when it isn't one that takes you anywhere (false: not known where).
L.HOME = { ["Hearthstone"] = true, ["Astral Recall"] = true }
function L.CastTo(name)
    local N, at = ns.nav, nil
    if L.HOME[name] then at = ns.hearth:BindPoint()
    else
        for _, s in ipairs(ns.travelSpells.All()) do if s.name == name then at = { map = s.map, x = 0.5, y = 0.5 } break end end
        if not at then return nil end
    end
    if not (at and at.map) then return false end
    local cont, wx, wy = N:ToWorld(at.map, at.x, at.y)
    return { zone = N.ZoneOf(at.map), cont = cont, wx = wx, wy = wy, map = at.map }
end
ns:On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit ~= "player" or not (ns.db and ns.finishZone.now) then return end
    local A = ns.api
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    local dest = name and L.CastTo(name)
    if dest == nil then return end
    L.Look()   -- (where you stand as it begins)
    L.Depart("cast", dest or nil)
end)

function L._Forget() said = nil end   -- (tests)
ns:Register("testAside", "leaving", { of = function() return L end, none = { "ground", "gone", "ride" } })

ns.perf.Every(5, "leaving a zone: what's left (every 5 s)", function()
    L.Look()
    return L.Check()
end, { outside = true })
