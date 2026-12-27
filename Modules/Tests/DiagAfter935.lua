-- Self-tests for what the diagnostics of 12 Dec 21:07 (on 0.35.935) showed, fixed in 0.35.938. Same harness
-- as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
--   * a Lua error in a helper with 58 callers named no caller: errors keep the lines they were called through;
--   * a flight point, a dock or a step with no spot isn't measured to;
--   * after a load, the step first at logout is weighed even when the first plans came without it;
--   * a step done, and the one before it back first, isn't a flip;
--   * the cooldowns row's record tells a spell that is on you from its countdown;
--   * opening the bank waits for the verdicts instead of deciding them all in that frame.

local _, ns = ...

local with = ns.tests.With

local function boom(a) return a.b end

ns:Register("test", "problems: a Lua error keeps the lines of Flow's files it was called through, and nothing else", function(t)
    local PR = ns.problems
    -- The two ways the game writes a stack (debugstack, and taint.log's).
    local stack = table.concat({
        "[Interface/AddOns/Flow/Modules/Problems.lua]:120: in function 'ChainNow'",
        "[Interface/AddOns/Flow/Modules/Diag.lua]:318: in function <Interface/AddOns/Flow/Modules/Diag.lua:316>",
        "[Interface/AddOns/Flow/Modules/Nav/Nav.lua]:32: in function <Interface/AddOns/Flow/Modules/Nav/Nav.lua:31>",
        "[Interface/AddOns/Flow/Modules/Nav/Nav.lua]:5724: in function <Interface/AddOns/Flow/Modules/Nav/Nav.lua:5650>",
        "[Interface/AddOns/Flow/Modules/Nav/Nav.lua]:7012: in function 'update'",
        "[Interface/AddOns/Blizzard_SharedXML/Mixin.lua]:10: in function 'Somebody'",
        "[C]: in function 'xpcall'",
        "Interface/AddOns/Flow/Core.lua:76 runOne()",
    }, "\n")
    t:eq(PR.Chain(stack, "Nav.lua:32"), "Nav.lua:5724 < Nav.lua:7012 < Core.lua:76", "from the erroring line on: its callers in Flow's files, nearest first")
    t:eq(PR.Chain(stack, nil), "Diag.lua:318 < Nav.lua:32 < Nav.lua:5724 < Nav.lua:7012 < Core.lua:76", "the erroring line not known: every line of Flow's (never Problems.lua's own)")
    t:eq(PR.Chain("[C]: in function 'error'\n[Interface/AddOns/Other/X.lua]:5: in main chunk"), nil, "nothing of Flow's: no chain")
    t:eq(PR.Chain(nil), nil, "no stack: none")
    local long = {}
    for i = 1, 20 do long[i] = "[Interface/AddOns/Flow/Modules/X.lua]:" .. i .. ": in function 'f'" end
    local _, seps = PR.Chain(table.concat(long, "\n")):gsub(" < ", "")
    t:eq(seps, PR.CHAIN - 1, "at most " .. PR.CHAIN .. " callers")
    local chain = PR.Chain("[C:\\Users\\Somebody\\WoW\\Interface\\AddOns\\Flow\\Modules\\Nav\\Nav.lua]:12: in function 'x'")
    t:eq(chain, "Nav.lua:12", "a folder on the PC isn't in it: " .. tostring(chain))
    -- A caught error (the arrow's ticker): the chain goes on its record, and the list shows it.
    with(ns.db.diag, "problems", {}, function()
        local lastChain, lastFor = PR.lastChain, PR.lastChainFor
        local ok, err = PR.Call(function() return boom(nil) end)
        t:ok(not ok and tostring(err):find("attempt to index", 1, true) ~= nil, "P.Call hands the error on as pcall would: " .. tostring(err))
        local e = PR.Caught(err)
        t:ok(e ~= nil and e.kind == "lua error", "it's on the list")
        if debugstack then
            t:ok(e and type(e.chain) == "string" and e.chain:find("DiagAfter935.lua:", 1, true) ~= nil, "with who called it: " .. tostring(e and e.chain))
            local lines = table.concat(PR.LinesOf(ns.db.diag.problems), "\n")
            t:ok(lines:find("called through: ", 1, true) ~= nil, "the diagnostics say it")
        end
        local e2 = PR.Caught("Interface/AddOns/Flow/Modules/Other.lua:5: attempt to index a nil value")
        t:ok(e2 ~= nil and e2.chain == nil, "another error doesn't take that chain")
        PR.lastChain, PR.lastChainFor = lastChain, lastFor
    end)
    local okC, a, b = PR.Call(function() return 1, 2 end)
    t:ok(okC and a == 1 and b == 2, "no error: fn's own results")
end)

ns:Register("test", "nav: a flight point or a step Flow has no spot for isn't measured to (no error)", function(t)
    local N = ns.nav
    -- A flight point known by name alone (the flight map listed it) beside one with its spot.
    with(ns.db, "flights", { ["Nowhere, Test"] = { cont = 0 }, ["Somewhere, Test"] = { cont = 0, wx = 30, wy = 40 } }, function()
        local ok, name, d = pcall(N.NearestFlightMaster, 0, 0, 0)
        t:ok(ok, "asking for the nearest flight master runs: " .. tostring(name))
        t:ok(ok and name == "Somewhere, Test" and d == 50, "the one with a spot, 50 yd off")
    end)
    with(ns.db, "flights", { ["Nowhere, Test"] = { cont = 0 } }, function()
        local ok, name = pcall(N.NearestFlightMaster, 0, 0, 0)
        t:ok(ok and name == nil, "only one without a spot: none")
    end)
    -- A plan whose first step has no spot: its change isn't noted (there are no yards to say), and nothing errors.
    local ok, err = pcall(N.NoteFirst, { { goal = { key = "test:nospot", text = "No spot" }, point = { cont = 0 } } }, { cont = 0, wx = 0, wy = 0 })
    t:ok(ok, "noting a first step with no spot runs: " .. tostring(err))
    ok, err = pcall(N.NoteFirst, { { goal = { key = "test:nospot", text = "No spot" }, point = { cont = 0, wx = 1, wy = 1 } } }, { cont = 0 })
    t:ok(ok, "or with no spot for you: " .. tostring(err))
end)

ns:Register("test", "login promise: the step first at logout is weighed even when the first plans came without it", function(t)
    local LP, RW, FS, P, N = ns.loginPromise, ns.routeWatch, ns.flightStep, ns.planner, ns.nav
    local login = LP.login
    local ok, err = pcall(with, RW, "recordInTests", true, function()
        -- The reload of 18:13: at logout "Fly from Undercity to The Sepulcher" (for Arugal Must Die).
        local rec = { key = "flight:Undercity>The Sepulcher", text = "Fly from Undercity to The Sepulcher", why = "arrived", leads = "pickup:arugal" }
        LP.login = { rec = rec, at = 1000, away = 7, state = "waiting" }
        -- The first plan: four steps, the logout's not among them yet.
        local key, waits = LP.Pending({ ["5763:done"] = true }, 1001)
        t:ok(key == nil and waits == true, "not on the route yet: owed, so no other step is held first meanwhile")
        t:eq(LP.login.cameAfter, nil, "(not come in yet)")
        -- A second later the step the flight was for has come in.
        key, waits = LP.Pending({ ["5763:done"] = true, ["pickup:arugal"] = true }, 1002)
        t:ok(key == "pickup:arugal" and waits == false, "on the route now: it's the step to keep (the one the flight was for)")
        t:eq(LP.login.cameAfter, 2, "how late it came in is kept for the diagnostics")
        -- The flight step for it goes first again (FlightStep.lua), though another step led the plan before.
        local goals = { { key = "5763:done" }, { key = "pickup:arugal" }, { key = "flight:Undercity>The Sepulcher", flightFor = "pickup:arugal" } }
        t:eq(FS.First(goals, nil, nil, key), "flight:Undercity>The Sepulcher", "its flight step leads, as at logout")
        t:eq(FS.First(goals, nil, nil, "5763:done"), nil, "(going by the plan before, it didn't: the bug)")
        -- And the planner keeps it against the step the first plan had put first.
        local function goal(k, x) return { key = k, text = k, points = { { cont = 0, wx = x, wy = 0 } } } end
        local was = { P.steady, P.travelHold, P.keepWhy }
        local okP, plan = pcall(with, ns, "Log", function() end, function()
            local arugal, hunting = goal("pickup:arugal", 400), goal("5763:done", -300)
            local got = P:Plan({ cont = 0, wx = 0, wy = 0 }, { arugal, hunting }, { areaFirst = false, keep = key, keepCostly = LP.Costly(rec) })
            t:eq(got and got[1].goal.key, "pickup:arugal", "kept first: the other order doesn't save enough")
        end)
        P.steady, P.travelHold, P.keepWhy = was[1], was[2], was[3]
        t:ok(okP, "the plan runs: " .. tostring(plan))
        -- After LP.WAIT it's let go; decided logins and none at all ask nothing.
        key, waits = LP.Pending({ ["5763:done"] = true }, 1000 + LP.WAIT + 1)
        t:ok(key == nil and waits == false, "never came in: let go after " .. LP.WAIT .. " s")
        LP.login.state = "kept"
        key, waits = LP.Pending({ ["pickup:arugal"] = true }, 1002)
        t:ok(key == nil and waits == false, "decided: nothing owed")
        LP.login = nil
        key, waits = LP.Pending({}, 1002)
        t:ok(key == nil and waits == false, "no logout saved: nothing owed")
        -- N:Options itself: while the logout's step is owed, no step is first as "only just became first".
        local forced, sinceKey, since = RW.forced, RW.sinceKey, RW.since
        local cur = N.current and N.current.goal and N.current.goal.key
        if cur and not (InCombatLockdown and InCombatLockdown()) then
            RW.sinceKey, RW.since = cur, time()
            LP.login = { rec = { key = "test:not-on-the-route" }, at = time(), state = "waiting" }
            local okO, opts = pcall(N.Options, N)
            t:ok(okO and type(opts) == "table", "N:Options runs after a load: " .. tostring(opts))
            t:ok(not (RW.forced and RW.forced.by == "settling"), "and holds no step as settling while the logout's is owed")
        end
        RW.forced, RW.sinceKey, RW.since = forced, sinceKey, since
    end)
    LP.login = login
    t:ok(ok, "the test ran through: " .. tostring(err))
end)

ns:Register("test", "route changes: the step before coming back after one was done isn't a flip", function(t)
    local RW = ns.routeWatch
    -- 20:31:14 "Learn the flight path: Urda" went first (urgent); 20:32:03, learned, the step before was back.
    local h = { { t = 100, from = "dragonmaw", to = "urda" } }
    t:ok(RW.IsFlip(h, { t = 149, from = "urda", to = "dragonmaw" }), "back to the one before while the other is still on the route: a flip")
    t:ok(not RW.IsFlip(h, { t = 149, from = "urda", to = "dragonmaw", fromGone = true }), "the other is done (off the route): the route carrying on, no flip")
    -- Through RW.Changed, as Nav.lua's N.NoteFirst calls it (old.gone: the old first step isn't on the plan).
    local was = { RW.history, RW.flips, RW.forced, RW.lastDiff, RW.sinceKey, RW.since, RW.trip0 }
    local ok, err = pcall(with, ns.problems, "Note", function() end, function()
        RW.history, RW.flips, RW.forced, RW.lastDiff = {}, 0, nil, nil
        RW.Changed({ key = "dragonmaw", text = "Accept: Dragonmaw Rumors", onRoute = true }, { key = "urda", text = "Learn the flight path: Urda", yards = 80 }, 25, nil, 100)
        local e = RW.Changed({ key = "urda", text = "Learn the flight path: Urda", gone = true }, { key = "dragonmaw", text = "Accept: Dragonmaw Rumors", yards = 87 }, 25, nil, 149)
        t:ok(e and e.fromGone == true and not e.flip, "the change is kept, not marked FLIP")
        t:eq(RW.flips, 0, "and not counted as one")
        -- Two steps that really swap (both still on the route) are still caught.
        RW.Changed({ key = "dragonmaw", onRoute = true }, { key = "kenata", yards = 10 }, 25, nil, 200)
        e = RW.Changed({ key = "kenata", onRoute = true }, { key = "dragonmaw", yards = 10 }, 25, nil, 220)
        t:ok(e and e.flip == true and RW.flips == 1, "a real swap is still a flip")
    end)
    RW.history, RW.flips, RW.forced, RW.lastDiff, RW.sinceKey, RW.since, RW.trip0 = was[1], was[2], was[3], was[4], was[5], was[6], was[7]
    t:ok(ok, "the record runs: " .. tostring(err))
end)

ns:Register("test", "cooldowns: the record tells a spell that is on you from its countdown, and marks only a countdown that overstays", function(t)
    local CD = ns.cooldowns
    t:eq(CD.Phase("on"), "on", "on you")
    t:eq(CD.Phase("readable"), "timed", "a countdown Flow reads")
    t:eq(CD.Phase("duration"), "timed", "one the game draws")
    -- Prowl as the snapshot had it: one look as a 10 s countdown, hidden 3 s ("on"), then its real 10 s.
    local hist, up = {}, {}
    CD.Note(hist, up, { Prowl = { how = "readable", left = 10, base = 10 } }, 100, "a")
    CD.Note(hist, up, { Prowl = { how = "on", base = 10 } }, 100.2, "b")
    t:eq(#hist, 0, "the one look before Flow saw it was held isn't a line")
    CD.Note(hist, up, { Prowl = { how = "on", base = 10 } }, 102, "c")
    CD.Note(hist, up, { Prowl = { how = "readable", left = 10, base = 10 } }, 103.2, "d")
    t:ok(#hist == 1 and hist[1]:find("Prowl was on you 3 s", 1, true) ~= nil, "hidden for 3 s: a line of its own: " .. tostring(hist[1]))
    CD.Note(hist, up, { Prowl = { how = "readable", left = 0.4, base = 10 } }, 112.8, "e")
    CD.Note(hist, up, {}, 113.4, "f")
    t:ok(#hist == 2 and hist[2]:find("Prowl stood 10 s", 1, true) ~= nil, "then its countdown: " .. tostring(hist[2]))
    t:ok(not table.concat(hist, " "):find("LONGER", 1, true), "13 s on the row in all, and nothing overstayed")
    -- A spell on you for a long time (Dash's 15 s, a rogue hidden for minutes) is never an overstay.
    hist, up = {}, {}
    CD.Note(hist, up, { Stealth = { how = "on", base = 10 } }, 0, "")
    CD.Note(hist, up, {}, 600, "")
    t:ok(hist[1]:find("was on you 600 s", 1, true) ~= nil and not hist[1]:find("LONGER", 1, true), "on you ten minutes: said, not marked")
    -- Cast again the moment it's ready: a new line, not one countdown that ran twice as long.
    hist, up = {}, {}
    CD.Note(hist, up, { Growl = { how = "readable", left = 10, base = 10 } }, 0, "")
    CD.Note(hist, up, { Growl = { how = "readable", left = 0.3, base = 10 } }, 9.7, "")
    CD.Note(hist, up, { Growl = { how = "readable", left = 10, base = 10 } }, 10.2, "")
    CD.Note(hist, up, {}, 20.3, "")
    t:ok(#hist == 2 and not table.concat(hist, " "):find("LONGER", 1, true), "two casts, two lines, neither overstays: " .. table.concat(hist, " | "))
    -- In a fight the time isn't read: the spell's own cooldown is what it's held to.
    hist, up = {}, {}
    CD.Note(hist, up, { Bash = { how = "duration", base = 60 } }, 0, "")
    CD.Note(hist, up, {}, 61, "")
    t:ok(hist[1]:find("its cooldown is 60 s", 1, true) ~= nil and not hist[1]:find("LONGER", 1, true), "gone on time: " .. tostring(hist[1]))
    CD.Note(hist, up, { Bash = { how = "duration", base = 60 } }, 100, "")
    CD.Note(hist, up, {}, 400, "")
    t:ok(hist[2]:find("LONGER THAN ITS COOLDOWN", 1, true) ~= nil, "five minutes for a one-minute spell: marked: " .. tostring(hist[2]))
    -- The mouse: set after the hover scripts, so a face still lets left-clicks through (26.52.75: not the right one).
    local faces = CD._Faces and CD._Faces() or {}
    local face = faces[1]
    if face and face.ShouldButtonPassThrough and not InCombatLockdown() then
        t:ok(face:ShouldButtonPassThrough("LeftButton"), "a face with its hover scripts on lets a left-click through")
    end
    if face then t:ok(table.concat(CD.Lines(), "\n"):find(ns.MouseWords(face), 1, true) ~= nil, "and the diagnostics say what the face itself says") end
end)

-- 26.52.72: "The flow arrow is saying to go back to the bank and put 4 stacks away, but when I get there, the banker
-- says that there's nothing to move": the 4 were counted before they were put away.
ns:Register("test", "banker: the route's bank step goes once the bank shows nothing is left to put away", function(t)
    local B, D = ns.banker, ns.disposition
    local L = B._bagLook
    t:eq(type(B.LookSoon), "function", "the look for it is there")
    local was = { stacks = L.stacks, free = L.free, take = L.take, at = L.at, busy = L.busy, dirty = L.dirty, waiting = L.waiting }
    local steps, held, asked, start = {}, nil, 0, B.BagLookStart
    local ok, err = pcall(function()
        L.stacks, L.free, L.take, L.busy, L.waiting = 4, 12, {}, false, false
        with(ns.db.banker, "off", nil, function()
        with(D, "WhenWarm", function(fn) held = fn return false end, function()
        with(B, "List", function() return {} end, function()
        with(B, "TakeOut", function() return {} end, function()
        with(ns, "InFight", function() return false end, function()
        with(ns.nav, "RequestCollect", function() asked = asked + 1 end, function()
        with(B, "BagLookStart", function() return start(function(fn) steps[#steps + 1] = fn end) end, function()
            t:eq(B.LookSoon(), true, "the bank opens: a look is on its way")
            t:eq(L.stacks, 4, "until then the last count")
            local first = held
            B.LookSoon()
            t:ok(held == first, "asked again meanwhile: one look answers both")
            held()
            steps[1](); steps[2]()
            t:eq(L.stacks, 0, "nothing left to put away")
            t:eq(asked, 1, "and the route is told, so the step goes")
        end) end) end) end) end) end) end)
    end)
    for _, k in ipairs({ "stacks", "free", "take", "at", "busy", "dirty", "waiting" }) do L[k] = was[k] end
    t:ok(ok, "ran: " .. tostring(err or ""))
end)

ns:Register("test", "banker: opening the bank waits for Flow's verdicts instead of deciding them all in that frame", function(t)
    local B, D = ns.banker, ns.disposition
    t:eq(type(B.BankOpened), "function", "the bank's opening is a function of its own")
    with(ns.db.banker, "off", nil, function()
        local asked, held, lists = nil, nil, 0
        with(D, "WhenWarm", function(fn, bank) asked, held = bank, fn return false end, function()
            with(B, "TakeOut", function() lists = lists + 1 return {} end, function()
                with(B, "List", function() lists = lists + 1 return {} end, function()
                    local ok, now = pcall(B.BankOpened)
                    t:ok(ok and now == false, "verdicts still being decided: it waits: " .. tostring(now))
                    t:ok(asked == true and type(held) == "function", "for the bank's things too, with the look left for after")
                    t:eq(lists, 0, "and no list is made in that frame")
                    -- Decided: the look runs (away from a bank it has nothing to do).
                    if held and not B.AtBank() then
                        t:ok(pcall(held), "the look left behind runs")
                        t:eq(lists, 0, "with the bank shut meanwhile: nothing")
                    end
                end)
            end)
        end)
    end)
    with(ns.db.banker, "off", true, function()
        local asked = false
        with(D, "WhenWarm", function() asked = true return false end, function()
            t:eq(B.BankOpened(), false, "Flow Banker switched off: nothing")
        end)
        t:ok(not asked, "and nothing asked for")
    end)
end)
