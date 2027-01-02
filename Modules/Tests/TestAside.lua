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
    t:ok(BC.OthersHeld(nil) ~= nil, "running in Travel Form: a friend's wait")
    A.Take()
    local held, back = BC.OthersHeld(nil), BC.back
    BC.stand, BC.back = { taxi = true }, { form = "Bear Form", at = 0 }
    A.Back()
    t:ok(held == nil and back == nil, "during a test: standing still, no way back into a form")
    t:ok(BC.stand == mine and BC.back == way, "after it: as it was")
end)

ns:Register("test", "tests: each starts with no choices of yours for the buttons, and every situation using them", function(t)
    local S, P, BP = ns.situations, ns.buttonPins, ns.buttonPlan
    local CAT = "Cat Form|fight"
    local pins, sit = { [1] = { alt = { [CAT] = { spell = "Dash" } } } }, { off = { [CAT] = true } }
    local conds = { [CAT] = { spell = "Rip" } }
    local planned = 0
    with(ns.db, "buttonPins", pins, function() with(ns.db, "buttonSit", sit, function() with(BP, "Invalidate", function() planned = planned + 1 end, function()
        t:ok(not S.MineOn(CAT) and P.Resolve(conds, "Cat Form", "fight") == nil, "yours: Flow's choices for Cat Form in a fight")
        A.Take()
        local on, got, left = S.MineOn(CAT), P.Resolve(conds, "Cat Form", "fight"), next(ns.db.buttonPins)
        ns.db.buttonPins[2] = { key = { [CAT] = { spell = "Wrath" } } }   -- (what a test leaves)
        S.SetMine("Bear Form|fight", false)
        A.Back()
        t:ok(on and got and got.spell == "Rip", "during a test: a test's own choice holds there")
        t:eq(left, nil, "and none of yours is on a press")
        t:ok(ns.db.buttonPins == pins and ns.db.buttonSit == sit and pins[2] == nil and not sit.off["Bear Form|fight"], "after it: yours, untouched")
        t:eq(planned, 2, "the buttons are planned again for each")
    end) end) end)
end)

-- only: it's "only this quest", with a custom route of your own waiting behind it (OnlyQuest.lua). Auto is on behind it, with
-- a zone of yours (1 January: "the same custom route" failed with it on, and only then).
local function yoursBack(t, only)
    local N, C, RT, PK, F, OQ, FM = ns.nav, ns.crossings, ns.roundTrip, ns.picks, ns.focus, ns.onlyQuest, ns.focusMode
    -- Yours: over there on a trip, a custom route of a line, a step put first, a crossing on the route.
    local trip = { key = "train:class", name = "Loganaar", home = 0, to = 1, out = time(), till = time() + 600 }
    local line, on, pick = { key = "test:mine", title = "Mine" }, { key = "train:class", out = true }, { first = "test:mine", queue = { { key = "test:mine" } } }
    local nav = { roundTrip = trip, focus = { line }, sorter = "custom", baseSorter = "distance", hidden = { ["test:hid"] = true }, selectedKey = "test:mine" }
    local mode = { on = true, custom = only, n = 1, zones = { { zone = 1417, name = "Arathi Highlands", why = "made up" } }, pin = 1417 }
    local waits = { { key = "test:before", title = "Before" } }
    if only then
        line.key, line.quest, line.alone = nil, 900001, true
        nav.only = { at = 0, lines = waits, sorter = "custom", hidden = {} }
    end
    local behind = nav.only
    local focus, hidden, last, goals, plan = nav.focus, nav.hidden, { { key = "cross:test", toCont = 0 } }, { { key = "test:mine" } }, {}
    local seen = {}
    local function inside(tt)
        seen = { trip = RT.Rec() == nil and RT.Held("train:class") == nil and RT.on == nil, picks = not PK.Any() and nav.selectedKey == nil,
            route = F.State() == nil and nav.sorter == "distance" and #nav.focus == 0, hidden = next(nav.hidden) == nil, cross = C.last == nil,
            goals = N._Goals() == goals and N.plan == plan, mode = next(FM.State()) == nil and not FM.On() and nav.only == nil and not OQ.On() }
        -- (All that a careless test can do to them, and then an error.)
        nav.roundTrip, nav.sorter, nav.selectedKey, nav.hidden["test:x"] = nil, "distance", "test:x", true
        nav.focus[1] = { key = "test:x" }
        nav.only = { at = 1, lines = {} }
        ns.db.focusMode.on, ns.db.focusMode.pick = true, { first = "test:x" }
        RT.on, C.last, N.selection, N.trip, N.plan = {}, {}, { first = "test:x" }, { key = "test:x" }, { 1 }
        N._Goals({})
        tt:ok(true, "ran")
        error("stopped here", 0)
    end
    local acc = { passed = 0, failed = 0, checks = 0, out = {} }
    with(ns.db, "nav", nav, function() with(RT, "on", on, function() with(C, "last", last, function() with(N, "selection", pick, function()
    with(N, "trip", nil, function() with(N, "plan", plan, function() with(N, "planDirty", false, function()
    with(ns, "disposition", nil, function() with(ns, "diag", nil, function() with(ns.tests, "running", true, function()
    with(ns.db, "focusMode", mode, function() with(FM, "noData", nil, function() with(OQ, "testing", only, function()
        N._Goals(goals)
        ns.tests.RunOne("made-up", inside, acc)
        t:ok(acc.failed == 1 and acc.out[2] == "    error: stopped here", "it ran, to its error: " .. tostring(acc.out[2]))
        t:ok(seen.trip, "during it: no trip under way")
        t:ok(seen.picks, "nothing put first")
        t:ok(seen.route, "your usual order, not your custom route")
        t:ok(seen.hidden, "nothing hidden")
        t:ok(seen.cross, "and no crossing to lead to a step across the sea, wherever you stand")
        t:ok(seen.goals, "the route's steps are there")
        t:ok(seen.mode, "no Auto, and nothing waiting behind a custom route")
        t:ok(ns.tests.running == true, "and a test that ran another is still a test")
        t:ok(nav.roundTrip == trip and RT.on == on, "after it: the same trip")
        t:ok(nav.focus == focus and #focus == 1 and focus[1] == line, "the same custom route: its lines")
        t:eq(nav.sorter, "custom", "the same custom route: the order")
        t:eq(F.State(), "lines", "the same custom route: it leads")
        t:ok(nav.only == behind and OQ.On() == (only or false) and OQ.Is(900001) == (only or false), "only one quest, if it was")
        t:ok(not only or behind.lines == waits and #waits == 1 and behind.sorter == "custom", "your own custom route still waits behind it")
        t:ok(ns.db.focusMode == mode and mode.on and mode.custom == only and mode.pin == 1417 and #mode.zones == 1 and mode.pick == nil, "Auto as you had it")
        t:ok(N.selection == pick and nav.selectedKey == "test:mine" and N.trip == nil, "the same pick, nothing set off for")
        t:ok(nav.hidden == hidden and hidden["test:x"] == nil and C.last == last, "the same hidden steps and crossings")
        t:ok(N._Goals() == goals and N.plan == plan and N.planDirty == true, "the same steps in the same order, to be drawn again")
        -- The game stopped a test (R.MendLight), or a test that runs another: each goes back in turn.
        local n = A.Take()
        nav.sorter = "distance"
        A.Take()
        nav.roundTrip = { key = "test:x" }
        t:eq(A.BackAll(n), 2, "both put back")
        t:ok(nav.roundTrip == trip and nav.sorter == "custom" and nav.focus == focus and nav.only == behind, "and yours is there again")
    end) end) end)
    end) end) end) end) end) end) end) end) end) end)
end
ns:Register("test", "tests: a trip, picks and a custom route of yours are put aside for each test, and back exactly", function(t) yoursBack(t) end)
ns:Register("test", "tests: a custom route that's only one quest is put aside for each test, and back with yours behind it (26.53.215)", function(t) yoursBack(t, true) end)

-- Until 26.53.215 the inner run took the mark away: Auto was on again for the rest of the test, and answered "what leads?".
ns:Register("test", "tests: one that runs another is still a test after it, and your Auto stays out of it (26.53.215)", function(t)
    local FM, T = ns.focusMode, ns.tests
    local function acc() return { passed = 0, failed = 0, checks = 0, out = {} } end
    local mode = { on = true, zones = { { zone = 1417, name = "Arathi Highlands", why = "made up" } } }
    local seen = {}
    with(ns, "disposition", nil, function() with(ns, "diag", nil, function() with(ns.db, "focusMode", mode, function() with(FM, "noData", nil, function()
        with(T, "running", true, function()
            T.RunOne("made-up", function() error("stopped", 0) end, acc())
            t:ok(T.running == true and not FM.On(), "after an inner test, one with an error too: still a test, Auto doesn't lead")
        end)
        with(T, "running", nil, function()
            T.RunOne("made-up", function(tt)
                T.RunOne("made-up inside", function() seen.inner = T.running end, acc())
                seen.outer = T.running
                tt:ok(true)
            end, acc())
            seen.after = T.running
        end)
    end) end) end) end)
    t:ok(seen.inner == true and seen.outer == true, "both are tests to their end")
    t:eq(seen.after, nil, "and after the last one none is running")
end)

ns:Register("test", "tests: each starts with the Flow Router open and unfolded, however you keep yours (26.53.49)", function(t)
    local M, PV, nav, seen = ns.mapOverlay, ns.buttonPreview, ns.db.nav, nil
    with(nav, "wayFolded", true, function() with(nav, "mapListCollapsed", true, function() with(nav, "profPinned", "Mining", function() with(PV, "freshUntil", nil, function()
        A.Take()
        seen = { folded = M.WayFolded(), closed = nav.mapListCollapsed, pinned = nav.profPinned }
        nav.wayFolded, nav.profPinned = nil, "Fishing"
        PV.SetFresh(true)
        A.Back()
        t:ok(seen.folded == false and not seen.closed and seen.pinned == nil, "during a test: open, \"On your way\" unfolded, no drawer kept open")
        t:ok(M.WayFolded() and nav.mapListCollapsed == true and nav.profPinned == "Mining", "after it: folded as you keep it")
        t:eq(PV.freshUntil, nil, "and your buttons aren't \"just set up\" because a test clicked through the guide")
    end) end) end) end)
end)

ns:Register("test", "tests: each starts with your buttons not up for a key you just let go, and they fade on from there after it (26.53.193)", function(t)
    local PV = ns.buttonPreview
    with(PV, "setup", false, function() with(PV, "active", true, function() with(PV, "upFor", PV.LINGER - 0.5, function()
        A.Take()
        local up, upFor = PV.active, PV.upFor
        -- (A test that lets go itself: its own moment after, whatever was left of yours.)
        PV.Step(true, 0)
        PV.Step(false, PV.LINGER / 2)
        local still = PV.active
        PV.Step(false, PV.LINGER)
        local gone = not PV.active
        A.Back()
        t:ok(up == false and upFor == nil, "during a test: not up, nothing let go")
        t:ok(still and gone, "a key let go in it: up a moment after, then gone")
        t:ok(PV.active == true, "after it: yours are up as they were")
        t:near(PV.upFor, PV.LINGER - 0.5, 0.001, "and have as long to go as before")
        -- In edit mode they're up, in a test too.
        PV.setup = true
        A.Take()
        up = PV.active
        A.Back()
        t:ok(up == true, "in edit mode: up")
    end) end) end)
end)

ns:Register("test", "tests: each starts with no bar under the Flow Tracker, and leaves yours as they were (26.53.162)", function(t)
    local function bar(up)
        return { up = up, IsShown = function(b) return b.up end, Hide = function(b) b.up = false end, SetShown = function(b, on) b.up = on end }
    end
    local yours, other, made = bar(true), bar(false), bar(true)
    with(ns.routeTracker, "hung", { { bar = yours }, { bar = other } }, function()
        A.Take()
        local during = yours.up or other.up
        -- (One left up, as the tests of "Only this quest" did, and one made by the test.)
        other.up = true
        ns.routeTracker.hung[3] = { bar = made }
        A.Back()
        t:ok(not during, "none during a test")
        t:ok(yours.up == true, "yours is up again after it")
        t:ok(other.up == false and made.up == false, "what the test left up isn't")
    end)
end)

ns:Register("test", "tests: what a test's made-up steps set off isn't put on your list of problems (26.53.49)", function(t)
    local P, yours = ns.problems, { { kind = "off the route", where = "yours", text = "real", count = 1, last = 1 } }
    with(ns.db.diag, "problems", yours, function()
        A.Take()
        P.Note("off the route", "a test's", "made up")
        P.Note("off the route", "yours", "real")
        P.Note("blocked", "a real one", "whatever ran")
        local own = {}
        with(ns.db.diag, "problems", own, function()
            P.Note("off the route", "a test's", "looked at by the test")
            A.Take(); P.Note("off the route", "a test in a test", "made up"); A.Back()
        end)
        P.Note("off the route", "a test's", "after it")
        A.Back()
        t:ok(#yours == 2 and yours[1].count == 1 and yours[2].kind == "blocked", "yours: as it was, and the blocked action, which is real: " .. #yours)
        t:ok(#own == 1 and own[1].text == "looked at by the test", "a list the test put in itself gets what it notes")
        -- (This test's own run still holds: only with none running is a note yours.)
        P.Note("off the route", "yours", "real")
        t:eq(yours[1].count, 2, "and after it yours are counted again")
    end)
end)

-- (26.53.221) "lua error x2, Modules/Tests/ProfNear.lua:214": broken on purpose by a test, and on the player's list (1 Jan).
ns:Register("test", "tests: an error a test makes on purpose stays off your list of problems; one of Flow's own in a test is on it", function(t)
    local PR, FB, yours = ns.problems, ns.fallBack, ns.db.diag.problems
    local n = #yours
    local counts = {}
    for i, e in ipairs(yours) do counts[i] = e.count end
    FB.OnPurpose(function()
        t:ok(PR.onPurpose, "said while it lasts")
        FB.Try("a test's own", function() error("broken on purpose") end)
        PR.Caught("Interface/AddOns/Flow/Modules/Nav/MadeUp.lua:1: attempt to index a nil value")
    end)
    PR.Caught("Interface/AddOns/Flow/Modules/Tests/MadeUp.lua:1: broken on purpose")
    local same = #yours == n
    for i = 1, n do same = same and yours[i].count == counts[i] end
    t:ok(same, "nothing of it is on your list: " .. #yours .. " rows, " .. n .. " before")
    for i = #yours, n + 1, -1 do table.remove(yours, i) end
    t:ok(not PR.onPurpose, "and over after it")
    t:ok(not PR.Theirs("lua error", "Modules/Nav/Nav.lua:1") and not PR.Theirs("blocked", "X()"), "an error of Flow's own, or a blocked action, is kept whatever ran")
    t:ok(PR.Theirs("lua error", "Modules/Tests.lua:1") and PR.Theirs("lua error", "Modules/Tests/A.lua:1") and not PR.Theirs("lua error", "Modules/TestRun.lua:1"), "only the tests' own files are theirs")
    local ok = pcall(FB.OnPurpose, error, "a slip")
    t:ok(not ok and not PR.onPurpose and FB.strict, "one that breaks the test itself still fails it, and leaves nothing switched on")
end)

-- (26.53.221) The plan's trainer step asked about two real recipes, and failed from the day the player's own cook had asked Slagg.
ns:Register("test", "tests: what your trainers didn't teach you is put aside for each test, and back", function(t)
    local facts, recipe = ns.db.facts, "Made-up Omelette"
    local lacks, acc, seen = { Cooking = { [recipe] = 225 } }, { passed = 0, failed = 0, checks = 0, out = {} }, nil
    with(facts, "profLacks", lacks, function()
        t:ok(ns.facts.ProfNotTaught("Cooking", recipe, 212), "yours: not taught")
        with(ns, "disposition", nil, function() with(ns, "diag", nil, function() with(ns.tests, "running", true, function()
            ns.tests.RunOne("made-up", function(tt) seen = ns.facts.ProfNotTaught("Cooking", recipe, 212); tt:ok(true, "ran") end, acc)
        end) end) end)
        t:ok(seen == false, "during a test: nothing known")
        t:ok(facts.profLacks == lacks, "after it: yours again")
    end)
end)

ns:Register("test", "tests: the dungeon runs you've ticked are put aside for each test, and back (26.53.77)", function(t)
    local D, nav = ns.dungeons, ns.db.nav
    local run, go = { key = "test:", dungeon = 1, name = "Test Hall" }, { ["test:"] = true }
    local step = { key = "test:door", provider = "dungeon", points = { { cont = 0, wx = 0, wy = 0 } } }
    with(nav, "dungeonRun", run, function() with(nav, "dungeonOnly", true, function() with(nav, "dungeonGo", go, function()
        t:eq(#D:AwayGoals({ step }, 1), 1, "on your route: its entrance on the other continent is a row under the Flow Router's")
        A.Take()
        local prepared, only, rows, going = D:Prepared(), nav.dungeonOnly, #D:AwayGoals({ step }, 1), D.GoingIn("test:")
        nav.dungeonRun.key, nav.dungeonOnly = "test:other", true
        A.Back()
        t:ok(prepared == nil and only == nil and not going, "during a test: none")
        t:eq(rows, 0, "and no row of it")
        t:ok(nav.dungeonRun == run and run.key == "test:" and nav.dungeonOnly == true and nav.dungeonGo == go, "after it: yours, as it was")
    end) end) end)
end)

ns:Register("test", "tests: what you chose for your professions is put aside for each test, and back (26.53.115)", function(t)
    local SP, PC, CA, PF, pr, crafting = ns.skillPlan, ns.profChoice, ns.craftAim, ns.profFocus, ns.db.prof, ns.db.crafting
    -- Yours, as odd as they come: every craft bought for and pushed to the cap, herbs sold, professions mode on, a plan of your own.
    local odd = { choice = { ["First Aid"] = "fast", Alchemy = "notnow", Cooking = "fast" }, gold = { Herbalism = true }, keepFor = { Tailoring = true },
        sellFrom = { Fishing = { Cooking = true } }, mustBuy = { Cooking = true }, focus = { on = true, all = true, picks = {}, buy = true },
        plan = { { name = "Tailoring" } }, chosen = true, aimAt = { Cooking = { key = "cap", at = 1 } } }
    local aim, active, was = { ["First Aid"] = "cap", Cooking = "cap" }, { Cooking = 300 }, {}
    for _, k in ipairs(PC.SAVED) do was[k] = pr[k] end
    local wasAim, wasActive, stops, buys = crafting.aim, crafting.active, SP.lastStops, ns.craftPlan.buys
    local seen, acc = {}, { passed = 0, failed = 0, checks = 0, out = {} }
    local ok, err = pcall(function()
        for _, k in ipairs(PC.SAVED) do pr[k] = odd[k] end
        crafting.aim, crafting.active = aim, active
        t:eq(SP.Pace("First Aid", 10), SP.FAST_TARGET, "yours: First Aid is bought up to 300")
        with(ns, "disposition", nil, function() with(ns, "diag", nil, function() with(ns.tests, "running", true, function()
            ns.tests.RunOne("made-up", function(tt)
                seen = { pace = SP.Pace("First Aid", 10), aim = CA.Get("First Aid"), fast = PC.AnyFast(), sold = next(PC.Old("Herbalism").gold) ~= nil,
                    plan = ns:ProfessionPlan() == odd.plan, held = next(crafting.active) ~= nil }
                PF.testing = true
                seen.mode = PF.On()
                PF.testing = nil
                PC.SetSoldFrom("Fishing", "Cooking", true)
                CA.Store("First Aid", "pace")
                pr.choice, SP.lastStops, ns.craftPlan.buys = { ["First Aid"] = "notnow" }, {}, {}
                tt:ok(true, "ran")
            end, acc)
            -- The one that failed on 31 December, and the plan's others that ask for a pace.
            for _, name in ipairs({ "skillplan: the skill that's right for your level", "crafting past the goal: what more gives, and the aim you pick" }) do
                ns.tests.RunOne(name, ns:Get("test", name), acc)
            end
        end) end) end)
        t:eq(acc.failed, 0, "they pass whatever you chose: " .. table.concat(acc.out, " "))
        t:ok(seen.pace == 75 and seen.aim == "carry" and not seen.fast, "during a test: your level's pace, use what you carry, nothing bought")
        t:ok(not seen.sold and not seen.plan and not seen.held and not seen.mode, "nothing sold off, no plan of yours, none under way, no professions mode")
        for _, k in ipairs(PC.SAVED) do t:ok(pr[k] == odd[k], "after it: yours again, " .. k) end
        t:ok(crafting.aim == aim and aim["First Aid"] == "cap" and crafting.active == active, "the aims too, untouched")
        t:ok(SP.lastStops == stops and ns.craftPlan.buys == buys, "and the steps your plan has")
    end)
    for _, k in ipairs(PC.SAVED) do pr[k] = was[k] end
    crafting.aim, crafting.active = wasAim, wasActive
    PC.ForgetPlans()
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "tests: a verdict a test decided by its own choices isn't left on your bags (26.53.115)", function(t)
    local D = ns.disposition
    local cache, gen, key = D._cache, D.gen, D.keyGen
    local yours = { action = "keep" }
    cache["test:yours"] = yours
    D.TestKeep()
    cache["test:yours"], cache["test:new"], D.decided = { action = "sell" }, { action = "sell" }, D.decided + 2
    t:eq(D.TestBack(), false, "none forgotten")
    t:ok(cache["test:new"] == nil and cache["test:yours"] == yours, "what it decided is gone, yours stays")
    t:ok(D.gen > gen and D.keyGen > key, "and whoever goes by the count looks again")
    gen = D.gen
    D.TestKeep()
    D.TestBack()
    t:eq(D.gen, gen, "none decided: nothing to look at again")
    cache["test:yours"] = nil
end)
