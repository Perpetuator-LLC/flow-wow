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
-- Improvements with the place to fish first (FishPlan.lua's), and (26.53.209) an optional step there: the route takes it in
-- only when it's close to your way, as every optional step (Planner.lua). Both go by FZ.Short, so they're there together or not at all.
--
-- Which zone: the one you've stayed in (FZ.STAY). Passing through, a city, a flight and a dungeon leave it as it was, so neither
-- comes and goes on the way. Nor does going where the step sends you: that zone has enough water for you, and would end the step
-- on arrival. So it counts only once you've been there FZ.SENT without a cast. The zone that counts and the place are kept over a
-- reload (ns.db.prof.fishZone), for the same reason.
-------------------------------------------------------------------------------

local _, ns = ...
local FZ = {}
ns.fishZone = FZ

FZ.AIM = "water"     -- (the aim's key in CraftAim.lua, as saved since 26.53.172)
FZ.STAY = 180        -- seconds in a zone before it's the one that counts
FZ.SENT = 900        -- ... the one the route led you to, to fish: this long after you came, or after your last cast there
FZ.AGAIN = 10        -- until the place to fish first is asked for again, while its trips are being worked out
FZ.GIVE_UP = 60      -- ... for so long: no place, then
FZ.HIDE = "fishing, the zone's water"   -- hidden once in Flow Improvements: hidden in every zone

local function row(zone) return zone and ns.mapZoneLevels.ZONES[zone] or nil end
-- A zone's name inside a sentence: "the Hinterlands".
function FZ.Name(zone) return (row(zone)[1]:gsub("^The ", "the ")) end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- The zone that counts. s: { held, seen, at }, kept between two looks and changed here; zone: where you are (nil: on a flight, in a dungeon, in a
-- city, not known); stay: how long until this one counts -> held, seconds until another one counts (nil: none waits)
function FZ.Settle(s, zone, now, stay)
    stay = stay or FZ.STAY
    if not zone or zone == s.held then s.seen, s.at = nil, nil
    elseif not s.held then s.held, s.seen, s.at = zone, nil, nil
    elseif s.seen ~= zone then s.seen, s.at = zone, now
    elseif now - s.at >= stay then s.held, s.seen, s.at = zone, nil, nil end
    return s.held, s.seen and stay - (now - s.at) or nil
end
-- Does this water ask more than you have? z: the zone's ZL.ZONES row (nil: one Flow doesn't know); own: your skill (nil: not known)
function FZ.Short(z, own) return z and z[4] and own and own < z[4] or false end
-- What Flow Improvements says, and the step's reason. place: where to fish first (nil: not known) -> words, or nil: nothing to say
function FZ.Say(z, own, place)
    if not FZ.Short(z, own) then return nil end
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
        if e.p.zone ~= zone and e.p.need <= own then return e.p.zone end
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
function FZ.Clock() return GetTime() end
-- { held, seen, at, to = where to fish first (for the zone held), placeFor, led = the route led you there, asked, till,
--   said = Flow Improvements' words as it has them, step = the step as the route has it }
local function state()
    local pr = ns.db.prof
    pr.fishZone = pr.fishZone or {}
    return pr.fishZone
end
ns:OnLoad(function(saved)   -- (the clock starts again with each session: only what it had come to)
    saved.prof = saved.prof or {}
    local was = saved.prof.fishZone
    saved.prof.fishZone = was and { held = was.held, to = was.to, led = was.led } or nil
end)
local function leading()
    local first = ns.nav.plan and ns.nav.plan[1]
    return first and first.goal and first.goal.key == "skill:Fishing" or false
end
function FZ.Zone()
    local zone = outside() and FZ.Here() or nil
    local z = row(zone)
    if z and not z[2] then zone = nil end   -- (a city: you're there for its trainers, not to quest)
    local s, stay = state(), FZ.STAY
    local go = leading()
    if go and s.to then s.led = true end
    if go or s.led and zone == s.to then stay = FZ.SENT end   -- (on your way there as well, through whatever zones)
    local cast = zone and zone == s.to and zone == s.seen and ns.fishCasts.LastAt(zone)
    if cast and cast > s.at then s.at = cast end
    local was = s.held
    local held, wait = FZ.Settle(s, zone, FZ.Clock(), stay)
    if held ~= was then s.to, s.placeFor, s.led = nil, nil, nil end
    return held, wait
end
-- Where to fish first: a zone. Asked for once and kept as long as the zone it's for: the answer is for where you are now, and would
-- change on the way.
local function place(zone, own)
    local s, key = state(), zone .. ":" .. own
    if s.to or s.placeFor == key then return s.to end
    local a = ns.fishPlan.Now()
    if a and a.whole then
        s.to, s.placeFor = FZ.First(a.level, own, zone), key
    else
        local now = FZ.Clock()
        if s.asked ~= key then s.asked, s.till = key, now + FZ.GIVE_UP end
        if now < s.till then FZ.Later(FZ.AGAIN) end
    end
    return s.to
end
-- Flow Improvements' line -> words or nil. own: your skill, when the caller has it
function FZ.Words(own)
    own = own or ns.mapZoneLevels.OwnSkill()
    local zone = FZ.Zone()
    local to = FZ.Short(row(zone), own) and row(place(zone, own))
    local words = FZ.Say(row(zone), own, to and to[1])
    state().said = words
    return words
end
-- The step's target, for SP:Targets: up to what the water asks, or your training cap; nil: none (enough, at your cap, no place known).
function FZ.Target(own, max)
    local zone = FZ.Zone()
    local z = row(zone)
    local to = FZ.Short(z, own) and own < (max or 0) and place(zone, own) or nil
    state().step = to and zone .. ">" .. to or nil
    return to and { target = math.min(z[4], max), optional = true, water = { zone = zone, to = to } } or nil
end
-- Why the step is there: "The water in Arathi Highlands needs Fishing 130, you have 105." t: FZ.Target's; own: your skill now
function FZ.Why(t, own) return (FZ.Say(row(t.water.zone), own) or "You have enough Fishing for the zone now") .. "." end
-- Did the route lead you to fish there? Then it's a step there too, not something for on your way.
function FZ.Led() return state().led or leading() end
-- The aim's tooltip: with the numbers of where you are this moment.
function FZ.Tip()
    local numbers = outside() and FZ.Numbers(row(FZ.Here()), ns.mapZoneLevels.OwnSkill())
    return "Only when the water in your zone asks more than you have: then Flow says where to fish first. " .. (numbers and numbers .. " " or "")
        .. "Want fishing to do all the time? Choose \"Keep pace with my level\"."
end

-- Another zone counts now, or the place is known: Flow Improvements and the route are made again, each when its part is another one.
local due
function FZ.Later(secs)
    local at = GetTime() + secs
    if due and due <= at and due > GetTime() then return end
    due = at
    ns.perf.Later(secs, function() if due == at then due = nil; FZ.Check() end end)
end
function FZ.Check()
    local own, s = ns.mapZoneLevels.OwnSkill(), state()
    if not own or ns.craftAim.Get("Fishing") ~= FZ.AIM then return end
    local said, step = s.said, s.step
    if ns.advisor.listed and FZ.Words(own) ~= said then ns.advisor:Refresh() end
    FZ.Target(own, (select(2, ns.api.Skill("Fishing"))))
    if s.step ~= step then ns.nav.RequestCollect("the zone's water") end
    local _, wait = FZ.Zone()
    if wait then FZ.Later(wait + 1) end
end
-- (Landing too: a zone flown into counts from there.)
for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_CONTROL_GAINED" }) do ns:On(ev, function() FZ.Later(2) end) end
ns:Register("testAside", "the zone's water", { of = function() return ns.db and ns.db.prof end, empty = { "fishZone" } })

-- For the diagnostics, with Fishing's aim.
function FZ.Line()
    local s, own = state(), ns.mapZoneLevels.OwnSkill()
    local z, to = row(s.held), row(s.to)
    return string.format("the zone that counts: %s (%s)%s; fish first in: %s%s; said: %s; step: %s", z and z[1] or "none Flow knows", tostring(s.held),
        z and "; it asks " .. tostring(z[4] or "nothing, no water") .. ", you have " .. tostring(own or "a skill the game doesn't say") or "",
        to and to[1] or "none known", s.led and " (led there)" or "", s.said or "nothing", s.step or "none")
end
