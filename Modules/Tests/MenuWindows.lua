-- Self-tests for the Flow menu's Windows section (Modules/MenuWindows.lua, 0.35.987). Same harness as
-- Modules/Tests.lua. Every saved switch a tick changes is put back after, and the bar shown or hidden again.

local _, ns = ...

local function copy(v)
    if type(v) ~= "table" then return v end
    local o = {}
    for k, x in pairs(v) do o[k] = copy(x) end
    return o
end

ns:Register("test", "menu windows: windows first, a line, then the bars, each in its order", function(t)
    local MW = ns.menuWindows
    local wins, bars = MW.Sorted({
        { key = "b", value = { label = "B", order = 20, open = function() end } },
        { key = "z", value = { label = "Z", kind = "bar", order = 5, get = function() end, set = function() end } },
        { key = "a", value = { label = "A", order = 10, open = function() end } },
        { key = "y", value = { label = "Y", kind = "bar", order = 1, get = function() end, set = function() end } },
    })
    t:eq(wins[1].key .. wins[2].key, "ab", "windows by order")
    t:eq(bars[1].key .. bars[2].key, "yz", "bars by order")
    t:eq(#MW.Unlisted({ "Flow A", "Flow Q", "Flow Copy" }, { { key = "a", value = { label = "A" } } }), 1,
        "a title registered by its label or skipped is fine; one that's neither is named")
    -- The real section.
    local items = MW.Items()
    local seen, rule, firstBar, lastWin = {}, nil, nil, nil
    for i, it in ipairs(items) do
        if it.rule then rule = rule or i end
        if it.text then seen[it.text] = it end
        if it.menuWindow and ns:Get("menuWindow", it.menuWindow) then
            if ns:Get("menuWindow", it.menuWindow).kind == "bar" then firstBar = firstBar or i else lastWin = i end
        end
    end
    for _, label in ipairs({ "Settings", "Improvements", "Professions", "Banker", "Seller overrides", "Buttons", "Look",
        "Quest Log", "Talents", "Deaths", "Whispers", "Feedback", "Tracker", "Meters", "Cooldowns", "Buffs",
        "Top Bar", "Unit Frames" }) do
        t:ok(seen[label] ~= nil, "Windows lists " .. label)
        t:ok(seen[label] and type(seen[label].tip) == "string" and seen[label].tip ~= "", label .. " says what it is")
    end
    t:ok(rule and lastWin and firstBar and lastWin < rule and rule < firstBar, "a line between the windows and the bars")
    -- In the Flow menu itself.
    local okM, menu = pcall(ns.menu.RouteItemsRaw, ns.menu)
    local inMenu = false
    for _, it in ipairs(okM and menu or {}) do if it.text == "Buffs" then inMenu = true end end
    t:ok(inMenu, "Buffs is in the Flow menu (\"I don't see that as an option under the windows\")")
end)

ns:Register("test", "menu windows: every view with a title bar is in Windows or skipped on purpose", function(t)
    local MW = ns.menuWindows
    local titles = {}
    for _, k in ipairs(MW.KNOWN) do titles[#titles + 1] = k end
    -- (26.52.84) A title is known once its window was made, so this passed until a test before it, or the player,
    -- had shown the roll window's sample. The sample is made here, whoever ran before.
    if ns.rollWindow.sample == nil then ns.rollWindow.ShowSample(true); ns.rollWindow.ShowSample(false) end
    titles[#titles + 1] = "Roll window (a sample)"
    for k in pairs((ns.theme and ns.theme.titles) or {}) do titles[#titles + 1] = k end
    local defs = {}
    for k, v in ns:Each("menuWindow") do defs[#defs + 1] = { key = k, value = v } end
    local missing = MW.Unlisted(titles, defs)
    t:eq(#missing, 0, "not in Windows and not on MW.SKIP: " .. table.concat(missing, ", "))
    for k, why in pairs(MW.SKIP) do t:ok(type(why) == "string" and why ~= "", tostring(k) .. " is skipped with a reason") end
    -- (0.35.995) Title bars other tests made for themselves aren't views; a real unlisted one is still caught.
    t:eq(#MW.Unlisted({ "Flow Test 1", "Flow Test Look" }, defs), 0, "a test's own title bar is no view")
    t:eq(MW.Unlisted({ "Flow Nowhere" }, defs, {})[1], "Flow Nowhere", "a view nobody listed is named")
end)

-- Each bar's tick, clicked on and off: it flips the bar's own saved switch (the one Flow Settings reads).
ns:Register("test", "click: each bar's tick in the Flow menu's Windows turns it on and off, one saved switch", function(t)
    local MW = ns.menuWindows
    local saved = { screen = copy(ns.db.screen), cooldowns = copy(ns.db.cooldowns), tracker = copy(ns.db.tracker) }
    local fight = InCombatLockdown and InCombatLockdown()
    local tried = 0
    for key, d in ns:Each("menuWindow") do
        if d.kind == "bar" and d.get and d.set and not (fight and d.noCombat) then
            tried = tried + 1
            local was = d.get() and true or false
            local ok, err = pcall(function()
                local row = MW.Row(key, d, false)[1]
                t:eq(row.checked, was, key .. ": the tick shows how it stands")
                row.func(row); row.refresh(row)
                t:eq(d.get() and true or false, not was, key .. ": one click flips it")
                t:eq(row.checked, not was, key .. ": and the tick says so")
                row.func(row); row.refresh(row)
                t:eq(d.get() and true or false, was, key .. ": a second click puts it back")
            end)
            t:ok(ok, key .. ": no error " .. tostring(err or ""))
            pcall(d.set, was)
        end
    end
    t:ok(tried >= 4, "the bars' ticks were tried: " .. tried)
    -- One saved switch: the info bar's tick writes what Flow Settings reads, and on shows it at once.
    local IB, ib = ns.infoBar, ns:Get("menuWindow", "infobar")
    if IB and ib then
        local was = IB.Shown()
        local okI = pcall(ib.set, true)
        local f = IB.Frame and IB.Frame()
        t:ok(okI and ns.db.screen.infoBar == true and f ~= nil and f:IsShown(), "Top Bar ticked: saved and on screen at once")
        pcall(ib.set, false)
        t:eq(ns.db.screen.infoBar, false, "unticked: saved off")
        pcall(ib.set, was)
    end
    local B, bs = ns.buffStrip, ns:Get("menuWindow", "buffs")
    if B and bs then
        local was = B.Shown()
        pcall(bs.set, true)
        t:ok(ns.db.screen.buffStrip == true and B.Built(), "Flow Buffs ticked: saved and made at once")
        pcall(bs.set, was)
    end
    ns.db.screen, ns.db.cooldowns, ns.db.tracker = saved.screen, saved.cooldowns, saved.tracker
    -- Shown or hidden as the saved switches say again (without writing them).
    if ns.infoBar then pcall(ns.infoBar.Refresh) end
    if B then pcall(B.Shown() and B.Start or B.Stop) end
    if ns.cooldowns and ns.cooldowns.Refresh then pcall(ns.cooldowns.Refresh) end
    if ns.routeTracker then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
    if not fight and ns.unitFrames and ns.unitFrames.Apply then pcall(ns.unitFrames.Apply) end
end)
