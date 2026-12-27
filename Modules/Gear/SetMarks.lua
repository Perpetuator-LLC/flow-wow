-- Gear set marks on your bags (0.35.1008): "If I need to keep a piece because it's for an equipment set,
-- show that equipment set's icon in the top left corner, so I know to keep it and which set it's for."
--
-- The top-left corner of a bag slot says what Flow will do with the thing (BagIcons.lua, group "action").
-- A piece Flow keeps that is in one of your gear sets shows that set's own picture there: the game's
-- equipment sets (Flow's keep sets are made as game sets, KeepSets.lua; their pictures come from
-- SetRecipes.IconFor), else Flow's own saved sets (/flow gear save). In two sets: the first one's picture;
-- the tooltip names them all. An upgrade's arrow is in the bottom row, so both show: nothing to choose.
-- (0.35.1028) Moved top right, with the other reasons it's kept, shown only when the set is the strongest
-- of them (KeepCorner.lua): a profession's tool or gear says more.

local _, ns = ...

local SM = {}
ns.setMarks = SM

SM.FALLBACK = "Interface\\Icons\\INV_Chest_Chain_04"
SM.ORDER = 15   -- after the step's (o) (10), before the bank (20), the coin (30) and the rest

-- Pure: item ID -> the sets it's in. sets: { { name, icon, items = { [slot] = itemID or link } } }
--   -> { [itemID] = { { name, icon }, ... } } (each set once per item, in the order given)
function SM.Index(sets)
    local out = {}
    for _, s in ipairs(sets or {}) do
        if type(s) == "table" and s.name and type(s.items) == "table" then
            local seen = {}
            for _, it in pairs(s.items) do
                local id = type(it) == "number" and it or tonumber(tostring(it):match("item:(%d+)"))
                if id and id > 0 and not seen[id] then
                    seen[id] = true
                    out[id] = out[id] or {}
                    table.insert(out[id], { name = s.name, icon = s.icon })
                end
            end
        end
    end
    return out
end

-- The game's equipment sets, read carefully (any call may be missing on this client).
function SM.GameSets()
    local CE = C_EquipmentSet
    if not (CE and CE.GetEquipmentSetIDs and CE.GetEquipmentSetInfo and CE.GetItemIDs) then return {} end
    local okIds, ids = pcall(CE.GetEquipmentSetIDs)
    if not (okIds and type(ids) == "table") then return {} end
    local out = {}
    for _, id in ipairs(ids) do
        local okI, name, icon = pcall(CE.GetEquipmentSetInfo, id)
        local okS, items = pcall(CE.GetItemIDs, id)
        if okI and name and okS and type(items) == "table" then
            if ns.setRecipes and ns.setRecipes.IconFor then
                local okC, shown = pcall(ns.setRecipes.IconFor, name, icon)
                if okC and shown then icon = shown end
            end
            out[#out + 1] = { name = name, icon = icon, items = items }
        end
    end
    return ns.setOrder.Sort(out, ns.setOrder.Saved())   -- (26.52.83: your order)
end

-- Flow's own saved sets (/flow gear save <role>), used for a role the game has no set for.
function SM.FlowSets()
    local my = ns.db and ns.db.gear and ns.db.gear.mySets
    if type(my) ~= "table" then return {} end
    local out = {}
    local G = ns.gear and ns.gear.sets
    for role, links in pairs(my) do
        local inGame = G and G.GameSet and G:GameSet(role)
        if type(links) == "table" and not inGame then
            out[#out + 1] = { name = ns.RoleName and ns:RoleName(role) or tostring(role), icon = nil, items = links }
        end
    end
    return out
end

local index
function SM.Refresh()
    local game = SM.GameSets()
    local all = {}
    for _, s in ipairs(game) do all[#all + 1] = s end
    for _, s in ipairs(SM.FlowSets()) do all[#all + 1] = s end
    index = SM.Index(all)
    return index
end
-- The sets this item is in: { { name, icon } } (empty when none).
function SM.For(id)
    if not id then return {} end
    if not index then pcall(SM.Refresh) end
    return (index and index[id]) or {}
end
function SM.Dirty() index = nil end

-- Pure: does the slot show a set's picture? ctx as BagIcons gives it; sets: SM.For(ctx.id).
function SM.Wants(ctx, sets)
    return type(ctx) == "table" and type(ctx.v) == "table" and ctx.v.action == "keep" and #(sets or {}) > 0
end
-- Pure: the picture for a slot's sets.
function SM.Icon(sets)
    local s = sets and sets[1]
    return (s and s.icon) or SM.FALLBACK
end
-- Pure: the tooltip line, or nil when it's in no set.
function SM.TipText(sets)
    if #(sets or {}) == 0 then return nil end
    local names = {}
    for _, s in ipairs(sets) do names[#names + 1] = tostring(s.name) end
    return (#names == 1 and "Gear set: " or "Gear sets: ") .. table.concat(names, ", ")
end

-- (0.35.1028) Top right now, with the other reasons it's kept, and only when the set is the strongest of
-- them (KeepCorner.lua): "The gloves should just show herbalism top right: that's why it's keeping them".
ns:Register("bagMark", "set", { group = "kind", order = SM.ORDER, x = 2, y = 2,
    build = function(m)
        local t = m:CreateTexture(nil, "OVERLAY")
        t:SetSize(15, 15)
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- (the icon's own border trimmed: it's small)
        return t
    end,
    wants = function(ctx) return SM.Wants(ctx, SM.For(ctx.id)) and ns.keepCorner.Wants(ctx, "set") end,
    paint = function(t, ctx) t:SetTexture(SM.Icon(SM.For(ctx.id))) end })

-- The tooltip names the set(s), for anything in your bags or bank that is in one.
ns:Register("itemTip", "gearSets", function(tooltip, link)
    if not (ns.db and ns.db.bags and ns.db.bags.enabled) then return end
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local text = SM.TipText(SM.For(id))
    if not text then return end
    tooltip:AddLine("|T" .. tostring(SM.Icon(SM.For(id))) .. ":0|t " .. text, 0.6, 0.85, 1, true)
    tooltip:Show()
end)

for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "EQUIPMENT_SETS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SWAP_FINISHED" }) do
    ns:On(ev, function()
        SM.Dirty()
        if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
    end)
end

-- (0.35.1041) For the diagnostics: whether this client reads the game's equipment sets and their items
-- (C_EquipmentSet.GetItemIDs on Forever isn't checked yet), and how many pieces got a set's mark.
function SM.Lines()
    local CE = C_EquipmentSet
    local api = string.format("GetEquipmentSetIDs %s, GetEquipmentSetInfo %s, GetItemIDs %s",
        (CE and CE.GetEquipmentSetIDs) and "yes" or "no", (CE and CE.GetEquipmentSetInfo) and "yes" or "no",
        (CE and CE.GetItemIDs) and "yes" or "no")
    local okG, game = pcall(SM.GameSets)
    game = okG and game or {}
    local pieces, kinds = 0, {}
    for _, s in ipairs(game) do
        for _, it in pairs(s.items or {}) do
            pieces = pieces + 1
            kinds[type(it)] = true
        end
    end
    local types = {}
    for k in pairs(kinds) do types[#types + 1] = k end
    table.sort(types)
    local idx = SM.Refresh()
    local n = 0
    for _ in pairs(idx or {}) do n = n + 1 end
    return { "gear set marks: " .. api,
        string.format("  game sets read %d, their slots %d (values: %s); Flow's own sets %d; items with a set's mark %d",
            #game, pieces, #types > 0 and table.concat(types, ", ") or "none", #SM.FlowSets(), n) }
end
