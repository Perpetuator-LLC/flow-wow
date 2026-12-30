-- Spells that take you somewhere far: a druid's Teleport: Moonglade.
--
-- The Bear Form class quest sends a level 10 druid to Moonglade, at the far
-- end of Kalimdor. On foot that's thousands of yards through zones twenty
-- levels above them, so the route left the quest for last and the arrow never
-- went there ("Flow Improvements shows I need Bear Form, but the Flow Tracker
-- isn't having me go there"). A druid goes by Teleport: Moonglade. So:
--
--   ns:Register("travelSpell", "<spell name>", { map = uiMapID, class = "DRUID" })
--
-- A step on that map, while you're somewhere else and know the spell, counts
-- as one cast away: the planner measures it so (opts.port), the arrow and its
-- panel say "cast Teleport: Moonglade". When you don't know the spell yet,
-- the panel says where it comes from. One way only: the way back is on foot,
-- by hearthstone, or however the quest sends you.

local _, ns = ...
local TS = {}
ns.travelSpells = TS

TS.YARDS = 120   -- what a ten-second cast is worth, in running yards

-- (The classic map numbers; Moonglade is 1450.)
-- fly = false on a spell: no flight path leaves from where it lands, so the
-- travel graph (Transit.lua) doesn't walk on to a flight master from there.
-- (0.35.943: Moonglade had it, wrongly. It has a flight master like any place,
-- whose flights go to Everlook and Bloodvenom Post; whether you can fly on from
-- it is what the flight maps have shown, FlightNet.lua FN.Shown, as anywhere.
-- The druids' own flyers, who carry you to Thunder Bluff or Rut'theran Village
-- with no flight path at all, are rides: Rides.lua.)
ns:Register("travelSpell", "Teleport: Moonglade", { map = 1450, class = "DRUID", from = "your class trainer, from level 10" })
-- A mage's teleports (0.35.424): each lands in a city, with its flight master
-- a walk away. (Classic's names and levels; they need a Rune of Teleportation,
-- which Flow doesn't check.)
-- portal (26.53.33): the same city's portal, for the whole group: from which level a mage can have it, and which side's it is
-- (WaysOut.lua, "ask the mage").
for name, s in pairs({ ["Teleport: Orgrimmar"] = { 1454, 40, "Horde" }, ["Teleport: Undercity"] = { 1458, 40, "Horde" },
                       ["Teleport: Thunder Bluff"] = { 1456, 50, "Horde" }, ["Teleport: Stormwind"] = { 1453, 40, "Alliance" },
                       ["Teleport: Ironforge"] = { 1455, 40, "Alliance" }, ["Teleport: Darnassus"] = { 1457, 50, "Alliance" } }) do
    ns:Register("travelSpell", name, { map = s[1], class = "MAGE", from = "a portal trainer", portal = { level = s[2], faction = s[3] } })
end

-- Pure: the travel spell that reaches spot b from spot a, or nil. A spell
-- fits when b is in its zone and a isn't (you don't teleport across the
-- zone you're in).
--   spells: { { name, map, class } }; zoneOf(map) -> the zone a map is in;
--   class: yours ("DRUID")
function TS.Fits(a, b, spells, zoneOf, class)
    if not (a and b and b.map) then return nil end
    local za, zb = a.map and zoneOf(a.map) or nil, zoneOf(b.map)
    if not zb or za == zb then return nil end
    for _, s in ipairs(spells) do
        if (not s.class or s.class == class) and zoneOf(s.map) == zb then return s end
    end
    return nil
end

local function zoneOf(map)
    local G = ns.gates
    return (G and G.Region and G.Region(map)) or map
end

-- (Registered when the files load: read once.)
local list
local function all()
    if not list then
        list = {}
        for name, s in ns:Each("travelSpell") do list[#list + 1] = { name = name, map = s.map, class = s.class, from = s.from, fly = s.fly, portal = s.portal } end
    end
    return list
end

local function knows(name)
    return ns.nav and ns.nav.NeedMet and ns.nav.NeedMet("spell:" .. name) or false
end

-- From spot a to spot b: the spell to cast (you know it), or nil; and, when
-- one would fit but you don't know it, that spell as a second value.
function TS.Spell(a, b)
    local _, class = UnitClass("player")
    local s = TS.Fits(a, b, all(), zoneOf, class)
    if not s then return nil end
    if knows(s.name) then return s end
    return nil, s
end

function TS.All() return all() end   -- (every one Flow knows of, yours or not)

-- The travel spells you know: { { name, map } } (Crossings.lua: a cast can
-- stand in for a zeppelin).
function TS.Mine()
    local _, class = UnitClass("player")
    local mine = {}
    for _, s in ipairs(all()) do
        if (not s.class or s.class == class) and knows(s.name) then mine[#mine + 1] = s end
    end
    return mine
end

-- The planner's answer for one plan: a step a cast away counts as near.
-- nil when you know no travel spell (then the planner needn't ask).
function TS.PlanPort()
    local _, class = UnitClass("player")
    local mine = {}
    for _, s in ipairs(all()) do
        if (not s.class or s.class == class) and knows(s.name) then mine[#mine + 1] = s end
    end
    if #mine == 0 then return nil end
    -- (26.53.55) It goes by the two maps alone, and a plan has a handful of maps and a few thousand pairs of spots.
    local known = {}
    return function(a, b)
        local ma, mb = a and (a.map or 0), b and b.map
        if not (ma and mb) then return nil end
        local row = known[ma]
        if not row then row = {}; known[ma] = row end
        local yd = row[mb]
        if yd == nil then
            yd = TS.Fits(a, b, mine, zoneOf, class) and TS.YARDS or false
            row[mb] = yd
        end
        return yd or nil
    end
end

-- A line for the arrow's panel, or nil: how to get to a far step.
function TS.Hint(a, b)
    local s, unknown = TS.Spell(a, b)
    if s then return "It's a long way: cast " .. s.name .. " to get there." end
    if unknown then
        return string.format("It's a long way on foot: %s takes you there (%s).", unknown.name, unknown.from or "your class trainer")
    end
    return nil
end
