-- How much of your computer Flow uses: time spent in each of its update
-- loops (arrow, rotation, route planning, map, tracker) and its memory.
-- /flow perf shows it; the diagnostics snapshot saves it, so a slow spot
-- shows up in tools\read-diag.ps1 without anyone having to notice it.

local _, ns = ...
local P = { stats = {}, since = nil }
ns.perf = P

local clock = debugprofilestop

-- fn wrapped so each call's time is added to `name`. Errors pass through
-- (callers keep their own pcall).
-- Own time only: when a timed function calls another timed one (the arrow
-- update planning the route), the inner one's time and memory count for
-- the inner one alone, so no time is counted twice and the total is true.
local depth, childMs, childKb = 0, {}, {}
-- (0.35.955) An error under a timed function keeps who called it. P.Wrap caught it with pcall and raised it
-- again by its words alone, so by the time the game's error handler (or Flow's own catch) saw it, the
-- stack began here in Perf.lua: on a developer install, where every OnUpdate, ticker and event is timed,
-- "called through" (0.35.938) could name no caller at all. Now the handler runs where the error is, while
-- the stack still stands (Problems.lua P.Handler keeps the chain for whoever records the error).
-- Only where this client's xpcall hands arguments on (P.XARGS, tried once here): a closure a call
-- would be garbage ten thousand times a second.
local function onError(err)
    local PR = ns.problems
    if PR and PR.Handler then return PR.Handler(err) end
    return err
end
P.XARGS = false
do
    local ok, got = pcall(function() return select(2, xpcall(function(a) return a end, function(e) return e end, 7)) end)
    P.XARGS = ok and got == 7
end
-- fn(...) run protected, the chain kept on an error. -> ok, results or the error (as pcall)
function P.Guard(fn, ...)
    if P.XARGS then return xpcall(fn, onError, ...) end
    return pcall(fn, ...)
end
-- (26.52.104) All timed work since the last look, and the dearest row in it: how much of a long frame was
-- Flow's (ns.loginFrames below reads it once a frame after login, and the self-tests at each slow one).
-- (26.53.66) And every row in it, with how often it ran: "111 ms, the dearest 11" was one job ten times or ten jobs once.
local tick = { ms = 0, top = 0, rows = {}, n = 0 }
local lastRows, olderRows = { n = 0 }, { n = 0 }   -- (this look's and the one before: a pause is told of a frame late)
P.testMs = 0   -- (26.53.32) all timed work that ran under a self-test, and st.test for a row: a stay in a dungeon is told without it (InsidePause.lua)
-- -> ms, the dearest single run's row, its ms; and starts again
function P.Tick()
    local ms, name, top = tick.ms, tick.name, tick.top
    lastRows, olderRows = olderRows, lastRows
    for i = 1, tick.n do
        local st = tick.rows[i]
        lastRows[i] = lastRows[i] or {}
        lastRows[i][1], lastRows[i][2], lastRows[i][3] = st.name, st.tickMs, st.tickN
        st.tickMs = nil
    end
    lastRows.n = tick.n
    tick.ms, tick.name, tick.top, tick.n = 0, nil, 0, 0
    return ms, name, top
end
-- The rows of the last look (older: of the one before it), the dearest first.
-- -> "bags: marks 12.1 ms (3x), ..." (n of them), the first one's name; nil: none
function P.TickRows(n, older)
    local from = older and olderRows or lastRows
    if from.n == 0 then return nil end
    local l = {}
    for i = 1, from.n do l[i] = from[i] end
    table.sort(l, function(a, b) return a[2] > b[2] end)
    local out = {}
    for i = 1, math.min(n or 5, #l) do
        if l[i][2] >= 0.5 or i == 1 then out[i] = string.format("%s %.1f ms%s", l[i][1], l[i][2], l[i][3] > 1 and " (" .. l[i][3] .. "x)" or "") end
    end
    return table.concat(out, ", "), l[1][1]
end

-- (26.53.66) How much of this frame Flow has had: what's timed, once. The game's clock stands still within a frame, so a new
-- time is a new frame. Turns.lua goes by it; each frame over 8, 16 and 33 ms is counted.
local fr = { ms = 0, last = 0 }
P.over = { 0, 0, 0, worst = {}, rows = {} }
P.OVER, P.WORST = { 8, 16, 33 }, 5
local function frameOver(ms, tests)
    if ms < P.OVER[1] or tests then return end
    local v = P.over
    for i, least in ipairs(P.OVER) do if ms >= least then v[i] = v[i] + 1 end end
    if ms < P.OVER[2] then return end
    local top, most
    for i = 1, fr.n do
        local st = fr[i]
        if not most or st.frameMs > most then top, most = st, st.frameMs end
    end
    if top then v.rows[top.name] = (v.rows[top.name] or 0) + 1 end
    local w = v.worst
    if #w >= P.WORST and ms <= w[#w].ms then return end
    local l, out = {}, {}
    for i = 1, fr.n do l[i] = fr[i] end
    table.sort(l, function(a, b) return a.frameMs > b.frameMs end)
    -- (26.53.85: an event's row with the dearest of its handlers in that frame. "event GET_ITEM_INFO_RECEIVED 34" named no one.)
    for i = 1, math.min(5, #l) do
        local st = l[i]
        out[i] = string.format("%s %.0f%s", st.name, st.frameMs, st.framePart and (st.framePartMs or 0) >= 1 and string.format(" (%s %.0f)", st.framePart, st.framePartMs) or "")
    end
    w[#w + 1] = { at = time(), ms = ms, rows = table.concat(out, ", ") }
    table.sort(w, function(a, b) return a.ms > b.ms end)
    w[P.WORST + 1] = nil
end
fr.n = 0
function P.FrameMs()
    local now = GetTime()
    if now ~= fr.at then
        frameOver(fr.ms, fr.tests)
        for i = 1, fr.n do local st = fr[i]; st.frameMs, st.framePart, st.framePartMs = nil, nil, nil end
        fr.last, fr.ms, fr.at, fr.n, fr.tests = fr.ms, 0, now, 0, nil
    end
    return fr.ms
end
function P.LastFrame() P.FrameMs() return fr.last end
-- (What isn't timed by a row of its own: never counted twice.)
function P.FrameAtLeast(ms) if ms > P.FrameMs() then fr.ms = ms end end
-- (26.53.127) Was it you who'd have felt it? A self-test runs with the work in one go (PlanJob.lua), you leave with the screen
-- already still, and nothing moves behind a loading screen: "Flow Improvements: one run took 50 ms or more (a hitch you can
-- see)" stood seven times on the list, and the last one was a self-test's. st.max is the longest while you played; st.hid the
-- longest of the others, st.hidWhy whose. -> nil: you'd have felt it; else why not
P.covered = true   -- (a loading screen is up)
function P.Unfelt()
    if ns.tests and ns.tests.running then return "a self-test" end
    if ns.loggingOut then return "leaving" end
    if P.covered then return "loading" end
    return nil
end
-- (26.53.131) Pure: the part that took most of the run just over, all its pieces together: st.most = { part, ms, pieces }. "xpbonus,
-- 5 ms of 61" named the longest single piece of a list made in one go; the 61 were many of them together.
function P.MostOf(st)
    st.most = nil
    for part, pt in pairs(st.parts) do
        if pt.run == st.run and (not st.most or pt.runMs > st.most[2]) then st.most = { part, pt.runMs, pt.runN } end
    end
end
-- Pure: a run of ms into a row, or a part of one. why: P.Unfelt's. st.hits: how many you'd have seen
function P.Ran(st, ms, why)
    if why then
        if ms > (st.hid or 0) then st.hid, st.hidWhy = ms, why end
        return
    end
    if ms > st.max then
        st.max = ms
        if st.parts then P.MostOf(st) end
    end
    if ms >= P.HITCH[1] then st.hits = (st.hits or 0) + 1 end
end
-- Pure: the longest run of a row or a part of one, felt or not.
function P.Longest(st) return math.max(st and st.max or 0, st and st.hid or 0) end
ns:On("LOADING_SCREEN_ENABLED", function() P.covered = true end)
ns:On("LOADING_SCREEN_DISABLED", function() P.covered = false end)
ns:On("PLAYER_ENTERING_WORLD", function() P.Later(10, function() P.covered = false end) end)   -- (should the game not say the screen is gone)
function P.Wrap(name, fn)
    if not clock then return fn end
    local st = P.stats[name] or { calls = 0, total = 0, max = 0, kb = 0 }
    st.name = name
    P.stats[name] = st
    return function(...)
        if depth == 0 then P.FrameMs() end
        depth = depth + 1
        local lvl = depth
        childMs[lvl], childKb[lvl] = 0, 0
        st.run, st.inRun = (st.run or 0) + 1, true
        local m0, t0 = collectgarbage("count"), clock()
        local ok, a, b, c, d = P.Guard(fn, ...)
        local ms, made = clock() - t0, collectgarbage("count") - m0
        depth = lvl - 1
        if depth > 0 then
            childMs[depth] = childMs[depth] + ms
            if made > 0 then childKb[depth] = childKb[depth] + made end
        else
            fr.ms = fr.ms + ms
        end
        local own, ownKb = ms - childMs[lvl], made - childKb[lvl]
        st.calls, st.total = st.calls + 1, st.total + own
        st.inRun = nil
        P.Ran(st, own, P.Unfelt())
        if own >= P.HITCH[1] and own == st.max then st.hitch = P.Hitch(GetTime(), own) end
        tick.ms = tick.ms + own
        if own > tick.top then tick.top, tick.name = own, name end
        if st.tickMs then st.tickMs, st.tickN = st.tickMs + own, st.tickN + 1
        else tick.n = tick.n + 1; tick.rows[tick.n] = st; st.tickMs, st.tickN = own, 1 end
        if st.frameMs then st.frameMs = st.frameMs + own else fr.n = fr.n + 1; fr[fr.n] = st; st.frameMs = own end
        -- Memory it made (garbage to clean up later): the cleaner's work is
        -- CPU too, and a big number here is what swells "memory".
        if ownKb > 0 then st.kb = st.kb + ownKb end
        if ns.tests and ns.tests.running then
            fr.tests = true
            local x = st.test
            if not x then x = { calls = 0, total = 0, kb = 0 }; st.test = x end
            x.calls, x.total = x.calls + 1, x.total + own
            if ownKb > 0 then x.kb = x.kb + ownKb end
            P.testMs = P.testMs + own
        elseif P.fighting then
            -- (26.53.85) What of it fell in a fight, apart: a stay in a dungeon says both (InsidePause.lua).
            st.fms = (st.fms or 0) + own
            if ownKb > 0 then st.fkb = (st.fkb or 0) + ownKb end
        end
        if not ok then error(a, 0) end
        return a, b, c, d
    end
end
P._depth = function() return depth end   -- (tests)
-- (26.53.85) Seconds of the session you were in a fight. (This file's handlers are the first: the pull's own frame counts as
-- the fight's, the frame it ends in doesn't.)
P.fighting = InCombatLockdown and InCombatLockdown() and true or false
local fightAt, fightSecs = P.fighting and GetTime() or nil, 0
function P.Fighting(on)
    if on == P.fighting then return end
    local now = GetTime()
    if on then fightAt = now else fightSecs = fightSecs + (now - (fightAt or now)); fightAt = nil end
    P.fighting = on
end
function P.FightSecs() return fightSecs + (fightAt and GetTime() - fightAt or 0) end
ns:On("PLAYER_REGEN_DISABLED", function() P.Fighting(true) end)
ns:On("PLAYER_REGEN_ENABLED", function() P.Fighting(false) end)

-- (26.53.36) Long work, a few ms a frame: fn(breathe) calls breathe() between its steps (never inside a pcall: Lua 5.1
-- can't stop there), and is taken up again the next frame once P.SPREAD_MS are gone. It starts the next frame.
--   done(ok, what fn returned, or the error); later(secs, fn): Flow's one line (Turns.lua), where it takes turns with
--   everything else and gets what the frame has left (the self-tests pass their own).
-- -> a handle: h.over; h.Rush() does all that's left now; h.Stop() drops it; h.ms: its own share of a frame (nil:
--    P.SPREAD_MS); h.spent, h.slices, h.longest: ms worked so far, in how many frames, and the longest of them.
-- (26.53.55) fn gets due() too: is this frame's share used up? For work that has something to put away before it stops.
-- (26.53.66) And wait(): stands still until the next frame whatever is left of this one, for what somebody else works out.
-- (26.53.316) And say(part): from here on it's doing that; the report and a hitch name it, in each frame it was at (P.AddPart).
P.SPREAD_MS = 4
function P.Spread(name, fn, done, later)
    local h, t0, rush, share = { spent = 0, slices = 0, longest = 0, slack = 0 }, 0, false, 0
    later = later or function(_, go) ns.turns.Next(go, h) end   -- (a caller's own gets h too)
    local now = clock or function() return 0 end
    local doing, since = nil, 0
    local function book() local t = now() if doing then P.AddPart(name, doing, t - since) end since = t end
    local function say(what) book(); doing = what end
    local function due() return not rush and now() - t0 >= share end
    local co = coroutine.create(function()
        return fn(function() if due() then coroutine.yield() end end, due, function()
            if rush then return false end   -- (all of it now: nothing to wait for)
            coroutine.yield()
            return true
        end, say)
    end)
    local function part()
        if h.over then return end
        share = ns.turns.Share(h.ms or P.SPREAD_MS, h.slack)
        t0 = now()
        since = t0
        local ok, a, b, c = coroutine.resume(co)
        local ms = now() - t0
        book()
        h.spent, h.slices, h.longest = h.spent + ms, h.slices + 1, math.max(h.longest, ms)
        if ok and coroutine.status(co) ~= "dead" then return end
        h.over = true
        if not ok then ns.problems.Job(name, a, co) end   -- (26.53.159: told here for every job; `done` only says what to do without it)
        if done then done(ok, a, b, c) end
    end
    local timed = P.Wrap(name, part)
    local function go()
        if h.over then return end
        timed()
        if not h.over then later(0, go, h) end
    end
    function h.Rush() rush = true; while not h.over do timed() end end
    function h.Stop() h.over = true end
    later(0, go, h)
    return h
end

-- (26.53.68) A `later` for work that stands still in a fight and looks again every `secs` seconds.
function P.OutOfFights(secs)
    return function(_, go, h)
        local function look()
            if ns.InFight() then P.Later(secs, look) else ns.turns.Next(go, h) end
        end
        look()
    end
end

-- (26.53.55) pcall for work that may stop inside it: Lua 5.1 can't stop inside a pcall ("attempt to yield across
-- metamethod/C-call boundary"), so the call gets a coroutine of its own, and when it stops, so does its caller. Only for code that is itself
-- run by P.Spread or N.Sliced; anywhere else, pcall. -> as pcall
function P.Try(fn, ...)
    local co = coroutine.create(fn)
    local ok, a, b, c = coroutine.resume(co, ...)
    while ok and coroutine.status(co) ~= "dead" do
        coroutine.yield()
        ok, a, b, c = coroutine.resume(co)
    end
    return ok, a, b, c
end

-- Time inside one timed function, split by part (Flow Actions by step):
-- the report names the costliest parts under its row, so a slow entry says
-- which part of it to look at. Cheap enough to run on every call (one clock
-- read per part, no memory count).
function P.AddPart(name, part, ms, kb)
    local st = P.stats[name]
    if not (st and part and ms) then return end
    local parts = st.parts or {}
    st.parts = parts
    local pt = parts[part] or { total = 0, max = 0, n = 0 }
    parts[part] = pt
    pt.total, pt.n = pt.total + ms, pt.n + 1
    P.Ran(pt, ms, P.Unfelt())
    if st.inRun then
        if pt.run ~= st.run then pt.run, pt.runMs, pt.runN = st.run, 0, 0 end
        pt.runMs, pt.runN = pt.runMs + ms, pt.runN + 1
    end
    if kb and kb > 0 then pt.kb = (pt.kb or 0) + kb end
end

-- (0.35.796) Parts of one timed function, time and memory made, in order:
-- local mark = P.Marker("arrow + minimap (2/s)"); mark() at the start, then
-- mark("steer") after each part. "makes 2414 KB/s" said the arrow made
-- garbage but not where; the parts line now says which part makes it.
function P.Marker(name, readKB)   -- readKB: the heap reader (tests pass their own: 0.35.987)
    readKB = readKB or function() return collectgarbage("count") end
    local t0, m0
    return function(part)
        if not clock then return end
        local t1, m1 = clock(), readKB()
        if part and t0 then P.AddPart(name, part, t1 - t0, m1 - m0) end
        t0, m0 = t1, m1
    end
end

-------------------------------------------------------------------------------
-- What runs when (0.35.796). "What we can't have is when the user is running
-- around the world playing and we're doing a bunch of computation ... if they
-- get into combat or a large combat or a raid situation, we're going to lock
-- up their machine." Work that only keeps Flow's views up to date waits for a
-- calm moment: not in a fight (and lite mode, below, for raids and dungeons).
-------------------------------------------------------------------------------
-- In a fight: the game's lockdown, or you're in combat (a mob on you before
-- the lockdown starts).
function ns.InFight()
    if InCombatLockdown and InCombatLockdown() then return true end
    return (UnitAffectingCombat and UnitAffectingCombat("player")) and true or false
end
-- Pure: does a background job run this time? calm: it waits out fights;
-- fight: you're in one; lite: lite mode; liteToo: it waits out lite mode too.
function P.RunsNow(calm, fight, lite, liteToo)
    if calm and fight then return false end
    if liteToo and lite then return false end
    return true
end
-- A repeating background job, timed under `name` in /flow perf.
-- opts.calm: skipped in a fight. opts.lite: skipped in lite mode too.
-- opts.outside (26.53.32): it waits inside a dungeon or a raid (InsidePause.lua); "last": after one more run there.
function P.Every(secs, name, fn, opts)
    if not (C_Timer and C_Timer.NewTicker) then return nil end
    opts = opts or {}
    local timed = P.Wrap(name, fn)
    local waits = opts.outside and ns.insidePause.Gate(name, opts.outside) or nil
    return P.Ticks(secs, function()
        if not P.RunsNow(opts.calm, opts.calm and ns.InFight() or false, opts.lite and ns.Lite and ns.Lite() or false, opts.lite) then return end
        if waits and waits() then return end
        pcall(timed)
    end)
end
-- (26.53.66) What comes round every so many seconds has its turn in a frame with room for it (Turns.lua): a dozen that fall
-- due together were one long frame. One that's still waiting isn't put in twice.
function P.Ticks(secs, fn)
    local ticker, waits
    local h = { cost = 0 }
    local function go()
        waits = nil
        if not (ticker.IsCancelled and ticker:IsCancelled()) then fn() end
    end
    ticker = C_Timer.NewTicker(secs, function()
        if waits then return end
        waits = true
        ns.turns.Due(go, h)
    end)
    return ticker
end

-------------------------------------------------------------------------------
-- Everything that runs often, timed (0.35.801). "Flow feels glitchy while I
-- play: too many calculations while recording?" /flow perf timed only the
-- loops someone had thought to time: the trail network's tidy ran every few
-- seconds for hours and no row showed it. Now every OnUpdate, ticker and game
-- event of Flow's goes through these, named by the file and line that set it
-- up ("OnUpdate Nav.lua:7121", "ticker Engine.lua:1883", "event BAG_UPDATE"
-- with each handler's file and line under it), so nothing that runs often is
-- left out. Timing is on on a developer install, or with /flow perf deep on;
-- off, each call costs one function call more and nothing else.
-------------------------------------------------------------------------------
local function devInstall()
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = pcall(function() return meta and meta("Flow", "X-Flow-Dev") end)
    return ok and v == "1"
end
P.deep = devInstall() and true or false

-- Pure: "Nav.lua:7121" from a debugstack text: its first line in a Flow file
-- other than this one, or nil. skip: another file to look past.
function P.Where(stack, skip)
    if type(stack) ~= "string" then return nil end
    for line in stack:gmatch("[^\n]+") do
        local file, n = line:match("([%w_]+)%.lua\"?%]?:(%d+)")
        if file and file ~= "Perf" and file ~= skip then return file .. ".lua:" .. n end
    end
    return nil
end
local function setBy()
    local ok, s = pcall(debugstack or error, 2, 6, 0)
    return (ok and P.Where(s)) or "?"
end

-- fn, timed under `name` while P.deep is on (else called as it is).
function P.Deep(name, fn)
    local timed
    return function(...)
        if not P.deep then return fn(...) end
        timed = timed or P.Wrap(name, fn)
        return timed(...)
    end
end
-- frame:SetScript("OnUpdate", fn), timed as "OnUpdate <file:line>".
-- (26.53.32) every: seconds between runs (a number, or a function that says so now): fn(frame, the time since its last run).
-- The frames between cost one sum. A dozen jobs counted to a fifth of a second inside fn, and each count was timed: about
-- half a millisecond of every second a job, for nothing. -> with `every`, a function that has it run at the next frame.
-- (26.53.66) With `every`, a frame that is full already (Turns.lua) is let by, a few at most.
function P.SetOnUpdate(frame, fn, every)
    if not fn then return frame:SetScript("OnUpdate", nil) end
    local run = P.Deep("OnUpdate " .. setBy(), fn)
    if not every then return frame:SetScript("OnUpdate", run) end
    local fixed = type(every) == "number" and every or nil
    local acc, now, cost, passed = 0, false, 0, 0
    local function went(before, t0, ...)
        local ms = clock() - t0
        P.FrameAtLeast(before + ms)
        cost = math.max(ms, cost * 0.8)
        return ...
    end
    frame:SetScript("OnUpdate", function(self, dt)
        acc = acc + (dt or 0)
        if not now then
            if acc < (fixed or every()) then return end
            if passed < ns.turns.PATIENCE and ns.turns.Full(cost) then passed = passed + 1 return end
        end
        local gone = acc
        acc, now, passed = 0, false, 0
        if not clock then return run(self, gone) end
        return went(P.FrameMs(), clock(), run(self, gone))
    end)
    return function() now = true end
end
-- C_Timer.NewTicker(secs, fn, n), timed as "ticker <file:line>".
-- (n of them: each when it's due, for the last one may be what ends something.)
function P.NewTicker(secs, fn, n)
    fn = P.Deep("ticker " .. setBy(), fn)
    if n then return C_Timer.NewTicker(secs, fn, n) end
    return P.Ticks(secs, fn)
end

-- C_Timer.After(secs, fn), timed as "after <file:line>" (26.52.104): what Flow puts off until a few seconds after
-- login was in no row, so a long frame there could be anyone's.
-- (As Flow loads, for two seconds or more: it stands in line with the others, StartUp.lua. rank: its place in it.)
function P.After(secs, fn, rank)
    local SU = ns.startUp
    if SU.taking and secs >= SU.JOIN then return SU.Join(setBy(), rank, fn, secs) end
    return P.Later(secs, fn)
end
-- (26.53.66) The same, never in the line for a login: work put off for a moment, in the first frame with room for it.
local rowOf, costOf = {}, {}
function P.Later(secs, fn, h)
    if not P.deep then return ns.turns.After(secs, fn, h) end
    local at = setBy()
    local run = rowOf[at]
    if not run then run = P.Wrap("after " .. at, function(f) f() end); rowOf[at], costOf[at] = run, { cost = 0 } end
    return ns.turns.After(secs, function() run(fn) end, h or costOf[at])
end

-- (26.53.66) fn once, in the next frame with room, however often it's asked for before that: what only brings Flow's views
-- up to date after an event the game sends in bursts (a quest log changes three times in one hand-in). Timed as `name`.
local soonRow, soonCost = {}, {}
function P.Soon(name, fn)
    if not soonRow[name] then soonRow[name], soonCost[name] = P.Wrap(name, function(f) f() end), { cost = 0 } end
    local run = soonRow[name]
    return ns.turns.Once(name, function() run(fn) end, soonCost[name])
end

-- Game events (Core.lua's ns:On hands them here while P.deep is on): one row
-- per event, its handlers as the row's parts by where each was registered.
local eventRows, whereOf = {}, {}
function P.Event(event, list, run, onWhere, ...)
    local row = eventRows[event]
    if not row then
        local name = "event " .. event
        row = P.Wrap(name, function(lst, rn, ...)
            for _, fn in ipairs(lst) do
                local t0, m0 = clock(), collectgarbage("count")
                rn(fn, ...)
                local w = whereOf[fn]
                if not w then
                    w = P.Where(onWhere and onWhere[fn]) or "?"
                    whereOf[fn] = w
                end
                local ms = clock() - t0
                P.AddPart(name, w, ms, collectgarbage("count") - m0)
                local st = P.stats[name]
                if ms > (st.framePartMs or 0) then st.framePart, st.framePartMs = w, ms end
            end
        end)
        eventRows[event] = row
    end
    row(list, run, ...)
end

-- All add-ons' Lua memory, read once a second (one cheap call): how fast it
-- grows between the clean-ups. Every KB made is cleaned up later, and that
-- clean-up is the stutter; the rows' "makes" say how much of it is Flow's.
P.mem = { made = 0, cleaned = 0, last = nil, peak = 0, n = 0 }
-- Pure: one reading into the tally; -> the tally.
-- now (26.53.143): the time of this reading, for m.turns: how often memory began to fall after it had risen, a clean-up's start.
function P.MemStep(m, kb, now)
    if m.last then
        if kb >= m.last then m.made, m.falling = m.made + (kb - m.last), nil
        else
            m.cleaned = m.cleaned + 1
            if not m.falling then
                m.falling, m.turns = true, (m.turns or 0) + 1
                if now then P.Turned(P.hitches, now) end
            end
        end
    end
    m.last, m.n = kb, m.n + 1
    if kb > m.peak then m.peak = kb end
    return m
end
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(1, function() P.MemStep(P.mem, collectgarbage("count"), GetTime()) end)
end
-- (26.53.143) Was a hitch the work's own, or the game cleaning up memory in the middle of it? "walked ways" took 64 ms in one
-- frame of 708, and the same work from the same trails had taken 5 at most eight minutes before: nothing said what else ran.
-- Lua frees all add-ons' old memory a little at a time, but for one stretch it can't break off, and whoever is running then is
-- billed for it. Memory falls right after that stretch: a fall that begins within P.CLEAN_SECS of a hitch is the sign of it.
P.CLEAN_SECS = 2.5
P.hitches = {}   -- the last few: { at, ms, turned = a clean-up began with it }
function P.Hitch(at, ms)
    local h = { at = at, ms = ms }
    table.insert(P.hitches, 1, h)
    P.hitches[9] = nil
    return h
end
-- Pure: memory began to fall at `now`.
function P.Turned(list, now)
    for _, h in ipairs(list) do if now >= h.at and now - h.at <= P.CLEAN_SECS then h.turned = true end end
end
-- Pure: what that says of a hitch, or nil (none, or too soon to tell). m: P.mem, secs: how long it has been read
function P.CleanWords(h, m, now, secs)
    if not h or (not h.turned and now - h.at <= P.CLEAN_SECS) then return nil end
    if not h.turned then return "no clean-up of memory began with it: the time is its own" end
    return string.format("a clean-up of all add-ons' memory began with it (%d did in %d s): likely that, not its own work", m.turns or 0, secs)
end

-- Catches a slowdown by itself (Problems.lua). A hitch (one run of anything
-- timed taking HITCH ms or more while you played: P.Unfelt) goes on the problems
-- list, once per size (50, 100, 200, 500, 1000 ms) with how many such runs there
-- were, and so does a job that keeps running without changing anything (P.Idle).
P.HITCH = { 50, 100, 200, 500, 1000 }
-- Pure: the largest HITCH step `ms` reaches, or nil.
function P.HitchStep(ms)
    local step
    for _, s in ipairs(P.HITCH) do if (ms or 0) >= s then step = s end end
    return step
end
-- (0.35.949) Pure: the part of a timed function whose worst run was the longest, and that run's ms (nil: no parts).
-- (26.53.131) When it's known what the longest run was made of: the part that took most of it, its ms there, in how many pieces.
function P.WorstPart(st)
    if st and st.most then return st.most[1], st.most[2], st.most[3] end
    local best, ms
    for part, pt in pairs(st and st.parts or {}) do
        if (pt.max or 0) > (ms or 0) then best, ms = part, pt.max end
    end
    return best, ms
end
-- (26.53.85) An event's handlers by their longest run, those of 1 ms on: "Cast.lua:1215 7.1, FormFollow.lua:247 3.8" (nil: none).
function P.LongestParts(st, n)
    local l = {}
    for part, pt in pairs(st and st.parts or {}) do if (pt.max or 0) >= 1 then l[#l + 1] = { part, pt.max } end end
    if #l == 0 then return nil end
    table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    for i = 1, #l do l[i] = string.format("%s %.1f", l[i][1], l[i][2]) end
    return table.concat(l, ", ", 1, math.min(n or 6, #l))
end
-- (0.35.949) Rows whose one long run is known, happens once a session and isn't Flow's to spread: said in
-- /flow perf with the reason, not put on the problems list again each session. A row goes here only with
-- the evidence that its time is one call into the game (P.Once(name, why)).
P.ONCE = {}
function P.Once(name, why) P.ONCE[name] = why end
function P.Pieces(n) return n and n > 1 and string.format(" in %d pieces", n) or "" end
P.HITCH_SAID = "one run took %d ms or more while you played (a hitch you can see)"
function P.Watch(stats)
    if not (ns.problems and ns.problems.Note) then return end
    for name, st in pairs(stats or P.stats) do
        local step = P.HitchStep(st.max)
        local more = (st.hits or 0) - (st.told or 0)
        if step and (st.noted or 0) < step and not name:find("^test") and not P.ONCE[name] then
            st.noted, st.told = step, st.hits
            local ok, e = pcall(ns.problems.Note, "perf", name, string.format(P.HITCH_SAID, step))
            -- (26.52.38) And its slowest part, on the entry: "gather: skillplan" x18 outlived the session whose
            -- /flow perf could still say which profession it was.
            local part, ms, n = P.WorstPart(st)
            if ok and e then
                e.slow = part and string.format("%s, %.0f ms of %.0f%s", part, ms, st.max or 0, P.Pieces(n)) or nil
                e.felt, st.entry = (e.felt or 0) + math.max(more, 1), e
            end
        elseif more > 0 and st.entry then
            st.told, st.entry.felt = st.hits, (st.entry.felt or 0) + more
        end
        if st.entry and st.hitch then st.entry.clean = P.CleanWords(st.hitch, P.mem, GetTime(), P.mem.n) end
    end
end
P.IDLE_RUNS = 3
P.idle = {}
-- A job ran; changed: whether it did anything. Runs in a row that changed
-- nothing are counted, and the third goes on the problems list. -> the count
function P.Idle(name, changed)
    if changed then P.idle[name] = 0 return 0 end
    local n = (P.idle[name] or 0) + 1
    P.idle[name] = n
    if n == P.IDLE_RUNS and ns.problems and ns.problems.Note then
        pcall(ns.problems.Note, "perf", name, "ran " .. n .. " times in a row and changed nothing")
    end
    return n
end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(60, function() pcall(P.Watch) end) end

-- What a row's parts are, said in the report ("refreshed after" for the
-- route: each refresh's cause, how often, and what those refreshes cost).
function P.PartsLabel(name, label, n)
    local st = P.stats[name]
    if st then st.partsLabel, st.partsShown = label, n end
end

-- "      most in: gear:upgrade 2.10 ms/s (3613x, worst 15.9 ms), ..." for one
-- row, or nil. (P.PartsLabel gives a row its own word for "most in".)
function P.PartsLine(st, secs, n)
    if not st.parts then return nil end
    local list = {}
    for part, pt in pairs(st.parts) do
        if pt.total > 0 then list[#list + 1] = { part = part, pt = pt } end
    end
    if #list == 0 then return nil end
    table.sort(list, function(a, b) return a.pt.total > b.pt.total end)
    local bits = {}
    for i = 1, math.min(n or st.partsShown or 4, #list) do
        local e = list[i]
        bits[#bits + 1] = string.format("%s %.2f ms/s (%dx, worst %.1f ms%s)", e.part, e.pt.total / secs, e.pt.n or 0, P.Longest(e.pt),
            (e.pt.kb and e.pt.kb > 0) and string.format(", %.0f KB/s", e.pt.kb / secs) or "")
    end
    return "      " .. (st.partsLabel or "most in") .. ": " .. table.concat(bits, ", ")
end

function P:Reset()
    for _, st in pairs(self.stats) do
        st.calls, st.total, st.max, st.kb, st.parts, st.test, st.fms, st.fkb = 0, 0, 0, 0, nil, nil, nil, nil
        st.hid, st.hidWhy, st.hits, st.told, st.most, st.hitch = nil, nil, nil, nil, nil, nil
    end
    self.since = GetTime()
    P.mem = { made = 0, cleaned = 0, last = nil, peak = 0, n = 0 }
end

local function memoryKB()
    local update = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or UpdateAddOnMemoryUsage
    local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
    if not (update and get) then return nil end
    pcall(update)
    local ok, kb = pcall(get, "Flow")
    return ok and kb or nil
end

-- Lines for /flow perf and the snapshot. `quick` (the snapshot) skips the
-- full garbage clean-up and the second memory scan: a full clean-up walks
-- every addon's memory in one frame, a hitch you can feel. (26.52.104: at a reload too: with 377 MB of
-- add-ons' memory it was 0.2 s of every one.)
function P:Report(quick)
    local secs = math.max(GetTime() - (self.since or GetTime()), 1)
    local out, rows, sum = {}, {}, 0
    for name, st in pairs(self.stats) do
        if st.calls > 0 then rows[#rows + 1] = { name = name, st = st }; sum = sum + st.total end
    end
    table.sort(rows, function(a, b) return a.st.total > b.st.total end)
    local kb = memoryKB()
    local kept
    if not quick then
        -- What Flow really keeps: after a full clean-up of the garbage.
        collectgarbage("collect")
        kept = memoryKB()
    end
    out[#out + 1] = string.format("over %d s: Flow used %.2f ms per second (%.2f%% of one CPU core), memory %s (%s)",
        secs, sum / secs, sum / secs / 10, kb and string.format("%.1f MB", kb / 1024) or "?",
        quick and "/flow perf for what's kept after clean-up"
            or ((kept and string.format("%.1f MB", kept / 1024) or "?") .. " kept after clean-up"))
    -- (0.35.801) Garbage: Flow's share of what all add-ons made. Its clean-up is the stutter.
    local flowKb = 0
    for _, r in ipairs(rows) do flowKb = flowKb + (r.st.kb or 0) end
    local m = P.mem
    out[#out + 1] = string.format("  garbage: Flow's timed work made %.0f KB/s; all add-ons' Lua memory grew %.0f KB/s between clean-ups (%d clean-ups seen, now %.1f MB, peak %.1f MB); timing of every OnUpdate, ticker and event: %s",
        flowKb / secs, m.n > 1 and m.made / secs or 0, m.cleaned, (m.last or 0) / 1024, m.peak / 1024,
        P.deep and "on" or "off (/flow perf deep on)")
    -- (0.35.801) With every OnUpdate and event timed there are a hundred rows: the
    -- ones that matter (SHOWN, or any with a visible hitch), then the rest in one line.
    local rest, restMs = 0, 0
    for i, r in ipairs(rows) do
        local st = r.st
        if i <= P.SHOWN or P.Longest(st) > 16 then
            out[#out + 1] = string.format("  %-32s %6.2f ms/s  avg %5.2f ms  worst %6.1f ms  makes %6.1f KB/s  (%d calls%s)",
                r.name, st.total / secs, st.total / st.calls, st.max, (st.kb or 0) / secs, st.calls,
                (st.hid or 0) > math.max(st.max, 1) and string.format("; %.1f ms in %s", st.hid, st.hidWhy) or "")
            local parts = P.PartsLine(st, secs)
            if parts then out[#out + 1] = parts end
        else
            rest, restMs = rest + 1, restMs + st.total
        end
    end
    if rest > 0 then out[#out + 1] = string.format("  (and %d more, %.2f ms/s together)", rest, restMs / secs) end
    -- One frame at 60 fps is ~16 ms: anything near that is a hitch you'd feel.
    local hidden = {}
    for _, r in ipairs(rows) do
        if (r.st.hid or 0) > math.max(r.st.max, 16) then hidden[#hidden + 1] = r end
        if r.st.max > 16 then
            -- (0.35.949) With the part that was slowest at its worst: the "most in" line goes by time in all,
            -- and a part that is quick but for one run (the 50 ms of "the way there") wasn't on it.
            local part, ms, n = P.WorstPart(r.st)
            local clean = P.CleanWords(r.st.hitch, P.mem, GetTime(), P.mem.n)
            out[#out + 1] = string.format("  ! %s once took %.0f ms (a visible hitch%s%s)%s", r.name, r.st.max,
                part and string.format("; its slowest part at worst: %s, %.0f ms%s", part, ms, P.Pieces(n)) or "",
                clean and "; " .. clean or "", P.ONCE[r.name] and (": " .. P.ONCE[r.name]) or "")
        end
    end
    -- (26.53.127) Longer, but not while you played: no hitch.
    if #hidden > 0 then
        table.sort(hidden, function(a, b) return a.st.hid > b.st.hid end)
        for i = 1, math.min(#hidden, P.HIDDEN) do hidden[i] = string.format("%s %.0f ms (%s)", hidden[i].name, hidden[i].st.hid, hidden[i].st.hidWhy) end
        out[#out + 1] = "  longer, but not while you played: " .. table.concat(hidden, ", ", 1, math.min(#hidden, P.HIDDEN))
            .. (#hidden > P.HIDDEN and string.format(", and %d more", #hidden - P.HIDDEN) or "")
    end
    return out
end

ns:On("PLAYER_LOGIN", function() P.since = GetTime() end)

P.SHOWN = 40   -- rows in the report (and any row with a hitch)
P.HIDDEN = 8   -- of those long only where you'd not feel it

ns.commands.perf = function(arg)
    arg = (arg or ""):lower()
    if arg == "reset" then P:Reset(); ns:Print("perf counters reset") return end
    local deep = arg:match("^deep%s*(%a*)$")
    if deep then
        if deep == "on" or deep == "off" then
            ns.db.perf.deep = (deep == "on")
            P.deep = ns.db.perf.deep
        end
        ns:Print("timing every OnUpdate, ticker and event: " .. (P.deep and "on" or "off")
            .. " (/flow perf deep on | off; a developer install has it on).")
        return
    end
    ns:Print("performance:")
    print("  lite mode: " .. ((ns.Lite() and ("on (" .. tostring(ns.liteWhy) .. ")")) or "off") .. (ns.loginFrames.last and ("; " .. ns.loginFrames.last) or ""))
    if arg ~= "quick" then for _, line in ipairs(ns.insidePause.Lines()) do print("  " .. line) end end   -- (the snapshot has them as "inside")
    for _, line in ipairs(P:Report(arg == "quick")) do print(line) end
    print("  /flow perf reset")
end

-- Lite mode: inside a dungeon or raid, or during a boss fight, Flow eases off
-- the parts you don't need there (route planning, the arrow and minimap at
-- full speed, map and tracker refreshes) so it never adds to lag in a boss
-- fight. The rotation, the Flow key and bags keep running as normal.
-- 0.35.373: a raid group counts wherever you are, and so do battlegrounds
-- and arenas ("can we detect when in raid mode and then disable parts of the
-- system?"). What eases off: the route is gathered at most every 20 seconds,
-- the arrow and minimap run at 2 a second, the world map and tracker refresh
-- every 2 s, the meters once a second, trips aren't timed, and the self-tests
-- never run. What stays: the rotation, both buttons, the meters, bags.
-- 26.53.32: inside a dungeon or a raid the route isn't gathered at all (InsidePause.lua).
-- Pure: why lite mode is on (a few words), or nil when it isn't.
function ns.LiteWhy(inInstance, kind, boss, inRaid, setting)
    if setting == false then return nil end
    if boss then return "a boss fight" end
    if inInstance and kind == "raid" then return "in a raid" end
    if inInstance and kind == "party" then return "in a dungeon" end
    if inInstance and (kind == "pvp" or kind == "arena") then return "in a battleground" end
    if inRaid then return "in a raid group" end
    return nil
end
local liteAt, liteVal, liteStand = 0, false, nil
function ns.Lite()
    local now = GetTime()
    -- (Inside.lua: a self-test's place isn't yours, nor yours a self-test's.)
    if now - liteAt < 1 and liteStand == ns.inside.stand then return liteVal end
    liteAt, liteStand = now, ns.inside.stand
    local inInstance, kind = ns.inside.Where()
    local boss = IsEncounterInProgress and IsEncounterInProgress() or false
    local inRaid = IsInRaid and IsInRaid() and true or false
    ns.liteWhy = ns.LiteWhy(inInstance, kind, boss, inRaid, ns.db and ns.db.perf and ns.db.perf.lite)
    liteVal = ns.liteWhy ~= nil
    return liteVal
end
ns:On("GROUP_ROSTER_UPDATE", function() liteAt = 0 end)
ns:OnLoad(function(saved)
    saved.perf = saved.perf or {}
    if saved.perf.deep ~= nil then P.deep = saved.perf.deep == true end
    -- (Here, not at file level: this file loads before Flow Settings does.)
    if not (ns.settings and ns.settings.AddCheck) then return end
    ns.settings:AddCheck({
        group = "group", topic = "advanced",
        label = "Ease off in raids, dungeons and battlegrounds",
        note = "(lite mode)",
        tip = "In a raid group, inside a dungeon, raid or battleground, and in a boss fight, Flow stops the work you don't need there so it never adds to lag: "
            .. "the route is gathered far less often, the arrow, map and tracker refresh slower, trips aren't timed. "
            .. "Inside a dungeon or a raid your route waits altogether, and is worked out once when you come out. Your buttons, the rotation and the meters run as always. "
            .. "/flow perf says whether it's on right now.",
        get = function() return not (ns.db.perf and ns.db.perf.lite == false) end,
        set = function(on) ns.db.perf = ns.db.perf or {}; if on then ns.db.perf.lite = nil else ns.db.perf.lite = false end; ns.insidePause.Check() end,
    })
end)
ns:On("ENCOUNTER_START", function() liteAt = 0 end)
ns:On("ENCOUNTER_END", function() liteAt = 0 end)
ns:On("PLAYER_ENTERING_WORLD", function() liteAt = 0 end)

-------------------------------------------------------------------------------
-- Long frames right after login (0.35.336). "Every time the game loads,
-- between 2 and 10 seconds afterwards, there's a freezing moment: look at
-- what is happening right there." Whatever causes one (Flow, another add-on,
-- the game streaming the world in), a frame that took far too long is noted
-- with when it happened, for the first 40 seconds, and the log says so. It
-- doesn't say whose fault a frame was; /flow perf's "once took" lines do
-- that for Flow's own work. (26.53.54: the whole session is watched, by
-- Pauses.lua, which tells of the first 40 seconds here.)
-------------------------------------------------------------------------------
local LF = { WATCH = 40, LONG = 0.15, KEEP = 5 }
ns.loginFrames = LF
-- Pure: adds a long frame to the list (the longest KEEP are kept, longest first). -> it
function LF.Note(list, at, seconds, keep)
    local f = { at = at, ms = seconds * 1000 }
    list[#list + 1] = f
    table.sort(list, function(a, b) return a.ms > b.ms end)
    for i = #list, (keep or LF.KEEP) + 1, -1 do list[i] = nil end
    return f
end
-- (26.52.104) Whose a long frame was. Flow's own timed work in it (with its dearest row), and where this client
-- has the game's add-on profiler, what each add-on's Lua took in the frame before (its last whole one).
-- Pure: f: { flow, row, rowMs, addons = { { name, ms }... } } -> the words, or nil when nothing was measured
function LF.Why(f)
    if not f.flow then return nil end
    local text = string.format("Flow's timed work %.0f ms%s", f.flow, f.rows and " (" .. f.rows .. ")"
        or f.row and string.format(" (most: %s, %.0f)", f.row, f.rowMs) or "")
    if not f.addons then return text .. "; other add-ons not known (the game's add-on profiler isn't here or is off)" end
    local bits = {}
    for i, a in ipairs(f.addons) do bits[i] = string.format("%s %.0f ms", a[1], a[2]) end
    return text .. "; by the game's own count: " .. (#bits > 0 and table.concat(bits, ", ") or "no add-on over 10 ms")
end
-- -> { { name, ms }... } the three dearest add-ons of 10 ms or more in the last frame, or nil when the game can't say
function LF.Addons()
    local A, M = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if not (A and A.GetAddOnMetric and M and M.LastTime and C_AddOns and C_AddOns.GetNumAddOns) then return nil end
    if A.IsEnabled and not A.IsEnabled() then return nil end
    local out = {}
    for i = 1, C_AddOns.GetNumAddOns() do
        if C_AddOns.IsAddOnLoaded(i) then
            local name = C_AddOns.GetAddOnInfo(i)
            local ms = ns.api.Safe(A.GetAddOnMetric(name, M.LastTime))
            if type(ms) == "number" and ms >= 10 then out[#out + 1] = { name, math.floor(ms + 0.5) } end
        end
    end
    table.sort(out, function(a, b) return a[2] > b[2] end)
    for i = #out, 4, -1 do out[i] = nil end
    return out
end
-- Pure: the log's line.
function LF.Text(list, count, watch)
    if #list == 0 then return string.format("after login: no frame over %d ms in the first %d s", LF.LONG * 1000, watch or LF.WATCH) end
    local parts = {}
    for _, f in ipairs(list) do parts[#parts + 1] = string.format("%.0f ms at %.1f s", f.ms, f.at) end
    return string.format("after login: %d long frame(s) in the first %d s; the longest: %s", count, watch or LF.WATCH, table.concat(parts, ", "))
end
ns:On("PLAYER_LOGIN", function()
    LF.list, LF.count = {}, 0   -- (so far: ReloadTime.lua keeps them when you leave sooner)
    C_Timer.After(LF.WATCH, function()
        LF.last = LF.Text(LF.list, LF.count)
        pcall(ns.reloadTime.Frames)
        ns:Log("perf", LF.last)
    end)
end)
-- at: seconds after the world; p: Pauses.lua's { flow, row, rowMs, addons }
function LF.Seen(at, seconds, p)
    if not LF.list or at > LF.WATCH or seconds < LF.LONG then return end
    LF.count = LF.count + 1
    local f = LF.Note(LF.list, at, seconds)
    f.flow, f.row, f.rowMs, f.addons, f.rows = p.flow, p.row, p.rowMs, p.addons, p.rows
end
