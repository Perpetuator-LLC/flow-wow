-- Self-tests for skipping a step (Nav.lua N.SkipItem, 26.53.112): "Skip this step" in every step's menu, with "Until
-- cleared", "For 30 minutes" (0.35.871) and "For 2 levels" (26.51.18) in its pull-out. What's skipped is saved as before
-- (ns.db.nav.hidden); each test has an empty one of its own (TestAside.lua).

local _, ns = ...
local with = ns.tests.With

local WAYS = { "Until cleared", "For 30 minutes", "For 2 levels" }
local function skipIn(items)
    for i, it in ipairs(items or {}) do if it.skip then return it, i end end
end
-- Its click, with the route not gathered again and nothing said: -> what was said, how often the route was asked for.
local function quiet(fn)
    local said, asked = {}, 0
    with(ns.nav, "Ticked", function() asked = asked + 1 end, function()
        with(ns, "Print", function(_, msg) said[#said + 1] = tostring(msg) end, fn)
    end)
    return said, asked
end

ns:Register("test", "route: a skipped step comes back by itself when its time is up, and old saved hides read the same", function(t)
    local N = ns.nav
    -- (As saved before "skip" was the word: true, a time, a level.)
    local hidden = { plain = true, gone = 1000, timed = 5000, lv = { level = 37 } }
    t:eq(N.HiddenLevel(hidden.lv), 37, "saved as the level it's back at")
    t:ok(N.HiddenLevel(5000) == nil and N.HiddenLevel(true) == nil, "a time isn't a level, nor is one until cleared")
    t:eq(N.HiddenUntilText(true), nil, "until cleared: no time")
    t:eq(N.HiddenUntilText(hidden.lv), "back at level 37", "a level one says its level")
    t:ok((N.HiddenUntilText(5000) or ""):find("^back at %d%d:%d%d$") ~= nil, "a timed one says when it's back")
    t:eq(N.ExpireHidden(hidden, 2000, 36), 1, "at level 36: only the one whose time is up comes back")
    t:ok(hidden.gone == nil and hidden.plain == true and hidden.timed == 5000 and hidden.lv ~= nil, "the others wait")
    t:eq(N.ExpireHidden(hidden, 2000, nil), 0, "no level known: it waits")
    t:eq(N.ExpireHidden(hidden, 2000, 37), 1, "level 37: it's back")
    t:ok(hidden.lv == nil and hidden.plain == true and hidden.timed == 5000, "and nothing else moved")
    t:ok(N.LATER_SECS == 1800 and N.LATER_LEVELS == 2, "30 minutes, 2 levels")
    local lines = N.HiddenLines({ { key = "a", text = "Step A" }, { key = "b", text = "Step B" } }, { a = { level = 12 }, b = true })
    t:eq(lines[1], "  Step A (back at level 12)", "/flow nav skipped says when one comes back")
    t:eq(lines[2], "  Step B", "and nothing for one until cleared")
end)

ns:Register("test", "click: Skip this step: until cleared, for 30 minutes, for 2 levels, and each comes back", function(t) with(ns.db.nav, "hidden", {}, function()
    local N, H = ns.nav, ns.db.nav.hidden
    local it = N.SkipItem({ key = "test:skip" })
    t:eq(it.text, "Skip this step", "the entry")
    t:ok(it.section and #it.sub == #WAYS, "with a pull-out of three")
    for i, words in ipairs(WAYS) do t:eq(it.sub[i] and it.sub[i].text, words, "choice " .. i) end
    t:ok(it.sub[1].tip:find("until you clear the skip", 1, true) and it.sub[1].tip:find("Flow Router", 1, true), "until cleared: what it does, and where to clear it")
    t:ok(it.sub[3].tip:find("level " .. (N.LevelNow() + 2), 1, true), "2 levels: the level it's back at")
    local function click(i)
        return quiet(function() t:runs(WAYS[i], it.sub[i].func) end)
    end
    local _, asked = click(1)
    t:ok(H["test:skip"] == true and asked == 1, "until cleared: saved as a plain one, the route gathered again")
    t:eq(N.ExpireHidden(H, time() + 1e8, 99), 0, "no time and no level brings it back")
    click(2); click(3)
    t:eq(H["test:skip"], true, "and a shorter skip never takes its place")
    quiet(function() N:Unhide("test:skip") end)
    t:eq(H["test:skip"], nil, "cleared: it's back")
    local said
    said, asked = click(2)
    t:near(H["test:skip"], time() + 1800, 5, "30 minutes from now")
    t:ok(asked == 1 and said[1] and said[1]:find("skipped for 30 minutes", 1, true) and said[1]:find(N.CLEAR_SKIP, 1, true), "said in chat: " .. tostring(said[1]))
    t:eq(N.ExpireHidden(H, time() + 1801, 1), 1, "half an hour on: it's back")
    said = click(3)
    t:eq(N.HiddenLevel(H["test:skip"]), N.LevelNow() + 2, "2 levels from now")
    t:ok(said[1] and said[1]:find("skipped for 2 levels", 1, true), "said in chat: " .. tostring(said[1]))
    -- (PLAYER_LEVEL_UP says the level before the game's UnitLevel may.)
    with(N, "levelSeen", N.LevelNow() + 2, function()
        t:eq(N.LevelNow(), N.levelSeen, "the level a level-up said counts at once")
        t:eq(N.ExpireHidden(H, time(), N.LevelNow()), 1, "at that level: it's back")
    end)
    t:eq(H["test:skip"], nil, "and off the list")
end) end)

ns:Register("test", "click: /flow nav skipped and unskip, and the older hidden and unhide, list the skips and clear them", function(t) with(ns.db.nav, "hidden", {}, function()
    local nav = ns.db.nav
    for _, w in ipairs({ { "skipped", "unskip" }, { "hidden", "unhide" } }) do
        nav.hidden = { ["test:skip1"] = true, ["test:skip2"] = { level = 99 } }
        local said = quiet(function() t:runs("/flow nav " .. w[1], ns.commands.nav, w[1]) end)
        t:ok(said[1] == "2 skipped step(s):" and nav.hidden["test:skip1"], w[1] .. ": lists them, clears none: " .. tostring(said[1]))
        said = quiet(function() t:runs("/flow nav " .. w[2], ns.commands.nav, w[2]) end)
        t:ok(next(nav.hidden) == nil and said[1] == "2 skipped step(s) back on the route.", w[2] .. ": all back: " .. tostring(said[1]))
    end
    nav.hidden = { ["test:skip1"] = true }
    local all
    for _, it in ipairs(ns.menu:RouteItems()) do if tostring(it.text):find("^Clear all skips") then all = it end end
    t:ok(all and all.text == "Clear all skips (1)" and not all.disabled, "the Flow menu, Route: " .. tostring(all and all.text))
    if all then quiet(function() t:runs("its click", all.func) end) end
    t:eq(next(nav.hidden), nil, "clears them too")
end) end)

-- What a right-click opened: the items the menu was given.
local function opened(t, where, frame)
    local got
    with(ns.menu, "Open", function(_, items) got = items end, function()
        t:runs(where .. ": the right-click runs", frame:GetScript("OnClick"), frame, "RightButton")
    end)
    return got
end
ns:Register("test", "click: the map, Flow Router, Flow Tracker and the arrow have the one Skip this step in a step's menu", function(t)
    local M, SM = ns.mapOverlay, ns.stepMenu
    local g = { key = "test:skip", text = "A Skipped Step", points = { { map = 1, x = 0.5, y = 0.5, cont = 0, wx = 1, wy = 1 } } }
    local function check(where, items)
        local it, at = skipIn(items)
        t:ok(it ~= nil, where .. ": it's there")
        if not it then return end
        local n, words = 0, {}
        for _, x in ipairs(items) do if x.skip then n = n + 1 end end
        for i, x in ipairs(it.sub) do words[i] = x.text end
        t:ok(n == 1 and table.concat(words, ",") == table.concat(WAYS, ","), where .. ": once, with its three ways: " .. table.concat(words, ","))
        local old
        for _, x in ipairs(items) do old = old or tostring(x.text):match("^Hide this step") or tostring(x.text):match("^Later: hide") end
        t:eq(old, nil, where .. ": none of the old entries")
        t:ok(ns.menu.Fold(items)[at] == it, where .. ": among the step's own entries, not folded away")
    end
    local function row(where, r)
        if not (r and r:GetScript("OnClick")) then t:ok(true, "(" .. where .. ": no row to try)") return end
        local fields, keep = { "key", "goal", "blocked", "isHidden", "fold", "entry", "way", "more", "members" }, {}
        for _, k in ipairs(fields) do keep[k] = r[k]; r[k] = nil end
        r.key, r.goal = g.key, g
        local items = opened(t, where, r)
        for _, k in ipairs(fields) do r[k] = keep[k] end
        check(where, items)
    end
    with(M, "Redraw", function() end, function() with(M, "Preview", function() end, function()
        if not (M._ListRows and M._ListRows()) and M._updateList then pcall(M._updateList) end
        local rows = M._ListRows and M._ListRows()
        row("Flow Router", rows and rows[2])
        with(ns.routeTracker, "Light", function() end, function() row("Flow Tracker", _G.FlowTracker and _G.FlowTracker.rows and _G.FlowTracker.rows[1]) end)
        local c = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
        if c then
            local p = M._pin(c, 0.4, 0.4, "1", ns.theme.route, { goal = g, point = g.points[1] }, nil, false)
            check("the map's mark", opened(t, "the map's mark", p))
            p:Hide()
        end
        local got
        with(ns.menu, "Open", function(_, items) got = items end, function() t:runs("the map's area", M.DotClick, { goal = g }, "RightButton") end)
        check("the map's area", got)
    end) end)
    -- (The arrow's menu is for the step it points at: none there while it points at none.)
    local f = ns.nav.arrowFrame
    if f and f:GetScript("OnClick") then
        local items, step = opened(t, "the arrow", f), nil
        for _, x in ipairs(items or {}) do step = step or x.text == "Open it" end
        if step then check("the arrow", items) end
    end
    check("a blocked step's", SM.Items(g, { blocked = true }))
end)

ns:Register("test", "menu: an entry's own pull-out opens beside it, reads like its neighbours, and closes the menu on a choice", function(t)
    if InCombatLockdown() then return end
    local M, picked = ns.menu, nil
    local own = { section = true, entry = true, text = "Pull out", sub = { { text = "One", func = function() picked = 1 end }, { text = "Two" } } }
    M:Open({ { title = true, text = "This step" }, { text = "Open it" }, own, { text = "After" }, { sep = true }, { title = true, text = "Order" }, { text = "x" } })
    local function rowOf(text, name)
        for _, r in ipairs({ _G[name]:GetChildren() }) do if r.item and r.item.text == text and r:IsShown() then return r end end
    end
    local r = rowOf("Pull out", "FlowMenu")
    t:ok(r ~= nil, "its row")
    if r then
        t:eq(r.text:GetText(), "Pull out", "plain words, not a heading's gold")
        t:ok(r.arrow:IsShown(), "with an arrow")
        t:runs("pointing at it", r:GetScript("OnEnter"), r)
        t:ok(_G.FlowMenuSection:IsShown() and rowOf("One", "FlowMenuSection") and rowOf("Two", "FlowMenuSection"), "its choices beside it")
        t:runs("a click on it", r:GetScript("OnClick"), r, "LeftButton")
        t:ok(_G.FlowMenu:IsShown() and _G.FlowMenuSection:IsShown(), "a click on it keeps them open")
        local one = rowOf("One", "FlowMenuSection")
        if one then t:runs("a click on a choice", one:GetScript("OnClick"), one, "LeftButton") end
        t:ok(picked == 1 and not _G.FlowMenu:IsShown(), "a choice does it and closes the menu")
    end
    -- Under a menu it was opened from: the way back is in the pull-out too, and the caller's own list stays as it was.
    M.stack = { { name = "Before", items = {} } }
    M:Open({ { title = true, text = "This step" }, own }, { keep = true })
    local shown
    for _, s in ipairs(M.shown) do if s.text == "Pull out" then shown = s end end
    t:ok(shown and shown.sub[1].back == 1 and #own.sub == 2, "the way back first, on a copy")
    M:Close()
    M.stack = {}
end)
