-- Self-tests for what Flow works out a few milliseconds a frame instead of in one (26.53.55): the route's plan (Nav/PlanJob.lua),
-- the steps gathered again and nothing changed (Nav/SameSteps.lua), Flow Improvements, and what else is spread.

local _, ns = ...
local with = ns.tests.With
local PJ, P, N = ns.planJob, ns.planner, ns.nav

-- Jobs in a test: the next frame comes when frame() is called. -> frame() (false: nothing waits for one)
local function frames()
    local q = {}
    PJ.stand = true
    PJ.later = function(_, fn) q[#q + 1] = fn end
    return function()
        local fn = table.remove(q, 1)
        if not fn then return false end
        fn()
        return true
    end
end
-- n steps of a made-up continent: no road, gate, flight or trail of yours says anything about it.
local CONT = 9771
local function me() return { cont = CONT, map = 9771, x = 0.5, y = 0.5, wx = 0, wy = 0 } end
local function steps(n)
    local out = {}
    for i = 1, n do
        local pts = {}
        for k = 1, i % 3 + 1 do
            local a = i * 2.4 + k * 0.7
            local r = 200 + (i * 137 + k * 61) % 2600
            pts[k] = { cont = CONT, map = 9771, x = 0.5, y = 0.5, wx = math.cos(a) * r, wy = math.sin(a) * r }
        end
        out[i] = { key = "test:step" .. i, text = "Step " .. i, points = pts, weight = 1 }
    end
    return out
end
local function order(plan)
    local keys = {}
    for i, e in ipairs(plan or {}) do keys[i] = e.goal.key end
    return table.concat(keys, " ")
end

-- The rule itself. What a stretch of it costs is weighed by the clock, and the clock counts whatever else the computer does:
-- the better of two goes.
ns:Register("test", "no pauses: a route of 45 steps never takes more than its share of a frame", function(t)
    local clock = debugprofilestop
    local best, checks = math.huge, 0
    for _ = 1, 2 do
        local last, longest, n = clock(), 0, 0
        local list = steps(45)
        for _, g in ipairs(list) do g.keep = true end   -- (none is cut as the farthest of many)
        local plan = P.Plan(P, me(), list, { breathe = function() end, due = function()
            local at = clock()
            longest, last, n = math.max(longest, at - last), at, n + 1
            return false
        end })
        longest = math.max(longest, clock() - last)
        t:eq(#plan, 45, "every step is on it")
        best, checks = math.min(best, longest), n
        if best < 2 then break end
    end
    t:ok(checks > 100, "it may stop at many places: " .. checks)
    t:ok(PJ.MS + best <= 8, string.format("its share (%d ms) and the longest stretch without a stop (%.1f ms) make under 8 ms", PJ.MS, best))
end)

ns:Register("test", "no pauses: a plan made over frames is the plan made in one", function(t)
    local list = steps(14)
    local whole = order(P.Plan(P, me(), list, {}))
    local frame, got = frames(), nil
    local ms = PJ.MS
    PJ.MS = -1   -- (a frame for every piece)
    local seen, bare = 0, true
    -- (Another plan between every two frames, as a look at the map asks for one: it wrote over the paused one's sums.)
    local other, there = steps(9), { cont = CONT, map = 9771, x = 0.5, y = 0.5, wx = 900, wy = -700 }
    local otherWhole, otherSame = order(P.Plan(P, there, other, {})), true
    local ok, err = pcall(function()
        P.steady = nil
        PJ.Start({ key = "test", run = function(rests) return N.PlanWith(me(), list, { due = rests.due, breathe = rests.breathe }, rests) end,
            done = function(_, plan) got = plan end })
        while got == nil and frame() do
            seen = seen + 1
            if got == nil then for _, g in ipairs(list) do if g.farMul or g.behind or g.deps then bare = false end end end
            if got == nil then otherSame = order(P.Plan(P, there, other, {})) == otherWhole and otherSame end
            if seen == 40 then PJ.MS = 1000 end
        end
    end)
    PJ.MS = ms
    t:ok(ok, tostring(err))
    t:ok(seen >= 40, "it was made over many frames: " .. seen)
    t:eq(order(got), whole, "the same order, with other plans made between its frames")
    t:ok(otherSame, "and those come out as they would by themselves")
    t:ok(got and got[1].goal == (function() for _, g in ipairs(list) do if g.key == got[1].goal.key then return g end end end)(), "with the real steps in it")
    t:ok(bare, "nothing half done was on your steps between two frames")
end)

ns:Register("test", "no pauses: a plan the world changes under begins again, and is finished in the end", function(t)
    local frame = frames()
    local begun, noted = 0, 0
    local ms = PJ.MS
    PJ.MS = -1
    with(N, "PlanRoute", function(_, rests) begun = begun + 1; rests.breathe(); rests.breathe(); return { result = {} } end, function()
    with(N, "NoteRoute", function() noted = noted + 1 end, function()
    with(ns, "InFight", function() return false end, function()
        for _ = 1, N.REPLANS + 1 do
            N.planDirty = false
            N.StartRoute(me())
            frame(); frame()
            N.planDirty = true   -- (something changed while it's made)
            for _ = 1, 10 do frame() end
            if noted > 0 then break end
        end
        PJ.MS = ms
        t:eq(begun, N.REPLANS + 1, "begun again as often as it may be")
        t:eq(noted, 1, "then it's finished and shown, though something changed again")
        t:ok(N.planDirty, "and the next one is due")
        t:eq(N.planTries, nil, "which may begin again as often")
    end) end) end)
    PJ.MS = ms
end)

ns:Register("test", "no pauses: what you ask for by hand is worked out before the rest, with a bigger share", function(t)
    local frame, done = frames(), {}
    local ms = PJ.MS
    PJ.MS = -1
    local function job(key, hand)
        return { key = key, hand = hand, run = function(rests) if rests then for _ = 1, 3 do rests.breathe() end end end,
            done = function() done[#done + 1] = key end }
    end
    PJ.Start(job("a")); PJ.Start(job("b"))
    frame(); frame()
    PJ.Start(job("mine", true))
    for _ = 1, 60 do if not frame() then break end end
    PJ.MS = ms
    t:eq(table.concat(done, " "), "mine a b", "yours first, then the one it pushed aside, then the rest")
    t:ok(PJ.HAND_MS > PJ.MS and PJ.HAND_MS <= 6, "more of each frame, and still room in it")
    PJ.Start(job("later"))
    PJ.Hurry("later")
    t:ok(PJ.Is("later").hand and PJ.Is("later").handle.ms == PJ.HAND_MS, "the Flow Router opened on it: the bigger share from here on")
    PJ.Drop("later", true)
end)

ns:Register("test", "no pauses: a plan nobody asked for waits for the fight, not for ever", function(t)
    t:ok(PJ.Waits(true, false, 0), "one under way stands still")
    t:ok(not PJ.Waits(true, true, 0), "not one you asked for")
    t:ok(not PJ.Waits(true, false, PJ.FIGHT_WAIT), "nor longer than a gathering would")
    t:ok(N.PlanWaits(true, nil, true, 0) and not N.PlanWaits(false, nil, true, 0), "none is begun in a fight")
    t:ok(not N.PlanWaits(true, nil, false, 0) and not N.PlanWaits(true, true, true, 0), "but the first, or one you asked for")
end)

ns:Register("test", "no pauses: a plan that fails over frames is made again in one go, and said", function(t)
    local frame, got, whole, said = frames(), nil, 0, nil
    local ok = pcall(function()
        PJ.Start({ key = "test", run = function(rests) if rests then error("test: halfway") end whole = whole + 1 return "whole" end,
            done = function(fine, res) got = fine and res end })
        with(ns.problems, "Job", function(name) said = name end, function() for _ = 1, 5 do frame() end end)
    end)
    t:eq(said, ns.planner.PERF, "on the problems list (26.53.159)")
    t:ok(ok and got == "whole" and whole == 1, "the answer comes all the same")
    t:ok(not PJ.Is("test"), "and nothing of it is left running")
end)

ns:Register("test", "no pauses: a profession route that comes out empty isn't asked for again at every look", function(t)
    N.ProfDone(me(), true, nil)
    t:ok(N.profNone, "none: said once")
    N.ProfDone(me(), true, {})
    t:ok(not N.profNone, "one: there's a plan")
    N.ProfDone(me(), true, nil)
end)

ns:Register("test", "no pauses: a pcall that may stop inside", function(t)
    local co = coroutine.create(function()
        local got = { ns.perf.Try(function(a, b) coroutine.yield(); return a + b, "x" end, 2, 3) }
        local bad = { ns.perf.Try(function() coroutine.yield(); error("test: no", 0) end) }
        return got, bad
    end)
    local n, ok, got, bad = 0
    while coroutine.status(co) ~= "dead" and n < 9 do n = n + 1; ok, got, bad = coroutine.resume(co) end
    t:ok(ok and n == 3, "it stopped twice on the way")
    t:ok(got and got[1] == true and got[2] == 5 and got[3] == "x", "what it returned")
    t:ok(bad and bad[1] == false and bad[2] == "test: no", "an error is handed back, as by pcall")
end)

ns:Register("test", "no pauses: steps gathered again with nothing changed aren't ordered again", function(t)
    local SS = ns.sameSteps
    local function list() return { { key = "a", text = "Kill 3/9", points = { { map = 1, x = 0.1, y = 0.2 } }, deps = { "b" } }, { key = "b", weight = 2 } } end
    local was = list()
    local snap = SS.Snap(was)
    t:ok(SS.Same(snap, list()), "the same steps in new tables are the same")
    local other = list(); other[1].text = "Kill 4/9"
    t:ok(SS.Same(snap, other), "a count in the words doesn't change an order")
    other = list(); other[2].weight = 3
    local same, why = SS.Same(snap, other)
    t:ok(not same and why:find("weight", 1, true), "a weight does, and it says so: " .. tostring(why))
    other = list(); other[1].points[1].x = 0.3
    t:ok(not SS.Same(snap, other), "so does a place")
    other = list(); other[1], other[2] = other[2], other[1]
    t:ok(not SS.Same(snap, other), "and the order they come in")
    other = list(); other[2].blockedBy = "a"
    t:ok(not SS.Same(snap, other), "and something new about one")
    -- What the plan had put on the old ones goes along.
    was[1].awayZone, was[1].near = "Durotar", 40
    local new = list(); new[1].text = "Kill 4/9"
    SS.Carry(snap, was, new)
    t:ok(new[1].near == 40 and new[1].text == "Kill 4/9", "what the plan said of it is kept, its words are the new ones")
    t:ok(SS.QUIET["a minute with no event"] and not SS.QUIET["out of a dungeon"], "only when nothing else was asked")
end)

ns:Register("test", "no pauses: Flow Improvements is made over frames, and changes when it's whole", function(t)
    local Adv, q = ns.advisor, {}
    PJ.stand = true
    Adv.later = function(_, fn) q[#q + 1] = fn end
    local gave, ended = nil, 0
    with(Adv, "Paint", function() end, function() with(Adv, "MS", -1, function() with(Adv, "HAND_MS", -1, function() with(ns, "InFight", function() return false end, function()
    with(ns.disposition, "Warmed", function() return true end, function() with(Adv, "Collect", function(_, rest) for i = 1, 3 do Adv.asking = "test"; if rest then rest() end end return { { text = "test", priority = 1 } } end, function()
        local before = Adv._Items()
        t:ok(Adv.Start(true, function() ended = ended + 1; gave = Adv._Items() end), "begun")
        t:ok(Adv.Start(false, function() ended = ended + 1 end), "asked for again meanwhile: the same one answers")
        for _ = 1, 3 do table.remove(q, 1)() end
        t:ok(Adv.Working() and ended == 0 and Adv._Items() == before, "halfway: the list is the one you had")
        for _ = 1, 5 do if q[1] then table.remove(q, 1)() end end
        t:ok(not Adv.Working() and ended == 2, "both hear of it")
        t:ok(gave and #gave == 1 and gave[1].text == "test", "and the new list is whole")
    end) end) end) end) end) end)
end)

ns:Register("test", "no pauses: Flow Improvements isn't worked out for nobody", function(t)
    local W = ns.advisor.Wait
    t:eq(W(true, false, true, 2), 1, "its list is open: a second after something changed")
    t:eq(W(false, true, true, 2), 1, "a new level, or you're back from the trainer: the same")
    t:eq(W(false, false, true, nil), 1, "and the first of a session")
    t:eq(W(false, false, true, 10), ns.advisor.EVERY - 10, "else only now and then, for the count on its button")
    t:eq(W(false, false, false, 10), ns.advisor.UNSEEN - 10, "and seldom without the button")
    t:eq(W(false, false, true, 999), 1, "long ago: now")
end)

ns:Register("test", "no pauses: until the route's keep list is made after a reload, everything is kept", function(t)
    local RK = ns.routeKeep
    local was = RK.TestState()
    PJ.stand = true
    RK.TestState({ lastAt = -100, lastKey = -1 })
    local ok, v = pcall(RK.Check, { id = 6948 })
    local begun = RK.TestState().build ~= nil
    PJ.stand = nil
    RK.TestState(was)
    t:ok(ok and v and v.action == "keep" and v.reason == RK.EARLY, "kept, and it says why: " .. tostring(ok and v and v.reason or v))
    t:ok(begun, "and the list is begun, a share a frame")
end)

ns:Register("test", "no pauses: walked points by how often, without a sort that can't stop", function(t)
    local w = { 3, 1, 3, 2, 1 }
    t:eq(table.concat(N.ByWeight(5, function(i) return w[i] end, true), " "), "1 3 4 2 5", "the most first, then as recorded")
    t:eq(table.concat(N.ByWeight(5, function(i) return i ~= 4 and w[i] or nil end), " "), "2 5 1 3", "the least first, one left out")
end)
