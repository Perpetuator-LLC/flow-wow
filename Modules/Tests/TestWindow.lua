-- Self-tests for Flow Self-Tests, the window that shows how far /flow test is (Modules/TestWindow.lua, 26.53.51). It may be
-- up while these run, so they have one of their own: the live one isn't touched. Same harness as Modules/Tests.lua.

local _, ns = ...
local with = ns.tests.With
local TW = ns.testWindow

local mine
-- fn() with a window of the tests' own (made once), hidden and forgotten again after it.
local function own(fn)
    with(TW, "unnamed", true, function() with(TW, "s", nil, function() with(TW, "frame", mine, function()
        local W = ns.windows
        if mine then W.known[mine] = true; W.list[#W.list + 1] = mine end   -- (forgotten after each)
        local ok, err = pcall(fn)
        mine = TW.frame
        if mine then mine:Hide(); W.Forget(mine) end
        if not ok then error(err, 0) end
    end) end) end)
end
local function click(b) b:GetScript("OnClick")(b, "LeftButton") end

ns:Register("test", "tests: what Flow Self-Tests says, running, waiting, stopped and done", function(t)
    local st = { i = 1240, total = 2919, passed = 1239, failed = 1, failing = { "a: b" } }
    local function says(state, kept, left) return TW.Words({ state = state, kept = kept, version = "26.53.51", left = left }, st) end
    local first, note, names = says("run", true, 11.6)
    t:ok(first == "1,240 of 2,919" and note == "about 12 s left" and names == "", first .. ", " .. note)
    t:eq(select(2, says("wait", true, 12)), "waiting for the fight to end", "a fight")
    first, note, names = says("stopped", true)
    t:ok(first == "1,240 of 2,919" and note:find("Go on", 1, true) and names == "- a: b", "stopped: how far, and that it can go on")
    st.i, st.passed = 2919, 2918
    first, note, names = says("done", true)
    t:eq(first, "Flow 26.53.51 is tested whole: 2,918 passed, 1 failed", "a whole run")
    t:ok(note:find("/reload", 1, true) ~= nil and names == "- a: b", "what saves it, and what failed")
    first, note = says("done", false)
    t:ok(not first:find("whole", 1, true) and note:find("/flow test", 1, true) ~= nil, "some by name: not called whole")
    local many = {}
    for i = 1, TW.NAMES + 3 do many[i] = ("x"):rep(200) end
    local text = TW.NamesText(many)
    t:ok(text:find("and 3 more$") ~= nil and #text < TW.NAMES * 120, "many failures: cut, and it says how many more")
    -- The time left: by what the tests took last time, then by how fast this run goes.
    t:eq(TW.Left(20000, 0, 0), 30, "at first: last time's, and half again for the game's own frames")
    t:eq(TW.Left(15000, 5000, 10), 30, "5 s of tests took 10 s: the other 15 take 30")
    t:eq(TW.LeftText(0.4), "nearly done", "the end")
    t:eq(TW.LeftText(150), "about 3 min left", "minutes")
end)

ns:Register("test", "click: Flow Self-Tests follows a run, its X hides it, Stop, Go on and Reload do what they say", function(t)
    local R, out = ns.testRun, {}
    own(function()
        local left, st = 10000, { i = 0, total = 40, passed = 0, failed = 0, failing = {} }
        TW.Begin(st, { kept = true, version = "1", now = 100, left = function() return left end })
        local f = TW.frame
        t:ok(f:IsShown() and f.count:GetText() == "0 of 40" and f.note:GetText() == "about 15 s left", "open, nothing done yet")
        t:ok(f.go:GetText() == "Stop" and not f.copy:IsShown(), "one button: Stop")
        st.i, st.passed, left = 10, 10, 8000
        t:ok(TW.Tick(st, false, 102) and f.count:GetText() == "10 of 40" and f.note:GetText() == "about 8 s left", "it follows: " .. tostring(f.note:GetText()))
        t:near(f.bar:GetValue(), 10, 0.01, "the bar too")
        st.i = 11
        t:ok(not TW.Tick(st, false, 102.05) and f.count:GetText() == "10 of 40", "not written at every step")
        t:ok(TW.Tick(st, true, 102.1) and f.note:GetText() == "waiting for the fight to end", "a fight: said at once")
        TW.Tick(st, true, 130)
        st.i, st.failed, st.failing = 20, 1, { "made-up: bad" }
        TW.Tick(st, false, 130.1)
        t:ok(f.failed:GetText() == "1 failed" and f.note:GetText() == "about 8 s left", "after it: the wait isn't counted: " .. tostring(f.note:GetText()))
        t:ok(not TW.Tick({}, false, 140), "another run's steps aren't its own")
        -- Its X: hidden, and the run goes on without it.
        click(f.close)
        t:ok(not f:IsShown() and not TW.Tick(st, false, 150) and not f:IsShown(), "the X hides it, and it stays hidden")
        TW.Again()
        t:ok(f:IsShown() and f.count:GetText() == "20 of 40", "/flow test again: there, up to date")
        -- Stop, and on.
        with(R, "typed", st, function() with(ns, "Print", function(_, l) out[#out + 1] = l end, function()
            click(f.go)
            t:ok(R.typed == nil and f.go:GetText() == "Go on" and (out[1] or ""):find("stopped at 20 of 40", 1, true) ~= nil, "Stop: it stops, and says where")
        end) end)
        local asked
        with(ns.commands, "test", function(arg) asked = arg end, function() click(f.go) end)
        t:eq(asked, "", "Go on: /flow test")
        -- The end.
        st.i = 40
        t:ok(TW.End(st, "done", { "tests: 39 passed, 1 failed" }), "it stays at the end")
        t:ok(f.names:GetText() == "- made-up: bad" and f.go:GetText() == "Reload" and f.copy:IsShown() and f.copy:GetText() == "View to Copy", "what failed, and its two buttons")
        t:eq(f.view, nil, "no second button for the same text")
        local reloads, copied, how = 0, nil, nil
        with(TW, "Reload", function() reloads = reloads + 1 end, function() click(f.go) end)
        t:eq(reloads, 1, "Reload")
        with(ns, "copyBox", { Show = function(_, _, lines, opts) copied, how = lines, opts end }, function()
            click(f.copy)
            t:ok(copied and copied[1] == "tests: 39 passed, 1 failed" and not how.view and how.about == TW.ABOUT, "View to Copy: the results, selected and ready to copy")
        end)
        for _, b in ipairs({ f.go, f.copy }) do
            t:runs("its tooltip", function() b:GetScript("OnEnter")(b); b:GetScript("OnLeave")(b) end)
        end
    end)
end)

ns:Register("test", "tests: the results to copy say which run they are, and when a newer one has begun (26.53.120)", function(t)
    local R = ns.testRun
    local e = { at = 1000000, version = "9.8.7", whole = true, run = {} }
    local h = R.Head(e, 1000060, false)
    t:ok(h[1]:find("^Flow 9%.8%.7 self%-tests, all of them%. This run ended .*%d%d:%d%d:%d%d%.$") ~= nil, h[1])
    t:ok(h[2]:find("no self-test has run since", 1, true) ~= nil, h[2])
    t:ok(R.Head(e, 1000060, true)[2]:find("this one is old", 1, true) ~= nil, "another run since: said")
    e.whole, e.filter = false, "map:"
    t:ok(R.Head(e, 1000060)[1]:find("\"map:\" in their name", 1, true) ~= nil, "some by name: which")
    with(R, "begun", e.run, function()
        local text = R.Text(e, { "tests: 1 passed, 0 failed" }, 1000060)
        t:ok(#text == 3 and text[3] == "tests: 1 passed, 0 failed" and text[2]:find("no self-test", 1, true) ~= nil, "above its lines")
        R.begun = {}
        t:ok(R.Text(e, {}, 1000060)[2]:find("old", 1, true) ~= nil, "the run that began last is another")
    end)
end)

ns:Register("test", "tests: /flow test opens Flow Self-Tests and leaves the result on it; a /reload's tests don't", function(t)
    if InCombatLockdown() then return end
    local R, W, A = ns.testRun, ns.windows, ns.testAside
    local list, seen = {}, {}
    for i = 1, 3 do list[i] = { "made-up: " .. i, function() end } end
    local function one(name, _, acc)
        seen[#seen + 1] = TW.s ~= nil
        if name == "made-up: 2" then acc.failed = 1; acc.out[1] = "FAIL " .. name else acc.passed = 1 end
        return true
    end
    own(function()
        with(R, "typed", nil, function() with(R, "turn", nil, function() with(R, "open", nil, function() with(ns, "lastTestRun", nil, function() with(ns.db, "tests", {}, function()
        with(R, "List", function() return list end, function() with(R, "Pace", function() return 1 end, function() with(R, "Keeper", function() return function() end end, function()
        with(R, "Gone", function() return false end, function() with(R, "Say", function() end, function() with(ns, "Print", function() end, function()
        with(ns.reloadTime, "out", nil, function() with(ns.tests, "RunOne", one, function()
            R.AtLogout(0)
            t:ok(#seen > 0 and not seen[1] and TW.s == nil, "the tests of a /reload: no window")
            ns.db.tests, seen = {}, {}
            local copied = false
            with(ns, "copyBox", { Show = function() copied = true end }, function() R.Typed("") end)
            local f = TW.frame
            t:ok(seen[1] and f:IsShown() and R.typed == nil, "typed: open from before the first test")
            t:ok(f.count:GetText():find("tested whole: 2 passed, 1 failed", 1, true) ~= nil and f.names:GetText() == "- made-up: 2", "the result on it: " .. tostring(f.count:GetText()))
            t:ok(not copied, "the box to copy from is a button there, not another window over it")
            t:ok(R.ended and R.ended.run == R.begun and R.ended.whole and TW.s.ended == R.ended, "and it knows which run it was")
            -- For the length of a test it isn't one of Flow's windows.
            local at
            for i, x in ipairs(W.list) do if x == f then at = i end end
            t:ok(W.known[f] and at, "one of Flow's windows")
            A.Take()
            local gone = not W.known[f]
            A.Take(); A.Back()
            gone = gone and not W.known[f]
            A.Back()
            t:ok(gone, "during a test: not")
            t:ok(W.known[f] and W.list[at] == f, "after it: again, where it was")
        end) end) end) end) end) end) end) end) end) end) end) end) end)
    end)
end)
