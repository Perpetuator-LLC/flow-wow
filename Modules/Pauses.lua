-------------------------------------------------------------------------------
-- Flow - Pauses.lua
-- Every moment the game stood still, the whole session: when, how long, and whose it was.
--
-- "Make sure that we are still monitoring the performance during play."
--
-- Until now only the first 40 seconds after a login were watched (Perf.lua, ns.loginFrames: those still go there, for
-- "--- reload"). A frame over PZ.LONG is kept with what Flow ran in it and for how long, what the game's own add-on
-- profiler says (where it's on), and what was going on. Not a pause: a loading screen, and a game that is slow
-- throughout (its window in the background, a slow PC): it has to be twice what frames have been taking.
--
-- "--- pauses" in the diagnostics; a note on the problems list when Flow's share has grown against your last sessions.
-- Between pauses a frame costs a few sums. Nothing here is about a character.
-------------------------------------------------------------------------------

local _, ns = ...
local PZ = { LONG = 0.1, TIMES = 2, SKIP = 1.5, KEEP = 20, SESSIONS = 6, JOBS = 12, MINE = 0.5, MIN = 600, FEW = 3, JUST = 3 }
ns.pauses = PZ

-- Pure: is a frame of dt seconds a pause? usual: what frames have been taking
function PZ.Is(dt, usual) return dt > PZ.LONG and dt > usual * PZ.TIMES end
-- Pure: Flow's part of a pause in ms: its own timed work, or what the game counted for it when that's more
function PZ.Flow(p)
    local ms = p.flow or 0
    for _, a in ipairs(p.addons or {}) do if a[1] == ns.name and a[2] > ms then ms = a[2] end end
    return ms
end
function PZ.IsFlows(p) return PZ.Flow(p) >= p.ms * PZ.MINE end
-- Pure: a pause into the session's tally. s: { secs, n, flow, jobs = { [row] = { n, ms } } }; list: the kept ones, newest first
function PZ.Add(s, list, p)
    s.n = s.n + 1
    if PZ.IsFlows(p) then
        s.flow = s.flow + 1
        local job = p.row or "not known"
        s.jobs = s.jobs or {}
        local j = s.jobs[job]
        if not j then
            local n = 0
            for _ in pairs(s.jobs) do n = n + 1 end
            if n >= PZ.JOBS then job = "others" end
            j = s.jobs[job] or { n = 0, ms = 0 }
            s.jobs[job] = j
        end
        j.n, j.ms = j.n + 1, j.ms + math.floor(PZ.Flow(p) + 0.5)
    end
    table.insert(list, 1, p)
    list[PZ.KEEP + 1] = nil
end
-- Pure: the job behind most of Flow's -> its name, how many
function PZ.Most(s)
    local best, n, ms
    for job, j in pairs(s.jobs or {}) do
        if not n or j.n > n or j.n == n and (j.ms > ms or j.ms == ms and job < best) then best, n, ms = job, j.n, j.ms end
    end
    return best, n
end
local function anHour(n, secs) return secs > 0 and n * 3600 / secs or 0 end
-- Pure: has Flow's share grown? s: this session; before: the ones before it. Both long enough to say.
function PZ.Grown(s, before)
    local secs, n = 0, 0
    for _, b in ipairs(before) do secs, n = secs + b.secs, n + b.flow end
    if s.secs < PZ.MIN or secs < PZ.MIN or s.flow < PZ.FEW then return false end
    return anHour(s.flow, s.secs) > 2 * anHour(n, secs)
end

-------------------------------------------------------------------------------
-- The watch
-------------------------------------------------------------------------------
-- What was going on, in words. o: { fight, zone = seconds since you changed zone, window, windowAt = seconds since it opened,
-- since = seconds after the world, tests }
function PZ.What(o)
    local out = {}
    if o.tests then out[#out + 1] = "self-tests" end
    if o.fight then out[#out + 1] = "a fight" end
    if o.zone and o.zone <= PZ.JUST then out[#out + 1] = "a new zone" end
    if o.window and o.windowAt <= 1 then out[#out + 1] = o.window .. " opened" end
    if o.since and o.since < 60 then out[#out + 1] = string.format("%.0f s after loading", o.since) end
    return #out > 0 and table.concat(out, ", ") or nil
end
function PZ.Opened(window) PZ.window, PZ.windowAt = window, GetTime() end

local loading, world, zoneAt, usual = true, nil, nil, 0.02
local was, wasRow, wasTop = 0, nil, 0
-- One frame.
function PZ.Frame(dt)
    -- (A frame's length is told in the next one, and Flow's work falls on either side of this look: the dearer of the two.)
    local ms, row, top = ns.perf.Tick()
    if loading or GetTime() - world < PZ.SKIP then was = 0 return end   -- (the first frames after a loading screen are the game's own)
    local s = PZ.now
    s.secs = s.secs + dt
    if PZ.Is(dt, usual) then
        local now = GetTime()
        local p = { at = time(), ms = math.floor(dt * 1000 + 0.5) }
        if was > ms then p.flow, p.row, p.rowMs = was, wasRow, wasTop else p.flow, p.row, p.rowMs = ms, row, top end
        -- (26.53.66) What it was made of: the dearest single run says nothing where ten small ones share a frame.
        p.rows = ns.perf.TickRows(5, was > ms)
        local ok, addons = pcall(ns.loginFrames.Addons)
        p.addons = ok and addons or nil
        local tests = ns.testRun and ns.testRun.typed ~= nil or false
        p.what = PZ.What({ fight = ns.InFight(), zone = zoneAt and now - zoneAt, window = PZ.window, windowAt = PZ.windowAt and now - PZ.windowAt,
            since = now - PZ.began, tests = tests })
        if not tests then PZ.Add(s, ns.db.pauses.last, p) end   -- (a run you typed is work you asked for)
        ns.loginFrames.Seen(now - PZ.began, dt, p)
        if not s.told and PZ.Grown(s, ns.db.pauses.before) then
            s.told = true
            ns.problems.Note("perf", "pauses: " .. tostring(PZ.Most(s)), "more of the game's pauses an hour are Flow's than in your last sessions (\"pauses\" in the diagnostics)")
        end
    end
    usual = usual + (math.min(dt, 0.5) - usual) * 0.05
    was, wasRow, wasTop = ms, row, top
end

ns:OnLoad(function(saved)
    local d = type(saved.pauses) == "table" and saved.pauses or {}
    saved.pauses = d
    d.last, d.before = d.last or {}, d.before or {}
    if d.now and d.now.secs > 60 then
        table.insert(d.before, 1, d.now)
        d.before[PZ.SESSIONS + 1] = nil
    end
    PZ.now = { at = time(), secs = 0, n = 0, flow = 0 }
    d.now = PZ.now
end)
ns:On("LOADING_SCREEN_ENABLED", function() loading = true end)
ns:On("LOADING_SCREEN_DISABLED", function() loading, world = false, GetTime() end)
ns:On("PLAYER_ENTERING_WORLD", function()
    loading, world, zoneAt = false, GetTime(), GetTime()
    if PZ.watcher then return end
    PZ.began = world
    PZ.watcher = CreateFrame("Frame")
    ns.perf.SetOnUpdate(PZ.watcher, function(_, dt) PZ.Frame(dt) end)
end)
ns:On("ZONE_CHANGED_NEW_AREA", function() zoneAt = GetTime() end)

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function PZ.SessionText(s)
    local most, n = PZ.Most(s)
    return string.format("%.0f min played: %d pause(s), %.0f an hour; %d of them Flow's, %.0f an hour%s", s.secs / 60, s.n, anHour(s.n, s.secs),
        s.flow, anHour(s.flow, s.secs), most and string.format("; most: %s (%d)", most, n) or "")
end
function PZ.LinesOf(d, deep)
    local out = { string.format("Flow: pauses (a frame over %d ms and twice the usual; loading screens left out)", PZ.LONG * 1000) }
    out[#out + 1] = "  this session, " .. PZ.SessionText(d.now)
    for _, s in ipairs(d.before) do out[#out + 1] = "  before, from " .. date("%d %b %H:%M", s.at) .. ", " .. PZ.SessionText(s) end
    if not deep then out[#out + 1] = "  (Flow's part is told only for the jobs timed by name: /flow perf deep on times all of them)" end
    if #d.last > 0 then out[#out + 1] = "  the last ones:" end
    for _, p in ipairs(d.last) do
        out[#out + 1] = string.format("    %s: %d ms%s. %s", date("%d %b %H:%M:%S", p.at), p.ms, p.what and " (" .. p.what .. ")" or "", ns.loginFrames.Why(p) or "")
    end
    return out
end
function PZ.Lines() return PZ.LinesOf(ns.db.pauses, ns.perf.deep) end
