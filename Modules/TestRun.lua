-- Running the self-tests without ever losing a run (26.52.47).
--
-- Every test ran in one go as the session ended. On 24 Dec (26.52.40) the game stopped that after 19.5 s
-- ("script ran too long") and nothing was kept: not what had passed, not which test it was in. Everything
-- Flow did at that reload ran nearly three times slower than five minutes before, so it can't be cured by
-- faster tests alone.
--
--   * What a run has found is kept as it goes (ns.db.tests.run), a test at a time.
--   * It stops by itself long before the game would (R.MOST, R.UNTIL), and the rest runs at the next
--     /reload or logout, until this version has been tested whole. "tests: N passed" is only said then.
--   * A test the game cut off isn't counted as failed: it's tried again, first, next time. Cut off twice,
--     it takes too long, and that's a failure.
--   * What a test had stood in for when it was cut off (or failed with an error) is put back: Flow's saved
--     data, Flow's own functions and the verdicts on your bags (R.Keeper). At a logout the saved data is
--     written a moment later, so a stand-in left there would have become yours.
--   * /flow test typed by hand runs over frames (R.Typed), so it can't be cut off and the game goes on.

local _, ns = ...
local R = {}
ns.testRun = R

R.MOST = 8000      -- ms of self-tests in one reload
R.UNTIL = 12000    -- ms since the diagnostics began (the game has stopped one at about 22 s)
R.DOUBT = 15000    -- ms: a test that fails later than this may have been stopped, not wrong: tried again
R.FRAME = 50       -- ms a frame when typed by hand
R.OUT_KEEP = 200   -- lines about failures kept
R.CUT = "script ran too long"   -- the game's own words
R.CUTS = 2         -- cut off this often: a failure

local function clockNow() return debugprofilestop and debugprofilestop() or GetTime() * 1000 end
-- Pure: 2124 -> "2,124"
function R.Num(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-------------------------------------------------------------------------------
-- A run, kept as it goes
-------------------------------------------------------------------------------
-- st: { version, total, i (the last test done), last (its name), now (the test it's in), passed, failed,
--       checks, out, ms, times = { [name] = ms }, forgot, forgotMs, parts, cuts = { [name] = times cut off },
--       cut = { name, ms, at } (the last time the game stopped it), pace, rows (R.AddRows) }
function R.New(version, total)
    return { version = version, total = total, i = 0, passed = 0, failed = 0, checks = 0, out = {}, ms = 0,
             times = {}, forgot = 0, forgotMs = 0, parts = 0, cuts = {} }
end
-- Pure: can this kept run be carried on with this list? (Same version, same tests up to where it is.)
function R.Fits(st, version, list)
    if type(st) ~= "table" or st.version ~= version or st.total ~= #list then return false end
    local i = tonumber(st.i) or 0
    if i > #list then return false end
    return i == 0 or (list[i] ~= nil and list[i][1] == st.last)
end
-- One test's result into the run. The place it has got to comes first: stopped in here, it isn't run twice.
function R.Count(st, name, one, ms)
    st.i, st.last = st.i + 1, name
    st.passed, st.failed, st.checks = st.passed + one.passed, st.failed + one.failed, st.checks + one.checks
    st.ms = st.ms + ms
    st.times[name] = math.floor(ms * 10 + 0.5) / 10
    if one.forgotNow then st.forgot, st.forgotMs = st.forgot + 1, st.forgotMs + ms end
    for _, l in ipairs(one.out) do
        if #st.out < R.OUT_KEEP then st.out[#st.out + 1] = l end
    end
    st.now = nil
end
-- Pure: do a failed test's lines say the game stopped it?
function R.WasCut(out)
    for _, l in ipairs(out or {}) do if tostring(l):find(R.CUT, 1, true) then return true end end
    return false
end
-- Runs tests from where the run is. list: { { name, fn } }.
-- o: { clock, one(name, fn, tally) -> ok, most (ms), till (ms since the script began), since (ms gone when
--      this began), mend (after a test that ended in an error) }
-- -> "done", "more" (stopped by itself) or "cut" (st.now is the test the game stopped)
function R.Go(list, st, o)
    local clock, since = o.clock, o.since or 0
    local began, ran = clock(), 0
    while st.i < #list do
        local gone = clock() - began
        -- (One test at least, however late it is: or a slow reload would never get further.)
        if ran > 0 and (gone >= o.most or (o.till and since + gone >= o.till)) then return "more" end
        local e = list[st.i + 1]
        st.now = e[1]
        local one = { passed = 0, failed = 0, checks = 0, out = {} }
        local t0 = clock()
        local ok = o.one(e[1], e[2], one)
        local t1 = clock()
        if one.failed > 0 and (R.WasCut(one.out) or since + (t1 - began) >= R.DOUBT) then return "cut" end
        R.Count(st, e[1], one, t1 - t0)
        ran = ran + 1
        if ok == false and o.mend then o.mend() end
    end
    return "done"
end
-- The game stopped the run: the test it was in goes first next time, or has failed when this isn't the
-- first time. -> its name, or nil when the run wasn't in one
function R.Cut(st, ms)
    local name = st.now
    st.now = nil
    if not name or name == st.last then return nil end
    st.cuts[name] = (st.cuts[name] or 0) + 1
    st.cut = { name = name, ms = ms, at = date("%d %b %H:%M") }
    if st.cuts[name] >= R.CUTS then
        R.Count(st, name, { passed = 0, failed = 1, checks = 0,
            out = { "FAIL " .. name, string.format("    the game stopped it %d times: it takes too long", st.cuts[name]) } }, ms or 0)
    end
    return name
end

-------------------------------------------------------------------------------
-- What a stopped test had changed, put back
-------------------------------------------------------------------------------
-- A copy of a table and all in it that remembers which table each was, so putting it back keeps them the
-- same tables (half of Flow holds on to a part of ns.db). skip: { [key] = true } of the first level, left alone.
function R.Copy(tbl, skip, seen)
    seen = seen or {}
    if seen[tbl] then return seen[tbl] end
    local c = { t = tbl, v = {}, skip = skip }
    seen[tbl] = c
    local v = c.v
    for k, x in pairs(tbl) do
        if not (skip and skip[k]) then
            if type(x) == "table" then v[k] = R.Copy(x, nil, seen) else v[k] = x end
        end
    end
    return c
end
-- -> how many values were put back
function R.PutBack(c, seen)
    seen = seen or {}
    if seen[c] then return 0 end
    seen[c] = true
    local t, v, skip, n = c.t, c.v, c.skip, 0
    for k in pairs(t) do
        if v[k] == nil and not (skip and skip[k]) then t[k] = nil; n = n + 1 end
    end
    for k, x in pairs(v) do
        if type(x) == "table" then
            if t[k] ~= x.t then t[k] = x.t; n = n + 1 end
            n = n + R.PutBack(x, seen)
        elseif t[k] ~= x then t[k] = x; n = n + 1 end
    end
    return n
end
-- Flow's own functions as they are (one level down: ns.nav.X), for a test that stood in for one by hand.
function R.Functions(root)
    local kept = {}
    local function take(t)
        local fns
        for k, x in pairs(t) do if type(x) == "function" then fns = fns or {}; fns[k] = x end end
        if fns then kept[#kept + 1] = { t, fns } end
    end
    take(root)
    for _, t in pairs(root) do if type(t) == "table" and t ~= root then take(t) end end
    return kept
end
function R.FunctionsBack(kept)
    local n = 0
    for _, e in ipairs(kept) do
        for k, fn in pairs(e[2]) do if e[1][k] ~= fn then e[1][k] = fn; n = n + 1 end end
    end
    return n
end
-- What needs no copy: values stood in with ns.tests.With, the verdicts, the log.
function R.MendLight()
    ns.tests.Unwind(1)
    if ns.disposition and ns.disposition.TestBack then pcall(ns.disposition.TestBack) end
    if ns.diag and ns.diag.TestLogBack then pcall(ns.diag.TestLogBack) end
    ns.tests.running = nil
end
-- As the session ends: a copy of the saved data and Flow's functions first. -> mend()
-- (Not when typed by hand: that run goes on for seconds while you play, and a copy from its start would
-- take back what you did since.) The diagnostics and the run itself are left alone: they're being written.
R.LEAVE = { diag = true, tests = true }
function R.Keeper()
    local data, fns = R.Copy(ns.db, R.LEAVE), R.Functions(ns)
    return function()
        R.MendLight()
        R.FunctionsBack(fns)
        R.PutBack(data)
    end
end

-------------------------------------------------------------------------------
-- What's said about it
-------------------------------------------------------------------------------
-- What the tests set off, by the rows of /flow perf: their own names say what they click, not what the click cost
-- (deciding the bags again, gathering the route, drawing the map).
function R.PerfNow()
    local now = {}
    for name, s in pairs(ns.perf and ns.perf.stats or {}) do now[name] = { s.total or 0, s.calls or 0 } end
    return now
end
-- Pure: what's been added between two looks, into rows = { [name] = { ms, calls } }
function R.AddRows(rows, before, after)
    for name, a in pairs(after) do
        local b = before[name] or { 0, 0 }
        if a[2] > b[2] and a[1] >= b[1] then
            local r = rows[name] or { 0, 0 }
            rows[name] = { r[1] + a[1] - b[1], r[2] + a[2] - b[2] }
        end
    end
    return rows
end
-- Pure: "set off by them: bags: deciding an item 1040 ms (553x); ...", the n dearest, or nil
function R.RowsText(rows, n)
    local list, bits = {}, {}
    for name, r in pairs(rows or {}) do list[#list + 1] = { name, r[1], r[2] } end
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    for i = 1, math.min(n or 10, #list) do bits[i] = string.format("%s %.0f ms (%dx)", list[i][1], list[i][2], list[i][3]) end
    return #bits > 0 and "set off by them: " .. table.concat(bits, "; ") or nil
end
-- The game's pace: a fixed bit of work, timed. Slow tests and a slow moment looked the same in the
-- diagnostics (24 Dec: everything took 2.9 times as long, and it had to be worked out from 25 sections).
function R.Pace(clock)
    local best
    for _ = 1, 3 do
        local t0, x, q = clock(), 0, {}
        for i = 1, 20000 do x = x + (q[(i + 7) % 64] or i) % 7; q[i % 64] = x end
        local ms = clock() - t0
        if not best or ms < best then best = ms end
    end
    return best
end
-- Pure: now, best (ms) -> the line, or nil
function R.PaceText(now, best)
    if not (now and best) or best <= 0 then return nil end
    return string.format("the game's pace: a fixed bit of work took %.2f ms, %.1f times the best seen here (%.2f ms)", now, now / best, best)
end
-- Pure: an unfinished run in one line. "1,400 of 2,124 so far, the rest at your next reload".
function R.SoFar(st)
    return string.format("%s of %s so far, the rest at your next reload (%s passed, %d failed)",
        R.Num(st.i), R.Num(st.total), R.Num(st.passed), st.failed)
end
-- Pure: the line near the top of the diagnostics. run: ns.db.tests.run; last: ns.db.tests.last
function R.TopLine(run, last, version)
    if type(run) == "table" and run.version == version then
        local cut = run.cut and string.format("the game stopped a run at %s after %.1f s, in \"%s\". ",
            tostring(run.cut.at), (run.cut.ms or 0) / 1000, tostring(run.cut.name)) or ""
        return "self-tests: NOT WHOLE yet for Flow " .. tostring(version) .. ": " .. cut .. R.SoFar(run)
    end
    if type(last) == "table" and last.version == version then
        return string.format("self-tests: Flow %s was tested whole at %s: %s passed, %d failed", tostring(version),
            tostring(last.at), R.Num(last.passed), last.failed or 0)
    end
    return "self-tests: Flow " .. tostring(version) .. " hasn't been tested yet"
end
function R.Top()
    local T = ns.db and ns.db.tests or {}
    return R.TopLine(T.run, T.last, ns.tests.Version())
end
-- A run's lines: whole (its results as they always read) or so far.
function R.Lines(st, whole, slowest)
    local lines = {}
    if whole then
        lines[1] = string.format("tests: %d passed, %d failed (%d checks)", st.passed, st.failed, st.checks)
        if st.parts > 1 then lines[1] = lines[1] .. string.format(", in %d parts, %.1f s together", st.parts, st.ms / 1000) end
    else
        lines[1] = "tests " .. R.SoFar(st)
    end
    if st.cut then
        lines[#lines + 1] = string.format("  the game stopped a run at %s after %.1f s, in \"%s\"%s", tostring(st.cut.at),
            (st.cut.ms or 0) / 1000, tostring(st.cut.name), (st.cuts[st.cut.name] or 0) >= R.CUTS and "" or ": tried again first")
    end
    local slow = ns.tests.SlowestText(slowest)
    if slow then lines[#lines + 1] = "  " .. slow end
    local rows = R.RowsText(st.rows, 12)
    if rows then lines[#lines + 1] = "  " .. rows end
    local pace = R.PaceText(st.pace, ns.db.tests.pace)
    if pace then lines[#lines + 1] = "  " .. pace end
    for _, l in ipairs(st.out) do lines[#lines + 1] = l end
    return lines
end
function R.SlowestOf(st)
    local list = ns.tests.Slowest(st.times, ns.tests.SLOWEST)
    -- (Carried on the list itself, so whoever keeps or prints the slowest has them too.)
    list.areas = ns.tests.Areas(st.times, 10)
    list.forgot, list.forgotMs = st.forgot, st.forgotMs
    return list
end
local function problem(where, text)
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "self-tests", where, text) end
end

-------------------------------------------------------------------------------
-- As the session ends, and typed by hand
-------------------------------------------------------------------------------
function R.List(filter)
    local list = {}
    filter = filter and filter ~= "" and filter:lower() or nil
    for name, fn in ns:Each("test") do
        if not filter or name:lower():find(filter, 1, true) then list[#list + 1] = { name, fn } end
    end
    return list
end
-- The kept run to carry on, or a new one (kept from now on). /flow test reload asks for a new one.
function R.Open(list)
    local T, version = ns.db.tests, ns.tests.Version()
    if T.forceNext or not R.Fits(T.run, version, list) then T.run = R.New(version, #list) end
    T.forceNext = nil
    T.run.pace = R.Pace(clockNow)
    T.pace = math.min(T.pace or T.run.pace, T.run.pace)
    return T.run
end
-- Whole: kept as the version's result. -> its slowest tests
function R.Finish(st)
    local slowest = R.SlowestOf(st)
    ns.tests.Keep(st.passed, st.failed, st.checks, st.out, st.ms, slowest)
    ns.db.tests.last.parts = st.parts
    ns.db.tests.run = nil
    ns.lastTestRun = { at = date("%H:%M:%S"), passed = st.passed, failed = st.failed, checks = st.checks, out = st.out, ms = st.ms }
    return slowest
end

-- (26.52.62) Pure: has the game already let go of the character? At a logout (not at a /reload) it can answer every
-- question with nothing: no money, no XP, no quests, no tooltip. On 25 Dec four tests failed, by all signs only for that.
function R.GameGone(money, xpMax) return money == 0 and xpMax == 0 end
function R.Gone() return R.GameGone(ns.api.Safe(GetMoney()), ns.api.Safe(UnitXPMax("player"))) end
R.GONE = "the game had already let go of the character (money, XP, bags and quests read as nothing)"

-- The part a reload runs. since: ms the diagnostics have taken so far. Prints its lines (into the diagnostics).
function R.AtLogout(since)
    -- (As by hand: tests open windows and set the key, which the game doesn't allow in a fight.)
    if InCombatLockdown() then print("tests: not run in a fight: at your next reload. " .. R.Top()) return end
    if R.Gone() then print("tests: not run, " .. R.GONE .. ": at your next reload. " .. R.Top()) return "gone" end
    R.typed = nil   -- (one typed by hand hands over: it's the same kept run)
    local list = R.List()
    local st = R.Open(list)
    local began = clockNow()
    R.open = { st = st, mend = R.Keeper(), began = began }
    st.parts = st.parts + 1
    local perf = R.PerfNow()
    local ok, how = pcall(R.Go, list, st, { clock = clockNow, one = ns.tests.RunOne, most = R.MOST, till = R.UNTIL,
        since = since or 0, mend = R.open.mend })
    st.rows = R.AddRows(st.rows or {}, perf, R.PerfNow())
    if not ok or how == "cut" then R.Settle() end
    R.open = nil
    local whole = st.i >= #list
    local slowest = whole and R.Finish(st) or R.SlowestOf(st)
    for _, l in ipairs(R.Lines(st, whole, slowest)) do print(l) end
end
-- After a run the game stopped, wherever in it: everything put back, and the test it was in noted.
-- Called again by the diagnostics, in case the game stopped R.AtLogout itself.
function R.Settle()
    local o = R.open
    if not o then return false end
    local name = o.st.now   -- (before the mending, which may be stopped too)
    o.mend()
    R.Cut(o.st, clockNow() - o.began)
    R.open = nil
    problem(name or "?", "the game stopped the self-tests here before they were done")
    return true
end

-- /flow test [name]: over frames. Whole runs carry on the kept one; a filtered one is only printed.
function R.Typed(filter)
    if R.typed then ns:Print("tests: already running, " .. R.SoFar(R.typed):gsub(", the rest.-%(", " (")) return end
    local list = R.List(filter)
    local kept = not filter or filter == ""
    local st = kept and R.Open(list) or R.New(ns.tests.Version(), #list)
    R.typed = st
    st.parts = st.parts + 1
    local told
    local function step()
        if R.typed ~= st then return end
        -- (A fight: tests open windows and set the key, which the game doesn't allow in one. Wait.)
        if InCombatLockdown() then C_Timer.After(2, step) return end
        local began = clockNow()
        local ok, how = pcall(R.Go, list, st, { clock = clockNow, one = ns.tests.RunOne, most = R.FRAME })
        if not ok or how == "cut" then
            R.MendLight()
            local name = R.Cut(st, clockNow() - began)
            if name then problem(name, "the game stopped the self-tests here before they were done") end
        end
        if st.i < #list then
            if not told then told = true; ns:Print("tests: running " .. R.Num(#list - st.i) .. " more, a few seconds (they wait for a fight to end).") end
            C_Timer.After(0, step)
            return
        end
        R.typed = nil
        local slowest = kept and R.Finish(st) or R.SlowestOf(st)
        local lines = R.Lines(st, true, slowest)
        for i, l in ipairs(lines) do if i == 1 then ns:Print(l) else print(l) end end
        -- A failure: open it in the copy window too, so it can be copied out.
        if st.failed > 0 and ns.copyBox then pcall(ns.copyBox.Show, ns.copyBox, "Flow self-tests: " .. st.failed .. " failed", lines) end
    end
    step()
end

-- At login: a run the game stopped so hard that nothing after it ran, or one a new version left unfinished.
-- Pure but for the run: run, version -> "cut" | "never whole" | nil
function R.LeftOver(run, version)
    if type(run) ~= "table" then return nil end
    if run.version ~= version then return "never whole" end
    return run.now and "cut" or nil
end
ns:On("PLAYER_LOGIN", function()
    local T = ns.db.tests
    local run, dev = T.run, ns.DevInstall()
    local what = R.LeftOver(run, ns.tests.Version())
    if what == "cut" then
        local name = R.Cut(run)
        if dev and name then problem(name, "the game stopped the self-tests here before they were done, and nothing after them ran") end
    elseif what == "never whole" then
        if dev and (run.i or 0) > 0 then
            problem("Flow " .. tostring(run.version), string.format("never tested whole: %s of %s self-tests", R.Num(run.i), R.Num(run.total)))
        end
        T.run = nil
    end
end)
