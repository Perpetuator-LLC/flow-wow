-------------------------------------------------------------------------------
-- Flow - Nav/DungeonMoments.lua (26.53.81)
-- When anything about the dungeon you're in is worked out: at a few moments, and never between them.
--
-- "It is more important to just make it so that it stops doing all the computes and recalculations while the user's
-- running the dungeon ... we just need it to recalculate, like maybe after each boss fight. Get very selective."
--
-- Until now each part had its own times: the Flow Tracker read your quest log and the boss list every two seconds, the
-- reminder and the panel after each quest-log event (the game sends several a kill). Now there is one list of moments:
--   came    you came in, or reloaded in there       wing    you went into another wing
--   boss    a boss was beaten                       quest   a line of a quest of yours here was finished (or undone), or a
--   out     you left                                        quest was taken, finished or handed in
--   drops   (three at most after one of those) names of drops the game hadn't sent yet have arrived
-- Each waits for the end of a fight. What was worked out (MO.Facts) stays as it is until the next one, and everything
-- that speaks of the dungeon draws from it: the arrow's panel, the Flow Tracker's group, Flow Dungeon Reminder.
--
-- A part that has something to do at such a moment registers it; no ticker, no event of its own:
--   ns:Register("dungeonMoment", key, { order = n, at = fn(whys, name), count = fn(name) })
--     whys: { came = true, ... }; name: the dungeon's, nil once you're out
--     count: only a number of yours went up (3 of 10): write it, work nothing out
--
-- The quest log's events only set a mark. Out of a fight, once they've been still for a second, the lines of your quests in
-- here are looked at (a handful of numbers, not the whole log): that tells a number that went up from a line that's done.
-------------------------------------------------------------------------------

local _, ns = ...
local MO = {}
ns.dungeonMoments = MO

MO.SETTLE = 1        -- seconds after an event before it's looked at (a burst is one look)
MO.AFTER_FIGHT = 2   -- after a fight: a boss's loot has had a moment
MO.WING_SECS = 20    -- how long to wait for the game to name the area you came in at (it tells the wing)
MO.DROP_SECS, MO.DROP_TRIES = 3, 3
MO.WORDS = { came = "you came in", boss = "a boss beaten", quest = "a quest's line done, or a quest taken or given in",
    wing = "another wing", out = "you left", drops = "names of drops arrived" }
MO.ORDER = { "came", "wing", "boss", "quest", "drops", "out" }

MO.here = nil    -- the dungeon the last moment was in
MO.wing = nil
MO.snap = nil    -- what was worked out at it: MO.Facts
MO.n = 0         -- counts the moments, and MO.counts the numbers that only went up: what's drawn goes by both
MO.counts = 0
MO.quests = 0    -- how often it was a quest: an answer worked out before says so (InsideView.lua)
MO.live = nil    -- (self-tests: nothing is kept, each question is worked out on the spot, as their logs change at once)
MO.runs = {}     -- [why] = how often this session
MO.worked = 0    -- how often it was all worked out

local due = {}               -- moments that wait
local place, look, taken     -- where you are, your quests' lines, or which quests you have may have changed
local redraw                 -- the reminder was put away for a fight
local tries = 0

-------------------------------------------------------------------------------
-- What's known
-------------------------------------------------------------------------------

-- Pure: which quests you have, in a number.
function MO.Ids(ids)
    local n, sum = 0, 0
    for id in pairs(ids or {}) do n, sum = n + 1, sum + (tonumber(id) or 0) end
    return sum * 100 + n
end

-- Pure: the bosses beaten of a list, and the last one's name. bosses: the wing's; dead(b) -> beaten; last: the creature beaten last, or a name.
-- -> how many, name or nil
function MO.Beaten(bosses, dead, last, plain)
    local n, name = 0, nil
    for _, b in ipairs(bosses or {}) do
        if dead(b) then
            n = n + 1
            for _, npc in ipairs(b.boss and b.boss.npcs or {}) do if npc == last then name = b.name end end
            if type(last) == "string" and plain(b.name) == plain(last) then name = b.name end
        end
    end
    if not name and type(last) == "string" then name = last end
    return n, name
end

-- All of it, worked out: your log read for the wing you're in, what's left, the bosses.
-- -> { name, wing, visit, log, mine = your quests here, left (DungeonLeft.lua), was = { [quest] = its lines as the game has them }, ids,
--      built, ahead, all, beaten, last, killed, killedNames }
local function work(name, anew)
    local DL, DT = ns.dungeonLeft, ns.dungeonTracker
    local ok, raw = pcall(ns.quests.Log)
    if not ok or type(raw) ~= "table" then
        if not ok then ns:Log("dungeon", "quest log: " .. tostring(raw)) end
        raw = {}
    end
    local visit = DL.VisitFor(name)
    local f = { name = name, visit = visit, wing = visit and visit.wing, mine = {}, was = {}, ids = MO.Ids(ns.quests:LogIds()) }
    f.log = DL.Log(name, raw, f.wing)
    for i, q in ipairs(f.log) do
        if DT.Belongs(q, name, ns.dungeons.DoneIn) then
            f.mine[#f.mine + 1] = q
            local lines = {}
            for j, o in ipairs(raw[i] and raw[i].objectives or {}) do lines[j] = { text = o.text, finished = o.finished and true or false } end
            if q.id then f.was[q.id] = lines end
        end
    end
    f.left = DL.Left(f.mine, name, function() return name end)
    local n
    f.killed, f.killedNames, n = DT.KillsNow(name)
    f.built = DT.Built(name, n, anew)
    local list = DT.OfWing(f.built, f.wing)
    f.ahead, f.all = DT.Ahead(list, f.killed, f.killedNames)
    f.beaten, f.last = MO.Beaten(list and list.bosses, function(b) return DT.Beaten(b, f.killed, f.killedNames) end,
        visit and (visit.lastName or visit.last), DT.Plain)
    return f
end
local worked = ns.perf.Wrap("dungeon: worked out at a moment", work)

local anew = true   -- the boss list is read again at the next working out
-- What's known of a dungeon you're in: as of the last moment, worked out when the first part asks at one. nil: there was no
-- moment yet (you just came in; a reload in a fight).
function MO.Facts(name)
    if not name then return nil end
    if MO.live then return work(name) end
    local f = MO.snap
    if f and f.name == name then return f end
    if MO.here ~= name or ns.InFight() then return nil end
    MO.worked = MO.worked + 1
    f = worked(name, anew)
    MO.snap, anew = f, false
    return f
end

-------------------------------------------------------------------------------
-- The moments
-------------------------------------------------------------------------------

local function failed(who, err)
    ns:Log("dungeon", "at a moment, " .. who .. ": " .. tostring(err))
    if ns.problems then ns.problems.Note("error", "DungeonMoments.lua", tostring(err)) end
end
local order
local function each(which, ...)
    if not order then
        order = {}
        for key, def in ns:Each("dungeonMoment") do order[#order + 1] = { key = key, def = def } end
        table.sort(order, function(a, b)
            local x, y = a.def.order or 50, b.def.order or 50
            if x ~= y then return x < y end
            return a.key < b.key
        end)
    end
    for _, e in ipairs(order) do
        if e.def[which] then
            local ok, err = pcall(e.def[which], ...)
            if not ok then failed(e.key, err) end
        end
    end
end
function MO.Forget() order = nil end   -- (a test that registers one)

-- One look for everything that happened, secs from now; a sooner one stands.
local at, turn = nil, 0
local function ask(secs)
    local t = GetTime() + secs
    if at and at <= t and at >= GetTime() - 1 then return end
    at, turn = t, turn + 1
    local mine = turn
    ns.perf.Later(secs, function()
        if mine ~= turn then return end
        at = nil
        if not MO.live then MO.Settle() end   -- (a self-test is on: its place isn't yours. TestAside asks again.)
    end)
end
MO.Ask = ask

-- Something happened. why: one of MO.WORDS; secs: when to look (MO.SETTLE). In a fight it waits for the end.
function MO.Tell(why, secs)
    due[why] = true
    if not ns.InFight() then ask(secs or MO.SETTLE) end
end

-- Where you are now, against the last moment: sets came, wing or out. -> false: can't be told yet (asked again)
local waitFrom
local function whereNow()
    local DL, D = ns.dungeonLeft, ns.dungeons
    local name, key = DL.Inside()
    if not name then
        waitFrom = nil
        -- (Not marked as out: you left it by a reload or a logout, or you're a ghost and it's asked again when you're back.)
        local v = DL.cur or DL.Store().visits[1]
        if MO.here or (v and not v.out) then due.out = true end
        MO.here, MO.wing = nil, nil
        return true
    end
    if D.Indexing() then ask(3) return false end
    local wings = key and D.WingNames(key)
    local wing = wings and ns.dungeonWings.Now() or nil
    if wings and not wing then
        if MO.here == name or DL.VisitFor(name) then wing = MO.wing   -- (an area of it Flow doesn't know: the wing you're in is the same)
        else
            waitFrom = waitFrom or GetTime()
            if GetTime() - waitFrom < MO.WING_SECS then ask(3) return false end
        end
    end
    waitFrom = nil
    if MO.here ~= name then due.came = true
    elseif wing ~= MO.wing then due.wing = true end
    MO.here, MO.wing, MO.key = name, wing, key
    return true
end
MO.Where = whereNow

-- Pure-ish: your quests' lines against what they were. now(id) -> the game's lines of a quest { { text, finished } }.
-- A number that only went up is written into the facts. -> "quest" (a line done or undone), "count", or nil
function MO.Compare(f, now)
    local moved
    for _, q in ipairs(f.mine) do
        local was, is = f.was[q.id], q.id and now(q.id) or nil
        if was and is then
            if #was ~= #is then return "quest" end
            for i, o in ipairs(is) do
                if (o.finished and true or false) ~= was[i].finished then return "quest" end
                if o.text ~= was[i].text then
                    was[i].text = o.text
                    moved = true
                    if q.objectives[i] then
                        q.objectives[i].text = o.text
                        for _, l in ipairs(f.left) do if l.quest == q.id and l.i == i then l.text = ns.dungeonLeft.Words(q.objectives[i]) end end
                    end
                end
            end
        end
    end
    return moved and "count" or nil
end

local running
local function run(name)
    running = true
    local whys = due
    due = {}
    local said = {}
    for _, w in ipairs(MO.ORDER) do if whys[w] then said[#said + 1] = MO.WORDS[w]; MO.runs[w] = (MO.runs[w] or 0) + 1 end end
    MO.n, MO.why, MO.at = MO.n + 1, table.concat(said, ", "), time()
    if whys.came or whys.boss or whys.drops or taken then anew = true end
    if not whys.drops or whys.came or whys.boss then tries = 0 end
    taken = nil
    MO.snap = nil
    each("at", whys, name)
    running = nil
    local f = MO.snap
    if f and f.built and (f.built.loading or 0) > 0 and tries < MO.DROP_TRIES then
        tries = tries + 1
        MO.Tell("drops", MO.DROP_SECS)
    end
end

-- Everything that waits, out of a fight. (In one: PLAYER_REGEN_ENABLED asks again.)
function MO.Settle()
    if ns.InFight() then return end
    if place then
        if not whereNow() then return end
        place = nil
    end
    if not MO.here then look, taken = nil, nil end
    if look then
        look = nil
        local f = MO.snap
        if not f or f.ids ~= MO.Ids(ns.quests:LogIds()) then taken = true end
        local what = taken and "quest" or MO.Compare(f, ns.quests.Objectives)
        if what == "quest" then
            due.quest = true
            MO.quests = MO.quests + 1
        elseif what == "count" and not next(due) then
            MO.counts = MO.counts + 1
            each("count", MO.here)
        end
    end
    if next(due) then redraw = nil; run(MO.here)
    elseif redraw then
        redraw = nil
        local ok, err = pcall(ns.dungeonLeft.Settle)
        if not ok then failed("the reminder", err) end
    end
end

-- You may be leaving this very moment: what was only marked is looked at now, out of a fight.
function MO.Now()
    if (look or taken) and MO.here and not running and not ns.InFight() then MO.Settle() end
end

-- The reminder was put away for a fight: back when it's over.
function MO.Redraw() redraw = true end

-------------------------------------------------------------------------------
-- What the game says (MO.Heard: by name, so a self-test can play a dungeon)
-------------------------------------------------------------------------------
local H = {}
MO.Heard = H
function H.Moved(secs)
    place = true
    if not ns.InFight() then ask(secs) end
end
-- Only a mark: a kill sends several of these.
function H.Log()
    if look or not MO.here then return end
    look = true
    if not ns.InFight() then ask(MO.SETTLE) end
end
function H.Quest()
    if not MO.here then return end
    look, taken = true, true
    if not ns.InFight() then ask(MO.SETTLE) end
end
function H.FightOver()
    if place or look or redraw or next(due) then ask(MO.AFTER_FIGHT) end
end
ns:On("PLAYER_ENTERING_WORLD", function()
    MO.here, MO.wing, waitFrom = nil, nil, nil   -- (told as coming in again: it may be another copy of the same dungeon)
    H.Moved(5)
end)
for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_UNGHOST" }) do ns:On(ev, function() H.Moved(1.5) end) end
-- (Another area of the open world is nothing to it. In here it's asked only whether it's another wing.)
for _, ev in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }) do ns:On(ev, function() if MO.here then H.Moved(1.5) end end) end
ns:On("QUEST_LOG_UPDATE", H.Log)
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do ns:On(ev, H.Quest) end
ns:On("PLAYER_REGEN_ENABLED", H.FightOver)

-- (Self-tests: nothing kept, nothing waiting; what waits of yours is there again after.)
ns:Register("testAside", "dungeon moments", {
    of = function() return MO end,
    none = { "here", "wing", "snap" },
    keep = { "live", "n", "counts", "quests", "runs", "worked", "why", "at", "key" },
    start = function() MO.live = true end,
})
-- (Self-tests: a list of its own while fn runs. -> what's put back is yours.)
function MO.Own(fn)
    local was = { due, place, look, taken, redraw, tries, at, turn, anew, order, waitFrom }
    due, place, look, taken, redraw, tries, at, anew, order, waitFrom = {}, nil, nil, nil, nil, 0, nil, true, nil, nil
    local ok, err = pcall(fn)
    due, place, look, taken, redraw, tries, at, anew, order, waitFrom = was[1], was[2], was[3], was[4], was[5], was[6], was[7], was[9], was[10], was[11]
    turn = turn + 1   -- (a look the test asked for doesn't come after it)
    if at then at = nil; ask(MO.SETTLE) end
    if not ok then error(err, 0) end
end

-- For the diagnostics (DungeonLeft.lua's lines).
function MO.Lines()
    local bits = {}
    for _, w in ipairs(MO.ORDER) do if MO.runs[w] then bits[#bits + 1] = string.format("%s %dx", MO.WORDS[w], MO.runs[w]) end end
    return { string.format("When the dungeon is worked out (DungeonMoments.lua): %s; all worked out %d time(s), only a number moved %d time(s)%s",
        #bits > 0 and table.concat(bits, "; ") or "no moment yet this session", MO.worked, MO.counts,
        MO.at and string.format("; last at %s: %s", date("%H:%M:%S", MO.at), MO.why) or "") }
end
