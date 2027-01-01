-- Zone info when you hover a zone on the continent world map.
--
-- "I would just like to highlight the zone and see the name of the zone,
-- the level range, and the fishing level range."
-- On Kalimdor or the Eastern Kingdoms map, the zone under the cursor gets a
-- small card in the map's top left corner (by the cursor it covered too much:
-- "The card ends up blocking too many things"):
--   Westfall
--   Level 10-20        (coloured against your level)
--   Fishing 1
-- The game's own zone highlight shows which zone it is. With nothing
-- hovered, the card shows the zone you're in, in the same corner ("Can we
-- have it still show when you're in the zone by default?"). Settings: "Zone info when hovering the world map",
-- "World map: your zone's info without hovering". Both on by default.
--
-- Level ranges: warcraft.wiki.gg "Zones by level (Classic)". Fishing: the
-- least skill that catches anything in the zone's waters, as the Classic
-- fishing tables give it; "130 (205)" means most waters need 130 and
-- some need 205. (Until 26.52.60 this said "without the catch getting away":
-- that takes more, ZL.CLEAN, and is the line's colour.) Keyed by the map's own zone ID (locale-proof).
--
-- (26.52.60) "The way we show the fishing levels for zones (on hover) makes it so I cannot see the levels for
-- cities like UC": a city is a tiny spot on a continent, inside its zone, under the pins. So
--   the zone's card names its city ("Undercity: Fishing 1");
--   pointing at the city, on the continent's map or its zone's, gives the city's card, by its place (ZL.CityAt);
--   a tooltip takes the card away only where they'd lie over each other (ZL.Place).
-- Ctrl on a zone's card lists the zone's own fish; the city's are on the city's card.
--
-- Holding Ctrl adds what the zone's waters give and how often (it was Shift until
-- 0.35.735: Ctrl is Flow's one key for more); a grey "Ctrl" after the fishing
-- line says so. Catches: Wowhead's Classic zone fishing records, as each
-- item's share of the recorded catches (MapZoneFish.lua); open water and
-- pools together, any skill.
--
-- Flow's own frames only. It reads the cursor and C_Map; it never changes
-- the game's map, its labels or its highlight, and its card takes no mouse.

local _, ns = ...
local ZL = {}
ns.mapZoneLevels = ZL

ZL.FONT_SIZE = 14
ZL.FISH_SIZE = 12
ZL.FISH_COLOR = { 0.36, 0.88, 0.95 }   -- light tropical-water blue
ZL.LIST_SIZE = 11
ZL.FEW = 300                            -- fewer records than this: "few catches recorded"
ZL.FISH = ZL.FISH or {}                 -- filled by MapZoneFish.lua

-- [uiMapID] = { name, min, max, fish, fishTop }. A city has no range; a zone
-- with no water no fishing.
ZL.ZONES = {
    -- Eastern Kingdoms
    [1426] = { "Dun Morogh", 1, 10, 1 },           [1429] = { "Elwynn Forest", 1, 10, 1 },
    [1420] = { "Tirisfal Glades", 1, 10, 1 },       [1436] = { "Westfall", 10, 20, 1 },
    [1432] = { "Loch Modan", 10, 20, 1 },           [1421] = { "Silverpine Forest", 10, 20, 1 },
    [1433] = { "Redridge Mountains", 15, 25, 55 },  [1431] = { "Duskwood", 18, 30, 55 },
    [1437] = { "Wetlands", 20, 30, 55 },            [1424] = { "Hillsbrad Foothills", 20, 35, 55 },
    [1416] = { "Alterac Mountains", 30, 40, 130 },  [1417] = { "Arathi Highlands", 30, 40, 130 },
    [1434] = { "Stranglethorn Vale", 30, 45, 130, 205 },
    [1418] = { "Badlands", 35, 45 },                [1435] = { "Swamp of Sorrows", 35, 45, 130 },
    [1425] = { "The Hinterlands", 40, 50, 205 },    [1427] = { "Searing Gorge", 45, 50 },
    [1419] = { "Blasted Lands", 45, 55 },           [1428] = { "Burning Steppes", 50, 58, 330 },
    [1422] = { "Western Plaguelands", 51, 58, 205 },
    [1423] = { "Eastern Plaguelands", 53, 60, 330 },
    [1430] = { "Deadwind Pass", 55, 60, 330 },
    [1453] = { "Stormwind City", nil, nil, 1 },     [1455] = { "Ironforge", nil, nil, 1 },
    [1458] = { "Undercity", nil, nil, 1 },
    -- Kalimdor
    [1438] = { "Teldrassil", 1, 10, 1 },            [1411] = { "Durotar", 1, 10, 1 },
    [1412] = { "Mulgore", 1, 10, 1 },               [1439] = { "Darkshore", 10, 20, 1 },
    [1413] = { "The Barrens", 10, 25, 1 },          [1442] = { "Stonetalon Mountains", 15, 27, 55 },
    [1440] = { "Ashenvale", 18, 30, 55 },           [1441] = { "Thousand Needles", 25, 35, 130 },
    [1443] = { "Desolace", 30, 40, 130 },           [1445] = { "Dustwallow Marsh", 35, 45, 130 },
    [1444] = { "Feralas", 40, 50, 205, 330 },       [1446] = { "Tanaris", 40, 50, 205 },
    [1447] = { "Azshara", 45, 55, 205, 330 },       [1449] = { "Un'Goro Crater", 48, 55, 205 },
    [1448] = { "Felwood", 48, 55, 205 },            [1452] = { "Winterspring", 53, 60, 330 },
    [1450] = { "Moonglade", 55, 60, 205 },          [1451] = { "Silithus", 55, 60, 330 },
    [1454] = { "Orgrimmar", nil, nil, 1 },          [1456] = { "Thunder Bluff", nil, nil, 1 },
    [1457] = { "Darnassus", nil, nil, 1 },
}

function ZL.On() return not (ns.db and ns.db.nav and ns.db.nav.mapZoneLevels == false) end

-- The colour of a zone's range for someone of `level`.
function ZL.Color(min, max, level)
    if level < min - 3 then return 1, 0.1, 0.1, "red" end
    if level < min then return 1, 0.5, 0.25, "orange" end
    if level <= max then return 1, 0.82, 0, "yellow" end
    if level <= max + 5 then return 0.25, 0.75, 0.25, "green" end
    return 0.62, 0.62, 0.62, "grey"
end

-- (0.35.959) A zone's level range: the game's own when this client gives one (C_Map.GetMapLevels: there on
-- newer clients, to be seen on Forever; only read, in a pcall), else the list above, typed in from Classic's
-- table. ask: stands in for the game's function (tests). -> min, max, from ("game", "list"), or nil (a city).
ZL.MAX_LEVEL = 90
function ZL.Levels(zoneID, ask)
    local z = ZL.ZONES[zoneID]
    if z and not z[2] then return nil end   -- a city: no range, whatever the game says of its map
    if ask == nil then ask = C_Map and C_Map.GetMapLevels end
    if ask and zoneID then
        local ok, lo, hi = pcall(ask, zoneID)
        if ok then
            lo, hi = tonumber(ns.api.Safe(lo)), tonumber(ns.api.Safe(hi))
            if lo and hi and lo >= 1 and hi >= lo and hi <= ZL.MAX_LEVEL then return lo, hi, "game" end
        end
    end
    if z and z[2] then return z[2], z[3], "list" end
    return nil
end
-- Every zone of the list where the game says otherwise: { { id, name, lo, hi, listLo, listHi } }, and how
-- many zones the game answered for.
function ZL.LevelDiffs(ask)
    local out, answered = {}, 0
    for id, z in pairs(ZL.ZONES) do
        local lo, hi, from = ZL.Levels(id, ask)
        if from == "game" then
            answered = answered + 1
            if z[2] and (lo ~= z[2] or hi ~= z[3]) then out[#out + 1] = { id = id, name = z[1], lo = lo, hi = hi, listLo = z[2], listHi = z[3] } end
        end
    end
    table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return out, answered
end
-- The diagnostics' "zone levels": does the game give them, and where its numbers differ from the list's
-- (each difference a problem of kind "data": the game's are the ones shown).
function ZL.LevelLines(ask)
    local has = ask ~= nil or (C_Map and C_Map.GetMapLevels ~= nil) or false
    local diffs, answered = ZL.LevelDiffs(ask)
    local total = 0
    for _ in pairs(ZL.ZONES) do total = total + 1 end
    local out = { string.format("zone levels (MapZoneLevels.lua): C_Map.GetMapLevels %s; the game answered for %d of the list's %d zones, %d differ (the game's are shown; the rest are the list's, typed in from Classic)",
        has and "is there" or "isn't on this client", answered, total, #diffs) }
    for _, d in ipairs(diffs) do
        out[#out + 1] = string.format("  DIFFERS %s [%d]: the game %d-%d, the list %d-%d", tostring(d.name), d.id, d.lo, d.hi, d.listLo, d.listHi)
    end
    if #diffs > 0 and ask == nil and ns.problems and ns.problems.Note then
        local names = {}
        for i = 1, math.min(#diffs, 6) do names[i] = string.format("%s %d-%d (list %d-%d)", tostring(diffs[i].name), diffs[i].lo, diffs[i].hi, diffs[i].listLo, diffs[i].listHi) end
        ns.problems.Note("data", "zone levels", string.format("%d zone(s) whose levels in the game differ from Flow's list; the game's are shown: %s", #diffs, table.concat(names, ", ")))
    end
    return out
end

-- (26.52.60) From which skill nothing gets away, by the least that catches anything: Classic's table
-- (blizzardwatch.com's fishing guide, from El's Anglin'). The six starting zones: from 25.
ZL.CLEAN = { [1] = 75, [55] = 150, [130] = 225, [205] = 300, [330] = 425 }
ZL.CLEAN_START = 25
-- From which skill nothing gets away in a zone, or nil. z: its ZL.ZONES entry.
function ZL.CleanOf(z) return z[2] == 1 and ZL.CLEAN_START or ZL.CLEAN[z[4]] end
-- The colour of a zone's fishing line for someone with that Fishing skill: green nothing gets away, yellow
-- some does, red nothing bites. z: its ZL.ZONES entry. skill nil (no Fishing, or not known): the plain blue.
function ZL.FishColor(z, skill)
    if not skill then return ZL.FISH_COLOR[1], ZL.FISH_COLOR[2], ZL.FISH_COLOR[3], "plain" end
    if skill < z[4] then return 1, 0.1, 0.1, "red" end
    local clean = ZL.CleanOf(z)
    if clean and skill >= clean then return 0.25, 0.85, 0.25, "green" end
    return 1, 0.82, 0, "yellow"
end
-- Your own Fishing skill, or nil: you don't have it, or the game doesn't say how much.
function ZL.OwnSkill()
    local rank, _, unsure = ns.api.Skill("Fishing")
    return not unsure and rank or nil
end
-- (26.53.61) The same with the food and the lure that are on you now: what a zone's water is compared with (FishSkill.lua).
function ZL.Skill() return ns.fishSkill.Water(ZL.OwnSkill()) end

local function mapName(id)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    return info and info.name
end
local function fishText(z) return "Fishing " .. z[4] .. (z[5] and string.format(" (%d)", z[5]) or "") end

-- The city that stands in a zone, or nil. The game's own maps put a city beside its zone, under the
-- continent, so this goes by the list the gates keep ("walledMap", zone: Gates.lua).
function ZL.CityOf(zoneID)
    for id, w in ns:Each("walledMap") do
        if w.zone == zoneID and ZL.ZONES[id] then return id end
    end
    return nil
end

-- The card for the zone `zoneID` (named `name` by the map) for someone of
-- `level` and Fishing `skill` (nil: none): { name, level = "Level 10-20" or nil, r, g, b,
-- fish = "Fishing 130 (205)" or nil, fishColor = { r, g, b, word }, city = { id, text, color } or nil (the city
-- in that zone) }, or nil when Flow knows nothing about it.
function ZL.Card(zoneID, name, level, ask, skill)
    local z = ZL.ZONES[zoneID]
    if not z then return nil end
    local card = { name = name or z[1] }
    local lo, hi = ZL.Levels(zoneID, ask)
    if lo then
        card.level = lo == hi and ("Level " .. lo) or string.format("Level %d-%d", lo, hi)
        card.r, card.g, card.b = ZL.Color(lo, hi, level)
    end
    if z[4] then
        card.fish = fishText(z)
        card.fishColor = { ZL.FishColor(z, skill) }
    end
    local city = ZL.CityOf(zoneID)
    local c = city and ZL.ZONES[city]
    if c and c[4] then
        card.city = { id = city, text = (mapName(city) or c[1]) .. ": " .. fishText(c), color = { ZL.FishColor(c, skill) } }
    end
    return card
end

-- What the zone's waters give: { { name, pct }, ... }, few (true when only a
-- handful of catches were recorded), or nil when Flow has no records.
-- `nameOf(itemID)` gives the local name (the game's item cache); the English
-- one stands in until it loads.
function ZL.FishList(zoneID, nameOf)
    local f = ZL.FISH[zoneID]
    if not (f and f[2]) then return nil end
    nameOf = nameOf or function(id) return ns.api.ItemInfo and (ns.api.ItemInfo(id)) end   -- (not the bare GetItemInfo: gone on Forever)
    local rows = {}
    for i = 2, #f do
        rows[#rows + 1] = { name = nameOf(f[i][1]) or f[i][3], pct = f[i][2] }
    end
    return rows, f[1] < ZL.FEW
end

function ZL.FishOpen() return ns.hands.Ctrl() end   -- (Ctrl: Flow's key for more)

-------------------------------------------------------------------------------
-- The card.
-------------------------------------------------------------------------------

local card
local function makeCard()
    local f = CreateFrame("Frame", nil, WorldMapFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetFrameStrata("TOOLTIP")
    f:EnableMouse(false)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                        tile = true, tileSize = 16, edgeSize = 14,
                        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.04, 0.04, 0.06, 0.92)
        f:SetBackdropBorderColor(0.55, 0.55, 0.6, 1)
    end
    f.name = f:CreateFontString(nil, "ARTWORK")
    f.name:SetPoint("TOPLEFT", 10, -9)
    f.level = f:CreateFontString(nil, "ARTWORK")
    f.level:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -4)
    f.fish = f:CreateFontString(nil, "ARTWORK")
    for _, fs in ipairs({ f.name, f.level, f.fish }) do
        fs:SetFont(STANDARD_TEXT_FONT, fs == f.fish and ZL.FISH_SIZE or ZL.FONT_SIZE, "OUTLINE")
        fs:SetShadowOffset(1, -1)
        fs:SetJustifyH("LEFT")
    end
    f.fish:SetTextColor(unpack(ZL.FISH_COLOR))
    f.name:SetTextColor(1, 1, 1)
    f.city = f:CreateFontString(nil, "ARTWORK")   -- (26.52.60: the city in this zone, last on the card)
    f.city:SetFont(STANDARD_TEXT_FONT, ZL.FISH_SIZE, "OUTLINE")
    f.city:SetShadowOffset(1, -1)
    f.city:SetJustifyH("LEFT")
    -- "Ctrl" after the fishing line, when there's a list to show.
    f.hint = f:CreateFontString(nil, "ARTWORK")
    f.hint:SetFont(STANDARD_TEXT_FONT, ZL.LIST_SIZE - 1, "OUTLINE")
    f.hint:SetShadowOffset(1, -1)
    f.hint:SetTextColor(0.5, 0.5, 0.5)
    f.hint:SetText("Ctrl")
    f.hint:SetPoint("BOTTOMLEFT", f.fish, "BOTTOMRIGHT", 6, 0)
    f.rows = {}
    f.few = f:CreateFontString(nil, "ARTWORK")
    f.few:SetFont(STANDARD_TEXT_FONT, ZL.LIST_SIZE, "OUTLINE")
    f.few:SetShadowOffset(1, -1)
    f.few:SetTextColor(0.6, 0.6, 0.6)
    f.few:SetText("few catches recorded")
    f:Hide()
    return f
end

local function row(f, i)
    local r = f.rows[i]
    if r then return r end
    r = { n = f:CreateFontString(nil, "ARTWORK"), p = f:CreateFontString(nil, "ARTWORK") }
    for _, fs in ipairs({ r.n, r.p }) do
        fs:SetFont(STANDARD_TEXT_FONT, ZL.LIST_SIZE, "OUTLINE")
        fs:SetShadowOffset(1, -1)
    end
    r.n:SetJustifyH("LEFT")
    r.n:SetTextColor(0.9, 0.9, 0.9)
    r.p:SetJustifyH("RIGHT")
    r.p:SetTextColor(unpack(ZL.FISH_COLOR))
    f.rows[i] = r
    return r
end

local shownFor
local function hideCard()
    if card then card:Hide(); card.zone = nil end
    shownFor = nil
end

-- Lay out the card's text for `c`, with the fish list under the fishing
-- line when it's open, and the zone's city last.
local function layout(c, zoneID)
    card.name:SetText(c.name)
    local below = card.name
    card.level:SetShown(c.level ~= nil)
    if c.level then
        card.level:SetText(c.level)
        card.level:SetTextColor(c.r, c.g, c.b)
        below = card.level
    end
    local w = math.max(card.name:GetStringWidth(), c.level and card.level:GetStringWidth() or 0)
    local h = 9 + card.name:GetStringHeight() + (c.level and 4 + card.level:GetStringHeight() or 0)
    card.fish:ClearAllPoints()
    card.fish:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -3)
    card.fish:SetShown(c.fish ~= nil)
    local list, few
    if c.fish then
        card.fish:SetText(c.fish)
        card.fish:SetTextColor(c.fishColor[1], c.fishColor[2], c.fishColor[3])
        below = card.fish
        list, few = ZL.FishList(zoneID)
    end
    local open = list ~= nil and ZL.FishOpen()
    -- The hint only while there's a list and it isn't showing.
    card.hint:SetShown(list ~= nil and not open)
    for _, r in ipairs(card.rows) do r.n:Hide(); r.p:Hide() end
    card.few:Hide()
    if c.fish then
        w = math.max(w, card.fish:GetStringWidth() + (list and 6 + card.hint:GetStringWidth() or 0))
        h = h + 3 + card.fish:GetStringHeight()
    end
    if open then
        local nameW, pctW = 0, 0
        for i, f in ipairs(list) do
            local r = row(card, i)
            r.n:SetText(f.name)
            r.p:SetText(f.pct .. "%")
            nameW = math.max(nameW, r.n:GetStringWidth())
            pctW = math.max(pctW, r.p:GetStringWidth())
        end
        local prev = card.fish
        for i = 1, #list do
            local r = card.rows[i]
            local gap = i == 1 and 5 or 2
            r.n:ClearAllPoints()
            r.n:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -gap)
            r.p:ClearAllPoints()
            r.p:SetPoint("TOPLEFT", r.n, "TOPLEFT", nameW + 12, 0)
            r.p:SetWidth(pctW + 2)
            r.n:Show(); r.p:Show()
            h = h + gap + r.n:GetStringHeight()
            prev = r.n
        end
        w = math.max(w, nameW + 12 + pctW + 2)
        if few then
            card.few:ClearAllPoints()
            card.few:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -4)
            card.few:Show()
            w = math.max(w, card.few:GetStringWidth())
            h = h + 4 + card.few:GetStringHeight()
            prev = card.few
        end
        below = prev
    end
    card.city:SetShown(c.city ~= nil)
    if c.city then
        card.city:SetText(c.city.text)
        card.city:SetTextColor(c.city.color[1], c.city.color[2], c.city.color[3])
        card.city:ClearAllPoints()
        card.city:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -4)
        w = math.max(w, card.city:GetStringWidth())
        h = h + 4 + card.city:GetStringHeight()
    end
    card:SetSize(math.ceil(w) + 20, math.ceil(h + 9))
end

-- (0.35.703) "Tooltip still on map": with the map a window, the card goes just under it (or over it,
-- where there's more room: Nav/MapTips.lua), off the zones you're looking at. A full-screen map has no
-- outside: there it keeps the map's top left corner, right of the round buttons (0.35.504).
-- (26.52.60) tip: a tooltip that's up. The card stays where the two don't lie over each other. A tooltip of
-- Flow's opens at the card's own spot under the map, so with `move` (you're pointing at what the card is
-- about) it goes to the map's other end there. Never onto another part of the map: that blocked too much.
-- map: the world map (tests pass their own frame). -> "below", "above" or "corner", "right" (the other end), or
-- nil: the tooltip is in the way.
function ZL.Place(f, map, tip, move)
    map = map or WorldMapFrame
    f:ClearAllPoints()
    local MT = ns.mapTips
    if MT and select(2, pcall(MT.Place, f, f, map)) == true then
        local side = MT.last
        if not (tip and ZL.Over(ZL.Rect(f), ZL.Rect(tip))) then return side end
        if not move then return nil end
        local point, rel, x, y = MT.Points(side)
        f:ClearAllPoints()
        f:SetPoint((point:gsub("LEFT", "RIGHT")), map, (rel:gsub("LEFT", "RIGHT")), x, y)
        return not ZL.Over(ZL.Rect(f), ZL.Rect(tip)) and "right" or nil
    end
    local MO = ns.mapOverlay
    f:SetPoint("TOPLEFT", map.ScrollContainer or map, "TOPLEFT", math.max(12, ((MO and MO.cornerRight) or 0) + 8), -12)
    if tip and ZL.Over(ZL.Rect(f), ZL.Rect(tip)) then return nil end
    return "corner"
end
-- Where a frame is on the screen: { left, right, bottom, top } in pixels, or nil when the game doesn't say.
function ZL.Rect(f)
    local ok, l, r, b, t, s = pcall(function() return f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop(), f:GetEffectiveScale() end)
    if not ok then return nil end
    local safe = ns.api.Safe
    l, r, b, t, s = safe(l), safe(r), safe(b), safe(t), safe(s)
    if not (l and r and b and t and s) then return nil end
    return { l * s, r * s, b * s, t * s }
end
-- Pure: do two of them lie over each other? One not known: yes (the tooltip wins, as it always did).
function ZL.Over(a, b)
    if not (a and b) then return true end
    return a[1] < b[2] and b[1] < a[2] and a[3] < b[4] and b[3] < a[4]
end

-- tip: the tooltip that's up, or nil; pointed: what the card is about is under the cursor.
local function showCard(zoneID, name, level, skill, tip, pointed)
    card = card or makeCard()
    local open = ZL.FishOpen()
    if card.zone ~= zoneID or card.open ~= open or card.forLevel ~= level or card.forSkill ~= skill then
        layout(ZL.Card(zoneID, name, level, nil, skill), zoneID)
        card.zone, card.open, card.forLevel, card.forSkill = zoneID, open, level, skill
    end
    shownFor = zoneID
    card:SetShown(ZL.Place(card, nil, tip, pointed) ~= nil)
end
-- (tests: the card laid out for a zone, as showCard does, without showing it.)
function ZL._Layout(c, zoneID)
    card = card or makeCard()
    layout(c, zoneID)
    card.zone = nil
    return card
end

-- The zone you're in (one Flow knows), or nil: from a sub-zone, cave or
-- town map up to its zone.
function ZL.PlayerZone(best, parentOf)
    parentOf = parentOf or function(id)
        local info = C_Map.GetMapInfo(id)
        return info and info.parentMapID
    end
    local id = best
    for _ = 1, 6 do
        if not id or id == 0 then return nil end
        if ZL.ZONES[id] then return id end
        id = parentOf(id)
    end
    return nil
end

function ZL.Here() return not (ns.db and ns.db.nav and ns.db.nav.mapZoneHere == false) end

-- What the game says of its maps, asked for here only (tests pass their own).
local GAME = {
    info = function(id) return C_Map.GetMapInfo(id) end,
    at = function(id, x, y) return C_Map.GetMapInfoAtPosition(id, x, y) end,
    world = function(id, x, y) return ns.nav:ToWorld(id, x, y) end,
    here = function() return C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") end,
}

-- A map's middle and half its height and width, in the world's yards: { cont, wx, wy, hx, hy }, or nil.
-- Kept: a map doesn't move. (keep: tests pass their own.)
local spans = {}
local function span(id, g, keep)
    keep = keep or spans
    local s = keep[id]
    if s then return s end
    local c0, ax, ay = g.world(id, 0, 0)
    local c1, bx, by = g.world(id, 1, 1)
    if not (ax and bx and c0 == c1) then return nil end
    s = { cont = c0, wx = (ax + bx) / 2, wy = (ay + by) / 2, hx = math.abs(bx - ax) / 2, hy = math.abs(by - ay) / 2 }
    keep[id] = s
    return s
end

-- The city at a spot of a map, by its place. A city's own map is a little larger than the city: the oval in it is
-- the city. On a continent that's a few pixels, so it reaches at least ZL.REACH of the map's width, but not into
-- a zone that isn't its own (named: the zone the game gives for the spot).
ZL.CITY_FILL = 0.9
ZL.REACH = 0.018
function ZL.CityAt(mapID, x, y, named, g, keep)
    g = g or GAME
    local map = span(mapID, g, keep)
    if not map then return nil end
    local _, wx, wy = g.world(mapID, x, y)
    if not wx then return nil end
    local least = 2 * math.max(map.hx, map.hy) * ZL.REACH
    local best, bestD
    for id, w in ns:Each("walledMap") do
        local c = ZL.ZONES[id] and span(id, g, keep)
        if c and c.cont == map.cont then
            local dx, dy = wx - c.wx, wy - c.wy
            local rx, ry = c.hx * ZL.CITY_FILL, c.hy * ZL.CITY_FILL
            local inside = (dx / rx) ^ 2 + (dy / ry) ^ 2 <= 1
            local d = dx * dx + dy * dy
            if not inside and d <= least * least then inside = named == nil or named == id or named == w.zone end
            if inside and (not best or d < bestD) then best, bestD = id, d end
        end
    end
    return best
end

local function typeOf(info)
    local T = Enum and Enum.UIMapType
    if not (info and T) then return nil end
    return info.mapType == T.Continent and "continent" or info.mapType == T.Zone and "zone" or nil
end

-- What's under a spot of the map being shown: a city by its place, on a continent's map or a zone's; else, on a
-- continent, the zone the game names. -> id, its name; or nil.
function ZL.Under(mapID, x, y, g, keep)
    g = g or GAME
    if not (mapID and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return nil end
    local kind = typeOf(g.info(mapID))
    if not kind or ns:Get("walledMap", mapID) then return nil end
    local at = kind == "continent" and g.at(mapID, x, y) or nil
    if at and at.mapID == mapID then at = nil end
    local city = ZL.CityAt(mapID, x, y, at and at.mapID, g, keep)
    if city then return city, (g.info(city) or {}).name end
    if at and ZL.ZONES[at.mapID] then return at.mapID, at.name end
    return nil
end

-- With nothing hovered: the zone you're in, on the continent map or its own.
local function yourZone(mapID, g)
    if not ZL.Here() then return nil end
    local here = ZL.PlayerZone(g.here())
    if not here then return nil end
    if mapID == here or typeOf(g.info(mapID)) == "continent" then return here, (g.info(here) or {}).name end
    return nil
end

-- What the card is about: under the cursor (x, y on the map; nil: not over it), else where you are.
-- -> id, name, true when it's what you point at; nil: no card.
function ZL.Want(mapID, x, y, g, keep)
    g = g or GAME
    if not (ZL.On() and mapID) then return nil end
    local id, name = ZL.Under(mapID, x, y, g, keep)
    if id then return id, name, true end
    id, name = yourZone(mapID, g)
    return id, name, false
end

-- Where the cursor is on the map (0-1), or nil: not over it.
local function cursor()
    local sc = WorldMapFrame.ScrollContainer
    if not (sc and sc.GetNormalizedCursorPosition and sc:IsMouseOver()) then return nil end
    return sc:GetNormalizedCursorPosition()
end

-- (Every frame while the map is open: the game is asked again only when the cursor or the map moved.)
local lastMap, lastX, lastY, lastID, lastName
function ZL.Tick()
    if not (ZL.On() and ns.mapButton.AllOn() and WorldMapFrame and WorldMapFrame:IsShown()) then hideCard() return end   -- (and the Flow button on the map on, 0.35.810)
    local mapID = WorldMapFrame:GetMapID()
    local x, y = cursor()
    local id, name, pointed
    if x and lastID and mapID == lastMap and x == lastX and y == lastY then
        id, name, pointed = lastID, lastName, true
    else
        id, name, pointed = ZL.Want(mapID, x, y)
        lastMap, lastX, lastY, lastID, lastName = mapID, x, y, pointed and id or nil, name
    end
    if not id then hideCard() return end
    showCard(id, name, UnitLevel("player") or 1, ZL.Skill(), GameTooltip:IsShown() and GameTooltip or nil, pointed)
end

-- The diagnostics (with "zone levels"): what the game names at each city's place, on its continent's map and on
-- its zone's, and what Flow makes of the same spot. Nobody has seen yet what this client answers there.
-- place(id, mapID): a city's middle on a map (0-1).
local function placeOn(id, mapID)
    local s = span(id, GAME)
    if not (s and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
    local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, s.cont, CreateVector2D(s.wx, s.wy), mapID)
    if ok and pos and pos.GetXY then return pos:GetXY() end
end
function ZL.CityLines(g, place, keep)
    g, place = g or GAME, place or placeOn
    local out = {}
    for id, w in ns:Each("walledMap") do
        if ZL.ZONES[id] then
            local bits = {}
            for _, m in ipairs({ (g.info(w.zone) or {}).parentMapID or 0, w.zone }) do
                local x, y = place(id, m)
                if x then
                    local ok, at = pcall(g.at, m, x, y)
                    bits[#bits + 1] = string.format("on map %d at %.1f, %.1f the game names %s, Flow's card %s", m, x * 100, y * 100,
                        ok and at and string.format("%s [%s]", tostring(at.name), tostring(at.mapID)) or "nothing",
                        tostring((ZL.Under(m, x, y, g, keep))))
                else
                    bits[#bits + 1] = string.format("on map %d: no place", m)
                end
            end
            out[#out + 1] = string.format("  city %s [%d] in %s: %s", ZL.ZONES[id][1], id, tostring((ZL.ZONES[w.zone] or {})[1]), table.concat(bits, "; "))
        end
    end
    table.sort(out)
    return out
end
ZL.Tick = ns.perf.Wrap("world map (zone info)", ZL.Tick)

function ZL.Set(on)
    ns.db.nav.mapZoneLevels = on and true or false
    if not on then hideCard() end
end

ns:OnLoad(function()
    local driver = CreateFrame("Frame")
    ns.perf.SetOnUpdate(driver, function()
        if WorldMapFrame and WorldMapFrame:IsShown() then pcall(ZL.Tick)
        elseif shownFor then hideCard() end
    end, function() return (shownFor or WorldMapFrame and WorldMapFrame:IsShown()) and 0 or 0.5 end)
end)

-- (0.35.810) Ticks in the Flow button's right-click menu on the world map (MapButton.lua).
ns:Register("mapLayer", "zones", {
    order = 40,
    label = "Zone info card", same = "Zone info when hovering the world map",
    tip = "The zone under the cursor on the continent map: its level range, the Fishing its waters need, and its city's. Point at a city, there or on its zone's map, for the city's own.",
    get = ZL.On,
    set = ZL.Set,
    refresh = function() if not ns.mapButton.AllOn() then hideCard() end end,
})
ns:Register("mapLayer", "zonesHere", {
    order = 41, under = "zones",
    label = "Your zone's card without hovering", same = "World map: your zone's info without hovering",
    tip = "With nothing hovered, the card shows the zone or city you're in, on the continent map and on its own.",
    get = ZL.Here,
    set = function(on) ns.db.nav.mapZoneHere = on and true or false; hideCard() end,
})

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Zone info when hovering the world map",
        tip = "On the continent map, the zone under the cursor: its name, level range (coloured against your level), the Fishing its waters "
            .. "need, and its city's. Point at a city, there or on its zone's map, for the city's own card. The Fishing line is green "
            .. "when nothing gets away at your skill, yellow when some does, red when you'd catch nothing. Hold Ctrl for the fish, and how often.",
        get = ZL.On, set = ZL.Set }
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "World map: your zone's info without hovering",
        tip = "With nothing hovered, the card shows the zone or city you're in, on the continent map "
            .. "and on its own map.",
        get = ZL.Here, set = function(on) ns.db.nav.mapZoneHere = on and true or false; hideCard() end }
end
