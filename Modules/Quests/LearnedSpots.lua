-- Where quest objectives were done, learned as you play.
--
-- "Fix all of these no known spot issues" (0.35.205). Some quests have no
-- place in the quest data (the ones new to WoW: Forever, like Stalk With The
-- Earthmother) and no marker of the game's, so Flow could only list them
-- with "no known spot". Nothing on this computer knows where they are until
-- somebody does them, so Flow remembers:
--
--   * an objective Flow couldn't place moves on (0/1 -> 1/1, 2/8 -> 3/8):
--     where you stood is kept for that objective;
--   * a quest is handed in: where you stood is kept for its turn-in.
--
-- The next time that quest is in a log (another character of yours, or the
-- rest of an objective with several counts) the step goes there, marked as
-- learned. Kept for the whole account (not per character); only quest IDs
-- and map spots, nothing about you. /flow spots lists them, and they're in
-- the export for tools\route-check.ps1.
--
--   ns.learnedSpots.Points(questID, index | "done") -> { { map, x, y } } or nil
--   ns.learnedSpots.Note(questID, index | "done", map, x, y) -> added?

local _, ns = ...
local LS = {}
ns.learnedSpots = LS

LS.MAX = 6        -- spots kept per objective
LS.APART = 0.02   -- two spots closer than this (map share) are one

ns:OnLoad(function(saved) saved.learnedSpots = saved.learnedSpots or {} end)

-- Pure: adds a spot to a list unless one is already there. -> added?
function LS.Add(list, map, x, y, max, apart)
    if not (map and x and y) then return false end
    apart = apart or LS.APART
    for _, p in ipairs(list) do
        if p.map == map and math.abs(p.x - x) < apart and math.abs(p.y - y) < apart then return false end
    end
    if #list >= (max or LS.MAX) then return false end
    list[#list + 1] = { map = map, x = x, y = y }
    return true
end

function LS.Note(questID, index, map, x, y)
    if not (questID and index and ns.db and ns.db.learnedSpots) then return false end
    local q = ns.db.learnedSpots[questID] or {}
    ns.db.learnedSpots[questID] = q
    q[index] = q[index] or {}
    return LS.Add(q[index], map, x, y)
end

function LS.Points(questID, index)
    local q = ns.db and ns.db.learnedSpots and ns.db.learnedSpots[questID]
    local list = q and q[index]
    -- (None of your own: what players shared, that came with Flow. Facts.lua)
    if (not list or #list == 0) and ns.facts and ns.facts.SharedSpots then return ns.facts.SharedSpots(questID, index) end
    if not list or #list == 0 then return nil end
    local out = {}
    for _, p in ipairs(list) do out[#out + 1] = { map = p.map, x = p.x, y = p.y } end
    return out
end

-- Pure: which objectives moved on. before, now: { [index] = count done }.
function LS.Moved(before, now)
    local out = {}
    for i, n in pairs(now or {}) do
        if before and before[i] ~= nil and n > before[i] then out[#out + 1] = i end
    end
    table.sort(out)
    return out
end

-- Is this step one Flow couldn't place? (Only those are learned: a quest
-- the data places is already right.)
local function unplaced(key)
    for _, g in ipairs(ns.nav and ns.nav.blockedGoals or {}) do
        if g.key == key then return true end
    end
    return false
end

local seen = {}   -- [questID] = { [index] = count done }
local function look()
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetQuestObjectives) then return end
    local here
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id then
            local now = {}
            for j, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
                local n = ns.api.Safe(o.numFulfilled)
                now[j] = type(n) == "number" and n or (o.finished and 1 or 0)
            end
            for _, j in ipairs(LS.Moved(seen[id], now)) do
                -- (Also once it has a learned spot: more spots for the same thing.)
                if unplaced(id .. ":" .. j) or LS.Points(id, j) then
                    here = here or (ns.nav and ns.nav:PlayerPos())
                    if here and LS.Note(id, j, here.map, here.x, here.y) then
                        ns:Log("spots", string.format("learned: quest %d objective %d at map %d %.1f, %.1f", id, j, here.map, here.x * 100, here.y * 100))
                        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("learned a quest spot") end
                    end
                end
            end
            seen[id] = now
        end
    end
end
ns:On("QUEST_LOG_UPDATE", function() pcall(look) end)

-- Handed in: where its turn-in is.
ns:On("QUEST_TURNED_IN", function(questID)
    local id = ns.api.Safe(questID)
    local here = ns.nav and ns.nav:PlayerPos()
    if type(id) == "number" and here and LS.Note(id, "done", here.map, here.x, here.y) then
        ns:Log("spots", string.format("learned: quest %d is handed in at map %d %.1f, %.1f", id, here.map, here.x * 100, here.y * 100))
    end
end)

-- A quest that moves you the moment you take it (0.35.734). Test of Faith
-- lifts you onto a mountain top in Thousand Needles, to leap from the planks;
-- Questie has no place for the leap and the quest log's line for it is blank,
-- so Flow sent you to the next quest while you stood in the middle of this
-- one ("I'm on this quest, it teleported me up here, and Flow says go
-- somewhere else"). Now: a quest taken, and within seconds you're somewhere
-- else, faster than any mount and not on a flight or casting (a hearthstone):
-- the quest brought you, so its objectives Flow can't place are done here.
-- Kept for this session only (a wrong guess mustn't be learned for good);
-- the objective done here is then learned the usual way, above.
LS.BROUGHT_SECS = 15    -- seconds after taking the quest
LS.BROUGHT_YARDS = 150  -- at least this far
LS.BROUGHT_SPEED = 40   -- yards a second: faster than any mount (the fastest ride is about 14)
LS.brought = {}         -- [questID] = { map, x, y, cont, wx, wy }
-- Pure: was the player moved by something other than walking or riding?
-- before, now: positions { cont, wx, wy }; dt: seconds between them.
function LS.Teleported(before, now, dt, travelling)
    if travelling or not (before and now and dt) or dt > LS.BROUGHT_SECS then return false end
    if before.cont ~= now.cont then return true end
    if not (before.wx and now.wx) then return false end
    local d = math.sqrt((now.wx - before.wx) ^ 2 + (now.wy - before.wy) ^ 2)
    return d >= LS.BROUGHT_YARDS and d / math.max(dt, 0.5) >= LS.BROUGHT_SPEED
end
-- The spots of a quest that brought you, as Points gives them (or nil).
function LS.BroughtPoints(questID)
    local p = LS.brought[questID]
    if not p then return nil end
    return { { map = p.map, x = p.x, y = p.y } }
end
function LS.Busy()
    if UnitOnTaxi and UnitOnTaxi("player") then return true end
    local cast = UnitCastingInfo and ns.api.Safe(UnitCastingInfo("player"))
    local chan = UnitChannelInfo and ns.api.Safe(UnitChannelInfo("player"))
    return cast ~= nil or chan ~= nil
end
-- Watches the seconds after a quest is taken.
function LS.Watch(questID)
    if not (questID and C_Timer and C_Timer.NewTicker and ns.nav and ns.nav.PlayerPos) then return end
    local last, t0, busy = ns.nav:PlayerPos(), GetTime(), false
    if not last then return end
    local ticker
    ticker = ns.perf.NewTicker(0.5, function()
        local ok = pcall(function()
            busy = busy or LS.Busy()
            local now = ns.nav:PlayerPos()
            local dt = GetTime() - t0
            if dt > LS.BROUGHT_SECS then ticker:Cancel() return end
            if now and LS.Teleported(last, now, 0.5, busy) then
                LS.brought[questID] = { map = now.map, x = now.x, y = now.y, cont = now.cont, wx = now.wx, wy = now.wy }
                ns:Log("spots", string.format("quest %d brought you to map %d %.1f, %.1f: its unplaced objectives are here", questID, now.map, now.x * 100, now.y * 100))
                if ns.nav.RequestCollect then ns.nav.RequestCollect("a quest brought you somewhere") end
                ticker:Cancel()
                return
            end
            last = now or last
        end)
        if not ok then ticker:Cancel() end
    end)
end
ns:On("QUEST_ACCEPTED", function(a, b)
    -- (Older clients send the log index first and the quest's ID second.)
    local id = ns.api.Safe(b) or ns.api.Safe(a)
    if type(id) == "number" then pcall(LS.Watch, id) end
end)

function LS.Lines()
    local out, n = {}, 0
    for id, q in pairs(ns.db.learnedSpots or {}) do
        for index, list in pairs(q) do
            for _, p in ipairs(list) do
                n = n + 1
                if n <= 40 then
                    out[#out + 1] = string.format("quest %s %s: map %s %.1f, %.1f", tostring(id),
                        index == "done" and "turn-in" or ("objective " .. tostring(index)), tostring(p.map), p.x * 100, p.y * 100)
                end
            end
        end
    end
    table.sort(out)
    for id, p in pairs(LS.brought) do
        out[#out + 1] = string.format("quest %s brought you to map %s %.1f, %.1f (this session)", tostring(id), tostring(p.map), p.x * 100, p.y * 100)
    end
    table.insert(out, 1, string.format("Flow has learned %d quest spot(s) from where you did them", n))
    return out
end
ns.commands.spots = function()
    for i, l in ipairs(LS.Lines()) do if i == 1 then ns:Print(l) else print("  " .. l) end end
end
ns:Register("help", "spots", { order = 59, title = "Learned quest spots", lines = {
    "A quest Flow can't place (\"no known spot\") is learned where you do it: the next time, the step goes there.",
    "/flow spots: the list.",
} })
