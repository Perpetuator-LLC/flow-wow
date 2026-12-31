-- Self-tests for Flow Plan's own order, rows you drag (UI/DragRows.lua), its search (Nav/PlanFind.lua) and the ticks that
-- no longer fit (26.52.52). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local PS, FP, PR, V, F, U = ns.planStops, ns.flowPlan, ns.planRoute, ns.planView, ns.planFind, ns.ui
local case = FP._case

-- The player's case, a copy of its own list of stops each time (moving one changes the list).
local function theirPlan()
    local made = case.kept()
    local res = {}
    for k, v in pairs(made) do res[k] = v end
    res.stops = {}
    for i, s in ipairs(made.stops) do res.stops[i] = s end
    return res
end
local function placeOf(res, name, after)
    for i, s in ipairs(res.stops) do if i > (after or 0) and s.name:find(name, 1, true) then return i end end
end
local function stop(name, jobs) return { name = name, key = name, places = { name }, has = { [name] = true }, jobs = jobs } end

ns:Register("test", "drag rows: where a thing let go lands, up, down, past the end and between a stop's own rows", function(t)
    local spans = { { item = 1, top = 100, bottom = 90 }, { item = 1, top = 90, bottom = 80 }, { item = 2, top = 80, bottom = 60 }, { item = 3, top = 60, bottom = 40 } }
    t:eq(U.DropAt(spans, 95, 3), 1, "the last to the top")
    t:eq(U.DropAt(spans, 75, 3), 2, "between the first two")
    t:eq(U.DropAt(spans, 45, 1), 3, "the first past the last")
    t:eq(U.DropAt(spans, 65, 1), 2, "the first after the second")
    t:eq(U.DropAt(spans, 85, 1), 1, "on itself: it stays")
    t:eq(U.DropAt(spans, 0, 2), 3, "under them all")
    t:eq(U.DropAt({ { item = 4, top = 50, bottom = 40 } }, 0, 7), 5, "from further down than the list shows: after the last one seen")
    t:eq(U.DropAt({}, 10, 1), nil, "no rows, no place")
end)

ns:Register("test", "plan order: a stop goes as far as what's needed first lets it, and the reason is said", function(t)
    local hand = { key = "1:done", what = "hand", title = "Test of Lore", needs = {} }
    local run = { key = "dungeon:sm", what = "run", title = "Scarlet Monastery", needs = { ["1:done"] = true } }
    local list = { stop("Mulgore", {}), stop("Undercity", { hand }), stop("Hillsbrad", {}), stop("Scarlet Monastery", { run }), stop("Badlands", { { key = "2:done", what = "hand", title = "B", needs = { ["dungeon:sm"] = true } } }) }
    local at, later, earlier, job = PS.MoveTo(list, 4, 1)
    t:eq(at, 3, "up to just after the hand-in it needs")
    t:eq(later and PS.CantWords(later, earlier, job), "Scarlet Monastery can't go before Undercity: Test of Lore is done there first.", "and why")
    at, later, earlier = PS.MoveTo(list, 2, 5)
    t:eq(at, 3, "the hand-in, down to just before the run")
    t:ok(later == list[4] and earlier == list[2], "the same two")
    _, later, earlier, job = PS.MoveTo(list, 4, 5)
    t:eq(PS.CantWords(later, earlier, job), "Badlands can't go before Scarlet Monastery: the run comes first.", "a run in the way")
    t:eq(PS.MoveTo(list, 1, 3), 3, "nothing needed: where you put it")
    t:eq(select("#", PS.MoveTo(list, 3, 3)), 1, "nowhere: nothing to say")
end)

ns:Register("test", "plan order: your order is kept when the plan is worked out again; a new place goes where it's least out of the way", function(t)
    local res = theirPlan()
    local bad, stv, gno = placeOf(res, "Badlands"), placeOf(res, "Stranglethorn"), placeOf(res, "Gnomeregan")
    t:ok(bad and gno and stv and stv < bad, "the plan as Flow has it: " .. case.names(res))
    local list = res.stops
    local short, _, _, job = PS.MoveTo(list, gno, stv)
    t:ok(short > stv and job ~= nil, "Gnomeregan can't go before Stranglethorn: a hand-in there opens a quest for it")
    t:eq(PS.MoveTo(list, bad, stv), stv, "the Badlands can")
    table.insert(list, stv, table.remove(list, bad))
    local want = case.names(res)
    local again = case.plan(case.theirs(), case.wants(), nil, { order = PS.OrderOf(list) })
    t:eq(case.names(again), want, "worked out again, the order is yours")
    t:eq(#again.stops, #list, "and no stop is lost")
    -- The second visit to the Undercity, put last.
    res = theirPlan()
    local second = placeOf(res, "Undercity", placeOf(res, "Undercity"))
    t:ok(second ~= nil, "a second visit to the Undercity: " .. case.names(res))
    if second then
        table.insert(res.stops, table.remove(res.stops, second))
        again = case.plan(case.theirs(), case.wants(), nil, { order = PS.OrderOf(res.stops) })
        t:eq(again.stops[#again.stops].name, "Undercity", "stays last: " .. case.names(again))
    end
    -- One place isn't in your order: put where it fits, not at the end.
    res = theirPlan()
    local order = PS.OrderOf(res.stops)
    table.remove(order, placeOf(res, "Stranglethorn"))
    again = case.plan(case.theirs(), case.wants(), nil, { order = order })
    local s = placeOf(again, "Stranglethorn")
    t:ok(s and s < #again.stops, "Stranglethorn on the way: " .. case.names(again))
end)

ns:Register("test", "plan order: a stop put before the one you're on is where you go now; the end of a stop leaves the order", function(t)
    local db, was, testing, prints = ns.db.plan, FP.result, PR.testing, {}
    local a, b, c = stop("A", {}), stop("B", {}), stop("C", {})
    ns.db.plan = { on = true, want = { clean = true, new = "plan", runs = {}, zones = {}, quests = {} }, stops = { PR.Light(b), PR.Light(c) }, cur = PR.Light(a), done = {}, plan = {} }
    local ok, err = pcall(function()
        with(PR, "Changed", function() end, function() with(FP, "Soon", function() end, function() with(ns, "Print", function(_, s) prints[#prints + 1] = s end, function()
            local st = ns.db.plan
            FP.result = { stops = { a, b, c }, by = {} }
            FP.Move(3, 2)
            t:ok(st.cur.name == "A" and #prints == 0, "a later stop moved: you're still at A")
            t:eq(st.order and st.order[2][1], "C", "the order is kept")
            FP.Move(2, 1)
            t:eq(st.cur.name, "C", "put before it: C is where you go now")
            t:ok(st.stops[1].name == "A" and #st.stops == 2, "and A is next")
            t:ok((st.n or 0) > 0 and #prints == 1, "a choice of yours, and said")
            t:eq(FP.Fixed().first.C, true, "C is held on to")
            t:eq(FP.Fixed().order, st.order, "with your order")
            PR.Trim(st.order, st.cur)
            t:ok(#st.order == 2 and st.order[1][1] == "A", "done at C: it's out of the order")
            FP.FlowsOrder()
            t:eq(st.order, nil, "Flow's order again")
        end) end) end)
    end)
    ns.db.plan, FP.result, PR.testing, FP.ticked = db, was, testing, nil
    PR.Touch()
    t:ok(ok, tostring(err))
end)

ns:Register("test", "plan find: a part of a name, best fit first, capitals and apostrophes aside", function(t)
    local rows = { { name = "Ruins of Stromgarde", id = 1 }, { name = "Strom's Honor", id = 2 }, { name = "The Stromic Key", id = 3 }, { name = "Mulgore", id = 4 } }
    local out, more = F.Pick(rows, F.Plain("STROM"), 2)
    t:ok(#out == 2 and out[1].id == 2, "it begins with it: first")
    t:eq(more, 1, "one more fits")
    t:eq(F.Match(F.Plain("Zul'Farrak"), F.Plain("zulf")), 1, "without its apostrophe")
    t:eq(F.Match("the stromic key", "omic"), 3, "in the middle of a word")
    t:eq(F.Match("mulgore", "xyz"), nil, "not at all")
    t:ok(F.Find("a").short, "one letter: type more")
end)

ns:Register("test", "plan find: a quest you have, one done, one you can take and one you can't, each says so", function(t)
    local Q, db = ns.quests, ns.db.plan
    ns.db.plan = { want = { clean = true, new = "plan", runs = {}, zones = {}, quests = { [3] = "Third" } } }
    local ok, err = pcall(function()
        with(Q, "InLog", function(_, id) return id == 1 end, function() with(Q, "IsCompleted", function(_, id) return id == 2 end, function()
        with(Q, "QuestieGet", function(_, _, id) return { name = "Q" .. id, level = 30 } end, function()
        with(Q, "WhyNot", function(_, raw) if raw.name == "Q4" then return "high", 40 end end, function()
            t:eq(F.QuestRow(1, "First").words, "in your log", "yours")
            t:eq(F.QuestRow(2, "Second").no, "done already", "done")
            local r = F.QuestRow(3, "Third")
            t:ok(r.on and r.words == "level 30, to pick up" and not r.no, "to take, and ticked: " .. tostring(r.words))
            t:ok(tostring(F.QuestRow(4, "Fourth").no):find("level 40", 1, true), "too high, with its level")
            local rows = FP.Quests()
            t:ok(#rows == 1 and rows[1].words == "to pick up", "what you added is listed")
        end) end) end) end)
    end)
    ns.db.plan = db
    t:ok(ok, tostring(err))
end)

ns:Register("test", "plan find: a quest added by name that you don't have is picked up at its giver's; without a giver nothing is made up", function(t)
    local l, w = case.log(), case.wants()
    l.Hand(1106, "Martek the Exiled", 35, { 1418, -6763, -3129 })
    w.runs = {}
    w.asks = { { key = "pickup:900", quest = 900, what = "take", title = "A new one", needs = {}, spot = { cont = 0, wx = -1300, wy = -2600, map = 1417 } } }
    local res = case.plan(l, w)
    local found
    for _, s in ipairs(res.stops) do for _, j in ipairs(s.jobs) do if j.quest == 900 then found = s.name end end end
    t:ok(found and found:find("Arathi", 1, true), "in the plan, at " .. tostring(found))
    local st = { on = true, want = { quests = { [900] = "A new one" } } }
    with(FP, "State", function() return st end, function()
        t:ok(FP.Wants(900) and not FP.Wants(901), "the route asks for it while the plan runs")
        st.paused = true
        t:ok(not FP.Wants(900), "not while it's paused")
    end)
end)

ns:Register("test", "plan stale: what you ticked with nothing left for you is said in one quiet line", function(t)
    t:eq(FP.StaleLine({ { name = "City of Dalaran", stale = true }, { name = "Gnomeregan" } }, { { name = "Mulgore", stale = true } }, { { title = "Q", done = true } }),
        "Ticked, but no longer of use: City of Dalaran (your quests there are all done), Mulgore (nothing for you there now), Q (handed in).", "all three kinds")
    t:eq(FP.StaleLine({ { name = "Gnomeregan" } }, {}, {}), nil, "nothing to say, nothing said")
    local lines = V.Lines({ stops = {}, quests = 3, rest = {} }, { open = {}, openKind = {}, stale = "Ticked, but no longer of use: X." })
    local said = false
    for _, l in ipairs(lines) do if l.say == "Ticked, but no longer of use: X." then said = true end end
    t:ok(said, "in the plan")
    local D = ns.dungeons
    local runs = D.StaleRuns({ "a", "b", "c" }, function(key) return ({ a = { key = "a", name = "City of Dalaran", finished = true }, b = { key = "b", name = "Gnomeregan" } })[key] end)
    t:ok(#runs == 1 and D.StaleText(runs[1]) == "City of Dalaran: ticked, but your quests there are all done", "and in the Dungeons list")
end)

ns:Register("test", "click: Flow Plan: the arrows and a drag move a stop, Flow's order puts them back", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local ok, err = FP._withPlan(theirPlan(), function(st)
        with(FP, "Dungeons", function() return {} end, function() with(FP, "Zones", function() return {} end, function()
            local f = V.Show()
            local list = f.lists.right
            local function why(i) return FP._rowWith("right", function(l) return l.why ~= nil and l.at == i end) end
            local top = why(1)
            t:ok(top and not top.moves.Up:IsShown() and top.moves.Down:IsShown(), "the first goes down only")
            local n = #FP.result.stops
            local a, b = FP.result.stops[n - 1], FP.result.stops[n]
            V.offset.right = 99
            V.Paint()
            local row = why(n)
            t:ok(row and row.moves.Up:IsShown() and not row.moves.Down:IsShown(), "the last goes up only")
            if row then row.moves.Up:GetScript("OnClick")(row.moves.Up) end
            t:ok(FP.result.stops[n - 1] == b and FP.result.stops[n] == a or V.note ~= nil, "Up moves it, or says why it can't")
            V.offset.right = 0
            FP.result, st.order, V.note = theirPlan(), nil, nil
            V.Paint()
            -- Dragged: the second stop to the top, by a mouse of the test's own.
            local second, first = why(2), why(1)
            local d = list.flowDrag
            local mouse, y = d.mouse, first and first:GetTop()
            if second and y and second:GetTop() and list:GetLeft() then
                local name = FP.result.stops[2].name
                local top1 = FP._rowWith("right", function(l) return l.i == 1 end)
                d.mouse = function() return list:GetLeft() + 20, top1:GetTop() - 1 end
                with(ns, "MoveKeyDown", function() return false end, function()
                    second:GetScript("OnDragStart")(second)
                    t:eq(d.from, 2, "the second is taken along")
                    U._dragFollow(list, 0)
                    second:GetScript("OnDragStop")(second)
                end)
                t:ok(d.from == nil and (FP.result.stops[1].name == name or V.note ~= nil), "let go at the top: it's first")
                -- Far away: nothing moves.
                local now = FP.result.stops[1].name
                d.mouse = function() return list:GetLeft() - 500, 0 end
                with(ns, "MoveKeyDown", function() return false end, function()
                    top1:GetScript("OnDragStart")(top1)
                    top1:GetScript("OnDragStop")(top1)
                end)
                t:eq(FP.result.stops[1].name, now, "let go outside the list: nothing moves")
            end
            d.mouse = mouse
            V.MoveStop(3, 1)
            st.order = st.order or { { "z:1" } }
            V.Paint()
            t:ok(f.flows:IsShown(), "your own order: the button is there")
            f.flows:GetScript("OnClick")(f.flows)
            t:ok(st.order == nil and not f.flows:IsShown(), "Flow's order again")
            f:Hide()
        end) end)
    end)
    t:ok(ok, "it works" .. (ok and "" or (": " .. tostring(err))))
    if shown then V.Show() end
end)

ns:Register("test", "click: Flow Plan: the search box finds, a tick adds, and the list comes back", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local ok, err = FP._withPlan(theirPlan(), function(st)
        with(FP, "Dungeons", function() return {} end, function() with(FP, "Zones", function() return {} end, function()
        with(F, "Read", function() end, function()
        with(F, "Runs", function() return { { key = "a:", name = "Test Keep", words = "2 quests", n = 2 }, { name = "Test Tower", no = "not at your level" } } end, function()
        with(F, "Zones", function() return { { zone = 1417, name = "Testing Fields", words = "2 in your log" } } end, function()
        with(F, "Quests", function() return { { id = 900, name = "A test", words = "to pick up" } }, 4 end, function()
        with(ns.quests, "MarkDirty", function() end, function()
            local f = V.Show()
            f.find:SetText("test")
            f.find.flowOpts.onChange(f.find, "test", true)
            local function row(has) return FP._rowWith("left", has) end
            local run, zone, quest = row(function(l) return l.run == "a:" end), row(function(l) return l.zone == 1417 end), row(function(l) return l.quest == 900 end)
            t:ok(run and zone and quest, "a dungeon, a zone and a quest")
            t:ok(row(function(l) return l.say and l.say:find("not at your level", 1, true) end) ~= nil, "one you can't do says why")
            t:ok(row(function(l) return l.say and l.say:find("4 more fit", 1, true) end) ~= nil, "and how many more there are")
            for _, b in ipairs({ run or false, zone or false, quest or false }) do
                if b then local okC, e = pcall(b:GetScript("OnClick"), b, "LeftButton"); t:ok(okC, "a click answers: " .. tostring(e)) end
            end
            t:ok(st.want.runs["a:"] and st.want.zones[1417] and st.want.quests[900] == "A test", "all three are ticked")
            t:ok(row(function(l) return l.only == 900 end) ~= nil, "and the quest can be the only one")
            local back = row(function(l) return l.link and not l.only end)
            if back then back:GetScript("OnClick")(back, "LeftButton") end
            t:ok(V.typed == nil and row(function(l) return l.text == "Clean up my quest log" end) ~= nil, "the whole list again")
            t:ok(row(function(l) return l.quest == 900 end) ~= nil, "with the quest you added")
            f:Hide()
        end) end) end) end) end)
        end) end)
    end)
    t:ok(ok, "it works" .. (ok and "" or (": " .. tostring(err))))
    if shown then V.Show() end
end)
