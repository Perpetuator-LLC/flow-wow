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
-- (26.53.229) Only the sets you keep: "I unchecked it. Now there's a bunch of gear in my inventory that shows with the balance
-- spec ... I would expect balance to not show at all unless it's selected. And if it is selected, up in the top right corner I
-- should see balance and restoration." A spec's set counts while that spec is ticked under "Keep set for" (K.SetKept); one
-- that's no spec's (Fishing, your own) always does. And all of them show, side by side, in the order of your ticks.

local _, ns = ...

local SM = {}
ns.setMarks = SM

SM.FALLBACK = "Interface\\Icons\\INV_Chest_Chain_04"
SM.ORDER = 15   -- after the step's (o) (10), before the bank (20), the coin (30) and the rest

-- Pure: the sets that count: your specs' in the order of your ticks, then the others in theirs.
--   kept(name) -> whether it does, the spec it's for (nil: none), that one's place among the ticks (K.SetKept)
function SM.Counted(sets, kept)
    local out, rest, at = {}, {}, {}
    for i, s in ipairs(sets or {}) do
        local yes, role, place = kept(s.name)
        if yes then
            at[s] = { place or 0, i }
            local list = role and out or rest
            list[#list + 1] = s
        end
    end
    table.sort(out, function(a, b)
        local x, y = at[a], at[b]
        if x[1] ~= y[1] then return x[1] < y[1] end
        return x[2] < y[2]
    end)
    for _, s in ipairs(rest) do out[#out + 1] = s end
    return out
end

-- Pure: item ID -> the sets it's in. sets: { { name, icon, roles, items = { [slot] = itemID or link } } }
--   -> { [itemID] = { { name, icon, roles }, ... } } (each set once per item, in the order given)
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
                    table.insert(out[id], { name = s.name, icon = s.icon, roles = s.roles })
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

-- Flow's own saved sets (/flow gear save <role>), used for a role you keep that the game has no set for.
function SM.FlowSets()
    local my = ns.db and ns.db.gear and ns.db.gear.mySets
    if type(my) ~= "table" then return {} end
    local out = {}
    local G = ns.gear and ns.gear.sets
    for role, links in pairs(my) do
        local inGame = G and G.GameSet and G:GameSet(role)
        if type(links) == "table" and not inGame and ns.keepSets.Keeps(role) then
            out[#out + 1] = { name = ns.RoleName and ns:RoleName(role) or tostring(role), icon = nil, items = links, roles = { role } }
        end
    end
    return out
end

-- Read once, and again when a set or a tick changes (ns.roles.gen: every tick moves it on), never a slot at a time.
local index, gen
local NONE = {}
function SM.Refresh()
    local K = ns.keepSets
    gen = ns.roles.gen
    local all = SM.Counted(SM.GameSets(), K.SetKept)
    for _, s in ipairs(all) do s.roles = K.RolesOfSet(s.name) end
    for _, s in ipairs(SM.FlowSets()) do all[#all + 1] = s end
    index = SM.Index(all)
    return index
end
-- The sets you keep that this item is in: { { name, icon, roles } } (empty when none).
function SM.For(id)
    if not id then return NONE end
    if not index or gen ~= ns.roles.gen then
        index = nil
        pcall(SM.Refresh)
        index = index or {}   -- (not read: not asked again for each slot)
    end
    return index[id] or NONE
end
function SM.Dirty() index = nil end


-- Pure: a set's picture.
function SM.IconOf(s) return s and s.icon or SM.FALLBACK end
-- Pure: the tooltip line, or nil when it's in no set: each set with the picture it has in the corner, then the other specs
-- you keep that it's better for. better: { { name, icon } } or nil
function SM.TipText(sets, better)
    if #(sets or {}) == 0 then return nil end
    local function said(list)
        local out = {}
        for _, s in ipairs(list) do out[#out + 1] = string.format("|T%s:0|t %s", tostring(SM.IconOf(s)), tostring(s.name)) end
        return table.concat(out, ", ")
    end
    return (#sets == 1 and "Gear set: " or "Gear sets: ") .. said(sets) .. (#(better or {}) > 0 and "; better for " .. said(better) or "")
end

-- (0.35.1028) Top right now, with the other reasons it's kept, and only when the set is the strongest of
-- them (KeepCorner.lua): "The gloves should just show herbalism top right: that's why it's keeping them".
ns:Register("bagMark", "set", { group = "kind", order = SM.ORDER, x = 2, y = 2,
    build = function(m) return ns.bagIcons.KindRow(m, true) end,   -- (the icon's own border trimmed: it's small)
    wants = function(ctx) return ns.keepCorner.Wants(ctx, "set") end,
    paint = function(f, ctx)
        local p = ns.keepCorner.ForCtx(ctx)
        ns.bagIcons.PaintKind(f, p and p.icons or NONE, 15)
    end })

-- The tooltip names the set(s), for anything in your bags or bank that is in one.
ns:Register("itemTip", "gearSets", function(tooltip, link)
    if not (ns.db and ns.db.bags and ns.db.bags.enabled) then return end
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local sets = SM.For(id)
    if #sets == 0 then return end
    local KC, better = ns.keepCorner, {}
    local ok, v = pcall(KC.VerdictOf, link)
    for _, role in ipairs(ok and v and v.action == "keep" and KC.Better(v, sets) or NONE) do
        better[#better + 1] = { name = ns:RoleName(role), icon = ns:RoleIconPath(role) }
    end
    tooltip:AddLine(SM.TipText(sets, better), 0.6, 0.85, 1, true)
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
    local n, out = 0, {}
    for _ in pairs(idx or {}) do n = n + 1 end
    for _, s in ipairs(game) do if not ns.keepSets.SetKept(s.name) then out[#out + 1] = s.name end end
    return { "gear set marks: " .. api,
        string.format("  game sets read %d, their slots %d (values: %s); Flow's own sets %d; items with a set's mark %d; not counted, unticked: %s",
            #game, pieces, #types > 0 and table.concat(types, ", ") or "none", #SM.FlowSets(), n, #out > 0 and table.concat(out, ", ") or "none") }
end
