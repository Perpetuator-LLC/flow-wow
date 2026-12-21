-- Self-tests for the ^ in the Flow Router (26.51.8, Nav.lua N:PutFirst). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); everything they touch is put back.
--
-- The case: on Most XP the route turned from Cork Gizelton to Natakas Longhorn. The player is at Gizelton
-- and will wait for him, so they click his ^. Since 0.35.358 that made the custom route his quest line and
-- nothing else; now a click puts him first and the route carries on after him as it was (Most XP), and once
-- he's done there's nothing left over. Ctrl+click does what the click did. Stood in for by steps on a line:
-- you at 0, Natakas at 100, another at 300, Gizelton at 600.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local function goal(key, x, text) return { key = key, text = text or key, points = { { cont = 0, wx = x, wy = 0 } } } end

-- Runs fn with the route's choices as given (order, custom route lines), Ctrl held or not (Flow's own
-- N.CtrlHeld, never the game's), no chat and no gathering; then puts every choice back as it was.
local function choices(order, lines, ctrl, fn)
    local N, F = ns.nav, ns.focus
    local nav = ns.db.nav
    local was = { sel = N.selection, key = nav.selectedKey, sorter = nav.sorter, base = nav.baseSorter, focus = nav.focus,
                  log = nav.focusLog, dirty = N.planDirty, idle = F.idle, stuck = F.stuck, empty = F.empty }
    N.selection, nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = nil, nil, order, order ~= "custom" and order or "xp", lines or {}
    local ok, err = pcall(with, N, "CtrlHeld", function() return ctrl end, function()
        with(N, "RequestCollect", function() end, function()
        with(ns, "Print", function() end, function()
        with(ns, "Log", function() end, fn) end) end) end)
    N.selection, nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = was.sel, was.key, was.sorter, was.base, was.focus
    nav.focusLog, N.planDirty, F.idle, F.stuck, F.empty = was.log, was.dirty, was.idle, was.stuck, was.empty
    pcall(F.UpdateBar)
    if ns.theme and ns.theme.UpdateRoute then pcall(ns.theme.UpdateRoute, ns.theme) end
    if not ok then error(err, 0) end
end

-- A click on a Router row's ^ as the game makes it (the row stood in for by the test's step).
local function clickUp(t, g)
    local M = ns.mapOverlay
    if not (M._ListRows and M._ListRows()) and M._updateList then pcall(M._updateList) end
    local rows = M._ListRows and M._ListRows()
    local row = rows and rows[2]
    if not (row and row.go and row.go:GetScript("OnClick")) then
        -- (No Router to click: the same call it makes.)
        ns.nav:PutFirst(g.key, ns.nav.CtrlHeld(), g.text)
        return true
    end
    local keep = { row.key, row.goal, row.go.active }
    row.key, row.goal, row.go.active = g.key, g, false
    local ok, err = pcall(row.go:GetScript("OnClick"), row.go)
    row.key, row.goal, row.go.active = keep[1], keep[2], keep[3]
    if M.Preview then pcall(M.Preview, M, nil) end
    t:ok(ok, "the click runs" .. (ok and "" or (": " .. tostring(err))))
    return ok
end

ns:Register("test", "up arrow: a click puts the step first and the route carries on as it was", function(t)
    local N, P, F = ns.nav, ns.planner, ns.focus
    local p = { cont = 0, wx = 0, wy = 0 }
    local natakas, other, gizelton = goal("test:up-a", 100, "Natakas Longhorn"), goal("test:up-c", 300), goal("test:up-b", 600, "Cork Gizelton")
    local goals = { natakas, other, gizelton }
    local usual = P:Plan(p, goals, { areaFirst = false })
    t:eq(usual and usual[1].goal.key, "test:up-a", "the usual route: Natakas first")
    choices("xp", nil, false, function()
        clickUp(t, gizelton)
        t:eq(N.selection and N.selection.first, "test:up-b", "a click: Gizelton is your pick for the first step")
        t:eq(ns.db.nav.sorter, "xp", "the order is still Most XP (not a Custom route)")
        t:eq(#ns.db.nav.focus, 0, "and nothing was added to a custom route")
        t:eq(N.HeldWhy("test:up-b"), "you picked it", "held first as your pick (a pick, never a broken promise)")
        local plan = P:Plan(p, goals, { areaFirst = false, first = N.selection.first })
        t:eq(plan and plan[1].goal.key, "test:up-b", "the plan: Gizelton first")
        t:eq(plan and #plan, 3, "and every other step still on the route after him")
        -- Gizelton is done: he's gone from the steps, and N:Options lets the pick go.
        local present = { ["test:up-a"] = true, ["test:up-c"] = true }
        local first = present[N.selection.first] and N.selection.first or nil
        t:ok(not N.PickDone(first, nil, true, 5), "not in the first 20 s after a load (quest data may not be in)")
        t:ok(N.PickDone(first, nil, true, 60), "done: the pick goes")
        t:ok(not N.PickDone("test:up-b", nil, true, 60), "not while the step is still on the route")
        N.selection, ns.db.nav.selectedKey = nil, nil   -- (as N:Options does then)
        t:eq(ns.db.nav.sorter, "xp", "back to Most XP, nothing left over")
        plan = P:Plan(p, { natakas, other }, { areaFirst = false, first = N.selection and N.selection.first })
        t:ok(plan and plan[1].goal.key == usual[1].goal.key and plan[2].goal.key == usual[2].goal.key, "the route is the usual one again")
        t:ok(not F.Active(), "no custom route")
    end)
end)

ns:Register("test", "up arrow: Ctrl+click clears the route down to the step (a custom route of it)", function(t)
    local N, F = ns.nav, ns.focus
    local gizelton = goal("test:up-b", 600, "Cork Gizelton")
    choices("xp", nil, true, function()
        clickUp(t, gizelton)
        t:eq(ns.db.nav.sorter, "custom", "Ctrl+click: a Custom route")
        t:ok(F.Active() and F.LineKeys()["test:up-b"] == true, "whose one line is the step")
        t:eq(N.selection and N.selection.first, "test:up-b", "and it's first")
    end)
end)

ns:Register("test", "up arrow: on a custom route a click puts the step first and keeps the custom route", function(t)
    local N, F = ns.nav, ns.focus
    local natakas, other, gizelton = goal("test:up-a", 100), goal("test:up-c", 300), goal("test:up-b", 600, "Cork Gizelton")
    choices("custom", { { key = "test:up-a", title = "Natakas" } }, false, function()
        t:ok(F.Active(), "a custom route of one step")
        clickUp(t, gizelton)
        t:eq(ns.db.nav.sorter, "custom", "still the custom route")
        t:eq(#ns.db.nav.focus, 1, "its lines as they were")
        t:ok(not F.LineKeys()["test:up-b"], "the step didn't join them")
        t:eq(N.selection and N.selection.first, "test:up-b", "but it's first")
        -- Gathering: the custom route's steps, with the step put first.
        local out = F.WithPick({ natakas }, { natakas, other, gizelton }, N.selection.first)
        t:ok(#out == 2 and out[2] == gizelton, "the step put first is on the custom route's steps")
        t:eq(#F.WithPick({ natakas }, { natakas, other, gizelton }, "test:up-a"), 1, "one there already: not twice")
        t:eq(#F.WithPick({ natakas }, { natakas, other }, "test:gone"), 1, "one that's gone: nothing")
        t:eq(#F.WithPick({ natakas }, { natakas, other }, nil), 1, "no pick: the custom route's steps alone")
        -- Done: the custom route carries on.
        N.selection, ns.db.nav.selectedKey = nil, nil
        t:ok(F.Active() and #ns.db.nav.focus == 1, "done: your custom route, as it was")
    end)
end)

ns:Register("test", "up arrow: its tooltip says both clicks; a pick isn't a broken promise", function(t)
    local M, N, RW, P = ns.mapOverlay, ns.nav, ns.routeWatch, ns.planner
    local lines = M.UpTipLines("your route (Most XP)")
    t:ok(lines[2]:find("Click: do this first, then carry on with your route (Most XP)", 1, true) ~= nil, "a click: " .. lines[2])
    t:ok(lines[3]:find("Ctrl+click: " .. N.CUSTOM_SET, 1, true) ~= nil, "Ctrl+click (26.51.18: the words of every Set as my custom route): " .. lines[3])
    t:eq(N.OrderWords("xp", false), "your route (Most XP)", "the route in words: Most XP")
    t:eq(N.OrderWords("custom", true), "your custom route", "a custom route")
    -- The tooltip as the mouse makes it.
    local rows = M._ListRows and M._ListRows()
    local row = rows and rows[2]
    if row and row.go and row.go:GetScript("OnEnter") then
        local keep = { row.key, row.goal, row.go.active }
        row.key, row.goal, row.go.active = "test:up-b", goal("test:up-b", 600), false
        local ok = pcall(row.go:GetScript("OnEnter"), row.go)
        local said = {}
        for i = 1, GameTooltip:NumLines() do
            local fs = _G["GameTooltipTextLeft" .. i]
            said[#said + 1] = fs and fs:GetText() or ""
        end
        pcall(row.go:GetScript("OnLeave"), row.go)
        row.key, row.goal, row.go.active = keep[1], keep[2], keep[3]
        if M.Preview then pcall(M.Preview, M, nil) end
        if ns.hoverList and ns.hoverList.Flush then pcall(ns.hoverList.Flush) end
        local all = table.concat(said, " | ")
        t:ok(ok and all:find("Ctrl+click", 1, true) ~= nil and all:find("Click: do this first", 1, true) ~= nil, "the ^'s tooltip: " .. all)
    end
    -- RouteWatch: the first step turning to the step you put first is your pick, kept.
    local saved = { ns.db.nav.promises, RW.promisesNow, RW.trip0, P.steady, P.keepWhy }
    local ok, err = pcall(function()
        ns.db.nav.promises, RW.promisesNow, P.steady, P.keepWhy = {}, {}, nil, nil
        with(ns.problems, "Note", function() end, function()
        with(ns, "Log", function() end, function()
            local old = { key = "test:up-a", text = "Natakas Longhorn", yards = 100, onRoute = true, newToOld = 500 }
            local new = { key = "test:up-b", text = "Cork Gizelton", yards = 600 }
            RW.trip0 = { key = "test:up-a", yards = 900, t = 100 }
            t:eq(RW.CheckPromise(old, new, { t = 200, why = "you picked it" }), nil, "800 yd toward Natakas, then your ^ on Gizelton: no broken promise")
            RW.trip0 = { key = "test:up-a", yards = 900, t = 100 }
            t:ok(RW.CheckPromise(old, new, { t = 200 }) ~= nil, "the same change without your pick would be one")
        end) end)
    end)
    ns.db.nav.promises, RW.promisesNow, RW.trip0, P.steady, P.keepWhy = saved[1], saved[2], saved[3], saved[4], saved[5]
    if not ok then error(err, 0) end
end)
