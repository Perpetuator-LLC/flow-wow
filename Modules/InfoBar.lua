-------------------------------------------------------------------------------
-- Flow - InfoBar.lua
-- The info bar: a full-width dark bar docked at the top of the screen (or the
-- bottom, or a free-floating bar you drag), in the spirit of Titan Panel. Each
-- item is a small icon and a short value ("21.8g"), laid out left to right,
-- measured so nothing overlaps, with a thin line between items. Some items
-- sit at the right end (the clock, at first).
--
-- You pick what it shows: right-click the bar for a tick per item, "Show
-- labels" and "Position"; right-click an item for its own options (label,
-- side, remove). Hover an item for its details. A click does a harmless UI
-- thing only (bags open, the clock's window, the friends list); the rest open
-- Flow Settings. A value the game won't give says "n/a", never a made-up zero.
--
-- Plain frames only (no secure template, nothing protected), and a hidden bar
-- reads nothing: its events and its timer stop with it.
-- /flow infobar [on|off|top|bottom|free|lock|unlock|reset|labels|nolabels|
--                font <8-24>|opacity <0-100>|show <items>|add <item>|remove <item>]
-------------------------------------------------------------------------------

local _, ns = ...
local IB = {}
ns.infoBar = IB

IB.TICK = 1                       -- seconds between the timed reads (clock, coords, fps, ...)
IB.SLOW = 15                      -- seconds between guild / friends refreshes
IB.DEFAULT = "gold bags durability xp clock"
IB.NOT_AVAILABLE = "n/a"
IB.FONT, IB.OPACITY = 12, 85
IB.ICON, IB.GAP, IB.PAD = 14, 4, 10   -- icon size, icon-to-text gap, room each side of a separator
IB.DOCKS = { top = true, bottom = true, free = true }

-- id, name (label, menu, tip), icon, side ("right" at first), class (only shown to that class).
IB.METRICS = {
    { id = "gold",       name = "Gold",           icon = "Interface\\Icons\\INV_Misc_Coin_01" },
    { id = "bags",       name = "Free bag slots", short = "Free", icon = "Interface\\Icons\\INV_Misc_Bag_07" },
    { id = "durability", name = "Durability",     icon = "Interface\\Icons\\Trade_BlackSmithing" },
    { id = "xp",         name = "Experience",     short = "XP", icon = "Interface\\Icons\\INV_Misc_Star_01" },
    { id = "rep",        name = "Reputation",     icon = "Interface\\Icons\\INV_Banner_01" },
    { id = "location",   name = "Location",       icon = "Interface\\Icons\\INV_Misc_Map_01" },
    { id = "hearth",     name = "Hearthstone",    icon = "Interface\\Icons\\INV_Misc_Rune_01" },
    { id = "ammo",       name = "Ammo",           icon = "Interface\\Icons\\INV_Ammo_Arrow_02", class = "HUNTER" },
    { id = "shards",     name = "Soul shards",    short = "Shards", icon = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02", class = "WARLOCK" },
    { id = "guild",      name = "Guild online",   short = "Guild", icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
    { id = "friends",    name = "Friends online", short = "Friends", icon = "Interface\\Icons\\INV_Letter_15" },
    { id = "fps",        name = "Frame rate",     short = "FPS", icon = "Interface\\Icons\\INV_Misc_Gear_01", side = "right" },
    { id = "latency",    name = "Latency",        icon = "Interface\\Icons\\INV_Misc_Gear_02", side = "right" },
    { id = "clock",      name = "Clock",          icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", side = "right" },
}
local BY_ID = {}
for _, m in ipairs(IB.METRICS) do BY_ID[m.id] = m end
IB.ALIAS = { experience = "xp", reputation = "rep", durab = "durability", bag = "bags", zone = "location",
    coords = "location", hearthstone = "hearth", shard = "shards", time = "clock", ping = "latency" }

-- The game events each one is read on; IB.TIMED ones on the timer too.
IB.EVENTS = {
    gold = { "PLAYER_MONEY" },
    bags = { "BAG_UPDATE_DELAYED" },
    durability = { "UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED" },
    xp = { "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP" },
    rep = { "UPDATE_FACTION" },
    location = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" },
    hearth = { "BAG_UPDATE_COOLDOWN", "HEARTHSTONE_BOUND" },
    ammo = { "BAG_UPDATE_DELAYED", "UNIT_INVENTORY_CHANGED" },
    shards = { "BAG_UPDATE_DELAYED" },
    guild = { "GUILD_ROSTER_UPDATE" },
    friends = { "FRIENDLIST_UPDATE" },
}
IB.TIMED = { clock = true, location = true, hearth = true, fps = true, latency = true }

local function db()
    ns.db.screen = ns.db.screen or {}
    return ns.db.screen
end
-- Other add-ons that already draw an info bar or panel: with one loaded, ours starts off
-- (the player can still turn it on). A saved choice always wins.
IB.OTHER_BARS = { "Titan", "TitanClassic", "ElvUI", "TukUI", "Bazooka", "ChocolateBar", "FuBar" }
-- Pure: isLoaded(name) says whether an add-on is loaded -> true when none of the others is.
function IB.DefaultOn(isLoaded)
    if type(isLoaded) ~= "function" then return true end
    for _, name in ipairs(IB.OTHER_BARS) do
        local ok, loaded = pcall(isLoaded, name)
        if ok and loaded then return false end
    end
    return true
end
local function addonLoaded(name)
    local CA = _G.C_AddOns
    local fn = (CA and CA.IsAddOnLoaded) or _G.IsAddOnLoaded
    return fn ~= nil and fn(name) and true or false
end
function IB.Shown()
    local saved = ns.db and ns.db.screen and ns.db.screen.infoBar
    if saved ~= nil then return saved == true end
    return IB.DefaultOn(addonLoaded)
end
local function finite(n) return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge end

-- Pure: one word -> an item id, or nil.
function IB.Id(word)
    if type(word) ~= "string" then return nil end
    word = word:lower()
    if BY_ID[word] then return word end
    return IB.ALIAS[word]
end

-- Pure: the chosen ids from a line of words, in the order given; unknown words and repeats left out.
function IB.Parse(s)
    local out, seen = {}, {}
    if type(s) ~= "string" then return out end
    for word in s:gmatch("[^%s,]+") do
        local id = IB.Id(word)
        if id and not seen[id] then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    return out
end
function IB.Chosen() return IB.Parse(ns.db and ns.db.screen and ns.db.screen.infoBarMetrics or IB.DEFAULT) end

-- Pure: the items a class can pick (ammo for hunters, shards for warlocks).
function IB.Available(class)
    local out = {}
    for _, m in ipairs(IB.METRICS) do
        if not m.class or m.class == class then out[#out + 1] = m.id end
    end
    return out
end

-- Pure: a list of ids with `id` added at the end or taken out; a new list.
function IB.With(list, id, on)
    local out = {}
    for _, x in ipairs(list or {}) do if x ~= id then out[#out + 1] = x end end
    if on and BY_ID[id] then out[#out + 1] = id end
    return out
end

-- Pure: the saved settings brought up to this version (once). The old small
-- strip/box (moved or not) becomes a docked top bar; "box" becomes free-floating.
function IB.Migrate(d)
    if type(d) ~= "table" or d.infoBarDock then return d end
    if d.infoBarLayout == "box" then d.infoBarDock = "free" else d.infoBarDock = "top" end
    d.infoBarLayout, d.infoBarSize = nil, nil
    if d.infoBarDock == "top" then d.infoBarPoint = nil end
    -- The clock joined the first items; an old saved list gets it once, at the right end.
    if type(d.infoBarMetrics) == "string" then
        d.infoBarMetrics = table.concat(IB.With(IB.Parse(d.infoBarMetrics), "clock", true), " ")
    end
    return d
end

-- Pure: which side an item sits on, from the saved choices and its default.
function IB.Side(id, sides)
    local s = type(sides) == "table" and sides[id]
    if s == "left" or s == "right" then return s end
    return BY_ID[id] and BY_ID[id].side or "left"
end

-- Pure helpers on the reads (each read is a plain table or number, or nil when unknown).
local function freeSlots(rows)
    if type(rows) ~= "table" then return nil end
    local free, total = 0, 0
    for _, r in ipairs(rows) do
        if type(r) == "table" and (r.family == nil or r.family == 0) then
            if not finite(r.free) or not finite(r.total) then return nil end
            free, total = free + r.free, total + r.total
        end
    end
    return free, total
end
local function worst(slots)
    if type(slots) ~= "table" then return nil end
    local low, at
    for slot, r in pairs(slots) do
        if type(r) == "table" and finite(r.cur) and finite(r.max) and r.max > 0 then
            local pct = math.floor(r.cur / r.max * 100)
            if low == nil or pct < low then low, at = pct, slot end
        end
    end
    return low, at
end
local function xpOk(v) return type(v) == "table" and finite(v.cur) and finite(v.max) and v.max > 0 end
local function xpPct(v) return math.floor(v.cur / v.max * 100) end
local function restPct(v)
    if not (finite(v.rested) and v.rested > 0) then return 0 end
    return math.floor(v.rested / v.max * 100)
end
local function repOk(v)
    return type(v) == "table" and type(v.name) == "string" and finite(v.min) and finite(v.max) and finite(v.value)
end
local function repPct(v)
    local width = v.max - v.min
    if width <= 0 then return 0 end
    return math.floor((v.value - v.min) / width * 100)
end
local function clockOk(v) return type(v) == "table" and finite(v.hour) and finite(v.minute) end
local function clock(v) return string.format("%02d:%02d", v.hour, v.minute) end
local function latencyOk(v) return type(v) == "table" and finite(v.home) and finite(v.world) end
-- The hearth read: { left = seconds, where = "Goldshire" }; a bare number is the time left.
local function hearthLeft(v) if type(v) == "table" then return v.left end return v end
local function hearthWhere(v) return type(v) == "table" and type(v.where) == "string" and v.where ~= "" and v.where or nil end
local function countOk(v) return finite(v) and v >= 0 end
local function onlineOk(v) return type(v) == "table" and finite(v.online) and finite(v.total) end

-- Pure: x, y (0..1) as "45.2, 61.0".
function IB.Coords(x, y)
    if not (finite(x) and finite(y)) or (x == 0 and y == 0) then return nil end
    return string.format("%.1f, %.1f", x * 100, y * 100)
end

-- An item's short value.
local VALUE = {
    gold = function(v) if finite(v) and v >= 0 then return ns.Money(v) end end,
    bags = function(v) local free = freeSlots(v); if free then return tostring(free) end end,
    durability = function(v) local low = worst(v); if low then return low .. "%" end end,
    xp = function(v)
        if not xpOk(v) then return nil end
        local r = restPct(v)
        if r > 0 then return xpPct(v) .. "% |cff4fa0ff+" .. r .. "%|r" end
        return xpPct(v) .. "%"
    end,
    rep = function(v)
        if v == false then return "None" end
        if repOk(v) then return v.name .. " " .. repPct(v) .. "%" end
    end,
    location = function(v)
        if type(v) ~= "table" or type(v.zone) ~= "string" or v.zone == "" then return nil end
        local c = IB.Coords(v.x, v.y)
        if c then return v.zone .. " (" .. c .. ")" end
        return v.zone
    end,
    clock = function(v) if clockOk(v) then return clock(v) end end,
    hearth = function(v)
        local left = hearthLeft(v)
        if not finite(left) or left < 0 then return hearthWhere(v) end
        if left == 0 then return hearthWhere(v) or "Ready" end
        return math.ceil(left / 60) .. " min"
    end,
    ammo = function(v) if countOk(v) then return tostring(v) end end,
    shards = function(v) if countOk(v) then return tostring(v) end end,
    guild = function(v)
        if v == false then return "No guild" end
        if onlineOk(v) then return tostring(v.online) end
    end,
    friends = function(v) if onlineOk(v) then return v.online .. "/" .. v.total end end,
    fps = function(v) if finite(v) and v >= 0 then return math.floor(v) .. " fps" end end,
    latency = function(v) if latencyOk(v) then return v.world .. " ms" end end,
}

-- The main line in an item's tip.
local DETAIL = {
    gold = function(v) if finite(v) and v >= 0 then return "Gold: " .. ns.Money(v) end end,
    bags = function(v)
        local free, total = freeSlots(v)
        if free then return "Free bag slots: " .. free .. " of " .. total end
    end,
    durability = function(v)
        local low = worst(v)
        if low then return "Durability: " .. low .. "% on the most worn item" end
    end,
    xp = function(v)
        if not xpOk(v) then return nil end
        local rested = finite(v.rested) and v.rested > 0 and ("rested " .. v.rested) or "not rested"
        return string.format("Experience: %d / %d (%d%%), %s", v.cur, v.max, xpPct(v), rested)
    end,
    rep = function(v)
        if v == false then return "Reputation: No faction watched" end
        if not repOk(v) then return nil end
        local parts = { v.name }
        if type(v.label) == "string" then parts[#parts + 1] = v.label end
        parts[#parts + 1] = string.format("%d / %d", v.value - v.min, v.max - v.min)
        return "Reputation: " .. table.concat(parts, ", ")
    end,
    location = function(v)
        if type(v) ~= "table" or type(v.zone) ~= "string" or v.zone == "" then return nil end
        local sub = type(v.sub) == "string" and v.sub ~= "" and v.sub ~= v.zone and (", " .. v.sub) or ""
        return "Location: " .. v.zone .. sub
    end,
    clock = function(v)
        if not clockOk(v) then return nil end
        return (v.isLocal and "Local time: " or "Server time: ") .. clock(v)
    end,
    hearth = function(v)
        local left = hearthLeft(v)
        if not finite(left) or left < 0 then return nil end
        if left == 0 then return "Hearthstone: ready" end
        return "Hearthstone: " .. math.ceil(left / 60) .. " min"
    end,
    ammo = function(v) if countOk(v) then return "Ammo: " .. v end end,
    shards = function(v) if countOk(v) then return "Soul shards: " .. v end end,
    guild = function(v)
        if v == false then return "Guild: not in a guild" end
        if onlineOk(v) then return "Guild: " .. v.online .. " of " .. v.total .. " online" end
    end,
    friends = function(v) if onlineOk(v) then return "Friends: " .. v.online .. " of " .. v.total .. " online" end end,
    fps = function(v) if finite(v) and v >= 0 then return "Frame rate: " .. math.floor(v) .. " fps" end end,
    latency = function(v)
        if latencyOk(v) then return "Latency: home " .. v.home .. " ms, world " .. v.world .. " ms" end
    end,
}

-- More lines in the tip (session change, the most worn item, xp to go, ...).
local SLOT_NAMES = { [1] = "Head", [3] = "Shoulders", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
    [9] = "Wrist", [10] = "Hands", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }
local EXTRA = {
    gold = function(v, ctx)
        if not (finite(v) and ctx and finite(ctx.goldStart)) then return {} end
        local d = v - ctx.goldStart
        return { "This session: " .. (d >= 0 and "+" or "") .. ns.Money(d) }
    end,
    durability = function(v)
        local low, at = worst(v)
        if not low then return {} end
        return { "Most worn: " .. (SLOT_NAMES[at] or ("slot " .. tostring(at))) }
    end,
    xp = function(v)
        if not xpOk(v) then return {} end
        local out = { "To next level: " .. (v.max - v.cur) }
        if restPct(v) > 0 then out[#out + 1] = "Rested: " .. restPct(v) .. "% of a level (double xp from kills)" end
        return out
    end,
    location = function(v)
        if type(v) ~= "table" then return {} end
        local c = IB.Coords(v.x, v.y)
        return { c and ("Coordinates: " .. c) or "Coordinates: not available here" }
    end,
    hearth = function(v)
        local w = hearthWhere(v)
        return w and { "Set to: " .. w } or {}
    end,
}

-- What a click does, said in the tip (only items with a harmless action).
IB.CLICKS = { bags = "Click: open your bags", clock = "Click: the clock window",
    friends = "Click: the friends list", guild = "Click: the guild list" }
IB.CLICK = "Click: Flow Settings"
IB.RIGHT_CLICK = "Right-click: this item's options"

-- Pure: the tip's main line for one item; "<name>: not available" when it can't be read.
function IB.Detail(id, v)
    local m, fn = BY_ID[id], DETAIL[id]
    if not m then return nil end
    local ok, s = pcall(fn, v)
    if ok and type(s) == "string" then return s end
    return m.name .. ": not available"
end

-- Pure: an item's whole tip: { title, lines... }, the click lines last.
function IB.ItemTip(id, v, ctx)
    local m = BY_ID[id]
    if not m then return {} end
    local lines = { m.name, IB.Detail(id, v) }
    local fn = EXTRA[id]
    if fn then
        local ok, more = pcall(fn, v, ctx)
        if ok and type(more) == "table" then for _, s in ipairs(more) do lines[#lines + 1] = s end end
    end
    lines[#lines + 1] = IB.CLICKS[id] or IB.CLICK
    lines[#lines + 1] = IB.RIGHT_CLICK
    return lines
end

-- Pure: the tips of several items, one after another (the old whole-bar tip).
function IB.Tip(ids, values)
    local lines = {}
    if type(values) ~= "table" then values = {} end
    for _, id in ipairs(ids or {}) do lines[#lines + 1] = IB.Detail(id, values[id]) end
    lines[#lines + 1] = IB.CLICK
    return lines
end

-- Pure: one tile per chosen item, in order: { id, icon, label, text, available, side }.
-- One that can't be read keeps its tile and says "n/a", so nothing goes missing silently.
function IB.Tiles(ids, values, sides)
    local out = {}
    if type(values) ~= "table" then values = {} end
    for _, id in ipairs(ids or {}) do
        local m, fn = BY_ID[id], VALUE[id]
        if m and fn then
            local ok, s = pcall(fn, values[id])
            local tile = { id = id, icon = m.icon, label = m.short or m.name, available = false,
                text = IB.NOT_AVAILABLE, side = IB.Side(id, sides) }
            if ok and type(s) == "string" then tile.text, tile.available = s, true end
            out[#out + 1] = tile
        end
    end
    return out
end

-- Pure: an item's width from its text's width: icon, gap, text.
function IB.ItemWidth(textWidth, icon)
    icon = icon or IB.ICON
    return icon + IB.GAP + math.ceil(tonumber(textWidth) or 0)
end

-- Pure: where each item goes in a bar `barW` wide.
--   items: { { w = width, side = "left"|"right" }, ... } in the chosen order.
--   -> spots (x of each item's left edge, or false when it doesn't fit), seps (x of each separator),
--      used (the width the items take; a free bar is sized to it).
-- Left items run from the left edge, right items end at the right edge (the
-- first right item rightmost-but-last, so the chosen order reads left to
-- right); a separator stands halfway in each gap. A left item that would run
-- into the right ones is dropped (false), never drawn over them.
function IB.Layout(items, barW, pad)
    pad = pad or IB.PAD
    local spots, seps = {}, {}
    local lefts, rights = {}, {}
    for i, it in ipairs(items or {}) do
        if it.side == "right" then rights[#rights + 1] = i else lefts[#lefts + 1] = i end
    end
    local function sumW(list)
        local s = 0
        for k, i in ipairs(list) do s = s + items[i].w + (k > 1 and 2 * pad or 0) end
        return s
    end
    local used = pad + sumW(lefts) + sumW(rights) + pad + ((#lefts > 0 and #rights > 0) and 2 * pad or 0)
    barW = finite(barW) and barW or used
    -- Right side, from the right edge inward, kept in the chosen order.
    local x = barW - pad - sumW(rights)
    local rightStart = x
    for k, i in ipairs(rights) do
        if k > 1 then seps[#seps + 1] = x - pad end
        spots[i] = x
        x = x + items[i].w + 2 * pad
    end
    x = pad
    local stop = (#rights > 0) and (rightStart - 2 * pad) or (barW - pad)
    for k, i in ipairs(lefts) do
        if x + items[i].w > stop then
            spots[i] = false
        else
            if k > 1 then seps[#seps + 1] = x - pad end
            spots[i] = x
            x = x + items[i].w + 2 * pad
        end
    end
    if #lefts > 0 and #rights > 0 and spots[lefts[1]] then seps[#seps + 1] = rightStart - pad end
    return spots, seps, used
end

-- Pure: a number clamped into [lo, hi], or the default when it isn't one.
function IB.Clamp(v, lo, hi, default)
    v = tonumber(v)
    if not v then return default end
    return math.max(lo, math.min(hi, math.floor(v + 0.5)))
end

-------------------------------------------------------------------------------
-- The game reads. Each returns nil when the game won't say.
-------------------------------------------------------------------------------
local A = function(v) return ns.api and ns.api.Safe and ns.api.Safe(v) or v end
local SHARD_ITEM = 6265
local READ = {
    gold = function() return GetMoney and A(GetMoney()) end,
    bags = function()
        local get = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
        local size = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
        if not (get and size) then return nil end
        local rows = {}
        for bag = 0, 4 do
            local free, family = get(bag)
            rows[#rows + 1] = { free = A(free), family = A(family), total = A(size(bag)) }
        end
        return rows
    end,
    durability = function()
        if not GetInventoryItemDurability then return nil end
        local out = {}
        for slot = 1, 19 do
            local cur, max = GetInventoryItemDurability(slot)
            if cur and max then out[slot] = { cur = A(cur), max = A(max) } end
        end
        return out
    end,
    xp = function()
        if not (UnitXP and UnitXPMax) then return nil end
        return { cur = A(UnitXP("player")), max = A(UnitXPMax("player")), rested = GetXPExhaustion and A(GetXPExhaustion()) }
    end,
    rep = function()
        if not GetWatchedFactionInfo then return nil end
        local name, standing, min, max, value = GetWatchedFactionInfo()
        if not name then return false end
        local label = standing and _G["FACTION_STANDING_LABEL" .. tostring(standing)]
        return { name = name, label = type(label) == "string" and label or nil, min = A(min), max = A(max), value = A(value) }
    end,
    location = function()
        if not GetZoneText then return nil end
        local v = { zone = GetZoneText(), sub = GetSubZoneText and GetSubZoneText() }
        if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
            local map = C_Map.GetBestMapForUnit("player")
            local pos = map and C_Map.GetPlayerMapPosition(map, "player")
            if pos and pos.GetXY then v.x, v.y = pos:GetXY() end
        end
        return v
    end,
    clock = function()
        if db().infoBarClockLocal then
            local t = date("*t")
            return { hour = t.hour, minute = t.min, isLocal = true }
        end
        if not GetGameTime then return nil end
        local h, m = GetGameTime()
        return { hour = A(h), minute = A(m) }
    end,
    hearth = function()
        return { left = ns.hearth and ns.hearth.CooldownLeft and ns.hearth:CooldownLeft(),
            where = GetBindLocation and GetBindLocation() }
    end,
    ammo = function()
        if not (GetInventorySlotInfo and GetInventoryItemCount) then return nil end
        local slot = GetInventorySlotInfo("AmmoSlot")
        if not slot then return nil end
        return A(GetInventoryItemCount("player", slot))
    end,
    shards = function() return GetItemCount and A(GetItemCount(SHARD_ITEM)) end,
    guild = function()
        if not (IsInGuild and GetNumGuildMembers) then return nil end
        if not IsInGuild() then return false end
        local total, a, b = GetNumGuildMembers()
        return { total = A(total), online = A(b or a) }
    end,
    friends = function()
        if C_FriendList and C_FriendList.GetNumFriends then
            return { total = A(C_FriendList.GetNumFriends()), online = A(C_FriendList.GetNumOnlineFriends()) }
        end
        if GetNumFriends then
            local total, online = GetNumFriends()
            return { total = A(total), online = A(online) }
        end
    end,
    fps = function() return GetFramerate and A(GetFramerate()) end,
    latency = function()
        if not GetNetStats then return nil end
        local _, _, home, world = GetNetStats()
        return { home = A(home), world = A(world) }
    end,
}

-- Harmless clicks: plain UI windows, none protected.
local CLICK = {
    bags = function()
        if ToggleAllBags then ToggleAllBags() elseif OpenAllBags then OpenAllBags() end
        return true
    end,
    clock = function()
        if ToggleTimeManager then ToggleTimeManager(); return true end
        if ToggleCalendar then ToggleCalendar(); return true end
    end,
    friends = function() if ToggleFriendsFrame then ToggleFriendsFrame(1); return true end end,
    guild = function() if ToggleFriendsFrame then ToggleFriendsFrame(3); return true end end,
}

-------------------------------------------------------------------------------
-- The bar
-------------------------------------------------------------------------------
local bar
local values, ids = {}, {}
local items, sepTex = {}, {}
local ctx = {}                     -- goldStart: the gold at the first read this session
local QUIET = "|cffa8a8a8"

local function read(id)
    local ok, v = pcall(READ[id])
    if ok then values[id] = v else values[id] = nil end
    if id == "gold" and ctx.goldStart == nil and finite(values.gold) then ctx.goldStart = values.gold end
end

local function dock()
    local d = db().infoBarDock
    return IB.DOCKS[d] and d or "top"
end
local function labelOn(id)
    local d = db()
    if type(d.infoBarLabel) == "table" and d.infoBarLabel[id] ~= nil then return d.infoBarLabel[id] end
    return d.infoBarLabels == true
end
local function fontSize() return IB.Clamp(db().infoBarFont, 8, 24, IB.FONT) end

local function setFont(fs)
    local path, _, flags = fs:GetFont()
    if path then fs:SetFont(path, fontSize(), flags) end
end

local function showTip(btn)
    GameTooltip:SetOwner(btn, dock() == "bottom" and "ANCHOR_TOP" or "ANCHOR_BOTTOM")
    for i, line in ipairs(IB.ItemTip(btn.id, values[btn.id], ctx)) do
        if i == 1 then GameTooltip:SetText(line, 1, 0.82, 0)
        elseif line == IB.RIGHT_CLICK or line == IB.CLICK or line == IB.CLICKS[btn.id] then GameTooltip:AddLine(line, 0.5, 0.8, 1)
        else GameTooltip:AddLine(line, 0.95, 0.95, 0.95) end
    end
    GameTooltip:Show()
end

local openItemMenu, openBarMenu   -- set below

local function itemAt(i)
    local it = items[i]
    if it then return it end
    it = CreateFrame("Button", nil, bar)
    it:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    it.icon = it:CreateTexture(nil, "ARTWORK")
    it.icon:SetSize(IB.ICON, IB.ICON)
    it.icon:SetPoint("LEFT", it, "LEFT", 0, 0)
    it.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    it.text = it:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    it.text:SetPoint("LEFT", it.icon, "RIGHT", IB.GAP, 0)
    it.text:SetJustifyH("LEFT")
    it:SetScript("OnEnter", showTip)
    it:SetScript("OnLeave", function() GameTooltip:Hide() end)
    it:SetScript("OnClick", function(self, button)
        GameTooltip:Hide()
        if button == "RightButton" then openItemMenu(self.id); return end
        local fn = CLICK[self.id]
        if not (fn and fn()) and ns.settings and ns.settings.Open then ns.settings:Open() end
    end)
    -- Drag the free bar by its items too.
    it:RegisterForDrag("LeftButton")
    it:SetScript("OnDragStart", function() if bar:GetScript("OnDragStart") then bar:GetScript("OnDragStart")(bar) end end)
    it:SetScript("OnDragStop", function() if bar:GetScript("OnDragStop") then bar:GetScript("OnDragStop")(bar) end end)
    items[i] = it
    return it
end

local function sepAt(i)
    local s = sepTex[i]
    if s then return s end
    s = bar:CreateTexture(nil, "BORDER")
    s:SetColorTexture(1, 1, 1, 0.18)
    s:SetWidth(1)
    sepTex[i] = s
    return s
end

local function barHeight() return math.max(IB.ICON, fontSize()) + 8 end

local function render()
    if not bar then return end
    local list = IB.Tiles(ids, values, db().infoBarSide)
    local specs = {}
    for i, tile in ipairs(list) do
        local it = itemAt(i)
        it.id = tile.id
        setFont(it.text)
        local text = tile.text
        if labelOn(tile.id) then text = text .. " " .. QUIET .. tile.label .. "|r" end
        it.text:SetText(text)
        if tile.available then it.text:SetTextColor(1, 1, 1, 1) else it.text:SetTextColor(0.6, 0.6, 0.6, 1) end
        it.icon:SetTexture(tile.icon)
        it.icon:SetDesaturated(not tile.available)
        specs[i] = { w = IB.ItemWidth(it.text:GetStringWidth()), side = tile.side }
    end
    local h = barHeight()
    local free = dock() == "free"
    local _, _, used = IB.Layout(specs, nil)
    if free then bar:SetWidth(math.max(60, used)) end
    bar:SetHeight(h)
    local spots, seps = IB.Layout(specs, bar:GetWidth())
    for i, spec in ipairs(specs) do
        local it = items[i]
        it:ClearAllPoints()
        if spots[i] then
            it:SetPoint("LEFT", bar, "LEFT", spots[i], 0)
            it:SetSize(spec.w, h)
            it:Show()
        else
            it:Hide()
        end
    end
    for i = #list + 1, #items do items[i]:Hide() end
    for i, x in ipairs(seps) do
        local s = sepAt(i)
        s:ClearAllPoints()
        s:SetPoint("TOP", bar, "TOPLEFT", x, -4)
        s:SetPoint("BOTTOM", bar, "BOTTOMLEFT", x, 4)
        s:Show()
    end
    for i = #seps + 1, #sepTex do sepTex[i]:Hide() end
end

-- Docked at the top, the bar pushes the minimap and the buffs down by its height, the way Titan
-- Panel does ("The info bar is blocking the minimap zone title"). Only frames still on their own
-- place at the top of the screen are moved, never one another add-on has put somewhere else, and
-- never in a fight. Off by default now (the bar is behind everything); /flow infobar push on turns it on.
IB.PUSHED = { "MinimapCluster", "BuffFrame", "PlayerFrame", "TargetFrame", "QuestWatchFrame",
    "ObjectiveTrackerFrame", "Questie_BaseFrame", "DurabilityFrame" }
local pushedFrom = {}   -- name -> { point, rel, relPoint, x, y } as the game had it
local pushWaiting
-- Pure: the y a pushed frame gets. -> number
function IB.PushedY(y, barH, on) return on and (y - barH) or y end
-- Off unless asked for: the bar sits on the lowest layer (BACKGROUND), so the minimap and every other
-- frame draw over it and nothing needs moving. (infoBarPushOn is a new key: an old saved push is dropped.)
local function pushOn() return db().infoBarPushOn == true and IB.Shown() and dock() == "top" end
local applyPush
applyPush = function()
    if InCombatLockdown and InCombatLockdown() then
        if not pushWaiting then
            pushWaiting = CreateFrame("Frame")
            pushWaiting:SetScript("OnEvent", function(self)
                self:UnregisterAllEvents(); applyPush() end)
        end
        pushWaiting:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local on, h = pushOn(), barHeight()
    for _, name in ipairs(IB.PUSHED) do
        local f = _G[name]
        if f and f.GetPoint and f:GetNumPoints() == 1 then
            local p, rel, rp, x, y = f:GetPoint(1)
            local was = pushedFrom[name]
            if not was then
                if rel == UIParent and type(p) == "string" and p:find("^TOP") and finite(x) and finite(y) then
                    was = { p, rp, x, y }; pushedFrom[name] = was
                end
            elseif not (rel == UIParent and p == was[1]) then
                was = nil; pushedFrom[name] = nil   -- (someone else moved it: leave it be)
            end
            if was then
                f:ClearAllPoints()
                f:SetPoint(was[1], UIParent, was[2], was[3], IB.PushedY(was[4], h, on))
            end
        end
    end
end
IB._applyPush = function() applyPush() end   -- (tests)
if hooksecurefunc and type(UIParent_ManageFramePositions) == "function" then
    hooksecurefunc("UIParent_ManageFramePositions", function() if bar then applyPush() end end)
end

local function place()
    local d = db()
    local where = dock()
    bar:ClearAllPoints()
    if where == "top" then
        bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
        bar:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
    elseif where == "bottom" then
        bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
        bar:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
    else
        local p = d.infoBarPoint
        if type(p) == "table" and type(p[1]) == "string" and finite(p[3]) and finite(p[4]) then
            bar:SetPoint(p[1], UIParent, p[2] or p[1], p[3], p[4])
        else
            bar:SetPoint("TOP", UIParent, "TOP", 0, -20)
        end
    end
    local a = IB.Clamp(d.infoBarOpacity, 0, 100, IB.OPACITY) / 100
    bar.bg:SetColorTexture(0.06, 0.06, 0.08, a)
    bar.shade:SetColorTexture(1, 1, 1, 0.04 * a)
    -- The gold-ish edge sits on the side facing the screen.
    bar.edgeTop:SetShown(where ~= "top")
    bar.edgeBottom:SetShown(where ~= "bottom")
    applyPush()
end

local function build()
    if bar then return bar end
    bar = CreateFrame("Frame", "FlowInfoBar", UIParent)
    bar:SetFrameStrata("BACKGROUND")   -- the lowest thing on screen: everything else draws over it
    bar:SetFrameLevel(0)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetHeight(barHeight())
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints(bar)
    -- A faint lighter top half: a soft two-tone look without a gradient call.
    bar.shade = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    bar.shade:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    bar.shade:SetPoint("BOTTOMRIGHT", bar, "RIGHT", 0, 0)
    local function edge(a, b)
        local t = bar:CreateTexture(nil, "BORDER")
        t:SetPoint(a, bar, a, 0, 0)
        t:SetPoint(b, bar, b, 0, 0)
        t:SetHeight(1)
        t:SetColorTexture(0.75, 0.6, 0.25, 0.7)
        return t
    end
    bar.edgeTop = edge("TOPLEFT", "TOPRIGHT")
    bar.edgeBottom = edge("BOTTOMLEFT", "BOTTOMRIGHT")

    bar:SetScript("OnDragStart", function(self)
        if dock() ~= "free" or db().infoBarLocked then return end
        self:StartMoving()
    end)
    bar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if dock() ~= "free" then return end
        self:SetUserPlaced(false)
        local a, _, r, x, y = self:GetPoint(1)
        if a then db().infoBarPoint = { a, r or a, x, y } end
    end)
    bar:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then openBarMenu() end
    end)

    -- Each item on its own events; the timed ones on the timer, only while shown.
    bar:SetScript("OnEvent", function(_, event)
        for _, id in ipairs(ids) do
            for _, ev in ipairs(IB.EVENTS[id] or {}) do
                if ev == event then read(id) end
            end
        end
        render()
    end)
    local acc, slow = 0, IB.SLOW
    ns.perf.SetOnUpdate(bar, function(_, dt)
        acc, slow = acc + (dt or 0), slow + (dt or 0)
        if acc < IB.TICK then return end
        acc = 0
        local any = false
        for _, id in ipairs(ids) do
            if IB.TIMED[id] then read(id); any = true end
            -- The guild list only updates when asked; ask now and then (a plain request).
            if slow >= IB.SLOW and id == "guild" then
                if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
            end
        end
        if slow >= IB.SLOW then slow = 0 end
        if any then render() end
    end)
    return bar
end

-- Everything follows the saved choices: shown or not, which items, the look.
function IB.Refresh()
    if not IB.Shown() then
        if bar then
            bar:UnregisterAllEvents()
            bar:Hide()
            applyPush()   -- (puts the minimap and buffs back)
        end
        values = {}
        return
    end
    IB.Migrate(db())
    build()
    ids = IB.Chosen()
    local _, class = UnitClass("player")
    local allowed = {}
    for _, id in ipairs(IB.Available(class)) do allowed[id] = true end
    local kept = {}
    for _, id in ipairs(ids) do if allowed[id] then kept[#kept + 1] = id end end
    ids = kept
    values = {}
    bar:UnregisterAllEvents()
    local seen = {}
    for _, id in ipairs(ids) do
        for _, ev in ipairs(IB.EVENTS[id] or {}) do
            if not seen[ev] then seen[ev] = true; pcall(bar.RegisterEvent, bar, ev) end
        end
        read(id)
    end
    place()
    render()
    bar:Show()
end

local function setChosen(list)
    db().infoBarMetrics = table.concat(list, " ")
    IB.Refresh()
end
function IB.SetItem(id, on) setChosen(IB.With(IB.Chosen(), id, on)) end
local function isChosen(id)
    for _, x in ipairs(IB.Chosen()) do if x == id then return true end end
    return false
end

-- The bar's right-click menu: a tick per item, labels, position, lock.
local function barRows()
    local _, class = UnitClass("player")
    local rows = { { title = true, text = "Info bar: items" } }
    for _, id in ipairs(IB.Available(class)) do
        rows[#rows + 1] = { text = BY_ID[id].name, checked = isChosen(id), stay = true,
            func = function() IB.SetItem(id, not isChosen(id)) end }
    end
    local d = db()
    rows[#rows + 1] = { title = true, text = "Look" }
    rows[#rows + 1] = { text = "Show labels", checked = d.infoBarLabels == true, stay = true,
        func = function() d.infoBarLabels = not d.infoBarLabels; d.infoBarLabel = nil; IB.Refresh() end }
    rows[#rows + 1] = { text = "Clock: local time", checked = d.infoBarClockLocal == true, stay = true,
        func = function() d.infoBarClockLocal = not d.infoBarClockLocal; IB.Refresh() end }
    rows[#rows + 1] = { title = true, text = "Position" }
    for _, p in ipairs({ { "top", "Docked at the top" }, { "bottom", "Docked at the bottom" }, { "free", "Free (drag it)" } }) do
        rows[#rows + 1] = { text = p[2], radio = true, checked = dock() == p[1], stay = true,
            func = function() d.infoBarDock = p[1]; IB.Refresh() end }
    end
    rows[#rows + 1] = { text = "Lock the free bar", checked = d.infoBarLocked == true, stay = true,
        func = function() d.infoBarLocked = not d.infoBarLocked end }
    rows[#rows + 1] = { text = "Hide the info bar", func = function() d.infoBar = false; IB.Refresh() end }
    return rows
end
openBarMenu = function()
    if ns.menu and ns.menu.Open then ns.menu:Open(barRows()) end
end
openItemMenu = function(id)
    if not (ns.menu and ns.menu.Open) then return end
    local d = db()
    local rows = { { title = true, text = BY_ID[id].name },
        { text = "Show label", checked = labelOn(id), stay = true, func = function()
            d.infoBarLabel = type(d.infoBarLabel) == "table" and d.infoBarLabel or {}
            d.infoBarLabel[id] = not labelOn(id)
            IB.Refresh()
        end },
        { text = "On the right side", checked = IB.Side(id, d.infoBarSide) == "right", stay = true, func = function()
            d.infoBarSide = type(d.infoBarSide) == "table" and d.infoBarSide or {}
            d.infoBarSide[id] = IB.Side(id, d.infoBarSide) == "right" and "left" or "right"
            IB.Refresh()
        end },
        { text = "Remove from the bar", func = function() IB.SetItem(id, false) end },
    }
    for _, r in ipairs(barRows()) do rows[#rows + 1] = r end
    ns.menu:Open(rows)
end

ns:On("PLAYER_LOGIN", function() pcall(IB.Refresh) end)

-- Flow Settings: the bar itself, its position, labels, the lock, and one tick per item.
if ns.settings and ns.settings.AddCheck then
    local SYN = { "info", "bar", "titan", "panel", "gold", "bags", "durability", "experience", "xp", "reputation",
        "clock", "fps", "latency", "hearthstone", "location", "coordinates", "ammo", "shards", "guild", "friends" }
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Info bar", editMode = true, frame = "FlowInfoBar",
        tip = "A dark bar across the top of the screen with the items you pick (gold, bag space, durability, experience, the clock at first). Right-click it to pick items and its position; hover an item for details.",
        synonyms = SYN,
        get = function() return IB.Shown() end,
        set = function(on) db().infoBar = on and true or false; IB.Refresh() end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Info bar at the bottom", synonyms = SYN,
        tip = "Docked along the bottom of the screen instead of the top.",
        get = function() return dock() == "bottom" end,
        set = function(on) db().infoBarDock = on and "bottom" or "top"; IB.Refresh() end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Info bar free-floating", synonyms = SYN,
        tip = "A short bar you drag where you like, instead of one docked across the screen.",
        get = function() return dock() == "free" end,
        set = function(on) db().infoBarDock = on and "free" or "top"; IB.Refresh() end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Info bar: show labels", synonyms = SYN,
        tip = "\"21.8g Gold\" instead of \"21.8g\". Right-click an item to set it for that item alone.",
        get = function() return db().infoBarLabels == true end,
        set = function(on) local d = db(); d.infoBarLabels = on and true or false; d.infoBarLabel = nil; IB.Refresh() end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Lock the info bar", synonyms = SYN,
        tip = "Locked, a free-floating bar isn't moved.",
        get = function() return db().infoBarLocked == true end,
        set = function(on) db().infoBarLocked = on and true or false end,
    })
    for _, m in ipairs(IB.METRICS) do
        local id = m.id
        ns.settings:AddCheck({
            group = "screen", topic = "general.windows", label = "Info bar shows: " .. m.name, synonyms = SYN,
            tip = m.class and ("Only for a " .. m.class:lower() .. ".") or nil,
            get = function() return isChosen(id) end,
            set = function(on) IB.SetItem(id, on) end,
        })
    end
end

ns.commands.infobar = function(arg)
    arg = (arg or ""):lower()
    local d = db()
    IB.Migrate(d)
    local word, rest = arg:match("^(%S*)%s*(.-)%s*$")
    local bad
    if word == "on" or word == "off" then d.infoBar = (word == "on")
    elseif IB.DOCKS[word] then d.infoBarDock = word
    elseif word == "box" or word == "strip" then d.infoBarDock = (word == "box") and "free" or "top"
    elseif word == "lock" or word == "unlock" then d.infoBarLocked = (word == "lock")
    elseif word == "labels" or word == "nolabels" then d.infoBarLabels = (word == "labels"); d.infoBarLabel = nil
    elseif word == "font" then d.infoBarFont = IB.Clamp(rest, 8, 24, IB.FONT)
    elseif word == "opacity" then d.infoBarOpacity = IB.Clamp(rest, 0, 100, IB.OPACITY)
    elseif word == "show" and #IB.Parse(rest) > 0 then d.infoBarMetrics = table.concat(IB.Parse(rest), " ")
    elseif word == "add" or word == "remove" then
        local id = IB.Id(rest)
        if id then d.infoBarMetrics = table.concat(IB.With(IB.Chosen(), id, word == "add"), " ") else bad = rest end
    elseif word == "reset" then d.infoBarPoint, d.infoBarDock = nil, "top"
    elseif word == "push" then d.infoBarPushOn = (rest == "on")
    end
    IB.Refresh()
    local names = {}
    for _, m in ipairs(IB.METRICS) do names[#names + 1] = m.id end
    if bad then ns:Print("info bar: no item called \"" .. bad .. "\".") end
    ns:Print(string.format("info bar: %s, %s%s, text %d, background %d%%, showing: %s. /flow infobar on, off, top, bottom, free, lock, unlock, reset, labels, nolabels, font <8-24>, opacity <0-100>, add <item>, remove <item>, show <items>. Items: %s",
        IB.Shown() and "on" or "off", dock(), d.infoBarLocked and ", locked" or "",
        IB.Clamp(d.infoBarFont, 8, 24, IB.FONT), IB.Clamp(d.infoBarOpacity, 0, 100, IB.OPACITY),
        table.concat(IB.Chosen(), " "), table.concat(names, " ")))
end
