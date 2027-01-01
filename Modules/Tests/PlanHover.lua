-- Self-tests for the way into Flow Planner and for what its rows show on the map (26.53.256). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local PL, V, FP, N, M = ns.planList, ns.planView, ns.flowPlan, ns.nav, ns.mapOverlay

-- The window on a made-up route whose steps have places, nothing drawn; fn(f, calls), calls: what the map was asked to show.
local function open(fn)
    local shown = V._Frame() and V._Frame():IsShown()
    local r = PL._case.route()
    for _, s in ipairs(r) do s.goal.points = s.point and { s.point } or {} end
    local ok, err = pcall(PL._with, r, function()
        with(M, "MapOpen", function() return false end, function()
            local f = V.Show()
            V.offset.left, V.offset.right = 0, 0
            V.Paint()
            fn(f, r)
            f:Hide()
        end)
    end)
    ns.hoverList.Flush()
    M.HoverClear()
    if shown then V.Show() end
    if not ok then error(err, 0) end
end
local function script(t, b, what) t:runs(what, b:GetScript(what), b) end

ns:Register("test", "click: flow planner: one button, among the three ways to go, and opening it changes nothing", function(t)
    local RM = ns.routeMode
    local asked = 0
    with(N, "RequestCollect", function() asked = asked + 1 end, function() with(V, "Show", function() end, function()
        for order, words in pairs({ auto = "Build a custom route", distance = "Build a custom route", custom = "Edit custom route" }) do
            with(RM, "Order", function() return order end, function() with(RM, "CustomWaits", function() return false end, function()
                local e = V.Entry()
                t:eq(e.text, words, order .. ": its words")
                t:eq(e.on or false, order == "custom", order .. ": lit only on a custom route")
                t:runs(order .. ": a click", e.func)
            end) end)
        end
    end) end)
    t:eq(asked, 0, "no new plan")
    local f = _G.FlowMapRoute
    if not (f and f.sorts) then return end
    t:eq(f.planBtn, nil, "no second button in the Flow Router")
    local b = f.sorts[3]
    t:ok(b.mode == "custom" and b:IsEnabled(), "it's the third of the three, never greyed out")
    local n = 0
    with(V, "Show", function() n = n + 1 end, function() with(M, "Redraw", function() end, function()
        with(RM, "Order", function() return "distance" end, function() script(t, b, "OnEnter"); script(t, b, "OnClick"); script(t, b, "OnLeave") end)
    end) end)
    t:eq(n, 1, "a click opens Flow Planner")
end)

ns:Register("test", "flow planner: what a line is about: a stop's steps, one step, or a quest", function(t)
    local stops = PL.Stops(PL._case.route(), PL._case.placeOf)
    local goals = V.Places({ stop = stops[1], at = 1 })
    t:eq(#goals, 3, "a stop: every step there")
    t:eq(#V.Places({ why = "x", stop = stops[1], at = 1 }), 3, "its second line too")
    t:eq(V.Places({ step = stops[1].steps[2], stop = stops[1] })[1].key, "pickup:900002", "a step: itself")
    t:eq(V.Places({ skipped = { key = "a" } })[1].key, "a", "a skipped one")
    t:eq(V.Places({ waits = { key = "b" } })[1].key, "b", "one that waits")
    t:eq(select(2, V.Places({ rest = { id = 7 } })), 7, "a quest for later")
    t:eq(select(2, V.Places({ quest = 8, set = function() end })), 8, "a quest found or added")
    for _, l in ipairs({ { head = "Quests" }, { say = "x" }, { kind = "later" }, { zone = 5 } }) do
        local a, b = V.Places(l)
        t:ok(a == nil and b == nil, "a heading, words or a zone: nothing")
    end
    t:eq(V.Places(nil), nil, "no line")
end)

ns:Register("test", "click: flow planner: pointing at a row shows it on the map, and it's gone on leaving, scrolling away and closing", function(t)
    open(function(f)
        local function row(has) return FP._rowWith("right", has) end
        local top = row(function(l) return l.first end)
        script(t, top, "OnEnter")
        t:eq(M._HoverKey(), "900001:done", "a stop: its first step leads")
        t:ok(M.also and M.also["pickup:900002"] and M.also["900003:1"] and not M.also["900001:done"], "with the others of the stop")
        local under = row(function(l) return l.why ~= nil end)
        script(t, top, "OnLeave"); script(t, under, "OnEnter")
        t:ok(M._HoverKey() == "900001:done" and not V.hover:Waiting(), "its second line: the same, no flicker")
        script(t, under, "OnLeave")
        t:eq(M._HoverKey(), "900001:done", "a moment's grace")
        ns.hoverList.Flush()
        t:ok(M._HoverKey() == nil and M.also == nil, "left: the map is as it was")
        -- One step of an open stop.
        V.open[top.line.stop.key] = true
        V.Paint()
        local one = row(function(l) return l.step and l.step.goal.key == "pickup:900002" end)
        script(t, one, "OnEnter")
        t:ok(M._HoverKey() == "pickup:900002" and M.also == nil, "a step: alone")
        -- The list moves under the mouse: what's there now is shown.
        V.open[top.line.stop.key] = nil
        V.Paint()
        t:ok(M._HoverKey() ~= "pickup:900002", "another line under the mouse: no longer that one (" .. tostring(M._HoverKey()) .. ")")
        V.open[top.line.stop.key] = true
        V.Paint()
        t:eq(M._HoverKey(), "pickup:900002", "and back")
        f:Hide()
        t:ok(M._HoverKey() == nil and V.hover.row == nil, "closed: gone at once")
        f:Show()
    end)
end)

ns:Register("test", "click: flow planner: a quest's row shows its steps, or the quest's own places when it has none", function(t)
    open(function()
        local places, cleared = nil, 0
        with(ns.questPlaces, "Show", function(id) places = id end, function() with(ns.questPlaces, "Clear", function() cleared = cleared + 1 end, function()
            V.OnMap({ quest = 900004 })
            t:ok(M._HoverKey() == "900004:1" and M.also["900004:done"], "on the route: its steps")
            t:eq(places, nil, "and no other marks")
            V.OnMap({ quest = 900077 })
            t:ok(M._HoverKey() == nil and places == 900077, "not on it: where the quest data has it")
            V.OffMap()
            t:ok(cleared > 0 and M._HoverKey() == nil, "gone after")
            with(N, "blockedGoals", { { key = "900078:1", text = "Waits", points = { { map = 990002, cont = 1, wx = 2, wy = 0 } } } }, function()
                local goals, how = M.QuestSteps(900078)
                t:ok(goals[1].key == "900078:1" and how == "step", "one that waits: its own step")
            end)
        end) end)
    end)
end)

ns:Register("test", "map: a stop of several steps lights each one's area, and only theirs", function(t)
    local plan = {}
    for i, k in ipairs({ "a", "b", "c", "d" }) do plan[i] = { goal = { key = k } } end
    local got = M.SoloAlso(plan, 2, { d = true })
    t:eq(table.concat(got, " "), "2 4", "the one pointed at, then the others of its stop")
    t:eq(table.concat(M.SoloAlso(plan, 2, nil), " "), "2", "one step: itself")
    t:eq(#M.SoloAlso(plan, nil, { d = true }), 0, "none pointed at: none")
    local lit = {}
    for _, e in ipairs(ns.mapAreas.Plan({ plan = plan, on = true, pointed = "b", soloAt = 2, also = { d = true }, visible = function() return true end })) do
        lit[#lit + 1] = plan[e.i].goal.key .. ":" .. e.level
    end
    table.sort(lit)
    t:eq(table.concat(lit, " "), "b:lit d:lit", "both areas, no others")
end)

ns:Register("test", "map: pointing at a step there lights its row in the Flow Router and Flow Planner", function(t)
    open(function()
        M.PinPointed("pickup:900002")
        local b = FP._rowWith("right", function(l) return l.first end)
        t:ok(b.lit:IsShown(), "folded: its stop's row")
        V.Paint()
        t:ok(b.lit:IsShown(), "drawn again: still")
        M.PinPointed(nil)
        t:ok(not b.lit:IsShown(), "and off")
    end)
    local rows = M._ListRows and M._ListRows()
    if not (rows and rows[1]) then return end
    with(rows[1], "key", "test:lit", function()
        M.PinPointed("test:lit")
        t:ok(rows[1].lit:IsShown() and not (rows[2] and rows[2].lit:IsShown()), "the Router's row, no other")
        M.PinPointed(nil)
        t:ok(not rows[1].lit:IsShown(), "and off")
    end)
end)

ns:Register("test", "click: Flow Quest Line and Flow Quest Log: a row lights its step on the map, and it's gone on leaving", function(t)
    local r = PL._case.route()
    for _, s in ipairs(r) do s.goal.points = s.point and { s.point } or {} end
    with(M, "MapOpen", function() return false end, function() with(N, "plan", r, function() with(ns.questPlaces, "Show", function() end, function()
        local QL, QR = ns.questLine, ns.questReview
        QL.OnMap({ id = 900004 })
        t:eq(M._HoverKey(), "900004:1", "Flow Quest Line")
        QL.OffMap()
        t:eq(M._HoverKey(), nil, "off")
        local was = QR._Frame() and QR._Frame():IsShown()
        local f = QR:Show()
        local b = f.rows[1]
        local keep = { b.row, b.group }
        b.row, b.group = { id = 900003, title = "A test", kind = "log", word = "now" }, nil
        with(QR, "DetailLines", function() return { "x" } end, function() script(t, b, "OnEnter") end)
        t:eq(M._HoverKey(), "900003:1", "Flow Quest Log")
        script(t, b, "OnLeave")
        ns.hoverList.Flush()
        t:eq(M._HoverKey(), nil, "off")
        b.row, b.group = keep[1], keep[2]
        if not was then f:Hide() end
    end) end) end)
end)
