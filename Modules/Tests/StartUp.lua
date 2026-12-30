-- Self-tests for the line of jobs after a load (Modules/StartUp.lua) and the watch over every pause (Modules/Pauses.lua), 26.53.54.

local _, ns = ...
local with = ns.tests.With
local SU, PZ = ns.startUp, ns.pauses

local function pick(list, o)
    local g = { now = 100, fight = false, smooth = true, since = 0, cost = function() return 10 end }
    for k, v in pairs(o or {}) do g[k] = v end
    for i, e in ipairs(list) do e.seq, e.at = e.seq or i, e.at or 0 end
    local i = SU.Pick(list, g)
    return i and list[i].name
end

ns:Register("test", "start up: what you see comes first, then the route, then the rest, each in its turn", function(t)
    local list = { { name = "prices", rank = 3 }, { name = "tracker", rank = 1 }, { name = "route", rank = 2 }, { name = "chat", rank = 1 } }
    t:eq(pick(list), "tracker", "by rank, the first asked for first")
    t:eq(pick(list, { smooth = false }), nil, "a frame that wasn't smooth: nothing begins")
    t:eq(pick({ { name = "a", rank = 1, at = 105 }, { name = "b", rank = 4 } }), "b", "one that's still waiting for its data lets others by")
    t:eq(pick({ { name = "a", rank = 1, after = "b" }, { name = "b", rank = 4 } }), "b", "what it needs goes before it")
    t:eq(pick({ { name = "a", rank = 1, after = "gone" } }), "a", "what it needed has run")
end)

ns:Register("test", "start up: in a long fight, or with frames never smooth, one small job begins now and then", function(t)
    local cost = { big = 200, small = 2 }
    local function c(name) return cost[name] end
    local list = { { name = "big", rank = 1 }, { name = "small", rank = 4 } }
    t:eq(pick(list, { fight = true, since = SU.FIGHT - 1, cost = c }), nil, "a fight: not yet")
    t:eq(pick(list, { fight = true, since = SU.FIGHT, cost = c }), "small", "then the one that took least last time")
    t:eq(pick(list, { smooth = false, since = SU.BUSY, cost = c }), "small", "never smooth: the same, sooner")
    t:eq(pick({ { name = "a", rank = 3 }, { name = "b", rank = 1 } }, { fight = true, since = 99, cost = function(n) return n == "a" and 0 or SU.SMALL - 1 end }), "b", "among small ones what you see is still first")
    t:eq(pick({ { name = "big", rank = 1 } }, { fight = true, since = SU.FIGHT, cost = c }), "big", "nothing is left out for good")
    t:eq(pick({ { name = "window", rank = 1, calm = true } }, { fight = true, since = 99 }), nil, "but what mustn't run in a fight")
end)

ns:Register("test", "start up: one job begins in a frame, and the next only after smooth ones", function(t)
    local ran = {}
    SU.Queue("before", "see", function() end)
    SU.Frame(SU.BUSY, false)   -- (begins it, whatever the frames before the test were: counted from here)
    for _, n in ipairs({ "a", "b" }) do SU.Queue(n, "rest", function() ran[#ran + 1] = n end) end
    t:eq(SU.Waits("b"), true, "waiting")
    for _ = 1, SU.FRAMES do SU.Frame(0.01, false) end
    t:eq(table.concat(ran, " "), "a", "one")
    SU.Frame(0.01, false)
    t:eq(#ran, 1, "not the next frame")
    for _ = 2, SU.FRAMES do SU.Frame(0.01, false) end
    t:eq(table.concat(ran, " "), "a b", "then the other")
    t:eq(#SU.queue, 0, "and that's all")
end)

ns:Register("test", "start up: what you do that needs a job runs it at once", function(t)
    local ran = {}
    local function job(n) return function() ran[#ran + 1] = n end end
    SU.Queue("test route", "route", job("route"), 60, { windows = { "TestWindow" } })
    SU.Queue("test other", "rest", job("other"), 60)
    SU.Opened("AnotherWindow")
    t:eq(#ran, 0, "another window: nothing")
    SU.Opened("TestWindow")
    t:eq(table.concat(ran, " "), "route", "its window: now, whatever it waited for")
    t:eq(SU.Need("test other"), true, "asked for by name")
    t:eq(SU.Need("test other"), false, "once")
    t:eq(#ran, 2, "both have run")
end)

ns:Register("test", "start up: asked for twice it runs once, and one that fails doesn't stop the line", function(t)
    local ran, told = {}, 0
    SU.Queue("test", "rest", function() ran[#ran + 1] = "old" end)
    SU.Queue("test", "rest", function() ran[#ran + 1] = "new"; error("made up", 0) end)
    SU.Queue("after it", "rest", function() ran[#ran + 1] = "after" end)
    with(ns.problems, "Caught", function() told = told + 1 end, function()
        SU.Need("test")
        SU.Need("after it")
    end)
    t:eq(table.concat(ran, " "), "new after", "the newer one, then the next")
    t:eq(told, 1, "its error went to the problems list")
end)

ns:Register("test", "start up: a timer set as Flow loads joins the line, a later or a short one doesn't", function(t)
    local joined = {}
    with(SU, "Join", function(_, rank, _, secs) joined[#joined + 1] = tostring(rank) .. secs end, function()
        with(SU, "taking", true, function() ns.perf.After(SU.JOIN, function() end, "see") end)
        t:eq(table.concat(joined, " "), "see" .. SU.JOIN, "as Flow loads")
        ns.perf.After(60, function() end)
        t:eq(#joined, 1, "later: a timer as ever")
    end)
    SU.Join("File.lua:1", nil, function() end, 5)
    SU.Join("File.lua:1", nil, function() end, 5)
    t:ok(SU.Waits("File.lua:1") and SU.Waits("File.lua:1 (2)"), "two from one line are two jobs")
end)

-------------------------------------------------------------------------------
-- Pauses
-------------------------------------------------------------------------------
ns:Register("test", "pauses: a frame over a tenth of a second, and twice what frames take", function(t)
    t:eq(PZ.Is(0.12, 0.02), true, "a pause")
    t:eq(PZ.Is(0.09, 0.02), false, "a short one")
    t:eq(PZ.Is(0.12, 0.1), false, "a game that is that slow all the time")
end)

ns:Register("test", "pauses: counted, Flow's apart, with the job behind most", function(t)
    local s, last = { secs = 1800, n = 0, flow = 0 }, {}
    PZ.Add(s, last, { at = 1, ms = 200, flow = 150, row = "route: order steps" })
    PZ.Add(s, last, { at = 2, ms = 200, flow = 5, row = "arrow" })
    PZ.Add(s, last, { at = 3, ms = 200, flow = 5, row = "arrow", addons = { { ns.name, 180 } } })
    PZ.Add(s, last, { at = 4, ms = 300, flow = 290, row = "route: order steps" })
    t:eq(s.n, 4, "all of them")
    t:eq(s.flow, 3, "Flow's: by its own clock, or by the game's")
    local most, n = PZ.Most(s)
    t:eq(most, "route: order steps", "the job behind most")
    t:eq(n, 2, "how many")
    t:eq(last[1].at, 4, "the newest first")
    for i = 5, 60 do PZ.Add(s, last, { at = i, ms = 200, flow = 150, row = "job " .. i }) end
    t:eq(#last, PZ.KEEP, "only the last ones are kept")
    local jobs = 0
    for _ in pairs(s.jobs) do jobs = jobs + 1 end
    t:ok(jobs <= PZ.JOBS + 1, "and only so many jobs by name")
    t:ok(PZ.SessionText({ secs = 1800, n = 4, flow = 2 }):find("30 min played: 4 pause(s), 8 an hour; 2 of them Flow's, 4 an hour", 1, true) ~= nil, "said by the hour")
end)

ns:Register("test", "pauses: Flow's share growing is told against your last sessions, not from a few minutes", function(t)
    local before = { { secs = 3600, flow = 2 }, { secs = 3600, flow = 4 } }
    t:eq(PZ.Grown({ secs = 3600, flow = 7 }, before), true, "3 an hour, now 7")
    t:eq(PZ.Grown({ secs = 3600, flow = 5 }, before), false, "not twice as many")
    t:eq(PZ.Grown({ secs = PZ.MIN - 1, flow = 50 }, before), false, "too soon to say")
    t:eq(PZ.Grown({ secs = 3600, flow = 50 }, {}), false, "nothing to go by")
    t:eq(PZ.Grown({ secs = 700, flow = 2 }, { { secs = 3600, flow = 0 } }), false, "two are chance")
end)

ns:Register("test", "pauses: each says what was going on", function(t)
    t:eq(PZ.What({ fight = true, zone = 1, window = "FlowTracker", windowAt = 0.2, since = 12 }), "a fight, a new zone, FlowTracker opened, 12 s after loading", "all of it")
    t:eq(PZ.What({ zone = 50, window = "FlowTracker", windowAt = 9, since = 600 }), nil, "nothing in particular")
    local p = { at = 0, ms = 250, flow = 200, row = "route: order steps", rowMs = 190, what = "a fight" }
    local text = table.concat(PZ.LinesOf({ now = { secs = 600, n = 1, flow = 1, jobs = { x = { n = 1, ms = 200 } } }, before = {}, last = { p } }, true), "\n")
    t:ok(text:find("250 ms (a fight)", 1, true) ~= nil, "the pause and the fight")
    t:ok(text:find("route: order steps", 1, true) ~= nil, "and what Flow ran")
end)
