-------------------------------------------------------------------------------
-- Flow - Crafting/Sellers.lua
-- Who sells a recipe, learned from the vendor's own window (26.53.10).
--
-- Flow asked only the quest data (Questie) who sells a recipe. Without it, or for a vendor of Forever's own, "Buy
-- Recipe: Roast Raptor" had no place. Now every vendor's window you open says what it sells: recipes, and the spices,
-- books and tools Flow's guides buy. Kept with the game facts (ns.db.facts.sells, shared by your characters), used
-- beside the quest data's sellers for every buying step (SkillPlan.lua vendorPoints), and shared with
-- /flow places share ("V" lines: Facts.lua, tools/share-facts.ps1).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local SL = {}
ns.sellers = SL

SL.RECIPE = 9   -- the game's class for recipes

-- Pure: worth keeping? Recipes, and what a guide of Flow's says a vendor sells: what a step can send you for.
function SL.Worth(classID, source)
    return classID == SL.RECIPE or (type(source) == "table" and source.vendor == true)
end
-- Pure: one seller kept. sells: { [itemID] = { [npcID] = { name, map, x, y, price, f } } }; f: your side ("A" / "H").
-- A vendor both sides bought from is "AH". -> true when something new was learned
function SL.Note(sells, itemId, npcId, who)
    if not (type(itemId) == "number" and type(npcId) == "number" and type(who) == "table" and type(who.name) == "string"
        and tonumber(who.map) and tonumber(who.x) and tonumber(who.y)) then return false end
    sells[itemId] = sells[itemId] or {}
    local o = sells[itemId][npcId]
    local f = who.f
    if o and o.f and f and o.f ~= f then f = "AH" end
    f = f or (o and o.f)
    local new = o == nil or o.price ~= who.price or o.f ~= f
    sells[itemId][npcId] = { name = who.name, map = who.map, x = who.x, y = who.y, price = who.price, f = f }
    return new
end
-- Pure: the sellers of an item your side can use, from several lists, each vendor once (the first list wins).
-- friendly(f, side) -> bool. -> { { npc, name, map, x, y, price } } by name
function SL.Of(lists, itemId, side, friendly)
    local out, seen = {}, {}
    for _, sells in ipairs(lists) do
        for npc, s in pairs(type(sells) == "table" and sells[itemId] or {}) do
            if not seen[npc] and (not s.f or not friendly or friendly(s.f, side)) then
                seen[npc] = true
                out[#out + 1] = { npc = npc, name = s.name, map = s.map, x = s.x, y = s.y, price = s.price }
            end
        end
    end
    table.sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.npc < b.npc end)
    return out
end
-- Pure: the lines shared: "V|item|npc|map|x|y|price|side|name". clean(s): Facts.lua's test of a name.
function SL.ShareLines(sells, clean)
    local out = {}
    for item, by in pairs(type(sells) == "table" and sells or {}) do
        for npc, s in pairs(type(by) == "table" and by or {}) do
            if type(item) == "number" and type(npc) == "number" and type(s) == "table" and clean(s.name)
                and tonumber(s.map) and tonumber(s.x) and tonumber(s.y) then
                out[#out + 1] = string.format("V|%d|%d|%d|%.4f|%.4f|%d|%s|%s", item, npc, s.map, s.x, s.y, tonumber(s.price) or 0,
                    (s.f == "A" or s.f == "H" or s.f == "AH") and s.f or "", s.name)
            end
        end
    end
    return out
end
-- What came with Flow, into the shared facts (Facts.lua F.Shared).
function SL.SharedInto(shared, data)
    shared.sells = shared.sells or {}
    for item, by in pairs(type(data.sells) == "table" and data.sells or {}) do
        shared.sells[item] = shared.sells[item] or {}
        for npc, s in pairs(type(by) == "table" and by or {}) do shared.sells[item][npc] = s end
    end
end

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.sells = saved.facts.sells or {}
end)

-- The sellers Flow learned, yours first.
function SL.Known(itemId)
    local F = ns.facts
    return SL.Of({ ns.db.facts and ns.db.facts.sells, F and F.Shared().sells }, itemId,
        UnitFactionGroup and UnitFactionGroup("player"), ns.places and ns.places.FriendlyTo)
end

-- A vendor's window read. -> how many things it told Flow for the first time
function SL.Read()
    local P = ns.places
    local name = A.Safe(UnitName("npc"))
    local id = P and P.NpcIdOf and P.NpcIdOf(A.Safe(UnitGUID("npc")))
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if type(name) ~= "string" or not id or not (p and p.map and p.x and p.y) then return 0 end
    local side = UnitFactionGroup and UnitFactionGroup("player")
    local f = side == "Alliance" and "A" or side == "Horde" and "H" or nil
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local n = 0
    for i = 1, A.MerchantCount() do
        local it = A.MerchantItem(i)
        if it and it.id then
            local ok, _, _, _, _, _, classID = pcall(get, it.id)
            if SL.Worth(ok and classID or nil, ns:Get("itemSource", it.id)) then
                local price = (it.price or 0) > 0 and math.ceil(it.price / math.max(it.stack or 1, 1)) or nil
                if SL.Note(ns.db.facts.sells, it.id, id, { name = name, map = p.map, x = p.x, y = p.y, price = price, f = f }) then n = n + 1 end
            end
        end
    end
    return n
end
ns:On("MERCHANT_SHOW", function() C_Timer.After(0.35, function() pcall(SL.Read) end) end)

-- Pure: "sold by Wulan in Desolace" / "... and 2 more". who: { { name, zone } }; nil: nobody known.
function SL.Text(who)
    if type(who) ~= "table" or #who == 0 then return nil end
    local s = "sold by " .. who[1].name .. (who[1].zone and (" in " .. who[1].zone) or "")
    if #who > 1 then s = s .. string.format(" and %d more", #who - 1) end
    return s
end
local function zoneName(map)
    local ok, info = pcall(function() return map and C_Map.GetMapInfo(map) end)
    return ok and type(info) == "table" and A.Safe(info.name) or nil
end
-- Everyone Flow knows who sells it to you: { { name, zone } }: the vendors you or others saw it at, then the quest data's.
function SL.Who(itemId)
    local out, seen = {}, {}
    local function add(name, map)
        if type(name) == "string" and not seen[name] then seen[name] = true; out[#out + 1] = { name = name, zone = zoneName(map) } end
    end
    for _, s in ipairs(SL.Known(itemId)) do add(s.name, s.map) end
    local SP, Q, P = ns.skillPlan, ns.quests, ns.places
    local side = UnitFactionGroup and UnitFactionGroup("player")
    for _, npc in ipairs(SP.SellersOf(itemId)) do
        if P.FriendlyTo(npc.faction, side) then
            local area = next(npc.spawns)
            add(npc.name, area and Q.UiMapForArea and Q:UiMapForArea(area) or nil)
        end
    end
    return out
end
function SL.Where(itemId)
    local ok, who = pcall(SL.Who, itemId)
    return ok and SL.Text(who) or nil
end
