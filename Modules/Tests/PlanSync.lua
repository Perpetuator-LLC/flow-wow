-- Self-tests for the one list behind Flow Planner and every other place that changes your route (26.53.265: Nav/Picks.lua,
-- Nav/FlowPlan.lua, Nav/PlanMoves.lua, Nav/PlanView.lua). Same harness as Modules/Tests.lua.
--
-- "They're all just reading from the same source. It's just a different way to view and add things."

local _, ns = ...

local with = ns.tests.With
local V, PL, PM, PK, FP, N, F, RM = ns.planView, ns.planList, ns.planMoves, ns.picks, ns.flowPlan, ns.nav, ns.focus, ns.routeMode
local case, up = PL._case, PK._case
local A, B, C = "test:ps-a", "test:ps-b", "test:ps-c"

-- fn(steps) with three steps on a line, 100, 300 and 600 yards off, in this order of the route, nothing of yours in it.
local function with3(order, lines, fn)
    up.choices(order, lines, false, function()
        with(ns.db.nav, "hidden", {}, function() with(PM, "done", {}, function() with(PM, "ahead", nil, function()
            local steps = { up.goal(A, 100, "A"), up.goal(B, 300, "B"), up.goal(C, 600, "C") }
            N._Goals(steps)
            with(N, "allSteps", steps, function() fn(steps) end)
        end) end) end)
    end)
end
local function order() return (up.route():gsub("test:ps%-", "")) end
local function blocks(steps)
    local out = {}
    for i, g in ipairs(steps) do out[i] = { steps = { { goal = g, point = g.points[1] } } } end
    return out
end
-- Auto on and leading with these steps as its own, or not. fn(mode)
local function inMode(auto, fn)
    if not auto then return fn() end
    local def = ns:Get("routeMode", "focus")
    with(RM, "On", function() return def, "focus" end, function() with(ns.focusMode, "Lit", function() return true end, fn) end)
end

ns:Register("test", "plan sync: the first change makes it your custom route, in Shortest and in Auto alike, and the way back gives back what you had", function(t)
    for _, auto in ipairs({ false, true }) do
        local name, was = auto and "Auto" or "Shortest", auto and "auto" or "distance"
        with3("distance", nil, function(steps) inMode(auto, function()
            local said = name .. ": "
            t:ok(RM.Order() == was and RM.BackTo() == nil and order() == "a b c", said .. "as it is")
            local ways = {
                ["a move"] = function() PM.Move(blocks(steps), 3, 1) end,
                ["a skip"] = function() PM.Skip({ steps[2] }, "clear", "B") end,
                ["a quest added"] = function() FP.SetQuest(900001, true, "A test") end,
                ["the ^"] = function() N:PutFirst(C, false, "C") end,
            }
            for what, change in pairs(ways) do
                change()
                t:ok(RM.Order() == "custom" and F.State() == "first" and PK.Any(), said .. what .. ": Custom route is lit")
                t:ok(auto and RM.Lead() == nil or not auto, said .. what .. ": and only that names the route")
                t:eq(V.BackText(), "Back to " .. name, said .. what .. ": the way back by name")
                PM.Usual()
                t:ok(RM.Order() == was and not PK.Any() and order() == "a b c" and next(ns.db.nav.hidden) == nil, said .. what .. ", undone: what you had")
            end
            PM.Move(blocks(steps), 3, 1)
            RM.Choose(was)
            t:ok(RM.Order() == was and not PK.Any(), said .. "choosing it among the three orders is the same way back")
        end) end)
    end
end)

ns:Register("test", "plan sync: on a custom route of picked lines a quest joins them, a skip is a plain skip, and the way back is the usual route", function(t)
    with3("custom", { { key = A, title = "A" } }, function(steps)
        t:eq(F.State(), "lines", "a custom route")
        FP.SetQuest(900001, true, "A test")
        t:ok(#F.Lines() == 2 and F.Lines()[2].quest == 900001 and F.Lines()[2].alone and not PK.Any(), "added: a line of it, in no second list")
        PM.Skip({ steps[2] }, "clear", "B")
        t:ok(ns.db.nav.hidden[B] == true and not PK.Any(), "skipped as anywhere")
        PM.Undo()
        t:eq(ns.db.nav.hidden[B], nil, "and undone")
        FP.SetQuest(900001, false, "A test")
        t:eq(#F.Lines(), 1, "taken out")
        PM.Usual()
        t:ok(F.State() == nil and RM.Order() == "distance", "back to your usual route")
        PM.Undo()
        t:ok(F.State() == "lines" and #F.Lines() == 1, "and that undone")
    end)
end)

ns:Register("test", "plan sync: what's added has no place of its own: where the planner puts it, after an order of yours; what leads stays first", function(t)
    with3("distance", nil, function(steps)
        PK.Add({ key = C, title = "C" })
        t:ok(order() == "a b c" and PK.Led() == nil and N.selection.first == nil, "added alone: nothing is put first")
        t:eq(PK.Choice(), "+" .. C, "it's yours all the same")
        PM.Move(blocks(steps), 2, 1)
        t:ok(order() == "b a c" and PK.List()[3].free, "an order of yours goes before it")
        N.addFree = true
        t:eq(PK.Lead({ key = C, title = "C" }), nil, "added twice: once")
        N.addFree = nil
        PK.Lead({ key = C, title = "C" })
        t:ok(order() == "c b a" and #PK.List() == 3, "put first after all: one entry still")
        t:ok(next(FP.Asked(steps) or {}) == nil, "and it isn't one only added any more")
    end)
    local a, b, off = { key = "a" }, { key = "b", free = true }, { skip = "c" }
    local s = PK.Sorted({ off, b, a })
    t:ok(s[1] == a and #s == 3, "what leads comes first in the list")
    s = PK.With({ a, b, off }, { key = "n" }, 1)
    t:ok(#s == 3 and s[1].key == "n" and s[2] == b and s[3] == off, "the cut is for what leads: nothing added or taken off is lost by a ^")
    t:ok(PK.Same(a, { key = "a", free = true }) and not PK.Same({ skip = "a" }, a), "the same thing once, a skip is another")
end)

ns:Register("test", "plan sync: a skip made in Flow Planner is part of the custom route: back with it, or by hand anywhere, and not taken for another", function(t)
    with3("distance", nil, function(steps)
        local hidden = ns.db.nav.hidden
        hidden[A] = 5
        PM.Skip({ steps[1] }, "clear", "A")
        t:ok(hidden[A] == true and PK.Choice() == "off " .. A, "taken off")
        PM.Skip({ steps[2] }, "level", "B")
        PK.Undo("a test")
        t:ok(hidden[A] == 5 and hidden[B] == nil, "undone: each as it was before, a skip for a while too")
        hidden[A] = nil
        PM.Skip({ steps[1] }, "clear", "A")
        N:Unhide(A)
        t:ok(not PK.Any() and F.State() == nil and hidden[A] == nil, "brought back from the Flow menu: nothing of yours is left, so it's the usual route")
        PM.Skip({ steps[1] }, "clear", "A")
        t:eq(PK.There(PK.List()[1]), "waits", "it stays while the step is skipped")
        hidden[A] = { level = 99 }
        PK.Undo("a test")
        t:eq(hidden[A].level, 99, "skipped another way since: that one stays")
        PM.Skip({ steps[2] }, "time", "B")
        hidden[B] = nil
        t:eq(PK.There(PK.List()[1]), "gone", "its time is up: the entry goes")
        PK.Undo("a test")
        PM.Move(blocks(steps), 2, 1)
        PM.Skip({ steps[2] }, "clear", "B")
        t:ok(PK.Has({ skip = B }) and not PK.Has({ key = B }), "a step you had moved isn't first and taken off at once")
        PM.Undo()
        t:ok(PK.Has({ key = B }) == 1 and hidden[B] == nil, "undone: moved, as it was")
    end)
end)

ns:Register("test", "plan sync: a dungeon ticked there is unticked again with the custom route, one that was ticked before stays", function(t)
    local D, on = ns.dungeons, {}
    with3("distance", nil, function()
        with(D, "IsPrepared", function(_, key) return on[key] == true end, function() with(D, "Prepare", function(_, key) on[key] = true end, function()
        with(D, "Unprepare", function(_, key) on[key] = nil end, function() with(D, "TicksChanged", function() end, function()
            FP.SetRun("990:a", true, "Test Keep")
            t:ok(on["990:a"] and PK.Has({ dungeon = "990:a" }) and F.HasDungeon("990:a"), "on your route, and its own menu says so")
            PM.Usual()
            t:ok(not on["990:a"] and not PK.Any(), "back: unticked")
            PM.Undo()
            t:ok(on["990:a"] and PK.Any(), "undone: ticked")
            D:Unprepare("990:a")
            t:eq(PK.There(PK.List()[1]), "gone", "unticked in the Flow Router: out of the list too")
            PK.Undo("a test")
            on["990:a"] = true
            FP.SetRun("990:a", false, "Test Keep")
            t:ok(not on["990:a"] and not PK.Any(), "one ticked before is only unticked")
            PM.Undo()
            t:ok(on["990:a"] and not PK.Any(), "and ticked again")
        end) end) end) end)
    end)
end)

ns:Register("test", "plan sync: quests added in Flow Planner before 26.53.265 are on your route still, wherever they belong", function(t)
    with3("distance", nil, function()
        PK.Set({ { key = A, title = "A" } })
        FP.CarryQuests({ [900002] = "Two", [900001] = "One" }, ns.db.nav)
        t:eq(PK.Choice(), A .. ">+900001>+900002", "after what you had put first, none twice")
        FP.CarryQuests({ [900001] = "One" }, ns.db.nav)
        t:ok(#PK.List() == 3 and FP.Wants(900001) and PK.List()[2].title == "One", "once, by name")
        local kept = PK.Load({ picks = PK.Read(PK.List()), selectedKey = ns.db.nav.selectedKey })
        t:ok(kept and #kept.queue == 3 and kept.queue[3].free and kept.first == A, "and kept over a reload")
        PK.Set(FP.WithQuests({}, { [900001] = "One" }))
        kept = PK.Load({ picks = PK.Read(PK.List()), selectedKey = ns.db.nav.selectedKey })
        t:ok(kept and #kept.queue == 1 and kept.first == nil, "with nothing put first too")
    end)
    local nav = { sorter = "custom", focus = { { quest = 900001, title = "One" } } }
    FP.CarryQuests({ [900001] = "One", [900002] = "Two" }, nav)
    t:ok(#nav.focus == 2 and nav.focus[2].quest == 900002 and nav.focus[2].alone, "on a custom route of lines: a line")
    nav = { sorter = "custom", focus = { { quest = 7 } }, only = { pick = { { key = "a" } } } }
    FP.CarryQuests({ [900001] = "One" }, nav)
    t:ok(#nav.focus == 1 and #nav.only.pick == 2 and nav.only.pick[2].free, "behind \"Only this quest\": with what waits")
end)

ns:Register("test", "plan sync: the custom route's words say what you changed, and its menu takes each back", function(t)
    t:eq(PK.ChangedWords("Shortest", { "A" }, 0), "Custom route: Shortest with A added", "one added")
    t:eq(PK.ChangedWords("Auto", { "A", "B", "C" }, 2), "Custom route: Auto with 3 added, 2 steps taken off", "more")
    with3("distance", nil, function(steps)
        PM.Skip({ steps[1] }, "clear", "A")
        PK.Add({ key = C, title = "C" })
        t:eq(F.StateText(), "Custom route: Shortest with C added, 1 step taken off", "both")
        PK.Lead({ key = B, title = "B" })
        t:eq(F.StateText(), "Custom route: B first, then the rest", "what's first says it")
        local items = F.FirstItems()
        local by = {}
        for _, it in ipairs(items) do by[tostring(it.text)] = it end
        t:ok(by["Take off the top: B"] and by["Take out: C"] and by["Bring back: A"], "each has its line")
        for text, it in pairs(by) do if text:find("^Bring back") then it.func() end end
        t:ok(ns.db.nav.hidden[A] == nil and #PK.List() == 2, "brought back")
        by["Take out: C"].func()
        t:ok(#PK.List() == 1 and PK.Led().key == B, "taken out")
    end)
end)

ns:Register("test", "plan sync: with Flow Planner open, or on a custom route, an entry adds; the ^ and a step on the route go first", function(t)
    with3("distance", nil, function(steps)
        local it = N.CustomStepItem(steps[3])
        t:eq(it.text, "Do this first", "no custom route: first")
        with(V, "Open", function() return true end, function()
            t:eq(N.CustomStepItem(up.goal("test:ps-new", 900)).text, "Add to my custom route", "the window open: you're building one")
        end)
        N:PutFirst(A, false, "A")
        it = N.CustomStepItem(up.goal("test:ps-new", 900))
        t:ok(it.text == "Add to my custom route" and it.tip:find("least way round", 1, true), "on one: " .. tostring(it.tip))
        t:ok(pcall(it.func), "clicked")
        t:ok(PK.Led().key == A and PK.Has({ key = "test:ps-new" }) == 2 and PK.List()[2].free, "added, and what was first is first")
        with(N, "plan", { { goal = steps[3] } }, function() t:eq(N.CustomStepItem(steps[3]).text, "Do this first", "one that's on the route can still go first") end)
        N:PutFirst(C, false, "C")
        t:ok(PK.Led().key == C and #PK.List() == 3, "the ^ always does")
    end)
end)

-- Every way a step or a quest comes onto your route or off it, from outside the window, seen in it while it's open.
ns:Register("test", "click: Flow Planner, open, shows at once what's added, put first, skipped and taken out elsewhere", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local route = case.route()
    up.choices("distance", nil, false, function() with(ns.db.nav, "hidden", {}, function()
        PL._with(route, function()
            local f = V.Show()
            local function look() V.Look4New() end
            local function left(has) return FP._rowWith("left", has) end
            t:ok(not f.flows:IsShown() and f.sub:GetText():find("Order: ", 1, true), "opened: nothing of yours, and whose order it is")
            look()
            -- A quest from Flow Quest Log's menu.
            ns.stepMenu.ForQuest(900004, { title = "Four" })
            N.CustomAdd(false, function() return F.AddQuest(900004, "Four") end, "Four")
            look()
            t:ok(left(function(l) return l.quest == 900004 end) ~= nil, "a quest added in Flow Quest Log is listed")
            t:ok(f.flows:IsShown() and f.sub:GetText():find("Custom route", 1, true), "it's your custom route now, said in the window: " .. tostring(f.sub:GetText()))
            local stop
            for _, s in ipairs(PL.Stops(route, case.placeOf)) do for _, x in ipairs(s.steps) do if x.goal.key:find("^900004:") and not stop then stop = s end end end
            local b = FP._rowWith("right", function(l) return l.stop and l.stop.key == stop.key and not l.why end)
            t:ok(b and b.lit:IsShown() and V.glow ~= nil, "its stop is lit")
            t:ok(PL.Now().why[2]:find("^You added it") or PL.Now().why[1]:find("^You added it"), "and says why it's there")
            V.glow = nil
            V.LightPin(nil)
            t:ok(not b.lit:IsShown(), "for a moment only")
            -- The ^ in the Flow Router.
            N:PutFirst("pickup:900002", false, "Two")
            look()
            t:ok(f.sub:GetText():find("Two first", 1, true) ~= nil, "what the ^ puts first: " .. tostring(f.sub:GetText()))
            -- Taken out elsewhere.
            PK.Remove(PK.Has({ quest = 900004 }))
            look()
            t:eq(left(function(l) return l.quest == 900004 end), nil, "taken out elsewhere: gone here")
            PK.Undo("a test")
            look()
            t:ok(not f.flows:IsShown() and f.sub:GetText():find("Order: ", 1, true), "all undone: as it was opened")
            -- Scrolled to, when it's further down.
            V.open, V.offset.right = {}, 0
            with(V, "ROWS", 4, function()
                with(ns.perf, "Later", function() end, function()
                    PK.Tell({ key = route[#route].goal.key })
                    look()
                    V.seen = nil
                    look()
                end)
                t:ok(V.offset.right > 0 and V.glow ~= nil, "one further down is scrolled to")
            end)
            f:Hide()
            t:eq(V.glow, nil, "closed: nothing lit")
            PK.Tell({ key = route[1].goal.key })
            V.Show()
            t:eq(V.glow, nil, "what was added while it was closed is no news")
            f:Hide()
        end)
    end) end)
    if shown then V.Show() end
end)

ns:Register("test", "click: Flow Planner's way back gives the order back, and Undo the custom route", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    up.choices("distance", nil, false, function()
        PL._with(case.route(), function()
            local f = V.Show()
            FP.SetQuest(900004, true, "Four")
            V.Paint()
            t:ok(f.flows:IsShown() and f.flows:GetText() == "Back to Shortest", "its words: " .. tostring(f.flows:GetText()))
            t:ok(pcall(f.flows:GetScript("OnEnter"), f.flows) and f.details:GetText():find("Undo takes this back", 1, true), "pointed at: what goes and what comes back")
            t:ok(pcall(f.flows:GetScript("OnClick"), f.flows), "clicked")
            t:ok(not PK.Any() and not f.flows:IsShown() and RM.Order() == "distance", "Shortest")
            t:ok(pcall(f.undo:GetScript("OnClick"), f.undo) and FP.Wants(900004) and f.flows:IsShown(), "Undo: your custom route")
            f:Hide()
        end)
    end)
    if shown then V.Show() end
end)
