-- Self-tests for which of the three ways to go is marked, read from the buttons themselves (26.53.271: Nav/OrderRow.lua).
-- Same harness as Modules/Tests.lua.
--
-- "I set a custom route ... and I expected it to show you're on a custom route. It still has Auto selected ... Now I just clicked it,
-- and then the check mark for Auto went away. I don't know why that happened, maybe a glitch."

local _, ns = ...

local with = ns.tests.With
local OR, V, PM, PK, FP, N, F, FM = ns.orderRow, ns.planView, ns.planMoves, ns.picks, ns.flowPlan, ns.nav, ns.focus, ns.focusMode
local up = PK._case
local A, B, C = "test:om-a", "test:om-b", "test:om-c"

-- The three, made as the Flow Router makes them, on a panel of the tests' own.
local row
local function three()
    if not row then
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(300, 100); f:SetPoint("TOPLEFT")
        row = OR.Make(f, -58, ns.mapOverlay.CUSTOM_X, function() end)
        f:Hide()
    end
    return row
end
-- What's marked on them now: "custom"; "auto custom" if two are.
local function marked()
    local out = {}
    for _, b in ipairs(three()) do if b:GetChecked() then out[#out + 1] = b.mode end end
    return table.concat(out, " ")
end
local function anew() for _, b in ipairs(three()) do b.on, b.said = nil, nil end OR.Paint() end
local function click(mode)
    for _, b in ipairs(three()) do
        if b.mode == mode then
            if mode ~= "custom" then b:SetChecked(not b:GetChecked()) end   -- (the game turns it over first)
            b:GetScript("OnClick")(b, "LeftButton")
        end
    end
end

-- On Shortest, on Auto or on a custom route of one line, with three steps, nothing of yours put first. fn(steps, goal)
local function on(mode, fn)
    local function body()
        with(ns.db.nav, "hidden", {}, function() with(PM, "done", {}, function() with(PM, "ahead", nil, function()
            local steps = { up.goal(A, 100, "A"), up.goal(B, 300, "B"), up.goal(C, 600, "C") }
            N._Goals(steps)
            with(N, "allSteps", steps, function() anew(); fn(steps) end)
        end) end) end)
    end
    up.choices(mode == "custom" and "custom" or "distance", mode == "custom" and { { key = A, title = "A" } } or nil, false, function()
        if mode == "auto" then FM._lead(body) else body() end
    end)
    anew()
end
local function blocks(steps)
    local out = {}
    for i, g in ipairs(steps) do out[i] = { steps = { { goal = g, point = g.points[1] } } } end
    return out
end
local WAYS = {
    { "the ^", function() N:PutFirst(C, false, "C") end },
    { "a move", function(steps) PM.Move(blocks(steps), 3, 1) end },
    { "a quest added", function() FP.SetQuest(900001, true, "A test") end },
    { "a step picked", function() N:Select(C) end },
    { "only this quest", function() ns.onlyQuest.Start(900001, "A test") end },
    { "a skip in Flow Planner", function(steps) PM.Skip({ steps[2] }, "clear", "B") end },
}
for _, mode in ipairs({ "distance", "auto", "custom" }) do
    ns:Register("test", "order marks: on " .. mode .. ": every way to change your route marks the custom route at once, and it alone", function(t)
        for _, way in ipairs(WAYS) do
            on(mode, function(steps)
                t:eq(marked(), mode, way[1] .. ": before it")
                t:runs(way[1], way[2], steps)
                t:eq(marked(), "custom", way[1] .. ": after it")
                t:ok((three()[3]:GetText() or ""):find("Edit custom route", 1, true) ~= nil, way[1] .. ": the button's words")
                t:eq(ns.routeMode.Said(), nil, way[1] .. ": no other bar than the custom route's")
                t:ok(F.State() ~= nil, way[1] .. ": and that one is there")
                anew()
                t:eq(marked(), "custom", way[1] .. ": painted again: the same")
                t:runs("x back", F.ClearClick)
                local back = mode == "custom" and way[1] ~= "only this quest" and "distance" or mode
                t:eq(marked(), back, way[1] .. ", x back: what you had")
                anew()
                t:eq(marked(), back, way[1] .. ", x back: painted again: the same")
            end)
        end
    end)
end

ns:Register("test", "click: order marks: each of the three buttons, from each: one marked, and a click on the one that's on keeps it", function(t)
    local opened = 0
    with(V, "Show", function() opened = opened + 1 end, function()
        on("distance", function()
            FM._lead(function()
                for _, mode in ipairs({ "auto", "auto", "distance", "distance", "auto", "distance" }) do
                    click(mode)
                    t:eq(marked(), mode, "a click on " .. mode)
                end
                click("custom")
                t:ok(opened == 1 and marked() == "distance", "Build a custom route: Flow Planner opens, and nothing changes")
                N:PutFirst(C, false, "C")
                click("custom")
                t:ok(opened == 2 and marked() == "custom", "Edit custom route: it opens, and it stays yours")
                click("distance")
                t:eq(marked(), "distance", "Shortest: what you changed is undone")
            end)
        end)
    end)
end)

ns:Register("test", "order marks: a custom route that waits: nothing that says back opens a window, and one click makes it lead", function(t)
    local opened = 0
    on("custom", function() FM._lead(function()
        ns.db.nav.sorter, ns.db.nav.focus = "custom", { { key = A, title = "A" } }
        OR.Paint()
        t:eq(marked(), "auto", "Auto leads")
        local e = V.Entry()
        t:ok(e.text == "Edit custom route" and not e.on and e.tip:find(V.USE, 1, true), "the button: " .. e.text .. ": " .. e.tip)
        with(V, "Show", function() opened = opened + 1 end, function() click("custom") end)
        t:ok(opened == 1 and marked() == "auto", "a click opens Flow Planner; Auto still leads")
        t:ok(V.Waits() and V.Status():find("Your custom route waits", 1, true), "which says so: " .. V.Status())
        ns.routeMode.Choose("custom")
        t:ok(marked() == "custom" and not V.Waits(), "used: it leads, marked")
        click("distance")
        t:eq(marked(), "distance", "and Shortest ends it")
    end) end)
end)

ns:Register("test", "order marks: the last line of a custom route taken out: the order under it is marked at once", function(t)
    on("custom", function()
        t:runs("taken out", F.RemoveAt, 1)
        t:eq(marked(), "distance", "not a custom route of nothing")
    end)
end)
