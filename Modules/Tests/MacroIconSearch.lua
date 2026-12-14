-- Self-tests for the macro icon search (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- the game's own icon window is never touched here (a frame of Flow's stands in), and anything changed is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

ns:Register("test", "macro icon search: names, files and filters", function(t)
    local MI = ns.macroIcons
    t:eq(MI.Norm("  Fire BALL "), "fire ball", "typed words trimmed, lower case")
    t:eq(MI.FileName("Interface\\Icons\\Spell_Fire_FlameBolt.blp"), "spell_fire_flamebolt", "a path's file name")
    t:eq(MI.FileName(135808), nil, "a file number has no name")
    local idx = MI.NewIndex()
    t:ok(MI.AddRow(idx, "Fireball", "spell", 1), "a spell added")
    t:ok(not MI.AddRow(idx, "Fireball", "spell", 1), "the same one again: left out")
    MI.AddRow(idx, "Fire Oil", "item", 2)
    MI.AddFile(idx, "Interface\\Icons\\Spell_Fire_Fireball02")
    t:ok(not MI.AddFile(idx, 135808), "a file number is not kept: nothing to search it by")
    local job = MI.Matcher("fire", "all", idx)
    t:ok(MI.Step(job, 200), "a small search ends in one slice")
    t:eq(#job.out, 3, "All: spells, items and file names")
    job = MI.Matcher("fire", "items", idx)
    MI.Step(job, 200)
    t:eq(job.out[1], 2, "Items: the item only"); t:eq(#job.out, 1, "and nothing else")
    job = MI.Matcher("fire ball", "spells", idx)
    MI.Step(job, 200)
    t:eq(#job.out, 1, "every word must match")
    job = MI.Matcher("fire", "all", idx)
    t:ok(not MI.Step(job, 1), "sliced: one candidate a slice, more to come")
    t:ok(not MI.Step(job, 1) and MI.Step(job, 1), "and it ends on the last")
    t:eq(#job.out, 3, "with the same matches")
    t:eq(MI.Hint(0, true), "No icon matches.", "nothing found: said so")
    t:eq(MI.Hint(2, true), "2 matches", "the count")
end)

ns:Register("test", "macro icon search: the names are read a slice at a time, and a search waits for a pause", function(t)
    local MI = ns.macroIcons
    local b = { index = MI.NewIndex(), pos = 1, todo = { { "spell", "Fireball" }, { "item", "Fire Oil" }, { "item", "Unknown" }, { "spell", "Boom" } } }
    local function look(kind, key)
        if key == "Unknown" then return nil, nil end           -- an item the game hasn't told us about yet
        if key == "Boom" then error("no such spell") end       -- a read that fails stops nothing
        return key, kind == "spell" and 11 or 22
    end
    t:ok(not MI.BuildStep(b, 2, look), "two read: more to come")
    t:eq(#b.index.rows, 2, "both kept")
    t:ok(MI.BuildStep(b, 2, look), "the rest read: done")
    t:eq(#b.index.rows, 2, "one with no name and one that failed are left out")
    t:ok(not MI.Due(10, 10.1), "a key just pressed: wait")
    t:ok(MI.Due(10, 10 + MI.WAIT), "a pause: search")
    t:ok(MI.Due(1234.5, 1234.5 + MI.WAIT), "at any time of day (the sum rounds a hair short)")
    t:ok(not MI.Due(nil, 10), "nothing typed: nothing to do")
end)

ns:Register("test", "macro icon search: only a way the client has is used, and what the game says is noted", function(t)
    local MI = ns.macroIcons
    local fn = function() end
    local list = { GetNumIcons = fn, GetIconByIndex = fn, GetIndexOfIcon = fn }
    t:eq(MI.Way({ SetSelectionsDataProvider = fn, UpdateSelections = fn }, list), "selector", "a grid that takes a list is handed one")
    t:eq(MI.Way({ UpdateSelections = fn }, list), "provider", "else the icon list's calls are stood in for")
    t:eq(MI.Way({}, list), nil, "a grid that can't draw again: nothing done")
    t:eq(MI.Way({ SetSelectionsDataProvider = fn }, { GetNumIcons = fn }), nil, "an icon list missing a call: nothing done")
    t:eq(MI.Way({ UpdateSelections = fn }, { GetNumIcons = fn, GetIconByIndex = fn }), nil, "no way back to an icon's place: not stood in for")
    t:eq(MI.Way(nil, list), nil, "no grid: nothing done"); t:eq(MI.Way({ UpdateSelections = fn }, nil), nil, "no icon list: nothing done")
    t:eq(MI.BarSide(300, MI.BAR_H), "below", "room under the window: the bar goes there")
    t:eq(MI.BarSide(10, MI.BAR_H), "above", "none: above it, still on the screen")
    t:eq(MI.BarSide(nil, MI.BAR_H), "below", "not known: under it")
    t:eq(MI.AuditText({ { "the icon window", true }, { "its icon list", true } }), nil, "all still the game's own: nothing noted")
    local text = MI.AuditText({ { "the icon window", true }, { "its icon list", false } })
    t:ok(type(text) == "string" and text:find("its icon list", 1, true) ~= nil, "one that isn't: named")
    t:ok(text ~= nil and not text:find("the icon window", 1, true), "and only that one")
end)

ns:Register("test", "click: the macro icon search's All, Spells and Items buttons", function(t)
    local MI = ns.macroIcons
    local was = MI.Filter()
    local standIn = CreateFrame("Frame", nil, UIParent)   -- Flow's own, never the game's icon window
    standIn:SetSize(300, 200)
    standIn:SetPoint("CENTER")
    standIn:Hide()
    local ok, b = pcall(MI.BuildBox, standIn)
    t:ok(ok, "the bar builds" .. (ok and "" or (": " .. tostring(b))))
    if ok and b then
        t:eq(#b.buttons, #MI.FILTERS, "a button for each filter")
        for i, f in ipairs(MI.FILTERS) do
            local btn = b.buttons[i]
            local okC, err = pcall(btn:GetScript("OnClick"), btn, "LeftButton")
            t:ok(okC, f[2] .. " clicks" .. (okC and "" or (": " .. tostring(err))))
            t:eq(MI.Filter(), f[1], f[2] .. " is the filter")
            local chosen = 0
            for _, other in ipairs(b.buttons) do if other.chosen then chosen = chosen + 1 end end
            t:ok(btn.chosen == true and chosen == 1, f[2] .. " alone looks chosen")
        end
        MI.SetFilter(was, b)
        b.holder:Hide()
    elseif ok then
        t:ok(true, "this client has no search box to make: the feature stays away")
    end
    t:ok(not MI.SetFilter("nonsense"), "a filter that isn't one is refused")
    MI.SetFilter(was)
    t:eq(MI.Filter(), was, "the filter is put back")
end)

ns:Register("test", "click: the macro icon search's tick, and off means nothing is touched", function(t)
    local MI = ns.macroIcons
    ns.db.screen = ns.db.screen or {}
    local was, wasAttached = ns.db.screen.macroIconSearch, MI.Attached()
    local def
    for _, d in ipairs(ns.settings.extraChecks) do
        if type(d) == "table" and d.label == "Search box on the macro icon window" then def = d end
    end
    t:ok(def ~= nil, "the tick is in Flow Settings")
    -- (Flow's own Attach and Detach stood in for: the test must not put a bar on the game's window.)
    local attached, detached = 0, 0
    with(MI, "Attach", function() attached = attached + 1 return false, "test" end, function()
        with(MI, "Detach", function() detached = detached + 1 return false end, function()
            if def then
                t:ok(tostring(def.note):find("not checked in game yet", 1, true) ~= nil, "it says it isn't checked in game yet")
                ns.db.screen.macroIconSearch = nil
                t:eq(def.get(), false, "off as it comes")
                local ok, err = pcall(def.set, true)
                t:ok(ok and def.get() == true and attached == 1, "ticked: on, and the bar is asked for" .. (ok and "" or (": " .. tostring(err))))
                ok, err = pcall(def.set, false)
                t:ok(ok and def.get() == false and detached == 1, "unticked: off, and the bar is taken away" .. (ok and "" or (": " .. tostring(err))))
            end
        end)
    end)
    ns.db.screen.macroIconSearch = false
    local done, why = MI.Attach()
    t:ok(done == false and why == "off", "off: attaching does nothing")
    t:eq(MI.Attached(), wasAttached, "and nothing was put on the game's window")
    local okT, errT = pcall(MI.Typed, "fire")
    t:ok(okT, "off: a key in the box does nothing" .. (okT and "" or (": " .. tostring(errT))))
    ns.db.screen.macroIconSearch = was
end)
