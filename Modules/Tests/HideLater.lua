-- Self-tests for hiding a step for a while (0.35.871: Nav.lua N:HideFor, "Later: hide for 30 minutes").
-- "Instead of just hide, hide the next step for 30 minutes or something like that": a caravan's giver
-- who isn't back yet, so go do another quest and come back. The saved table it touches is put back.

local _, ns = ...

ns:Register("test", "route: a step hidden for a while comes back by itself", function(t)
    local N = ns.nav
    local hidden = { a = true, b = 1000, c = 5000 }
    t:eq(N.ExpireHidden(hidden, 2000), 1, "one whose time is up comes back")
    t:ok(hidden.a == true and hidden.b == nil and hidden.c == 5000, "a plain hide stays, one still waiting stays")
    t:eq(N.HiddenUntilText(true), nil, "a plain hide has no time")
    t:ok((N.HiddenUntilText(5000) or ""):find("^back at %d%d:%d%d$") ~= nil, "a timed one says when it's back")
    t:eq(N.LATER_SECS, 1800, "30 minutes")
end)

ns:Register("test", "click: Later hides a step for 30 minutes, and never turns a plain hide into a timed one", function(t)
    local N = ns.nav
    ns.db.nav.hidden = ns.db.nav.hidden or {}
    local H = ns.db.nav.hidden
    local key, key2 = "test:later:987654880", "test:later:987654881"
    local item = N.LaterItem({ key = key })
    t:eq(item.text, "Later: hide for 30 minutes", "the menu entry")
    local ok = pcall(item.func)
    local v = H[key]
    t:ok(ok and type(v) == "number" and v > time() + 1700 and v <= time() + 1800, "clicked: hidden until 30 minutes from now")
    H[key2] = true
    pcall(N.HideFor, N, key2, 60)
    t:eq(H[key2], true, "a step hidden for good stays hidden for good")
    H[key], H[key2] = nil, nil
end)

-- (26.51.18) "Just like we have the hide for 30 minutes, we should add the hide for 2 levels."
ns:Register("test", "route: a step hidden for 2 levels comes back at that level, and an old timed hide still reads", function(t)
    local N = ns.nav
    local hidden = { plain = true, timed = 5000, lv = { level = 37 }, gone = 1000 }
    t:eq(N.HiddenLevel(hidden.lv), 37, "saved as the level it's back at")
    t:eq(N.HiddenLevel(5000), nil, "a timed one isn't a level one")
    t:eq(N.HiddenLevel(true), nil, "nor a plain one")
    t:eq(N.HiddenUntilText(hidden.lv), "back at level 37", "it says when it's back")
    t:ok((N.HiddenUntilText(5000) or ""):find("^back at %d%d:%d%d$") ~= nil, "an old timed one still says its time")
    t:eq(N.ExpireHidden(hidden, 2000, 36), 1, "at level 36: only the timed one whose time is up comes back")
    t:ok(hidden.lv ~= nil and hidden.plain == true and hidden.timed == 5000 and hidden.gone == nil, "the level one waits")
    t:eq(N.ExpireHidden(hidden, 2000, nil), 0, "no level known: it waits")
    t:eq(N.ExpireHidden(hidden, 2000, 37), 1, "level 37: it's back")
    t:ok(hidden.lv == nil and hidden.plain == true and hidden.timed == 5000, "and nothing else moved")
    t:eq(N.LATER_LEVELS, 2, "2 levels")
    local lines = N.HiddenLines({ { key = "a", text = "Step A" }, { key = "b", text = "Step B" } }, { a = { level = 12 }, b = true })
    t:eq(lines[1], "  Step A (back at level 12)", "/flow nav hidden says when one comes back")
    t:eq(lines[2], "  Step B", "and nothing for one hidden for good")
end)

ns:Register("test", "click: Later hides a step for 2 levels, and never turns a plain hide into one", function(t)
    local N = ns.nav
    ns.db.nav.hidden = ns.db.nav.hidden or {}
    local H = ns.db.nav.hidden
    local key, key2 = "test:later:987654882", "test:later:987654883"
    local was = { H[key], H[key2], N.levelSeen }
    local ok, err = pcall(function()
        local collected = 0
        local oldC, oldP = N.Ticked, ns.Print   -- (26.53.72: over frames, no longer whole in the click)
        N.Ticked, ns.Print = function() collected = collected + 1 end, function() end
        local okC, errC = pcall(function()
            local item = N.LaterLevelsItem({ key = key })
            t:eq(item.text, "Later: hide for 2 levels", "the menu entry")
            t:ok(item.tip and item.tip:find("level " .. (N.LevelNow() + 2), 1, true), "its tooltip says the level")
            t:ok(pcall(item.func), "a click runs")
            t:eq(N.HiddenLevel(H[key]), N.LevelNow() + 2, "clicked: hidden until 2 levels from now")
            t:ok(collected > 0, "and the route is gathered again without it")
            H[key2] = true
            N:HideLevels(key2)
            t:eq(H[key2], true, "a step hidden for good stays hidden for good")
            -- The level comes (PLAYER_LEVEL_UP says it before the game's UnitLevel may): it's back. (On a copy:
            -- the player's own hides stay as they are.)
            local copy = { [key] = H[key] }
            N.levelSeen = N.LevelNow() + 2
            t:eq(N.LevelNow(), N.levelSeen, "the level a level-up said counts before the game catches up")
            t:eq(N.ExpireHidden(copy, time(), N.LevelNow()), 1, "at the level: it's back")
            t:eq(copy[key], nil, "gone from the hidden list")
        end)
        N.Ticked, ns.Print = oldC, oldP
        if not okC then error(errC, 0) end
    end)
    H[key], H[key2], N.levelSeen = was[1], was[2], was[3]
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: every step menu with Later for 30 minutes has Later for 2 levels under it", function(t)
    if InCombatLockdown() then return end
    local N, Menu, M = ns.nav, ns.menu, ns.mapOverlay
    if not (M._ListRows and M._ListRows()) and M._updateList then pcall(M._updateList) end
    local rows = M._ListRows and M._ListRows()
    local row = rows and rows[2]
    if not (row and row:GetScript("OnClick")) then t:ok(true, "(no Flow Router rows: not checked)") return end
    local g = { key = "test:later:987654884", text = "A Later Step", points = { { cont = 0, wx = 1, wy = 1 } } }
    local keep = { row.key, row.goal, row.blocked, row.isHidden, row.fold }
    row.key, row.goal, row.blocked, row.isHidden, row.fold = g.key, g, nil, false, nil
    local ok = pcall(row:GetScript("OnClick"), row, "RightButton")
    row.key, row.goal, row.blocked, row.isHidden, row.fold = keep[1], keep[2], keep[3], keep[4], keep[5]
    if M.Preview then pcall(M.Preview, M, nil) end
    local at30, at2
    for i, it in ipairs(Menu.items or {}) do
        if it.text == "Later: hide for 30 minutes" then at30 = i end
        if it.text == N.LATER_LEVELS_TEXT then at2 = i end
    end
    t:ok(ok and at30 and at2 == at30 + 1, "the Flow Router's step menu: Later for 2 levels right under 30 minutes")
    Menu:Close()
end)
