-------------------------------------------------------------------------------
-- Flow - Nav/DungeonWings.lua (26.52.74)
-- Which wing of a dungeon something is in, and which floor of the dungeon's picture that wing is.
--
-- "Scarlet Monastery seems to have these different floors, armory, library, graveyard, cathedral ... I love how I
-- can see all of the different mobs. I wish it would show me where they were on the map." Opening "Scarlet
-- Monastery Library" drew floor 1, the Graveyard, and its bosses weren't found at all.
--
-- What can be known, and what can't (looked at on 2026-12-27):
--   * The wing: yes. A boss belongs to one (Dungeons.lua's D.WINGS), and Dire Maul's are areas of their own.
--   * The floor of the picture: yes, where a floor is a wing. The game's own map table names each floor, below.
--   * The spot: not from the game. It says where nothing stands inside a dungeon, it has no Dungeon Journal here, and Questie
--     files 263 of the 306 bosses Flow lists as "inside" with no spot (33 it has nothing for; the 9 with one stand
--     outside the door). Since 26.53.47 most have one from BossSpotData.lua (DungeonSpots.lua: a circle); for the rest Flow
--     turns to the floor and says "somewhere on this floor": never a made-up spot.
--
-- Where you are in there: the game says "Scarlet Monastery" whichever wing you're in. The small area's name
-- ("Huntsman's Cloister") tells: Flow knows those of Scarlet Monastery in English, and learns any other, in any
-- language, when you meet a boss of a wing there (ns.db.nav.wingZones). The people you meet are kept with their
-- wing the same way (ns.db.nav.npcWing), so a quest given inside says which wing its giver is in.
-------------------------------------------------------------------------------

local _, ns = ...
local DG = {}
ns.dungeonWings = DG
local D = ns.dungeons
local plain = D.Plain

-- The names of the floors of a picture, by its folder in the game's files, floor 1 first.
DG.FLOORS = {
    BlackfathomDeeps = { "The Pool of Ask'Ar", "Moonshrine Sanctum", "The Forgotten Pool" },
    BlackrockDepths = { "Detention Block", "Shadowforge City" },
    BlackrockSpire = { "Tazz'Alor", "Skitterweb Tunnels", "Hordemar City", "Hall of Blackhand", "Halycon's Lair", "Chamber of Battle" },
    DireMaul = { "Gordok Commons", "Capital Gardens", "Court of the Highborne", "Prison of Immol'Thar", "Warpwood Quarter", "The Shrine of Eldretharr" },
    Gnomeregan = { "The Hall of Gears", "The Dormitory", "Launch Bay", "Tinkers' Court" },
    Maraudon = { "Caverns of Maraudon", "Zaetar's Grave" },
    ScarletMonastery = { "Graveyard", "Library", "Armory", "Cathedral" },
    Scholomance = { "The Reliquary", "Chamber of Summoning", "The Upper Study", "Headmaster's Study" },
    ShadowfangKeep = { "The Courtyard", "Dining Hall", "The Vacant Den", "Lower Observatory", "Upper Observatory", "Lord Godfrey's Chamber", "The Wall Walk" },
    Stratholme = { "Crusaders' Square", "The Gauntlet" },
    TheDeadmines = { "The Deadmines", "Ironclad Cove" },
    Uldaman = { "Hall of the Keepers", "Khaz'Goroth's Seat" },
}
-- The floors a wing is, by the dungeon's number. (Blackrock Spire's lower and upper halves share floors: left out,
-- and Flow says it doesn't know.)
DG.WING_FLOORS = {
    [796] = { Graveyard = { 1 }, Library = { 2 }, Armory = { 3 }, Cathedral = { 4 } },
    [2017] = { Live = { 1 }, Undead = { 2 } },
    [2557] = { North = { 1 }, West = { 2, 3, 4 }, East = { 5, 6 } },
}
-- The small areas of a wing, as the English game names them.
DG.ZONES = {
    [796] = {
        Graveyard = { "Chamber of Atonement", "Forlorn Cloister", "Honor's Tomb" },
        Library = { "Huntsman's Cloister", "Gallery of Treasures", "Athenaeum" },
        Armory = { "Training Grounds", "Footman's Armory", "Crusader's Armory", "Hall of Champions" },
        Cathedral = { "Chapel Gardens", "Crusader's Chapel" },
    },
}

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: a floor's name ("Library"), or nil. base: the picture's folder.
function DG.FloorName(base, floor)
    local f = DG.FLOORS[base]
    return f and f[tonumber(floor) or 0] or nil
end
-- Pure: the floor to show for wings: the one shown when it's one of theirs, else the first of them. nil: not known.
function DG.FloorFor(key, wings, shown)
    local by, first = DG.WING_FLOORS[key], nil
    for _, w in ipairs(by and wings or {}) do
        for _, fl in ipairs(by[w] or {}) do
            if fl == shown then return fl end
            first = first or fl
        end
    end
    return first
end
-- Pure: the wing a floor is, or nil.
function DG.WingOfFloor(key, floor)
    for w, list in pairs(DG.WING_FLOORS[key] or {}) do
        for _, fl in ipairs(list) do if fl == floor then return w end end
    end
    return nil
end
-- Pure: a dungeon's or a wing's name taken apart. dungeons: { { key, name, wings = { { name, title } } } }.
-- -> the dungeon's name, its key, the wing ("Scarlet Monastery Library" -> "Scarlet Monastery", 796, "Library"), or nil
function DG.SplitName(name, dungeons)
    local want = plain(name)
    if want == "" then return nil end
    for _, d in ipairs(dungeons or {}) do if plain(d.name) == want then return d.name, d.key, nil end end
    for _, d in ipairs(dungeons or {}) do
        for _, w in ipairs(d.wings or {}) do
            if plain(w.title) == want or plain(d.name .. " " .. w.name) == want then return d.name, d.key, w.name end
        end
    end
    return nil
end
-- Pure: the wing a small area is in. learned: { ["796:<area>"] = wing }, what the game showed.
function DG.WingOfZone(key, zone, learned)
    if type(zone) ~= "string" or zone == "" then return nil end
    local l = learned and learned[tostring(key) .. ":" .. zone]
    if l then return l end
    for w, list in pairs(DG.ZONES[key] or {}) do
        for _, z in ipairs(list) do if z == zone then return w end end
    end
    return nil
end
-- Pure: wings in words: "the Library", "the Library, Armory and Cathedral", "the Undead side".
DG.SAY = { Live = "Live side", Undead = "Undead side", Lower = "lower half", Upper = "upper half", North = "North wing", East = "East wing", West = "West wing" }
function DG.Words(wings)
    local n, w = #(wings or {}), {}
    if n == 0 then return nil end
    for i, name in ipairs(wings) do w[i] = DG.SAY[name] or name end
    return "the " .. (n == 1 and w[1] or (table.concat(w, ", ", 1, n - 1) .. " and " .. w[n]))
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------

local function learned(field)
    ns.db.nav = ns.db.nav or {}
    ns.db.nav[field] = ns.db.nav[field] or {}
    return ns.db.nav[field]
end

-- A dungeon's or a wing's name taken apart, as the dungeon list has them now.
function DG.Split(name)
    if type(name) ~= "string" then return nil end
    local list = {}
    for _, e in ipairs(D:Every()) do list[#list + 1] = { key = e.key, name = e.name, wings = D.WingNames(e.key) } end
    return DG.SplitName(name, list)
end
-- The wing a creature or person stands in: what Flow knows, else what it learned when you met them.
function DG.WingOf(key, npc)
    if not (key and npc) then return nil end
    return D.WingOfNpc(key, npc) or learned("npcWing")[npc]
end
function DG.WingOfAny(key, npcs)
    for _, n in ipairs(npcs or {}) do
        local w = DG.WingOf(key, n)
        if w then return w end
    end
    return nil
end

local function zoneNow()
    return GetSubZoneText and ns.api.Safe(GetSubZoneText()) or nil, GetMinimapZoneText and ns.api.Safe(GetMinimapZoneText()) or nil
end
-- The wing you're in, or nil (not in a dungeon with wings, or Flow can't tell yet).
function DG.Now(sub, mini)
    local key = D.Current()
    if not key or not D.WingNames(key) then return nil end
    if sub == nil and mini == nil then sub, mini = zoneNow() end
    local seen = learned("wingZones")
    return DG.WingOfZone(key, sub, seen) or DG.WingOfZone(key, mini, seen) or (DG.met and DG.met.key == key and DG.met.wing) or nil
end

-- The wing to open a dungeon on when none is named: the one you're in, else the first of it on your route. nil: neither.
function DG.WingHere(key)
    if key == nil then return nil end
    if D.Current() == key then return DG.Now() end
    for _, run in ipairs(ns.dungeonNow.Runs()) do
        if run.dungeon == key and run.wing then return run.wing end
    end
    return nil
end

-- Someone met inside (npc: their number; person: you can't attack them): the area a wing's boss stands in is that
-- wing's from now on, and a person is in the wing you're in.
function DG.Meet(key, npc, person, sub)
    if not (key and npc) or not D.WingNames(key) then return nil end
    local known = D.WingOfNpc(key, npc)
    if known then
        DG.met = { key = key, wing = known }
        if type(sub) == "string" and sub ~= "" and not DG.WingOfZone(key, sub) then learned("wingZones")[tostring(key) .. ":" .. sub] = known end
        return known
    end
    local wing = person and DG.Now(sub, sub) or nil
    if wing then learned("npcWing")[npc] = wing end
    return wing
end
ns:On("PLAYER_TARGET_CHANGED", function()
    pcall(function()
        if not (ns.dungeonMap.Inside() and UnitExists("target")) then return end
        local npc = ns.dungeonBosses.NpcOf(ns.api.Safe(UnitGUID("target")))
        if npc then DG.Meet(D.Current(), npc, ns.api.Safe(UnitCanAttack("player", "target")) == false, (zoneNow())) end
    end)
end)
ns:On("PLAYER_ENTERING_WORLD", function() DG.met = nil end)

-- The diagnostics (under Flow Dungeon Map's): which wing Flow thinks you're in, from what, and what it has learned.
function DG.Lines()
    local key = D.Current()
    local sub, mini = zoneNow()
    local zones, people = 0, 0
    for _ in pairs(learned("wingZones")) do zones = zones + 1 end
    for _ in pairs(learned("npcWing")) do people = people + 1 end
    return { string.format("  wings: dungeon %s, wing %s (area \"%s\", minimap \"%s\"); learned: %d area(s), %d person(s)",
        tostring(key), tostring(DG.Now()), tostring(sub), tostring(mini), zones, people) }
end
