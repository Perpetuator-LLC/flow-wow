-------------------------------------------------------------------------------
-- Flow - Crafting/GatherSpots.lua
-- Herb and ore spots Flow learns from you (0.35.616).
--
-- "I'm sitting right next to 2 different herbs, some king's blood and something
-- else, and Flow is not even identifying them. And then it keeps telling me to
-- go to these locations with that secondary arrow, and there's nothing at any of
-- them." Where a herb or vein can grow comes from Questie's data, and where it
-- has no spot Flow sent you far off past the one beside you. A node grows back
-- where it grew, so each one you gather is a spot: Flow keeps it (the item you
-- looted says which node it was: itemSource's `node`), for every character on
-- the account, and the profession step's spots include it from then on.
--
--   ns.gatherSpots.Points(names, map) -> { { map, x, y } } learned on that map
-------------------------------------------------------------------------------

local _, ns = ...
local GS = {}
ns.gatherSpots = GS

GS.NEAR = 10        -- yards: a spot this close to one kept is the same spot
GS.MAX = 300        -- spots kept for each node (the oldest go)

ns:OnLoad(function(saved) saved.gatherSpots = saved.gatherSpots or {} end)
local function db() return ns.db and ns.db.gatherSpots or {} end

-- Pure: is (wx, wy) within `near` yards of one of the list's spots? toWorld(spot) -> cont, wx, wy.
function GS.Known(list, cont, wx, wy, near, toWorld)
    for _, s in ipairs(list or {}) do
        local c, x, y = toWorld(s)
        if c == cont and x and ((x - wx) ^ 2 + (y - wy) ^ 2) <= (near or GS.NEAR) ^ 2 then return true end
    end
    return false
end

-- Keep a spot for a node. -> true when it's new.
function GS.Note(node, map, x, y)
    if not (ns.db and node and map and x and y and ns.nav and ns.nav.ToWorld) then return false end
    local cont, wx, wy = ns.nav:ToWorld(map, x, y)
    if not wx then return false end
    local all = db()
    all[node] = all[node] or {}
    local list = all[node]
    if GS.Known(list, cont, wx, wy, GS.NEAR, function(s) return ns.nav:ToWorld(s.map, s.x, s.y) end) then return false end
    list[#list + 1] = { map = map, x = math.floor(x * 10000 + 0.5) / 10000, y = math.floor(y * 10000 + 0.5) / 10000 }
    while #list > GS.MAX do table.remove(list, 1) end
    return true
end

-- Every spot learned for a node: { { map, x, y } }.
function GS.Of(name) return db()[name] or {} end
-- The spots learned for these nodes on a map: { { map, x, y } }.
function GS.Points(names, map)
    local out, all = {}, db()
    for _, name in ipairs(names or {}) do
        for _, s in ipairs(all[name] or {}) do
            if s.map == map then out[#out + 1] = { map = s.map, x = s.x, y = s.y, learned = true } end
        end
    end
    return out
end

-- Pure: the gathering node a looted item comes from, or nil. src: its itemSource ({ gather, node }).
function GS.NodeOf(src)
    if type(src) ~= "table" then return nil end
    if (src.gather == "Herbalism" or src.gather == "Mining") and type(src.node) == "string" then return src.node end
    return nil
end

-- What you loot: a herb or ore from a node (not a corpse) marks where you stand as that node's spot.
ns:On("LOOT_OPENED", function()
    if not (GetNumLootItems and GetLootSlotLink and C_Map and C_Map.GetBestMapForUnit) then return end
    local Y = ns.rotation and ns.rotation.Yes
    if UnitExists("target") and Y and Y(UnitIsDead("target"), false) then return end   -- (a corpse: skinned or herbed, not a node)
    local okM, map = pcall(C_Map.GetBestMapForUnit, "player")
    if not (okM and map) then return end
    local okP, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not (okP and pos) then return end
    local x, y = pos.x, pos.y
    if pos.GetXY then x, y = pos:GetXY() end   -- (a vector on some clients, a plain table on Forever)
    if not (x and y) then return end
    for i = 1, (GetNumLootItems() or 0) do
        local okL, link = pcall(GetLootSlotLink, i)
        local id = okL and link and tonumber(tostring(link):match("item:(%d+)"))
        local node = id and GS.NodeOf(ns:Get("itemSource", id))
        if node then
            if GS.Note(node, map, x, y) then
                ns:Log("gather", string.format("learned a %s spot at %.1f, %.1f (map %d)", node, x * 100, y * 100, map))
                if ns.nearby and ns.nearby.Forget then ns.nearby.Forget() end   -- (0.35.619: on the minimap at once)
            end
            break
        end
    end
end)

function GS.Lines()
    local out, all, n = {}, db(), 0
    local names = {}
    for name, list in pairs(all) do names[#names + 1] = string.format("%s %d", name, #list); n = n + #list end
    table.sort(names)
    out[1] = string.format("Flow: herb and ore spots learned from your gathering: %d%s", n, #names > 0 and (" (" .. table.concat(names, ", ") .. ")") or "")
    return out
end
