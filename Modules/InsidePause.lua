-------------------------------------------------------------------------------
-- Flow - InsidePause.lua (26.53.32)
-- Inside a dungeon or a raid, Flow does only what you use in there.
--
-- "We don't want to be doing calculations etc while the user is in a dungeon or raid; we want flow to become as low
-- compute and minimal resource usage as possible." Lite mode (Perf.lua) made the route's work rarer in there; it still
-- gathered every step you have every 20 seconds, for an arrow that can't be drawn (the game gives no position inside).
-- Razorfen Downs, 28 Dec: 66.8 ms of every second and 3.4 MB of garbage a second, most of it for things not shown.
--
-- Now that work stops at the door: route steps, planning, skill plans, trails, walked distances, the hearthstone's
-- weighing, Flow Improvements, and the once-a-second watchers of the outside world. Coming out asks for one gathering, as
-- walking into a zone does. What goes on: your buttons, heals, threat bars, meters, bag marks and loot, and what is about
-- the dungeon itself (its group on the Flow Tracker, Flow Dungeon Reminder, drops), which go by the game's own events.
--
-- A dungeon and a raid only. A battleground and a raid group outdoors keep lite mode as it was: there you do have a
-- position, the arrow and the map are on, and a stale route would send you somewhere wrong.
--
-- A job of the outside world asks `ns.Paused()`, or is made with P.Every(..., { outside = true }) ("last": it runs once
-- more after you came in, for one whose words have to say it's waiting). What has to happen on the way in or out:
--   ns:Register("insidePause", key, { came = fn(now), went = fn(now, secs) })     now: time(); secs: how long you were in
--
-- /flow perf and the diagnostics say what your stay cost, and name any job that ran though it should have waited.
-------------------------------------------------------------------------------

local _, ns = ...
local IP = {}
ns.insidePause = IP

IP.KINDS = { party = "in a dungeon", raid = "in a raid" }
-- Pure: why the outside's work waits (a few words), or nil. setting: the tick "Ease off in raids, dungeons and battlegrounds".
function IP.Why(inInstance, kind, setting)
    if setting == false or not inInstance then return nil end
    return IP.KINDS[kind]
end

local askedAt, answer, askedFor = nil, nil, nil
-- -> why it waits now, or nil. Asked by many jobs a second: the game is asked once a second.
function ns.Paused()
    local now = GetTime()
    -- (Inside.lua: a self-test's place isn't yours, nor yours a self-test's.)
    if askedAt and now - askedAt < 1 and now >= askedAt and askedFor == ns.inside.stand then return answer end
    askedAt, askedFor = now, ns.inside.stand
    local inInstance, kind = ns.inside.Where()
    answer = IP.Why(inInstance, kind, ns.db and ns.db.perf and ns.db.perf.lite)
    return answer
end
function IP.Forget() askedAt = nil end

-------------------------------------------------------------------------------
-- The jobs that wait
-------------------------------------------------------------------------------
IP.rows = {}      -- [row of /flow perf] = true: it waits inside
IP.PREFIX = { "gather: " }   -- (a row a step source)
-- Rows timed by their own files that are only the outside's.
function IP.Row(name) IP.rows[name] = true return name end
for _, name in ipairs({ "route: order steps", "route: gather steps", "route: elites round your steps", "trails: joining walked tracks",
    "walked ways (a little a frame, now and then)", "arrow: walk or fly (1/s)", "gates: the way through (arrow, planner)",
    "Flow Improvements", "look ahead: weighing the hand-ins", "look ahead: what a hand-in opens", "Focus: weighing the zones" }) do IP.Row(name) end
function IP.IsRow(name)
    if IP.rows[name] then return true end
    for _, p in ipairs(IP.PREFIX) do if name:sub(1, #p) == p then return true end end
    return false
end

-- For P.Every: -> fn() -> true when the job waits this time. how: true, or "last" (once more after you came in).
function IP.Gate(name, how)
    IP.Row(name)
    local ran = false
    return function()
        if not ns.Paused() then ran = false return false end
        if how == "last" and not ran then
            ran = true
            IP.Allow(name)
            return false
        end
        return true
    end
end

-------------------------------------------------------------------------------
-- What your stay cost
-------------------------------------------------------------------------------
IP.KEEP = 4     -- stays kept
IP.TOP = 24     -- rows named
IP.TOP_PART = 10   -- of those in a fight, and out of one

-- Pure: the rows as they are now. -> { [name] = { calls, ms, kb, ms in fights, kb in fights } }. (Perf.lua keeps what ran under a self-test apart: st.test.)
function IP.Snap(stats)
    local out = {}
    for name, st in pairs(stats or {}) do
        local x = st.test
        out[name] = { (st.calls or 0) - (x and x.calls or 0), (st.total or 0) - (x and x.total or 0), (st.kb or 0) - (x and x.kb or 0),
            st.fms or 0, st.fkb or 0 }
    end
    return out
end
-- (26.53.85) Pure: one part of a stay (in a fight, or out of one). list: { { name, ms, kb } }, in all; secs: how long.
-- -> { secs, ms, kb (each a second), top = { { name, ms } } }
local function partOf(list, secs)
    local out = { secs = math.floor(secs + 0.5), ms = 0, kb = 0, top = {} }
    secs = math.max(secs, 1)
    table.sort(list, function(x, y) if x.ms ~= y.ms then return x.ms > y.ms end return x.name < y.name end)
    for i, r in ipairs(list) do
        out.ms, out.kb = out.ms + r.ms / secs, out.kb + r.kb / secs
        if i <= IP.TOP_PART and r.ms > 0 then out.top[i] = { name = r.name, ms = r.ms / secs } end
    end
    return out
end
-- Pure: what a stay cost. from, to: IP.Snap's; secs; isRow(name): it should have waited; allowed: { [name] = runs that were
-- meant (the last look on the way in, what you asked for) }; fightSecs: how much of it was fights (nil: not known).
-- -> { secs, ms, kb (each a second), top = { { name, ms, kb, n } }, ran = { { name, n, ms } }, rows, tests = ms of the
--      self-tests' own run, fight, calm = partOf's (26.53.85) }
function IP.Cost(from, to, secs, isRow, allowed, fightSecs)
    secs = math.max(secs or 0, 1)
    local out = { secs = math.floor(secs + 0.5), ms = 0, kb = 0, top = {}, ran = {}, rows = 0, tests = 0 }
    local list, fight, calm = {}, {}, {}
    for name, b in pairs(to) do
        local a = from[name]
        -- (Fewer than before: /flow perf reset meanwhile. All of it is since then.)
        if a and a[1] > b[1] then a = nil end
        local n, ms, kb = b[1] - (a and a[1] or 0), b[2] - (a and a[2] or 0), b[3] - (a and a[3] or 0)
        if n > 0 and (name:find("^test") or name:find("TestRun.lua", 1, true)) then out.tests = out.tests + ms
        elseif n > 0 then
            out.ms, out.kb, out.rows = out.ms + ms, out.kb + kb, out.rows + 1
            list[#list + 1] = { name = name, ms = ms / secs, kb = kb / secs, n = n }
            local fms, fkb = (b[4] or 0) - (a and a[4] or 0), (b[5] or 0) - (a and a[5] or 0)
            fight[#fight + 1] = { name = name, ms = fms, kb = fkb }
            calm[#calm + 1] = { name = name, ms = math.max(0, ms - fms), kb = math.max(0, kb - fkb) }
            local over = isRow(name) and n - (allowed and allowed[name] or 0) or 0
            if over > 0 then out.ran[#out.ran + 1] = { name = name, n = over, ms = ms / secs } end
        end
    end
    table.sort(list, function(x, y) if x.ms ~= y.ms then return x.ms > y.ms end return x.name < y.name end)
    table.sort(out.ran, function(x, y) if x.ms ~= y.ms then return x.ms > y.ms end return x.name < y.name end)
    for i = 1, math.min(IP.TOP, #list) do out.top[i] = list[i] end
    out.ms, out.kb = out.ms / secs, out.kb / secs
    if fightSecs then
        fightSecs = math.min(math.max(fightSecs, 0), secs)
        if fightSecs >= 1 then out.fight = partOf(fight, fightSecs) end
        if secs - fightSecs >= 1 then out.calm = partOf(calm, secs - fightSecs) end
    end
    return out
end
-- Pure: a stay in lines. s: { name, kind, t, cost, tests (ms the self-tests took), on (the tick), going }
function IP.StayLines(s)
    local c = s.cost
    local out = { string.format("%s%s, %s, %dm %02ds: Flow used %.1f ms a second (%.1f%% of one CPU core) and made %.0f KB of garbage a second%s%s",
        tostring(s.name or "?"), s.kind == "raid" and " (raid)" or "", s.t and date("%d %b %H:%M", s.t) or "?",
        math.floor(c.secs / 60), c.secs % 60, c.ms, c.ms / 10, c.kb,
        (s.tests or 0) + (c.tests or 0) >= 1 and string.format("; self-tests apart: %.0f ms in all", (s.tests or 0) + (c.tests or 0)) or "",
        s.on == false and "; easing off is turned off, so nothing waited" or "") }
    local bits
    for _, w in ipairs({ { c.fight, "in fights" }, { c.calm, "out of them" } }) do
        local p = w[1]
        if p then
            bits = {}
            for i, r in ipairs(p.top) do bits[i] = string.format("%s %.2f", r.name, r.ms) end
            out[#out + 1] = string.format("  %s (%dm %02ds): %.1f ms and %.0f KB a second; dearest: %s", w[2], math.floor(p.secs / 60), p.secs % 60, p.ms, p.kb,
                #bits > 0 and table.concat(bits, "; ") or "nothing")
        end
    end
    bits = {}
    for i, r in ipairs(c.top) do bits[i] = string.format("%s %.2f (%dx)", r.name, r.ms, r.n) end
    if #bits > 0 then out[#out + 1] = "  dearest, ms a second: " .. table.concat(bits, "; ") end
    if s.on ~= false then
        bits = {}
        for i, r in ipairs(c.ran) do
            if i > 8 then bits[i] = string.format("and %d more", #c.ran - 8) break end
            bits[i] = string.format("%s %dx, %.2f ms a second", r.name, r.n, r.ms)
        end
        out[#out + 1] = #bits > 0 and ("  ! ran though it should have waited: " .. table.concat(bits, "; "))
            or "  waited: the route's steps, its planning, trails, Flow Improvements and the outside's watchers (none ran)"
    end
    return out
end

local stay       -- the stay going on: { name, kind, t, at, from, allowed, tests }
local function testMs() return ns.perf and ns.perf.testMs or 0 end
-- Runs of a waiting row that are meant, n of them (nil: the next one).
function IP.Allow(name, n)
    if stay then stay.allowed[name] = (stay.allowed[name] or 0) + (n or 1) end
end
-- What you asked for inside (the arrow's "What's next?"): what ran since IP.Snap `was` was meant.
function IP.Asked(was)
    if not stay then return end
    local now = IP.Snap(ns.perf.stats)
    for name, b in pairs(now) do
        local n = IP.IsRow(name) and b[1] - (was[name] and was[name][1] or 0) or 0
        if n > 0 then IP.Allow(name, n) end
    end
end
function IP.Cur()
    if not stay then return nil end
    return { name = stay.name, kind = stay.kind, t = stay.t, tests = testMs() - stay.tests, on = stay.on,
        cost = IP.Cost(stay.from, IP.Snap(ns.perf.stats), GetTime() - stay.at, IP.IsRow, stay.allowed, ns.perf.FightSecs() - (stay.fights or 0)) }
end
local function kept()
    if not ns.db then return {} end
    ns.db.perf = ns.db.perf or {}
    ns.db.perf.stays = ns.db.perf.stays or {}
    return ns.db.perf.stays
end
-- Closes the stay going on: kept with its cost, the newest first.
local function close()
    local s = IP.Cur()
    stay = nil
    if not s or s.cost.secs < 20 then return end   -- (in and out again: nothing to tell)
    s.v = ns.Version and ns.Version() or nil
    local list = kept()
    table.insert(list, 1, s)
    while #list > IP.KEEP do table.remove(list) end
end

-------------------------------------------------------------------------------
-- In and out
-------------------------------------------------------------------------------
IP.since = nil    -- time() you came in (or reloaded in there), while the outside's work waits
local function each(which, ...)
    for key, def in ns:Each("insidePause") do
        if def[which] then
            local ok, err = pcall(def[which], ...)
            if not ok then
                ns:Log("perf", "inside, " .. which .. ", " .. tostring(key) .. ": " .. tostring(err))
                if ns.problems and ns.problems.Caught then pcall(ns.problems.Caught, err) end
            end
        end
    end
end
-- Looks at where you are now. -> "came", "went" or nil. now: time()
function IP.Check(now)
    IP.Forget()
    now = now or time()
    local inInstance, kind = ns.inside.Where()
    local within = inInstance and IP.KINDS[kind] ~= nil
    local name = within and ns.inside.Info() or nil
    -- The measure goes by the place, whether or not the tick lets anything wait: with it off, that's what it costs.
    if stay and (not within or stay.name ~= name) then close() end
    if within and not stay then
        stay = { name = name, kind = kind, t = now, at = GetTime(), from = IP.Snap(ns.perf.stats), allowed = {}, tests = testMs(), fights = ns.perf.FightSecs(),
            on = not (ns.db and ns.db.perf and ns.db.perf.lite == false) }
    end
    local why = ns.Paused()
    if why and not IP.since then
        IP.since = now
        ns:Log("perf", "inside: the route and the outside's work wait (" .. why .. ")")
        each("came", now)
        return "came"
    elseif not why and IP.since then
        local secs = math.max(0, now - IP.since)
        IP.since = nil
        ns:Log("perf", string.format("inside: out again after %d s, the route is gathered once", secs))
        each("went", now, secs)
        return "went"
    end
    return nil
end
-- (Before the parts that ask for a gathering here: this file loads before them.)
ns:On("PLAYER_ENTERING_WORLD", function() IP.Check() end)
ns:On("ZONE_CHANGED_NEW_AREA", function() IP.Check() end)
-- A reload or a logout inside: the time spent in there so far is told as on the way out, before what is saved is saved.
ns:On("PLAYER_LOGOUT", function()
    if IP.since then
        local now = time()
        each("went", now, math.max(0, now - IP.since))
        IP.since = nil
    end
    close()
end)

ns:Register("testAside", "inside pause", { of = function() return IP end, none = { "since" } })

-------------------------------------------------------------------------------
-- /flow perf and the diagnostics
-------------------------------------------------------------------------------
function IP.Lines()
    local out = { "inside dungeons and raids (what ran since you came in):" }
    local cur = IP.Cur()
    local function add(s, head)
        for i, l in ipairs(IP.StayLines(s)) do out[#out + 1] = "  " .. (i == 1 and head or "") .. l end
    end
    if cur then add(cur, "now: ") end
    for _, s in ipairs(kept()) do add(s, s.v and (s.v .. ": ") or "") end
    if #out == 1 then out[2] = "  no stay yet" end
    return out
end
function IP._Stay(v) if v ~= nil then stay = v or nil end return stay end   -- (tests: false clears it)
