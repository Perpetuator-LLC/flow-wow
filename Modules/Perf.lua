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
local tick = { ms = 0, top = 0 }
P.testMs = 0   -- (26.53.32) all timed work that ran under a self-test, and st.test for a row: a stay in a dungeon is told without it (InsidePause.lua)
-- -> ms, the dearest row, its ms; and starts again
function P.Tick()
    local ms, name, top = tick.ms, tick.name, tick.top
    tick.ms, tick.name, tick.top = 0, nil, 0
    return ms, name, top
end
function P.Wrap(name, fn)
    if not clock then return fn end
    local st = P.stats[name] or { calls = 0, total = 0, max = 0, kb = 0 }
    P.stats[name] = st
    return function(...)
        depth = depth + 1
        local lvl = depth
        childMs[lvl], childKb[lvl] = 0, 0
        local m0, t0 = collectgarbage("count"), clock()
        local ok, a, b, c, d = P.Guard(fn, ...)
        local ms, made = clock() - t0, collectgarbage("count") - m0
        depth = lvl - 1
        if depth > 0 then
            childMs[depth] = childMs[depth] + ms
            if made > 0 then childKb[depth] = childKb[depth] + made end
        end
        local own, ownKb = ms - childMs[lvl], made - childKb[lvl]
        st.calls, st.total = st.calls + 1, st.total + own
        if own > st.max then st.max = own end
        tick.ms = tick.ms + own
        if own > tick.top then tick.top, tick.name = own, name end
        -- Memory it made (garbage to clean up later): the cleaner's work is
        -- CPU too, and a big number here is what swells "memory".
        if ownKb > 0 then st.kb = st.kb + ownKb end
        if ns.tests and ns.tests.running then
            local x = st.test
            if not x then x = { calls = 0, total = 0, kb = 0 }; st.test = x end
            x.calls, x.total = x.calls + 1, x.total + own
            if ownKb > 0 then x.kb = x.kb + ownKb end
            P.testMs = P.testMs + own
        end
        if not ok then error(a, 0) end
        return a, b, c, d
    end
end
P._depth = function() return depth end   -- (tests)

-- (26.53.36) Long work, a few ms a frame: fn(breathe) calls breathe() between its steps (never inside a pcall: Lua 5.1
-- can't stop there), and is taken up again the next frame once P.SPREAD_MS are gone. It starts the next frame.
--   done(ok, what fn returned, or the error); later(secs, fn): C_Timer.After (the self-tests pass their own).
-- -> a handle: h.over; h.Rush() does all that's left now; h.Stop() drops it; h.ms: its own share of a frame (nil:
--    P.SPREAD_MS); h.spent, h.slices, h.longest: ms worked so far, in how many frames, and the longest of them.
-- (26.53.55) fn gets due() too: is this frame's share used up? For work that has something to put away before it stops.
P.SPREAD_MS = 4
function P.Spread(name, fn, done, later)
    later = later or (C_Timer and C_Timer.After) or function() end
    local h, t0, rush = { spent = 0, slices = 0, longest = 0 }, 0, false
    local now = clock or function() return 0 end
    local function due() return not rush and now() - t0 >= (h.ms or P.SPREAD_MS) end
    local co = coroutine.create(function()
        return fn(function() if due() then coroutine.yield() end end, due)
    end)
    local function part()
        if h.over then return end
        t0 = now()
        local ok, a, b, c = coroutine.resume(co)
        local ms = now() - t0
        h.spent, h.slices, h.longest = h.spent + ms, h.slices + 1, math.max(h.longest, ms)
        if ok and coroutine.status(co) ~= "dead" then return end
        h.over = true
        if done then done(ok, a, b, c) end
    end
    local timed = P.Wrap(name, part)
    local function go()
        if h.over then return end
        timed()
        if not h.over then later(0, go) end
    end
    function h.Rush() rush = true; while not h.over do timed() end end
    function h.Stop() h.over = true end
    later(0, go)
    return h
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
    if ms > pt.max then pt.max = ms end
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
    return C_Timer.NewTicker(secs, function()
        if not P.RunsNow(opts.calm, opts.calm and ns.InFight() or false, opts.lite and ns.Lite and ns.Lite() or false, opts.lite) then return end
        if waits and waits() then return end
        pcall(timed)
    end)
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
-- other than this one, or nil.
function P.Where(stack)
    if type(stack) ~= "string" then return nil end
    for line in stack:gmatch("[^\n]+") do
        local file, n = line:match("([%w_]+)%.lua\"?%]?:(%d+)")
        if file and file ~= "Perf" then return file .. ".lua:" .. n end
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
function P.SetOnUpdate(frame, fn, every)
    if not fn then return frame:SetScript("OnUpdate", nil) end
    local run = P.Deep("OnUpdate " .. setBy(), fn)
    if not every then return frame:SetScript("OnUpdate", run) end
    local fixed = type(every) == "number" and every or nil
    local acc, now = 0, false
    frame:SetScript("OnUpdate", function(self, dt)
        acc = acc + (dt or 0)
        if not now and acc < (fixed or every()) then return end
        local gone = acc
        acc, now = 0, false
        return run(self, gone)
    end)
    return function() now = true end
end
-- C_Timer.NewTicker(secs, fn, n), timed as "ticker <file:line>".
function P.NewTicker(secs, fn, n)
    return C_Timer.NewTicker(secs, P.Deep("ticker " .. setBy(), fn), n)
end

-- C_Timer.After(secs, fn), timed as "after <file:line>" (26.52.104): what Flow puts off until a few seconds after
-- login was in no row, so a long frame there could be anyone's.
-- (As Flow loads, for two seconds or more: it stands in line with the others, StartUp.lua. rank: its place in it.)
function P.After(secs, fn, rank)
    local SU = ns.startUp
    if SU.taking and secs >= SU.JOIN then return SU.Join(setBy(), rank, fn, secs) end
    if not P.deep then return C_Timer.After(secs, fn) end
    return C_Timer.After(secs, P.Deep("after " .. setBy(), fn))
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
                P.AddPart(name, w, clock() - t0, collectgarbage("count") - m0)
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
function P.MemStep(m, kb)
    if m.last then
        if kb >= m.last then m.made = m.made + (kb - m.last) else m.cleaned = m.cleaned + 1 end
    end
    m.last, m.n = kb, m.n + 1
    if kb > m.peak then m.peak = kb end
    return m
end
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(1, function() P.MemStep(P.mem, collectgarbage("count")) end)
end

-- Catches a slowdown by itself (Problems.lua). A hitch (one run of anything
-- timed taking HITCH ms or more) goes on the problems list, once per size
-- (50, 100, 200, 500, 1000 ms), and so does a job that keeps running without
-- changing anything (P.Idle).
P.HITCH = { 50, 100, 200, 500, 1000 }
-- Pure: the largest HITCH step `ms` reaches, or nil.
function P.HitchStep(ms)
    local step
    for _, s in ipairs(P.HITCH) do if (ms or 0) >= s then step = s end end
    return step
end
-- (0.35.949) Pure: the part of a timed function whose worst run was the longest, and that run's ms (nil: no parts).
function P.WorstPart(st)
    local best, ms
    for part, pt in pairs(st and st.parts or {}) do
        if (pt.max or 0) > (ms or 0) then best, ms = part, pt.max end
    end
    return best, ms
end
-- (0.35.949) Rows whose one long run is known, happens once a session and isn't Flow's to spread: said in
-- /flow perf with the reason, not put on the problems list again each session. A row goes here only with
-- the evidence that its time is one call into the game (P.Once(name, why)).
P.ONCE = {}
function P.Once(name, why) P.ONCE[name] = why end
function P.Watch(stats)
    if not (ns.problems and ns.problems.Note) then return end
    for name, st in pairs(stats or P.stats) do
        local step = P.HitchStep(st.max)
        if step and (st.noted or 0) < step and not name:find("^test") and not P.ONCE[name] then
            st.noted = step
            local ok, e = pcall(ns.problems.Note, "perf", name, "one run took " .. step .. " ms or more (a hitch you can see)")
            -- (26.52.38) And its slowest part, on the entry: "gather: skillplan" x18 outlived the session whose
            -- /flow perf could still say which profession it was.
            local part, ms = P.WorstPart(st)
            if ok and e then e.slow = part and string.format("%s, %.0f ms of %.0f", part, ms, st.max or 0) or nil end
        end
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
        bits[#bits + 1] = string.format("%s %.2f ms/s (%dx, worst %.1f ms%s)", e.part, e.pt.total / secs, e.pt.n or 0, e.pt.max,
            (e.pt.kb and e.pt.kb > 0) and string.format(", %.0f KB/s", e.pt.kb / secs) or "")
    end
    return "      " .. (st.partsLabel or "most in") .. ": " .. table.concat(bits, ", ")
end

function P:Reset()
    for _, st in pairs(self.stats) do st.calls, st.total, st.max, st.kb, st.parts, st.test = 0, 0, 0, 0, nil, nil end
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
        if i <= P.SHOWN or st.max > 16 then
            out[#out + 1] = string.format("  %-32s %6.2f ms/s  avg %5.2f ms  worst %6.1f ms  makes %6.1f KB/s  (%d calls)",
                r.name, st.total / secs, st.total / st.calls, st.max, (st.kb or 0) / secs, st.calls)
            local parts = P.PartsLine(st, secs)
            if parts then out[#out + 1] = parts end
        else
            rest, restMs = rest + 1, restMs + st.total
        end
    end
    if rest > 0 then out[#out + 1] = string.format("  (and %d more, %.2f ms/s together)", rest, restMs / secs) end
    -- One frame at 60 fps is ~16 ms: anything near that is a hitch you'd feel.
    for _, r in ipairs(rows) do
        if r.st.max > 16 then
            -- (0.35.949) With the part that was slowest at its worst: the "most in" line goes by time in all,
            -- and a part that is quick but for one run (the 50 ms of "the way there") wasn't on it.
            local part, ms = P.WorstPart(r.st)
            out[#out + 1] = string.format("  ! %s once took %.0f ms (a visible hitch%s)%s", r.name, r.st.max,
                part and string.format("; its slowest part at worst: %s, %.0f ms", part, ms) or "",
                P.ONCE[r.name] and (": " .. P.ONCE[r.name]) or "")
        end
    end
    return out
end

ns:On("PLAYER_LOGIN", function() P.since = GetTime() end)

P.SHOWN = 40   -- rows in the report (and any row with a hitch)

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
    for _, line in ipairs(ns.insidePause.Lines()) do print("  " .. line) end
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
    local text = string.format("Flow's timed work %.0f ms%s", f.flow, f.row and string.format(" (most: %s, %.0f)", f.row, f.rowMs) or "")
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
    f.flow, f.row, f.rowMs, f.addons = p.flow, p.row, p.rowMs, p.addons
end
