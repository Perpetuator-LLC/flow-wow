-------------------------------------------------------------------------------
-- Flow - Nav/DungeonMap.lua
-- Flow Dungeon Map: the game's own map of a dungeon, with its bosses (0.35.481).
--
-- "Did we ever get the dungeon maps working? How do I open them?" There were
-- none: Flow knew each dungeon's quests and its entrance, nothing of the
-- inside. This is a window of Flow's own that draws what the game has for a
-- dungeon:
--   * the map's picture, from the game's map art (the same tiles the world
--     map draws), each floor on a button;
--   * the bosses the game's dungeon journal places on that floor, as skulls
--     (point at one for its name), and listed under the map;
--   * you, when the game says where you are in there.
-- /flow dungeonmap opens it for the dungeon you're in, else the run on your
-- route; /flow dungeonmap <name> for any other. A dungeon's menu has it too.
--
-- (26.52.74) One window with Flow Dungeon Quests: "There's the quest part, there's the map part, and it'd be nice if
-- these things were kind of integrated." The dungeons are listed at the left (it folds away), the picture stands in the
-- middle, and the right side is a tab: the picked dungeon's quests (DungeonWindow.lua) or its bosses and their drops
-- (DungeonBosses.lua). One pick (DM:Open) changes all of it. A dungeon in wings opens on the wing you're in or that
-- comes next (DungeonWings.lua); pointing at a boss or quest turns the picture to its floor (DungeonPoint.lua)
-- and circles the spot (DungeonSpots.lua).
--
-- Flow only READS the game's map data (C_Map.GetMapInfo, GetMapArtLayers,
-- GetMapArtLayerTextures, GetMapGroupMembersInfo; C_EncounterJournal
-- .GetEncountersOnMap). It never opens or turns the game's world map: that
-- taints it.
--
-- What this client really has is not known from outside the game: whether a
-- dungeon has map art at all, whether the journal places bosses, whether a
-- position is given inside. So every answer is kept (ns.db.dungeonMaps, by
-- dungeon name) and printed with the diagnostics, and the window says in
-- words what the game didn't give instead of showing an empty box.
-------------------------------------------------------------------------------

local _, ns = ...
local DM = {}
ns.dungeonMap = DM

DM.MAX_W, DM.MAX_H = 600, 400     -- the picture fits in this
DM.SCAN_TO = 3000                 -- map numbers looked through for a dungeon's name
DM.DUNGEON = 4                    -- the game's map kind for a dungeon (Enum.UIMapType.Dungeon)
DM.PIN = 22
DM.FLOORS = 21                    -- floor buttons (0.35.818: was 8; Karazhan's picture has 17 floors)
DM.FLOOR_W, DM.FLOOR_GAP = 130, 2 -- a floor button's width at most (26.52.74: a name such as "Zaetar's Grave"), and the gap between two

-- Pure: (0.35.818) the floor buttons' width and whether they say just the number, so `n` of them
-- fit in one row of `room`: "Floor 1" at 72 wide, "12" when there are too many for that.
function DM.FloorLayout(n, room)
    room = room or DM.MAX_W
    if (n or 0) < 1 then return DM.FLOOR_W, false end
    local w = math.min(DM.FLOOR_W, math.floor((room - (n - 1) * DM.FLOOR_GAP) / n))
    return w, w < 60
end
DM.SIDE_W = 470                   -- the right side: the quests, or the boss list (0.35.874: wider, for its tables)
DM.LIST_W = 240                   -- the dungeons at the left (DungeonWindow.lua)
DM.SIDE_X = DM.MAX_W + 20         -- where the right side starts, from the picture's left edge
DM.FLOOR_Y, DM.CANVAS_Y = 72, 96  -- how far down the floor buttons and the picture are
DM.BASE_H = DM.MAX_H + 124
-- Pure: how the window fits a screen: is the dungeon list open, how wide the window is, and its scale. want: your own
-- choice (nil: open where there's room for it). A screen too small even without the list gets a smaller window.
function DM.Layout(screenW, screenH, want)
    local base = DM.SIDE_X + DM.SIDE_W
    local list = want
    if list == nil then list = screenW >= base + DM.LIST_W + 20 end
    local w = base + (list and DM.LIST_W or 0)
    return list, w, math.max(0.5, math.min(1, (screenW - 10) / w, (screenH - 10) / DM.BASE_H))
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- How many tiles across and down a picture is.
function DM.Grid(layerW, layerH, tileW, tileH)
    if not (layerW and layerH and tileW and tileH) or tileW <= 0 or tileH <= 0 then return 0, 0 end
    return math.ceil(layerW / tileW), math.ceil(layerH / tileH)
end

-- How much to shrink (or grow) the picture so it fits.
function DM.Fit(layerW, layerH, maxW, maxH)
    if not (layerW and layerH) or layerW <= 0 or layerH <= 0 then return 1 end
    return math.min((maxW or DM.MAX_W) / layerW, (maxH or DM.MAX_H) / layerH)
end

-- Where tile i (1 = top left, row by row) goes: x, y from the top left, and its size.
function DM.TilePlace(i, cols, tileW, tileH, scale)
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    return col * tileW * scale, row * tileH * scale, tileW * scale, tileH * scale
end

-- A spot on the map (0..1 each way, from the top left) on the picture.
function DM.Spot(x, y, w, h)
    return (tonumber(x) or 0) * w, (tonumber(y) or 0) * h
end

local plain = ns.dungeons.Plain
-- The maps the game has for a dungeon's name: { mapID }, the lowest first.
--   infoOf(id) -> { name, mapType } or nil
function DM.FindByName(name, infoOf, upTo, kind)
    local want, out = plain(name), {}
    if want == "" then return out end
    for id = 1, upTo or DM.SCAN_TO do
        local ok, info = pcall(infoOf, id)
        if ok and type(info) == "table" and info.mapType == (kind or DM.DUNGEON) and plain(info.name) == want then out[#out + 1] = id end
    end
    return out
end

-- A position the game hands back, either way it comes (an object with
-- GetXY, or a plain table on WoW: Forever) -> x, y or nil.
function DM.XY(p)
    if type(p) ~= "table" then return nil end
    if type(p.GetXY) == "function" then
        local ok, x, y = pcall(p.GetXY, p)
        if ok and type(x) == "number" and type(y) == "number" then return x, y end
        return nil
    end
    if type(p.x) == "number" and type(p.y) == "number" then return p.x, p.y end
    return nil
end

-- Everything the game has for one map. api: the game's readers (DM.api), each
-- may be missing. -> { map, name, kind, w, h, tileW, tileH, textures = { fileID },
--   floors = { { map, name } }, bosses = { { id, name, x, y } }, hasJournal }
function DM.Read(map, api)
    api = api or DM.api
    local out = { map = map, textures = {}, floors = {}, bosses = {}, hasJournal = api.encounters ~= nil }
    if not map then return out end
    local function try(fn, ...)
        if not fn then return nil end
        local ok, a, b = pcall(fn, ...)
        if ok then return a, b end
        return nil
    end
    local info = try(api.info, map)
    if type(info) == "table" then out.name, out.kind = info.name, info.mapType end
    local layers = try(api.layers, map)
    local layer = type(layers) == "table" and layers[1] or nil
    if type(layer) == "table" then
        out.w, out.h, out.tileW, out.tileH = layer.layerWidth, layer.layerHeight, layer.tileWidth, layer.tileHeight
    end
    local tex = try(api.textures, map, 1)
    if type(tex) == "table" then for i, id in ipairs(tex) do out.textures[i] = id end end
    local group = try(api.group, map)
    local members = group and try(api.members, group) or nil
    for _, m in ipairs(type(members) == "table" and members or {}) do
        if type(m) == "table" and m.mapID then out.floors[#out.floors + 1] = { map = m.mapID, name = m.name } end
    end
    table.sort(out.floors, function(a, b) return a.map < b.map end)
    local list = try(api.encounters, map)
    for _, e in ipairs(type(list) == "table" and list or {}) do
        if type(e) == "table" and e.encounterID then
            local name = try(api.encounterName, e.encounterID)
            out.bosses[#out.bosses + 1] = { id = e.encounterID, name = type(name) == "string" and name or nil, x = e.mapX, y = e.mapY }
        end
    end
    return out
end

-- (0.35.803) A dungeon on your route, in the diagnostics: what Flow Dungeon Map would draw of it.
-- artFor(name) stands in for ns.dungeonArt.ArtFor in tests.
function DM.RunLine(run, artFor)
    local id = DM.MapFor(run)
    local m = id and DM.Read(id) or nil
    if m then return string.format("%s: map %d, %d tile(s), %d floor(s), %d boss(es)", run, id, #m.textures, #m.floors, #m.bosses) end
    local a = artFor and artFor(run)
    if DM.HasArt(a) then
        return string.format("%s: no game map; the game's picture file %s, %d floor(s)", run, tostring(a.textures[1]), math.max(1, #a.floors))
    end
    -- (0.35.818) And the names tried, so a missing picture says what Flow looked for.
    local bases = ns.dungeonArt and ns.dungeonArt.Bases and ns.dungeonArt.Bases(run) or {}
    return run .. ": no game map and no picture file found by its name"
        .. (#bases > 0 and (" (tried Interface\\WorldMap\\ " .. table.concat(bases, ", ") .. ")") or "")
end

-- Can the picture be drawn?
function DM.HasArt(m)
    return type(m) == "table" and (m.w or 0) > 0 and (m.h or 0) > 0 and (m.tileW or 0) > 0 and (m.tileH or 0) > 0 and #(m.textures or {}) > 0
end

-- The words under the title. name: the dungeon asked for; m: DM.Read's (nil:
-- no map found); inside: you're in it; pos: the game gave a position.
function DM.Note(name, m, inside, pos)
    if not name then return "You're not in a dungeon and none is on your route. /flow dungeonmap <name> shows one." end
    -- (0.35.793) A picture from the game's own files (DungeonArt.lua): no bosses or position come with it.
    if type(m) == "table" and m.art then
        -- (0.35.819) The bosses are listed at the right (DungeonBosses.lua): the game says where none stands.
        -- (26.53.47) Where they stand: DungeonSpots.lua, for the pictures it has spots for.
        if ns.dungeonSpots.On(m.base) then
            return "The game's own picture. The numbered skulls are this floor's bosses, as in \"Bosses and loot\": point at one there for its circle."
        end
        return "The game's own picture, from its files. Bosses are listed at the right: point at one for its floor."
    end
    if not (m and m.map) then
        -- (0.35.638) Asked of every map the game has: WoW: Forever has no dungeon maps at all, so
        -- "walk in once" promised what can't happen (it doesn't say where you are inside, either).
        local okG, list = pcall(DM.GameDungeons)
        if okG and type(list) == "table" and #list == 0 then
            return string.format("This game has no dungeon maps at all (Flow asked every one of its maps), so there's no picture of %s to show. Flow draws one from where you walk inside, if the game says where you are there.", name)
        end
        return string.format("The game has no map of %s that Flow can find. Walk in once: Flow learns its map from where you stand.", name)
    end
    if not DM.HasArt(m) then
        return string.format("The game knows %s as a place (map %d) but gives no picture of it.", name, m.map)
    end
    local parts = {}
    local n = #(m.bosses or {})
    if n > 0 then
        parts[#parts + 1] = string.format("%d boss%s on this floor (the skulls).", n, n == 1 and "" or "es")
    elseif m.hasJournal then
        parts[#parts + 1] = "The game places no boss on this floor."
    else
        parts[#parts + 1] = "This game has no dungeon journal, so no bosses are marked."
    end
    if inside then
        parts[#parts + 1] = pos and "The gold mark is you." or "The game doesn't say where you are in here, so you aren't marked."
    end
    return table.concat(parts, " ")
end

-- The bosses, in words: "Bosses: Oggleflint, Taragaman the Hungerer".
function DM.BossLine(bosses)
    local names = {}
    for i, b in ipairs(bosses or {}) do names[#names + 1] = b.name or ("boss " .. i) end
    if #names == 0 then return "" end
    return "Bosses: " .. table.concat(names, ", ")
end

-- Which dungeon to show: the one asked for, else the one you're in, else the
-- first run on your route.
function DM.Pick(asked, inside, runs)
    if asked and asked ~= "" then return asked end
    if inside then return inside end
    return runs and runs[1] or nil
end

-- What was learned about a dungeon, as one line for the diagnostics.
function DM.FactLine(name, f)
    return string.format("%s: map %s, %s tile(s), %s floor(s), %s boss(es) placed, position %s", tostring(name), tostring(f.map), tostring(f.tiles or 0),
        tostring(f.floors or 0), tostring(f.bosses or 0), f.pos == nil and "not asked" or (f.pos and "given" or "not given"))
end

-------------------------------------------------------------------------------
-- The game's readers (reading only: nothing here opens or turns a map)
-------------------------------------------------------------------------------
DM.api = {
    info = C_Map and C_Map.GetMapInfo,
    layers = C_Map and C_Map.GetMapArtLayers,
    textures = C_Map and C_Map.GetMapArtLayerTextures,
    group = C_Map and C_Map.GetMapGroupID,
    members = C_Map and C_Map.GetMapGroupMembersInfo,
    encounters = C_EncounterJournal and C_EncounterJournal.GetEncountersOnMap,
    encounterName = EJ_GetEncounterInfo and function(id) return (EJ_GetEncounterInfo(id)) end or nil,
}

-- The dungeon you're in: its name and the map the game has you on.
function DM.Inside()
    local inside, kind = ns.inside.Where()
    if not (inside and (kind == "party" or kind == "raid")) then return nil end
    local name, map = (ns.inside.Info())
    if ns.inside.stand then return name, ns.inside.stand.map end   -- (a self-test's dungeon: not the map you're really on)
    if C_Map and C_Map.GetBestMapForUnit then
        local okM, m = pcall(C_Map.GetBestMapForUnit, "player")
        map = okM and m or nil
    end
    return name, map
end

-- Where you are on a map: x, y (0..1) or nil.
function DM.PlayerOn(map)
    if not (map and C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, p = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok then return nil end
    return DM.XY(p)
end

local function facts() ns.db.dungeonMaps = ns.db.dungeonMaps or {}; return ns.db.dungeonMaps end

-- Keeps what the game said about the dungeon you're in.
function DM.Learn()
    local name, map = DM.Inside()
    if not name then return nil end
    local m = DM.Read(map)
    local x = map and DM.PlayerOn(map) or nil
    local f = { map = map, tiles = #m.textures, floors = #m.floors, bosses = #m.bosses, pos = x ~= nil, journal = m.hasJournal }
    local was = facts()[name]
    facts()[name] = f
    if not (was and was.map == f.map and was.tiles == f.tiles) then ns:Log("dungeon", "map: " .. DM.FactLine(name, f)) end
    return name, f
end

local byName = {}
-- The map for a dungeon's name: where you stand (inside it), what was learned
-- there, else looked up by name among the game's maps.
function DM.MapFor(name)
    if not name then return nil end
    local inName, inMap = DM.Inside()
    if inName == name and inMap then return inMap end
    local f = facts()[name]
    if f and f.map then return f.map end
    if byName[name] == nil then
        -- (0.35.633: from the one scan of the game's dungeon maps, not a scan per name)
        local want, best = plain(name), nil
        for _, m in ipairs(DM.GameDungeons and DM.GameDungeons() or {}) do
            if plain(m.name) == want and (not best or (m.kind == 4 and best.kind ~= 4)) then best = m end
        end
        byName[name] = best and best.id or false
    end
    return byName[name] or nil
end

-- The dungeons on your route, by name: the one it's about now first (DungeonNow.lua's rule, 26.52.73).
function DM.RunNames()
    local out = {}
    for _, run in ipairs(ns.dungeonNow.Runs()) do out[#out + 1] = run.name end
    return out
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local frame

-- Which way the right side is turned: "quests" or "bosses".
function DM:SetTab(tab)
    local f = frame
    if not f then return end
    f.tab = tab
    f.questPanel:SetShown(tab == "quests")
    f.bossScroll:SetShown(tab == "bosses")
    for _, b in ipairs({ f.bossSpec or false, f.bossUpOnly or false }) do if b then b:SetShown(tab == "bosses") end end
    for key, b in pairs({ quests = f.questsButton, bosses = f.mapButton }) do
        if key == tab then b:LockHighlight() else b:UnlockHighlight() end
    end
end
-- The dungeon list open or folded, and the window as wide as that needs, smaller on a small screen.
function DM:FitScreen()
    local f = frame
    if not f then return end
    local list, w, scale = DM.Layout(UIParent:GetWidth(), UIParent:GetHeight(), ns.db.nav.dungeonList)
    f.left:SetShown(list)
    f.mid:SetPoint("TOPLEFT", f, "TOPLEFT", list and DM.LIST_W or 0, 0)
    f:SetWidth(w)
    f:SetScale(scale)
    f.listButton:SetText(list and "Hide the list" or "Show the list")
    f.pick:SetShown(not list)
end

local function build()
    local f = CreateFrame("Frame", "FlowDungeonMap", UIParent)
    f:SetSize(DM.SIDE_X + DM.SIDE_W, DM.BASE_H)
    f:SetPoint("CENTER", 0, 20)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Dungeon Map", "Interface\\Icons\\INV_Misc_Map_01")
    f:EnableMouse(true)
    ns.db.nav = ns.db.nav or {}
    local p = ns.db.nav.dungeonMapPoint
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.nav end, "dungeonMapPoint"), true)
    tinsert(UISpecialFrames, "FlowDungeonMap")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.closeButton = close

    -- The three parts: the dungeons (f.left), the picture and the right side (in f.mid, which moves over when the list
    -- folds), the quests or the bosses.
    f.left = CreateFrame("Frame", nil, f)
    f.left:SetPoint("TOPLEFT"); f.left:SetPoint("BOTTOMLEFT")
    f.left:SetWidth(DM.LIST_W)
    f.mid = CreateFrame("Frame", nil, f)
    f.mid:SetPoint("TOPLEFT"); f.mid:SetPoint("BOTTOMRIGHT")
    f.questPanel = CreateFrame("Frame", nil, f.mid)
    f.questPanel:SetPoint("TOPLEFT", DM.SIDE_X, -50)
    f.questPanel:SetPoint("BOTTOMRIGHT")

    f.name = f.mid:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.name:SetPoint("TOPLEFT", 10, -30)
    f.name:SetWidth(DM.MAX_W - 212)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.note = f.mid:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 10, -46)
    f.note:SetWidth(DM.MAX_W)
    f.note:SetJustifyH("LEFT")
    if f.note.SetMaxLines then f.note:SetMaxLines(2) end

    -- (0.35.494: "I'm not in a dungeon, it just opens the UI, but it says no
    -- dungeon. It should let me have a menu of all the dungeons so I can pick
    -- the one I want to look at.")
    -- (26.52.74: only while the list at the left is folded away.)
    f.listButton = ns.theme.PanelButton(f.mid, "Hide the list", 96, 20)
    f.listButton:SetPoint("TOPRIGHT", f.mid, "TOPLEFT", DM.MAX_W + 10, -26)
    f.listButton:SetScript("OnClick", function()
        ns.db.nav.dungeonList = not f.left:IsShown()
        DM:FitScreen()
    end)
    ns.TipOnHover(f.listButton, function() return { "The dungeons at the left", "Folds the list away, or opens it again. The window takes less room without it." } end)
    f.pick = ns.theme.PanelButton(f.mid, "Dungeons...", 96, 20)
    f.pick:SetPoint("RIGHT", f.listButton, "LEFT", -6, 0)
    f.pick:SetScript("OnClick", function() DM:OpenPicker() end)

    -- The right side's two tabs.
    f.questsButton = ns.theme.PanelButton(f.mid, "Quests", 150, 22)
    f.questsButton:SetPoint("TOPLEFT", DM.SIDE_X, -26)
    f.questsButton:SetScript("OnClick", function() DM:SetTab("quests") end)
    ns.TipOnHover(f.questsButton, function() return { "Flow Dungeon Quests", "Every quest Flow knows for this dungeon: what you have, what to pick up before you go, what starts inside." } end)
    f.mapButton = ns.theme.PanelButton(f.mid, "Bosses and loot", 150, 22)
    f.mapButton:SetPoint("LEFT", f.questsButton, "RIGHT", 4, 0)
    f.mapButton:SetScript("OnClick", function() DM:SetTab("bosses") end)
    ns.TipOnHover(f.mapButton, function() return { "Bosses and loot", "This dungeon's bosses, what to know about each and what it drops for you." } end)

    -- The floors: one button each, the one shown lit.
    f.floors = {}
    for i = 1, DM.FLOORS do
        local b = CreateFrame("Button", nil, f.mid, "UIPanelButtonTemplate")
        b:SetSize(DM.FLOOR_W, 20)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * (DM.FLOOR_W + DM.FLOOR_GAP), -DM.FLOOR_Y)
        b:SetScript("OnClick", function(self)
            if self.map then DM:ShowMap(f.dungeon, self.map) end
        end)
        -- (0.35.818) A button too narrow for its name says only the number: the name on hover.
        b:SetScript("OnEnter", function(self)
            if not self.tipName then return end
            ns.Tip(self)
            GameTooltip:SetText(self.tipName, 1, 0.82, 0.25)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        f.floors[i] = b
    end

    f.canvas = CreateFrame("Frame", nil, f.mid)
    f.canvas:SetPoint("TOP", f.mid, "TOPLEFT", 10 + DM.MAX_W / 2, -DM.CANVAS_Y)   -- (centred left of the right side)
    f.canvas:SetSize(DM.MAX_W, DM.MAX_H)
    -- (0.35.819) The bosses and what each drops, in a list at the right (DungeonBosses.lua).
    f.bossScroll = CreateFrame("ScrollFrame", nil, f.mid, "UIPanelScrollFrameTemplate")
    f.bossScroll:SetPoint("TOPLEFT", f.mid, "TOPLEFT", DM.SIDE_X, -80)   -- (0.35.874: under the "For:" bar)
    f.bossScroll:SetPoint("BOTTOMRIGHT", f.mid, "BOTTOMRIGHT", -30, 8)
    f.bossList = CreateFrame("Frame", nil, f.bossScroll)
    f.bossList:SetSize(DM.SIDE_W - 30, 1)
    f.bossScroll:SetScrollChild(f.bossList)
    if f.canvas.SetClipsChildren then f.canvas:SetClipsChildren(true) end
    f.instead = f.canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- (no picture: DM.InsteadText)
    f.instead:SetPoint("TOPLEFT", 20, -40)
    f.instead:SetWidth(DM.MAX_W - 40)
    f.instead:SetJustifyH("LEFT")
    f.instead:SetSpacing(3)
    f.tiles, f.pins = {}, {}
    f.me = f.canvas:CreateTexture(nil, "OVERLAY")
    f.me:SetSize(10, 10)
    f.me:SetColorTexture(1, 0.82, 0.1, 1)
    f.me:Hide()
    f.bosses = f.mid:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.bosses:SetPoint("BOTTOMLEFT", 10, 8)
    f.bosses:SetPoint("BOTTOMRIGHT", f.mid, "BOTTOMLEFT", DM.MAX_W + 10, 8)
    f.bosses:SetJustifyH("LEFT")
    if ns.dungeonWindow then ns.dungeonWindow.Attach(f) end   -- (the list at the left, the quests at the right)

    -- You, a few times a second while it's open.
    local acc = 0
    ns.perf.SetOnUpdate(f, function(_, dt)
        acc = acc + dt
        if acc < 0.25 then return end
        acc = 0
        pcall(DM.PlaceMe)
    end)
    f:Hide()
    return f
end

local function pin(f, i)
    local b = f.pins[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.canvas)
    b:SetSize(DM.PIN, DM.PIN)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    b:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.boss or "Boss")
        GameTooltip:Show()
        ns.dungeonPoint.OnMark({ kind = "boss", name = self.boss })
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide(); ns.dungeonPoint.OffMark() end)
    f.pins[i] = b
    return b
end

DM._Pin = pin   -- (DungeonWalk.lua: the marks on Flow's own picture)

-- The gold mark: where the game says you are on the map that's shown.
function DM.PlaceMe()
    local f = frame
    -- (Flow's own picture, drawn from where you walked: DungeonWalk.lua.)
    if f and f:IsShown() and f.walk and DM.PlaceMeWalked then return DM.PlaceMeWalked(f) end
    if not (f and f:IsShown() and f.shown and f.drawW) then return end
    local _, inMap = DM.Inside()
    local x, y
    if inMap and inMap == f.shown then x, y = DM.PlayerOn(inMap) end
    if not x then f.me:Hide() return end
    local px, py = DM.Spot(x, y, f.drawW, f.drawH)
    f.me:ClearAllPoints()
    f.me:SetPoint("CENTER", f.canvas, "TOPLEFT", px, -py)
    f.me:Show()
end

-- What to draw for a dungeon: the game's map (a number), else (0.35.793) its picture from the
-- game's own files ("art:<floor>" for a floor of it, DungeonArt.lua). art(name, floor) stands in
-- for ns.dungeonArt.ArtFor in tests.
function DM.MapOrArt(name, map, art)
    art = art or (ns.dungeonArt and ns.dungeonArt.ArtFor)
    if type(map) == "string" then
        local fl = tonumber(map:match("^art:(%d+)$"))
        return art and name and art(name, fl) or nil
    end
    local m = map and DM.Read(map) or nil
    if not DM.HasArt(m) and name and art then
        local a = art(name)
        if DM.HasArt(a) then return a end
    end
    return m
end

-- The picture of one floor, and its button lit: all that changes when pointing at a row turns the map.
local function drawPicture(f, m, map)
    f.shown, f.base = map, m and m.base or nil   -- (base: whose spots these are, DungeonSpots.lua)
    for _, t in ipairs(f.tiles) do t:Hide() end
    for _, b in ipairs(f.pins) do b:Hide() end
    f.me:Hide()
    f.drawW, f.drawH = nil, nil
    for _, b in ipairs(f.floors) do
        if b.map ~= nil and b.map == map then b:LockHighlight() else b:UnlockHighlight() end
    end
    if DM.HasArt(m) then
        local cols = DM.Grid(m.w, m.h, m.tileW, m.tileH)
        local scale = DM.Fit(m.w, m.h, DM.MAX_W, DM.MAX_H)
        f.drawW, f.drawH = m.w * scale, m.h * scale
        f.canvas:SetSize(f.drawW, f.drawH)
        for i, id in ipairs(m.textures) do
            local t = f.tiles[i]
            if not t then t = f.canvas:CreateTexture(nil, "BACKGROUND"); f.tiles[i] = t end
            local x, y, w, h = DM.TilePlace(i, cols, m.tileW, m.tileH, scale)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", x, -y)
            t:SetSize(w, h)
            t:SetTexture(id)
            t:Show()
        end
        for i, b in ipairs(m.bosses) do
            local p = pin(f, i)
            local x, y = DM.Spot(b.x, b.y, f.drawW, f.drawH)
            p:ClearAllPoints()
            p:SetPoint("CENTER", f.canvas, "TOPLEFT", x, -y)
            p.boss = b.name
            p:Show()
        end
    end
    ns.dungeonSpots.Redraw(f)
end

-- (26.52.74) Another floor of the picture shown, the rest of the window as it is ("art:<floor>" only). DM.TurnBack: the
-- floor it was on. -> did it turn?
function DM.Turn(map)
    local f = frame
    if not (f and f:IsShown() and type(map) == "string") or f.shown == map then return false end
    local m = DM.MapOrArt(f.dungeon, map)
    if not DM.HasArt(m) then return false end
    drawPicture(f, m, map)
    return true
end
function DM.TurnBack() return DM.Turn(frame and frame.kept) end

-- Draws one map of a dungeon (a floor). name: a dungeon's or a wing's; map: a floor of it, or nil for the one to start
-- on (the wing named, else the one you're in or that comes next on your route).
function DM:ShowMap(name, map)
    frame = frame or build()
    local f, DG = frame, ns.dungeonWings
    if not f:IsShown() then DM:FitScreen(); DM:SetTab("bosses") end
    local okS, base, key, wing = pcall(DG.Split, name)
    if not okS then ns:Log("dungeon", "wings: " .. tostring(base)) base = nil end
    if base then
        name = base
        if type(map) == "string" then wing = DG.WingOfFloor(key, tonumber(map:match("(%d+)$"))) or wing
        else wing = wing or DG.WingHere(key) end
    end
    local m = DM.MapOrArt(name, map)
    if m and m.art and type(map) ~= "string" then
        map = m.floors[1] and m.floors[1].map or "art"
        local fl = base and DG.FloorFor(key, { wing })
        for _, x in ipairs(m.floors) do if fl and x.map == "art:" .. fl then map = x.map end end
        m = DM.MapOrArt(name, map)
        wing = wing or (base and DG.WingOfFloor(key, tonumber(map:match("(%d+)$"))))
    end
    local inName, inMap = DM.Inside()
    local inside = inName ~= nil and inName == name
    local posX = (inside and inMap) and DM.PlayerOn(inMap) or nil
    f.dungeon, f.key, f.wing, f.kept = name, key, base and wing or nil, map
    f.nFloors = m and math.max(1, #m.floors) or 0
    f.name:SetText(name and (name .. (f.wing and (": " .. f.wing) or (m and m.name and m.name ~= name) and (": " .. m.name) or "")) or "No dungeon")
    f.note:SetText(name and DM.Note(name, m, inside, posX ~= nil) or DM.PICK_NOTE)
    for _, d in ipairs(f.dots or {}) do d:Hide() end
    f.walk = nil
    ns.dungeonPoint.Clear(f)
    drawPicture(f, DM.HasArt(m) and m or nil, map)
    -- (0.35.692) No picture from the game: Flow's plan of it (DungeonPlan.lua), bosses in order and your
    -- quests inside, with the guide under it.
    local planned, guide = false, nil
    if name and not DM.HasArt(m) and DM.DrawPlan then
        local okP, drew, lines = pcall(DM.DrawPlan, f, name)
        if okP then planned, guide = drew, lines end
        if okP and drew then
            f.note:SetText("Flow's plan of " .. name .. ": the game has no map of it. Skulls are the bosses in the order you meet them; gold marks, what your quests need; !, who gives a quest inside.")
        end
    elseif f.planMarks then
        for _, b in ipairs(f.planMarks) do b:Hide() end
    end
    -- (0.35.498) No picture from the game: Flow's own, from where you've walked in it.
    local drew = planned
    -- (26.52.73: once there's enough of it to be a picture. One square, from the one time in 7,027 looks the game said
    -- where they were, was "empty and just shows like wetlands".)
    local walkedHere = DM.Trails and name and DM.Trails()[name]
    for _, d in ipairs(f.dots or {}) do d:Hide() end
    if name and not planned and not DM.HasArt(m) and DM.DrawWalked and (walkedHere and walkedHere.n or 0) >= DM.WALK_MIN then
        local okW, n
        okW, drew, n = pcall(DM.DrawWalked, f, name)
        drew = okW and drew
        if drew then f.note:SetText(DM.WalkNote(name, n, walkedHere.tries, walkedHere.said)) end
    end
    -- (26.52.73) Nothing to draw at all: the dungeon's quests stand where the picture would, never an empty window.
    local none = name and not drew and not DM.HasArt(m)
    if none then
        f.canvas:SetSize(DM.MAX_W, DM.MAX_H)
        f.note:SetText(DM.NO_PICTURE .. " " .. DM.WalkHint(walkedHere and walkedHere.tries, walkedHere and walkedHere.said))
    end
    f.instead:SetText(none and DM.InsteadText(name, DM.QuestsHere(name), nil, DM.KnownHere(name)) or "")
    f.bosses:SetText((guide and #guide > 0 and table.concat(guide, "\n")) or (m and DM.BossLine(m.bosses)) or "")
    -- (The guide can run to several lines: the window grows to hold them.)
    f:SetHeight(DM.BASE_H + math.max(0, (f.bosses:GetStringHeight() or 0) - 14))
    -- The floors (when there's more than one).
    local floors = m and m.floors or {}
    local bw, short = DM.FloorLayout(#floors)
    for i, b in ipairs(f.floors) do
        local fl = #floors > 1 and floors[i] or nil
        b.map = fl and fl.map or nil
        b:SetShown(fl ~= nil)
        if fl then
            b:SetWidth(bw)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 10 + (i - 1) * (bw + DM.FLOOR_GAP), -DM.FLOOR_Y)
            local label = fl.name and fl.name ~= "" and fl.name or ("Floor " .. i)
            b:SetText(short and (label:match("(%d+)$") or tostring(i)) or label)
            b.tipName = (short or #label * 6 + 20 > bw) and label or nil
            if fl.map == map then b:LockHighlight() else b:UnlockHighlight() end
        end
    end
    -- (0.35.928) Which quest it's on, picked before the boss list draws (it lights that quest's boss).
    if DM.PickFocus then pcall(DM.PickFocus, name) end
    -- (0.35.819) The bosses and their drops, at the right (DungeonBosses.lua).
    if DM.DrawBosses then
        local okB, err = pcall(DM.DrawBosses, f, name)
        if not okB then ns:Log("dungeon", "bosses: " .. tostring(err)) end
    end
    -- (0.35.928) Your next quest here, its marks and its boss lit (DungeonFocus.lua).
    if DM.DrawFocus then
        local okF, err = pcall(DM.DrawFocus, f, name)
        if not okF then ns:Log("dungeon", "focus: " .. tostring(err)) end
    end
    pcall(ns.dungeonPoint.ScrollToWing, f)
    -- (26.52.74) The list at the left and the quests on the same dungeon.
    if ns.dungeonWindow then
        local okQ, err = pcall(ns.dungeonWindow.Follow, name)
        if not okQ then ns:Log("dungeon", "quests: " .. tostring(err)) end
    end
    -- (Shown, or brought forward when it's open and refilled from another window: Windows.lua.)
    if f:IsShown() then ns.windows.Refilled(f) else f:Show() end
    pcall(DM.PlaceMe)
end

-- What stands where the picture would be, in a dungeon with none (26.52.73). "When I click on flow dungeon map, it's
-- empty and just shows like wetlands. I don't know why."
DM.NO_PICTURE = "The game has no picture of this dungeon. Its bosses are at the right, where Flow knows them."
DM.INSTEAD_MAX = 16
DM.INSTEAD_BOSSES = 12
DM.WALK_MIN = 25   -- squares you've walked before they're drawn as a picture
-- Pure: rows: DungeonQuests.lua's DQ.Rows ({ name, level, kind }), or nil (not read yet); icon(kind) -> its picture;
-- known: DM.KnownHere's { levels, where, bosses }, what else Flow can say of it (nil: nothing).
function DM.InsteadText(name, rows, icon, known)
    icon, known = icon or ns.dungeonQuests.Icon, known or {}
    local out = { "|cffffd200" .. tostring(name) .. "|r", "The game has no picture of this dungeon, so there's no map to show." }
    local bosses = known.bosses or {}
    if known.levels or known.where or #bosses > 0 then out[#out + 1] = "What Flow knows of it:" end
    out[#out + 1] = ""
    if known.levels then out[#out + 1] = "Level: " .. known.levels end
    if known.where then out[#out + 1] = "Entrance: " .. known.where end
    if #bosses > 0 then
        local n = math.min(#bosses, DM.INSTEAD_BOSSES)
        out[#out + 1] = "Bosses: " .. table.concat(bosses, ", ", 1, n) .. (#bosses > n and string.format(" and %d more", #bosses - n) or "")
    end
    if not rows then
        out[#out + 1] = "|cff888888Its quests aren't known yet (Flow reads them from Questie).|r"
    elseif #rows == 0 then
        out[#out + 1] = "No quests known here."
    else
        out[#out + 1] = "Its quests: " .. ns.dungeonQuests.Tally(rows)
        for i, r in ipairs(rows) do
            if i > DM.INSTEAD_MAX then out[#out + 1] = string.format("|cff888888and %d more: Quests, at the right|r", #rows - DM.INSTEAD_MAX) break end
            out[#out + 1] = icon(r.kind) .. tostring(r.name or "?") .. (r.level and ("  |cff888888" .. r.level .. "|r") or "")
        end
    end
    return table.concat(out, "\n")
end
-- What Flow can say of a dungeon without a picture: { levels = "26-33", where = its entrance in words, bosses = their
-- names, those known by name }.
function DM.KnownHere(name)
    local D, DB, out = ns.dungeons, ns.dungeonBosses, { bosses = {} }
    local ok, err = pcall(function()
        for _, d in ipairs(D:Every()) do
            if d.name == name then
                out.levels = D.RangeText(d.lo, d.hi)
                local list = D:QuestList(d.key)
                out.where = list and D.WhereOfRun(list) or nil
            end
        end
        local named = DB and DB.Names(name)
        for _, b in ipairs(named and named.bosses or {}) do if b.name then out.bosses[#out.bosses + 1] = b.name end end
    end)
    if not ok then ns:Log("dungeon", "what's known of it: " .. tostring(err)) end
    return out
end
-- A dungeon's (or a wing's) quests as rows, or nil when they aren't read yet.
function DM.QuestsHere(name)
    local D = ns.dungeons
    local ok, rows = pcall(function()
        for _, run in ipairs(ns.dungeonNow.Runs()) do if run.name == name then return ns.dungeonQuests.Rows(run) end end
        for _, d in ipairs(D:Every()) do
            if d.name == name then
                local list = D:QuestList(d.key)
                return list and ns.dungeonQuests.Rows(list)
            end
        end
        return nil
    end)
    if not ok then ns:Log("dungeon", "quests on the map: " .. tostring(rows)) return nil end
    return rows
end

DM.PICK_NOTE = "You're not in a dungeon and none is on your route. Pick one at the left (or with the Dungeons button)."
-- Every dungeon to pick from: Questie's, and any you've been inside.
function DM.AllNames()
    local out, seen = {}, {}
    local D = ns.dungeons
    local ok, list = pcall(function() return D and D.AllNames and D:AllNames() or {} end)
    for _, n in ipairs(ok and list or {}) do if not seen[n] then seen[n] = true; out[#out + 1] = n end end
    for n in pairs(facts()) do if type(n) == "string" and not seen[n] then seen[n] = true; out[#out + 1] = n end end
    table.sort(out)
    return out
end
-- Pure: the dungeons as a menu (26.52.73: yours, then near your level; the rest and the names this game says nothing
-- about pop out beside it. It was every name Questie has, about 100, down past the bottom of the screen).
-- groups: DungeonNow.lua's N.Groups. show(name) is called by a row's click.
function DM.PickItems(groups, current, show)
    local items = { { title = true, text = "Flow Dungeon Map", tipLines = { "Flow Dungeon Map", "Pick a dungeon to see its bosses, what they drop and its picture, where the game has one." } } }
    local n = 0
    local function rows(list)
        for _, e in ipairs(list or {}) do
            n = n + 1
            local levels = ns.dungeons.RangeText(e.lo, e.hi)
            items[#items + 1] = { text = e.name .. (levels and (" |cff888888" .. levels .. "|r") or "") .. (e.why and ("  |cff888888" .. e.why .. "|r") or ""),
                checked = e.name == current, minor = true, indent = true, dungeon = e.name, func = function() show(e.name) end }
        end
    end
    local function part(title, list)
        if #(list or {}) == 0 then return end
        items[#items + 1] = { text = "|cffffd200" .. title .. "|r", label = true }
        rows(list)
    end
    groups = groups or {}
    part("Yours", groups.yours)
    part("Near your level", groups.near)
    if #(groups.rest or {}) > 0 then
        items[#items + 1] = { title = true, text = "All the others, A to Z" }
        rows(groups.rest)
    end
    if #(groups.other or {}) > 0 then
        items[#items + 1] = { title = true, text = "Names this game doesn't list" }
        items[#items + 1] = { text = "|cff888888From Questie: no levels and no quests in this game|r", disabled = true }
        rows(groups.other)
    end
    if n == 0 then
        items[#items + 1] = { text = "|cff888888No dungeons to list: Flow reads their names from Questie|r", disabled = true }
    end
    return items
end
function DM:OpenPicker()
    if not (ns.menu and ns.menu.Open) then return end
    local ok, groups = pcall(ns.dungeonNow.GroupsNow)
    if not ok then ns:Log("dungeon", "the list of dungeons: " .. tostring(groups)) groups = {} end
    ns.menu:Open(DM.PickItems(groups, frame and frame.dungeon, function(n) DM:Open(n) end), { fightOK = true })
end
-- The window on a dungeon or a wing (none named: the one it's about now), its right side on tab ("quests", "bosses";
-- nil: as it is). Every way in comes through here.
function DM:Open(asked, tab)
    local inName = DM.Inside()
    if inName then pcall(DM.Learn) end
    local name = DM.Pick(asked, inName, DM.RunNames())
    DM:ShowMap(name, DM.MapFor(name))
    if tab then DM:SetTab(tab) end
    -- Nothing to show and the list folded away: the menu of dungeons, at once.
    if not name and not frame.left:IsShown() and C_Timer and C_Timer.After then C_Timer.After(0.05, function() pcall(DM.OpenPicker, DM) end) end
end
function DM:Show(asked) DM:Open(asked, "bosses") end
function DM:Toggle(asked)
    if frame and frame:IsShown() and not (asked and asked ~= "") then frame:Hide() return end
    DM:Show(asked)
end
DM._Frame = function() return frame end

-------------------------------------------------------------------------------
-- (0.35.718) "How do I open the dungeon maps? Can we just add a tab ... styled like all the other ones on
-- top of the map? It just says dungeons or something like that." It opened only with /flow dungeonmap, then
-- with a round button in the world map's corner. (0.35.810) "Make it one button, just Flow ... right-click
-- ... open the dungeon map": two entries in the Flow button's right-click menu on the world map
-- (MapButton.lua). (26.52.81) And a tab of its own on top of the map after all, beside Flow Quest Log's: "it's just
-- one click" (GroupFinderTab.lua).
-------------------------------------------------------------------------------
ns:Register("mapView", "dungeonMap", {
    order = 10,
    label = "Flow Dungeon Map",
    tip = "The map of the dungeon you're in, or of your next dungeon run (else the list). Where the game has no map, "
        .. "Flow draws a plan with the bosses in order and the guide.",
    open = function() DM:Show() end,
})
ns:Register("mapView", "dungeonList", {
    order = 11,
    label = "Flow Dungeon Map: pick a dungeon",
    tip = "Every dungeon: pick one to see its map.",
    open = function() DM:OpenPicker() end,
})

-------------------------------------------------------------------------------
-- Learning, the command, the diagnostics
-------------------------------------------------------------------------------
ns:OnLoad(function(saved) saved.dungeonMaps = saved.dungeonMaps or {} end)

local function entered()
    if not (C_Timer and C_Timer.After) then return end
    C_Timer.After(3, function()
        local ok, name, f = pcall(DM.Learn)
        if ok and name and f and (f.tiles or 0) > 0 and DM.told ~= name then
            DM.told = name
            ns:Print(string.format("the game has a map of %s: /flow dungeonmap shows it%s.", name, (f.bosses or 0) > 0 and ", with its bosses" or ""))
        end
    end)
end
ns:On("PLAYER_ENTERING_WORLD", entered)
ns:On("ZONE_CHANGED_NEW_AREA", entered)

-- (0.35.633) "I still don't see any dungeons in the dungeon map. If I click on any of those dungeons,
-- it just shows nothing. Are these built dynamically ... Or are they supposed to be preloaded?" They're
-- meant to be the game's own maps, found by name. Inside Wailing Caverns the game put you on no map at
-- all. What maps does this client have for dungeons? Every map number is asked once (for the
-- diagnostics): its kind, its name, whether it has a picture. -> { { id, name, kind, art } }
local gameMaps
function DM.GameDungeons(api, upTo)
    if gameMaps and not api then return gameMaps end
    api = api or DM.api
    local out = {}
    if not api.info then return out end
    for id = 1, upTo or DM.SCAN_TO do
        local ok, info = pcall(api.info, id)
        -- (4 a dungeon, 5 a part of one; a map named like a dungeon of any kind counts too)
        if ok and type(info) == "table" and (info.mapType == 4 or info.mapType == 5) then
            local okT, tex = pcall(api.textures or function() return nil end, id, 1)
            out[#out + 1] = { id = id, name = info.name, kind = info.mapType, art = okT and type(tex) == "table" and #tex > 0 }
        end
    end
    if api == DM.api then gameMaps = out end
    return out
end
-- Pure: the diagnostics line for them.
function DM.GameDungeonsLine(list)
    local withArt, names = 0, {}
    for _, m in ipairs(list) do
        if m.art then withArt = withArt + 1 end
        if #names < 40 then names[#names + 1] = string.format("%s %d%s", tostring(m.name), m.id, m.art and "" or " (no picture)") end
    end
    return string.format("  the game's dungeon maps: %d, %d with a picture%s", #list, withArt, #names > 0 and (": " .. table.concat(names, ", ")) or "")
end

function DM.Lines()
    local out = {}
    local name, map = DM.Inside()
    out[#out + 1] = string.format("Flow Dungeon Map: %s", name and string.format("you're in %s, on map %s", name, tostring(map)) or "you're not in a dungeon")
    out[#out + 1] = "  the plan (DungeonPlan.lua): " .. tostring(DM.planSeen or "not drawn this session")
    out[#out + 1] = string.format("  the game's readers: map info %s, map art %s, floors %s, bosses on a map %s, a boss's name %s",
        DM.api.info and "yes" or "NO", (DM.api.layers and DM.api.textures) and "yes" or "NO", DM.api.members and "yes" or "NO",
        DM.api.encounters and "yes" or "NO", DM.api.encounterName and "yes" or "NO")
    local names = {}
    for n in pairs(facts()) do names[#names + 1] = n end
    table.sort(names)
    for _, n in ipairs(names) do out[#out + 1] = "  learned inside: " .. DM.FactLine(n, facts()[n]) end
    local okG, list = pcall(DM.GameDungeons)
    out[#out + 1] = okG and DM.GameDungeonsLine(list) or ("  the game's dungeon maps: couldn't ask (" .. tostring(list) .. ")")
    local okA, art = pcall(function() return ns.dungeonArt and ns.dungeonArt.Lines() or {} end)
    for _, l in ipairs(okA and art or { "  the game's own picture files: couldn't say (" .. tostring(art) .. ")" }) do out[#out + 1] = l end
    -- Each dungeon the picker lists: found by its name or not.
    -- (0.35.803) And whether a picture from the game's files stands in: the line said "none for" every
    -- dungeon while 89 pictures had been found, and "on your route: no map found" for one that has one.
    local found, withArt, missing = 0, 0, {}
    local artFor = ns.dungeonArt and ns.dungeonArt.ArtFor
    for _, n in ipairs(DM.AllNames()) do
        if DM.MapFor(n) then found = found + 1
        elseif artFor and DM.HasArt(artFor(n)) then withArt = withArt + 1
        elseif #missing < 25 then missing[#missing + 1] = n end
    end
    out[#out + 1] = string.format("  the picker's dungeons: %d with a game map, %d with a picture from the game's files; neither for: %s",
        found, withArt, #missing > 0 and table.concat(missing, ", ") or "-")
    if #names == 0 then out[#out + 1] = "  nothing learned yet (Flow notes what the game has when you walk into a dungeon)" end
    for _, l in ipairs(DM.WalkLines and DM.WalkLines() or {}) do out[#out + 1] = l end
    local okB, bossLines = pcall(function() return DM.BossLines and DM.BossLines() or {} end)
    for _, l in ipairs(okB and bossLines or { "  bosses and loot: couldn't say (" .. tostring(bossLines) .. ")" }) do out[#out + 1] = l end
    local okS, spots = pcall(ns.dungeonSpots.Lines)
    for _, l in ipairs(okS and spots or { "  boss spots: couldn't say (" .. tostring(spots) .. ")" }) do out[#out + 1] = l end
    local okW, wings = pcall(ns.dungeonWings.Lines)
    for _, l in ipairs(okW and wings or { "  wings: couldn't say (" .. tostring(wings) .. ")" }) do out[#out + 1] = l end
    local onRoute = {}
    for _, run in ipairs(DM.RunNames()) do onRoute[run] = true; out[#out + 1] = "  on your route: " .. DM.RunLine(run, artFor) end
    -- (0.35.818) And the other runs at your level (the Flow menu's Dungeons), each with its picture or the names tried.
    local D = ns.dungeons
    local okR, runs = pcall(function() return D and D.Runs and D:Runs() or {} end)
    for _, run in ipairs(okR and runs or {}) do
        if run.name and not onRoute[run.name] then
            onRoute[run.name] = true
            out[#out + 1] = "  at your level: " .. DM.RunLine(run.name, artFor)
        end
    end
    return out
end

-- /flow dungeonmap [name]: the window; "/flow dungeonmap print": what the game has.
ns.commands.dungeonmap = function(arg)
    arg = (arg or ""):match("^%s*(.-)%s*$")
    local forget = arg:match("^[Ff]orget%s+(.+)$")
    if forget then
        local done
        for n in pairs(DM.Trails and DM.Trails() or {}) do
            if n:lower() == forget:lower() then done = DM.ForgetWalked(n) and n end
        end
        ns:Print(done and ("forgot where you walked in " .. done .. ": its picture starts again.") or ("no walked picture of \"" .. forget .. "\" to forget."))
        return
    end
    if arg:lower() == "print" then
        for i, l in ipairs(DM.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
        return
    end
    DM:Toggle(arg)
end
ns:Register("help", "dungeonmap", { order = 39, title = "Flow Dungeon Map", lines = {
    "Right-click the Flow button on the world map (top left): Open Flow Dungeon Map, or pick any dungeon.",
    "/flow dungeonmap - the game's map of the dungeon you're in (or the run on your route), each floor on a button, with the bosses the game places on it as skulls.",
    "/flow dungeonmap <name> shows another dungeon's, or a wing's (Scarlet Monastery Library). The list at its left has every dungeon: one click changes the picture, the quests and the bosses. \"Hide the list\" folds it away.",
    "Point at a boss, a drop or a quest at the right: the picture turns to its floor, where Flow knows it, and a circle shows where the boss stands. Click to keep it there. The small skulls are the floor's bosses, numbered as in the list.",
    "You're marked only when the game says where you are inside; many dungeons don't. /flow dungeonmap print lists what the game has.",
    "A dungeon the game has no picture of is drawn from where you've walked in it, more each run. /flow dungeonmap forget <name> starts one again.",
} })
