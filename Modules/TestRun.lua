-- Running the self-tests without ever losing a run (26.52.47).
--
-- Every test ran in one go as the session ended. On 24 Dec (26.52.40) the game stopped that after 19.5 s
-- ("script ran too long") and nothing was kept: not what had passed, not which test it was in. Everything
-- Flow did at that reload ran nearly three times slower than five minutes before, so it can't be cured by
-- faster tests alone.
--
--   * What a run has found is kept as it goes (ns.db.tests.run), a test at a time.
--   * It stops by itself long before the game would (R.MOST, R.UNTIL), and more of the rest runs at each
--     /reload or logout after it, until this version has been tested whole. "tests: N passed" is only said then.
--   * (26.52.104) "The slash reloads are taking a very long time": 8 s of tests at the first reload of a version
--     and 7 at the second, with a new version at nearly every reload. Now R.MOST is what a reload can bear, and
--     what it buys is chosen (R.Queue): what failed before, then all the quick ones (nine in ten of them take
--     under a second together), then the slow ones in turn, the longest since run first, over versions too. A
--     whole run is typed: /flow test does what's left while you play and says first how long it will take.
--     A result is never carried to another version: nothing here can know which code a test goes through.
--   * What failed is tried again at the next reload, not the whole run (R.Again).
--   * A test the game cut off isn't counted as failed: it's tried again, first, next time. Cut off twice,
--     it takes too long, and that's a failure.
--   * What a test had stood in for when it was cut off (or failed with an error) is put back: Flow's saved
--     data, Flow's own functions and the verdicts on your bags (R.Keeper). At a logout the saved data is
--     written a moment later, so a stand-in left there would have become yours.
--   * /flow test typed by hand runs over frames (R.Typed), so it can't be cut off and the game goes on;
--     Flow Self-Tests shows how far it is (TestWindow.lua, 26.53.51).

local _, ns = ...
local R = {}
ns.testRun = R

R.MOST = 1500      -- ms of self-tests in one reload, with what goes round them (R.Keeper)
R.SLOW = 3         -- ms: a test that took this long waits its turn, after the quick ones
R.SHOW = 20        -- ms: a test's time is kept by name from here (its area's always)
R.WHY = 50         -- ms: and what it set off in Flow, the dearest of it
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
-- st: { version, total, sign (R.Sign of its list), i (how many are done), done = { [number in the list] = true },
--       last (the last one's name), now, nowAt (the test it's in, and its number), passed, failed, checks, out, ms,
--       failing = { names }, again = { [name] = true } (failed, and passed when tried again),
--       times = { [name] = ms } (the slow ones), areas (ns.tests.AddArea), why = { [name] = the dearest it set off },
--       forgot, forgotMs, keys = { { name, the keys } } (tests that changed yours; put back after each), parts, cuts = { [name] = times cut off }, cut = { name, ms, at } (the last time the game
--       stopped it), pace, rows (R.AddRows), leftMs (what's left should take) }
function R.New(version, total, sign)
    return { version = version, total = total, sign = sign, i = 0, done = {}, passed = 0, failed = 0, checks = 0, out = {}, ms = 0,
             failing = {}, times = {}, areas = {}, why = {}, forgot = 0, forgotMs = 0, parts = 0, cuts = {} }
end
-- Pure: a number for a list of tests, another for another list or order (tests are marked done by their place in it).
function R.Sign(list)
    local h = #list
    for _, e in ipairs(list) do
        local s = e[1]
        local n = #s
        h = (h * 31 + n * 7 + s:byte(1) + 3 * s:byte(n) + 5 * s:byte(math.floor((n + 1) / 2))) % 2147483647
    end
    return h
end
-- Pure: can this kept run be carried on with this list? (Same version, same tests in the same order.)
function R.Fits(st, version, list)
    return type(st) == "table" and st.version == version and st.total == #list and type(st.done) == "table" and st.sign == R.Sign(list)
end
-- One test's result into the run (at: its number in the list).
function R.Count(st, at, name, one, ms)
    st.done[at], st.i, st.last = true, st.i + 1, name
    st.passed, st.failed, st.checks = st.passed + one.passed, st.failed + one.failed, st.checks + one.checks
    st.ms = st.ms + ms
    ns.tests.AddArea(st.areas, name, ms)
    if ms >= R.SHOW then st.times[name] = math.floor(ms * 10 + 0.5) / 10 end
    if one.forgotNow then st.forgot, st.forgotMs = st.forgot + 1, st.forgotMs + ms end
    if one.keysNow then
        st.keys = st.keys or {}
        st.keys[#st.keys + 1] = { name, one.keysNow }
    end
    if one.failed > 0 then st.failing[#st.failing + 1] = name end
    for _, l in ipairs(one.out) do
        if #st.out < R.OUT_KEEP then st.out[#st.out + 1] = l end
    end
    st.now, st.nowAt = nil, nil
end
-- Pure: do a failed test's lines say the game stopped it?
function R.WasCut(out)
    for _, l in ipairs(out or {}) do if tostring(l):find(R.CUT, 1, true) then return true end end
    return false
end
-- Pure: the numbers of the tests still to do, in the order they're run. One the game stopped goes first, then
-- those that failed when they last ran, then the quick ones as they're listed, then the slow ones: the longest
-- since it ran first, and of those the cheapest. A click test never timed counts as slow (they open windows).
-- slow: { [name] = { ms, turn } }; failing: { [name] = true }; both may be nil
function R.Queue(list, st, slow, failing)
    local first, quick, late = {}, {}, {}
    slow, failing = slow or {}, failing or {}
    local order = {}
    for i, e in ipairs(list) do
        local name = e[1]
        if not st.done[i] then
            if st.cuts[name] then order[#order + 1] = i
            elseif failing[name] then first[#first + 1] = i
            elseif slow[name] or name:sub(1, 6) == "click:" then late[#late + 1] = i
            else quick[#quick + 1] = i end
        end
    end
    table.sort(late, function(a, b)
        local x, y = slow[list[a][1]], slow[list[b][1]]
        local tx, ty = x and x[2] or 0, y and y[2] or 0
        if tx ~= ty then return tx < ty end
        local mx, my = x and x[1] or 0, y and y[1] or 0
        if mx ~= my then return mx < my end
        return a < b
    end)
    for _, part in ipairs({ first, quick, late }) do for _, i in ipairs(part) do order[#order + 1] = i end end
    return order
end
-- Runs the tests still to do. list: { { name, fn } }.
-- o: { clock, one(name, fn, tally) -> ok, most (ms), used (ms of them gone before this began), till (ms since the
--      script began), since (ms gone when this began), mend (after a test that ended in an error), queue
--      (R.Queue's), slow (with it, a test known to take longer than what's left waits, for one that fits),
--      note(name, ms, failed) (after each), tick (Perf.lua P.Tick) }
-- -> "done", "more" (stopped by itself) or "cut" (st.now is the test the game stopped); how many it ran
function R.Go(list, st, o)
    local clock, since, used = o.clock, o.since or 0, o.used or 0
    local began, ran = clock(), 0
    for _, i in ipairs(o.queue or R.Queue(list, st, o.slow)) do
        local e = list[i]
        local gone = clock() - began
        -- (One test at least, however late it is: or a slow reload would never get further.)
        if ran > 0 and (used + gone >= o.most or (o.till and since + gone >= o.till)) then return "more", ran end
        local guess = o.slow and o.slow[e[1]]
        if not st.done[i] and not (ran > 0 and guess and used + gone + guess[1] > o.most) then
            st.now, st.nowAt = e[1], i
            local one = { passed = 0, failed = 0, checks = 0, out = {} }
            if o.tick then o.tick() end
            local t0 = clock()
            local ok = o.one(e[1], e[2], one)
            local t1 = clock()
            if one.failed > 0 and (R.WasCut(one.out) or since + (t1 - began) >= R.DOUBT) then return "cut", ran end
            R.Count(st, i, e[1], one, t1 - t0)
            ran = ran + 1
            if o.tick and t1 - t0 >= R.WHY then
                local _, row, ms = o.tick()
                if row then st.why[e[1]] = string.format("%s %.0f", row, ms) end
            end
            if o.note then o.note(e[1], t1 - t0, one.failed > 0) end
            if ok == false and o.mend then o.mend() end
        end
    end
    return st.i >= #list and "done" or "more", ran
end
-- Pure: a failed test's lines out of a run's. -> the rest
function R.Without(out, name)
    local kept, skip = {}, false
    for _, l in ipairs(out) do
        if l:sub(1, 5) == "FAIL " then skip = l == "FAIL " .. name end
        if not skip then kept[#kept + 1] = l end
    end
    return kept
end
-- Those that failed, once more: it may have been the moment (a flight, a fight), and a whole run again would be
-- ten reloads. What passes now counts as passed, and stays named: res.again. What doesn't says why it didn't now.
-- res: a run, or the kept result of a whole one; list, o: as R.Go's. -> how many were tried
function R.Again(res, list, o)
    local by, began, tried, still = {}, o.clock(), 0, {}
    for _, e in ipairs(list) do by[e[1]] = e[2] end
    for _, name in ipairs(res.failing or {}) do
        local fn, stays = by[name], true
        if fn and (tried == 0 or (o.used or 0) + o.clock() - began < o.most) then
            tried = tried + 1
            local one = { passed = 0, failed = 0, checks = 0, out = {} }
            local ok = o.one(name, fn, one)
            if one.failed == 0 then
                stays = false
                res.passed, res.failed, res.out = res.passed + 1, res.failed - 1, R.Without(res.out, name)
                res.again = res.again or {}
                res.again[name] = true
                if o.note then o.note(name, nil, false) end
            elseif not R.WasCut(one.out) then
                res.out = R.Without(res.out, name)
                for _, l in ipairs(one.out) do res.out[#res.out + 1] = l end
            end
            if ok == false and o.mend then o.mend() end
        end
        if stays then still[#still + 1] = name end
    end
    res.failing = still
    return tried
end
-- The game stopped the run: the test it was in goes first next time, or has failed when this isn't the
-- first time. -> its name, or nil when the run wasn't in one
function R.Cut(st, ms)
    local name, at = st.now, st.nowAt
    st.now, st.nowAt = nil, nil
    if not name or not at or st.done[at] then return nil end
    st.cuts[name] = (st.cuts[name] or 0) + 1
    st.cut = { name = name, ms = ms, at = date("%d %b %H:%M") }
    if st.cuts[name] >= R.CUTS then
        R.Count(st, at, name, { passed = 0, failed = 1, checks = 0,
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
-- What needs no copy: values stood in with ns.tests.With, your route put aside (TestAside.lua), the verdicts, the log.
function R.MendLight()
    ns.tests.Unwind(1)
    if ns.testAside then pcall(ns.testAside.BackAll) end
    if ns.disposition and ns.disposition.TestBack then pcall(ns.disposition.TestBack) end
    if ns.diag and ns.diag.TestLogBack then pcall(ns.diag.TestLogBack) end
    ns.tests.running = nil
end
-- As the session ends: a copy of the saved data and Flow's functions first. -> mend()
-- (Not when typed by hand: that run goes on for seconds while you play, and a copy from its start would
-- take back what you did since.) The diagnostics and the run itself are left alone: they're being written.
R.LEAVE = { diag = true, tests = true, reloads = true, reloadOut = true }
function R.Keeper()
    local data, fns, keys = R.Copy(ns.db, R.LEAVE), R.Functions(ns), ns.binds.Take()
    return function()
        R.MendLight()
        R.FunctionsBack(fns)
        R.PutBack(data)
        pcall(ns.binds.Back, keys)   -- (once more: buttons 3 and 4 go by the settings just put back)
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
-- Pure: an unfinished run in one line. "2,180 of 2,446 so far (2,180 passed, 0 failed); the other 266, about 9.8 s
-- of slower ones, a few at each reload, or now with /flow test".
function R.SoFar(st)
    return string.format("%s of %s so far (%s passed, %d failed); the other %s%s, a few at each reload, or now with /flow test",
        R.Num(st.i), R.Num(st.total), R.Num(st.passed), st.failed, R.Num(st.total - st.i),
        (st.leftMs or 0) >= 100 and string.format(", about %.1f s of slower ones", st.leftMs / 1000) or "")
end
-- Pure: " (2 of them only when tried again: a; b)", or "".
function R.AgainText(again)
    local names = {}
    for name in pairs(again or {}) do names[#names + 1] = name end
    if #names == 0 then return "" end
    table.sort(names)
    return string.format(" (%d of them only when tried again: %s)", #names, table.concat(names, "; "))
end
-- Pure: the line near the top of the diagnostics. run: ns.db.tests.run; last: ns.db.tests.last (the last whole one)
function R.TopLine(run, last, version)
    if type(last) == "table" and last.version == version and not (type(run) == "table" and run.version == version) then
        return string.format("self-tests: Flow %s was tested whole at %s: %s passed, %d failed%s", tostring(version),
            tostring(last.at), R.Num(last.passed), last.failed or 0, R.AgainText(last.again))
    end
    local whole = type(last) == "table" and last.version ~= version
        and string.format(" (the last one tested whole: %s, %s)", tostring(last.version), tostring(last.at)) or ""
    if type(run) == "table" and run.version == version then
        local cut = run.cut and string.format("the game stopped a run at %s after %.1f s, in \"%s\". ",
            tostring(run.cut.at), (run.cut.ms or 0) / 1000, tostring(run.cut.name)) or ""
        return "self-tests: NOT WHOLE yet for Flow " .. tostring(version) .. ": " .. cut .. R.SoFar(run) .. whole
    end
    return "self-tests: Flow " .. tostring(version) .. " hasn't been tested yet" .. whole
end
function R.Top()
    if ns.halfLoad.On() then return "self-tests: none, " .. ns.halfLoad.Line() end   -- (26.53.233)
    local T = ns.db and ns.db.tests or {}
    return R.TopLine(T.run, T.last, ns.tests.Version())
end
-- Pure (26.53.48): the tests that changed the keys Flow has bound for you, or nil. Not a failure: they're back before the next
-- frame. But a key that's dead later, or a test about keys that fails, starts here. keys: { { name, "R, SHIFT-R" } }
R.KEYS_SHOWN = 12
function R.KeysText(keys)
    if type(keys) ~= "table" or #keys == 0 then return nil end
    local bits = {}
    for i = 1, math.min(#keys, R.KEYS_SHOWN) do
        local k = tostring(keys[i][2])
        bits[i] = tostring(keys[i][1]):sub(1, 70) .. " (" .. (#k > 40 and k:sub(1, 40) .. "..." or k) .. ")"
    end
    return string.format("%d test(s) changed the keys Flow has bound for you (put back after each): %s%s", #keys, table.concat(bits, "; "),
        #keys > #bits and string.format("; and %d more", #keys - #bits) or "")
end
-- A run's lines: whole (its results as they always read) or so far.
function R.Lines(st, whole, slowest)
    local lines = {}
    if whole then
        lines[1] = string.format("tests: %d passed, %d failed (%d checks)", st.passed, st.failed, st.checks) .. R.AgainText(st.again)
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
    local keys = R.KeysText(st.keys)
    if keys then lines[#lines + 1] = "  " .. keys end
    local pace = R.PaceText(st.pace, ns.db.tests.pace)
    if pace then lines[#lines + 1] = "  " .. pace end
    for _, l in ipairs(st.out) do lines[#lines + 1] = l end
    return lines
end
function R.SlowestOf(st)
    local list = ns.tests.Slowest(st.times, ns.tests.SLOWEST)
    for _, e in ipairs(list) do e[3] = st.why[e[1]] end
    -- (Carried on the list itself, so whoever keeps or prints the slowest has them too.)
    list.areas = ns.tests.AreaList(st.areas, 10)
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
-- The kept run to carry on, or a new one (kept from now on). /flow test reload and /flow test all ask for a new one.
function R.Open(list)
    local T, version = ns.db.tests, ns.tests.Version()
    if T.forceNext or not R.Fits(T.run, version, list) then T.run = R.New(version, #list, R.Sign(list)) end
    T.forceNext = nil
    T.run.pace = R.Pace(clockNow)
    T.pace = math.min(T.pace or T.run.pace, T.run.pace)
    return T.run
end
-- What's known of each test from every run, whatever the version: T.slow = { [name] = { ms, turn } } (those of
-- R.SLOW ms or more; turn: when it last ran), T.failing = { [name] = true } (failed when it last ran).
function R.Known()
    local T = ns.db.tests
    T.turn, T.failing = (T.turn or 0) + 1, T.failing or {}
    if not T.slow then
        T.slow = {}
        for _, e in ipairs(T.last and T.last.slowest or {}) do T.slow[e[1]] = { e[2], 0 } end
    end
    return T.slow, T.failing, function(name, ms, failed)
        if ms then T.slow[name] = ms >= R.SLOW and { math.floor(ms + 0.5), T.turn } or nil end
        T.failing[name] = failed and true or nil
    end
end
-- Pure: what the tests still to do should take, by their last times (one never timed: a click test 15 ms, else 1).
function R.LeftMs(list, st, slow)
    local ms = 0
    for i, e in ipairs(list) do if not st.done[i] then ms = ms + (slow[e[1]] and slow[e[1]][1] or e[1]:sub(1, 6) == "click:" and 15 or 1) end end
    return ms
end
-- Whole: kept as the version's result. -> its slowest tests
function R.Finish(st, list)
    local slowest = R.SlowestOf(st)
    ns.tests.Keep(st.passed, st.failed, st.checks, st.out, st.ms, slowest)
    local T = ns.db.tests
    T.last.parts, T.last.failing, T.last.again = st.parts, st.failing, st.again
    T.run = nil
    -- (Tests that are gone or were renamed.)
    local here = {}
    for _, e in ipairs(list) do here[e[1]] = true end
    for _, known in ipairs({ T.slow or {}, T.failing or {} }) do
        for name in pairs(known) do if not here[name] then known[name] = nil end end
    end
    ns.lastTestRun = { at = date("%H:%M:%S"), passed = st.passed, failed = st.failed, checks = st.checks, out = st.out, ms = st.ms }
    return slowest
end

-- (26.52.62) Pure: has the game already let go of the character? At a logout (not at a /reload) it can answer every
-- question with nothing: no money, no XP, no quests, no tooltip. On 25 Dec four tests failed, by all signs only for that.
function R.GameGone(money, xpMax) return money == 0 and xpMax == 0 end
function R.Gone() return R.GameGone(ns.api.Safe(GetMoney()), ns.api.Safe(UnitXPMax("player"))) end
R.GONE = "the game had already let go of the character (money, XP, bags and quests read as nothing)"

-- One line of a part's result: into the diagnostics, which take what's printed.
function R.Say(line) print(line) end
-- The part a reload runs. since: ms the diagnostics have taken so far. Prints its lines (into the diagnostics).
function R.AtLogout(since)
    -- (As by hand: tests open windows and set the key, which the game doesn't allow in a fight.)
    -- (26.53.54: nor with a group in a dungeon: they're waiting for you.)
    if ns.halfLoad.On() then print("tests: not run, " .. ns.halfLoad.Line()) return "half" end   -- (26.53.233: they'd fail for that alone)
    local short = ns.reloadTime.Short()
    if short then print("tests: not run, you left " .. short .. ": at your next reload. " .. R.Top()) return end
    if R.Gone() then print("tests: not run, " .. R.GONE .. ": at your next reload. " .. R.Top()) return "gone" end
    R.typed = nil   -- (one typed by hand hands over: it's the same kept run)
    local began, T, list = clockNow(), ns.db.tests, R.List()
    -- (Whole already, and here again: only for what failed in it.)
    local whole = not T.forceNext and not R.Fits(T.run, ns.tests.Version(), list) and T.last and T.last.version == ns.tests.Version()
    local st = not whole and R.Open(list) or T.last
    local slow, failing, note = R.Known()
    R.open = { st = st, mend = R.Keeper(), began = began }
    local o = { clock = clockNow, one = ns.tests.RunOne, most = R.MOST, till = R.UNTIL, since = since or 0, mend = R.open.mend,
                slow = slow, note = note, tick = ns.perf.Tick }
    local ran, lines = 0
    o.used = clockNow() - began
    if (st.failed or 0) > 0 then
        local ok, n = pcall(R.Again, st, list, o)
        if ok then ran = n else R.open.mend() end
        o.used = clockNow() - began
    end
    if whole then
        lines = { string.format("tests: %d passed, %d failed (%d checks)%s, tested whole at %s; what had failed was tried again now", T.last.passed,
            T.last.failed, T.last.checks, R.AgainText(T.last.again), tostring(T.last.at)) }
        for _, l in ipairs(T.last.out) do lines[#lines + 1] = l end
    else
        st.parts = st.parts + 1
        o.queue = R.Queue(list, st, slow, failing)
        local before = st.i
        local perf = R.PerfNow()
        local ok, how = pcall(R.Go, list, st, o)
        st.rows = R.AddRows(st.rows or {}, perf, R.PerfNow())
        if not ok or how == "cut" then R.Settle() end
        ran = ran + st.i - before
        st.leftMs = R.LeftMs(list, st, slow)
        local all = st.i >= #list
        lines = R.Lines(st, all, all and R.Finish(st, list) or R.SlowestOf(st))
    end
    R.open = nil
    if ns.reloadTime then ns.reloadTime.Tests(ran, clockNow() - began) end
    for _, l in ipairs(lines) do R.Say(l) end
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

-- The window that shows where a typed run is (TestWindow.lua). It must never stop the run: what goes wrong in it is logged.
local function window(what, ...)
    local TW = ns.testWindow
    if not TW then return nil end
    local ok, res = pcall(TW[what], ...)
    if not ok then ns:Log("tests", "Flow Self-Tests, " .. what .. ": " .. tostring(res)) return nil end
    return res
end
-- (26.53.120) The run a text to copy is of. Two pasted results looked the same whichever run they were from.
-- R.ended: { at (time), version, whole, filter }: the last run typed by hand that came to its end; R.begun: when one last began.
-- Pure: what stands above its lines. now: when it's copied; later: another run began after it
function R.Head(e, now, later)
    local what = e.whole and "all of them" or string.format("only those with \"%s\" in their name", tostring(e.filter or ""))
    return { string.format("Flow %s self-tests, %s. This run ended %s.", tostring(e.version), what, date("%d %b %H:%M:%S", e.at)),
        string.format("Read %s: %s.", date("%d %b %H:%M:%S", now), later and "another run has begun since, so this one is old" or "no self-test has run since") }
end
function R.Text(e, lines, now)
    if not e then return lines end
    local out = R.Head(e, now or time(), R.begun ~= nil and R.begun ~= e.run)
    for _, l in ipairs(lines) do out[#out + 1] = l end
    return out
end

-- Stops a typed run after the test it's in. What's done is kept: /flow test carries on. -> was one running?
function R.Stop()
    local st = R.typed
    if not st then return false end
    R.typed = nil
    window("End", st, "stopped")
    ns:Print("tests: stopped at " .. R.Num(st.i) .. " of " .. R.Num(st.total) .. ". /flow test does the rest.")
    return true
end

-- /flow test [name]: over frames. Whole runs carry on the kept one ("all": from the start); a filtered one is only
-- printed.
function R.Typed(filter)
    if ns.halfLoad.On() then ns:Print("tests: not run, " .. ns.halfLoad.Line()) return end   -- (26.53.233)
    if R.typed then ns:Print("tests: already running, " .. R.Num(R.typed.i) .. " of " .. R.Num(R.typed.total) .. " done.") window("Again") return end
    if filter and filter:lower() == "all" then ns.db.tests.forceNext, filter = true, nil end
    local list = R.List(filter)
    local kept = not filter or filter == ""
    local st = kept and R.Open(list) or R.New(ns.tests.Version(), #list, R.Sign(list))
    local slow, failing, note = R.Known()
    R.typed, R.begun = st, st
    st.parts = st.parts + 1
    if kept then
        ns:Print(string.format("tests: running %s%s, about %.0f s while the game goes on (it stutters; they wait for a fight to end).", R.Num(#list - st.i),
            st.i > 0 and " more, the rest of this version's (/flow test all: every one again)" or "", math.max(1, R.LeftMs(list, st, slow) / 1000)))
    end
    window("Begin", st, { kept = kept, version = ns.tests.Version(), filter = filter, left = function() return R.LeftMs(list, st, slow) end })
    if kept and st.failed > 0 and not pcall(R.Again, st, list, { clock = clockNow, one = ns.tests.RunOne, most = R.FRAME, note = note }) then R.MendLight() end
    local queue = R.Queue(list, st, slow, failing)
    local turn = {}   -- (stopped and gone on with before the last step came round: that one doesn't run beside the new one)
    R.turn = turn
    local function step()
        if R.typed ~= st or R.turn ~= turn then return end
        -- (A fight: tests open windows and set the key, which the game doesn't allow in one. Wait.)
        if InCombatLockdown() then window("Tick", st, true) C_Timer.After(2, step) return end
        local began = clockNow()
        local ok, how = pcall(R.Go, list, st, { clock = clockNow, one = ns.tests.RunOne, most = R.FRAME, queue = queue, note = note, tick = ns.perf.Tick })
        if not ok or how == "cut" then
            R.MendLight()
            local name = R.Cut(st, clockNow() - began)
            if name then problem(name, "the game stopped the self-tests here before they were done") end
        end
        if st.i < #list then window("Tick", st, false) C_Timer.After(0, step) return end
        R.typed = nil
        local slowest = kept and R.Finish(st, list) or R.SlowestOf(st)
        local lines = R.Lines(st, true, slowest)
        for i, l in ipairs(lines) do if i == 1 then ns:Print(l) else R.Say(l) end end
        if kept then ns:Print("Flow " .. ns.tests.Version() .. " is tested whole. /reload puts it in the diagnostics.") end
        R.ended = { at = time(), version = ns.tests.Version(), whole = kept and true or false, filter = filter, run = st }
        -- A failure: open it in the copy window too, so it can be copied out. (26.53.51: from a button, with the window up.)
        if not window("End", st, "done", lines, R.ended) and st.failed > 0 and ns.copyBox then pcall(ns.copyBox.Show, ns.copyBox, "self-tests, " .. st.failed .. " failed", R.Text(R.ended, lines)) end
    end
    step()
end

-- (A test that types a run of its own isn't one of yours.)
ns:Register("testAside", "the last run", { of = function() return R end, keep = { "ended", "begun" } })

-- At login: a run the game stopped so hard that nothing after it ran, or an older version's.
-- Pure but for the run: run, version -> "cut" | "older" | nil
function R.LeftOver(run, version)
    if type(run) ~= "table" then return nil end
    if run.version ~= version or type(run.done) ~= "table" then return "older" end
    return run.now and "cut" or nil
end
ns:On("PLAYER_LOGIN", function()
    local T = ns.db.tests
    local what = R.LeftOver(T.run, ns.tests.Version())
    if what == "cut" then
        local name = R.Cut(T.run)
        if name and ns.DevInstall() then problem(name, "the game stopped the self-tests here before they were done, and nothing after them ran") end
    elseif what == "older" then
        -- (26.52.104) Not on the problems list any more: with a new version at nearly every reload it's the usual
        -- thing. The top line says which version was the last tested whole; a release needs one (docs/PUBLISHING.md).
        T.run = nil
    end
end)
