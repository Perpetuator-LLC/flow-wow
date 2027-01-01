-- Self-tests for changing the route in Flow Planner (Nav/PlanMoves.lua, 26.53.124). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local PM, PL, PK, V, FP, N = ns.planMoves, ns.planList, ns.picks, ns.planView, ns.flowPlan, ns.nav
local case, up = PL._case, PK._case

local function names(blocks)
    local out = {}
    for i, b in ipairs(blocks) do out[i] = b.name or b.steps[1].goal.key end
    return table.concat(out, " > ")
end

ns:Register("test", "plan moves: a stop goes as far as what must come first lets it, and the reason is said", function(t)
    local stops = PL.Stops(case.route(), case.placeOf)
    local at, why, list = PM.MoveTo(stops, 2, 1)
    t:ok(at == 1 and why == nil and names(list):find("^Test Hills > Testing Fields") ~= nil, "the second to the top: " .. names(list))
    t:eq(names(stops), "Testing Fields > Test Hills > Testing Fields > Boat to Far Test > Far Test > Test Keep", "the list it came from is as it was")
    at, why = PM.MoveTo(stops, 5, 1)
    t:ok(at == 5 and why:find("across the sea: Boat to Far Test comes first", 1, true) ~= nil, "not over the boat that takes you there: " .. tostring(why))
    at, why = PM.MoveTo(stops, 2, 6)
    t:ok(at == 3 and why:find("has to be done before Boat to Far Test", 1, true) ~= nil, "down to the boat that waits for it: " .. tostring(why))
    at, why = PM.MoveTo(stops, 6, 1)
    t:ok(at == 5 and why ~= nil, "a dungeon over there, to right after the boat")
    at, why = PM.MoveTo(stops, 3, 99)
    t:ok(at == 5 and why:find("before dungeon:t", 1, true) ~= nil, "its quest stays before the dungeon")
    -- What a crossing's own rule put on a step isn't in the way: when to cross is up to you.
    local far = case.step("900008:1", 990001, { deps = { "cross:test" }, crossBase = false })
    far.goal.crossDeps = far.goal.deps
    local boat = case.step("cross:test", 990001, { toCont = 0 })
    t:eq((PM.MoveTo({ { steps = { boat } }, { steps = { far } } }, 2, 1)), 1, "a step of this side Flow kept for after the boat")
    -- A flight is made again for whatever comes next.
    local fly = { steps = { case.step("fly:x", 990001) } }
    local three = { { steps = { case.step("a", 990001) } }, fly, { steps = { case.step("b", 990002) } } }
    t:eq(PM.Next(three, 3, -1), 1, "over the flight")
    t:eq(PM.Next(three, 2, -1), nil, "a flight has no arrows")
    t:eq((PM.MoveTo(three, 3, 2)), 3, "past a flight alone is no move")
end)

ns:Register("test", "plan moves: what you put first is every step down to the last that changed places, and the rest stays Flow's", function(t)
    local function s(key) return { goal = { key = key, text = key } } end
    local a, b, c, d = s("a"), s("b"), s("c"), s("fly:d")
    local function keys(list) local out = {} for i, e in ipairs(list) do out[i] = tostring(e.key or e.quest) end return table.concat(out, " ") end
    local function skip(x) return x.goal.key:find("^fly") ~= nil end
    t:eq(keys(PM.Entries({ a, b, c }, { b, a, c }, nil, skip)), "b a", "two changed places: two are yours")
    t:eq(keys(PM.Entries({ a, d, b, c }, { b, a, d, c }, nil, skip)), "b a", "a flight isn't")
    t:eq(keys(PM.Entries({ a, b, c }, { b, a, c }, { { key = "c" }, { quest = 7 } }, skip)), "b a c 7", "what was yours stays yours, a quest line for what it brings next")
    t:eq(keys(PM.Entries({ a, b }, { a, b }, nil, skip)), "", "nothing changed")
end)

ns:Register("test", "plan moves: a move is the route's own order from then on, Undo and Back to Shortest give Flow's back", function(t)
    up.choices("distance", nil, false, function()
        with(PM, "done", {}, function() with(PM, "ahead", nil, function()
        local goals = {}
        for i, x in ipairs({ 100, 200, 300, 400, 500, 600, 700, 800, 900, 1000, 1100 }) do goals[i] = up.goal("test:pm-" .. i, x) end
        N._Goals(goals)
        local function now() return (up.route():gsub("test:pm%-", "")) end
        local usual = now()
        t:eq(usual, "1 2 3 4 5 6 7 8 9 10 11", "Flow's order")
        local function blocks()
            local out = {}
            for k in now():gmatch("%S+") do out[#out + 1] = { steps = { { goal = goals[tonumber(k)], point = goals[tonumber(k)].points[1] } } } end
            return out
        end
        t:eq((PM.Move(blocks(), 11, 2)), 2, "the last to second")
        t:eq(now(), "1 11 2 3 4 5 6 7 8 9 10", "the route has it there, and the rest as it was")
        t:eq(ns.focus.State(), "first", "changed by you, as the ^ says it")
        t:ok(#PK.List() == 11 and PK.List()[1].own, "an order longer than what clicks put first")
        t:eq((PM.Move(blocks(), 3, 1)), 1, "a second move")
        t:eq(now(), "2 1 11 3 4 5 6 7 8 9 10", "both hold")
        -- A click on a ^ goes on top of your order, which stays whole; a reload keeps it.
        PK.Lead({ key = "test:pm-5", title = "5" })
        t:eq(now(), "5 2 1 11 3 4 6 7 8 9 10", "a ^ on top of it")
        local kept = PK.Load({ picks = PK.Read(PK.List()), selectedKey = ns.db.nav.selectedKey })
        t:ok(kept and #kept.queue == 11 and kept.queue[2].own, "kept over a reload")
        PM.Undo()
        t:eq(now(), "1 11 2 3 4 5 6 7 8 9 10", "undone: before the second move")
        PM.Undo()
        t:ok(now() == usual and not PK.Any() and ns.focus.State() == nil, "and before the first: Flow's order, nothing of yours left")
        t:eq(PM.Undo(), nil, "no more to undo")
        PM.Move(blocks(), 2, 1)
        PM.Usual()
        t:ok(now() == usual and not PK.Any(), "Flow's order in one press")
        PM.Undo()
        t:eq(now(), "2 1 3 4 5 6 7 8 9 10 11", "which can be undone too")
        end) end)
    end)
end)

ns:Register("test", "plan moves: full bags still come first before an order of yours, not before a step you clicked", function(t)
    up.choices("distance", nil, false, function()
        local a, b, sell = up.goal("test:up-a", 100), up.goal("test:up-b", 300), up.goal("test:up-sell", 200)
        N._Goals({ a, b, sell })
        PK.Arrange({ { key = "test:up-b", own = true }, { key = "test:up-a", own = true } }, "a test")
        t:eq(up.route(), "b a sell", "yours, then the vendor")
        sell.urgentYards = 500
        t:eq(up.route(), "sell b a", "the bags full: the vendor near you, then yours")
        PK.Undo("a test")
        PK.Lead({ key = "test:up-b" })
        t:eq(up.route():sub(1, 1), "b", "a step you clicked goes before it, as ever")
    end)
end)

ns:Register("test", "plan moves: Skip and Bring back write the route's own skips, all three ways, and are undone", function(t)
    local nav = ns.db.nav
    local was, ticked, said = nav.hidden, 0, 0
    nav.hidden = { old = true }
    local ok, err = pcall(function()
        with(N, "Ticked", function() ticked = ticked + 1 end, function() with(ns, "Print", function() said = said + 1 end, function()
        with(PM, "done", {}, function() with(N, "RequestCollect", function() ticked = ticked + 1 end, function()
            local two = { { key = "a" }, { key = "b" }, { key = "old" } }
            PM.Skip(two, "clear", "a stop")
            t:ok(nav.hidden.a == true and nav.hidden.b == true and ticked == 1, "a whole stop, gathered once")
            PM.Undo()
            t:ok(nav.hidden.a == nil and nav.hidden.b == nil and nav.hidden.old == true, "undone: as it was, the older skip too")
            PM.Skip({ { key = "a" } }, "time", "a step")
            t:ok(type(nav.hidden.a) == "number" and nav.hidden.a > time(), "for a while")
            PM.Skip({ { key = "a" } }, "level", "a step")
            t:eq(nav.hidden.a.level, N.LevelNow() + N.LATER_LEVELS, "for two levels")
            PM.Undo()
            t:ok(type(nav.hidden.a) == "number", "undone: for a while again")
            PM.Back({ key = "old" })
            t:eq(nav.hidden.old, nil, "brought back")
            PM.Undo()
            t:eq(nav.hidden.old, true, "and skipped again")
            local items = PM.SkipItems(two, "Test Hills")
            t:ok(#items == 4 and items[1].text == "Skip Test Hills", "the menu has the three ways")
            items[2].func()
            t:eq(nav.hidden.b, true, "and they work")
        end) end) end) end)
    end)
    nav.hidden = was
    t:ok(ok, tostring(err))
end)

ns:Register("test", "plan moves: a party's shared route isn't yours to order", function(t)
    with(N, "planShared", true, function() with(ns.party, "Following", function() return true end, function()
        local stops = PL.Stops(case.route(), case.placeOf)
        local at, why = PM.Move(stops, 2, 1)
        t:ok(at == nil and why:find("party", 1, true) ~= nil, tostring(why))
    end) end)
end)

ns:Register("test", "click: Flow Planner: arrows, a drag, Skip, Undo and the way back change your route and nothing else", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local asked, hidden, zones, kinds = nil, nil, ns.db.nav.zonesOn, ns.db.nav.kinds
    local list, gave = {}, 0
    local ok, err = pcall(PL._with, case.route(), function()
        with(PK, "List", function() return list end, function() with(PK, "Arrange", function(l) list = l; gave = gave + 1 end, function()
        with(PK, "Undo", function() list = {}; gave = gave + 1 end, function() with(PM, "Skip", function(goals, how) hidden = #goals .. how end, function()
        with(PK, "Any", function() return list[1] ~= nil end, function()
            local f = V.Show()
            local function click(b, what) local okC, e = pcall(b:GetScript("OnClick"), b, "LeftButton"); t:ok(okC, what .. ": " .. tostring(e)); if b:GetScript("OnEnter") then pcall(b:GetScript("OnEnter"), b) end end
            local function stop(i) return FP._rowWith("right", function(l) return l.block == i and not l.step end) end
            t:ok(not f.undo:IsShown() and not f.flows:IsShown(), "nothing changed: no Undo, no way back")
            t:ok(not stop(1).moves.Up:IsShown() and stop(1).moves.Down:IsShown() and stop(1).skip:IsShown(), "the first goes down only")
            click(stop(2).moves.Up, "Up")
            t:eq(list[1] and list[1].key, "900004:1", "its steps go first")
            t:ok(stop(1).line.stop.name == "Test Hills", "seen at once, before the route is planned again")
            t:ok(f.undo:IsShown() and f.flows:IsShown(), "Undo and the way back are there")
            click(f.undo, "Undo")
            t:ok(#list == 0 and stop(1).line.stop.name == "Testing Fields", "as it was")
            click(stop(5).moves.Up, "Up, over the boat")
            t:ok(#list == 0 and f.sub:GetText():find("across the sea", 1, true) ~= nil, "it says why it can't")
            click(stop(2).skip, "Skip")
            with(ns.menu, "Open", function(_, items) asked = items end, function() click(stop(2).skip, "Skip") end)
            t:ok(asked and #asked == 4, "its three ways")
            asked[3].func()
            t:eq(hidden, "3time", "the whole stop")
            -- One step by its own arrows.
            click(stop(1), "The first stop")
            local s = FP._rowWith("right", function(l) return l.step and l.step.goal.key == "pickup:900002" end)
            t:ok(s and s.moves.Up:IsShown() and s.skip:IsShown(), "a step has them too")
            click(s.moves.Up, "Up")
            t:eq(list[1] and list[1].key, "pickup:900002", "one step goes up")
            t:eq(f.flows:GetText(), "Back to " .. N.OrderName(), "its words say what you go back to")
            click(f.flows, "Back to ...")
            t:eq(#list, 0, "Flow's order")
            -- Dragged.
            local rows = f.lists.right
            local d = rows.flowDrag
            t:eq(d.o.item(stop(4)), 4, "the boat can be dragged: when to cross is up to you")
            t:eq(d.o.name(2), "Test Hills", "its name goes along")
            d.o.onMove(2, 1)
            t:eq(list[1] and list[1].key, "900004:1", "let go at the top")
            f:Hide()
            t:eq(PM.CanUndo(), nil, "closed: nothing left to undo")
        end) end) end) end) end)
    end)
    t:ok(ok, "the window works" .. (ok and "" or (": " .. tostring(err))))
    t:ok(ns.db.nav.zonesOn == zones and ns.db.nav.kinds == kinds and gave > 0, "your zones and ticks are as they were")
    PM.Forget()
    if shown then V.Show() end
end)
