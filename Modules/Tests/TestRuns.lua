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
    local st = R.New("1.2.3", 10)
    t:eq(w.go(st, { most = 350 }), "more", "350 ms for tests of 100: it stops before the end")
    t:eq(st.i, 4, "having done what fitted")
    t:ok(st.passed == 4 and st.failed == 0 and st.checks == 4 and st.now == nil, "their results kept")
    t:ok(R.Fits(st, "1.2.3", w.list), "the kept run can be carried on")
    t:ok(not R.Fits(st, "1.2.4", w.list), "not by another version")
    t:ok(not R.Fits(st, "1.2.3", made(11, 1).list), "nor with other tests")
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
    R.Count(st, "made-up: 1", { passed = 1, failed = 0, checks = 1, out = {} }, 5)
    st.now = "made-up: 1"
    t:eq(R.Cut(st, 1), nil, "already counted")
    t:ok(st.i == 1 and st.passed == 1 and not next(st.cuts), "left as it was")
    t:eq(R.LeftOver(st, "1.2.3"), nil, "a run that stopped by itself is nothing to report")
    t:eq(R.LeftOver(st, "1.2.4"), "never whole", "a version left before it was tested whole is")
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
    t:ok(text:find("1,400 of 2,124 so far, the rest at your next reload", 1, true) ~= nil, "so far: " .. text)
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
    t:ok(R.TopLine(nil, passed, "1.2.4"):find("hasn't been tested yet", 1, true) ~= nil, "a new version")
    t:ok(R.PaceText(3, 1.5):find("2.0 times the best", 1, true) ~= nil, "a slow moment can be told from slow tests")
    t:eq(R.PaceText(3, nil), nil, "nothing to go by: nothing")
end)
