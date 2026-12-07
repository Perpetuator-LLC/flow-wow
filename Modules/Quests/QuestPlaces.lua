-------------------------------------------------------------------------------
-- Flow - Quests/QuestPlaces.lua
-- A quest's places on the world map while you point at it in Flow Quest Log
-- (0.35.811).
--
-- "Hovering a quest then marks its places on the map, so the player can see
-- whether it's on the way to their other quests." While the world map is open,
-- pointing at a quest's row in Flow Quest Log marks where you'd take it (gold),
-- where its objectives are (red) and where you'd hand it in (green), from the
-- quest data (Questie, read in the game). The marks stay until you point at
-- another quest, close Flow Quest Log, or the map closes.
--
-- Flow's own frames on the map's canvas, as the route's pins are
-- (MapOverlay.lua): the map itself is never told to do anything.
-------------------------------------------------------------------------------

local _, ns = ...
local QM = {}
ns.questPlaces = QM

QM.CAP = 12            -- places of each kind, at most (spread over all of them)
QM.SIZE = 11
QM.COLORS = { start = { 1, 0.82, 0 }, work = { 1, 0.3, 0.25 }, finish = { 0.4, 0.9, 0.4 } }
QM.WORDS = { start = "where you take it", work = "its objectives", finish = "where you hand it in" }

local pins, shown = {}, nil   -- shown: { points, id } while marks are up
local watch                   -- the map's zone, looked at while marks are up

local function canvas()
    if not WorldMapFrame then return nil end
    if WorldMapFrame.GetCanvas then return WorldMapFrame:GetCanvas() end
    return WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
end
local function canvasScale()
    local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
    return (sc and sc.GetCanvasScale and sc:GetCanvasScale()) or 1
end
-- Strata one above the map's, as the route's pins (MapOverlay.lua's aboveMap).
local function aboveMap()
    local GB = ns.gameButtons
    local s = WorldMapFrame:GetFrameStrata()
    return GB and GB.Above and GB.Above(s) or "DIALOG"
end

-- A point (map, x, y) on the map shown: x, y (0-1), or nil when it isn't on it.
function QM.OnMap(pt, mapID)
    if not (pt and mapID) then return nil end
    if pt.map == mapID then return pt.x, pt.y end
    local N = ns.nav
    if not (N and N.ToWorld and C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
    local okW, cont, wx, wy = pcall(N.ToWorld, N, pt.map, pt.x, pt.y)
    if not (okW and cont and wx) then return nil end
    local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, cont, CreateVector2D(wx, wy), mapID)
    if not (ok and pos) then return nil end
    local x, y = pos:GetXY()
    if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
    return nil
end

-- A quest's places from the quest data: { { map, x, y, kind } }.
function QM.Spots(id)
    local Q = ns.quests
    local raw = id and Q and Q:QuestieGet("GetQuest", id)
    if type(raw) ~= "table" then return {} end
    local function get(kind, x) return x and Q:QuestieGet(kind, x) end
    local tables = { start = {}, work = {}, finish = {} }
    local function addSpawns(kind, thing) if thing and type(thing.spawns) == "table" then tables[kind][#tables[kind] + 1] = thing.spawns end end
    local function addItem(kind, itemId)
        local it = get("GetItem", itemId)
        for i, n in ipairs(it and type(it.npcDrops) == "table" and it.npcDrops or {}) do
            if i > 3 then break end
            addSpawns(kind, get("GetNPC", n))
        end
        for i, o in ipairs(it and type(it.objectDrops) == "table" and it.objectDrops or {}) do
            if i > 3 then break end
            addSpawns(kind, get("GetObject", o))
        end
    end
    local st = type(raw.Starts) == "table" and raw.Starts or {}
    for _, n in ipairs(type(st.NPC) == "table" and st.NPC or {}) do addSpawns("start", get("GetNPC", n)) end
    for _, o in ipairs(type(st.GameObject) == "table" and st.GameObject or {}) do addSpawns("start", get("GetObject", o)) end
    for _, it in ipairs(type(st.Item) == "table" and st.Item or {}) do addItem("start", it) end
    for _, od in ipairs(type(raw.ObjectiveData) == "table" and raw.ObjectiveData or {}) do
        if od.Type == "monster" or od.Type == "killcredit" then   -- (0.35.830: the creatures it's done to)
            for _, n in ipairs(Q.ActedOn(od)) do addSpawns("work", get("GetNPC", n)) end
        elseif od.Type == "object" then addSpawns("work", get("GetObject", od.Id))
        elseif od.Type == "item" then addItem("work", od.Id) end
    end
    if Q.ExtraSpawns then for _, s in ipairs(Q.ExtraSpawns(raw)) do tables.work[#tables.work + 1] = s end end
    local fin = Q.FinisherOf and Q.FinisherOf(raw) or {}
    for _, n in ipairs(fin.NPC or {}) do addSpawns("finish", get("GetNPC", n)) end
    for _, o in ipairs(fin.GameObject or {}) do addSpawns("finish", get("GetObject", o)) end
    local out = {}
    for _, kind in ipairs({ "work", "finish", "start" }) do
        local pts = Q.SpreadPoints(tables[kind], QM.CAP)
        for _, p in ipairs(pts) do p.kind = kind; out[#out + 1] = p end
    end
    return out
end

local function pin(i, c)
    local p = pins[i]
    if not p then
        p = CreateFrame("Frame", nil, c)
        p:SetSize(QM.SIZE, QM.SIZE)
        p:EnableMouse(false)
        p.edge = p:CreateTexture(nil, "BACKGROUND")
        p.edge:SetPoint("TOPLEFT", -2, 2); p.edge:SetPoint("BOTTOMRIGHT", 2, -2)
        p.edge:SetColorTexture(0, 0, 0, 0.85)
        p.dot = p:CreateTexture(nil, "ARTWORK")
        p.dot:SetAllPoints()
        pins[i] = p
    end
    p:SetParent(c)
    return p
end

-- Draws `shown` on the map now open: -> how many marks are on it.
function QM.Draw()
    for _, p in ipairs(pins) do p:Hide() end
    if not (shown and WorldMapFrame and WorldMapFrame:IsShown()) then return 0 end
    local c = canvas()
    if not c then return 0 end
    local mapID = WorldMapFrame:GetMapID()
    local n = 0
    local strata, level = aboveMap(), math.min(c:GetFrameLevel() + 1200, 9100)
    for _, pt in ipairs(shown.points) do
        local x, y = QM.OnMap(pt, mapID)
        if x then
            n = n + 1
            local p = pin(n, c)
            p:SetFrameStrata(strata)
            p:SetFrameLevel(level)
            p:SetScale(1 / canvasScale())
            local s = p:GetScale()
            p:ClearAllPoints()
            p:SetPoint("CENTER", c, "TOPLEFT", x * c:GetWidth() / s, -y * c:GetHeight() / s)
            local col = QM.COLORS[pt.kind] or QM.COLORS.work
            p.dot:SetColorTexture(col[1], col[2], col[3], 1)
            p:Show()
        end
    end
    shown.onMap, shown.mapID = n, mapID
    return n
end

-- Marks a quest's places (only while the map is open). -> how many are on the map shown.
function QM.Show(id)
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then return 0 end
    if not (shown and shown.id == id) then
        local ok, pts = pcall(QM.Spots, id)
        shown = { id = id, points = ok and pts or {} }
    end
    local n = QM.Draw()
    -- The map turned to another zone, or closed: the marks follow (a look twice a second while they're up).
    if not watch then
        watch = ns.perf.NewTicker(0.5, function()
            if not shown then return end
            if not (WorldMapFrame and WorldMapFrame:IsShown()) then QM.Clear() return end
            if WorldMapFrame:GetMapID() ~= shown.mapID then pcall(QM.Draw) end
        end)
    end
    return n
end
function QM.Clear()
    shown = nil
    for _, p in ipairs(pins) do p:Hide() end
    if watch then watch:Cancel(); watch = nil end
end
function QM.Shown() return shown end   -- (tests)
