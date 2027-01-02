-- Self-tests for the tidied Flow menu (26.53.297): Show (ShowMenu.lua), the pop-outs' names, the line under the arrow that comes
-- up for the mouse (Nav/RouteMode.lua) and Auto's own menu (Nav/FocusMode.lua). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local M, SM, FM, RM = ns.menu, ns.showMenu, ns.focusMode, ns.routeMode
local function plain(s) return M.Plain(s) end

-- Every row of Show, those behind More too, from one build (Show and More lay these out). -> rows, { [id] = { row, ... } }
local function shown()
    local rows, by, parts = {}, {}, SM.ByPart()
    for _, list in ipairs({ SM.PARTS, SM.MORE_PARTS }) do
        for _, p in ipairs(list) do
            for _, it in ipairs(parts[p.key] or {}) do
                rows[#rows + 1] = it
                by[it.show] = by[it.show] or {}
                table.insert(by[it.show], it)
            end
        end
    end
    return rows, by
end

ns:Register("test", "show menu: the pop-outs are Planner, Map and Show, each said once, and Planner opens Flow Planner first", function(t)
    t:eq(M.PLANNER .. " " .. M.SHOW .. " " .. M.MAP, "Planner Show Map", "their names")
    local at = {}
    for i, n in ipairs(M.SECTIONS) do at[n] = i end
    t:ok(at[M.PLANNER] and at[M.MAP] and at[M.SHOW] and at.Windows, "all in the menu's order")
    t:ok(at[M.MAP] < at[M.SHOW] and at[M.SHOW] < at.Windows, "Map, Show, Windows")
    for _, old in ipairs({ "How it's planned", "What Flow shows", "On the map" }) do t:eq(at[old], nil, "no more: " .. old) end
    for _, g in ipairs(ns.settings.GROUPS) do if g.key == "show" then t:eq(g.title, M.SHOW, "Flow Settings' group has the same name") end end
    local items = M.PlanItems()
    t:ok(items[1].planner and items[2].rule, "the planner's row, then a line")
    local opened = 0
    with(ns.planView, "Show", function() opened = opened + 1 end, function() t:runs("a click on it", items[1].func) end)
    t:eq(opened, 1, "opens Flow Planner")
    local ticks = 0
    for _, it in ipairs(items) do if it.checked ~= nil then ticks = ticks + 1 end end
    t:ok(ticks > 5, "the rules the route goes by under it: " .. ticks)
end)

ns:Register("test", "show menu: edit mode first, then parts with a grey heading and a line between, none longer than eight", function(t)
    local items = SM.Items()
    t:ok(items[1].edit and items[1].text == "Edit mode", "Edit mode first")
    local heads, n = {}, 0
    for i, it in ipairs(items) do
        if it.caption then
            t:ok(it.disabled and items[i - 1].rule, it.text .. ": a grey heading under a line")
            heads[#heads + 1], n = it.text, 0
        elseif it.show then
            n = n + 1
            t:ok(#heads > 0, tostring(it.text) .. ": in a part")
            t:ok(n <= SM.PART_MAX, tostring(heads[#heads]) .. ": more than " .. SM.PART_MAX .. ": the seldom used ones go behind More (SM.ROWS)")
        end
    end
    t:eq(heads[1], "Main", "the most used first: " .. table.concat(heads, ", "))
    t:eq(items[#items].more, true, "More last")
    local got
    with(M, "Open", function(_, list) got = list end, function() t:runs("a click on More", items[#items].func) end)
    t:ok(got and got[1].title and #got > 2, "opens the seldom used ones")
end)

ns:Register("test", "show menu: a row says just the thing: no \"Flow\", no \"Show\", nothing explained, a short tip", function(t)
    for _, it in ipairs((shown())) do
        local w = plain(it.text)
        t:ok(not w:find("Flow", 1, true), "\"Flow\" in a row of Show: " .. w .. " (SM.ROWS, or its menuWindow's label)")
        t:ok(not w:find("^Show ") and not w:find("[%(%.]"), "no explanation in the row: " .. w)
        t:ok(#w <= 32, "short: " .. w)
        t:ok(it.tip ~= nil or it.ctrlTip ~= nil or it.tipLines ~= nil, w .. ": says what it is when you point at it")
    end
    local bars = {}
    for _, d in ns:Each("menuWindow") do if d.same then bars[d.same] = true end end
    for _, e in ipairs(ns.editMode.Build()) do
        local r = not bars[e.label] and SM.RowOf(e)
        t:ok(not (r and r.unnamed), "a new thing to show without a short name: give it a line in SM.ROWS (ShowMenu.lua): " .. tostring(e.label))
    end
end)

ns:Register("test", "show menu: everything that could be shown or hidden is there once, bars and edit mode's ticks", function(t)
    local list, by = shown()
    local same = {}
    for key, d in ns:Each("menuWindow") do
        if d.kind == "bar" then
            if d.same then same[d.same] = key end
            local there = ns.menuWindows.Row(key, d, false)
            t:eq(#(by[key] or {}), there and #there or 0, key .. ": its tick (or its choices) once")
        end
    end
    for _, e in ipairs(ns.editMode.Build()) do
        local r, where = SM.RowOf(e)
        if same[e.label] then t:eq(by[e.id], nil, e.label .. ": one row with the bar's (" .. same[e.label] .. ")")
        elseif r then t:eq(#(by[e.id] or {}), 1, e.label .. ": once")
        else t:ok(where == "Arrow" or where == M.PLANNER, e.label .. ": in another part of the menu: " .. tostring(where)) end
    end
    -- Two rows of the same words would be two of one thing.
    local words = {}
    for _, it in ipairs(list) do
        local w = plain(it.text)
        t:ok(not words[w], "twice in Show: " .. w)
        words[w] = true
    end
end)

-- Clicked the way a player would, on entries and bars of the test's own: the real bars' ticks are clicked in Tests/MenuWindows.lua,
-- edit mode's in Tests/EditMode.lua.
ns:Register("test", "click: show menu: a tick turns its thing, shows it at once, and one that fails doesn't stop the rest", function(t)
    local on = { a = false, bar = true }
    local function bar() return { { key = "x1", def = { kind = "bar", part = "main", order = 1, label = "Testbar", tip = "A bar.", same = "The long words",
        get = function() return on.bar end, set = function(v) on.bar = v end } }, { key = "x2", def = { kind = "bar", part = "main", order = 2, label = "Broken", items = function() error("on purpose") end } } } end
    local entries = { { id = "a", label = "Roll hints for you", place = "x", get = function() return on.a end, set = function(v) on.a = v end, tip = "Hints. And a good deal more about them." },
        { id = "b", label = "The long words", place = "x", get = function() return on.bar end, set = function() end } }
    with(ns.menuWindows, "All", function() return {}, bar() end, function() with(ns.editMode, "Build", function() return entries end, function()
        local _, by = shown()
        t:ok(by.x1 and by.a and not by.b, "the bar and the entry; the bar's own tick isn't there a second time")
        local row = by.a[1]
        t:eq(row.text, "Roll hints", "by its short name")
        t:runs("a click", row.func, row); row.refresh(row)
        t:ok(on.a == true and row.checked == true and row.stay, "on, ticked, and the menu stays")
        t:runs("again", row.func, row); row.refresh(row)
        t:ok(on.a == false and row.checked == false, "off")
        row = by.x1[1]
        t:eq(row.checked, true, "the bar as it stands")
        t:runs("the bar", row.func, row); row.refresh(row)
        t:ok(on.bar == false and row.checked == false, "the bar off")
    end) end)
end)

ns:Register("test", "show menu: long names stay in Flow Settings and its search, short ones in the menus", function(t)
    local S = ns.settings
    local bad = {}
    for label in pairs(S.SHORT_OF) do if (S.ShortOf(label) or ""):find("Flow", 1, true) then bad[#bad + 1] = label end end
    t:eq(table.concat(bad, "; "), "", "a short name with \"Flow\" in it")
    local it = S.Shorten({ text = "Hold hard and elite quests while solo", func = function() end }, "Hold hard and elite quests while solo", "Why.")
    t:eq(it.text, "Hold hard quests while solo", "short in the menu")
    t:eq(it.same, "Hold hard and elite quests while solo", "and it knows its long name, which the search goes by")
    local short, rest = M.Brief("One sentence. " .. string.rep("And a lot more about it. ", 12))
    t:ok(#short <= M.TIP_SHORT and rest, "a tip's first words, the rest under Ctrl")
end)

-------------------------------------------------------------------------------
-- The line under the arrow
-------------------------------------------------------------------------------
-- fn(line, set) with the mode and order the test says, the line there or not as after it. set(mode or nil, order)
local function arrowLine(t, fn)
    local arrow = _G.FlowNavArrow
    if not arrow then t:ok(true, "(the arrow isn't built)") return end
    local mode, order, over = nil, "auto", false
    local peek = RM.peek
    with(RM, "On", function() return mode, mode and "test" or nil end, function()
    with(RM, "Ask", function(what) return mode and mode[what] end, function()
    with(RM, "Order", function() return order end, function()
    with(RM, "Said", function() return nil end, function()
    with(RM, "OverArrow", function() return over end, function()
    with(ns.focus, "State", function() return nil end, function()
    with(ns.dungeons, "ToggleShows", function() return false end, function()
        RM.peek = nil
        local ok, err = pcall(fn, function() RM.UpdateArrowLine(); return RM.toggle and RM.toggle:IsShown() and RM.toggle or nil end,
            function(m, o, mouse) mode, order, over = m, o, mouse end)
        RM.peek = nil
        if not ok then t:ok(false, tostring(err)) end
    end) end) end) end) end) end) end)
    RM.peek = peek
    pcall(RM.UpdateArrowLine)
end

ns:Register("test", "click: arrow line: in Auto it's there only for the mouse, stays long enough to be clicked, and goes", function(t)
    arrowLine(t, function(line, set)
        local clicked = 0
        local auto = { everyday = true, title = "Auto", short = "Auto: Arathi", menu = function() clicked = clicked + 1 end }
        set(auto, "auto", false)
        t:eq(line(), nil, "the mouse elsewhere: no line")
        t:eq(RM.Peeking() or nil, nil, "and no place held for it")
        set(auto, "auto", true)
        t:runs("the mouse comes onto the arrow", RM.Peek)
        local b = line()
        t:ok(b and plain(b.text:GetText()):find("Auto: Arathi", 1, true), "the line comes up")
        t:ok(RM.Peeking() == b, "as one that takes no place from the others")
        t:ok(b:GetScript("OnClick") ~= nil and b.menu ~= nil, "and can be clicked")
        set(auto, "auto", false)
        RM.PeekTick(RM.PEEK_SECS / 2)
        t:ok(line(), "the mouse on its way from the arrow to the line: still there")
        set(auto, "auto", true); RM.PeekTick(0.1)
        set(auto, "auto", false); RM.PeekTick(RM.PEEK_SECS / 2)
        t:ok(line(), "a moment on it starts the time again")
        RM.PeekTick(RM.PEEK_SECS)
        t:eq(line(), nil, "the mouse gone: the line too")
    end)
end)

ns:Register("test", "click: arrow line: Shortest path's name and choices the same way", function(t)
    arrowLine(t, function(line, set)
        set(nil, "distance", false)
        t:eq(line(), nil, "no line")
        set(nil, "distance", true); RM.Peek()
        local b = line()
        t:ok(b and plain(b.text:GetText()):find("Shortest path", 1, true), "its name for the mouse")
        local got
        with(M, "Open", function(_, items) got = items end, function() if b then t:runs("a click", b:GetScript("OnClick"), b) end end)
        t:ok(got and got[1].title and #got >= 3, "the orders to choose from")
    end)
end)

ns:Register("test", "arrow line: anything out of the ordinary is always there, and a mode says itself which it is", function(t)
    arrowLine(t, function(line, set)
        set({ title = "One quest only", short = "Only: A test" }, "only", false)
        local b = line()
        t:ok(b and not b.hover, "one quest only: there without the mouse")
        t:eq(RM.Peeking() or nil, nil, "one of the arrow's lines, in its own place")
        set(nil, "custom", false)
        t:eq(line(), nil, "a custom route has its own line (Focus.lua), always there")
    end)
    t:eq(ns:Get("routeMode", "focus").everyday, true, "Auto: an everyday one")
    t:eq(ns:Get("routeMode", "only").everyday, nil, "one quest only: not")
    t:eq(ns:Get("routeObjective", "distance").everyday, true, "Shortest path: an everyday order")
    t:eq(ns.nav.PeekSide(300, 40, 16), "below", "under the other lines")
    t:eq(ns.nav.PeekSide(50, 40, 16), "above", "the screen ends there: above")
end)

-------------------------------------------------------------------------------
-- Auto's menu
-------------------------------------------------------------------------------
local function find(items, key, value)
    for i, it in ipairs(items) do if it[key] == value then return it, i end end
end
local function rows(items) local out = {} for i, it in ipairs(items) do out[i] = it.rule and "-" or plain(it.text) end return table.concat(out, " | ") end
local function zone(ui, name, rate)
    return { zone = ui, name = name, cont = 0, take = 8, takeXP = rate * 1000, after = 10, afterXP = 20000, log = 0, logXP = 0, hand = 0, handXP = 0, need = 0,
        quests = 18, yards = 5000 }
end
local function counted() return { list = { zone(1417, "Arathi Highlands", 30), zone(1434, "Stranglethorn Vale", 25), zone(1418, "Badlands", 10) }, full = 2500, at = GetTime(), level = FM.Level() } end

ns:Register("test", "auto menu: what it's doing now and who chose it, then skip with the zone that comes next", function(t)
    FM._lead(function(s)
        with(FM, "LookAhead", function() return false end, function() with(FM, "Here", function() return nil end, function()
            local items = FM.MenuItems()
            local now, at = find(items, "now", true)
            t:eq(now and now.text, "Now: Arathi Highlands (Flow's pick)", "what it does now")
            local skip, after = find(items, "skipZone", 1417)
            t:ok(at == 2 and after == at + 2, "first, then a line and the skip: " .. rows(items))
            t:eq(skip and plain(skip.text), "Skip Arathi Highlands", "not weighed yet: no guess")
            t:ok(skip and skip.tip:find("^Auto picks the next"), "and the tip says who picks")
            FM.weighed = counted()
            skip.refresh(skip)
            t:eq(plain(skip.text), "Skip Arathi Highlands  next: Stranglethorn Vale", "weighed: the zone that comes next, in the open menu")
            t:ok(s.zones[1].zone == 1417 and #s.zones == 1 and s.skip == nil and #FM.weighed.list == 3, "asking changed nothing")
            FM.weighed.at = GetTime() - FM.WEIGHED - 1
            skip.refresh(skip)
            t:eq(plain(skip.text), "Skip Arathi Highlands", "weighed too long ago: not said")
            s.pin = { [1417] = "Arathi Highlands" }
            t:eq(FM.NowLines()[1].text, "Now: Arathi Highlands (you ticked it)", "one you ticked yourself")
            s.pin = nil
            s.zones[2] = { zone = 1418, name = "Badlands", why = "made up" }
            t:ok(FM.Next(1417) == "Badlands" and FM.Next(1418) == "Arathi Highlands", "two at once: the other goes on")
            FM.wants = { why = "x" }
            t:ok(FM.NowLines()[1].text:find("looking", 1, true) and not find(FM.MenuItems(), "skipZone", 1417), "looking for one: said, and nothing to skip")
            FM.wants = nil
        end) end)
    end)
end)

ns:Register("test", "click: auto menu: skip says it in chat and another zone comes, bring back undoes it", function(t)
    FM._lead(function(s, said)
        with(FM, "LookAhead", function() return false end, function() with(FM, "Here", function() return nil end, function()
            FM.weighed = counted()
            local next1 = FM.Next(1417)
            find(FM.MenuItems(), "skipZone", 1417).func()
            t:ok(s.skip and s.skip[1417] == "Arathi Highlands" and said.choose and said.choose[2] == 1417, "skipped, and the next is looked for")
            for i = #said, 1, -1 do said[i] = nil end
            local c = counted()
            FM.Take(c.list, c.full, said.choose[1], said.choose[2])
            t:eq(s.zones[1] and s.zones[1].name, next1, "the zone the menu said")
            t:ok(#said == 1 and said[1]:find("Arathi Highlands skipped. Next: Stranglethorn Vale", 1, true), "one line in chat: " .. tostring(said[1]))
            FM.wants = nil
            local items = FM.MenuItems()
            local back = find(items, "backZone", 1417)
            t:eq(back and back.text, "Bring back Arathi Highlands", "its way back in the same menu: " .. rows(items))
            said.choose = nil
            t:runs("a click on it", back.func)
            t:ok(s.skip[1417] == nil and said.choose ~= nil, "it may be picked again, and Auto looks where to go")
            for i = #said, 1, -1 do said[i] = nil end
            c = counted(); c.list[1].takeXP = 100
            FM.Take(c.list, c.full, said.choose[1], said.choose[2])
            t:ok(#said == 1 and said[1]:find("Arathi Highlands is back. Still on Stranglethorn Vale", 1, true), "nothing better there: said all the same: " .. tostring(said[1]))
            -- With zones of your own ticked it's ticked again.
            s.skip, s.pin = { [1418] = "Badlands" }, { [1434] = "Stranglethorn Vale" }
            FM.BringBack(1418)
            t:ok(s.pin[1418] and not s.skip[1418], "one of your zones again")
            -- Several: in a pull-out.
            s.skip = { [1417] = "A", [1418] = "B", [1434] = "C" }
            local out = find(FM.MenuItems(), "text", "Bring back")
            t:ok(out and out.section and #out.sub == 3 and out.sub[1].text == "A", "more than two: in one row that opens")
        end) end)
    end)
end)

ns:Register("test", "click: auto menu: the zone you stand in can be skipped too, and no longer holds the route", function(t)
    FM._lead(function(s, said)
        with(FM, "LookAhead", function() return false end, function()
            FM.area, FM.split = { zone = 1434 }, { zone = 1434, n = 2 }
            t:eq(FM.AreaZone(), 1434, "it holds")
            local skip = find(FM.MenuItems(), "skipZone", 1434)
            t:ok(skip and plain(skip.text):find("next: Arathi Highlands", 1, true), "the one being worked is next: " .. tostring(skip and skip.text))
            for i = #said, 1, -1 do said[i] = nil end
            t:runs("a click", skip.func)
            t:ok(s.skip and s.skip[1434] ~= nil and FM.AreaZone() == nil, "skipped: it doesn't hold any more")
            t:ok(#s.zones == 1 and s.zones[1].zone == 1417 and #said == 1, "the other goes on, said once: " .. tostring(said[1]))
        end)
    end)
end)

-- (26.53.298) "Auto: Arathi Highlands first (2 quests), then Stranglethorn Vale": two zones in words, and the menu had a row for the second only.
ns:Register("test", "click: auto menu: finishing one zone and then another: both are said, and each skip acts on the zone it names", function(t)
    local function two(s, said)
        s.zones = { { zone = 1434, name = "Stranglethorn Vale", why = "made up", now = 12 } }
        s.skip, s.skipTicked, s.pin, said.choose = nil, nil, nil, nil
        FM.Changed("a test")
        FM.area, FM.split, FM.weighed = { zone = 1417 }, { zone = 1417, n = 2 }, counted()
        FM.weighed.list[1].takeXP = 100   -- (Arathi has little left)
        for i = #said, 1, -1 do said[i] = nil end
        local items = FM.MenuItems()
        return items, find(items, "skipZone", 1417), find(items, "skipZone", 1434)
    end
    FM._lead(function(s, said)
        with(FM, "LookAhead", function() return false end, function() with(FM, "Here", function() return nil end, function()
            with(ns.nav, "ZoneNameOf", function(z) return ({ [1417] = "Arathi Highlands", [1434] = "Stranglethorn Vale" })[z] or tostring(z) end, function()
                local items, finish, later = two(s, said)
                t:eq(items[2].text .. " / " .. items[3].text, "Now: finishing Arathi Highlands (2 quests) / Next: Stranglethorn Vale (Flow's pick)", "both, in the order they come")
                t:eq(plain(finish.text), "Skip Arathi Highlands  next: Stranglethorn Vale", "the one being finished")
                t:ok(finish.tip:find("Leave now, on to Stranglethorn Vale. Its quests wait, none is dropped", 1, true), finish.tip)
                t:eq(plain(later.text), "Skip Stranglethorn Vale  next: Badlands", "the one after it")
                t:ok(later.tip:find("First Arathi Highlands is finished, then Badlands instead", 1, true), later.tip)
                -- The first: leave now.
                finish.func()
                t:ok(s.skip[1417] and not s.skip[1434] and s.zones[1].zone == 1434 and not said.choose, "only that one is skipped, the other goes on")
                t:eq(FM.AreaZone(), nil, "nothing holds you there any more")
                t:ok(#said == 1 and said[1]:find("Arathi Highlands skipped. On with Stranglethorn Vale", 1, true), "said once: " .. tostring(said[1]))
                -- The second: another one after this.
                _, _, later = two(s, said)
                later.func()
                t:ok(s.skip[1434] and not s.skip[1417] and FM.AreaZone() == 1417, "only that one: the first is still being finished")
                t:ok(said.choose and said.choose[2] == 1434, "and Auto looks for another")
                -- Without it Auto would stay where it is: no "next" that is no other.
                _, _, later = two(s, said)
                FM.weighed.list[1].takeXP = 90000
                later.refresh(later)
                t:eq(plain(later.text), "Skip Stranglethorn Vale", "no other zone to name")
                t:ok(later.tip:find("stays in Arathi Highlands", 1, true), later.tip)
                -- One zone both being finished and worked: one line, one skip.
                s.zones = { { zone = 1417, name = "Arathi Highlands", why = "made up", now = 2 } }
                FM.Changed("a test")
                FM.split = { zone = 1417, n = 2 }
                local one, n = FM.MenuItems(), 0
                for _, it in ipairs(one) do if it.skipZone then n = n + 1 end end
                t:ok(one[2].text == "Now: Arathi Highlands (Flow's pick)" and one[3].rule and n == 1, "the same zone is said once: " .. rows(one))
            end)
        end) end)
    end)
end)

ns:Register("test", "click: auto menu: a zone you ticked, skipped and brought back, is ticked again", function(t)
    FM._lead(function(s, said)
        with(FM, "LookAhead", function() return false end, function()
            s.pin = { [1417] = "Arathi Highlands" }
            t:eq(FM.NowLines()[1].text, "Now: Arathi Highlands (you ticked it)", "yours")
            find(FM.MenuItems(), "skipZone", 1417).func()
            t:ok(s.skip[1417] and s.pin == nil and said.choose, "skipped: unticked, and Auto picks")
            s.zones, FM.nothing = { { zone = 1434, name = "Stranglethorn Vale" } }, true
            find(FM.MenuItems(), "backZone", 1417).func()
            t:ok(s.pin and s.pin[1417] and not s.skip[1417] and not s.skipTicked[1417], "back: ticked as before")
            t:eq(FM.nothing, nil, "and it looks at once")
            -- One Auto had picked isn't ticked by bringing it back.
            s.pin, FM.batch = nil, nil
            FM.Skip(1434)
            FM.BringBack(1434)
            t:ok(s.pin == nil and not s.skip[1434], "Auto's own pick: only free again")
            -- Being finished, and ticked for later: skipped is unticked, or it would come back by itself.
            s.pin = { [1417] = "Arathi Highlands", [1434] = "Stranglethorn Vale" }
            FM.area, FM.split = { zone = 1417 }, { zone = 1417, n = 2 }
            s.zones = { { zone = 1434, name = "Stranglethorn Vale" } }
            FM.Skip(1417)
            t:ok(s.pin and not s.pin[1417] and s.pin[1434], "only that tick goes")
            FM.BringBack(1417)
            t:ok(s.pin[1417] and s.pin[1434], "and comes back")
        end)
    end)
end)

ns:Register("test", "auto menu: it opens whatever state Auto is in", function(t)
    FM._lead(function(s)
        t:ok(rows(FM.MenuItems()):find("Turn Auto off", 1, true), "on")
        s.zones = {}
        t:ok(rows(FM.MenuItems()):find("Turn Auto off", 1, true), "no zone yet: " .. rows(FM.MenuItems()))
        s.on = nil
        local ok, items = pcall(FM.MenuItems)
        t:ok(ok and #items > 1, "off: " .. tostring(items))
    end)
end)
