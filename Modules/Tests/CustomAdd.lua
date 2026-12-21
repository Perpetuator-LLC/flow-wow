-- Self-tests for "Add to my custom route" and, with Ctrl held, "Set as my custom route (clears it first)"
-- (26.51.18, Nav.lua N.CustomAdd / N.CustomAddLabel). Same harness as Modules/Tests.lua (ns:Register("test",
-- ...)); everything they touch is put back.
--
-- "Every where we have the 'add to my custom route' we should make say that by default and if the user holds
-- ctrl then it switches to 'set as custom route' or something that communicates to users 'clear' then 'add'."
-- Each place is clicked as the game would, once with Ctrl up and once held: Flow's own N.CtrlHeld is stood in
-- for, never the game's IsControlKeyDown.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local function goal(key, text) return { key = key, text = text or key, points = { { cont = 0, wx = 100, wy = 0 } } } end

-- Runs fn(ctrl) with the route's choices as given (order, custom route lines, a step put first), Ctrl held as
-- `held.ctrl` says (fn can change it), no chat, no gathering and no crossings; then puts every choice back.
local function choices(order, lines, first, held, fn)
    local N, F = ns.nav, ns.focus
    local nav = ns.db.nav
    local was = { sel = N.selection, key = nav.selectedKey, sorter = nav.sorter, base = nav.baseSorter, focus = nav.focus,
                  log = nav.focusLog, dirty = N.planDirty, idle = F.idle, stuck = F.stuck, empty = F.empty }
    N.selection = first and { first = first } or nil
    nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = first, order, order ~= "custom" and order or "xp", lines or {}
    local ok, err = pcall(with, N, "CtrlHeld", function() return held.ctrl == true end, function()
        with(N, "RequestCollect", function() end, function()
        with(ns.crossings or {}, "CanLead", function() return false end, function()
        with(ns, "Print", function() end, function()
        with(ns, "Log", function() end, fn) end) end) end) end)
    N.selection, nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = was.sel, was.key, was.sorter, was.base, was.focus
    nav.focusLog, N.planDirty, F.idle, F.stuck, F.empty = was.log, was.dirty, was.idle, was.stuck, was.empty
    pcall(F.UpdateBar)
    if ns.theme and ns.theme.UpdateRoute then pcall(ns.theme.UpdateRoute, ns.theme) end
    if not ok then error(err, 0) end
end
local function keysOf() return ns.focus.LineKeys() end
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

ns:Register("test", "custom route: one set of words for every add entry, Ctrl or not", function(t)
    local N = ns.nav
    t:eq(N.CustomAddLabel(false), "Add to my custom route", "a click: add")
    t:eq(N.CustomAddLabel(true), "Set as my custom route (clears it first)", "Ctrl held: set, and it says it clears first")
    t:eq(N.CustomAddLabel(false, "this dungeon"), "Add this dungeon to my custom route", "what it adds, named")
    t:eq(N.CustomAddLabel(true, "this dungeon"), "Set this dungeon as my custom route (clears it first)", "and with Ctrl")
    t:eq(N.CustomAddLabel(false, "its quest line", "(not as next)"), "Add its quest line to my custom route (not as next)", "a note after a plain add")
    t:eq(N.CustomAddLabel(true, "its quest line", "(not as next)"), "Set its quest line as my custom route (clears it first)", "not after a set")
    local tip = N.CustomAddTip("It goes on.")
    t:ok(tip:find("^It goes on%. ") and tip:find("Click:", 1, true) and tip:find("Ctrl+click:", 1, true) and tip:find("cleared first", 1, true),
        "the tooltip names both clicks: " .. tip)
    t:eq(ns.dungeons.ADD_TEXT, N.CustomAddLabel(false, ns.dungeons.ADD_WHAT), "the dungeon's words come from the same place")
    t:eq(ns.questLine.AddLabel(true), "Set what's left as my custom route (clears it first)", "Flow Quest Line's, with Ctrl")
end)

ns:Register("test", "custom route: a click adds beside what's there, Ctrl+click clears it first", function(t)
    local N, F = ns.nav, ns.focus
    local held = { ctrl = false }
    -- No custom route yet: a click starts one.
    choices("xp", nil, nil, held, function()
        N.CustomAdd(false, function() return F.AddKey("test:ca-a", "A") end, "test")
        t:eq(ns.db.nav.sorter, "custom", "no custom route: a click starts one")
        t:ok(keysOf()["test:ca-a"] and count(keysOf()) == 1, "of this")
    end)
    -- A custom route of one step, another put first.
    choices("custom", { { key = "test:ca-a", title = "A" } }, "test:ca-a", held, function()
        N.CustomAdd(false, function() return F.AddKey("test:ca-b", "B") end, "test")
        t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-b"] and count(keysOf()) == 2, "a click: added beside what's there")
        t:eq(N.selection and N.selection.first, "test:ca-a", "and the step put first stays")
        N.CustomAdd(true, function() return F.AddKey("test:ca-c", "C") end, "test")
        t:ok(keysOf()["test:ca-c"] and count(keysOf()) == 1, "Ctrl+click: cleared first, then only this")
        t:eq(ns.db.nav.sorter, "custom", "still a custom route")
        t:eq(N.selection, nil, "the step put first went with it")
        t:eq(N.CustomAdd(false, nil), nil, "nothing to add: nothing done")
    end)
end)

-- A step's right-click menu, as the Flow Router opens it (the map's pins and areas and the Flow Tracker build the
-- same entry: N.CustomStepItem).
ns:Register("test", "click: a step's menu says Add or Set as my custom route as Ctrl goes, and does it", function(t)
    if InCombatLockdown() then return end
    local N, F, Menu, M = ns.nav, ns.focus, ns.menu, ns.mapOverlay
    local held = { ctrl = false }
    local g = goal("test:ca-step", "A Test Step")
    local function menuEntry()
        for _, it in ipairs(Menu.items or {}) do
            if it.customAdd and (it.text == N.CUSTOM_ADD or it.text == N.CUSTOM_SET) then return it end
        end
    end
    local function openMenu()
        if not (M._ListRows and M._ListRows()) and M._updateList then pcall(M._updateList) end
        local rows = M._ListRows and M._ListRows()
        local row = rows and rows[2]
        if row and row:GetScript("OnClick") then
            local keep = { row.key, row.goal, row.blocked, row.isHidden, row.fold }
            row.key, row.goal, row.blocked, row.isHidden, row.fold = g.key, g, nil, false, nil
            local ok, err = pcall(row:GetScript("OnClick"), row, "RightButton")
            row.key, row.goal, row.blocked, row.isHidden, row.fold = keep[1], keep[2], keep[3], keep[4], keep[5]
            if M.Preview then pcall(M.Preview, M, nil) end
            t:ok(ok, "the Flow Router's row menu opens" .. (ok and "" or (": " .. tostring(err))))
        else
            Menu:Open({ { title = true, text = g.text }, N.CustomStepItem(g) })   -- (no Router: the same entry)
        end
        return menuEntry()
    end
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function()
        local it = openMenu()
        t:ok(it ~= nil and it.text == N.CUSTOM_ADD, "Ctrl up: Add to my custom route")
        t:ok(it and it.tip and it.tip:find("Ctrl+click", 1, true), "its tooltip names both")
        held.ctrl = true
        t:ok(Menu.CtrlChanged(), "Ctrl down with the menu open: it's drawn again")
        t:eq(it and it.text, N.CUSTOM_SET, "and reads Set as my custom route (clears it first)")
        held.ctrl = false
        Menu.CtrlChanged()
        t:eq(it and it.text, N.CUSTOM_ADD, "Ctrl up again: Add")
        t:ok(it and pcall(Menu.Click, it), "a click runs")
        t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-step"], "added beside what was there")
        t:eq(N.selection and N.selection.first, "test:ca-step", "and it goes first")
        it = openMenu()
        held.ctrl = true
        Menu.CtrlChanged()
        t:ok(it and pcall(Menu.Click, it), "a Ctrl+click runs")
        t:ok(keysOf()["test:ca-step"] and count(keysOf()) == 1, "Ctrl+click: your custom route is just this step's")
        Menu:Close()
    end)
    -- Its quest line, not as next (Focus.lua F.AddLineItem): the same words, with what it adds.
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function()
        held.ctrl = false
        local line = F.AddLineItem({ key = "987654342:1", text = "Line step" })
        t:ok(line and line.text == "Add its quest line to my custom route (not as next)", "its quest line: " .. tostring(line and line.text))
        t:ok(line and pcall(line.func), "a click runs")
        t:eq(#ns.db.nav.focus, 2, "added beside what was there")
        line = F.AddLineItem({ key = "987654343:1", text = "Line step" })
        held.ctrl = true
        line.refresh(line)
        t:eq(line.text, "Set its quest line as my custom route (clears it first)", "Ctrl held")
        t:ok(pcall(line.func), "a Ctrl+click runs")
        t:ok(#ns.db.nav.focus == 1 and ns.db.nav.focus[1].quest == 987654343, "cleared first: only that line")
    end)
end)

ns:Register("test", "click: the step card's link reads and does Add or Set as my custom route", function(t)
    if InCombatLockdown() then return end
    local N = ns.nav
    local held = { ctrl = false }
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function()
        local g = goal("test:ca-card1", "Card one")
        local ok = pcall(N.ShowStop, N, g, UIParent)
        local card = _G.FlowStopCard
        local link = card and card.links and card.links.first
        t:ok(ok and link ~= nil, "the card opens")
        if not link then return end
        t:eq(link.text:GetText(), N.CUSTOM_ADD, "Ctrl up: Add to my custom route")
        held.ctrl = true
        N.CtrlChanged()
        t:eq(link.text:GetText(), N.CUSTOM_SET, "Ctrl down while it's open: Set as my custom route")
        held.ctrl = false
        N.CtrlChanged()
        t:ok(pcall(link:GetScript("OnClick"), link), "a click runs")
        t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-card1"], "added beside what was there")
        t:ok(not card:IsShown(), "and the card closes")
        g = goal("test:ca-card2", "Card two")
        pcall(N.ShowStop, N, g, UIParent)
        held.ctrl = true
        N.CtrlChanged()
        t:ok(pcall(link:GetScript("OnClick"), link), "a Ctrl+click runs")
        t:ok(keysOf()["test:ca-card2"] and count(keysOf()) == 1, "Ctrl+click: cleared first, just this")
        card:Hide()
    end)
end)

ns:Register("test", "click: Flow Improvements' link adds, or with Ctrl sets, your custom route", function(t)
    local N, Adv = ns.nav, ns.advisor
    if not (Adv and Adv.Open and Adv.FindGoal) then t:ok(false, "Flow Improvements loaded") return end
    local held = { ctrl = false }
    local g = goal("test:ca-adv", "An advised step")
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function()
        with(Adv, "FindGoal", function(key) return key == g.key and g or nil end, function()
        with(N, "OpenStop", function() end, function()
            local item = { text = "Do the thing", goalKey = g.key }
            local tip = Adv.LinkTip("goal", "x", g.text, Adv.LinkState(g), N.CtrlHeld())
            t:eq(tip[1], N.CUSTOM_ADD, "its tooltip: Add to my custom route")
            t:ok(pcall(Adv.Open, item), "a click runs")
            t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-adv"], "added beside what was there")
            held.ctrl = true
            t:eq(Adv.LinkTip("goal", "x", g.text, Adv.LinkState(g), N.CtrlHeld())[1], N.CUSTOM_SET, "Ctrl held: Set as my custom route")
            t:ok(pcall(Adv.Open, item), "a Ctrl+click runs")
            t:ok(keysOf()["test:ca-adv"] and count(keysOf()) == 1, "cleared first: just this")
        end) end)
    end)
end)

ns:Register("test", "click: a dungeon's menu adds, or with Ctrl sets, your custom route", function(t)
    local F, D = ns.focus, ns.dungeons
    local run = D and D.Available and D:Available() and D:Runs() and D:Runs()[1]
    if not (run and D.RunItems) then t:ok(true, "(no dungeon run worked out: the menu itself isn't checked)") return end
    local held = { ctrl = false }
    local added
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function()
        with(F, "AddDungeon", function(r) added = r; table.insert(ns.db.nav.focus, { key = "test:ca-dungeon", title = "run" }); return "run" end, function()
        with(F, "HasDungeon", function() return false end, function()
            local okI, items = pcall(D.RunItems, run)
            local it
            for _, x in ipairs(okI and items or {}) do if x.custom then it = x end end
            t:ok(it ~= nil and it.text == D.ADD_TEXT, "Ctrl up: " .. tostring(it and it.text))
            if not it then return end
            t:ok(pcall(it.func), "a click runs")
            t:ok(added == run and keysOf()["test:ca-a"] and keysOf()["test:ca-dungeon"], "the run added beside what was there")
            held.ctrl = true
            it.refresh(it)
            t:eq(it.text, "Set this dungeon as my custom route (clears it first)", "Ctrl held")
            added = nil
            t:ok(pcall(it.func), "a Ctrl+click runs")
            t:ok(added == run and keysOf()["test:ca-dungeon"] and count(keysOf()) == 1, "cleared first: just the run")
        end) end)
    end)
end)

ns:Register("test", "click: Flow Quest Line's button adds, or with Ctrl sets, what's left", function(t)
    if InCombatLockdown() then return end
    local N, QL = ns.nav, ns.questLine
    local held = { ctrl = false }
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function()
        local ok, f = pcall(QL.Show, QL, 987654344, "test:ca-line")
        t:ok(ok and f and f.add, "Flow Quest Line opens" .. (ok and "" or (": " .. tostring(f))))
        if not (ok and f and f.add) then return end
        t:eq(f.add:GetText(), "Add what's left to my custom route", "Ctrl up")
        held.ctrl = true
        N.CtrlChanged()
        t:eq(f.add:GetText(), "Set what's left as my custom route (clears it first)", "Ctrl down while it's open")
        held.ctrl = false
        N.CtrlChanged()
        t:ok(pcall(f.add:GetScript("OnClick"), f.add), "a click runs")
        t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-line"], "added beside what was there")
        ns.db.nav.focus = { { key = "test:ca-a", title = "A" } }
        held.ctrl = true
        t:ok(pcall(f.add:GetScript("OnClick"), f.add), "a Ctrl+click runs")
        t:ok(keysOf()["test:ca-line"] and count(keysOf()) == 1, "cleared first: just what's left")
        QL:Hide()
    end)
end)

ns:Register("test", "click: Ctrl+click on the Flow Router's ^ on a custom route clears it down to the step", function(t)
    local N = ns.nav
    local held = { ctrl = true }
    choices("custom", { { key = "test:ca-a", title = "A" }, { key = "test:ca-b", title = "B" } }, nil, held, function()
        t:eq(N:PutFirst("test:ca-up", N.CtrlHeld(), "Up"), "custom", "Ctrl+click: set as my custom route")
        t:ok(keysOf()["test:ca-up"] and count(keysOf()) == 1, "the two lines there went first")
        t:eq(N.selection and N.selection.first, "test:ca-up", "and the step is first")
        held.ctrl = false
        t:eq(N:PutFirst("test:ca-a", N.CtrlHeld(), "A"), "first", "a plain click only puts a step first")
        t:eq(count(keysOf()), 1, "the custom route as it was")
    end)
end)
