-------------------------------------------------------------------------------
-- Flow - StartUp.lua
-- What Flow starts after a login or a /reload, one thing at a time, when the game has room for it.
--
-- "Once the CPU utilization goes down and the frames per second are up, we can load the next module. We don't want to
-- prevent loading ..."
--
-- Some forty jobs each had a timer of their own, 3 to 35 seconds after the world, and nobody asked how the game was
-- doing: two in one second made one long frame, in a fight as anywhere. Now they stand in one line:
--
--   ns.startUp.Queue(name, rank, fn, wait, o)
--     name   its own (asked for again while it waits: once, the newer)
--     rank   "see" (what you see: the tracker, chat), "route", "advice" (advice, prices), "rest" (statistics, tidying)
--     wait   seconds, for what must arrive first (the quest data, the server's answers). Not to keep out of others' way
--     o      { after = "route": not before that one. calm = true: never in a fight (it opens a window, changes gear).
--              windows = { "FlowTracker" }: you open one of these: it runs at once }
--   ns.perf.After(secs, fn[, rank])   as Flow loads, for two seconds or more, joins the same line by itself
--   ns.startUp.Need(name)             now: what you're doing needs it
--   ns.startUp.Waits(name)            not begun yet?
--
-- One starts at a time: the next by rank, once there's no fight and SU.FRAMES frames running were smooth. In a fight, or
-- when frames never get smooth, one starts anyway now and then, the one that took least last time: nothing is left out
-- for good. How a job runs is its own business (a long one goes through ns.perf.Spread): here it's only begun.
--
-- What needn't join: a timer that only waits for the game (a frame it builds late, a chat line's place) and does next to
-- nothing. To tell: "start up" in the diagnostics has what each took. Under 2 ms, it can stay a timer.
-- What works from the very first frame, in a fight too (the buttons), isn't here: FirstUp.lua.
-------------------------------------------------------------------------------

local _, ns = ...
local SU = { queue = {}, log = {}, ms = {}, taking = true, JOIN = 2, SMOOTH = 0.05, FRAMES = 5, FIGHT = 5, BUSY = 1, SMALL = 5, GUESS = 20, KEEP = 80,
    RANK = { see = 1, route = 2, advice = 3, rest = 4 } }
ns.startUp = SU

local clock = debugprofilestop
local seq, frame = 0, nil

-- Pure: which one begins now. list: { { name, rank, seq, at, after, calm }... }; o: { now, fight, smooth, since = seconds
-- since the last one began, cost(name) = ms it took last time }. -> its place in the list, or nil
function SU.Pick(list, o)
    local free = o.smooth and not o.fight
    if not free and o.since < (o.fight and SU.FIGHT or SU.BUSY) then return nil end
    local names, best, bestKey = {}, nil, nil
    for _, e in ipairs(list) do names[e.name] = true end
    for i, e in ipairs(list) do
        if e.at <= o.now and not (e.after and names[e.after]) and not (e.calm and o.fight) then
            local key = free and 0 or o.cost(e.name)
            if key < SU.SMALL then key = 0 end   -- (small is small: by rank)
            local b = best and list[best]
            if not b or key < bestKey or key == bestKey and (e.rank < b.rank or e.rank == b.rank and e.seq < b.seq) then best, bestKey = i, key end
        end
    end
    return best
end
function SU.Cost(name) return SU.ms[name] or SU.last and SU.last[name] or SU.GUESS end

local function run(i, why)
    local e = table.remove(SU.queue, i)
    local t0 = clock and clock()
    SU.running = e.name
    local ok, err = ns.problems.Call(ns.perf.Wrap("start: " .. e.name, e.fn))
    SU.running = nil
    local ms = t0 and clock() - t0 or 0
    SU.ms[e.name] = math.floor(ms * 10 + 0.5) / 10
    SU.log[#SU.log + 1] = string.format("  %6.1f s  %s: %.1f ms (%s)", GetTime() - (SU.world or GetTime()), e.name, ms, why)
    if #SU.log > SU.KEEP then table.remove(SU.log, 1) end
    if not ok then
        SU.log[#SU.log] = SU.log[#SU.log] .. ", an error: " .. tostring(err)
        ns.problems.Caught(err)
    end
end
local function place(name)
    for i, e in ipairs(SU.queue) do if e.name == name then return i end end
    return nil
end

local calm, since = 0, 0
-- One frame. dt: its length; fight. -> the name of what began, or nil
function SU.Frame(dt, fight)
    calm, since = dt <= SU.SMOOTH and calm + 1 or 0, since + dt
    local smooth = calm >= SU.FRAMES
    local i = SU.Pick(SU.queue, { now = GetTime(), fight = fight, smooth = smooth, since = since, cost = SU.Cost })
    if not i then return nil end
    local name = SU.queue[i].name
    calm, since = 0, 0
    run(i, fight and "in a fight" or smooth and "the game had room" or "the game never had room")
    return name
end
local function wake()
    if not SU.world or #SU.queue == 0 then return end
    if not frame then
        frame = CreateFrame("Frame")
        ns.perf.SetOnUpdate(frame, function(self, dt)
            SU.taking = nil
            if #SU.queue == 0 then self:Hide() return end
            SU.Frame(dt, ns.InFight())
        end)
    end
    frame:Show()
end

function SU.Queue(name, rank, fn, wait, o)
    local had = place(name)
    if had then table.remove(SU.queue, had) end
    seq = seq + 1
    SU.queue[#SU.queue + 1] = { name = name, rank = SU.RANK[rank] or SU.RANK.advice, seq = seq, at = GetTime() + (wait or 0), fn = fn,
        after = o and o.after, calm = o and o.calm, windows = o and o.windows }
    wake()
end
-- ns.perf.After's, as Flow loads: named by where it was set up.
function SU.Join(where, rank, fn, secs)
    local name, n = where, 1
    while place(name) do n = n + 1; name = where .. " (" .. n .. ")" end
    SU.Queue(name, rank, fn, secs)
end
function SU.Waits(name) return place(name) ~= nil end
-- -> did it have to run?
function SU.Need(name)
    local i = place(name)
    if not i then return false end
    run(i, "you needed it")
    return true
end
-- You opened a window (Windows.lua): what it shows is there. Not when a job of the line itself, or Flow loading, shows it.
function SU.Opened(window)
    if SU.taking or SU.running or not window then return end
    for i = #SU.queue, 1, -1 do
        local e = SU.queue[i]
        for _, w in ipairs(e and e.windows or {}) do if w == window then run(i, "you opened " .. window) break end end
    end
end

ns:OnLoad(function(saved)
    SU.last = type(saved.startUp) == "table" and saved.startUp or nil
    saved.startUp = SU.ms   -- (this load's: a job that's gone leaves with the next one)
end)
ns:On("PLAYER_ENTERING_WORLD", function()
    SU.world = SU.world or GetTime()
    calm = 0
    -- (After every other file's own handler of this event, whatever they queue: the first frame looks.)
    if #SU.queue > 0 then wake() end
end)
-- A test starts with nothing waiting, and none of its own goes on to run.
ns:Register("testAside", "what starts after a login", { of = function() return SU end, empty = { "queue", "log", "ms" }, none = { "taking", "running" } })

function SU.Lines()
    local out = { string.format("Flow: start up: %d begun, one at a time, %d waiting (seconds after the world was there; most of a long one runs after its beginning)", #SU.log, #SU.queue) }
    for _, l in ipairs(SU.log) do out[#out + 1] = l end
    for _, e in ipairs(SU.queue) do
        out[#out + 1] = string.format("  waiting: %s%s%s", e.name, e.at > GetTime() and string.format(", not before %.0f s from now", e.at - GetTime()) or "",
            e.calm and ", not in a fight" or "")
    end
    return out
end
