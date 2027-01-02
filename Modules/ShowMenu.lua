-- "Show" in the Flow menu: everything of Flow's that's on your screen, a tick each (26.53.297).
--
-- "We want to have some things on the list that are short names ... Flow windows, have the different windows. Show tells
-- you whether or not to show things. Under Show, it should just have arrow, tracker, things like that." The ticks stood in
-- two places, "What Flow shows" and the foot of Windows, and the meters, the cast bar and the unit frames only in the
-- second. Now each is here once, named by the thing alone, in parts with the most used first; what it does is in its tip,
-- the long of it with Ctrl.
--
-- Where the rows come from, and nothing of this is saved here (a row turns the switch the thing has had all along):
--   * a bar of Flow's registered as a "menuWindow" with kind = "bar" (MenuWindows.lua) says its own part and order
--   * what Flow Edit Mode can show and hide (EditMode.lua, E.Build: Flow's windows, the ticks with a frame or editMode, the
--     minimap's) has its place and short name in SM.ROWS, by the start of its words
-- A new one without a line there stands behind "More", under its own words, until it has one: a self-test names it.
-------------------------------------------------------------------------------

local _, ns = ...
local Menu = ns.menu
local SM = {}
ns.showMenu = SM

SM.PARTS = {
    { key = "main",    title = "Main" },
    { key = "buttons", title = "Buttons" },
    { key = "bars",    title = "Bars and frames" },
    { key = "minimap", title = "Minimap" },
    { key = "bags",    title = "Bags and windows" },
}
-- Behind "More": what's seldom turned.
SM.MORE_PARTS = {
    { key = "buttonsMore", title = "Buttons" },
    { key = "other",       title = "On your screen" },
    { key = "samples",     title = "Samples, to place them" },
}
SM.MORE, SM.PART_MAX = "More...", 8   -- (a part longer than this has its seldom used ones behind More)

-- { how its label starts, part, order, the row's words, its tip's heading (none: its label) }
SM.ROWS = {
    { "Show the Flow Arrow",              "main",        10, "Arrow", "The arrow" },
    { "Show the Flow target button",      "buttons",     10, "Target button", "Flow's target button" },
    { "Self button beside",               "buttons",     20, "Self button" },
    { "Flow's own slim nameplates",       "bars",        50, "Nameplates" },
    { "Your threat on enemy",             "bars",        60, "Threat on nameplates" },
    { "Combo points on your target's",    "bars",        70, "Combo points on nameplates" },
    { "Minimap frame",                    "minimap",     10, "Ring" },
    { "Step areas on the minimap",        "minimap",     20, "Step areas" },
    { "Profession nodes near you",        "minimap",     30, "Ore and herbs" },
    { "Gear set icons",                   "bags",        10, "Set icons" },
    { "A clear quality border",           "bags",        20, "Quality border" },
    { "Roll hints",                       "bags",        30, "Roll hints" },
    { "Flow buttons on WoW's windows",    "bags",        40, "Buttons on WoW's windows" },
    { "Self button always",               "buttonsMore", 10, "Next buff on the self button" },
    { "Out of range: a red flash",        "buttonsMore", 20, "Red flash out of range" },
    { "Show what a spell is waiting",     "buttonsMore", 30, "What a spell waits for" },
    { "A glint round",                    "buttonsMore", 40, "Glint round the edges" },
    { "A dark band behind the game's",    "other",       10, "Band behind red messages" },
    { "What your clicks cast",            "other",       20, "Your clicks, by the cursor" },
    { "Roll window:",                     "samples",     10, "Roll window" },
    { "Nameplates and unit frames",       "samples",     20, "Nameplates and unit frames" },
}
-- Not here, for they stand in another part of the same menu: { how the label starts, where }.
SM.ELSEWHERE = { { "Say when you're in a zone", Menu.PLANNER } }

local function starts(s, p) return s:sub(1, #p) == p end
-- Pure: an edit mode entry's line of SM.ROWS; nil, and where it stands instead (the arrow's look: its own pop-out).
function SM.RowOf(e)
    for _, w in ipairs(SM.ELSEWHERE) do if starts(e.label, w[1]) then return nil, w[2] end end
    if e.place == "Arrow" then return nil, "Arrow" end
    for _, r in ipairs(SM.ROWS) do if starts(e.label, r[1]) then return r end end
    return { e.label, e.sample and "samples" or "other", 900, e.label, unnamed = true }
end

-- One edit mode entry as a row. In a fight a secure one turns as it ends (E.Choose).
local function entryRow(e, r)
    local E = ns.editMode
    local it = { text = r[4], stay = true, show = e.id, same = e.label, checked = E.IsOn(e),
        refresh = function(row) row.checked = E.IsOn(e) end,
        func = function() E.Choose(e, not E.IsOn(e)) end }
    return Menu.ShortTip(it, r[5] or e.label, e.tip)
end
-- A bar's row or rows (MW.Row), their tips short. nil: it isn't there on this client.
local function barRows(b)
    local rows = ns.menuWindows.Row(b.key, b.def, InCombatLockdown())
    for _, it in ipairs(rows or {}) do
        it.show, it.same = b.key, b.def.same or it.text
        local heading, fresh = b.def.title or it.text, it.refresh
        Menu.ShortTip(it, heading, it.tip)
        if fresh then it.refresh = function(row) fresh(row); if row.tip then Menu.ShortTip(row, heading, row.tip) end end end   -- (the meters' says how they are)
    end
    return rows
end

-- Every row, by part: { [part] = { rows in order } }. One that fails is logged and left out.
function SM.ByPart()
    local by, bars = {}, {}
    local function put(part, order, rows)
        by[part] = by[part] or {}
        for _, it in ipairs(rows) do table.insert(by[part], { order = order, n = #by[part], it = it }) end
    end
    local function try(what, fn)
        local ok, err = pcall(fn)
        if not ok then ns:Log("menu", "Show: " .. tostring(what) .. " failed: " .. tostring(err)) end
    end
    for _, b in ipairs((select(2, ns.menuWindows.All()))) do
        if b.def.same then bars[b.def.same] = true end
        try(b.key, function() put(b.def.part or "bars", b.def.order or 500, barRows(b) or {}) end)
    end
    local entries = {}
    try("edit mode's list", function() entries = ns.editMode.Build() end)
    for _, e in ipairs(entries) do
        try(e.label, function()
            local r = not bars[e.label] and SM.RowOf(e)
            if r then put(r[2], r[3], { entryRow(e, r) }) end
        end)
    end
    for key, list in pairs(by) do
        table.sort(list, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.n < b.n end)
        for i, x in ipairs(list) do list[i] = x.it end
        by[key] = list
    end
    return by
end

-- Pure: parts with something in them, each under a grey heading, a thin line between.
local function lay(out, parts, by)
    for _, p in ipairs(parts) do
        local rows = by[p.key]
        if rows and #rows > 0 then
            if #out > 0 and not out[#out].title then out[#out + 1] = { rule = true } end
            out[#out + 1] = { text = p.title, disabled = true, caption = true }
            for _, it in ipairs(rows) do out[#out + 1] = it end
        end
    end
    return out
end

-- The seldom used ones, a menu of their own (its first row is the way back to Show).
function SM.MoreItems() return lay({ { title = true, text = "Show: more" } }, SM.MORE_PARTS, SM.ByPart()) end

function SM.Items()
    local by = SM.ByPart()
    local out = { { text = "Edit mode", edit = true, func = function() ns.editMode.Begin() end } }
    Menu.ShortTip(out[1], "Edit mode", "Everything Flow can show turns on, with a box over each: click Hide on what you don't want. "
        .. "Done keeps it, Put back returns everything to how it was. In a fight too: Flow's buttons come up as it ends. Also /flow edit.")
    lay(out, SM.PARTS, by)
    local more = lay({}, SM.MORE_PARTS, by)
    if #more > 0 then
        out[#out + 1] = { rule = true }
        out[#out + 1] = { text = SM.MORE, opens = true, more = true, tip = "What you seldom turn: how the buttons look, and samples to place things by.",
            func = function() Menu:Open(SM.MoreItems(), { again = SM.MoreItems }) end }
    end
    return out
end
Menu.ShowItems = SM.Items
