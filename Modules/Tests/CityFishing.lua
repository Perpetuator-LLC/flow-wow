-- Self-tests for 26.52.60: a city's fishing on the world map (MapZoneLevels.lua): on its zone's card, on a card of its
-- own when you point at it, beside a tooltip that isn't in the way, and coloured by your skill.
-- Same harness as Modules/Tests.lua; the game's maps are stood in for by numbers passed in.
--   24 Dec, a Horde character fishing in Undercity at skill 83: "the way we show the fishing levels for zones (on
--   hover) makes it so I cannot see the levels for cities like UC".

local _, ns = ...

local with = ns.tests.With
local ZL = ns.mapZoneLevels
local EK, TIRISFAL, UC, SILVERPINE = 1415, 1420, 1458, 1421
local CITIES = { [UC] = TIRISFAL, [1454] = 1411, [1456] = 1412, [1453] = 1429, [1455] = 1426, [1457] = 1438 }

-- Three maps where Classic has them, in yards (left, right, top, bottom); the rest aren't there.
local MAPS = { [EK] = { 18172, -22569, 11176, -15973, "Eastern Kingdoms", "Continent" }, [TIRISFAL] = { 3033, -1485, 3838, 825, "Tirisfal Glades", "Zone" },
               [UC] = { 873, -86, 1878, 1238, "Undercity", "Zone" } }
-- named: the zone the game gives for any spot. here: the map you're on.
local function game(named, here)
    local T = Enum and Enum.UIMapType or {}
    return {
        info = function(id) local m = MAPS[id]; return m and { mapID = id, name = m[5], mapType = T[m[6]] } end,
        at = function() return named and { mapID = named, name = ns.mapZoneLevels.ZONES[named][1] } end,
        world = function(id, x, y)
            local m = MAPS[id]
            if m then return 0, m[3] - y * (m[3] - m[4]), m[1] - x * (m[1] - m[2]) end
        end,
        here = function() return here end,
    }
end
-- Undercity's middle on a map, moved by some yards east and south.
local function spot(map, east, south)
    local m, u = MAPS[map], MAPS[UC]
    local wx, wy = (u[3] + u[4]) / 2 - (south or 0), (u[1] + u[2]) / 2 - (east or 0)
    return (m[1] - wy) / (m[1] - m[2]), (m[3] - wx) / (m[3] - m[4])
end
-- fn with the two ticks set as given.
local function ticks(card, here, fn)
    with(ns.db.nav, "mapZoneLevels", card, function() with(ns.db.nav, "mapZoneHere", here, fn) end)
end

ns:Register("test", "zone card: every city goes with its zone and is on that zone's card", function(t)
    local n = 0
    for city, zone in pairs(CITIES) do
        n = n + 1
        local z = ZL.ZONES[city]
        t:eq(ZL.CityOf(zone), city, z[1] .. " stands in " .. ZL.ZONES[zone][1])
        local c = ZL.Card(zone, nil, 15, false, 83)
        t:ok(c.city and c.city.id == city and c.city.text:find(": Fishing 1", 1, true) ~= nil, "and that zone's card says its fishing")
        t:ok(ZL.FishList(city) ~= nil or city == 1455, "Ctrl has fish to list for " .. z[1])   -- (no records for Ironforge)
        t:eq(ZL.Card(city, nil, 15, false, 83).city, nil, "its own card names no other")
    end
    t:eq(n, 6, "six cities")
    for id, z in pairs(ZL.ZONES) do
        if not z[2] then t:ok(CITIES[id], z[1] .. ": a city with a zone") end
    end
    t:eq(ZL.CityOf(SILVERPINE), nil, "a zone with no city")
    t:eq(ZL.Card(SILVERPINE, nil, 15, false, 83).city, nil, "names none")
end)

ns:Register("test", "zone card: the fishing line's colour says whether your skill is enough", function(t)
    local function word(zone, skill) return (select(4, ZL.FishColor(ZL.ZONES[zone], skill))) end
    t:eq(word(UC, 83), "green", "Undercity at 83: nothing gets away")
    t:eq(word(UC, 74), "yellow", "at 74 some does")
    t:eq(word(TIRISFAL, 25), "green", "a starting zone: from 25")
    t:eq(word(1424, 54), "red", "Hillsbrad at 54: nothing bites")
    t:eq(word(1424, 83), "yellow", "at 83 some gets away")
    t:eq(word(1424, 150), "green", "at 150 nothing does")
    t:eq(word(UC, nil), "plain", "no Fishing: the plain blue")
    for _, z in pairs(ZL.ZONES) do
        if z[4] then t:ok(ZL.CLEAN[z[4]] and ZL.CLEAN[z[4]] > z[4], z[1] .. ": a skill from which nothing gets away") end
    end
end)

ns:Register("test", "zone card: pointing at a city gives the city, by its place", function(t)
    if not (Enum and Enum.UIMapType) then t:ok(true, "(no map types here)") return end
    local keep, x, y = {}, nil, nil
    local function under(map, named) return (ZL.Under(map, x, y, game(named), keep)) end
    x, y = spot(EK)
    t:eq(under(EK, TIRISFAL), UC, "the continent, the game naming the zone round it: Undercity")
    t:eq(under(EK, UC), UC, "the game naming the city")
    t:eq(under(EK, nil), UC, "the game naming nothing")
    x, y = spot(EK, 600, 0)
    t:eq(under(EK, TIRISFAL), UC, "just beside it on the continent: a few pixels' reach")
    t:eq(under(EK, SILVERPINE), SILVERPINE, "but not into a zone that isn't its own")
    x, y = spot(EK, 1200, 0)
    t:eq(under(EK, TIRISFAL), TIRISFAL, "further off: the zone")
    x, y = spot(TIRISFAL)
    t:eq(under(TIRISFAL), UC, "on Tirisfal's own map")
    x, y = spot(TIRISFAL, 350, 100)
    t:eq(under(TIRISFAL), UC, "anywhere in the city there")
    x, y = spot(TIRISFAL, 700, 0)
    t:eq(under(TIRISFAL), nil, "beside it there: nothing, as before")
    x, y = 0.5, 0.5
    t:eq(under(UC), nil, "the city's own map isn't pointed at")
    t:eq(under(SILVERPINE), nil, "a map the game says nothing of")
    x, y = 1.2, 0.5
    t:eq(under(EK, TIRISFAL), nil, "beside the map")
end)

ns:Register("test", "zone card: where you are without hovering, and the two ticks", function(t)
    if not (Enum and Enum.UIMapType) then t:ok(true, "(no map types here)") return end
    local x, y = spot(TIRISFAL)
    ticks(nil, nil, function()
        local keep = {}
        local id, name, pointed = ZL.Want(UC, 0.3, 0.3, game(nil, UC), keep)
        t:ok(id == UC and name == "Undercity" and pointed == false, "in Undercity, on its own map: its card")
        t:eq((ZL.Want(EK, nil, nil, game(nil, UC), keep)), UC, "and on the continent's")
        t:eq((ZL.Want(TIRISFAL, nil, nil, game(nil, UC), keep)), nil, "not on Tirisfal's with nothing pointed at")
        id, _, pointed = ZL.Want(TIRISFAL, x, y, game(nil, TIRISFAL), keep)
        t:ok(id == UC and pointed == true, "standing in Tirisfal, pointing at the city: the city")
    end)
    ticks(nil, false, function()
        t:eq((ZL.Want(UC, nil, nil, game(nil, UC), {})), nil, "Your zone's card off: nothing without hovering")
        t:eq((ZL.Want(TIRISFAL, x, y, game(nil, UC), {})), UC, "pointing still works")
    end)
    ticks(false, nil, function()
        t:eq((ZL.Want(TIRISFAL, x, y, game(nil, UC), {})), nil, "Zone info card off: no card pointing at the city")
        t:eq((ZL.Want(UC, nil, nil, game(nil, UC), {})), nil, "nor in it")
    end)
end)

ns:Register("test", "zone card: what it shows, with Ctrl and without", function(t)
    if not WorldMapFrame then t:ok(true, "(no world map loaded)") return end
    with(ZL, "FishOpen", function() return false end, function()
        local f = ZL._Layout(ZL.Card(TIRISFAL, "Tirisfal Glades", 15, false, 83), TIRISFAL)
        t:ok(f.city:IsShown() and f.city:GetText():find(": Fishing 1", 1, true) ~= nil, "Tirisfal's card: a line for its city")
        t:ok(f.hint:IsShown(), "and the grey Ctrl")
        f = ZL._Layout(ZL.Card(UC, "Undercity", 15, false, 83), UC)
        t:ok(f.fish:GetText() == "Fishing 1" and not f.city:IsShown() and not f.level:IsShown(), "Undercity's: its name and its fishing")
    end)
    with(ZL, "FishOpen", function() return true end, function()
        local function listed(zone)
            local f, n = ZL._Layout(ZL.Card(zone, "x", 15, false, 83), zone), 0
            for _, r in ipairs(f.rows) do if r.n:IsShown() then n = n + 1 end end
            return n, f
        end
        t:eq(listed(UC), #ZL.FISH[UC] - 1, "Ctrl on the city: the city's fish")
        local n, f = listed(TIRISFAL)
        t:eq(n, #ZL.FISH[TIRISFAL] - 1, "Ctrl on the zone: the zone's own, not the city's too")
        t:ok(f.city:IsShown(), "with the city's line still there")
    end)
    ZL._Layout(ZL.Card(UC, "Undercity", 15, false, 83), UC)
end)

ns:Register("test", "zone card: a tooltip takes it away only where they'd lie over each other", function(t)
    t:ok(ZL.Over({ 0, 10, 0, 10 }, { 5, 15, 5, 15 }), "two that cross")
    t:ok(not ZL.Over({ 0, 10, 0, 10 }, { 10, 20, 0, 10 }), "side by side")
    t:ok(not ZL.Over({ 0, 10, 0, 10 }, { 0, 10, 12, 20 }), "one above the other")
    t:ok(ZL.Over(nil, { 0, 10, 0, 10 }), "not known where: the tooltip wins")
    -- By numbers: the card's place decides its spot, the tooltip's is given.
    local function run(side, tipAt, move)
        local at
        local card = { ClearAllPoints = function() end, SetPoint = function(_, point) at = point end }
        local rects = { TOPLEFT = { 100, 250, 40, 100 }, TOPRIGHT = { 650, 800, 40, 100 } }
        local tip = {}
        local got
        with(ns.mapTips, "last", side, function()
            with(ns.mapTips, "Place", function() at = "TOPLEFT"; return side ~= nil end, function()
                with(ZL, "Rect", function(f) if f == tip then return tipAt end return rects[at] end, function()
                    got = ZL.Place(card, {}, tipAt and tip or nil, move)
                end)
            end)
        end)
        return got, at
    end
    t:eq(run("below", nil, true), "below", "no tooltip: under the map")
    t:eq(run("below", { 300, 600, 200, 300 }, true), "below", "a tooltip elsewhere: it stays")
    local place, at = run("below", { 100, 400, 0, 100 }, true)
    t:ok(place == "right" and at == "TOPRIGHT", "a tooltip in its spot: the other end, under the map")
    t:eq(run("below", { 100, 400, 0, 100 }, false), nil, "your own zone's card doesn't move over: the tooltip wins")
    t:eq(run("below", { 100, 800, 0, 100 }, true), nil, "a tooltip along the whole map: it wins")
    t:eq(run(nil, nil, true), "corner", "a full-screen map: the corner")
    t:eq(run(nil, { 300, 600, 200, 300 }, true), "corner", "a tooltip elsewhere on it: it stays")
    t:eq(run(nil, { 200, 400, 50, 90 }, true), nil, "one over the corner: it wins, and the card goes nowhere else on the map")
end)

ns:Register("test", "zone card: the game's own maps put each city where Flow looks for it", function(t)
    if not (Enum and Enum.UIMapType and C_Map and C_Map.GetMapPosFromWorldPos and ns.nav:ToWorld(UC, 0.5, 0.5)) then
        t:ok(true, "(the game's maps aren't to be asked here)") return
    end
    for city, zone in pairs(CITIES) do
        local cont, wx, wy = ns.nav:ToWorld(city, 0.5, 0.5)
        local _, pos = C_Map.GetMapPosFromWorldPos(cont, CreateVector2D(wx, wy), zone)
        local x, y
        if pos then x, y = pos:GetXY() end
        if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
            t:eq((ZL.Under(zone, x, y)), city, ZL.ZONES[city][1] .. " on the map of " .. ZL.ZONES[zone][1])
        end
    end
end)

ns:Register("test", "zone card: the diagnostics say what the game names at each city", function(t)
    if not (Enum and Enum.UIMapType) then t:ok(true, "(no map types here)") return end
    local g = game(TIRISFAL)
    local info = g.info
    g.info = function(id) local i = info(id); if i and id == TIRISFAL then i.parentMapID = EK end return i end
    local lines = ZL.CityLines(g, function(id, map) if id == UC and MAPS[map] then return spot(map) end end, {})
    t:eq(#lines, 6, "a line a city")
    local uc
    for _, l in ipairs(lines) do if l:find("Undercity", 1, true) then uc = l end end
    t:ok(uc and uc:find("the game names Tirisfal Glades [1420], Flow's card 1458", 1, true) ~= nil, "what the game said and what Flow made of it: " .. tostring(uc))
    if C_Map and C_Map.GetMapInfo then t:ok(pcall(ZL.CityLines), "and with the game's own answers it doesn't stop") end
end)
