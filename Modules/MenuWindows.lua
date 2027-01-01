-- The Flow menu's Windows section, built from a registry (0.35.987).
-- "We now have a cooldown bar and a buff bar, and those should be showing up under the windows on the
-- Flow context menu": the section was a hand-written list in Menu.lua and every bar or window added
-- since was missing. Now each feature registers its own row, in its own file:
--
--   ns:Register("menuWindow", "deaths", {
--       label = "Deaths", tip = "Flow Deaths: ...", order = 60,
--       title = "Flow Deaths",          -- its title bar's words (the coverage self-test reads them)
--       open = function() ns.deaths:Show() end,   -- a window: opened by a click
--       noCombat = true,                -- greyed in a fight: only for a row the game itself refuses then
--                                       -- (none since 26.51.47: a secure part waits, AfterCombat.lua)
--       arm = function(row) end,        -- the mouse is on its row: a press the game itself has to get (ClickOpen.lua)
--   })
--   ns:Register("menuWindow", "buffs", {
--       label = "Buffs", kind = "bar", order = 30,
--       get = function() return B.Shown() end, set = function(on) B.Set(on) end,   -- a bar: a tick
--   })
--
-- A bar's get/set are the very ones its own right-click and Flow Settings use: one saved state, and
-- turning it on shows it at once. A row may give items = fn instead (the meters' tick has three states).
-- Windows come first, then a line, then the bars; each list by order.

local _, ns = ...
local Menu = ns.menu
local MW = {}
ns.menuWindows = MW

-- Pure: the registered rows sorted into the two lists. defs: { { key, value } }.
function MW.Sorted(defs)
    local wins, bars = {}, {}
    for _, e in ipairs(defs) do
        local d = e.value
        if type(d) == "table" then
            local into = (d.kind == "bar") and bars or wins
            into[#into + 1] = { key = e.key, def = d }
        end
    end
    local function byOrder(a, b)
        local oa, ob = a.def.order or 500, b.def.order or 500
        if oa ~= ob then return oa < ob end
        return tostring(a.def.label or a.key) < tostring(b.def.label or b.key)
    end
    table.sort(wins, byOrder); table.sort(bars, byOrder)
    return wins, bars
end

-- (0.35.993) The menu's short names, where a registering file says it longer. (0.35.996: Cooldowns.lua itself says
-- "Cooldowns" now, the view is Flow Cooldowns; the entry here is kept in case.)
MW.LABEL = { cooldowns = "Cooldowns" }
function MW.Label(key, d) return MW.LABEL[key] or d.label or key end

local function fightNow() return InCombatLockdown and InCombatLockdown() or false end

-- One menu row for a registered entry (nil: the feature isn't there on this client).
function MW.Row(key, d, inFight)
    if d.items then
        local ok, list = pcall(d.items)
        return ok and type(list) == "table" and list or nil
    end
    local off = (d.noCombat and inFight) or nil
    if d.kind == "bar" then
        if not (d.get and d.set) then return nil end
        local function on() local ok, v = pcall(d.get); return ok and v and true or false end
        return { { text = MW.Label(key, d), stay = true, checked = on(), tip = d.tip, disabled = off, menuWindow = key,
            refresh = function(it) it.checked = on() end,
            func = function() d.set(not on()) end } }
    end
    if not d.open then return nil end
    return { { text = MW.Label(key, d), tip = d.tip, disabled = off, func = d.open, arm = not off and d.arm or nil, menuWindow = key } }
end

-- The Windows section's entries: windows, a line, bars. One failing row is logged and left out.
function MW.Items()
    local defs = {}
    for k, v in ns:Each("menuWindow") do defs[#defs + 1] = { key = k, value = v } end
    local wins, bars = MW.Sorted(defs)
    local inFight = fightNow()
    local out = {}
    local function add(list)
        local any = false
        for _, e in ipairs(list) do
            local ok, rows = pcall(MW.Row, e.key, e.def, inFight)
            if not ok then
                if ns.Log then ns:Log("menu", "window row " .. tostring(e.key) .. " failed: " .. tostring(rows)) end
            elseif rows then
                for _, r in ipairs(rows) do out[#out + 1] = r; any = true end
            end
        end
        return any
    end
    local hadWins = add(wins)
    local mark = #out
    if add(bars) and hadWins then table.insert(out, mark + 1, { rule = true }) end
    return out
end

-- Views with a title bar that are left out of Windows on purpose, with why (the coverage self-test).
MW.SKIP = {
    ["Roll window (a sample)"] = "stands in for the game's roll window while you place it (Flow Settings, Move the roll window; 26.52.84)",
    ["Flow Edit Mode: what shows"] = "opens from Flow Edit Mode (0.35.1018)",
    ["Flow Price Experiments"] = "developer only: opens from the Flow menu's Dev section (0.35.1013)",
    ["Flow"] = "the quest accept bar: it comes up with a quest giver",
    ["Flow Copy"] = "a box for text another view hands it",
    ["Flow Threat Bars"] = "samples: from Flow Edit Mode or /flow threat sample (26.52.88)",
    ["Flow Self-Tests"] = "comes up with /flow test and shows how far it is (26.53.51)",
    ["Flow Batch"] = "opens from a profession window",
    ["Flow Crafting Plan"] = "opens from Flow Professions",
    ["Flow Prices"] = "one item's prices: opens from an item",
    ["Flow Price Ladder"] = "opens from a row of Flow Auctions' Sell list",
    ["Flow Seller"] = "only at a vendor (its overrides are a row: Seller overrides)",
    ["Flow Router"] = "lives on the world map",
    ["Flow Dungeon Map"] = "opens in a dungeon by itself",
    ["Flow Dungeon Quests"] = "part of Flow Dungeon Map: its Quests tab (26.52.74)",
    ["Flow Dungeon Reminder"] = "comes up before you leave a dungeon with something of yours in it (/flow dungeonleft; 26.52.120)",
    ["Flow Arrow"] = "what the arrow is inside a dungeon: there by itself, as the arrow outside (26.53.33)",
    ["Flow Boss Drops"] = "opens from Flow Dungeon Map",
    ["Flow Quest Line"] = "one quest's chain: opens from a quest",
    ["Flow Quest Text"] = "part of Flow Quest Log: Text on a quest's row (26.52.26)",
    ["Flow Spells"] = "comes up when you learn a spell",
    ["Flow Settings Import"] = "opens from Flow Settings",
    ["Flow Setup"] = "opens from Flow Settings",
    ["Flow Chat"] = "/si, for the Claude bridge",
    ["Flow Edit Mode"] = "a mode, not a window: entered from any Flow bar's right-click menu",
}
-- (0.35.995) Pure: a title bar a self-test made for itself ("Flow Test 1", "Flow Test Look"): not a view.
function MW.TestTitle(t) return type(t) == "string" and t:find("^Flow Test") ~= nil end
-- Every title a Flow title bar was given (Theme.lua records them) and the known view names, each
-- either registered (title or "Flow " .. label) or skipped. -> list of the ones that are neither.
MW.KNOWN = { "Flow Settings", "Flow Improvements", "Flow Professions", "Flow Banker", "Flow Buttons", "Flow Look",
    "Flow Deaths", "Flow Quest Log", "Flow Talents", "Flow Whispers", "Flow Feedback" }
function MW.Unlisted(titles, defs, skip)
    local have = {}
    for _, e in ipairs(defs) do
        local d = e.value or {}
        if d.title then have[d.title] = true end
        if d.label then have["Flow " .. d.label] = true end
    end
    local out, seen = {}, {}
    for _, t in ipairs(titles) do
        if type(t) == "string" and t ~= "" and not seen[t] and not have[t] and not (skip or MW.SKIP)[t] and not MW.TestTitle(t) then
            seen[t] = true; out[#out + 1] = t
        end
    end
    table.sort(out)
    return out
end

if Menu then Menu.WindowItems = MW.Items end
