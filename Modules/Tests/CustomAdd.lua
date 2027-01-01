-- Self-tests for "Do this first", "Add to my custom route" and, with Ctrl held, "Only this quest" (26.51.18, 26.53.214: Nav.lua
-- N.CustomAdd / N.CustomAddLabel). Same harness as Modules/Tests.lua (ns:Register("test", ...)); everything they touch is put back.
--
-- "If you don't have any custom route, then that menu option should say do this first. ... If the user already has a custom
-- route, then add to my custom route makes sense. We don't want to clear it."
-- Each place is clicked as the game would, once with Ctrl up and once held: Flow's own N.CtrlHeld is stood in
-- for, never the game's IsControlKeyDown (Hands.lua says nothing is held in a test, whatever you hold).

local _, ns = ...

local with = ns.tests.With
local function goal(key, text) return { key = key, text = text or key, points = { { cont = 0, wx = 100, wy = 0 } } } end

-- Runs fn(ctrl) with the route's choices as given (order, custom route lines, a step put first), Ctrl held as
-- `held.ctrl` says (fn can change it), no chat, no gathering and no crossings; then puts every choice back.
local function choices(order, lines, first, held, fn)
    local N, F = ns.nav, ns.focus
    local nav = ns.db.nav
    local was = { sel = N.selection, key = nav.selectedKey, sorter = nav.sorter, base = nav.baseSorter, focus = nav.focus,
                  log = nav.focusLog, dirty = N.planDirty, idle = F.idle, stuck = F.stuck, empty = F.empty,
                  before = ns.picks.before, back = N.keepBack, pending = ns.routeSettle.pending, frozen = ns.routeSettle.frozen }
    ns.picks.before, N.keepBack = nil, nil
    N.selection = first and { first = first } or nil
    nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = first, order, order ~= "custom" and order or "distance", lines or {}
    local ok, err = pcall(with, N, "CtrlHeld", function() return held.ctrl == true end, function()
        with(N, "RequestCollect", function() end, function()
        with(ns.crossings or {}, "CanLead", function() return false end, function()
        with(ns, "Print", function() end, function()
        with(ns, "Log", function() end, function() ns.tests.Only(fn) end) end) end) end) end)
    N.selection, nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = was.sel, was.key, was.sorter, was.base, was.focus
    nav.focusLog, N.planDirty, F.idle, F.stuck, F.empty = was.log, was.dirty, was.idle, was.stuck, was.empty
    ns.picks.before, N.keepBack, ns.routeSettle.pending, ns.routeSettle.frozen = was.before, was.back, was.pending, was.frozen
    pcall(F.UpdateBar)
    if ns.theme and ns.theme.UpdateRoute then pcall(ns.theme.UpdateRoute, ns.theme) end
    if not ok then error(err, 0) end
end
local function keysOf() return ns.focus.LineKeys() end
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

ns:Register("test", "custom route: one set of words for every add entry, Ctrl or not", function(t)
    local N = ns.nav
    local F = ns.focus
    local function said(ctrl)
        local out = {}
        for i, kind in ipairs({ "quest", "line", "dungeon", "step" }) do out[i] = N.CustomAddLabel(ctrl, kind) end
        return table.concat(out, " | ")
    end
    local state
    with(F, "State", function() return state end, function()
        t:eq(said(false), "Do this first | Do its quest line first | Do this dungeon first | Do this first", "no custom route")
        local tip = N.CustomAddTip("It goes on.")
        t:ok(tip:find("^It goes on%. Click: it goes to the top") and tip:find("With Ctrl: only this.", 1, true), "what was says it stays: " .. tip)
        for _, s in ipairs({ "first", "lines" }) do
            state = s
            t:eq(said(false), "Add to my custom route | Add its quest line to my custom route | Add this dungeon to my custom route | Add to my custom route", "one on")
            t:eq(said(true), "Only this quest | Only its quest line | Only this dungeon | Only go here", "Ctrl held: the same either way")
        end
        t:eq(N.CustomAddTip(nil, true), N.CLICK_BESIDE .. " " .. N.CTRL_ONLY, "one that joins without going first says that")
        tip = N.CustomAddTip("It goes on.", nil, true)
        t:ok(tip:find("whole route", 1, true) and tip:find("x back", 1, true) and not tip:find("With Ctrl", 1, true), "Ctrl held: what waits, and how it's back: " .. tip)
        t:eq(ns.questLine.AddLabel(true), "Only this quest line", "Flow Quest Line's, with Ctrl")
    end)
    t:eq(N.CustomAddLabel(true), ns.onlyQuest.WORDS, "the same words as the entry that does it without Ctrl")
    t:eq(N.CustomAddLabel(true, "step"), ns.onlyQuest.HERE, "and a step's")
    t:eq(N.AddKind({ key = "987654347:1" }) .. N.AddKind({ key = "train:Cooking" }), "queststep", "a quest's step, and a trainer")
end)

ns:Register("test", "custom route: a click keeps what's on the route, with Ctrl it waits behind the one thing", function(t)
    local N, F, X = ns.nav, ns.focus, ns.xpValue
    local held = { ctrl = false }
    -- (26.52.101) From Shortest: at the top, and nothing leaves the route.
    for _, order in ipairs({ "distance" }) do
        choices(order, nil, nil, held, function()
            t:eq(N.CustomAdd(false, function() return F.AddKey("test:ca-a", "A") end, "test"), "A", order .. ": a click adds it")
            t:ok(F.State() == "first" and X:Mode() == "custom", "a Custom route, with the rest on it")
            t:ok(count(keysOf()) == 0 and N.selection and N.selection.first == "test:ca-a", "at the top, no line that cuts the others")
            t:ok(not N.addFirst and not N.addingCustom, "the click leaves nothing behind")
            N.CustomAdd(true, function() return F.AddKey("test:ca-b", "B") end, "test")
            t:ok(F.State() == "lines" and keysOf()["test:ca-b"] and count(keysOf()) == 1, "Ctrl+click: only this")
        end)
    end
    -- A custom route of one step, another put first.
    choices("custom", { { key = "test:ca-a", title = "A" } }, "test:ca-a", held, function()
        N.CustomAdd(false, function() return F.AddKey("test:ca-b", "B") end, "test")
        t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-b"] and count(keysOf()) == 2, "a click: added beside what's there")
        t:eq(N.selection and N.selection.first, "test:ca-a", "and the step put first stays")
        N.CustomAdd(true, function() return F.AddKey("test:ca-c", "C") end, "test")
        t:ok(keysOf()["test:ca-c"] and count(keysOf()) == 1, "Ctrl+click: only this")
        t:eq(ns.db.nav.sorter, "custom", "still a custom route")
        t:eq(N.selection, nil, "the step put first waits too")
        F.ClearClick()
        t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-b"] and count(keysOf()) == 2 and N.selection.first == "test:ca-a", "x back: both lines, and the step that was first")
        t:eq(N.CustomAdd(false, nil), nil, "nothing to add: nothing done")
    end)
end)

-- A step's right-click menu, as the Flow Router opens it (the map's pins and areas and the Flow Tracker build the
-- same entry: N.CustomStepItem).
ns:Register("test", "click: a step's menu says Add to my custom route, or Only go here with Ctrl, and does it", function(t)
    if InCombatLockdown() then return end
    local N, F, Menu, M = ns.nav, ns.focus, ns.menu, ns.mapOverlay
    local held = { ctrl = false }
    local g = goal("test:ca-step", "A Test Step")
    local function menuEntry()
        for _, it in ipairs(Menu.items or {}) do if it.customAdd then return it end end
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
        t:ok(it ~= nil and it.text == "Add to my custom route", "Ctrl up: Add to my custom route")
        t:ok(it and it.tip and it.tip:find(N.CTRL_ONLY, 1, true), "its tooltip names both")
        held.ctrl = true
        t:ok(Menu.CtrlChanged(), "Ctrl down with the menu open: it's drawn again")
        t:eq(it and it.text, "Only go here", "and reads Only go here")
        held.ctrl = false
        Menu.CtrlChanged()
        t:eq(it and it.text, "Add to my custom route", "Ctrl up again: Add")
        t:ok(it and pcall(Menu.Click, it), "a click runs")
        t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-step"], "added beside what was there")
        t:eq(N.selection and N.selection.first, "test:ca-step", "and it goes first")
        it = openMenu()
        held.ctrl = true
        Menu.CtrlChanged()
        t:ok(it and pcall(Menu.Click, it), "a Ctrl+click runs")
        t:ok(keysOf()["test:ca-step"] and count(keysOf()) == 1, "Ctrl+click: your custom route is just this step")
        t:ok(ns.onlyQuest.IsStep("test:ca-step") and #ns.onlyQuest.State().lines == 2, "and the two lines wait behind it")
        Menu:Close()
    end)
    -- Its quest line (Focus.lua F.AddLineItem): the same words, with what it adds.
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function() with(F, "HasLine", function() return true end, function()
        held.ctrl = false
        local line = F.AddLineItem({ key = "987654342:1", text = "Line step" })
        t:ok(line and line.text == "Add its quest line to my custom route", "its quest line: " .. tostring(line and line.text))
        t:ok(line and pcall(line.func), "a click runs")
        t:eq(#ns.db.nav.focus, 2, "added beside what was there")
        line = F.AddLineItem({ key = "987654343:1", text = "Line step" })
        held.ctrl = true
        line.refresh(line)
        t:eq(line.text, "Only its quest line", "Ctrl held")
        t:ok(pcall(line.func), "a Ctrl+click runs")
        t:ok(#ns.db.nav.focus == 1 and ns.db.nav.focus[1].quest == 987654343 and not ns.db.nav.focus[1].alone, "only that line")
    end)
        t:eq(F.AddLineItem({ key = "987654344:1", text = "x" }), nil, "a quest with nothing before or after it has no entry for its line")
    end)
end)

ns:Register("test", "click: the step card's link reads and does Add to my custom route, or Only go here", function(t)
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
        t:eq(link.text:GetText(), "Add to my custom route", "Ctrl up: Add to my custom route")
        held.ctrl = true
        N.CtrlChanged()
        t:eq(link.text:GetText(), "Only go here", "Ctrl down while it's open: Only go here")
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
        t:ok(keysOf()["test:ca-card2"] and count(keysOf()) == 1, "Ctrl+click: just this")
        card:Hide()
    end)
end)

ns:Register("test", "click: Flow Improvements' link adds to your custom route, or with Ctrl is all of it", function(t)
    local N, Adv = ns.nav, ns.advisor
    if not (Adv and Adv.Open and Adv.FindGoal) then t:ok(false, "Flow Improvements loaded") return end
    local held = { ctrl = false }
    local g = goal("test:ca-adv", "An advised step")
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function()
        with(Adv, "FindGoal", function(key) return key == g.key and g or nil end, function()
        with(N, "OpenStop", function() end, function()
            local item = { text = "Do the thing", goalKey = g.key }
            local tip = Adv.LinkTip("goal", "x", g.text, Adv.LinkState(g), N.CtrlHeld())
            t:eq(tip[1], "Add to my custom route", "its tooltip: Add to my custom route")
            t:ok(pcall(Adv.Open, item), "a click runs")
            t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-adv"], "added beside what was there")
            held.ctrl = true
            t:eq(Adv.LinkTip("goal", "x", g.text, Adv.LinkState(g), N.CtrlHeld(), N.AddKind(g))[1], "Only go here", "Ctrl held: Only go here")
            t:ok(pcall(Adv.Open, item), "a Ctrl+click runs")
            t:ok(keysOf()["test:ca-adv"] and count(keysOf()) == 1, "just this")
        end) end)
    end)
end)

ns:Register("test", "click: a dungeon's menu adds it to your custom route, or with Ctrl it's all of it", function(t)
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
            t:ok(it ~= nil and it.text == "Add this dungeon to my custom route", "Ctrl up: " .. tostring(it and it.text))
            if not it then return end
            t:ok(pcall(it.func), "a click runs")
            t:ok(added == run and keysOf()["test:ca-a"] and keysOf()["test:ca-dungeon"], "the run added beside what was there")
            held.ctrl = true
            it.refresh(it)
            t:eq(it.text, "Only this dungeon", "Ctrl held")
            added = nil
            t:ok(pcall(it.func), "a Ctrl+click runs")
            t:ok(added == run and keysOf()["test:ca-dungeon"] and count(keysOf()) == 1, "just the run")
            D:SetLong(run.dungeon, false)
        end) end)
    end)
end)

ns:Register("test", "click: Flow Quest Line's button adds the quest line, or with Ctrl it's all of your route", function(t)
    if InCombatLockdown() then return end
    local N, QL = ns.nav, ns.questLine
    local held = { ctrl = false }
    choices("custom", { { key = "test:ca-a", title = "A" } }, nil, held, function()
        local ok, f = pcall(QL.Show, QL, 987654344, "test:ca-line")
        t:ok(ok and f and f.add, "Flow Quest Line opens" .. (ok and "" or (": " .. tostring(f))))
        if not (ok and f and f.add) then return end
        t:eq(f.add:GetText(), "Add this quest line to my custom route", "Ctrl up")
        held.ctrl = true
        N.CtrlChanged()
        t:eq(f.add:GetText(), "Only this quest line", "Ctrl down while it's open")
        held.ctrl = false
        N.CtrlChanged()
        t:ok(pcall(f.add:GetScript("OnClick"), f.add), "a click runs")
        t:ok(keysOf()["test:ca-a"] and keysOf()["test:ca-line"], "added beside what was there")
        ns.db.nav.focus = { { key = "test:ca-a", title = "A" } }
        held.ctrl = true
        t:ok(pcall(f.add:GetScript("OnClick"), f.add), "a Ctrl+click runs")
        t:ok(keysOf()["test:ca-line"] and count(keysOf()) == 1, "just that line")
        QL:Hide()
    end)
end)

-- (26.52.101) The same places clicked while the route is Shortest: "Clicking on the chevron, I think it's the same exact action."
ns:Register("test", "click: every Do this first puts it at the top of Shortest and leaves the rest", function(t)
    if InCombatLockdown() then return end
    local N, F, X, Adv, QL, D, PK = ns.nav, ns.focus, ns.xpValue, ns.advisor, ns.questLine, ns.dungeons, ns.picks
    local held = { ctrl = false }
    local g = goal("test:ca-any", "Any step")
    local function at(where, entry)
        t:ok(F.State() == "first" and X:Mode() == "custom" and #ns.db.nav.focus == 0, where .. ": Custom route, nothing else cut")
        t:eq(PK.Has(entry), 1, where .. ": it's at the top")
    end
    choices("distance", nil, nil, held, function()
        t:eq(N:PutFirst(g.key, false, g.text), "first", "the ^")
        at("the ^", { key = g.key })
    end)
    choices("distance", nil, nil, held, function()
        local it = N.CustomStepItem(g)
        t:ok(it.text == "Do this first" and pcall(it.func), "a step's menu, clicked")
        at("a step's menu", { key = g.key })
    end)
    choices("distance", nil, nil, held, function()
        pcall(N.ShowStop, N, g, UIParent)
        local card = _G.FlowStopCard
        local link = card and card.links and card.links.first
        t:ok(link and pcall(link:GetScript("OnClick"), link), "the step card's link, clicked")
        at("the step card", { key = g.key })
        if card then card:Hide() end
    end)
    choices("distance", nil, nil, held, function()
        with(Adv, "FindGoal", function(key) return key == g.key and g or nil end, function()
        with(N, "OpenStop", function() end, function()
            t:ok(pcall(Adv.Open, { text = "Do the thing", goalKey = g.key }), "Flow Improvements' link, clicked")
        end) end)
        at("Flow Improvements", { key = g.key })
    end)
    choices("distance", nil, nil, held, function() with(F, "HasLine", function() return true end, function()
        local line = F.AddLineItem({ key = "987654345:1", text = "Line step" })
        t:eq(line and line.text, "Do its quest line first", "its quest line")
        t:ok(line and pcall(line.func), "clicked")
        at("a quest line", { quest = 987654345 })
        held.ctrl = true
        line.refresh(line)
        t:ok(pcall(line.func), "with Ctrl")
        t:ok(F.State() == "lines" and #ns.db.nav.focus == 1 and not PK.Any(), "Ctrl: the line is all of it")
        held.ctrl = false
    end) end)
    choices("distance", nil, nil, held, function()
        local ok, f = pcall(QL.Show, QL, 987654346, "987654346:1")
        t:ok(ok and f and pcall(f.add:GetScript("OnClick"), f.add), "Flow Quest Line's button, clicked")
        at("Flow Quest Line", { quest = 987654346 })
        QL:Hide()
    end)
    choices("distance", nil, nil, held, function()
        local on = {}
        with(D, "IsPrepared", function(_, key) return on[key] == true end, function()
        with(D, "Prepare", function(_, key) on[key] = true end, function()
        with(D, "Unprepare", function(_, key) on[key] = nil end, function()
            N.CustomAdd(false, function() return F.AddDungeon({ key = "test:ca-run", name = "Test Halls" }) end, "Test Halls")
            at("a dungeon run", { dungeon = "test:ca-run" })
            t:ok(on["test:ca-run"] and F.HasDungeon("test:ca-run"), "the run is on, and its menu says it's in your custom route")
            t:ok(F.RemoveDungeon("test:ca-run") and not on["test:ca-run"] and F.State() == nil, "taken out: off again, as before the click")
            on["test:ca-run"] = true
            N.CustomAdd(false, function() return F.AddDungeon({ key = "test:ca-run", name = "Test Halls" }) end, "Test Halls")
            F.ClearClick()
            t:ok(on["test:ca-run"] and F.State() == nil, "one that was on your route already stays on it when that's undone")
        end) end) end)
    end)
end)

ns:Register("test", "click: the bar's menu for what you put first takes one off the top or clears it", function(t)
    local N, F, PK = ns.nav, ns.focus, ns.picks
    choices("distance", nil, nil, { ctrl = false }, function()
        N:PutFirst("test:ca-a", false, "A"); N:PutFirst("test:ca-b", false, "B")
        local items = F.FirstItems()
        t:ok(items[2].text == "Take off the top: B" and items[3].text == "Take off the top: A", "in their order")
        t:ok(items[#items].text:find("back to Shortest", 1, true) ~= nil, "and the way back named: " .. items[#items].text)
        t:ok(pcall(items[2].func) and #PK.List() == 1 and N.selection.first == "test:ca-a", "B taken off: A leads")
        t:ok(pcall(items[#items].func) and F.State() == nil and ns.xpValue:Mode() == "distance", "cleared: Shortest")
        local clear
        N:PutFirst("test:ca-a", false, "A")
        for _, it in ipairs(ns.menu:RouteItemsRaw()) do if tostring(it.text):find("Clear your custom route", 1, true) then clear = it end end
        t:ok(clear and pcall(clear.func) and F.State() == nil, "the Flow menu's Clear your custom route does the same")
    end)
end)

ns:Register("test", "click: Ctrl+click on the Flow Router's ^ on a custom route leaves only the step, and the rest waits", function(t)
    local N = ns.nav
    local held = { ctrl = true }
    choices("custom", { { key = "test:ca-a", title = "A" }, { key = "test:ca-b", title = "B" } }, nil, held, function()
        t:eq(N:PutFirst("test:ca-up", N.CtrlHeld(), "Up"), "lines", "Ctrl+click: a custom route")
        t:ok(keysOf()["test:ca-up"] and count(keysOf()) == 1, "of only that step")
        held.ctrl = false
        t:eq(N:PutFirst("test:ca-a", N.CtrlHeld(), "A"), "lines", "a plain click then: still a custom route of picked lines")
        t:ok(count(keysOf()) == 2 and N.selection.first == "test:ca-a", "the step joined it, and it's first")
        ns.focus.ClearClick()
        t:ok(count(keysOf()) == 2 and keysOf()["test:ca-b"] and not keysOf()["test:ca-up"], "x back: the two lines there were")
    end)
end)

-- (26.53.91) "You click on buy the recipe, and it has open the step, and then just under it is add to my custom route."
ns:Register("test", "custom route: a step's one link adds it, is only it with Ctrl, or takes off one that's on it", function(t)
    local N, F = ns.nav, ns.focus
    local held = { ctrl = false }
    local g = goal("test:ca-link", "Buy a recipe")
    choices("distance", nil, nil, held, function()
        t:eq(N.CustomLink(g).text, "Do this first", "not on it")
        t:eq(N.CustomLink(g, true).text, "Only go here", "Ctrl held")
        N.CustomLink(g).func()
        t:ok(F.State() == "first" and ns.picks.At(g.key) == 1, "the click puts it first, the rest stays")
        local off = N.CustomLink(g)
        t:eq(off.text, F.OFF, "on it: the link takes it off")
        t:ok(off.tip:find("on your custom route", 1, true) ~= nil, "and says it's on it: " .. off.tip)
        t:eq(N.CustomLink(g, true).text, "Only go here", "with Ctrl still: only that")
        off.func()
        t:eq(ns.picks.At(g.key), nil, "off again")
        held.ctrl = true
        N.CustomLink(g).func()
        t:ok(F.State() == "lines" and keysOf()[g.key] and count(keysOf()) == 1, "Ctrl+click: only this")
        held.ctrl = false
        t:eq(N.CustomLink(g).text, F.OFF, "and then it's on it")
        N.CustomLink(g).func()
        t:ok(count(keysOf()) == 0 and ns.picks.At(g.key) == nil, "a click takes the line off, and it isn't held first either")
    end)
    local stuck = goal("test:ca-wait", "x")
    stuck.blockedBy = "needs Mining"
    t:ok(N.CustomLink(stuck, false).disabled, "one that waits can't be added")
end)

-- "Make Goblin Deviled Clams": the clams are in the bank, the spices at a vendor.
ns:Register("test", "custom route: a step you pick brings what it waits for, and that goes first", function(t)
    local N, F, PK = ns.nav, ns.focus, ns.picks
    local function step(key, deps, kind) return { key = key, text = key, deps = deps, kind = kind, provider = "professions", points = { { cont = 0, wx = 100, wy = 0 } } } end
    local CRAFT = step("craft:Cooking:Test Clams", { "bank:test-clams", "buy:test-spices", "gone:test" }, "craft")
    local BANK, BUY = step("bank:test-clams"), step("buy:test-spices", { "test:money" })
    local MONEY, OTHER = step("test:money"), step("buy:test-other")
    local list = { CRAFT, BANK, BUY, MONEY, OTHER }
    local with1 = PK.WithDeps({ [CRAFT.key] = 1 }, list)
    t:ok(with1[CRAFT.key] and with1[BANK.key] and with1[BUY.key] and with1[MONEY.key], "it, what it waits for, and what that waits for")
    t:ok(not with1[OTHER.key] and with1["gone:test"] == nil, "nothing else, and not what's done")
    local only = { [OTHER.key] = 1 }
    t:ok(PK.WithDeps(only, list) == only and PK.WithDeps(nil, list) == nil, "nothing to wait for: as it was")
    local soft = step("test:soft", { BANK.key })
    soft.softDeps = { [BANK.key] = true }
    t:eq(PK.WaitedFor({ soft, BANK }, function() return true end), nil, "one that only orders isn't brought")
    local a, b = step("test:a", { "test:b" }), step("test:b", { "test:a" })
    t:ok(PK.WaitedFor({ a, b }, function(g) return g == a end)["test:b"], "two that wait for each other end")
    choices("custom", { { key = CRAFT.key, title = "Clams" } }, nil, { ctrl = false }, function()
        with(F, "Errand", function() return false end, function()
        with(F, "AnyHere", function() return true end, function()
            local has = {}
            for _, g in ipairs(F.Filter(list, true)) do has[g.key] = true end
            t:ok(has[CRAFT.key] and has[BANK.key] and has[BUY.key] and not has[OTHER.key], "set as the custom route: the bank and the spices are on it")
        end) end)
        local keep = N.PickedKeep(list)
        t:ok(keep(CRAFT) and keep(BANK) and keep(BUY) and not keep(OTHER), "and on the route itself, not beside it with the other profession steps")
    end)
    -- The planner's part: asked to go first, what it waits for leads.
    local stops = {}
    for _, g in ipairs(list) do stops[#stops + 1] = { key = g.key, goal = g } end
    local via = ns.planner.ReadyDep(CRAFT.key, stops)
    t:ok(via == BANK.key or via == MONEY.key, "the arrow leads to a thing to fetch first: " .. tostring(via))
end)
