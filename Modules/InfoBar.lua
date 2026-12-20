-------------------------------------------------------------------------------
-- Flow - InfoBar.lua
-- Flow Top Bar: a full-width dark bar docked at the top of the screen (or the
-- bottom, or a free-floating bar you drag), in the spirit of Titan Panel. Each
-- item is a small icon and a short value ("21.8g"), laid out left to right,
-- measured so nothing overlaps, with a thin line between items. Some items
-- sit at the right end (the clock, at first).
--
-- OFF unless you turn it on (Flow Settings, On your screen; /flow infobar on):
-- nobody has checked it in the game yet. While it's off there is no frame, no
-- event, no timer and nothing saved.
--
-- The items are a registry, so another file adds one without touching this one:
--   ns:Register("infoBarItem", "gold", {
--       name = "Gold", short = nil, icon = "Interface\\Icons\\...", order = 10,
--       side = "right" (optional: where it sits at first), class = "HUNTER" (optional),
--       alias = { "money" } (other words for it in /flow infobar),
--       events = { "PLAYER_MONEY" }, timed = true (read again every second),
--       ask = fn, askEvery = 15 (something to request now and then, while chosen),
--       read = function() return <a plain value, nil = the game won't say> end,
--       value = function(v, ctx) return "21.8g" end,       -- nil = "n/a"
--       detail = function(v, ctx) return "Gold: 21.8g" end, -- the tip's main line
--       extra = function(v, ctx) return { "more tip lines" } end })
-- Every one of an item's functions runs in a pcall: one that fails says "n/a"
-- and the rest of the bar carries on. A value the game hides (a secret) is
-- unknown: "n/a", never a made-up zero.
--
-- Click an item (either button) for its options; right-click the bar for a tick
-- per item, labels and where it sits. Hover an item for its details.
-- /flow infobar [on|off|top|bottom|free|lock|unlock|reset|labels|nolabels|
--                push on|off|font <8-24>|opacity <0-100>|show <items>|add <item>|remove <item>]
-------------------------------------------------------------------------------

local _, ns = ...
local IB = {}
ns.infoBar = IB

IB.NAME = "Flow Top Bar"
IB.TICK = 1                       -- seconds between the timed reads (clock, coords, fps, ...)
IB.SLOW = 15                      -- the least seconds between two requests of one item (the guild list)
IB.DEFAULT = "gold bags durability xp clock"
IB.NOT_AVAILABLE = "n/a"
IB.NOT_CHECKED = "(not checked in game yet)"
IB.FONT, IB.OPACITY = 12, 85
IB.ICON, IB.GAP, IB.PAD = 14, 4, 10   -- icon size, icon-to-text gap, room each side of a separator
IB.DOCKS = { top = true, bottom = true, free = true }
IB.DOCK_NAMES = { { "top", "Docked at the top" }, { "bottom", "Docked at the bottom" }, { "free", "Free (drag it)" } }

-- The saved choices, account-wide (ns.db.screen.infoBar*). saved(): to read, and never
-- makes anything; db(): to write.
local NONE = {}
local function saved() return ns.db and ns.db.screen or NONE end
local function db()
    ns.db.screen = ns.db.screen or {}
    return ns.db.screen
end
-- Shown only when you turned it on.
function IB.Shown() return saved().infoBar == true end

-- What the game hides is unknown (nil), and so is anything that isn't a plain number or word.
local function finite(n) return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge end
local function known(v) return ns.api.Safe(v) end
local function num(v)
    v = known(v)
    if finite(v) then return v end
    return nil
end
local function str(v)
    v = known(v)
    if type(v) == "string" and v ~= "" then return v end
    return nil
end
local function hex(c)
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end
-- (Tests) the colour codes the bar's words use, from Flow's theme.
function IB.RestedColour() return hex(ns.theme.user) end
function IB.QuietColour() return hex(ns.theme.muted) end

-------------------------------------------------------------------------------
-- The registry
-------------------------------------------------------------------------------
local function item(id)
    if type(id) ~= "string" then return nil end
    local def = ns:Get("infoBarItem", id)
    return type(def) == "table" and def or nil
end
-- Every item, by its `order` (then as registered): { { id, def } }.
function IB.Items()
    local list = {}
    for id, def in ns:Each("infoBarItem") do
        if type(id) == "string" and type(def) == "table" then list[#list + 1] = { id = id, def = def, n = #list + 1 } end
    end
    table.sort(list, function(a, b)
        local oa, ob = tonumber(a.def.order) or 1000, tonumber(b.def.order) or 1000
        if oa ~= ob then return oa < ob end
        return a.n < b.n
    end)
    return list
end
local function nameOf(id)
    local def = item(id)
    return def and type(def.name) == "string" and def.name or tostring(id)
end

-- One word -> an item id, or nil.
function IB.Id(word)
    if type(word) ~= "string" then return nil end
    word = word:lower()
    if item(word) then return word end
    for _, it in ipairs(IB.Items()) do
        for _, a in ipairs(type(it.def.alias) == "table" and it.def.alias or {}) do
            if a == word then return it.id end
        end
    end
    return nil
end

-- The chosen ids from a line of words, in the order given; unknown words and repeats left out.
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
function IB.Chosen() return IB.Parse(saved().infoBarMetrics or IB.DEFAULT) end

-- The items a class can pick (ammo for hunters, shards for warlocks).
function IB.Available(class)
    local out = {}
    for _, it in ipairs(IB.Items()) do
        if not it.def.class or it.def.class == class then out[#out + 1] = it.id end
    end
    return out
end

-- A list of ids with `id` added at the end or taken out; a new list.
function IB.With(list, id, on)
    local out = {}
    for _, x in ipairs(list or {}) do if x ~= id then out[#out + 1] = x end end
    if on and item(id) then out[#out + 1] = id end
    return out
end

-- Which side an item sits on, from the saved choices and its own.
function IB.Side(id, sides)
    local s = type(sides) == "table" and sides[id]
    if s == "left" or s == "right" then return s end
    local def = item(id)
    return def and def.side == "right" and "right" or "left"
end

-- Pure: x, y (0..1) as "45.2, 61.0".
function IB.Coords(x, y)
    x, y = num(x), num(y)
    if not (x and y) or (x == 0 and y == 0) then return nil end
    return string.format("%.1f, %.1f", x * 100, y * 100)
end

-- An item's short value, or nil when it can't be said (its function failed, or the game won't say).
function IB.Text(id, v, ctx)
    local def = item(id)
    if not (def and type(def.value) == "function") then return nil end
    local ok, s = pcall(def.value, v, ctx)
    if ok and type(s) == "string" then return s end
    return nil
end

-- The tip's main line for one item; "<name>: not available" when it can't be read.
function IB.Detail(id, v, ctx)
    local def = item(id)
    if not def then return nil end
    if type(def.detail) == "function" then
        local ok, s = pcall(def.detail, v, ctx)
        if ok and type(s) == "string" then return s end
    end
    return nameOf(id) .. ": not available"
end

IB.CLICK = "Click: this item's options"

-- An item's whole tip: { title, lines... }, the click line last.
function IB.ItemTip(id, v, ctx)
    local def = item(id)
    if not def then return {} end
    local lines = { nameOf(id), IB.Detail(id, v, ctx) }
    if type(def.extra) == "function" then
        local ok, more = pcall(def.extra, v, ctx)
        if ok and type(more) == "table" then
            for _, s in ipairs(more) do if type(s) == "string" then lines[#lines + 1] = s end end
        end
    end
    lines[#lines + 1] = type(def.clickTip) == "string" and def.clickTip or IB.CLICK
    return lines
end

-- One tile per chosen item, in order: { id, icon, label, text, available, side }.
-- One that can't be read keeps its tile and says "n/a", so nothing goes missing silently;
-- a word that is no item (one that failed to register) is left out.
function IB.Tiles(ids, values, sides, ctx)
    local out = {}
    if type(values) ~= "table" then values = {} end
    for _, id in ipairs(ids or {}) do
        local def = item(id)
        if def then
            local s = IB.Text(id, values[id], ctx)
            out[#out + 1] = { id = id, icon = def.icon, label = def.short or nameOf(id), available = s ~= nil,
                text = s or IB.NOT_AVAILABLE, side = IB.Side(id, sides) }
        end
    end
    return out
end

-- Pure: does any tile say something else than what the bar shows now? shown: { [id] = text }.
function IB.TextsChanged(shown, tiles)
    for _, tile in ipairs(tiles or {}) do
        if (shown or NONE)[tile.id] ~= tile.text then return true end
    end
    return false
end

-- Pure: may an item ask the game again (the guild list)? Never more often than IB.SLOW.
function IB.AskDue(last, now, every)
    every = math.max(tonumber(every) or IB.SLOW, IB.SLOW)
    return last == nil or (now - last) >= every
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
-- Left items run from the left edge, right items end at the right edge (in the
-- chosen order, so it reads left to right); a separator stands halfway in each
-- gap. A left item that would run into the right ones is dropped (false), never
-- drawn over them.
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
-- Flow's own items. Each read hands back plain values (nil where the game won't
-- say); each value / detail takes whatever it's given and says nil for unknown.
-- What Flow already reads elsewhere is asked there: durability (Repair.lua),
-- free bag slots (LootRoom.lua), experience (Projection.lua), latency and item
-- counts (Compat.lua), the hearthstone (Hearth.lua).
-------------------------------------------------------------------------------
local ctx = {}   -- goldStart: the gold at the first read this session (in memory: it's this character's, this session's)
local function reg(id, def) return ns:Register("infoBarItem", id, def) end
local function tbl(v) return type(v) == "table" and v or NONE end

reg("gold", { name = "Gold", icon = "Interface\\Icons\\INV_Misc_Coin_01", order = 10, alias = { "money" },
    events = { "PLAYER_MONEY" },
    read = function()
        local g = num(GetMoney())
        if g and ctx.goldStart == nil then ctx.goldStart = g end
        return g
    end,
    value = function(v) v = num(v); if v and v >= 0 then return ns.Money(v) end end,
    detail = function(v) v = num(v); if v and v >= 0 then return "Gold: " .. ns.Money(v) end end,
    extra = function(v, c)
        v = num(v)
        local start = num(tbl(c).goldStart)
        if not (v and start) then return {} end
        local d = v - start
        return { "This session: " .. (d >= 0 and "+" or "") .. ns.Money(d) }
    end })

reg("bags", { name = "Free bag slots", short = "Free", icon = "Interface\\Icons\\INV_Misc_Bag_07", order = 20, alias = { "bag" },
    events = { "BAG_UPDATE_DELAYED" },
    read = function() return num(ns.lootRoom.Free(true)) end,   -- (true: ordinary bags only, not a quiver or a herb bag)
    value = function(v) v = num(v); if v and v >= 0 then return tostring(v) end end,
    detail = function(v) v = num(v); if v and v >= 0 then return "Free bag slots: " .. v .. " (bags that take anything)" end end,
    -- (0.35.1003: "collapse all the bags and the keyring into one button, and integrate that with the bar")
    click = function() return IB.OpenBags(IsShiftKeyDown and IsShiftKeyDown()) end,
    clickTip = "Click: open or close all your bags; Shift-click: the keyring. Right-click: this item's options" })

-- Every bag at once (the backpack's own toggle when the game has no all-bags one); `keys`: the keyring.
-- Bag windows aren't UI panels, so opening them from here taints nothing. -> what was called, or nil
function IB.OpenBags(keys)
    local order = keys and { "ToggleKeyRing" } or { "ToggleAllBags", "OpenAllBags", "ToggleBackpack" }
    for _, name in ipairs(order) do
        local fn = _G[name]
        if type(fn) == "function" and pcall(fn) then return name end
    end
    return nil
end
-- The game's bag buttons and the keyring, folded into this one while asked (ns.fade, as the XP bars).
IB.BAG_BUTTONS = { "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot",
    "CharacterBag3Slot", "KeyRingButton", "BagBarExpandToggle" }
IB.FOLD_LABEL = "Fold the game's bag buttons into one"

IB.SLOT_NAMES = { [1] = "Head", [3] = "Shoulders", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
    [9] = "Wrist", [10] = "Hands", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }
local function wornPct(v)
    local pct = num(tbl(v).pct)
    return pct and math.floor(pct * 100) or nil
end
reg("durability", { name = "Durability", icon = "Interface\\Icons\\Trade_BlackSmithing", order = 30, alias = { "durab", "repair" },
    events = { "UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED" },
    -- The most worn item, as the Repair step reads it: { pct = 0..1, slot }.
    read = function()
        local pct, slot = ns.repair.Worst(ns.repair.ReadSlot)
        return { pct = num(pct), slot = num(slot) }
    end,
    value = function(v) local p = wornPct(v); if p then return p .. "%" end end,
    detail = function(v) local p = wornPct(v); if p then return "Durability: " .. p .. "% on the most worn item" end end,
    extra = function(v)
        local slot = num(tbl(v).slot)
        if not (wornPct(v) and slot) then return {} end
        return { "Most worn: " .. (IB.SLOT_NAMES[slot] or ("slot " .. slot)) }
    end })

-- Experience: cur, max (both known, max over 0), rested (0 when unknown or none).
local function xp(v)
    local cur, max = num(tbl(v).cur), num(tbl(v).max)
    if not (cur and max and max > 0) then return nil end
    local rested = num(tbl(v).rested) or 0
    return cur, max, math.max(0, rested)
end
reg("xp", { name = "Experience", short = "XP", icon = "Interface\\Icons\\INV_Misc_Star_01", order = 40, alias = { "experience" },
    events = { "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP" },
    read = function()
        local cur, max = ns.projection.XP()
        return { cur = num(cur), max = num(max), rested = GetXPExhaustion and num(GetXPExhaustion()) or nil }
    end,
    value = function(v)
        local cur, max, rested = xp(v)
        if not cur then return nil end
        local r = math.floor(rested / max * 100)
        local s = math.floor(cur / max * 100) .. "%"
        if r > 0 then return s .. " " .. IB.RestedColour() .. "+" .. r .. "%|r" end
        return s
    end,
    detail = function(v)
        local cur, max, rested = xp(v)
        if not cur then return nil end
        return string.format("Experience: %d / %d (%d%%), %s", cur, max, math.floor(cur / max * 100),
            rested > 0 and ("rested " .. rested) or "not rested")
    end,
    extra = function(v)
        local cur, max, rested = xp(v)
        if not cur then return {} end
        local out = { "To next level: " .. (max - cur) }
        local r = math.floor(rested / max * 100)
        if r > 0 then out[#out + 1] = "Rested: " .. r .. "% of a level (double xp from kills)" end
        return out
    end })

-- Reputation: false = no faction watched; else name, min, max, value.
local function rep(v)
    local name, min, max, value = str(tbl(v).name), num(tbl(v).min), num(tbl(v).max), num(tbl(v).value)
    if not (name and min and max and value) then return nil end
    local width = max - min
    return name, value - min, width, width > 0 and math.floor((value - min) / width * 100) or 0
end
-- The faction you watch (26.51.3: "the reputation one just says NA, even though I am tracking a reputation").
-- Read from whichever the client has: C_Reputation.GetWatchedFactionData (newer clients: a table, or nil
-- with none watched) first, else GetWatchedFactionInfo (classic: name, standing, min, max, value). Until
-- 26.51.3 only the second was read, and a client without it said n/a. The diagnostics' "rep:" line
-- says which this client has and what it answered.
-- Pure: the bar's reading from C_Reputation's table. -> { name, label, min, max, value }, false (none), or nil
function IB.RepFromData(t, labelOf)
    if t == nil then return false end
    if type(t) ~= "table" then return nil end
    local name = str(t.name)
    if not name then return false end
    local reaction = num(t.reaction)
    return { name = name, label = reaction and labelOf and str(labelOf(reaction)) or nil,
        min = num(t.currentReactionThreshold), max = num(t.nextReactionThreshold), value = num(t.currentStanding) }
end
local function standingLabel(n) return _G["FACTION_STANDING_LABEL" .. n] end
-- Which of the two this client has, newest first (the diagnostics' "rep:" line names them).
function IB.RepApis()
    local out = {}
    if C_Reputation and type(C_Reputation.GetWatchedFactionData) == "function" then out[#out + 1] = "C_Reputation.GetWatchedFactionData" end
    if type(GetWatchedFactionInfo) == "function" then out[#out + 1] = "GetWatchedFactionInfo" end
    return out
end
local function readClassic()
    local rawName, standing, min, max, value = GetWatchedFactionInfo()
    local name = str(rawName)
    if not name then
        -- Hidden by the game: unknown. Really none: say so.
        local hidden = _G.issecretvalue
        if hidden and hidden(rawName) then return nil end
        return false
    end
    standing = num(standing)
    local label = standing and standingLabel(standing)
    return { name = name, label = str(label), min = num(min), max = num(max), value = num(value) }
end
-- The first API that names a faction wins; with none naming one, false if any said "none", else nil.
function IB.WatchedFaction()
    local best = nil
    for _, api in ipairs(IB.RepApis()) do
        local ok, v
        if api == "GetWatchedFactionInfo" then ok, v = pcall(readClassic)
        else
            local t
            ok, t = pcall(C_Reputation.GetWatchedFactionData)
            if ok then v = IB.RepFromData(t, standingLabel) end
        end
        if ok and type(v) == "table" then return v end
        if ok and v == false then best = false end
    end
    return best
end
reg("rep", { name = "Reputation", icon = "Interface\\Icons\\INV_Banner_01", order = 50, alias = { "reputation" },
    events = { "UPDATE_FACTION" },
    read = function() return IB.WatchedFaction() end,
    value = function(v)
        if v == false then return "None" end
        local name, _, _, pct = rep(v)
        if name then return name .. " " .. pct .. "%" end
    end,
    detail = function(v)
        if v == false then return "Reputation: no faction watched" end
        local name, have, width = rep(v)
        if not name then return nil end
        local parts = { name }
        if str(v.label) then parts[#parts + 1] = v.label end
        parts[#parts + 1] = string.format("%d / %d", have, width)
        return "Reputation: " .. table.concat(parts, ", ")
    end })

reg("location", { name = "Location", icon = "Interface\\Icons\\INV_Misc_Map_01", order = 60, alias = { "zone" },
    events = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }, timed = true,
    read = function()
        if not GetZoneText then return nil end
        local v = { zone = str(GetZoneText()), sub = GetSubZoneText and str(GetSubZoneText()) or nil }
        if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
            local map = known(C_Map.GetBestMapForUnit("player"))
            local pos = map and C_Map.GetPlayerMapPosition(map, "player")
            -- (On Forever a position can be a plain table, not a vector.)
            if type(pos) == "table" then
                if pos.GetXY then v.x, v.y = pos:GetXY() else v.x, v.y = pos.x, pos.y end
                v.x, v.y = num(v.x), num(v.y)
            end
        end
        return v
    end,
    value = function(v)
        local zone = str(tbl(v).zone)
        if not zone then return nil end
        local c = IB.Coords(v.x, v.y)
        local glass = (IB.MinimapMode() == "popup") and IB.GLASS or ""
        if c and not IB.IsChosen("coords") then return glass .. zone .. " (" .. c .. ")" end
        return glass .. zone
    end,
    detail = function(v)
        local zone, sub = str(tbl(v).zone), str(tbl(v).sub)
        if not zone then return nil end
        return "Location: " .. zone .. ((sub and sub ~= zone) and (", " .. sub) or "")
    end,
    extra = function(v)
        if type(v) ~= "table" then return {} end
        local c = IB.Coords(v.x, v.y)
        return { c and ("Coordinates: " .. c) or "Coordinates: not available here" }
    end,
    -- (0.35.1014) With the minimap in the bar: a magnifier before the zone, and a click pops the minimap out
    -- under it (IB.ToggleMinimap). Otherwise a click is the item's options, as before.
    click = function()
        if IB.MinimapMode() == "popup" then IB.ToggleMinimap() return end
        return "menu"
    end,
    clickTip = "Click: the minimap (with Minimap: in the bar); right-click: this item's options" })
IB.GLASS = "|TInterface\\Common\\UI-Searchbox-Icon:0|t "

-- Coordinates (0.35.1017), an item of their own (the location item then shows just the zone). A click puts
-- "Zone (45.2, 63.1)" in the chat box to send; Shift-click shows it in Flow Copy to copy (Titan Panel's and
-- ElvUI's coordinates do the same). The first time it goes on the bar, Flow says which of your add-ons also
-- shows coordinates on the map, so you can turn those off there.
reg("coords", { name = "Coordinates", short = "Coords", icon = "Interface\\Icons\\INV_Misc_Spyglass_03", order = 61,
    alias = { "coordinates", "xy" }, timed = true,
    read = function()
        local def = item("location")
        if not def then return nil end
        return def.read()
    end,
    value = function(v) return IB.Coords(tbl(v).x, tbl(v).y) end,
    detail = function(v)
        local c = IB.Coords(tbl(v).x, tbl(v).y)
        if c then return "Coordinates: " .. c end
    end,
    click = function() return IB.ShareCoords(IsShiftKeyDown and IsShiftKeyDown()) end,
    clickTip = "Click: put them in the chat box; Shift-click: in Flow Copy, to copy. Right-click: this item's options" })
-- Pure: the line a click shares. -> "Elwynn Forest (45.2, 63.1)" or nil
function IB.CoordsLine(v)
    local c = IB.Coords(tbl(v).x, tbl(v).y)
    if not c then return nil end
    local zone = str(tbl(v).zone)
    return zone and (zone .. " (" .. c .. ")") or c
end
-- Through ns so the tests stand in for the chat box and Flow Copy (never the game's own functions).
function IB.ToChat(text)
    if ChatFrame_OpenChat then ChatFrame_OpenChat(text) return true end
    return false
end
function IB.ToCopy(text) if ns.copyBox then ns.copyBox:Show("Coordinates", { text }) return true end end
function IB.ShareCoords(copy)
    local def = item("coords")
    local ok, v = pcall(def.read)
    local line = ok and IB.CoordsLine(v) or nil
    if not line then ns:Print(IB.NAME .. ": no coordinates here.") return false end
    if copy then return IB.ToCopy(line) end
    return IB.ToChat(line)
end
-- Add-ons that put coordinates on the world map (by their folder names).
IB.MAP_COORD_ADDONS = { "Mapster", "Leatrix_Maps", "MapCoords", "Coordinates", "WorldMapCoords", "ElvUI" }
-- Pure: which of `list` are loaded, by `loaded(name)`. -> { names }
function IB.MapCoordAddons(list, loaded)
    local out = {}
    for _, n in ipairs(list or {}) do if loaded(n) then out[#out + 1] = n end end
    return out
end
function IB.CoordsHint()
    local d = db()
    if d.infoBarCoordsHinted then return nil end
    d.infoBarCoordsHinted = true
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    local on = IB.MapCoordAddons(IB.MAP_COORD_ADDONS, function(n)
        local ok, r = pcall(isLoaded, n)
        return ok and r and true or false
    end)
    local msg = "Your coordinates are on " .. IB.NAME .. " now (click them for the chat box)."
    if #on > 0 then msg = msg .. " " .. table.concat(on, ", ") .. " also shows them on the map: you can turn that off in its own options." end
    ns:Print(msg)
    return msg
end

-- Mail (0.35.1014): the minimap's "you have mail" mark, on the bar. true / false; nil: the game won't say.
reg("mail", { name = "Mail", icon = "Interface\\Icons\\INV_Letter_15", order = 65, alias = { "letters" },
    events = { "UPDATE_PENDING_MAIL", "MAIL_CLOSED" },
    read = function()
        if not HasNewMail then return nil end
        local m = known(HasNewMail())
        if m == nil then return nil end
        return m and true or false
    end,
    value = function(v)
        if v == true then return hex(ns.theme.good) .. "New|r" end
        if v == false then return "None" end
    end,
    detail = function(v)
        if v == true then return "Mail: you have new mail" end
        if v == false then return "Mail: nothing new" end
    end,
    extra = function(v)
        if v ~= true or not GetLatestThreeSenders then return {} end
        local out = {}
        local ok, a, b, c = pcall(GetLatestThreeSenders)
        if ok then for _, s in ipairs({ a, b, c }) do s = str(s); if s then out[#out + 1] = "From " .. s end end end
        return out
    end })

-- Open one of the game's own windows (26.51.3: "if I left click [the calendar] it should open the calendar, just like
-- if you click on the [minimap's]"; "clicking on the guild online, open the guild pane"). Each way is the game's
-- own: its button's Click() (what a click on it does) or its own toggle function, in that order. Never ShowUIPanel
-- on a Blizzard frame from here, and never in a fight (a UI panel shown then can be blocked).
IB.OPEN = {
    calendar = { label = "calendar", { "click", "GameTimeFrame" }, { "func", "ToggleCalendar" } },
    guild = { label = "guild window", { "func", "ToggleGuildFrame" }, { "click", "GuildMicroButton" },
        { "click", "SocialsMicroButton" } },
}
-- The one place that touches the game (tests stand in for this, never for a game function). -> true when it ran
function IB.CallGame(kind, name)
    local x = _G[name]
    if kind == "func" then
        return type(x) == "function" and pcall(x) and true or false
    end
    if type(x) ~= "table" or type(x.Click) ~= "function" then return false end
    return pcall(x.Click, x) and true or false
end
-- -> the name of what opened it, or nil (in a fight, or this game has none of them)
function IB.OpenGameWindow(what, combat)
    local ways = IB.OPEN[what]
    if not ways then return nil end
    if combat == nil then combat = InCombatLockdown() end
    if combat then
        ns:Print(IB.NAME .. ": the " .. ways.label .. " can't be opened in a fight; click again after it.")
        return nil
    end
    for _, way in ipairs(ways) do
        if IB.CallGame(way[1], way[2]) then return way[2] end
    end
    ns:Print(IB.NAME .. ": this game has no " .. ways.label .. " to open.")
    return nil
end

-- The calendar (0.35.1014): today's date and invitations waiting; a click opens the game's calendar (26.51.3).
reg("calendar", { name = "Calendar", icon = "Interface\\Icons\\INV_Misc_Note_05", order = 66, alias = { "date", "invites" },
    events = { "CALENDAR_UPDATE_PENDING_INVITES" }, timed = true,
    read = function()
        local d = date("*t")
        local inv
        if C_Calendar and C_Calendar.GetNumPendingInvites then
            local ok, n = pcall(C_Calendar.GetNumPendingInvites)
            inv = ok and num(n) or nil
        end
        return { day = d.day, month = d.month, invites = inv }
    end,
    value = function(v)
        local day, month = num(tbl(v).day), num(tbl(v).month)
        if not (day and month) then return nil end
        local s = (IB.MONTHS[month] or month) .. " " .. day
        local inv = num(tbl(v).invites)
        if inv and inv > 0 then s = s .. " " .. hex(ns.theme.good) .. "(" .. inv .. ")|r" end
        return s
    end,
    detail = function(v)
        local inv = num(tbl(v).invites)
        if inv == nil then return "Calendar: " .. date("%A %d %B") end
        return "Calendar: " .. date("%A %d %B") .. ", " .. (inv == 0 and "no invitations" or (inv .. " invitation" .. (inv == 1 and "" or "s") .. " waiting"))
    end,
    click = function() IB.OpenGameWindow("calendar") end,
    clickTip = "Click: the game's calendar; right-click: this item's options" })
IB.MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- Other add-ons' minimap buttons (0.35.1014; 26.51.3: "it shows like hundreds of questy frame, and then it has
-- numbers after it"), collected into one menu as MinimapButtonButton and Titan Panel do. Only real launcher
-- buttons count: every LibDBIcon button, by its add-on's name and icon; then a named button sitting right on
-- the minimap (Minimap or MinimapBackdrop) that has a click script and an icon of its own. Map and minimap
-- pins never count: a name ending in a number (QuestieFrame123), or naming a pin, a note or a node, or Flow's,
-- or the game's own buttons. A row clicks that button for you. A tick in the menu fades them off the
-- minimap (ns.fade), off at first.
IB.GAME_MINIMAP = { "^MiniMap", "^Minimap", "^GameTime", "^TimeManager", "^Queue", "^GarrisonLandingPage",
    "^ExpansionLandingPage", "^LFG", "^Flow", "^LibDBIcon10_" }
IB.PIN_WORDS = { "%d$", "[Pp]in", "[Nn]ote", "[Nn]ode", "Questie", "HandyNotes", "GatherMate", "TomTom", "Waypoint" }
-- Pure: is a minimap child by this name a launcher button? hasClick, hasIcon: what the frame has.
function IB.IsLauncher(name, hasClick, hasIcon)
    if type(name) ~= "string" or name == "" or not hasClick or not hasIcon then return false end
    for _, p in ipairs(IB.GAME_MINIMAP) do if name:find(p) then return false end end
    for _, p in ipairs(IB.PIN_WORDS) do if name:find(p) then return false end end
    return true
end
-- Pure: a button's name as a player reads it: "AtlasMinimapButton" -> "Atlas", "LibDBIcon10_Questie" -> "Questie".
function IB.ButtonLabel(name)
    local s = tostring(name):gsub("^LibDBIcon10_", ""):gsub("_?[Mm]ini[Mm]ap[Bb]utton", ""):gsub("_?[Bb]utton$", "")
    return s ~= "" and s or tostring(name)
end
local function iconOf(fr)
    if fr.icon and fr.icon.GetTexture then
        local ok, tex = pcall(fr.icon.GetTexture, fr.icon)
        if ok and tex then return tex end
    end
    if fr.GetRegions then
        for _, r in ipairs({ fr:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "Texture" and r.GetTexture then
                local layer = r.GetDrawLayer and r:GetDrawLayer()
                local ok, tex = pcall(r.GetTexture, r)
                if ok and tex and layer ~= "HIGHLIGHT" and layer ~= "OVERLAY" then return tex end
            end
        end
    end
    return nil
end
-- The launchers: { { name = frame's global name, label = what a player calls it, icon, frame } }, by label.
function IB.AddonButtons()
    local out, seen = {}, {}
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    if lib and type(lib.objects) == "table" then
        for addon, b in pairs(lib.objects) do
            local n = b.GetName and b:GetName()
            if n and not seen[n] then
                seen[n] = true
                local obj = b.dataObject
                out[#out + 1] = { name = n, label = tostring(addon), icon = (type(obj) == "table" and obj.icon) or iconOf(b), frame = b }
            end
        end
    end
    for _, parent in ipairs({ _G.Minimap, _G.MinimapBackdrop }) do
        if parent and parent.GetChildren then
            for _, c in ipairs({ parent:GetChildren() }) do
                local n = c.GetName and c:GetName()
                local isButton = c.GetObjectType and c:GetObjectType() == "Button"
                local click = isButton and c.GetScript and c:GetScript("OnClick") ~= nil
                local icon = isButton and iconOf(c)
                if n and not seen[n] and IB.IsLauncher(n, click, icon ~= nil) then
                    seen[n] = true
                    out[#out + 1] = { name = n, label = IB.ButtonLabel(n), icon = icon, frame = c }
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.label:lower() < b.label:lower() end)
    return out
end
reg("addons", { name = "Other add-ons' minimap buttons", short = "Minimap buttons", icon = "Interface\\Icons\\INV_Misc_Gear_01", order = 67,
    alias = { "buttons", "minimapbuttons", "addonbuttons" }, events = { "PLAYER_ENTERING_WORLD" },
    read = function() return #IB.AddonButtons() end,
    value = function(v) v = num(v); if v then return v == 0 and "None" or tostring(v) end end,
    detail = function(v)
        v = num(v)
        if not v then return nil end
        if v == 0 then return "Other add-ons' minimap buttons: none of your add-ons has one" end
        return "Other add-ons' minimap buttons: " .. v .. ", in one menu"
    end,
    extra = function()
        local out = {}
        for _, b in ipairs(IB.AddonButtons()) do out[#out + 1] = b.label end
        return #out > 0 and { table.concat(out, ", ") } or {}
    end,
    click = function() IB.OpenAddonMenu() end,
    clickTip = "Click: a menu of your other add-ons' minimap buttons (each opens that add-on's own button); right-click: this item's options" })

-- The hearthstone: { left = seconds, where = "Goldshire" }; a bare number is the time left.
local function hearth(v)
    if type(v) == "table" then return num(v.left), str(v.where) end
    return num(v), nil
end
reg("hearth", { name = "Hearthstone", icon = "Interface\\Icons\\INV_Misc_Rune_01", order = 70, alias = { "hearthstone" },
    events = { "BAG_UPDATE_COOLDOWN", "HEARTHSTONE_BOUND" }, timed = true,
    read = function()
        return { left = num(ns.hearth:CooldownLeft()), where = GetBindLocation and str(GetBindLocation()) or nil }
    end,
    value = function(v)
        local left, where = hearth(v)
        if not left or left < 0 then return where end
        if left == 0 then return where or "Ready" end
        return math.ceil(left / 60) .. " min"
    end,
    detail = function(v)
        local left = hearth(v)
        if not left or left < 0 then return nil end
        if left == 0 then return "Hearthstone: ready" end
        return "Hearthstone: " .. math.ceil(left / 60) .. " min"
    end,
    extra = function(v)
        local _, where = hearth(v)
        return where and { "Set to: " .. where } or {}
    end })

local function count(v) v = num(v); if v and v >= 0 then return v end end
reg("ammo", { name = "Ammo", icon = "Interface\\Icons\\INV_Ammo_Arrow_02", order = 80, class = "HUNTER",
    events = { "BAG_UPDATE_DELAYED", "UNIT_INVENTORY_CHANGED" },
    read = function()
        if not (GetInventorySlotInfo and GetInventoryItemCount) then return nil end
        local slot = known(GetInventorySlotInfo("AmmoSlot"))
        if not slot then return nil end
        return num(GetInventoryItemCount("player", slot))
    end,
    value = function(v) v = count(v); if v then return tostring(v) end end,
    detail = function(v) v = count(v); if v then return "Ammo: " .. v end end })

-- By ID or by name: Forever's item IDs can differ from classic's.
IB.SHARD_ID, IB.SHARD_NAME = 6265, "Soul Shard"
reg("shards", { name = "Soul shards", short = "Shards", icon = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02", order = 90,
    class = "WARLOCK", alias = { "shard" },
    events = { "BAG_UPDATE_DELAYED" },
    read = function()
        local n = num(ns.api.Count(IB.SHARD_ID))
        if not n or n == 0 then n = num(ns.api.Count(IB.SHARD_NAME)) or n end
        return n
    end,
    value = function(v) v = count(v); if v then return tostring(v) end end,
    detail = function(v) v = count(v); if v then return "Soul shards: " .. v end end })

local function online(v)
    local on, total = num(tbl(v).online), num(tbl(v).total)
    if on and total then return on, total end
end
reg("guild", { name = "Guild online", short = "Guild", icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01", order = 100,
    events = { "GUILD_ROSTER_UPDATE" },
    -- The guild list only updates when asked: asked while this item is chosen and the bar is up,
    -- never more often than IB.SLOW (a plain request, nothing protected).
    askEvery = IB.SLOW,
    ask = function()
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
    end,
    read = function()
        if not (IsInGuild and GetNumGuildMembers) then return nil end
        local inGuild = known(IsInGuild())
        if inGuild == nil then return nil end
        if not inGuild then return false end
        local total, a, b = GetNumGuildMembers()
        return { total = num(total), online = num(b) or num(a) }
    end,
    value = function(v)
        if v == false then return "No guild" end
        local on = online(v)
        if on then return tostring(on) end
    end,
    detail = function(v)
        if v == false then return "Guild: not in a guild" end
        local on, total = online(v)
        if on then return "Guild: " .. on .. " of " .. total .. " online" end
    end,
    click = function() IB.OpenGameWindow("guild") end,
    clickTip = "Click: the game's guild window; right-click: this item's options" })

reg("friends", { name = "Friends online", short = "Friends", icon = "Interface\\Icons\\INV_Letter_15", order = 110,
    events = { "FRIENDLIST_UPDATE" },
    read = function()
        if C_FriendList and C_FriendList.GetNumFriends then
            return { total = num(C_FriendList.GetNumFriends()), online = num(C_FriendList.GetNumOnlineFriends()) }
        end
        if GetNumFriends then
            local total, on = GetNumFriends()
            return { total = num(total), online = num(on) }
        end
    end,
    value = function(v) local on, total = online(v); if on then return on .. "/" .. total end end,
    detail = function(v) local on, total = online(v); if on then return "Friends: " .. on .. " of " .. total .. " online" end end })

reg("fps", { name = "Frame rate", short = "FPS", icon = "Interface\\Icons\\INV_Misc_Gear_01", order = 120, side = "right",
    timed = true,
    read = function() return GetFramerate and num(GetFramerate()) or nil end,
    value = function(v) v = count(v); if v then return math.floor(v) .. " fps" end end,
    detail = function(v) v = count(v); if v then return "Frame rate: " .. math.floor(v) .. " fps" end end })

reg("latency", { name = "Latency", icon = "Interface\\Icons\\INV_Misc_Gear_02", order = 130, side = "right", alias = { "ping" },
    timed = true,
    -- Milliseconds, from the one reader Flow has (seconds; the world's, else home's).
    read = function()
        local s = num(ns.api.Latency())
        return s and math.floor(s * 1000 + 0.5) or nil
    end,
    value = function(v) v = count(v); if v then return v .. " ms" end end,
    detail = function(v) v = count(v); if v then return "Latency: " .. v .. " ms" end end })

-- The clock (0.35.1052: "it'd be nice if I could say show both server and local time, and or pick one ...
-- with the single click option on there"). It shows the server's time, your computer's, or both
-- (infoBarClock: "server" at first, "local", "both"; the bar's right-click, Clock). A click goes on to the
-- next: server, local, both. With one shown, a small S or L after it says whose it is.
-- read -> { server = { hour, minute } or nil (the game won't say), localTime = { hour, minute }, mode }
IB.CLOCK_MODES = { { "server", "Server time" }, { "local", "Local time" }, { "both", "Both" } }
function IB.ClockMode()
    local d = saved()
    for _, m in ipairs(IB.CLOCK_MODES) do if d.infoBarClock == m[1] then return m[1] end end
    if d.infoBarClockLocal == true then return "local" end   -- (before 0.35.1052: one tick, "Clock: local time")
    return "server"
end
-- Pure: the mode a click goes on to.
function IB.NextClockMode(mode)
    for i, m in ipairs(IB.CLOCK_MODES) do
        if m[1] == mode then return IB.CLOCK_MODES[i % #IB.CLOCK_MODES + 1][1] end
    end
    return "server"
end
function IB.SetClockMode(mode)
    for _, m in ipairs(IB.CLOCK_MODES) do
        if m[1] == mode then
            local d = db()
            d.infoBarClock, d.infoBarClockLocal = mode, nil
            IB.Refresh()
            return true
        end
    end
    return false
end
local function hm(t)
    local h, m = num(tbl(t).hour), num(tbl(t).minute)
    if h and m then return string.format("%02d:%02d", h, m) end
end
-- Pure: the bar's words for a clock reading. -> "18:05 S", "19:05 L", "18:05 S 19:05 L" or nil
function IB.ClockText(v, quiet)
    quiet = quiet or ""
    local s, l = hm(tbl(v).server), hm(tbl(v).localTime)
    local mode = tbl(v).mode or "server"
    local function tag(t, letter) return t .. " " .. quiet .. letter .. (quiet ~= "" and "|r" or "") end
    if mode == "local" then return l and tag(l, "L") end
    if mode == "both" then
        if s and l then return tag(s, "S") .. "  " .. tag(l, "L") end
        return (s and tag(s, "S")) or (l and tag(l, "L"))
    end
    return s and tag(s, "S")
end
reg("clock", { name = "Clock", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", order = 140, side = "right", alias = { "time" },
    timed = true,
    read = function()
        local t = date("*t")
        local v = { localTime = { hour = t.hour, minute = t.min }, mode = IB.ClockMode() }
        if GetGameTime then
            local h, m = GetGameTime()
            if num(h) and num(m) then v.server = { hour = num(h), minute = num(m) } end
        end
        return v
    end,
    value = function(v) return IB.ClockText(v, IB.QuietColour()) end,
    detail = function(v)
        local s, l = hm(tbl(v).server), hm(tbl(v).localTime)
        if not (s or l) then return nil end
        local out = {}
        if s then out[#out + 1] = "Server time (S): " .. s end
        if l then out[#out + 1] = "Local time (L): " .. l end
        return table.concat(out, ", ")
    end,
    extra = function(v)
        local mode = tbl(v).mode or "server"
        local name = "Server time"
        for _, m in ipairs(IB.CLOCK_MODES) do if m[1] == mode then name = m[2] end end
        local nxt = IB.NextClockMode(mode)
        local nextName = nxt
        for _, m in ipairs(IB.CLOCK_MODES) do if m[1] == nxt then nextName = m[2] end end
        return { "On the bar: " .. name, "Click: " .. nextName:lower() .. " instead" }
    end,
    click = function() IB.SetClockMode(IB.NextClockMode(IB.ClockMode())) end,
    clickTip = "Click: server time, local time, both, in turn. Right-click: this item's options" })

-------------------------------------------------------------------------------
-- The bar
-------------------------------------------------------------------------------
local bar
local values, ids = {}, {}
local items, sepTex = {}, {}
local shownText = {}               -- id -> the text on the bar now (a tick lays it out again only when one changes)
local asked = {}                   -- id -> when its `ask` last ran
local ticker
local render                       -- set below
local barLeft, barW, barY = 0, nil, 0   -- where place() put the bar: x, width (nil: the screen's), the bottom's y
local fitAt                        -- when the room was last measured (IB.Fit)

local function read(id)
    local def = item(id)
    local ok, v = false, nil
    if def and type(def.read) == "function" then ok, v = pcall(def.read) end
    if ok then values[id] = v else values[id] = nil end
end

local function dock()
    local d = saved().infoBarDock
    return IB.DOCKS[d] and d or "top"
end
IB.Dock = dock
local function labelOn(id)
    local d = saved()
    if type(d.infoBarLabel) == "table" and d.infoBarLabel[id] ~= nil then return d.infoBarLabel[id] end
    return d.infoBarLabels == true
end
local function fontSize() return IB.Clamp(saved().infoBarFont, 8, 24, IB.FONT) end
local function barHeight() return math.max(IB.ICON, fontSize()) + 8 end

local function setFont(fs)
    local path, _, flags = fs:GetFont()
    if path then fs:SetFont(path, fontSize(), flags) end
end

local function showTip(btn)
    local tt = ns.Tip(btn, dock() == "bottom" and "ANCHOR_TOP" or "ANCHOR_BOTTOM")
    ns.TipLines(tt, IB.ItemTip(btn.id, values[btn.id], ctx))
    tt:Show()
end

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
    it:SetScript("OnEnter", function(self) pcall(showTip, self) end)
    it:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Either button: this item's options. (No click opens one of the game's UI panels: an add-on
    -- that shows one taints it.) An item with its own `click` (the bags: bag windows aren't UI
    -- panels) takes the left button for that; the right one still gives its options.
    it:SetScript("OnClick", function(self, button)
        GameTooltip:Hide()
        IB.ClickItem(self.id, button)
    end)
    -- Drag the free bar by its items too.
    it:RegisterForDrag("LeftButton")
    it:SetScript("OnDragStart", function() bar:GetScript("OnDragStart")(bar) end)
    it:SetScript("OnDragStop", function() bar:GetScript("OnDragStop")(bar) end)
    items[i] = it
    return it
end

local function sepAt(i)
    local s = sepTex[i]
    if s then return s end
    s = bar:CreateTexture(nil, "BORDER")
    local c = ns.theme.muted
    s:SetColorTexture(c[1], c[2], c[3], 0.25)
    s:SetWidth(1)
    sepTex[i] = s
    return s
end

render = function()
    if not bar then return end
    local list = IB.Tiles(ids, values, saved().infoBarSide, ctx)
    local specs = {}
    local quiet, muted = IB.QuietColour(), ns.theme.muted
    shownText = {}
    for i, tile in ipairs(list) do
        local it = itemAt(i)
        it.id = tile.id
        shownText[tile.id] = tile.text
        setFont(it.text)
        local text = tile.text
        if labelOn(tile.id) then text = text .. " " .. quiet .. tostring(tile.label) .. "|r" end
        it.text:SetText(text)
        if tile.available then it.text:SetTextColor(1, 1, 1, 1) else it.text:SetTextColor(muted[1], muted[2], muted[3], 1) end
        it.icon:SetTexture(tile.icon)
        it.icon:SetDesaturated(not tile.available)
        specs[i] = { w = IB.ItemWidth(it.text:GetStringWidth()), side = tile.side }
    end
    local h = barHeight()
    local _, _, used = IB.Layout(specs, nil)
    -- A docked bar is as wide as the screen (asked of UIParent: a frame held by two anchors
    -- may not know its own width yet); a free one as wide as its items.
    local width = barW or UIParent:GetWidth()
    if dock() == "free" then
        width = math.max(60, used)
        bar:SetWidth(width)
    end
    bar:SetHeight(h)
    local spots, seps = IB.Layout(specs, width)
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

-- The items in `list` were read again: lay the bar out again only if one of them says something new.
local function renderIfChanged(list)
    if IB.TextsChanged(shownText, IB.Tiles(list, values, saved().infoBarSide, ctx)) then
        render()
        return true
    end
    return false
end

-- Once a second while the bar is up and a chosen item wants it: the chosen timed items
-- are read again (no others), and an item's request (the guild list) goes out when due.
function IB.Tick(now)
    if not (bar and bar:IsShown()) then return false end
    if IB.AskDue(fitAt, now, IB.FIT_EVERY) then
        fitAt = now
        pcall(IB.Fit)
    end
    local timed = {}
    for _, id in ipairs(ids) do
        local def = item(id)
        if def then
            if def.timed then
                read(id)
                timed[#timed + 1] = id
            end
            if type(def.ask) == "function" and IB.AskDue(asked[id], now, def.askEvery) then
                asked[id] = now
                pcall(def.ask)
            end
        end
    end
    return renderIfChanged(timed)
end
local function stopTicker()
    if ticker then ticker:Cancel(); ticker = nil end
end
local function startTicker()
    local need = false
    for _, id in ipairs(ids) do
        local def = item(id)
        if def and (def.timed or def.ask) then need = true end
    end
    if not need then stopTicker() return end
    if not ticker then ticker = ns.perf.NewTicker(IB.TICK, function() pcall(IB.Tick, GetTime()) end) end
end
-- (Tests) is the one-second timer running?
function IB.Ticking() return ticker ~= nil end

-------------------------------------------------------------------------------
-- "Flow Top Bar at the top moves the game's frames down": its own tick, off unless
-- you turn it on (the bar sits on the lowest layer, so the minimap and every other frame
-- draw over it and nothing needs moving). With the tick off and nothing moved, none of
-- this does anything: no frame is read, recorded or touched, and the hook on the game's
-- own layout pass isn't even made. On: the frames below that still stand on their own
-- place at the top of the screen move down by the bar's height, never in a fight
-- (PlayerFrame and TargetFrame are protected). Off again: each goes back where the game
-- had it, unless you've moved it since: then it's left where you put it.
-------------------------------------------------------------------------------
IB.PUSHED = { "MinimapCluster", "BuffFrame", "PlayerFrame", "TargetFrame", "QuestWatchFrame",
    "ObjectiveTrackerFrame", "DurabilityFrame" }
local pushedFrom = {}   -- name -> { point, relPoint, x, y (as the game had it), setY = where Flow put it }
local leftAlone = {}    -- name -> true: moved by someone else while pushed; not taken again this session
local pushWaiting, pushHooked, pushing

-- Pure: the y a pushed frame gets. -> number
function IB.PushedY(y, barH, on) return on and (y - barH) or y end

-- Pure: is the push asked for? Its own tick, the bar shown, and docked at the top.
function IB.PushWanted(tick, shown, where) return tick == true and shown == true and where == "top" end

-- Pure: what to do with one of the game's frames.
--   on: the push is wanted; was: what Flow recorded of it (nil: never moved it);
--   cur: its one anchor now { point, ui (anchored to UIParent), x, y }, nil when it has none or several.
--   -> "leave" (nothing), "move", y (record it if new, put it at y), "restore", y (back where the
--      game had it, forget it), "forget" (someone moved it: forget it, don't touch it)
function IB.PushStep(on, was, cur, barH)
    local function near(a, b) return finite(a) and finite(b) and math.abs(a - b) < 0.5 end
    local ok = type(cur) == "table" and cur.ui == true and type(cur.point) == "string" and finite(cur.x) and finite(cur.y)
    if not on then
        if not was then return "leave" end
        if ok and cur.point == was[1] and near(cur.x, was[3]) and near(cur.y, was.setY) then return "restore", was[4] end
        return "forget"
    end
    if not finite(barH) then return "leave" end
    if not was then
        if not ok or not cur.point:find("^TOP") then return "leave" end
        return "move", IB.PushedY(cur.y, barH, true)
    end
    if not ok or cur.point ~= was[1] or not near(cur.x, was[3]) then return "forget" end
    local y = IB.PushedY(was[4], barH, true)
    if near(cur.y, y) then return "leave" end
    -- Where Flow put it (the bar's height changed), or back where the game puts it (its own layout pass).
    if near(cur.y, was.setY) or near(cur.y, was[4]) then return "move", y end
    return "forget"
end

local function pushOn() return IB.PushWanted(saved().infoBarPushOn, IB.Shown(), dock()) end
-- The minimap (0.35.1010, 0.35.1022): the bar always spans the screen. The minimap is where the game
-- (or you, in the game's Edit Mode) puts it, unless you pick In the bar: then it is out of sight and
-- pops out from the location item (see below). Flow never moves it to make room.
IB.MINIMAP_MODES = { { "game", "Where the game puts it" }, { "popup", "In the bar: click the location" } }
function IB.MinimapMode()
    local m = saved().infoBarMinimap
    for _, x in ipairs(IB.MINIMAP_MODES) do if x[1] == m then return m end end
    return "game"
end
local applyPush
local function pushOne(name, on, h)
    local f = _G[name]
    if not (f and f.GetPoint and f.GetNumPoints and f.ClearAllPoints and f.SetPoint) then return end
    if on and leftAlone[name] then return end
    local cur
    if f:GetNumPoints() == 1 then
        local p, rel, rp, x, y = f:GetPoint(1)
        cur = { point = p, ui = rel == UIParent, relPoint = rp, x = num(x), y = num(y) }
    end
    local was = pushedFrom[name]
    local action, y = IB.PushStep(on, was, cur, h)
    if action == "move" then
        was = was or { cur.point, cur.relPoint or cur.point, cur.x, cur.y }
        was.setY = y
        pushedFrom[name] = was
        f:ClearAllPoints()
        f:SetPoint(was[1], UIParent, was[2], was[3], y)
    elseif action == "restore" then
        pushedFrom[name] = nil
        f:ClearAllPoints()
        f:SetPoint(was[1], UIParent, was[2], was[3], y)
    elseif action == "forget" then
        pushedFrom[name] = nil
        if on then leftAlone[name] = true end
    end
end
applyPush = function()
    local on = pushOn()
    if not on and next(pushedFrom) == nil then return end   -- (off, and nothing of ours out there: nothing at all)
    if pushing then return end
    if InCombatLockdown() then
        -- Never in a fight: after it.
        if not pushWaiting then
            pushWaiting = CreateFrame("Frame")
            pushWaiting:SetScript("OnEvent", function(self)
                self:UnregisterAllEvents()
                IB.ApplyPush()
            end)
        end
        pushWaiting:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    -- The game lays these frames out again now and then: follow it, from the first time the push is on.
    if on and not pushHooked and hooksecurefunc and type(UIParent_ManageFramePositions) == "function" then
        pushHooked = true
        hooksecurefunc("UIParent_ManageFramePositions", function() IB.ApplyPush() end)
    end
    pushing = true
    local h = barHeight()
    for _, name in ipairs(IB.PUSHED) do
        local ok, err = pcall(pushOne, name, on, h)
        if not ok then ns:Log("infobar", "push " .. name .. ": " .. tostring(err)) end
    end
    pushing = false
end
-- Everything that moves the game's frames goes through this one name (the tests stand in for it,
-- and never call the real one).
function IB.ApplyPush() return applyPush() end
-- (Tests, diagnostics) how many of the game's frames Flow has moved now.
function IB.PushedCount()
    local n = 0
    for _ in pairs(pushedFrom) do n = n + 1 end
    return n
end

-------------------------------------------------------------------------------
-- Where the bar goes (0.35.1001, 0.35.1010). Docked at the top it spans the whole screen (the minimap
-- moves for it: IB.MinimapMode); docked at the bottom it sits above the game's action bars, measured
-- when placed, when the UI scale or the screen changes, after a fight and every few seconds. A Flow
-- frame still lying over the minimap is a problem record (ns.problems.Note), so the diagnostics say so.
-------------------------------------------------------------------------------
IB.BELOW = { "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight" }
IB.FIT_EVERY = 5    -- seconds between re-checks while the bar ticks
-- Flow frames that must never lie over the minimap.
IB.OWN = { "FlowInfoBar", "FlowUnitFrame_player", "FlowUnitFrame_target", "FlowUnitFrame_targettarget",
    "FlowUnitFrame_pet" }

-- Pure: do two rects { left, right, bottom, top } overlap (by more than a pixel)?
function IB.Overlap(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    return a.left < b.right - 1 and b.left < a.right - 1 and a.bottom < b.top - 1 and b.bottom < a.top - 1
end

-- Pure: how high a bottom-docked bar sits: on top of the highest of `rects` standing at
-- the bottom of the screen (their bottom within 8 of it). -> y
function IB.BottomY(rects)
    local y = 0
    for _, r in ipairs(rects or {}) do
        if r.bottom <= 8 and r.top > y then y = r.top end
    end
    return math.floor(y + 0.5)
end

-- A shown frame's rect in UIParent's units, nil when it has none. (Reading is all: nothing is moved.)
local function rectOf(name)
    local f = _G[name]
    if not (f and f.IsShown and f.GetLeft) then return nil end
    local ok, shown = pcall(f.IsShown, f)
    if not ok or not shown then return nil end
    local l, r, b, t = num(f:GetLeft()), num(f:GetRight()), num(f:GetBottom()), num(f:GetTop())
    if not (l and r and b and t) or r - l < 1 or t - b < 1 then return nil end
    local k = (num(f:GetEffectiveScale()) or 1) / (num(UIParent:GetEffectiveScale()) or 1)
    return { left = l * k, right = r * k, bottom = b * k, top = t * k, name = name }
end
local function rectsOf(names)
    local out = {}
    for _, n in ipairs(names) do
        local ok, r = pcall(rectOf, n)
        if ok and r then out[#out + 1] = r end
    end
    return out
end

-- Pure: the names of the Flow frames among `own` (rects) that lie over `mini`. -> { names }
function IB.Covering(own, mini)
    local out = {}
    if not mini then return out end
    for _, r in ipairs(own or {}) do
        if IB.Overlap(r, mini) then out[#out + 1] = r.name end
    end
    return out
end
local function noteCovering()
    if not (ns.problems and ns.problems.Note) then return end
    for _, name in ipairs(IB.Covering(rectsOf(IB.OWN), rectOf("Minimap"))) do
        ns.problems.Note("overlap", name, name .. " lies over the minimap")
    end
end

local function place()
    local d = saved()
    local where = dock()
    bar:ClearAllPoints()
    barLeft, barW, barY = 0, nil, 0
    if where == "top" then
        bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
        bar:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
    elseif where == "bottom" then
        barY = IB.BottomY(rectsOf(IB.BELOW))
        bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, barY)
        bar:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, barY)
    else
        local p = d.infoBarPoint
        if type(p) == "table" and type(p[1]) == "string" and finite(p[3]) and finite(p[4]) then
            bar:SetPoint(p[1], UIParent, p[2] or p[1], p[3], p[4])
        else
            bar:SetPoint("TOP", UIParent, "TOP", 0, -20)
        end
    end
    -- The same dark bar as Flow's title bars, as see-through as you set it.
    local a = IB.Clamp(d.infoBarOpacity, 0, 100, IB.OPACITY) / 100
    local c = ns.theme.BAR
    bar.bg:SetColorTexture(c[1], c[2], c[3], a)
    -- Flow's accent on the edge facing the screen.
    bar.edgeTop:SetShown(where ~= "top")
    bar.edgeBottom:SetShown(where ~= "bottom")
end

local function build()
    if bar then return bar end
    bar = CreateFrame("Frame", "FlowInfoBar", UIParent)
    -- On purpose, and unlike every Flow window: a background bar is the lowest thing on screen, so
    -- the minimap, the game's frames and every Flow window draw over it. It has no title bar and
    -- isn't one of the windows that stack (ns.windows): it never comes forward.
    bar:SetFrameStrata("BACKGROUND")
    bar:SetFrameLevel(0)
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetHeight(barHeight())
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints(bar)
    local function edge(a, b)
        local t = bar:CreateTexture(nil, "BORDER")
        t:SetPoint(a, bar, a, 0, 0)
        t:SetPoint(b, bar, b, 0, 0)
        t:SetHeight(1)
        local o = ns.theme.arrow
        t:SetColorTexture(o[1], o[2], o[3], 0.7)
        return t
    end
    bar.edgeTop = edge("TOPLEFT", "TOPRIGHT")
    bar.edgeBottom = edge("BOTTOMLEFT", "BOTTOMRIGHT")

    bar:SetScript("OnDragStart", function(self)
        if dock() ~= "free" or saved().infoBarLocked then return end
        self.moving = true
        self:StartMoving()
    end)
    bar:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = nil
        self:StopMovingOrSizing()
        if dock() ~= "free" then return end
        self:SetUserPlaced(false)
        local a, _, r, x, y = self:GetPoint(1)
        if a then db().infoBarPoint = { a, r or a, x, y } end
    end)
    bar:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then IB.OpenBarMenu() end
    end)

    -- Each chosen item on its own events (registered in IB.Refresh, none while hidden).
    bar:SetScript("OnEvent", function(_, event)
        local hit = {}
        for _, id in ipairs(ids) do
            local def = item(id)
            for _, ev in ipairs(def and type(def.events) == "table" and def.events or {}) do
                if ev == event then
                    read(id)
                    hit[#hit + 1] = id
                end
            end
        end
        renderIfChanged(hit)
    end)
    return bar
end
-- Placed again, and laid out again only when the room changed (the buffs grew, the minimap moved, the scale).
function IB.Fit()
    if not (bar and bar:IsShown()) then return false end
    local l, w, y = barLeft, barW, barY
    place()
    pcall(noteCovering)
    if l == barLeft and w == barW and y == barY then return false end
    render()
    return true
end
-- (Tests) where the bar was put: x, width (nil: the screen's), the bottom's y.
function IB.Placed() return barLeft, barW, barY end
-- The screen changing size or scale, the world loading, a fight ending: fit again.
local screenWatch = CreateFrame("Frame")
for _, ev in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
    pcall(screenWatch.RegisterEvent, screenWatch, ev)
end
screenWatch:SetScript("OnEvent", function()
    if bar and bar:IsShown() then pcall(IB.Fit) end
end)

-- (Tests) the bar's frame and its item buttons, once it has been shown.
function IB.Frame() return bar end
function IB.Buttons() return items end

-------------------------------------------------------------------------------
-- XP and reputation along the bar (0.35.1002: "we should consider integrating the XP bar and the
-- reputation bar ... I wish it had more of a progress bar"). Two thin strips hang from the bar's
-- edge facing the screen: experience (rested shown as a paler stretch ahead of it), then the watched
-- faction's standing. Hover them for the numbers. On while the bar is (right-click: "XP and
-- reputation strips"); a strip with nothing to show (top level, no faction watched) is left out.
-- A second tick, off at first, fades the game's own XP and reputation bars while the strips stand
-- in for them (ns.fade: see-through and not clickable, out of a fight, put back as they were).
-------------------------------------------------------------------------------
IB.STRIP = 3
IB.GAME_BARS = { "MainMenuExpBar", "ReputationWatchBar", "MainMenuBarMaxLevelBar", "StatusTrackingBarManager" }
IB.PROGRESS_LABEL = "XP and reputation strips"
IB.HIDE_BARS_LABEL = "Hide the game's XP and reputation bars"

-- Pure: the strips' fills from the xp and rep items' read values. -> { xp, rested, rep } (each 0..1 or nil)
function IB.ProgressParts(xv, rv)
    local out = {}
    local cur, max, rested = xp(xv)
    if cur then
        out.xp = math.min(1, math.max(0, cur / max))
        out.rested = math.min(1, (cur + rested) / max)
    end
    local name, have, width = rep(rv)
    if name and width > 0 then out.rep = math.min(1, math.max(0, have / width)) end
    return out
end
function IB.ProgressOn() return saved().infoBarProgress ~= false end
function IB.HideBarsOn() return saved().infoBarHideBars == true end
-- Pure: fade the game's bars? Only while the strips are there to stand in for them.
function IB.FadeWanted(tick, shown, progress) return tick == true and shown == true and progress == true end
-- Everything that fades the game's bars goes through this one name (the tests stand in for it).
function IB.FadeGame(on) if ns.fade then return ns.fade.Set("infoBarXP", IB.GAME_BARS, on) end end
-- The bag buttons fold only while the bag item is on the bar to stand in for them.
function IB.FoldOn() return saved().infoBarFoldBags == true end
function IB.FoldGame(on) if ns.fade then return ns.fade.Set("infoBarBags", IB.BAG_BUTTONS, on) end end
local function applyFade()
    IB.FadeGame(IB.FadeWanted(IB.HideBarsOn(), IB.Shown(), IB.ProgressOn()))
    IB.FoldGame(IB.FadeWanted(IB.FoldOn(), IB.Shown(), IB.IsChosen("bags")))
    if IB.HideAddonButtonsOn() then IB.FadeAddonButtons(IB.Shown()) end
    IB.ApplyPop()
    if IB.PinnedOn() and IB.Shown() and IB.MinimapMode() == "popup" and not IB.Popped() and not InCombatLockdown() then
        IB.ToggleMinimap(true)
    end
end
function IB.SetFold(on)
    db().infoBarFoldBags = on and true or nil
    if on and not IB.IsChosen("bags") then
        IB.SetItem("bags", true)   -- (the one button the others fold into; Refresh fades them)
        return
    end
    applyFade()
end

local progVals = {}
local function progTip(self)
    local tt = ns.Tip(self, dock() == "bottom" and "ANCHOR_TOP" or "ANCHOR_BOTTOM")
    local lines = {}
    for _, id in ipairs({ "xp", "rep" }) do
        local d = IB.Detail(id, progVals[id], ctx)
        if d then lines[#lines + 1] = d end
        local def = item(id)
        if def and def.extra then
            local ok, more = pcall(def.extra, progVals[id], ctx)
            if ok and type(more) == "table" then for _, l in ipairs(more) do lines[#lines + 1] = l end end
        end
    end
    ns.TipLines(tt, lines)
    tt:Show()
end
local function strip(parent, c, alpha)
    local s = CreateFrame("StatusBar", nil, parent)
    s:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    s:SetStatusBarColor(c[1], c[2], c[3], alpha or 1)
    s:SetMinMaxValues(0, 1)
    s:SetHeight(IB.STRIP)
    return s
end
local function buildProgress()
    if bar.prog then return bar.prog end
    local p = CreateFrame("Frame", nil, bar)
    p:SetFrameLevel(bar:GetFrameLevel() + 2)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints(p)
    local xc = (ns.theme.modes and ns.theme.modes.xp) or ns.theme.arrow
    p.rested = strip(p, ns.theme.user, 0.45)
    p.xp = strip(p, xc)
    p.xp:SetFrameLevel(p.rested:GetFrameLevel() + 1)
    p.rep = strip(p, ns.theme.good)
    p:EnableMouse(true)
    p:SetScript("OnEnter", function(self) pcall(progTip, self) end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then IB.OpenBarMenu() end end)
    p:SetScript("OnEvent", function() pcall(IB.DrawProgress) end)
    bar.prog = p
    return p
end
-- Draws the strips again (read fresh), or puts them away.
function IB.DrawProgress()
    if not bar then return false end
    local on = IB.Shown() and IB.ProgressOn()
    if not on then
        if bar.prog then bar.prog:UnregisterAllEvents(); bar.prog:Hide() end
        return false
    end
    local p = buildProgress()
    for _, ev in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "UPDATE_FACTION" }) do
        pcall(p.RegisterEvent, p, ev)
    end
    for _, id in ipairs({ "xp", "rep" }) do
        local def = item(id)
        local ok, v = false, nil
        if def then ok, v = pcall(def.read) end
        progVals[id] = ok and v or nil
    end
    local parts = IB.ProgressParts(progVals.xp, progVals.rep)
    local rows = {}
    if parts.xp then rows[#rows + 1] = "xp" end
    if parts.rep then rows[#rows + 1] = "rep" end
    if #rows == 0 then p:Hide(); return false end
    local below = dock() ~= "bottom"
    p:ClearAllPoints()
    if below then
        p:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
        p:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    else
        p:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 0)
        p:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 0)
    end
    p:SetHeight(#rows * IB.STRIP + (#rows - 1))
    local c = ns.theme.BAR
    p.bg:SetColorTexture(c[1], c[2], c[3], 0.9)
    local function put(s, i)
        s:ClearAllPoints()
        local off = (i - 1) * (IB.STRIP + 1)
        if below then
            s:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -off)
            s:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -off)
        else
            s:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, off)
            s:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, off)
        end
        s:Show()
    end
    p.xp:Hide(); p.rested:Hide(); p.rep:Hide()
    for i, id in ipairs(rows) do
        if id == "xp" then
            put(p.xp, i); put(p.rested, i)
            p.xp:SetValue(parts.xp)
            p.rested:SetValue(parts.rested)
        else
            put(p.rep, i)
            p.rep:SetValue(parts.rep)
        end
    end
    p:Show()
    return true
end
function IB.SetProgress(on)
    if on then db().infoBarProgress = nil else db().infoBarProgress = false end
    pcall(IB.DrawProgress)
    applyFade()
end
function IB.SetHideBars(on)
    db().infoBarHideBars = on and true or nil
    applyFade()
end

-- Everything follows the saved choices: shown or not, which items, the look.
function IB.Refresh()
    if not IB.Shown() then
        stopTicker()
        if bar then
            bar:UnregisterAllEvents()
            bar:Hide()
        end
        values, ids, shownText = {}, {}, {}
        pcall(IB.DrawProgress)
        IB.ApplyPush()   -- (puts back what the push moved; nothing at all when it moved nothing)
        applyFade()
        return
    end
    build()
    local _, class = UnitClass("player")
    local allowed = {}
    for _, id in ipairs(IB.Available(class)) do allowed[id] = true end
    ids = {}
    for _, id in ipairs(IB.Chosen()) do if allowed[id] then ids[#ids + 1] = id end end
    values = {}
    bar:UnregisterAllEvents()
    local seen = {}
    for _, id in ipairs(ids) do
        local def = item(id)
        for _, ev in ipairs(def and type(def.events) == "table" and def.events or {}) do
            if not seen[ev] then seen[ev] = true; pcall(bar.RegisterEvent, bar, ev) end
        end
        read(id)
    end
    place()
    render()
    bar:Show()
    pcall(noteCovering)
    pcall(IB.DrawProgress)
    startTicker()
    IB.ApplyPush()
    applyFade()
end

function IB.SetShown(on)
    db().infoBar = on and true or false
    IB.Refresh()
end
function IB.SetMinimap(mode)
    for _, x in ipairs(IB.MINIMAP_MODES) do
        if x[1] == mode then
            db().infoBarMinimap = mode
            -- In the bar: the items that stand in for what the minimap showed come with it.
            if mode == "popup" then
                local list = IB.Chosen()
                for _, id in ipairs({ "location", "mail", "addons" }) do list = IB.With(list, id, true) end
                db().infoBarMetrics = table.concat(list, " ")
            end
            IB.Refresh()
            return true
        end
    end
    return false
end

-------------------------------------------------------------------------------
-- The minimap in the bar (0.35.1014: "left-click pops the minimap out under it; click again or click
-- away to close, or pin it to stay"; SexyMap and ElvUI hide the minimap's clutter the same way).
-- With Minimap: In the bar, the game's minimap is see-through and not clickable (ns.fade) until the
-- location item is clicked; then it stands just under that item, whole, until clicked again, a click
-- lands anywhere else (unless pinned), the choice changes or the bar goes. Moving it and putting it back
-- is done out of a fight only; a click in one says so.
-------------------------------------------------------------------------------
local popped, popFrom, popWatch
IB.POP_NAMES = { "MinimapCluster", "Minimap" }
function IB.Popped() return popped == true end
function IB.PinnedOn() return saved().infoBarMiniPinned == true end
-- Pure: should the minimap be faded? In the bar, shown, and not popped out.
function IB.PopFade(mode, shown, isPopped) return mode == "popup" and shown == true and not isPopped end
-- Everything that moves or fades the minimap for the pop-out goes through these two names (the tests stand in).
function IB.PopFadeGame(on) if ns.fade then return ns.fade.Set("infoBarMiniPop", IB.POP_NAMES, on) end end
function IB.PopMove(open, anchor)
    local m = _G.MinimapCluster
    if not (m and m.GetPoint and m.SetPoint) then return false end
    if open then
        if not popFrom and m:GetNumPoints() == 1 then
            local p, rel, rp, x, y = m:GetPoint(1)
            popFrom = { p, rel, rp, x, y }
        end
        if not anchor then return false end
        m:ClearAllPoints()
        m:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
        return true
    end
    if popFrom then
        m:ClearAllPoints()
        m:SetPoint(popFrom[1], popFrom[2] or UIParent, popFrom[3] or popFrom[1], popFrom[4] or 0, popFrom[5] or 0)
        popFrom = nil
    end
    return true
end
local function locationButton()
    for _, b in ipairs(items) do if b.id == "location" and b:IsShown() then return b end end
end
local function applyPop()
    if popped and not (IB.MinimapMode() == "popup" and IB.Shown()) then popped = false end
    if not InCombatLockdown() and not popped then pcall(IB.PopMove, false) end
    IB.PopFadeGame(IB.PopFade(IB.MinimapMode(), IB.Shown(), popped))
end
IB.ApplyPop = applyPop
function IB.ToggleMinimap(open)
    if open == nil then open = not popped end
    if InCombatLockdown() then
        ns:Print(IB.NAME .. ": the minimap can't be moved in a fight; click again after it.")
        return false
    end
    if open then
        local b = locationButton()
        if not (b and IB.MinimapMode() == "popup") then return false end
        popped = true
        pcall(IB.PopMove, true, b)
        if not popWatch then
            popWatch = CreateFrame("Frame")
            popWatch:SetScript("OnEvent", function()
                if not popped or IB.PinnedOn() then return end
                local m = _G.MinimapCluster
                local lb = locationButton()
                if (m and m:IsMouseOver()) or (lb and lb:IsMouseOver()) then return end
                IB.ToggleMinimap(false)
            end)
        end
        pcall(popWatch.RegisterEvent, popWatch, "GLOBAL_MOUSE_DOWN")
    else
        popped = false
        if popWatch then popWatch:UnregisterAllEvents() end
    end
    applyPop()
    return true
end
function IB.SetPinned(on)
    if not on and popped then db().infoBarMiniPinned = nil; IB.ToggleMinimap(false) return end
    db().infoBarMiniPinned = on and true or nil
    if on and not popped then IB.ToggleMinimap(true) end
end

-- The add-on buttons' menu: a row per button (clicks it for you), then the tick that fades them off the minimap.
function IB.HideAddonButtonsOn() return saved().infoBarHideAddonButtons == true end
function IB.FadeAddonButtons(on)
    if not ns.fade then return end
    local names = {}
    for _, b in ipairs(IB.AddonButtons()) do names[#names + 1] = b.name end
    return ns.fade.Set("infoBarAddonButtons", names, on)
end
function IB.AddonRows()
    local rows = { { title = true, text = "Other add-ons' minimap buttons" } }
    local list = IB.AddonButtons()
    for _, b in ipairs(list) do
        local pic = b.icon and ("|T" .. tostring(b.icon) .. ":14:14|t ") or ""
        rows[#rows + 1] = { kind = "addonButton", name = b.name, text = pic .. b.label,
            tip = "Opens " .. b.label .. "'s own button, as a click on it on the minimap would.", func = function()
            local fn = b.frame.GetScript and b.frame:GetScript("OnClick")
            if fn then
                local ok, err = pcall(fn, b.frame, "LeftButton")
                if not ok then ns:Log("infobar", b.name .. ": " .. tostring(err)) end
            end
        end }
    end
    if #list == 0 then rows[#rows + 1] = { text = "None of your other add-ons has a minimap button", disabled = true } end
    rows[#rows + 1] = { sep = true }
    rows[#rows + 1] = { kind = "hideAddonButtons", text = "Hide them on the minimap", stay = true,
        checked = IB.HideAddonButtonsOn(), tip = "See-through and not clickable there; here they still work. " .. IB.NOT_CHECKED,
        refresh = function(it) it.checked = IB.HideAddonButtonsOn() end,
        func = function()
            db().infoBarHideAddonButtons = (not IB.HideAddonButtonsOn()) or nil
            IB.FadeAddonButtons(IB.HideAddonButtonsOn() and IB.Shown())
        end }
    return rows
end
function IB.OpenAddonMenu() return ns.menu:Open(IB.AddonRows(), { again = IB.AddonRows }) end

-------------------------------------------------------------------------------
-- The diagnostics ("--- top bar", 0.35.1051). Flow Top Bar leans on game frames and functions that
-- classic had and Forever may not: these lines say which are there, so a tick that does nothing
-- (a bar that won't fade, a click that opens no bag) is told from the game, not guessed.
-------------------------------------------------------------------------------
IB.GAME_FUNCS = { "ToggleAllBags", "OpenAllBags", "ToggleBackpack", "ToggleKeyRing", "HasNewMail",
    "GetLatestThreeSenders", "ChatFrame_OpenChat", "GetWatchedFactionInfo", "GetXPExhaustion", "ToggleCalendar",
    "ToggleGuildFrame" }
-- Pure: "name yes, other no" for each of `names`, by has(name).
function IB.Presence(names, has)
    local out = {}
    for _, n in ipairs(names or {}) do out[#out + 1] = n .. (has(n) and " yes" or " no") end
    return table.concat(out, ", ")
end
-- (26.51.3) The watched faction as each API this client has answers it, raw: "rep says n/a while I watch one"
-- is told here (which API, nil or a table and its fields), not guessed.
function IB.RawText(x)
    if type(x) ~= "table" then return tostring(x) end
    local keys = {}
    for k in pairs(x) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. tostring(x[k]) end
    return "{" .. table.concat(out, " ") .. "}"
end
function IB.RepLine()
    local parts = {}
    for _, api in ipairs(IB.RepApis()) do
        local res
        if api == "GetWatchedFactionInfo" then res = { pcall(GetWatchedFactionInfo) }
        else res = { pcall(C_Reputation.GetWatchedFactionData) } end
        local said = {}
        for i = 2, math.max(table.maxn(res), 2) do said[#said + 1] = IB.RawText(res[i]) end
        parts[#parts + 1] = api .. (res[1] and " -> " or " error ") .. table.concat(said, ", ")
    end
    local bar = tostring(shownText.rep or "no text"):gsub("|", "!")
    return "rep: " .. (#parts > 0 and table.concat(parts, "; ") or "no API for the watched faction") .. "; on the bar " .. bar
end
local mouseDownOK
function IB.Lines()
    local d = saved()
    local out = {}
    out[#out + 1] = string.format("shown %s, dock %s, minimap %s, popped %s, pinned %s, strips %s, hide bars %s, fold bags %s, hide add-on buttons %s",
        tostring(IB.Shown()), dock(), IB.MinimapMode(), tostring(IB.Popped()), tostring(IB.PinnedOn()), tostring(IB.ProgressOn()),
        tostring(IB.HideBarsOn()), tostring(IB.FoldOn()), tostring(IB.HideAddonButtonsOn()))
    out[#out + 1] = "items: " .. tostring(d.infoBarMetrics or IB.DEFAULT)
    -- (0.35.1052) The clock as the game gives it beside what the bar shows: "the tip says server time but the
    -- bar doesn't show it" is told here (a tile left out for room, a server time the game won't give).
    local gh, gm
    if GetGameTime then gh, gm = GetGameTime() end
    local clockShown = false
    for _, b in ipairs(items) do if b.id == "clock" and b:IsShown() then clockShown = true end end
    out[#out + 1] = string.format("clock: mode %s, GetGameTime %s:%s, local %s, on the bar %s (%s)", IB.ClockMode(),
        tostring(num(gh)), tostring(num(gm)), date("%H:%M"), clockShown and "shown" or "not shown",
        tostring(shownText.clock or "no text"):gsub("|", "!"))
    local frame = function(n) return type(_G[n]) == "table" end
    out[#out + 1] = "xp bars: " .. IB.Presence(IB.GAME_BARS, frame)
    out[#out + 1] = "bag buttons: " .. IB.Presence(IB.BAG_BUTTONS, frame)
    out[#out + 1] = "minimap: " .. IB.Presence(IB.POP_NAMES, frame)
    out[#out + 1] = "functions: " .. IB.Presence(IB.GAME_FUNCS, function(n) return type(_G[n]) == "function" end)
    out[#out + 1] = "game buttons: " .. IB.Presence({ "GameTimeFrame", "GuildMicroButton", "SocialsMicroButton" }, frame)
    out[#out + 1] = IB.RepLine()
    local cal = C_Calendar and type(C_Calendar.GetNumPendingInvites) == "function"
    local lib = LibStub and LibStub("LibDBIcon-1.0", true)
    if mouseDownOK == nil then
        local probe = CreateFrame("Frame")
        mouseDownOK = pcall(probe.RegisterEvent, probe, "GLOBAL_MOUSE_DOWN") and true or false
        probe:UnregisterAllEvents()
    end
    local okA, list = pcall(IB.AddonButtons)
    out[#out + 1] = string.format("calendar invites %s, LibDBIcon %s, add-on buttons found %s, GLOBAL_MOUSE_DOWN %s",
        cal and "yes" or "no", lib and "yes" or "no", okA and tostring(#list) or "error", mouseDownOK and "yes" or "no")
    local faded = ns.fade and ns.fade.Changed() or {}
    out[#out + 1] = "faded now: " .. (#faded > 0 and table.concat(faded, ", ") or "none")
    local uf = ns.unitFrames
    if uf then
        local shows = {}
        for _, k in ipairs(uf.KINDS or {}) do shows[#shows + 1] = k[1] .. (uf.Shows(k[1]) and " on" or " off") end
        out[#out + 1] = string.format("unit frames: on %s, locked %s, text %s, %s", tostring(uf.Enabled()), tostring(uf.Locked()),
            uf.TextMode(), table.concat(shows, ", "))
    end
    return out
end
function IB.SetPush(on)
    db().infoBarPushOn = on and true or nil
    IB.ApplyPush()
end
function IB.SetDock(where)
    if not IB.DOCKS[where] then return false end
    db().infoBarDock = where
    IB.Refresh()
    return true
end
local function setChosen(list)
    db().infoBarMetrics = table.concat(list, " ")
    IB.Refresh()
end
function IB.SetItem(id, on)
    setChosen(IB.With(IB.Chosen(), id, on))
    if id == "coords" and on then pcall(IB.CoordsHint) end
end
function IB.IsChosen(id)
    for _, x in ipairs(IB.Chosen()) do if x == id then return true end end
    return false
end

-------------------------------------------------------------------------------
-- The menus. Every row is built by its own small function, in a pcall: one that
-- fails is logged and left out, and the menu still opens. Each row says what it
-- is (`kind`) for the tests.
-------------------------------------------------------------------------------
local function rowsFrom(parts)
    local rows = {}
    for _, fn in ipairs(parts) do
        local ok, row = pcall(fn)
        if ok and type(row) == "table" then rows[#rows + 1] = row
        elseif not ok then ns:Log("infobar", "a menu row failed: " .. tostring(row)) end
    end
    return rows
end
IB._RowsFrom = rowsFrom   -- (tests)

-- A tick that stays open: get() says whether it's on, set(on) changes it.
local function tick(kind, text, get, set, more)
    local row = { kind = kind, text = text, stay = true, checked = get() and true or false,
        refresh = function(it) it.checked = get() and true or false end,
        func = function() set(not get()) end }
    for k, v in pairs(more or {}) do row[k] = v end
    return row
end

-- The bar's right-click menu: a tick per item, the look, where it sits.
function IB.BarRows()
    local _, class = UnitClass("player")
    local parts = { function() return { title = true, text = IB.NAME .. ": items" } end }
    for _, id in ipairs(IB.Available(class)) do
        parts[#parts + 1] = function()
            return tick("item", nameOf(id), function() return IB.IsChosen(id) end, function(on) IB.SetItem(id, on) end, { id = id })
        end
    end
    parts[#parts + 1] = function() return { title = true, text = "Look" } end
    parts[#parts + 1] = function()
        return tick("labels", "Show labels", function() return saved().infoBarLabels == true end, function(on)
            local d = db()
            d.infoBarLabels = on and true or nil
            d.infoBarLabel = nil
            IB.Refresh()
        end, { tip = "\"21.8g Gold\" instead of \"21.8g\". Click an item to set it for that item alone." })
    end
    parts[#parts + 1] = function() return { title = true, text = "Clock" } end
    for _, m in ipairs(IB.CLOCK_MODES) do
        parts[#parts + 1] = function()
            return { kind = "clockmode", mode = m[1], text = m[2], radio = true, stay = true, checked = IB.ClockMode() == m[1],
                refresh = function(it) it.checked = IB.ClockMode() == m[1] end,
                func = function() IB.SetClockMode(m[1]) end }
        end
    end
    parts[#parts + 1] = function()
        return tick("progress", IB.PROGRESS_LABEL, IB.ProgressOn, IB.SetProgress,
            { tip = "Two thin strips along the bar: your experience (rested paler, ahead of it) and the faction you watch. Hover them for the numbers." })
    end
    parts[#parts + 1] = function()
        return tick("hidebars", IB.HIDE_BARS_LABEL, IB.HideBarsOn, IB.SetHideBars,
            { minor = true, tip = "While the strips are on, the game's own XP and reputation bars are see-through and not clickable (after a fight, if you're in one); off: back as they were. " .. IB.NOT_CHECKED })
    end
    parts[#parts + 1] = function()
        return tick("fold", IB.FOLD_LABEL, IB.FoldOn, IB.SetFold,
            { minor = true, tip = "The game's backpack, bag and keyring buttons go see-through and not clickable while the bag item is on this bar; click it to open every bag, Shift-click for the keyring. Off: back as they were. " .. IB.NOT_CHECKED })
    end
    parts[#parts + 1] = function() return { title = true, text = "Position" } end
    for _, p in ipairs(IB.DOCK_NAMES) do
        parts[#parts + 1] = function()
            return { kind = "dock", dock = p[1], text = p[2], radio = true, stay = true, checked = dock() == p[1],
                refresh = function(it) it.checked = dock() == p[1] end,
                func = function() IB.SetDock(p[1]) end }
        end
    end
    parts[#parts + 1] = function() return { title = true, text = "Minimap" } end
    for _, m in ipairs(IB.MINIMAP_MODES) do
        parts[#parts + 1] = function()
            return { kind = "minimap", mode = m[1], text = m[2], radio = true, stay = true, checked = IB.MinimapMode() == m[1],
                refresh = function(it) it.checked = IB.MinimapMode() == m[1] end,
                func = function() IB.SetMinimap(m[1]) end }
        end
    end
    parts[#parts + 1] = function()
        return tick("lock", "Lock the free bar", function() return saved().infoBarLocked == true end,
            function(on) db().infoBarLocked = on and true or nil end, { minor = true })
    end
    parts[#parts + 1] = function()
        return tick("push", "At the top: move the game's frames down", function() return saved().infoBarPushOn == true end,
            IB.SetPush, { minor = true, tip = IB.PUSH_TIP })
    end
    parts[#parts + 1] = function() return { title = true, text = "More" } end
    parts[#parts + 1] = function()
        return { kind = "settings", text = "Settings (Flow Settings, at this bar's)", disabled = InCombatLockdown() or nil,
            func = function() ns.settings:OpenFor("infobar") end }
    end
    parts[#parts + 1] = function()
        return { kind = "hide", text = "Hide " .. IB.NAME, func = function()
            IB.SetShown(false)
            ns:Print(IB.NAME .. " is hidden. To show it again: Flow Settings, On their windows; or /flow infobar on.")
        end }
    end
    return rowsFrom(parts)
end

-- One item's menu: its label, its side, off the bar; then the bar's own.
function IB.ItemRows(id)
    local parts = {
        function() return { title = true, text = nameOf(id) } end,
        function()
            return tick("label", "Show label", function() return labelOn(id) end, function(on)
                local d = db()
                d.infoBarLabel = type(d.infoBarLabel) == "table" and d.infoBarLabel or {}
                d.infoBarLabel[id] = on and true or false
                IB.Refresh()
            end, { id = id })
        end,
        function()
            return tick("side", "On the right side", function() return IB.Side(id, saved().infoBarSide) == "right" end, function(on)
                local d = db()
                d.infoBarSide = type(d.infoBarSide) == "table" and d.infoBarSide or {}
                d.infoBarSide[id] = on and "right" or "left"
                IB.Refresh()
            end, { id = id })
        end,
        function()
            if id ~= "location" or IB.MinimapMode() ~= "popup" then return nil end
            return tick("pin", "Keep the minimap open (pin)", IB.PinnedOn, IB.SetPinned, { id = id })
        end,
        function() return { kind = "remove", id = id, text = "Remove from the bar", func = function() IB.SetItem(id, false) end } end,
        function() return { sep = true } end,
    }
    local rows = rowsFrom(parts)
    local ok, more = pcall(IB.BarRows)
    if ok and type(more) == "table" then
        for _, r in ipairs(more) do rows[#rows + 1] = r end
    elseif not ok then ns:Log("infobar", "the bar's rows failed: " .. tostring(more)) end
    return rows
end
-- A click on an item: its own action on the left button when it has one, else its options.
function IB.ClickItem(id, button)
    local def = item(id)
    if button ~= "RightButton" and def and type(def.click) == "function" then
        local ok, res = pcall(def.click, button)
        if not ok then ns:Log("infobar", id .. " click: " .. tostring(res)) end
        if res ~= "menu" then return "click" end
    end
    IB.OpenItemMenu(id)
    return "menu"
end
function IB.OpenBarMenu()
    return ns.menu:Open(IB.BarRows(), { again = IB.BarRows })
end
function IB.OpenItemMenu(id)
    if not item(id) then return IB.OpenBarMenu() end
    return ns.menu:Open(IB.ItemRows(id), { again = function() return IB.ItemRows(id) end })
end

ns:On("PLAYER_LOGIN", function() pcall(IB.Refresh) end)

-------------------------------------------------------------------------------
-- Flow Settings: two ticks, both off until you tick them. Everything else (which
-- items, where it sits, labels) is in the bar's own menu and /flow infobar.
-------------------------------------------------------------------------------
IB.LABEL = IB.NAME
IB.BOTTOM_LABEL = IB.NAME .. " at the bottom of the screen"
IB.PUSH_LABEL = IB.NAME .. " at the top moves the game's frames down"
IB.PUSH_TIP = "Only while " .. IB.NAME .. " is docked at the top: the minimap, your buffs, your own and your target's frame and the quest list move down by the bar's height, so the bar covers none of them (after a fight, if you're in one). Off: each goes back where the game had it; one you've moved since stays where you put it. " .. IB.NOT_CHECKED
if ns.settings and ns.settings.AddCheck then
    local SYN = { "info", "bar", "titan", "panel", "gold", "bags", "durability", "experience", "xp", "reputation",
        "clock", "fps", "latency", "hearthstone", "location", "coordinates", "ammo", "shards", "guild", "friends" }
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = IB.LABEL, note = IB.NOT_CHECKED,
        editMode = true, frame = "FlowInfoBar",
        tip = "A dark bar across the top of the screen with the items you pick: gold, free bag slots, durability, experience and the clock at first. Hover an item for details, click it for its options; right-click the bar to pick items and where it sits (top, bottom, or free to drag). Off unless you tick it. /flow infobar",
        synonyms = SYN,
        get = function() return IB.Shown() end,
        set = function(on) IB.SetShown(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = IB.BOTTOM_LABEL, note = IB.NOT_CHECKED,
        tip = "Off: " .. IB.NAME .. " runs along the top, all the way across, the minimap where the game puts it (right-click the bar: Minimap). On: along the bottom, just above the game's action bars. (Right-click the bar for Free, to drag it anywhere.)",
        synonyms = { "info", "bar", "top", "bottom", "position", "minimap" },
        get = function() return dock() == "bottom" end,
        set = function(on) IB.SetDock(on and "bottom" or "top") end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = IB.HIDE_BARS_LABEL, note = IB.NOT_CHECKED,
        tip = "While " .. IB.NAME .. " shows its XP and reputation strips, the game's own XP and reputation bars are see-through and not clickable (after a fight, if you're in one). Off: back as they were.",
        synonyms = { "xp", "experience", "reputation", "rep", "bar", "hide" },
        get = function() return IB.HideBarsOn() end,
        set = function(on) IB.SetHideBars(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = IB.FOLD_LABEL, note = IB.NOT_CHECKED,
        tip = "The game's backpack, bag and keyring buttons go see-through and not clickable while " .. IB.NAME .. " shows its bag item (free slots): click it to open every bag, Shift-click for the keyring. Ticking it puts the bag item on the bar. Off: back as they were.",
        synonyms = { "bags", "bag", "keyring", "backpack", "buttons", "fold", "collapse" },
        get = function() return IB.FoldOn() end,
        set = function(on) IB.SetFold(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = IB.PUSH_LABEL, note = IB.NOT_CHECKED,
        tip = IB.PUSH_TIP,
        synonyms = { "info", "bar", "minimap", "buffs", "push", "overlap" },
        get = function() return saved().infoBarPushOn == true end,
        set = function(on) IB.SetPush(on) end,
    })
end

ns.commands.infobar = function(arg)
    arg = (arg or ""):lower()
    local word, rest = arg:match("^(%S*)%s*(.-)%s*$")
    local bad
    if word == "on" or word == "off" then IB.SetShown(word == "on")
    elseif IB.DOCKS[word] then db().infoBarDock = word
    elseif word == "lock" or word == "unlock" then db().infoBarLocked = (word == "lock") or nil
    elseif word == "labels" or word == "nolabels" then
        local d = db()
        d.infoBarLabels, d.infoBarLabel = (word == "labels") or nil, nil
    elseif word == "font" then db().infoBarFont = IB.Clamp(rest, 8, 24, IB.FONT)
    elseif word == "opacity" then db().infoBarOpacity = IB.Clamp(rest, 0, 100, IB.OPACITY)
    elseif word == "show" and #IB.Parse(rest) > 0 then db().infoBarMetrics = table.concat(IB.Parse(rest), " ")
    elseif word == "add" or word == "remove" then
        local id = IB.Id(rest)
        if id then db().infoBarMetrics = table.concat(IB.With(IB.Chosen(), id, word == "add"), " ") else bad = rest end
    elseif word == "reset" then
        local d = db()
        d.infoBarPoint, d.infoBarDock = nil, "top"
    elseif word == "push" and (rest == "on" or rest == "off") then db().infoBarPushOn = (rest == "on") or nil
    elseif word == "minimap" then
        if not IB.SetMinimap(rest) then ns:Print(IB.NAME .. ": /flow infobar minimap game or popup.") end
    end
    if word ~= "" then IB.Refresh() end
    local _, class = UnitClass("player")
    local names = IB.Available(class)   -- (what this class can pick: no ammo for a mage)
    if bad then ns:Print(IB.NAME .. ": no item called \"" .. bad .. "\".") end
    local d = saved()
    ns:Print(string.format("%s %s: %s, %s%s, text %d, background %d%%, moves the game's frames down: %s, showing: %s. /flow infobar on, off, top, bottom, free, lock, unlock, reset, labels, nolabels, push on, push off, minimap game|popup, font <8-24>, opacity <0-100>, add <item>, remove <item>, show <items>. Items: %s",
        IB.NAME, IB.NOT_CHECKED, IB.Shown() and "on" or "off", dock(), d.infoBarLocked and ", locked" or "",
        IB.Clamp(d.infoBarFont, 8, 24, IB.FONT), IB.Clamp(d.infoBarOpacity, 0, 100, IB.OPACITY),
        d.infoBarPushOn == true and "on" or "off",
        table.concat(IB.Chosen(), " "), table.concat(names, " ")))
end

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua). The same saved switch as Flow Settings, its right-click and /flow infobar.
ns:Register("menuWindow", "infobar", { label = "Top Bar", title = "Flow Top Bar", kind = "bar", order = 50,
    tip = "Flow Top Bar: gold, bag room, durability, experience and the clock across the top. Off unless you tick it.",
    get = function() return IB.Shown() end, set = function(on) IB.SetShown(on) end })
