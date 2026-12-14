-------------------------------------------------------------------------------
-- Flow - Nav/DungeonVisit.lua
-- What Flow says about a dungeon when you walk in, beyond its quests (Dungeons.lua): how long your last run
-- here took, and, coming back after a wipe or a break, which bosses this visit has beaten already.
--
-- Ported from Z-Flow's Nav/DungeonVisit.lua and Nav/BossKills.lua (the pure words and the run timing; not
-- tested in game). Z-Flow's wing-from-the-last-boss and split runs aren't ported: they lean on Z-Flow's own
-- dungeon reader.
--
-- The game gives the time inside only by the clock, so a run is timed from the first time you're inside to
-- the last time Flow saw you there (entering, a boss beaten, loot, a zone change); a short step outside
-- (VISIT_GRACE) is the same run. Kept per character (ns.db.dungeonVisits); nothing is sent anywhere.
-------------------------------------------------------------------------------

local _, ns = ...
local V = {}
ns.dungeonVisit = V

V.VISIT_GRACE = 15 * 60   -- back inside within this long: the same run
V.MIN_RUN = 120           -- a run shorter than this (a door and back out) isn't kept
V.MAX_KILLS = 40

ns:OnLoad(function(saved) saved.dungeonVisits = saved.dungeonVisits or {} end)
ns:PerCharacter("dungeonVisits")

local function store()
    ns.db.dungeonVisits = ns.db.dungeonVisits or {}
    local s = ns.db.dungeonVisits
    s.last = s.last or {}   -- [plain dungeon name] = { secs, kills, at }
    return s
end

local function plain(s) return (tostring(s or ""):lower():gsub("^the ", ""):gsub("[^%a%d]", "")) end
V.Plain = plain

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- "45 seconds", "1 minute", "32 minutes", "1 hour", "1 hour 5 minutes".
function V.TimeText(secs)
    secs = math.floor(tonumber(secs) or 0)
    if secs < 0 then secs = 0 end
    if secs < 60 then return secs .. (secs == 1 and " second" or " seconds") end
    local mins = math.floor(secs / 60 + 0.5)
    if mins < 60 then return mins .. (mins == 1 and " minute" or " minutes") end
    local h, m = math.floor(mins / 60), mins % 60
    local out = h .. (h == 1 and " hour" or " hours")
    if m > 0 then out = out .. " " .. m .. (m == 1 and " minute" or " minutes") end
    return out
end

-- "3 days ago", "today", "yesterday".
function V.AgoText(at, now)
    local d = math.floor(((tonumber(now) or 0) - (tonumber(at) or 0)) / 86400)
    if d <= 0 then return "today" end
    if d == 1 then return "yesterday" end
    return d .. " days ago"
end

-- Pure: the last run's line, or nil with none. last: { secs, kills, at }.
function V.LastLine(last, now)
    if type(last) ~= "table" or (tonumber(last.secs) or 0) < V.MIN_RUN then return nil end
    local kills = tonumber(last.kills) or 0
    return string.format("Last run here: %s%s, %s", V.TimeText(last.secs),
        kills > 0 and string.format(", %d boss%s", kills, kills == 1 and "" or "es") or "", V.AgoText(last.at, now))
end

-- Pure: the bosses beaten this visit, or nil with none. total: how many bosses the dungeon has, if known.
function V.KillLine(kills, total)
    if type(kills) ~= "table" or #kills == 0 then return nil end
    local of = (tonumber(total) or 0) >= #kills and (tonumber(total) or 0) > 0 and string.format(" (%d of %d)", #kills, total) or ""
    return "Bosses beaten this visit: " .. table.concat(kills, ", ") .. of
end

-- Pure: the visit after you're seen inside a dungeon at now. cur: the visit so far (or nil).
-- -> the visit going on, the visit that just ended (or nil, only when it was long enough to keep)
function V.Step(cur, name, now)
    if type(cur) == "table" and cur.name == name and now - (cur.seen or 0) <= V.VISIT_GRACE then
        cur.seen = now
        return cur, nil
    end
    return { name = name, start = now, seen = now, kills = {} }, V.Close(cur)
end

-- Pure: a visit as a finished run, or nil if it was too short.
function V.Close(cur)
    if type(cur) ~= "table" or not cur.start then return nil end
    local secs = (cur.seen or cur.start) - cur.start
    if secs < V.MIN_RUN then return nil end
    return { name = cur.name, secs = secs, kills = #(cur.kills or {}), at = cur.seen }
end

-- Pure: a boss beaten in a visit (once each; the list is capped).
function V.Beat(cur, bossName)
    if type(cur) ~= "table" or type(bossName) ~= "string" or bossName == "" then return false end
    cur.kills = cur.kills or {}
    for _, k in ipairs(cur.kills) do if k == bossName then return false end end
    if #cur.kills >= V.MAX_KILLS then return false end
    cur.kills[#cur.kills + 1] = bossName
    return true
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------
local function keep(run)
    if run then store().last[plain(run.name)] = { secs = run.secs, kills = run.kills, at = run.at } end
end

-- Called when the game says where you are (and by the events below): inside a dungeon starts or goes on
-- with a visit; outside ends it. name: the dungeon you're inside, or nil.
function V.Seen(name, now)
    local s = store()
    now = now or time()
    if name then
        local cur, ended = V.Step(s.cur, name, now)
        keep(ended)
        s.cur = cur
    elseif s.cur then
        s.cur.seen = math.min(now, (s.cur.seen or now) + V.VISIT_GRACE)
        keep(V.Close(s.cur))
        s.cur = nil
    end
end

-- The lines Dungeons.lua adds under its own on entering: the last run's, and this visit's kills so far.
-- Read before the visit is stepped, so "last run" is the run before this one.
function V.Lines(name, total, now)
    local s = store()
    now = now or time()
    local out = {}
    local cont = s.cur and s.cur.name == name and now - (s.cur.seen or 0) <= V.VISIT_GRACE
    local line = cont and V.KillLine(s.cur.kills, total) or nil
    local last = V.LastLine(s.last[plain(name)], now)
    if last then out[#out + 1] = last end
    if line then out[#out + 1] = line end
    return out
end

-- For Flow Dungeon Quests (DungeonWindow.lua, DW.VisitText): what's known of a dungeon by its name.
-- -> the bosses beaten this visit, in order (nil unless this visit is to that dungeon), and the last run
-- kept there { secs, kills, at } (nil with none). Names are compared plain ("The Deadmines", "Deadmines").
-- (The visit ends when you're seen outside, V.Seen: no clock here, a long fight with no loot is still this visit.)
function V.For(name)
    local s = store()
    local key = plain(name)
    if key == "" then return nil, nil end
    local cur = s.cur
    local kills
    if type(cur) == "table" and plain(cur.name) == key then kills = cur.kills or {} end
    return kills, s.last[key]
end

-- How many bosses this visit has beaten so far (0 with no visit): a window showing them redraws when it moves.
function V.Beaten()
    local cur = ns.db and ns.db.dungeonVisits and ns.db.dungeonVisits.cur
    return type(cur) == "table" and #(cur.kills or {}) or 0
end

local function here()
    local DM = ns.dungeonMap
    return DM and DM.Inside and DM.Inside() or nil
end

-- (The lines are read at the entry check, four seconds after arriving; step the visit just after it.)
function V.OnEnter()
    local name = here()
    local ok, err = pcall(V.Seen, name)
    if not ok then ns:Log("dungeon", "visit: " .. tostring(err)) end
end

function V.OnEncounterEnd(encName, success)
    if not (success == 1 or success == true) then return end
    local name = here()
    local s = store()
    if not name then return end
    V.Seen(name)
    if V.Beat(s.cur, tostring(encName or "")) then
        ns:Log("dungeon", string.format("visit: %s beaten, number %d this visit to %s", tostring(encName), #s.cur.kills, tostring(name)))
    end
end

ns:On("PLAYER_ENTERING_WORLD", function() if C_Timer then C_Timer.After(6, V.OnEnter) else V.OnEnter() end end)
ns:On("ZONE_CHANGED_NEW_AREA", function() if C_Timer then C_Timer.After(6, V.OnEnter) end end)
ns:On("LOOT_OPENED", function() if here() then pcall(V.Seen, here()) end end)
-- (The event may not exist on this client; ns:On on an unknown event is guarded.)
ns:On("ENCOUNTER_END", function(_, encName, _, _, success) pcall(V.OnEncounterEnd, encName, success) end)

function V.Diag()
    local s = store()
    local n = 0
    for _ in pairs(s.last) do n = n + 1 end
    local out = { string.format("  dungeon visits (DungeonVisit.lua): last run kept for %d dungeon(s)", n) }
    if s.cur then
        out[#out + 1] = string.format("  this visit: %s, %d boss(es), %s so far", tostring(s.cur.name), #(s.cur.kills or {}),
            V.TimeText((s.cur.seen or 0) - (s.cur.start or 0)))
    end
    return out
end
