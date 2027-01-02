-- Self-tests: no window's menu says the same thing twice. The Flow Tracker's had "Show Questie's tracker" and "Show WoW's
-- quest tracker" two times each: rows of its own, and again among the settings that live on it (Settings.lua, S.WindowRows).
local _, ns = ...
local with = ns.tests.With

-- Pure: the rows of a menu with the same words at one level, "words" or "part > words". A title starts a part
-- anew: "Show" under two titles is two things. Lines that only say something can't be clicked, so they don't count.
local function twice(items, path, out)
    out = out or {}
    local seen, part = {}, ""
    for _, it in ipairs(items or {}) do
        if it.title or it.caption and not it.indent then part = tostring(it.text)
        elseif it.caption then   -- (one under another: "Aim", of the profession named above it)
        elseif it.text and not it.sep then
            local key = part .. "\n" .. tostring(it.text)
            if it.func or it.sub then
                if seen[key] then out[#out + 1] = (path and path .. " > " or "") .. tostring(it.text) end
                seen[key] = true
            end
            if type(it.sub) == "table" then twice(it.sub, (path and path .. " > " or "") .. tostring(it.text), out) end
        end
    end
    return out
end

-- A right-click on a frame, as the player's: the rows of the menu it opens (nil: none; the menu itself stays shut).
local function rightClick(t, name, frame)
    local rows
    with(ns.menu, "Open", function(_, items) rows = items return true end, function()
        t:runs(name .. ": a right-click", frame:GetScript("OnClick"), frame, "RightButton")
    end)
    t:ok(type(rows) == "table" and #rows > 0, name .. ": its menu opens")
    return rows
end

-- Every window's menu, the way it's built for a right-click. -> { { name, fn -> rows } }
local MENUS = {
    -- (With Questie's and WoW's tracker there, whoever plays: that's when it had its two rows twice.)
    { "Flow Tracker", function()
        local RT, there, rows = ns.routeTracker, function() return UIParent end, nil
        with(RT, "_questieTracker", there, function() with(RT, "_gameTracker", there, function() rows = RT.MenuItems() end) end)
        return rows
    end },
    { "Flow Router, Flow's menu", function() return ns.menu:RouteItems() end },
    { "Flow Improvements", function() return ns.advisor.MenuItems() end },
    { "Flow Meters", function() return ns.meters.ContextItems() end },
    { "Flow Meters, in Flow's menu", function() return ns.meters.MenuItems() end },
    { "the minimap button", function() return ns.mapButton.MenuItems() end },
    { "the minimap's frame", function() return ns.minimapFrame.MenuRows(ns.db.nav) end },
    { "Flow Buffs", function() return ns.buffStrip.MenuRows() end },
    { "Flow Cooldowns", function() return ns.cooldowns.MenuRows() end },
    { "Flow Unit Frames, you", function() return ns.unitFrames.MenuRows("player") end },
    { "Flow Unit Frames, target", function() return ns.unitFrames.MenuRows("target") end },
    { "Flow Top Bar", function() return ns.infoBar.BarRows() end },
    { "Flow Top Bar, add-ons", function() return ns.infoBar.AddonRows() end },
    { "Flow Look", function() return ns.look.MenuItems({ names = { "Sparkle" } }) end },
    { "the profession arrow", function() return ns.nav.ProfMenuItems() end },
    { "Show", function() return ns.showMenu.Items() end },
    { "Show, More", function() return ns.showMenu.MoreItems() end },
    { "Auto", function() return ns.focusMode.MenuItems() end },
}

ns:Register("test", "click: no window's menu has the same row twice", function(t)
    t:eq(#twice({ { text = "A", func = 1 }, { text = "B", sub = { { text = "C", func = 1 }, { text = "C", func = 1 } } } }), 1, "found in a part that folds out")
    t:eq(#twice({ { title = true, text = "One" }, { text = "A", func = 1 }, { title = true, text = "Two" }, { text = "A", func = 1 } }), 0, "under two titles: two things")
    for b = 1, ns.buttons.Count() do t:eq(table.concat(twice(ns.buttons.MenuItems(b)), "; "), "", "button " .. b) end
    for _, m in ipairs(MENUS) do
        local ok, rows = pcall(m[2])
        t:ok(ok and type(rows) == "table" and #rows > 0, m[1] .. ": its rows: " .. tostring(rows))
        if ok then t:eq(table.concat(twice(rows), "; "), "", m[1]) end
    end
end)

ns:Register("test", "click: a right-click on the Flow Tracker, on a step in it and on the arrow says everything once", function(t)
    local RT, N = ns.routeTracker, ns.nav
    local f = RT._Frame()
    if f and f.header then
        local rows = rightClick(t, "the Flow Tracker's title", f.header)
        t:eq(table.concat(twice(rows), "; "), "", "the Flow Tracker's title")
        -- Its settings are in this menu, so there's no row that leads to them anywhere else (26.53.210: "All Flow Tracker settings
        -- in Flow Settings" went to the page they have left).
        local n, all, own = 0, 0, {}
        local function look(items)
            for _, it in ipairs(items) do
                if it.text and it.text:find("^All Flow Tracker settings") then all = all + 1 end
                if it.text == "Flow Tracker" and it.title then n = n + 1 end
                if it.text then own[it.text] = (own[it.text] or 0) + 1 end
                if type(it.sub) == "table" then look(it.sub) end
            end
        end
        look(rows)
        t:ok(rows[1].title and n == 1, "its title first, once")
        t:eq(all, 0, "no row to a page its settings aren't on")
        for _, def in ipairs(ns.settings.HomeChecks("tracker")) do
            -- (Questie's and WoW's are there only where there's such a tracker.)
            local there = not (def.label:find("Show Questie", 1, true) and not RT._questieTracker()
                or def.label:find("Show WoW", 1, true) and not RT._gameTracker())
            if there then t:eq(own[def.label], 1, "in the menu once: " .. def.label) end
        end
        -- The two that were there twice are there once wherever there's such a tracker, and a click works.
        if RT._gameTracker() then
            local tick
            for _, it in ipairs(rows) do if it.text == "Show WoW's quest tracker" then tick = it end end
            local set
            with(RT, "SetGameTracker", function(on) set = on end, function() if tick then tick.func() end end)
            t:eq(set, not RT.GameTrackerWanted(), "WoW's tracker: a click on its one row switches it")
        end
    end
    local goal = { key = "990191:1", title = "Test Mastery", text = "Test Mastery: 4 -> 10 Test Panther slain", kind = "kill", level = 5, points = {} }
    local row = f and f.rows and f.rows[1]
    if row then
        with(row, "goal", goal, function() with(row, "entry", nil, function() with(row, "blocked", nil, function()
            t:eq(table.concat(twice(rightClick(t, "a step in the Flow Tracker", row)), "; "), "", "a step in the Flow Tracker")
        end) end) end)
    end
    if N.arrowFrame then t:eq(table.concat(twice(rightClick(t, "the arrow", N.arrowFrame)), "; "), "", "the arrow") end
end)
