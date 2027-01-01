-------------------------------------------------------------------------------
-- Flow - Turns.lua
-- One frame, one budget: everything Flow does over frames takes its turn in one line (26.53.66).
--
-- "I keep getting glitches where it just like stops while I'm playing."
--
-- Each long job already kept to a few milliseconds of a frame (Perf.lua P.Spread), and each came back the next frame by a
-- timer of its own. A hand-in or a corpse looted sets off a dozen of them, most of them a second later: the route, the
-- advice, the verdicts on your bags, the marks on them, the trails, a window's rows. Twelve small shares in one frame are
-- 100 ms, and no job was to blame. Now a frame has TU.MS for all of them together:
--
--   ns.turns.Next(fn, h)        fn in the next frame with room: what C_Timer.After(0, fn) was for work. h (may be nil):
--                               { hand = true: you asked for it, before the rest; cost = ms it is likely to take }
--   ns.turns.Once(key, fn, h)   the same, once however often it's asked for before it runs (an event that comes in bursts)
--   ns.turns.After(secs, fn, h) after that long, in the first frame with room
--   ns.turns.Share(ms, slack)   how much of this frame a job may use now: ms at most. slack: how far it runs over
--   ns.turns.Full(cost)         would something of `cost` ms make this frame a long one? (what comes round by itself waits then)
--
-- What came first goes first, and who has had a turn goes to the end. What the frame has had already (events, the buttons,
-- the arrow) counts; so does what usually comes after the line in a frame. Nothing waits for ever: after TU.PATIENCE frames
-- the oldest gets a turn however full the frame is.
--
-- P.Spread, P.Every, P.NewTicker, P.SetOnUpdate with a time, and P.After stand in it by themselves. "--- turns" in the
-- diagnostics has how many frames were over 8, 16 and 33 ms of Flow's, what was in the worst, and how long the line got.
-------------------------------------------------------------------------------

local _, ns = ...
local TU = { MS = 8, LEAST = 1, STARVED = 2, PATIENCE = 3, AFTER = 4, SLACK = 4 }
ns.turns = TU

local P = ns.perf
local clock = debugprofilestop or function() return 0 end

-- A line of its own (the tests make theirs). o: { now() = the clock in ms, used() = ms of this frame gone, atLeast(ms) = that
-- many are gone at least, last() = what the last frame came to, caught(err) }
function TU.New(o)
    local L = { q = {}, inside = false, reserve = 0, ended = nil, longest = 0, ran = 0, waited = 0 }
    local once = {}
    local spare = {}

    function L.Next(fn, h, key)
        L.q[#L.q + 1] = { fn = fn, h = h, key = key, waits = 0 }
        if L.wake then L.wake() end
    end
    function L.Once(key, fn, h)
        if once[key] then once[key].fn = fn return false end
        L.Next(fn, h, key)
        once[key] = L.q[#L.q]
        return true
    end
    function L.Waits(key) return once[key] ~= nil end
    function L.Left() return TU.MS - L.reserve - o.used() end
    function L.Share(ms, slack)
        if not L.inside then return ms end
        L.given = math.min(ms, math.max(TU.LEAST, L.floor or 0, L.Left() - (slack or 0)))
        return L.given
    end
    function L.Full(cost)
        local used = o.used()
        return used > 0 and used + (cost or 0) > TU.MS
    end
    -- What a thing of its own may cost: how far a job runs over its share, or what a one-off took lately.
    local function cost(h) return h and (h.cost or h.slack) or 0 end
    local function run(e)
        if e.key then once[e.key] = nil end
        local before, t0 = o.used(), o.now()
        L.inside, L.given = true, nil
        local ok, err = P.Guard(e.fn)
        L.inside, L.floor = false, nil
        local ms = o.now() - t0
        o.atLeast(before + ms)
        L.ran = L.ran + 1
        if e.h and e.h.cost then e.h.cost = math.max(ms, e.h.cost * 0.8) end
        if e.h and e.h.slack and L.given then e.h.slack = math.min(TU.SLACK, math.max(ms - L.given, e.h.slack * 0.8)) end
        if not ok then o.caught(err) end
    end
    -- One frame. -> how many had a turn
    function L.Frame()
        -- (What came after the line in the last frame will again: it's kept free, up to TU.AFTER.)
        local after = L.ended and math.max(0, o.last() - L.ended) or 0
        L.reserve = math.min(TU.AFTER, math.max(after, L.reserve * 0.8))
        local q, n = L.q, #L.q
        if n > L.longest then L.longest = n end
        local ran = 0
        if n > 0 then
            L.q = spare   -- (what asks for a turn from here on has it in the next frame)
            for pass = 1, 2 do
                for i = 1, n do
                    local e = q[i]
                    if e and ((e.h and e.h.hand) and 1 or 2) == pass then
                        local c = cost(e.h)
                        local room = L.Left() >= TU.LEAST + c or ran == 0 and c > TU.MS - L.reserve - TU.LEAST and o.used() <= TU.LEAST
                        if not room and ran == 0 and e.waits >= TU.PATIENCE then room, L.floor = true, TU.STARVED end
                        if room then
                            q[i] = false
                            ran = ran + 1
                            run(e)
                        else
                            e.waits = e.waits + 1
                            if e.waits > L.waited then L.waited = e.waits end
                        end
                    end
                end
            end
            -- Who had no turn stands before who came meanwhile.
            local new, kept = L.q, 0
            for i = 1, n do
                local e = q[i]
                q[i] = nil
                if e then kept = kept + 1; q[kept] = e end
            end
            for i = 1, #new do q[kept + i] = new[i]; new[i] = nil end
            L.q, spare = q, new
        end
        L.ended = o.used()
        return ran
    end
    return L
end

-------------------------------------------------------------------------------
-- The one Flow uses
-------------------------------------------------------------------------------
local line = TU.New({
    now = clock,
    used = P.FrameMs, atLeast = P.FrameAtLeast, last = P.LastFrame,
    caught = function(err)
        ns:Log("perf", "a turn: " .. tostring(err))
        if ns.problems and ns.problems.Caught then ns.problems.Caught(err) end
    end,
})
TU.line = line
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self)
    P.FrameMs()
    line.Frame()
    if #line.q == 0 then self:Hide(); line.ended = nil end
end)
line.wake = function() if not driver:IsShown() then driver:Show() end end

TU.Next, TU.Once, TU.Waits, TU.Share = line.Next, line.Once, line.Waits, line.Share
-- (26.53.262) A self-test starts in a frame with room (TU.room). The frame it really runs in is full of the tests before it, so
-- what it asked to come round by itself (P.SetOnUpdate with a time) was let by: the sample of Flow Buffs "didn't go by itself"
-- in the game and did offline. One about a full frame stands in for TU.Full.
function TU.Full(cost)
    if TU.room then return false end
    return line.Full(cost)
end
ns:Register("testAside", "turns", { of = function() return TU end, keep = { "room" }, start = function() TU.room = true end })
function TU.After(secs, fn, h)
    if not secs or secs <= 0 then line.Next(fn, h) return end
    C_Timer.After(secs, function() TU.Due(fn, h) end)
end
-- Something is due now: at once where the frame has room for it, else in the line.
function TU.Due(fn, h)
    if line.Full(h and h.cost) then line.Next(fn, h) return false end
    if not h then fn() return true end
    local before, t0 = P.FrameMs(), clock()
    fn()
    local ms = clock() - t0
    P.FrameAtLeast(before + ms)
    h.cost = math.max(ms, (h.cost or 0) * 0.8)
    return true
end
-- A few ms of something a frame, for as long as wants() says so: a job that goes on for ever (the verdicts on your bags, the
-- trails). -> a function to call each frame, or whenever there may be work
function TU.Worker(wants, step, h)
    local waits = false
    local function turn()
        waits = false
        if wants() then step() end
    end
    return function()
        if waits or not wants() then return end
        waits = true
        line.Next(turn, h)
    end
end

TU.EVENT_MS = 8   -- an event is told of with its handlers from this long a run on
function TU.Lines()
    local v = P.over
    local out = { string.format("Flow: turns (%d ms of a frame for all of Flow's work over frames; %d at least a turn)", TU.MS, TU.LEAST) }
    local mins = math.max(GetTime() - (P.since or GetTime()), 1) / 60
    out[#out + 1] = string.format("  frames with more of Flow's than 8 ms: %d (%.1f a minute), 16 ms: %d, 33 ms: %d%s", v[1], v[1] / mins, v[2], v[3],
        P.deep and "" or " (only what's timed by name: /flow perf deep on)")
    out[#out + 1] = string.format("  the line: %d turns, %d at most waiting, %d frame(s) the longest wait", line.ran, line.longest, line.waited)
    for _, w in ipairs(v.worst) do out[#out + 1] = string.format("  %s: %.0f ms: %s", date("%H:%M:%S", w.at), w.ms, w.rows) end
    local most = {}
    for name, n in pairs(v.rows) do most[#most + 1] = { name, n } end
    table.sort(most, function(a, b) return a[2] > b[2] or a[2] == b[2] and a[1] < b[1] end)
    for i = 1, math.min(8, #most) do most[i] = string.format("%s (%d)", most[i][1], most[i][2]) end
    if #most > 0 then out[#out + 1] = "  dearest in a frame over 16 ms: " .. table.concat(most, ", ", 1, math.min(8, #most)) end
    -- (26.53.85) The events with a long run, by handler: what the frame a fight begins in is made of.
    local events = {}
    for name, st in pairs(P.stats) do
        if (st.max or 0) >= TU.EVENT_MS and name:find("^event ") then events[#events + 1] = st end
    end
    table.sort(events, function(a, b) if a.max ~= b.max then return a.max > b.max end return a.name < b.name end)
    for i = 1, math.min(5, #events) do
        local st = events[i]
        out[#out + 1] = string.format("  %s, longest %.0f ms of %d runs; its handlers' longest: %s", st.name, st.max, st.calls, P.LongestParts(st) or "none over 1 ms")
    end
    if ns.disposition and ns.disposition.SpotLines then for _, l in ipairs(ns.disposition.SpotLines()) do out[#out + 1] = l end end
    if ns.bagIcons then for _, l in ipairs(ns.bagIcons.SlotLines()) do out[#out + 1] = l end end
    return out
end
