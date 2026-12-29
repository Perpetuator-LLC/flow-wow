-- Self-tests for what's put aside while a self-test runs (Modules/TestAside.lua, 26.53.12): the trip there and back, the
-- picks, the custom route and the crossings of the player who reloads. Same harness as Modules/Tests.lua.

local _, ns = ...
local with = ns.tests.With
local A = ns.testAside

ns:Register("test", "tests: each starts standing still in no form, however you are yourself (26.53.43)", function(t)
    local BC = ns.buffCycle
    t:eq(BC.HeldNow(nil), nil, "nothing of yours holds a buff in a test")
    local mine, way = { travel = "Travel Form", moving = true }, { form = "Cat Form", at = GetTime() }
    BC.stand, BC.back = mine, way
    t:ok(BC.HeldNow(nil) ~= nil, "running in Travel Form: they wait")
    A.Take()
    local held, back = BC.HeldNow(nil), BC.back
    BC.stand, BC.back = { taxi = true }, { form = "Bear Form", at = 0 }
    A.Back()
    t:ok(held == nil and back == nil, "during a test: standing still, no way back into a form")
    t:ok(BC.stand == mine and BC.back == way, "after it: as it was")
end)

ns:Register("test", "tests: a trip, picks and a custom route of yours are put aside for each test, and back exactly", function(t)
    local N, C, RT, PK, F = ns.nav, ns.crossings, ns.roundTrip, ns.picks, ns.focus
    -- Yours: over there on a trip, a custom route of a line, a step put first, a crossing on the route.
    local trip = { key = "train:class", name = "Loganaar", home = 0, to = 1, out = time(), till = time() + 600 }
    local line, on, pick = { key = "test:mine", title = "Mine" }, { key = "train:class", out = true }, { first = "test:mine", queue = { { key = "test:mine" } } }
    local nav = { roundTrip = trip, focus = { line }, sorter = "custom", baseSorter = "distance", hidden = { ["test:hid"] = true }, selectedKey = "test:mine" }
    local focus, hidden, last, goals, plan = nav.focus, nav.hidden, { { key = "cross:test", toCont = 0 } }, { { key = "test:mine" } }, {}
    local seen = {}
    local function inside(tt)
        seen = { trip = RT.Rec() == nil and RT.Held("train:class") == nil and RT.on == nil, picks = not PK.Any() and nav.selectedKey == nil,
            route = F.State() == nil and nav.sorter == "distance" and #nav.focus == 0, hidden = next(nav.hidden) == nil, cross = C.last == nil,
            goals = N._Goals() == goals and N.plan == plan }
        -- (All that a careless test can do to them, and then an error.)
        nav.roundTrip, nav.sorter, nav.selectedKey, nav.hidden["test:x"] = nil, "xp", "test:x", true
        nav.focus[1] = { key = "test:x" }
        RT.on, C.last, N.selection, N.trip, N.plan = {}, {}, { first = "test:x" }, { key = "test:x" }, { 1 }
        N._Goals({})
        tt:ok(true, "ran")
        error("stopped here", 0)
    end
    local acc = { passed = 0, failed = 0, checks = 0, out = {} }
    with(ns.db, "nav", nav, function() with(RT, "on", on, function() with(C, "last", last, function() with(N, "selection", pick, function()
    with(N, "trip", nil, function() with(N, "plan", plan, function() with(N, "planDirty", false, function()
    with(ns, "disposition", nil, function() with(ns, "diag", nil, function() with(ns.tests, "running", true, function()
        N._Goals(goals)
        ns.tests.RunOne("made-up", inside, acc)
        t:ok(acc.failed == 1 and acc.out[2] == "    error: stopped here", "it ran, to its error: " .. tostring(acc.out[2]))
        t:ok(seen.trip, "during it: no trip under way")
        t:ok(seen.picks, "nothing put first")
        t:ok(seen.route, "your usual order, not your custom route")
        t:ok(seen.hidden, "nothing hidden")
        t:ok(seen.cross, "and no crossing to lead to a step across the sea, wherever you stand")
        t:ok(seen.goals, "the route's steps are there")
        t:ok(nav.roundTrip == trip and RT.on == on, "after it: the same trip")
        t:ok(nav.focus == focus and #focus == 1 and focus[1] == line and nav.sorter == "custom" and F.State() == "lines", "the same custom route")
        t:ok(N.selection == pick and nav.selectedKey == "test:mine" and N.trip == nil, "the same pick, nothing set off for")
        t:ok(nav.hidden == hidden and hidden["test:x"] == nil and C.last == last, "the same hidden steps and crossings")
        t:ok(N._Goals() == goals and N.plan == plan and N.planDirty == true, "the same steps in the same order, to be drawn again")
        -- The game stopped a test (R.MendLight), or a test that runs another: each goes back in turn.
        local n = A.Take()
        nav.sorter = "xp"
        A.Take()
        nav.roundTrip = { key = "test:x" }
        t:eq(A.BackAll(n), 2, "both put back")
        t:ok(nav.roundTrip == trip and nav.sorter == "custom" and nav.focus == focus, "and yours is there again")
    end) end) end) end) end) end) end) end) end) end)
end)
