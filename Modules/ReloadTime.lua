-------------------------------------------------------------------------------
-- Flow - ReloadTime.lua
-- What a /reload costs, part by part (26.52.104): "The slash reloads are taking a very long time. It makes me
-- wonder if we're just writing so much stuff to disk ... or maybe it's because I'm on that spinning disk."
-- The diagnostics said what each of their sections took and what loading took, but never the whole of one
-- reload side by side, so a slow one could be blamed on anything. Now each is kept as one line:
--
--   leaving      the self-tests, the diagnostics' own sections, and what else Flow does as the session ends
--   the game     from Flow's last line in the old session to its first in the new: writing the saved data,
--                taking the interface down, reading the add-ons that load before Flow. Not Flow's to change
--   coming back  Flow's files, its saved data, setting up, the first events, then the world
--   after        the frames that took far too long, with how much of each was Flow's (Perf.lua, ns.loginFrames)
--
-- The last RT.KEEP are kept (ns.db.reloads), with and without tests told apart. Lines: "--- reload" in the
-- diagnostics. Nothing here is about a character.
-------------------------------------------------------------------------------

local _, ns = ...
local RT = { KEEP = 10, SECTION = 20, OTHER = 2, MOST = 8 }
ns.reloadTime = RT

local clock = debugprofilestop
-- Seconds that go on through a /reload (debugprofilestop's may not).
function RT.Now() return (GetTimePreciseSec or GetTime)() end

-------------------------------------------------------------------------------
-- Leaving
-------------------------------------------------------------------------------
-- Core.lua hands its PLAYER_LOGOUT handlers here: each is run as it would be, and timed by where it was set up.
-- The half is in the saved data from the start and filled as it goes, so one the game stops is still told.
function RT.Leave(list, run, onWhere)
    local o = { at = date("%d %b %H:%M"), version = ns.tests and ns.tests.Version() or "?", ms = 0, tests = 0, testN = 0,
                diag = 0, sections = {}, others = {} }
    RT.out = o
    if ns.db then ns.db.reloadOut = o end
    pcall(RT.Frames)
    local began = clock and clock()
    for _, fn in ipairs(list) do
        local t0 = clock and clock()
        run(fn)
        if t0 then
            local where = ns.perf and ns.perf.Where(onWhere and onWhere[fn]) or "?"
            if where:sub(1, 9) ~= "Diag.lua:" then o.others[#o.others + 1] = { where, clock() - t0 } end
        end
    end
    RT.began = began
end
-- The last thing Flow does in the session (after Core.lua has put the character's data back).
function RT.Left()
    local o = RT.out
    if not o then return end
    if RT.began then o.ms = clock() - RT.began end
    o.sections, o.others = RT.Dearest(o.sections, RT.SECTION, RT.MOST), RT.Dearest(o.others, RT.OTHER, RT.MOST)
    o.t, o.time = RT.Now(), time()
end
-- (26.53.54) Is leaving to be quick? In a fight, or with a group inside a dungeon, a raid or a battleground, every second
-- away counts: no self-tests, and of the diagnostics only what costs next to nothing.
-- Pure: fight; kind: the kind of place you're inside (nil or "none": outside); grouped. -> why, in words, or nil
function RT.ShortWhy(fight, kind, grouped)
    if fight then return "in a fight" end
    if grouped and kind and kind ~= "none" then return "in a group inside a dungeon" end
    return nil
end
function RT.Short()
    local inside, kind = ns.inside.Where()
    return RT.ShortWhy(ns.firstUp.fighting or ns.InFight(), inside and kind or nil, IsInGroup and IsInGroup() or false)
end
-- One section of the diagnostics (Diag.lua), and the self-tests' part (TestRun.lua). Only as the session ends.
function RT.Section(name, ms)
    local o = RT.out
    if not o or name == "tests" then return end
    o.diag = o.diag + ms
    o.sections[#o.sections + 1] = { name, ms }
end
function RT.Tests(n, ms)
    local o = RT.out
    if o then o.testN, o.tests = o.testN + n, o.tests + ms end
end
-- Pure: { { name, ms }... } -> those of `least` ms or more, the dearest first, at most `most`, rounded.
function RT.Dearest(list, least, most)
    local out = {}
    for _, e in ipairs(list) do if e[2] >= least then out[#out + 1] = { e[1], math.floor(e[2] + 0.5) } end end
    table.sort(out, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    for i = #out, most + 1, -1 do out[i] = nil end
    return out
end

-------------------------------------------------------------------------------
-- Coming back
-------------------------------------------------------------------------------
-- Pure: the ms between leaving and Flow's first file, or nil when it can't be that: a login, a half the game
-- stopped, or two clocks that don't agree (the game was closed in between and the counter began again).
function RT.Gap(out, load, isReload)
    if not (isReload and out and out.t and out.time and load.t and load.time) then return nil end
    local gap, wall = load.t - out.t, load.time - out.time
    if gap < 0 or math.abs(gap - wall) > 3 then return nil end
    return gap * 1000
end
-- Pure: both halves as one kept reload. load: { t, time, version, files, saved, setup, world } (ms each)
function RT.Join(out, load, isReload)
    local function r(v) return v and math.floor(v + 0.5) or nil end
    local e = { at = load.at, version = load.version, reload = isReload and true or nil,
                files = r(load.files), saved = r(load.saved), setup = r(load.setup), world = r(load.world) }
    if out and isReload then
        e.tests, e.testN, e.diag, e.leaving = r(out.tests), out.testN, r(out.diag), r(out.ms)
        e.sections, e.others, e.stopped = out.sections, out.others, not out.t or nil
        e.gap = r(RT.Gap(out, load, isReload))
    end
    return e
end
-- Pure: from Flow's first line as you leave to the world, in ms, or nil when a part isn't known.
function RT.Whole(e)
    if not (e.reload and e.gap and e.files and e.world) or e.stopped then return nil end
    return e.leaving + e.gap + e.files + (e.saved or 0) + (e.setup or 0) + e.world
end

ns:OnLoad(function(saved)
    saved.reloads = saved.reloads or {}
    RT.prev, saved.reloadOut = saved.reloadOut, nil
end)
-- The world is there (LoadEnd.lua, after it has marked the clock): the two halves become one line.
function RT.World(isLogin, isReload)
    if RT.entry or not (isLogin or isReload) or not ns.db then return end
    local c = ns.loadClock or {}
    local function ms(a, b) return a and b and b - a or nil end
    RT.entry = RT.Join(RT.prev, { at = date("%d %b %H:%M"), t = c.t, time = c.time, version = ns.tests and ns.tests.Version() or "?",
        files = ms(c.start, c.files), saved = ms(c.files, c.saved), setup = ms(c.saved, c.setup), world = ms(c.setup, c.world) }, isReload)
    local list = ns.db.reloads
    table.insert(list, 1, RT.entry)
    for i = #list, RT.KEEP + 1, -1 do list[i] = nil end
end
-- The long frames after it, once they've been watched for (or as far as they have when you leave sooner), and
-- what Flow's own handlers of the first events took.
function RT.Frames()
    local e, LF = RT.entry, ns.loginFrames
    if not e or not (LF and LF.list) then return end
    e.long, e.longN = LF.list, LF.count
    local first = 0
    for _, ev in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }) do
        local st = ns.perf.stats["event " .. ev]
        first = first + (st and st.max or 0)
    end
    e.events = e.events or first > 0 and math.floor(first + 0.5) or nil
end

-------------------------------------------------------------------------------
-- What's said about it
-------------------------------------------------------------------------------
local function parts(list)
    local bits = {}
    for i, e in ipairs(list or {}) do bits[i] = string.format("%s %d", e[1], e[2]) end
    return table.concat(bits, ", ")
end
-- Pure: "leaving 1950 ms (312 tests 1420, the diagnostics 450, the rest 80)"
function RT.LeavingText(e)
    local rest = math.max(0, (e.leaving or 0) - (e.tests or 0) - (e.diag or 0))
    return string.format("leaving %d ms (%s, the diagnostics %d, the rest %d)", e.leaving or 0,
        (e.testN or 0) > 0 and string.format("%d tests %d", e.testN, e.tests or 0) or "no tests", e.diag or 0, rest)
end
-- Pure: one kept reload in a line.
function RT.Line(e)
    local function v(x) return x and tostring(x) or "?" end
    local whole = RT.Whole(e)
    local bits = {}
    if e.reload and e.leaving then
        bits[1] = e.stopped and "leaving: the game stopped Flow before it was done" or RT.LeavingText(e)
        bits[2] = "the game writing and starting again " .. v(e.gap)
    end
    bits[#bits + 1] = string.format("Flow's files %s, its saved data %s, setting up %s, to the world %s", v(e.files), v(e.saved), v(e.setup), v(e.world))
    if e.events then bits[#bits + 1] = "first events " .. e.events end
    if e.long then
        bits[#bits + 1] = (e.longN or 0) == 0 and "no long frame after"
            or string.format("%d long frame(s) after, the longest %.0f at %.1f s", e.longN, e.long[1].ms, e.long[1].at)
    end
    return string.format("%s %s, %s: %s%s", tostring(e.at), e.reload and "reload" or "login", tostring(e.version),
        whole and string.format("%.1f s: ", whole / 1000) or "", table.concat(bits, "; "))
end
-- Pure: the kept reloads with tests beside those without, or nil when none is whole.
function RT.Averages(list)
    local with, without = { 0, 0 }, { 0, 0 }
    for _, e in ipairs(list) do
        local ms = RT.Whole(e)
        if ms then
            local s = (e.testN or 0) > 0 and with or without
            s[1], s[2] = s[1] + 1, s[2] + ms
        end
    end
    local function say(s, what) return s[1] > 0 and string.format("%s %.1f s (%d)", what, s[2] / s[1] / 1000, s[1]) or nil end
    local a, b = say(with, "with self-tests"), say(without, "without")
    if not (a or b) then return nil end
    return "on average, from leaving to the world: " .. table.concat({ a or b, a and b or nil }, ", ")
end
-- Pure: the section's lines. list: ns.db.reloads; now: the half being written, or nil
function RT.LinesOf(list, now)
    local out = { "Flow: what a /reload costs, in ms (the newest first; " .. #list .. " kept)" }
    if now then
        local rest = RT.Dearest(now.sections, RT.SECTION, RT.MOST)
        out[#out + 1] = string.format("  this one so far: %s, the diagnostics %d%s",
            now.testN > 0 and string.format("%d tests %d", now.testN, now.tests) or "no tests", now.diag,
            #rest > 0 and " (" .. parts(rest) .. ")" or "")
    end
    for i, e in ipairs(list) do
        out[#out + 1] = "  " .. RT.Line(e)
        if i == 1 then
            if e.sections and #e.sections > 0 then out[#out + 1] = "    the diagnostics' dearest: " .. parts(e.sections) end
            if e.others and #e.others > 0 then out[#out + 1] = "    the rest, by where it's set up: " .. parts(e.others) end
            for _, f in ipairs(e.long or {}) do
                local why = ns.loginFrames.Why(f)
                if why then out[#out + 1] = string.format("    the frame of %.0f ms at %.1f s: %s", f.ms, f.at, why) end
            end
        end
    end
    local avg = RT.Averages(list)
    if avg then out[#out + 1] = "  " .. avg end
    return out
end
function RT.Lines()
    pcall(RT.Frames)
    return RT.LinesOf(ns.db and ns.db.reloads or {}, RT.out)
end
