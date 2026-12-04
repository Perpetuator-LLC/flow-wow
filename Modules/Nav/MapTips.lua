-- (0.35.696) "Can we move the tooltip that overlays the map to be just above or below the map unless
-- it is full screen?" Flow's tooltips (and its step card) for things on the world map, its pins and
-- the Flow Router's rows (the Router is a child of the map), opened beside what you pointed at or at
-- WoW's tooltip spot, and so lay over the map you were reading. While the map is a window, they now
-- open just under it, or just over it when there's more room above. A full-screen map has no
-- "outside", so there they open as before.

local _, ns = ...
local MT = {}
ns.mapTips = MT

MT.GAP = 4

-- Pure: does the map fill the screen? Its own word (the maximise button) if it says, else its width.
function MT.FullScreen(mapWidth, screenWidth, maximized)
    if maximized ~= nil then return maximized and true or false end
    return (mapWidth and screenWidth and screenWidth > 0 and mapWidth >= screenWidth * 0.9) and true or false
end

-- Pure: which side has more room, in the screen's units: "below" or "above".
function MT.Side(mapTop, mapBottom, screenHeight)
    local above = (screenHeight or 0) - (mapTop or 0)
    local below = mapBottom or 0
    return above > below and "above" or "below"
end

-- Pure: the points for that side (point, relativePoint, x, y).
function MT.Points(side)
    if side == "above" then return "BOTTOMLEFT", "TOPLEFT", 0, MT.GAP end
    return "TOPLEFT", "BOTTOMLEFT", 0, -MT.GAP
end

local function onMap(owner, map)
    local f = owner
    for _ = 1, 40 do
        if not f then return false end
        if f == map then return true end
        f = f.GetParent and f:GetParent()
    end
    return false
end

local function maximizedOf(map)
    if map.IsMaximized then
        local ok, v = pcall(map.IsMaximized, map)
        if ok and type(v) == "boolean" then return v end
    end
    if type(map.isMaximized) == "boolean" then return map.isMaximized end
    return nil
end

-- Where a frame opened for `owner` goes: the side of the map, or nil when the owner isn't on a
-- windowed, shown map. map: the world map (tests pass their own frame).
function MT.Spot(owner, map)
    map = map or WorldMapFrame
    if not (owner and map and map.IsShown and map:IsShown() and onMap(owner, map)) then return nil end
    local s, u = map:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local top, bottom, width = map:GetTop(), map:GetBottom(), map:GetWidth()
    if not (top and bottom and width) then return nil end
    if MT.FullScreen(width * s / u, UIParent:GetWidth(), maximizedOf(map)) then return nil end
    return MT.Side(top * s / u, bottom * s / u, UIParent:GetHeight())
end

-- Puts `frame` (a tooltip or a card) beside the windowed map. True when it did.
function MT.Place(frame, owner, map)
    map = map or WorldMapFrame
    local side = MT.Spot(owner, map)
    if not side then return false end
    local point, rel, x, y = MT.Points(side)
    if frame.SetOwner then frame:SetOwner(owner, "ANCHOR_NONE") end
    frame:ClearAllPoints()
    frame:SetPoint(point, map, rel, x, y)
    MT.last = side
    return true
end
