-------------------------------------------------------------------------------
-- Flow - Crafting/FishZone.lua (26.53.206)
-- Fishing's first aim, "Enough for the zone I'm in": does your skill do for the water where you are?
--
-- "There's an option under fishing that says keep up with the water. I think it means keep up with the water in the zone ... if
-- you're in a zone and you're not at the right level, and we tell you to go fishing, oh, you can't do it there yet, so you might
-- have to leave the zone." It went by your character's level alone (247 at level 43) and nothing of the zone: in Arathi
-- Highlands, whose water asks 130, Fishing 130 was told to aim for 247.
--
-- Now it's what the zone's water asks (MapZoneLevels.lua, FS.Need) against your own skill (never with a food or a lure: the line
-- would come and go with them). Enough, no water, or a zone Flow doesn't know: nothing is said. Short: one line in Flow
-- Improvements, with the place to level in first (FishPlan.lua's). Never a step.
--
-- Which zone: the one you've stayed in (FZ.STAY). Passing through, a city, a flight and a dungeon leave it as it was, so the line
-- doesn't come and go on the way. The first zone after a login counts at once.
-------------------------------------------------------------------------------

local _, ns = ...
local FZ = {}
ns.fishZone = FZ

FZ.AIM = "water"     -- (the aim's key in CraftAim.lua, as saved since 26.53.172)
FZ.STAY = 180        -- seconds in a zone before it's the one that counts
FZ.AGAIN = 10        -- ... and until the place to fish first is asked for again, while its trips are being worked out
FZ.TRIES = 6         -- ... and so many times at most: no place, then
FZ.HIDE = "fishing, the zone's water"   -- hidden once in Flow Improvements: hidden in every zone

local function row(zone) return zone and ns.mapZoneLevels.ZONES[zone] or nil end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- The zone that counts. s: { held, seen, at }, kept between two looks and changed here; zone: where you are (nil: on a flight, in a dungeon, in a
-- city, not known) -> held, seconds until another one counts (nil: none waits)
function FZ.Settle(s, zone, now)
    if not zone or zone == s.held then s.seen, s.at = nil, nil
    elseif not s.held then s.held, s.seen, s.at = zone, nil, nil
    elseif s.seen ~= zone then s.seen, s.at = zone, now
    elseif now - s.at >= FZ.STAY then s.held, s.seen, s.at = zone, nil, nil end
    return s.held, s.seen and FZ.STAY - (now - s.at) or nil
end
-- What Flow Improvements says. z: the zone's ZL.ZONES row (nil: one Flow doesn't know); own: your skill (nil: not known);
-- place: where to fish first (nil: not known) -> words, or nil: nothing to say
function FZ.Say(z, own, place)
    if not (z and z[4] and own) or own >= z[4] then return nil end
    return string.format("The water in %s needs Fishing %d, you have %d%s", (z[1]:gsub("^The ", "the ")), z[4], own,
        place and ": fish in " .. place:gsub("^The ", "the ") .. " first" or "")
end
-- "Arathi Highlands: 130, you have 130."
function FZ.Numbers(z, own)
    if not z then return nil end
    if not z[4] then return z[1] .. " has no water to fish." end
    return string.format("%s: %d%s.", z[1], z[4], own and ", you have " .. own or "")
end
-- Of the places to level in, best first (FP.Now's), one your own skill does for, never the zone it's about.
function FZ.First(level, own, zone)
    for _, e in ipairs(level or {}) do
        if e.p.zone ~= zone and e.p.need <= own then return e.p.name end
    end
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
local function outside() return not ns.inside.Where() and not ns.going.Flight() end
function FZ.Here()
    local me = ns.nav:PlayerPos()
    return me and me.map and (ns.nav.ZoneOf(me.map) or me.map) or nil
end
FZ.state = {}     -- { held, seen, at, last = the words as last worked out, place, placeFor, asked, tries }
function FZ.Zone()
    local zone = outside() and FZ.Here() or nil
    local z = row(zone)
    if z and not z[2] then zone = nil end   -- (a city: you're there for its trainers, not to quest)
    return FZ.Settle(FZ.state, zone, GetTime())
end
-- Where to fish first. Asked for once a zone and skill, and kept: the answer is for where you are now, and would change on the way.
local function place(zone, own)
    local s, key = FZ.state, zone .. ":" .. own
    if s.placeFor ~= key then
        local a = ns.fishPlan.Now()
        if not (a and a.whole) then
            s.tries = s.asked == key and (s.tries or 0) + 1 or 1
            s.asked = key
            if s.tries <= FZ.TRIES then FZ.Later(FZ.AGAIN) end
            return nil
        end
        s.place, s.placeFor = FZ.First(a.level, own, zone), key
    end
    return s.place
end
-- -> words or nil. own: your skill, when the caller has it
function FZ.Words(own)
    own = own or ns.mapZoneLevels.OwnSkill()
    local zone = FZ.Zone()
    local words = FZ.Say(row(zone), own)
    if words then words = FZ.Say(row(zone), own, place(zone, own)) end
    FZ.state.last = words
    return words
end
-- The aim's tooltip: with the numbers of where you are this moment.
function FZ.Tip()
    local numbers = outside() and FZ.Numbers(row(FZ.Here()), ns.mapZoneLevels.OwnSkill())
    return "Enough to catch fish in the zone you're in. " .. (numbers and numbers .. " " or "")
        .. "Flow Improvements reminds you when you're short; it's never a step on your route. \"Keep pace with my level\" is the one that gives you fishing to do."
end

-- Another zone counts now, or the place is known: Flow Improvements makes its list again, when this line of it is another one.
local due
function FZ.Later(secs)
    local at = GetTime() + secs
    if due and due <= at and due > GetTime() then return end
    due = at
    ns.perf.Later(secs, function() if due == at then due = nil; FZ.Check() end end)
end
function FZ.Check()
    if not ns.advisor.listed or ns.craftAim.Get("Fishing") ~= FZ.AIM or not ns.mapZoneLevels.OwnSkill() then return end
    local was = FZ.state.last
    if FZ.Words() ~= was then ns.advisor:Refresh() end
    local _, wait = FZ.Zone()
    if wait then FZ.Later(wait + 1) end
end
-- (Landing too: a zone flown into counts from there.)
for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_CONTROL_GAINED" }) do ns:On(ev, function() FZ.Later(2) end) end
ns:Register("testAside", "the zone's water", { of = function() return FZ end, empty = { "state" } })

-- For the diagnostics, with Fishing's aim.
function FZ.Line()
    local s, own = FZ.state, ns.mapZoneLevels.OwnSkill()
    local z = row(s.held)
    return string.format("the zone that counts: %s (%s)%s; said: %s", z and z[1] or "none Flow knows", tostring(s.held),
        z and "; it asks " .. tostring(z[4] or "nothing, no water") .. ", you have " .. tostring(own or "a skill the game doesn't say") or "", s.last or "nothing")
end
