-- Self-tests for the left side of Flow Planner, the route's own ticks (Nav/FlowPlan.lua, 26.53.132), and for what became of the
-- plans of before. Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local FP, V, PM, PL, N = ns.flowPlan, ns.planView, ns.planMoves, ns.planList, ns.nav
local D, F = ns.dungeons, ns.focus

-- The row of the first line that fits, scrolled to when it's further down than the window shows (26.53.146): how long the lists
-- are is the player's own. nil: no such line in the whole list.
local function rowWith(side, has)
    local list = V._Frame().lists[side]
    for i, line in ipairs(list.lines) do
        if has(line) then
            local at = i - V.offset[side]
            if at < 1 or at > V.ROWS then
                V.offset[side] = i - 1
                V.Paint()
                at = i - V.offset[side]
            end
            return list.rows[at]
        end
    end
end
FP._rowWith = rowWith

local RUN = { key = "990:a", dungeon = 990, name = "Test Keep", count = 2, quests = {}, pickups = {}, leadIns = {}, breadcrumbs = {}, lo = 20, hi = 25 }
local EMPTY = { key = "991:b", dungeon = 991, name = "Other Keep", count = 0, empty = true, quests = {}, pickups = {}, leadIns = {}, breadcrumbs = {}, lo = 30, hi = 30 }

-- fn(nav) with your choices as given (custom route lines, or none), no gathering and nothing said; then all of it as it was.
local asked
local function mine(o, fn)
    local nav = ns.db.nav
    local was = { zonesOn = nav.zonesOn, kinds = nav.kinds, kindGroups = nav.kindGroups, run = nav.dungeonRun, focus = nav.focus, sorter = nav.sorter, base = nav.baseSorter,
        first = nav.zonesFirst, plan = ns.db.plan, log = nav.focusLog, go = nav.dungeonGo, pick = N.zonePick, only = nav.dungeonOnly, sel = N.selection, key = nav.selectedKey }
    nav.zonesOn, nav.kinds, nav.dungeonRun = { [990001] = true }, { quests = true, newQuests = true, lowQuests = false }, {}
    nav.focus, nav.zonesFirst, nav.dungeonOnly = o.lines or {}, true, nil
    nav.sorter, nav.baseSorter = o.lines and "custom" or "distance", "distance"
    ns.db.plan = o.plan or {}
    if o.added then ns.picks.Set(FP.WithQuests({}, o.added)) end
    asked = 0
    PL._fresh()
    local function runOf(_, key) return ({ [RUN.key] = RUN, [EMPTY.key] = EMPTY })[key] end
    local ok, err = pcall(with, PM, "done", {}, function() with(PL, "extra", {}, function() with(V, "allDungeons", nil, function()
        with(N, "Ticked", function() asked = asked + 1 end, function() with(N, "RequestCollect", function() asked = asked + 1 end, function() with(ns, "Print", function() end, function()
        with(D, "Run", runOf, function() with(D, "Available", function() return true end, function() with(D, "Runs", function() return { RUN, EMPTY } end, function()
        with(D, "AtLevel", function() return { RUN, EMPTY } end, function() with(ns.quests, "MarkDirty", function() end, function()
        with(ns.quests, "InLog", function(_, id) return id == 1 end, function() with(ns.quests, "IsCompleted", function(_, id) return id == 2 end, function()
        with(N, "zoneSummary", { { zone = 990002, name = "Hills", log = 3 } }, function() with(ns.focusMode, "Leads", function() return false end, function()
            fn(nav)
        end) end) end) end) end) end) end) end) end) end) end) end)
    end) end) end)
    nav.zonesOn, nav.kinds, nav.kindGroups, nav.dungeonRun, nav.focus, nav.sorter, nav.baseSorter = was.zonesOn, was.kinds, was.kindGroups, was.run, was.focus, was.sorter, was.base
    nav.zonesFirst, ns.db.plan, nav.focusLog, nav.dungeonGo, N.zonePick, nav.dungeonOnly = was.first, was.plan, was.log, was.go, was.pick, was.only
    N.selection, nav.selectedKey = was.sel, was.key
    PM.Forget()
    pcall(F.UpdateBar)
    if not ok then error(err, 0) end
end

ns:Register("test", "flow plan: a tick is the route's own choice, at once, and Undo takes each back", function(t)
    mine({}, function(nav)
        FP.SetRun(RUN.key, true, RUN.name)
        t:ok(D:IsPrepared(RUN.key), "the dungeon is one of your runs")
        FP.SetZone(990002, true, "Hills")
        t:ok(nav.zonesOn[990002] and nav.zonesOn[990001], "the zone is one of yours, beside the others")
        FP.SetKind("newQuests", false, "New quests")
        t:eq(N:YourTick("newQuests"), false, "the menu's own tick")
        FP.SetQuest(3, true, "Third")
        t:ok(FP.Wants(3) and not FP.Wants(4), "a quest by name is on the route while it's ticked")
        t:ok(asked >= 4, "the route is gathered at each")
        local n = asked
        FP.SetZone(990002, true, "Hills")
        t:eq(asked, n, "ticked already: nothing happens")
        PM.Undo()
        t:ok(not FP.Wants(3) and N:YourTick("newQuests") == false, "the quest alone")
        PM.Undo()
        t:eq(N:YourTick("newQuests"), true, "the kind")
        PM.Undo()
        t:ok(not nav.zonesOn[990002] and nav.zonesOn[990001], "the zone")
        PM.Undo()
        t:ok(not D:IsPrepared(RUN.key) and PM.CanUndo() == nil, "and the run: as it was")
    end)
end)

ns:Register("test", "flow plan: on a custom route a dungeon joins it, a line can be taken out, and Undo gives it back whole", function(t)
    mine({ lines = { { key = "900001:x", title = "A step" }, { key = "900002:x", title = "Another" } } }, function(nav)
        t:eq(F.State(), "lines", "a custom route")
        FP.SetRun(RUN.key, true, RUN.name)
        t:ok(#nav.focus == 3 and F.HasDungeon(RUN.key) and FP.RunOn(RUN.key), "the dungeon is a line of it")
        PM.Undo()
        t:ok(#nav.focus == 2 and not D:IsPrepared(RUN.key), "undone: out of it, and not one of your runs")
        FP.RemoveLine(1)
        t:ok(#nav.focus == 1 and nav.focus[1].title == "Another", "a line out")
        FP.ClearLines()
        t:ok(F.State() ~= "lines" and nav.sorter == "distance", "cleared: your usual route")
        PM.Undo(); PM.Undo()
        t:ok(F.State() == "lines" and #nav.focus == 2 and nav.focus[1].title == "A step", "both back, in their order")
        t:ok(tostring(FP.Leads()):find("Custom route: only A step + Another", 1, true) ~= nil, "the window says what leads")
    end)
end)

ns:Register("test", "flow plan: beside only one quest a tick joins it, and Undo leaves only the quest again, your own route still behind it", function(t)
    local OQ = ns.onlyQuest
    mine({}, function(nav) ns.tests.Only(function()
        OQ.Start(900001, "A Test Quest")
        FP.SetRun(RUN.key, true, RUN.name)
        t:ok(#F.Lines() == 2 and F.HasDungeon(RUN.key) and OQ.On(), "a dungeon joins it")
        PM.Undo()
        t:ok(OQ.Is(900001) and not D:IsPrepared(RUN.key), "undone: only the quest")
        FP.SetQuest(900002, true, "Another")
        t:ok(#F.Lines() == 2 and F.Lines()[2].quest == 900002, "a quest joins it")
        PM.Undo()
        t:ok(OQ.Is(900001), "undone")
        FP.ClearLines()
        t:ok(not OQ.On() and nav.sorter == "distance", "cleared: your usual route")
        PM.Undo()
        t:ok(OQ.Is(900001) and OQ.State() ~= nil, "undone: only the quest, and what was waits again")
        OQ.Stop("back")
        t:ok(F.State() == nil and nav.sorter == "distance", "back")
    end) end)
end)

ns:Register("test", "flow plan: a quest added by name keeps its steps through ticks, zones and a custom route, with what they wait for", function(t)
    mine({ added = { [900001] = "A test" } }, function()
        local all = { { key = "pickup:900001", deps = { "cross:t" } }, { key = "900002:1" }, { key = "cross:t", toCont = 0 }, { key = "bank" } }
        local function keys(list) local out = {} for i, g in ipairs(list) do out[i] = g.key end return table.concat(out, " ") end
        t:eq(keys(FP.Keep({ all[4] }, all)), "bank pickup:900001 cross:t", "back on the route, with the crossing it waits for")
        with(N, "selection", nil, function() t:eq(keys(FP.Keep({ all[4] }, all)), "bank", "none added: the cut stands") end)
        local got = N.PickedIn(all)
        t:ok(got and got["pickup:900001"] and not got["900002:1"], "it counts as picked: no tick or zone takes it off")
        with(ns.routeMode, "On", function() return { whole = true } end, function()
            t:ok(keys(FP.Keep({ all[4] }, all)) == "bank" and N.PickedIn(all) == nil, "one quest as the whole route goes before it")
        end)
        local a, b = { x = 1 }, { y = true }
        local both = FP.Both(a, b)
        t:ok(both.x == 1 and both.y and a.y == nil and FP.Both(nil, b) == b and FP.Both(a) == a, "two sets as one, neither changed")
    end)
    local r = ns.whyHere.Reasons({ quest = true, pickup = true, asked = true, zone = { name = "Hills", on = false } })
    t:ok(r[1] and r[1].code == "asked" and r[1].how:find("Flow Planner", 1, true), "its card says you added it, and where to take it out")
end)

ns:Register("test", "flow plan: a quest added by name leaves when it's handed in, and is listed until then", function(t)
    mine({ added = { [1] = "B first", [2] = "Done", [3] = "A third" } }, function()
        local q = FP.Quests()
        t:ok(#q == 2 and q[1].id == 3 and q[1].words == "to pick up" and q[2].words == "in your log", "A to Z, one done isn't listed")
        t:eq(ns.picks.There({ quest = 2, alone = true }), "gone", "and it goes from your route at the next look: nothing is kept that the list doesn't show")
        local done = false
        with(ns.quests, "IsCompleted", function() return done end, function()
            FP.SetQuest(3, false)
            done = true
            PM.Undo()
            t:ok(not FP.Wants(3) and FP.Wants(1), "taken out, then handed in: Undo doesn't bring it back")
        end)
    end)
    t:eq(FP.RunWords({ count = 1 }), "1 quest", "a run in words")
    t:eq(FP.RunWords({ finished = true, count = 0 }), "quests all done", "one that's done")
    t:eq(FP.ZoneWords({ n = 2, hard = 0 }, 5), "2 started, 5 new", "a zone")
    t:eq(FP.ZoneWords({ n = 4, hard = 1 }, 5), "4 started, 1 too hard", "one with a quest that's too hard for now")
    t:eq(FP.ZoneWords(nil, 5), "5 new", "one with none of yours")
    t:eq(FP.ZoneWords(nil, 0), "nothing for you now", "an empty one")
    t:eq(FP.ZoneNames({ n = 3, names = { { title = "A", how = "too hard for now" }, { title = "B", how = "hand in" }, { title = "C" } } }),
        "Started: C, B (hand in), A (too hard for now).", "by name, what you can go on with first")
    t:eq(FP.ZoneNames({ n = 0, names = {} }), nil, "none started")
end)

-- A saved plan of 26.52.51 to 26.53.124.
local function oldPlan(o)
    local st = { point = { "CENTER" }, order = { { "z:1" } }, out = { [5] = "skipped" }, finished = { n = 1 },
        want = { clean = true, fast = false, new = "any", runs = { [RUN.key] = { dungeon = 990, name = "Test Keep" } }, zones = { [990002] = "Hills" }, quests = { [3] = "Third" } } }
    for k, v in pairs(o or {}) do st[k] = v end
    return st
end

ns:Register("test", "flow plan: a plan never started or paused changes nothing by itself: its ticks are offered, taken or forgotten", function(t)
    for what, o in pairs({ ["never started"] = {}, paused = { on = true, paused = true, cur = { jobs = {} } } }) do
        mine({}, function(nav)
            local st = oldPlan(o)
            ns.db.plan = st
            t:eq(FP.CarryOver(st, nav), "offer", what .. ": offered")
            t:ok(st.want == nil and st.on == nil and st.order == nil and st.point ~= nil, "nothing of the old plan is left but the window's place")
            t:ok(not D:IsPrepared(RUN.key) and not nav.zonesOn[990002] and not FP.Wants(3) and N.selection == nil, "your route is as it was")
            local _, names = FP.Offer()
            t:eq(table.concat(names or {}, ", "), "Hills, Test Keep, Third", "each by name")
            FP.TakeOffer()
            t:ok(D:IsPrepared(RUN.key) and nav.zonesOn[990002] and FP.Wants(3) and FP.Offer() == nil, "taken: all on your route")
            PM.Undo()
            t:ok(not D:IsPrepared(RUN.key) and not nav.zonesOn[990002] and nav.zonesOn[990001] and not FP.Wants(3) and FP.Offer() ~= nil, "undone: offered again")
            FP.ForgetOffer()
            t:eq(FP.Offer(), nil, "forgotten")
            PM.Undo()
            t:ok(FP.Offer() ~= nil, "and that can be undone")
            st.old.quests, st.old.zones = { [2] = "Done" }, { [990001] = "Fields" }
            D:Prepare(RUN.key)
            t:eq(FP.Offer(), nil, "all of it on your route already, or done: nothing to offer")
        end)
    end
    t:eq(FP.Carry({ want = { runs = {}, zones = {}, quests = {} } }), nil, "nothing ticked: nothing to carry")
    t:eq(FP.Carry({ quests = {} }), nil, "carried over already")
end)

ns:Register("test", "flow plan: a plan that was running becomes ticks and an order of your own; your runs, zones, picks and custom route stay", function(t)
    local running = { on = true, pick = { { key = "bank", title = "The bank" } },
        cur = { jobs = { { key = "900001:done", what = "hand", title = "One" }, { key = "dungeon:990", what = "run" } } },
        stops = { { jobs = { { key = "pickup:900002", what = "take", title = "Two" }, { key = "look:1", what = "look" }, { key = "900001:done", what = "hand" } } } } }
    mine({}, function(nav)
        nav.dungeonRun = { key = EMPTY.key, dungeon = 991, name = "Other Keep" }
        local st = oldPlan(running)
        ns.db.plan = st
        t:eq(FP.CarryOver(st, nav), "apply", "it was your route: it goes on")
        t:ok(D:IsPrepared(RUN.key) and D:IsPrepared(EMPTY.key) and nav.zonesOn[990002] and nav.zonesOn[990001] and FP.Wants(3), "its ticks beside yours")
        t:eq(ns.picks.Choice(), "900001:done>pickup:900002>bank>+3", "its order, each step once, then what you had put first before it, and the quest it had by name")
        t:ok(ns.picks.List()[1].own and st.old == nil, "an order of your own, and nothing to offer")
        t:eq(FP.CarryOver(st, nav), nil, "once")
    end)
    mine({ lines = { { key = "900009:x", title = "Mine" } } }, function(nav)
        local st = oldPlan(running)
        ns.db.plan = st
        FP.CarryOver(st, nav)
        t:ok(F.State() == "lines" and nav.focus[1].title == "Mine" and N.selection == nil, "a custom route that waited for it leads again")
        t:ok(#nav.focus == 2 and nav.focus[2].quest == 3 and nav.focus[2].alone, "with the quest the plan had by name as a line of it")
    end)
end)

ns:Register("test", "click: Flow Planner: every tick on the left answers, changes your route, and is seen", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    mine({ added = { [3] = "Third" }, plan = { old = { runs = {}, zones = { [990003] = "Far Test" }, quests = {} } } }, function(nav)
        with(N, "plan", {}, function() with(PL, "Look", function() end, function() with(ns.whereNext, "byUi", {}, function() with(V, "offset", { left = 0, right = 0 }, function()
            local f = V.Show()
            V.ClearFind()
            t:eq(f.head.text:GetText(), "Flow Planner", "its title")
            local function row(has) return rowWith("left", has) end
            local function click(has, what)
                local b = row(has)
                t:ok(b ~= nil, what .. ": its line is there")
                if not b then return end
                pcall(b:GetScript("OnEnter"), b)
                t:ok((f.details:GetText() or "") ~= "", what .. ": pointing at it says more")
                local okC, e = pcall(b:GetScript("OnClick"), b, "LeftButton")
                t:ok(okC, what .. ": " .. tostring(e))
            end
            click(function(l) return l.text == "Tick them on your route" end, "The earlier ticks")
            t:ok(nav.zonesOn[990003] and row(function(l) return l.head == "From your earlier plan" end) == nil, "ticked, and no longer offered")
            click(function(l) return l.kindOf == "lowQuests" end, "Low-level quests")
            t:eq(nav.kinds.lowQuests, true, "ticked")
            click(function(l) return l.quest == 3 end, "The quest you added")
            t:ok(not FP.Wants(3) and row(function(l) return l.quest == 3 end) == nil, "out, and gone from the list")
            click(function(l) return l.run == RUN.key end, "A dungeon")
            t:ok(D:IsPrepared(RUN.key) and row(function(l) return l.run == RUN.key end).check:IsShown(), "ticked, and it shows")
            t:eq(row(function(l) return l.run == EMPTY.key end), nil, "one with no quest is folded away")
            click(function(l) return l.link and l.text:find("more with no quest", 1, true) end, "More dungeons")
            t:ok(row(function(l) return l.run == EMPTY.key end) ~= nil, "the others show")
            click(function(l) return l.zone == 990002 end, "A zone")
            t:eq(nav.zonesOn[990002], true, "ticked")
            local toggled = 0
            with(ns.focusMode, "Toggle", function() toggled = toggled + 1 end, function() click(function(l) return l.focus end, "Auto") end)
            t:eq(toggled, 1, "Auto is the one Auto")
            t:ok(f.undo:IsShown(), "all of it can be undone")
            nav.focus, nav.sorter = { { key = "900001:x", title = "A step" } }, "custom"
            V.Paint()
            t:ok(row(function(l) return l.say and l.say:find("Custom route: only A step", 1, true) end) ~= nil, "a custom route: it says what counts")
            click(function(l) return l.line == 1 end, "Its line")
            t:ok(#nav.focus == 0 and F.State() == nil, "out: your usual route")
            -- More zones than the window has rows: the wheel gets to the last one.
            local many = {}
            for i = 1, V.ROWS + 5 do many[990100 + i] = { n = 100 - i, hard = 0, hand = 0, names = {} } end
            PL.extra = { started = many }
            V.offset.left = 0
            V.Paint()
            local function seen(zone) for _, b in ipairs(f.lists.left.rows) do if b:IsShown() and b.line.zone == zone then return true end end return false end
            t:ok(not seen(990002), "a long list: its end is out of view")
            f.lists.left:GetScript("OnMouseWheel")(f.lists.left, -V.ROWS)
            t:ok(seen(990002), "the wheel brings it")
            f.close:GetScript("OnClick")(f.close)
            t:ok(not f:IsShown(), "the X closes it")
        end) end) end) end)
    end)
    if shown then V.Show() end
end)

ns:Register("test", "click: Flow Planner opens from the Flow menu, the Flow Router, Flow Quest Log and /flow plan", function(t)
    local n = 0
    with(V, "Show", function() n = n + 1 end, function()
        local item, lines = nil, 0
        for _, it in ipairs(ns.menu:RouteItemsRaw()) do if it.plan then item, lines = it, lines + 1 end end
        t:ok(item ~= nil and lines == 1 and tostring(item.text):find("custom route", 1, true), "one line in the Flow menu, among the three ways to go: " .. tostring(item and item.text))
        if item then item.func() end
        local QR = ns.questReview
        local was = QR._Frame() and QR._Frame():IsShown()
        local f = QR:Show()
        f.plan:GetScript("OnClick")(f.plan)
        if not was then f:Hide() end
        t:eq(n, 2, "both open it")
        local said = {}
        with(ns, "Print", function(_, s) said[#said + 1] = s end, function() for _, w in ipairs({ "start", "go", "pause", "stop", "skip", "done" }) do ns.commands.plan(w) end end)
        t:ok(#said == 6 and n == 8 and said[1]:find("nothing to start", 1, true), "/flow plan start and the like say what became of them, and open it")
    end)
    n = 0
    with(V, "Toggle", function() n = n + 1 end, function()
        ns.commands.plan("")
        ns.commands.planner("")
        ns:Get("menuWindow", "plan").open()
    end)
    t:eq(n, 3, "/flow plan, /flow planner and the menu's Windows open and close it")
    PL._with(PL._case.route(), function()
        local lines = FP.Lines()
        t:ok(#lines > 6 and table.concat(lines, "\n"):find("Test Hills", 1, true) and not table.concat(lines, "\n"):find("|c", 1, true), "/flow plan why has the stops, plain")
    end)
end)

ns:Register("test", "flow plan: long names fit: a line stays in its row, whole at the window's foot", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local long = "A dungeon with a very long name indeed that goes on and on"
    PL._with(PL._case.route(), function()
        with(FP, "Dungeons", function() return { { key = "x", name = long, words = "12 quests", n = 12, on = true } } end, function()
            local f = V.Show()
            for _, side in ipairs({ "left", "right" }) do
                for _, b in ipairs(f.lists[side].rows) do
                    local right, edge = b.text:GetRight(), b:GetRight()
                    if b:IsShown() and right and edge then t:ok(right <= edge + 1, "a line stays in its row: " .. tostring(b.text:GetText())) end
                end
            end
            local b = rowWith("left", function(l) return l.run == "x" end)
            b:GetScript("OnEnter")(b)
            t:ok(f.details:GetText():find(long, 1, true) ~= nil, "whole at the foot")
            f:Hide()
        end)
    end)
    if shown then V.Show() end
end)

ns:Register("test", "flow plan: in a dungeon nothing is worked out while it's open", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    PL._with(PL._case.route(), function()
        local looks = 0
        V.Show()
        with(PL, "Look", function() looks = looks + 1 end, function()
            with(ns.inside, "stand", { kind = "party", name = "A place", difficulty = 1, id = 129, map = 7 }, function() V.stale = true; V.Look4New() end)
            t:eq(looks, 0, "inside: nothing")
            V.Look4New()
            t:eq(looks, 1, "outside: once")
            V.Look4New()
            t:eq(looks, 1, "and not again until something changes")
        end)
        V._Frame():Hide()
    end)
    if shown then V.Show() end
end)
