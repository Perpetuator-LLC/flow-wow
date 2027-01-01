-------------------------------------------------------------------------------
-- Flow - Nav/RouteReady.lua (26.53.236)
-- After a login or a /reload: has Flow read what the route is made of?
--
-- Your quest log, the quests you've done, and who gives which quest (Questie's data) come in one after the other in the first
-- seconds, and each gathering of steps knows what was there when it began. A route made from half of it leads with whatever
-- happened to be in. So until the first three are in, no route is made (RR.Half): the arrow says what it waits for
-- (FirstWay.lua), for RR.MOST seconds at most. Then a route is made of what there is.
-- A dungeon run waits longer than that, by itself: its steps are there once its quests have been worked out from all three
-- (RR.RunsRead), however long that takes. The rest of the route goes on meanwhile.
--
-- What led in the first RR.WATCH seconds, and what had been read by then, is in the diagnostics ("--- first 30 seconds").
-------------------------------------------------------------------------------

local _, ns = ...
local RR = { MOST = 10, PICKUPS = 6, LOOK = 0.5, SLOW = 5, WATCH = 30 }
ns.routeReady = RR
RR.notes, RR.answers = {}, {}

-- world: GetTime() as the world was there (nil: no load to speak of, as in a self-test); readAt: when all three were in;
-- over: nothing is waited for any more. sawLog: the game has told of your quest log since.

-- Pure: what's still to be read, in the order it's asked, or nil.
--   o: { since, data = the quest data answers (or there is none), total = quests the game says are in your log (nil: it doesn't say),
--   held = how many Flow has, sawLog, done = it knows some quest you've done, level, pickups = the quests to pick up were looked through }
function RR.Missing(o)
    local late = (o.since or 0) > RR.MOST
    if not o.data then return "quests" end
    if late then return not o.sawLog and (o.total or 0) == 0 and (o.held or 0) == 0 and "log" or nil end
    if (o.total or 0) > (o.held or 0) or not o.sawLog and (o.total or 0) == 0 then return "log" end
    if not o.done and (o.level or 1) > 5 then return "done" end
    return nil
end
-- How many quests the game says are in your log; nil: it doesn't say. (26.53.242: the self-tests say a number of their own.)
function RR.Total()
    local C = C_QuestLog
    if not (C and C.GetNumQuestLogEntries) then return nil end
    local ok, _, n = pcall(C.GetNumQuestLogEntries)
    n = ok and ns.api.Safe(n) or nil
    return type(n) == "number" and n or nil
end
-- Has the game told of your quest log? (A count of none at first is one it hasn't read.)
function RR.LogIn() return RR.sawLog == true or (RR.Total() or 0) > 0 end
local function facts()
    local Q, held = ns.quests, 0
    for _ in pairs(Q:LogIds()) do held = held + 1 end
    return { since = GetTime() - RR.world, data = Q:Source() ~= nil or not ns.firstWay.QuestieInstalled(), total = RR.Total(), held = held,
             sawLog = RR.sawLog, done = next(Q:CompletedIds()) ~= nil, level = UnitLevel("player") }
end

local function note(text) if RR.world and #RR.notes < 60 then RR.notes[#RR.notes + 1] = { at = GetTime() - RR.world, text = text } end end
RR.WORDS = { quests = "the quest data", log = "your quest log", done = "the quests you've done" }

-- Looks again. -> what's still to be read, or nil
function RR.Look()
    if not RR.world or RR.readAt then return nil end
    local missing = RR.Missing(facts())
    if missing ~= RR.missing then
        if RR.missing then note("read: " .. RR.WORDS[RR.missing]) end
        RR.missing = missing
    end
    if missing then return missing end
    RR.readAt = GetTime()
    note("your quest log, the quests you've done and the quest data are in")
    -- (Worked out from less than that, the dungeons' quests don't count, nor do the steps.)
    ns.dungeons.dirty = true
    ns.nav.RequestCollect("your quests are read")
    return nil
end

-- Is it too early to gather steps or work out the dungeons' quests? (26.53.244: both began with half of it read and had to be done
-- again: the first step came 15 s after a /reload, with your log read at 3.5.) Never for more than RR.MOST seconds.
function RR.TooEarly()
    if not RR.world or RR.readAt or GetTime() - RR.world > RR.MOST then return false end
    return RR.Look() ~= nil
end

local function over(why)
    RR.over = true
    note("a route may be made: " .. why)
end
-- Is no route made yet, for lack of what it's made of? -> what's missing, or nil
function RR.Half()
    if not RR.world or RR.over then return nil end
    if GetTime() - RR.world > RR.MOST then over("it has waited " .. RR.MOST .. " s") return nil end
    local missing = RR.Look()
    if missing then return missing end
    -- (The steps gathered before that are still the half of it; and the quests to pick up are looked through over some frames.)
    local N = ns.nav
    if (N.gatherBegan or 0) < RR.readAt then return "steps" end
    if N.pickupsFrom == nil and GetTime() - RR.world < RR.PICKUPS then return "steps" end
    over("its steps are gathered")
    return nil
end

-- Were the dungeon runs on your route worked out from all of it? Until then the run has no step (Dungeons.lua).
function RR.RunsRead()
    if not RR.world or RR.runsOver then return true end
    if #ns.dungeons:PreparedKeys() == 0 then return true end
    RR.Look()
    if not RR.readAt then return false end
    local from = ns.dungeons:RunsFrom()
    if not from or from < RR.readAt then return false end
    RR.runsOver = true
    note("your dungeon run's quests are worked out")
    return true
end

-- Every half second till it's all in: nothing else may ask for a while (you stand still, in a town, with the map closed).
local function watch()
    if not RR.world then return end
    RR.Half()
    local runs = RR.RunsRead()
    if runs and not RR.toldRuns then
        RR.toldRuns = true
        if #ns.dungeons:PreparedKeys() > 0 then ns.nav.RequestCollect("dungeon list ready") end
    end
    if RR.readAt and runs then return end
    ns.perf.Later(GetTime() - RR.world > RR.WATCH and RR.SLOW or RR.LOOK, watch)
end

-------------------------------------------------------------------------------
-- The sources of steps
-------------------------------------------------------------------------------

-- One source's answer in this gathering (Nav.lua, N.AddFound).
function RR.Answer(key, ok, what)
    local a = RR.answers[key]
    if ok then
        local n = type(what) == "table" and #what or 0
        if RR.world and GetTime() - RR.world < RR.WATCH and (not a or a.failed or a.n ~= n) then note(string.format("%s: %d step%s", key, n, n == 1 and "" or "s")) end
        RR.answers[key] = { n = n }
        return
    end
    if not (a and a.failed) then
        note(key .. " failed")
        ns:Log("nav", "a source of steps failed: " .. key .. ": " .. tostring(what))
        ns.problems.Note("route", "steps: " .. key, tostring(what))
    end
    RR.answers[key] = { failed = true }
end
-- A source whose last answer was an error, or nil.
function RR.Failed()
    for key, a in pairs(RR.answers) do if a.failed then return key end end
    return nil
end

-------------------------------------------------------------------------------
-- What you see meanwhile, and the record
-------------------------------------------------------------------------------

-- In place of "Nothing on your route" in the Flow Tracker and on the map; nil: it's read.
RR.GETTING = "Getting your route ready..."
function RR.EmptyText() return (RR.Half() or ns.firstWay.Waiting()) and RR.GETTING or nil end

-- The route's first step changed (Nav.lua, N.NoteFirst).
function RR.NoteFirst(goal, steps)
    if not RR.world or GetTime() - RR.world > RR.WATCH then return end
    local runs = #ns.dungeons:PreparedKeys() > 0 and (RR.RunsRead() and ", your dungeon run's quests too" or ", not your dungeon run's quests yet") or ""
    note(string.format("FIRST STEP: %s (of %d)%s%s", tostring(goal.text or goal.key), steps or 0,
        RR.readAt and ", with everything read" or ", without " .. tostring(RR.WORDS[RR.missing] or "everything read"), runs))
end
function RR.Lines()
    local out = { "Flow: the first " .. RR.WATCH .. " seconds after this load: what was read, each source's steps, and what led the route" }
    for _, n in ipairs(RR.notes) do out[#out + 1] = string.format("  %5.1f s  %s", n.at, n.text) end
    if #RR.notes == 0 then out[#out + 1] = "  nothing noted" end
    if not RR.runsOver and RR.world and #ns.dungeons:PreparedKeys() > 0 then out[#out + 1] = "  your dungeon run's quests aren't worked out yet, so its entrance waits" end
    local failed = RR.Failed()
    if failed then out[#out + 1] = "  a source of steps that fails now: " .. failed end
    for _, l in ipairs(ns.dungeonFirst.Lines()) do out[#out + 1] = l end
    return out
end

ns:On("QUEST_LOG_UPDATE", function() RR.sawLog = true end)
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if RR.world or not (isLogin or isReload) then return end
    RR.world = GetTime()
    ns.perf.Later(RR.LOOK, watch)
end)
ns:Register("testAside", "route ready", { of = function() return RR end, none = { "world", "readAt", "over", "missing", "sawLog", "runsOver", "toldRuns" }, empty = { "notes", "answers" } })
