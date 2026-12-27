-- Self-tests for running the self-tests (Modules/TestRun.lua, 26.52.47): a run is kept as it goes, stops by
-- itself in time, carries on where it was, and one the game stops half-way loses nothing and leaves nothing
-- behind. All on made-up tests, a made-up clock and made-up saved data.

local _, ns = ...
local with = ns.tests.With

-- A list of n made-up tests of ms each, and what they ran with. bad = { [i] = fn instead }
local function made(n, ms, bad)
    local w = { now = 0, ran = {} }
    w.list = {}
    for i = 1, n do
        w.list[i] = { "made-up: " .. i, function(t)
            w.now = w.now + ms
            w.ran[#w.ran + 1] = i
            if bad and bad[i] then bad[i](t, w) else t:ok(true, "fine") end
        end }
    end
    -- (As Tests.lua runs one, without what goes round it.)
    w.one = function(name, fn, acc)
        local fails, checks = {}, 0
        local t = { ok = function(_, c, msg) checks = checks + 1; if not c then fails[#fails + 1] = msg end end }
        local ok, err = pcall(fn, t)
        if not ok then fails[#fails + 1] = "error: " .. tostring(err) end
        acc.checks = acc.checks + checks
        if #fails == 0 then acc.passed = acc.passed + 1 else
            acc.failed = acc.failed + 1
            acc.out[#acc.out + 1] = "FAIL " .. name
            for _, f in ipairs(fails) do acc.out[#acc.out + 1] = "    " .. f end
        end
        return ok
    end
    function w.go(st, o)
        o = o or {}
        o.clock, o.one, o.most = function() return w.now end, w.one, o.most or 1000
        return ns.testRun.Go(w.list, st, o)
    end
    return w
end

ns:Register("test", "tests: a run stops by itself in time, and the next one carries on until all are done", function(t)
    local R = ns.testRun
    local w = made(10, 100, { [7] = function(tt) tt:ok(false, "the seventh fails") end })
    local st = R.New("1.2.3", 10, R.Sign(w.list))
    t:eq(w.go(st, { most = 350 }), "more", "350 ms for tests of 100: it stops before the end")
    t:eq(st.i, 4, "having done what fitted")
    t:ok(st.passed == 4 and st.failed == 0 and st.checks == 4 and st.now == nil, "their results kept")
    t:ok(R.Fits(st, "1.2.3", w.list), "the kept run can be carried on")
    t:ok(not R.Fits(st, "1.2.4", w.list), "not by another version")
    t:ok(not R.Fits(st, "1.2.3", made(11, 1).list), "nor with more tests")
    local other = made(10, 1).list
    t:ok(R.Fits(st, "1.2.3", other), "the same names: the same tests")
    other[3], other[4] = other[4], other[3]
    t:ok(not R.Fits(st, "1.2.3", other), "in another order they aren't the ones ticked off")
    t:eq(w.go(st, { most = 1000, till = 1000, since = 700 }), "more", "what the diagnostics took before counts too")
    t:eq(st.i, 7, "three more")
    t:eq(w.go(st, { most = 1000, till = 1000, since = 5000 }), "more", "already late")
    t:eq(st.i, 8, "one test all the same: it always gets further")
    t:eq(w.go(st), "done", "and the rest")
    t:eq(table.concat(w.ran, " "), "1 2 3 4 5 6 7 8 9 10", "each test once, in order")
    t:ok(st.passed == 9 and st.failed == 1 and st.checks == 10, "the same tally as all at once")
    t:ok(st.out[1] == "FAIL made-up: 7" and st.out[2] == "    the seventh fails", "the failure and its words kept over the parts")
    t:eq(st.ms, 1000, "the time added up")
    t:ok(R.MOST < R.UNTIL and R.UNTIL < R.DOUBT and R.DOUBT < 19000, "Flow stops well before the game did (19.5 s of tests, 22 s in all)")
    t:ok(R.MOST <= 1500, "and long before you'd notice: 1.5 s of a reload at most")
end)

ns:Register("test", "tests: a test the game stops isn't a failure, keeps what was done, and goes first next time", function(t)
    local R = ns.testRun
    local stop = function(_, w) if not w.fast then w.now = w.now + 19000; error("Interface/AddOns/Flow/x.lua:1: script ran too long", 0) end end
    local w = made(6, 10, { [4] = stop })
    local st = R.New("1.2.3", 6)
    t:eq(w.go(st, { most = 1e6 }), "cut", "it stops there")
    t:ok(st.i == 3 and st.passed == 3 and st.failed == 0, "three passed, none failed")
    t:eq(st.now, "made-up: 4", "the test it was in is known")
    t:eq(R.Cut(st, 19040), "made-up: 4", "and noted")
    t:ok(st.now == nil and st.cut.name == "made-up: 4" and st.cut.ms == 19040 and st.i == 3, "without counting it")
    t:eq(R.Cut(st, 1), nil, "once")
    w.fast = true
    t:eq(w.go(st, { most = 1e6 }), "done", "next time it's the first one tried, and all are done")
    t:ok(st.passed == 6 and st.failed == 0, "nothing lost")

    -- Stopped every time: it takes too long, and the run gets past it.
    w = made(3, 10, { [2] = stop })
    st = R.New("1.2.3", 3)
    w.go(st, { most = 1e6 }); R.Cut(st, 1)
    t:eq(w.go(st, { most = 1e6 }), "cut", "again")
    R.Cut(st, 1)
    t:ok(st.i == 2 and st.failed == 1 and st.out[2]:find("takes too long", 1, true) ~= nil, "twice: a failure that says why: " .. tostring(st.out[2]))
    t:eq(w.go(st, { most = 1e6 }), "done", "and on to the last")

    -- The game can also stop a click inside a test, which the test sees as a click that didn't work.
    w = made(3, 10, { [2] = function(tt, ww) if not ww.fast then ww.now = ww.now + R.DOUBT end tt:ok(ww.fast, "the click works") end })
    st = R.New("1.2.3", 3)
    t:eq(w.go(st, { most = 1e6 }), "cut", "a failure this late isn't believed")
    R.Cut(st, 1); w.fast = true; w.now = 0
    t:eq(w.go(st, { most = 1e6 }), "done", "it's tried again")
    t:eq(st.failed, 0, "and passed")
end)

ns:Register("test", "tests: a run the game stops outside any test, or that nothing after survived, is found again", function(t)
    local R = ns.testRun
    -- The game's stop raised in the runner itself: Go never returns.
    local w = made(4, 10)
    local st = R.New("1.2.3", 4)
    local one = w.one
    w.one = function(name, fn, acc) one(name, fn, acc); if #w.ran == 3 then error("script ran too long", 0) end return true end
    t:ok(not pcall(w.go, st), "it falls out of the run")
    t:ok(st.i == 2 and st.now == "made-up: 3", "two kept, and the test it was in")
    t:eq(R.LeftOver(st, "1.2.3"), "cut", "at the next login it's seen")
    R.Cut(st, 1)
    w.one = one
    t:eq(w.go(st), "done", "and carried on")
    t:eq(st.passed, 4, "all four")
    -- Stopped just after a test was counted: it isn't run or counted twice.
    st = R.New("1.2.3", 4)
    R.Count(st, 1, "made-up: 1", { passed = 1, failed = 0, checks = 1, out = {} }, 5)
    st.now, st.nowAt = "made-up: 1", 1
    t:eq(R.Cut(st, 1), nil, "already counted")
    t:ok(st.i == 1 and st.passed == 1 and not next(st.cuts), "left as it was")
    t:eq(R.LeftOver(st, "1.2.3"), nil, "a run that stopped by itself is nothing to report")
    t:eq(R.LeftOver(st, "1.2.4"), "older", "another version's is dropped: its results say nothing about this one")
    t:eq(R.LeftOver({ version = "1.2.3", i = 4 }, "1.2.3"), "older", "and so is one kept the way it was before 26.52.104")
    t:eq(R.LeftOver(nil, "1.2.4"), nil, "no run: nothing")
end)

ns:Register("test", "tests: what a stopped test had changed in the saved data is put back, in the same tables", function(t)
    local R = ns.testRun
    local db = { nav = { on = true, picked = { 1, 2 } }, sell = { mine = { [5] = "keep" } }, diag = { log = { "a" } } }
    db.alias = db.nav.picked   -- (one table in two places)
    db.nav.up = db             -- (and one that goes round)
    local nav, picked, mine = db.nav, db.nav.picked, db.sell.mine
    local c = R.Copy(db, { diag = true })
    t:eq(R.PutBack(c), 0, "nothing changed: nothing put back")
    db.nav = { on = false }; nav.on = nil; picked[2] = 9; picked[3] = 3; mine[5] = nil; mine[6] = "sell"
    db.new = {}; db.diag.log[2] = "b"
    t:ok(R.PutBack(c) >= 7, "each change is put back")
    t:ok(rawequal(db.nav, nav) and rawequal(db.nav.picked, picked) and rawequal(db.sell.mine, mine) and rawequal(db.alias, picked), "the tables are the ones they were")
    t:ok(nav.on == true and #picked == 2 and picked[2] == 2 and mine[5] == "keep" and mine[6] == nil and db.new == nil, "with what was in them")
    t:eq(db.diag.log[2], "b", "what's being written meanwhile is left alone")

    -- Flow's functions, for a test that stood in for one by hand.
    local a, b = function() end, function() end
    local root = { nav = { Go = a }, Top = a }
    local kept = R.Functions(root)
    root.nav.Go, root.Top = b, nil
    t:eq(R.FunctionsBack(kept), 2, "both seen")
    t:ok(root.nav.Go == a and root.Top == a, "both back")
end)

ns:Register("test", "tests: values stood in are put back even when the test never reaches its end", function(t)
    local box, inner = { v = 1 }, { w = 1 }
    -- (Stopped between standing in and putting back: as many as are still in are put back, newest first.)
    with(box, "v", 2, function()
        with(inner, "w", 2, function()
            t:eq(ns.tests.Unwind(1e9), 0, "none beyond the last")
            t:eq(box.v + inner.w, 4, "both stand in")
        end)
        t:eq(inner.w, 1, "the inner one is back, the outer still in: " .. tostring(box.v))
    end)
    t:eq(box.v, 1, "both back")
    with(box, "v", 2, function() with(box, "v", 3, function() end) t:eq(box.v, 2, "one value twice: each in its turn") end)
    t:eq(box.v, 1, "and back to the first")
end)

ns:Register("test", "tests: not run once the game has let go of the character", function(t)
    local R = ns.testRun
    t:ok(R.GameGone(0, 0), "no money and no XP bar: gone (a logout)")
    t:ok(not R.GameGone(0, 400), "a new character without a copper: still here")
    t:ok(not R.GameGone(372448, 0), "the highest level, with money: still here")
    t:ok(not R.GameGone(nil, nil), "hidden: not known to be gone")
    if InCombatLockdown() then return end
    local how, went = nil, false
    with(R, "Gone", function() return true end, function()
        with(R, "Open", function() went = true end, function()
            how = R.AtLogout(0)
        end)
    end)
    t:ok(not went, "no run is begun or carried on")
    t:eq(how, "gone", "it waits for the next reload")
end)

ns:Register("test", "tests: a run that isn't whole says so, and is due again", function(t)
    local R, Due = ns.testRun, ns.tests.Due
    local st = R.New("1.2.3", 2124)
    st.i, st.passed, st.failed, st.checks, st.parts = 1400, 1399, 1, 20000, 1
    t:eq(R.Num(2124), "2,124", "a comma in thousands"); t:eq(R.Num(400), "400", "none under"); t:eq(R.Num(1234567), "1,234,567", "two")
    local text = table.concat(R.Lines(st, false), "\n")
    t:ok(text:find("1,400 of 2,124 so far (1,399 passed, 1 failed); the other 724, a few at each reload, or now with /flow test", 1, true) ~= nil, "so far: " .. text)
    st.leftMs = 9800
    t:ok(R.SoFar(st):find("the other 724, about 9.8 s of slower ones", 1, true) ~= nil, "and what the rest should take")
    t:ok(not text:find("tests: %d+ passed"), "never as if it were whole")
    t:ok(table.concat(R.Lines(st, true), "\n"):find("tests: 1399 passed, 1 failed (20000 checks)", 1, true) == 1, "whole: as it always read")
    local passed = { version = "1.2.3", passed = 2124, failed = 0, at = "24 Dec 10:00" }
    t:ok(Due(passed, "1.2.3", nil, st), "the rest is due")
    t:ok(not Due(passed, "1.2.3", nil, R.New("1.2.2", 5)), "not an older version's")
    local top = R.TopLine(st, nil, "1.2.3")
    t:ok(top:find("NOT WHOLE", 1, true) and top:find("1,400 of 2,124 so far", 1, true), "the top of the diagnostics: " .. top)
    st.cut = { name = "click: x", ms = 19453, at = "24 Dec 09:48" }
    top = R.TopLine(st, nil, "1.2.3")
    t:ok(top:find("the game stopped a run at 24 Dec 09:48 after 19.5 s, in \"click: x\"", 1, true) ~= nil, "and which test the game stopped: " .. top)
    t:ok(R.TopLine(nil, passed, "1.2.3"):find("tested whole at 24 Dec 10:00: 2,124 passed, 0 failed", 1, true) ~= nil, "whole")
    t:ok(R.TopLine(nil, passed, "1.2.4"):find("hasn't been tested yet (the last one tested whole: 1.2.3, 24 Dec 10:00)", 1, true) ~= nil, "a new version")
    top = R.TopLine(R.New("1.2.4", 2124), passed, "1.2.4")
    t:ok(top:find("NOT WHOLE", 1, true) and top:find("the last one tested whole: 1.2.3", 1, true), "and a new one begun: " .. top)
    t:ok(R.PaceText(3, 1.5):find("2.0 times the best", 1, true) ~= nil, "a slow moment can be told from slow tests")
    t:eq(R.PaceText(3, nil), nil, "nothing to go by: nothing")
end)

-- What the tests of a run ran, by number, in order.
local function ranBy(w) return table.concat(w.ran, " ") end

ns:Register("test", "tests: what failed goes first, then the quick ones, then the slow ones in turn", function(t)
    local R = ns.testRun
    local w = made(8, 10)
    w.list[5][1] = "click: made-up, never timed"
    local st = R.New("1.2.3", 8, R.Sign(w.list))
    local slow = { ["made-up: 1"] = { 300, 4 }, ["made-up: 2"] = { 40, 6 }, ["made-up: 3"] = { 200, 4 } }
    local function order(failing) return table.concat(R.Queue(w.list, st, slow, failing), " ") end
    t:eq(order(), "4 6 7 8 5 3 1 2", "quick as listed; a click test never timed; then the longest since run, the cheaper first")
    t:eq(order({ ["made-up: 1"] = true, ["made-up: 7"] = true }), "1 7 4 6 8 5 3 2", "failed when they last ran: first, slow or not")
    st.cuts["made-up: 2"] = 1
    t:eq(order({ ["made-up: 7"] = true }), "2 7 4 6 8 5 3 1", "stopped by the game: before those")
    st.done[4], st.done[7], st.cuts = true, true, {}
    t:eq(order(), "6 8 5 3 1 2", "done: not again")
end)

ns:Register("test", "tests: a slow test that no longer fits waits, and one that does goes instead", function(t)
    local R = ns.testRun
    local w = made(4, 100)
    local st = R.New("1.2.3", 4, R.Sign(w.list))
    local slow = { ["made-up: 2"] = { 600, 1 }, ["made-up: 3"] = { 100, 2 } }
    local noted = {}
    local o = { most = 500, used = 150, slow = slow, note = function(name, ms) noted[#noted + 1] = name .. " " .. ms end }
    t:eq(w.go(st, o), "more", "one is left")
    t:eq(ranBy(w), "1 4 3", "600 ms don't fit in what's left of 500: the 100 do")
    t:eq(noted[3], "made-up: 3 100", "each one's time is noted")
    t:eq(R.LeftMs(w.list, st, slow), 600, "what's left should take")
    t:eq(w.go(st, { most = 500, slow = slow }), "done", "next time it goes first, whatever it takes")
    t:eq(st.i, 4, "all done")
    st = R.New("1.2.3", 4, R.Sign(w.list))
    w.go(st, { most = 500, used = 500 })
    t:eq(st.i, 1, "what goes round the tests counts: one all the same")
end)

ns:Register("test", "tests: what failed is tried again alone, and one that passes then is said by name", function(t)
    local R = ns.testRun
    local w = made(5, 10, { [2] = function(tt, ww) tt:ok(ww.fixed, "the moment was wrong") end, [4] = function(tt) tt:ok(false, "really broken") end })
    local st = R.New("1.2.3", 5, R.Sign(w.list))
    t:eq(w.go(st), "done", "all run")
    t:ok(st.failed == 2 and #st.failing == 2, "two failed")
    w.fixed, w.ran = true, {}
    local o = { clock = function() return w.now end, one = w.one, most = 1000 }
    t:eq(R.Again(st, w.list, o), 2, "both tried again")
    t:eq(ranBy(w), "2 4", "and only those")
    t:ok(st.passed == 4 and st.failed == 1 and #st.failing == 1 and st.failing[1] == "made-up: 4", "one passes now")
    t:eq(table.concat(st.out, "|"), "FAIL made-up: 4|    really broken", "the other's words stay, once")
    local line = R.Lines(st, true)[1]
    t:ok(line:find("tests: 4 passed, 1 failed (5 checks) (1 of them only when tried again: made-up: 2)", 1, true) == 1, "never as if it had passed at once: " .. line)
    o.used, w.ran = 5000, {}
    R.Again(st, w.list, o)
    t:eq(ranBy(w), "4", "one at least, however late")
    st.failing = { "made-up: gone" }
    t:eq(R.Again(st, w.list, o), 0, "a test that's gone is left as it was")
    t:eq(st.failed, 1, "still told")
    t:eq(table.concat(R.Without({ "FAIL a", "    x", "FAIL b", "    y" }, "a"), "|"), "FAIL b|    y", "one test's lines taken out")
end)

ns:Register("test", "tests: a version tested whole with a failure tries only that one at the next reload", function(t)
    if InCombatLockdown() then return end
    local R, db = ns.testRun, ns.db
    local w = made(3, 10)
    local version = ns.tests.Version()
    local T = { last = { version = version, at = "1 Jan 10:00", passed = 2, failed = 1, checks = 3, ms = 30, out = { "FAIL made-up: 2", "    x" }, failing = { "made-up: 2" } } }
    local out = {}
    -- (This test may itself be in a run, typed or not: its marks are left as they were.)
    with(R, "open", nil, function() with(R, "typed", nil, function() with(ns, "lastTestRun", nil, function()
    with(db, "tests", T, function()
        with(R, "List", function() return w.list end, function()
        with(R, "Keeper", function() return function() end end, function()
        with(ns.tests, "RunOne", w.one, function()
        with(ns.reloadTime, "out", nil, function()
        with(R, "Gone", function() return false end, function()
        with(R, "Say", function(l) out[#out + 1] = l end, function()
            t:ok(ns.tests.Due(T.last, version), "due: it had a failure")
            R.AtLogout(0)
            t:eq(ranBy(w), "2", "that one, alone")
            t:ok(T.last.failed == 0 and T.last.passed == 3 and T.run == nil, "it's whole and nothing fails")
            t:ok((out[1] or ""):find("tests: 3 passed, 0 failed", 1, true) == 1, "and said so: " .. tostring(out[1]))
            t:ok(not ns.tests.Due(T.last, version), "not again")
            -- Asked for: the whole of it, in parts.
            T.forceNext, w.ran, out = true, {}, {}
            t:ok(ns.tests.Due(T.last, version, T.forceNext), "asked for: due")
            R.AtLogout(0)
            t:eq(ranBy(w), "1 2 3", "every one")
            t:ok(T.run == nil and T.last.passed == 3, "a whole run")
            t:ok(T.turn == 2 and next(T.failing) == nil, "what's known of them kept over versions")
        end) end) end) end) end) end)
    end)
    end) end) end)
end)
