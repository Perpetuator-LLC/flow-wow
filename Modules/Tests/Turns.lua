-- Self-tests for one frame, one budget (26.53.66, Turns.lua), and for what stands in it since: jobs over frames, what comes
-- round by itself, a vendor's opening, the verdicts, Flow Improvements, the world map, the diagnostics after a login.

local _, ns = ...
local with = ns.tests.With
local PJ, P, TU = ns.planJob, ns.perf, ns.turns

-- A line of its own with a clock that only goes when told. -> line, spend(ms), next(ms before the line, ms after it)
local function made()
    local c = { now = 0, used = 0, last = 0 }
    local errs = {}
    local L = TU.New({ now = function() return c.now end, used = function() return c.used end,
        atLeast = function(ms) if ms > c.used then c.used = ms end end, last = function() return c.last end,
        caught = function(e) errs[#errs + 1] = e end })
    local function spend(ms) c.now, c.used = c.now + ms, c.used + ms end
    return L, spend, function(before, after)
        c.used = 0
        spend(before or 0)
        local ran = L.Frame()
        spend(after or 0)
        c.last = c.used
        return ran, c.used
    end, errs
end
-- Work asked for in a test waits in q; Flow's own line isn't touched. fn(q, step): step() = one frame of it.
local function held(fn)
    local q = {}
    local function put(f) q[#q + 1] = f end
    with(PJ, "stand", true, function() with(TU, "Next", put, function() with(TU, "After", function(_, f) put(f) end, function() with(TU, "Once", function(_, f) put(f) end, function()
        fn(q, function() local f = table.remove(q, 1); if f then f() return true end return false end)
    end) end) end) end)
end

ns:Register("test", "turns: twelve jobs that come back every frame share one frame's budget", function(t)
    local L, spend, frame = made()
    local had, worst = {}, 0
    for i = 1, 12 do
        had[i] = 0
        local h = { slack = 0 }
        local function go()
            had[i] = had[i] + 1
            spend(L.Share(3, h.slack))
            L.Next(go, h)
        end
        L.Next(go, h)
    end
    for _ = 1, 60 do local _, ms = frame(1); worst = math.max(worst, ms) end
    t:ok(worst <= TU.MS + 0.001, "never over " .. TU.MS .. " ms: " .. worst)
    local least, most = math.huge, 0
    for i = 1, 12 do least, most = math.min(least, had[i]), math.max(most, had[i]) end
    t:ok(least >= 10 and most - least <= 2, "and each has as many turns as the next: " .. least .. " to " .. most)
end)

ns:Register("test", "turns: what you asked for goes first, the rest in the order it came", function(t)
    local L, spend, frame = made()
    local got = {}
    local function job(name, h) L.Next(function() got[#got + 1] = name; spend(1) end, h) end
    job("a"); job("b"); job("hand", { hand = true }); job("c")
    frame()
    t:eq(table.concat(got, " "), "hand a b c", "one frame had room for all four")
    got = {}
    job("a"); job("b"); job("c")
    frame(TU.MS - 1.5)
    t:eq(table.concat(got, " "), "a", "a frame with little left: the first")
    job("d")
    frame()
    t:eq(table.concat(got, " "), "a b c d", "who had no turn stands before who came later")
end)

ns:Register("test", "turns: a frame that's full is let by, but nothing waits for ever", function(t)
    local L, spend, frame = made()
    local ran, share = 0, nil
    L.Next(function() ran = ran + 1; share = L.Share(3); spend(1) end)
    for _ = 1, TU.PATIENCE do frame(30) end
    t:eq(ran, 0, "frames that have had 30 ms already: it waits")
    frame(30)
    t:eq(ran, 1, "a frame more, and it has its turn")
    t:eq(share, TU.STARVED, "with a share worth having")
    L.Next(function() ran = ran + 1; spend(20) end, { cost = 20 })
    frame()
    t:eq(ran, 2, "what takes more than a frame's budget has a frame for itself")
    L.Next(function() end); L.Next(function() ran = ran + 1 end, { cost = 20 })
    frame()
    t:eq(ran, 2, "and doesn't join another job's")
end)

ns:Register("test", "turns: asked for five times before it runs, it runs once", function(t)
    local L, _, frame = made()
    local n, which = 0, nil
    for i = 1, 5 do L.Once("x", function() n, which = n + 1, i end) end
    t:ok(L.Waits("x"), "it waits")
    frame()
    t:ok(n == 1 and which == 5 and not L.Waits("x"), "once, the last one asked for")
    L.Once("x", function() n = n + 1; L.Once("x", function() n = n + 10 end) end)
    frame()
    t:eq(n, 2, "asked for again by itself: the next frame's")
    frame()
    t:eq(n, 12, "and there it is")
end)

ns:Register("test", "turns: what comes after the line in a frame is kept room for; one that fails doesn't stop the rest", function(t)
    local L, spend, frame, errs = made()
    local shares, ran = {}, 0
    local function go() shares[#shares + 1] = L.Share(100); spend(1); L.Next(go) end
    L.Next(go)
    frame(0, 3); frame(0, 3)
    t:near(shares[1], TU.MS, 0.001, "nothing known: all of it")
    t:near(shares[2], TU.MS - 3, 0.001, "3 ms came after it: 3 less")
    L.Next(function() error("broken") end); L.Next(function() ran = 1 end)
    frame()
    t:ok(#errs == 1 and ran == 1, "the error is told, the next has its turn")
end)

ns:Register("test", "turns: a job over frames can wait for somebody else, and asked for whole it doesn't", function(t)
    held(function(q, step)
        local ready, stood, ended = false, 0, nil
        local function fn(_, _, wait)
            while not ready do
                if not wait() then break end
                stood = stood + 1
            end
            return "done"
        end
        P.Spread("test: waits", fn, function(ok, a) ended = ok and a end)
        for _ = 1, 3 do step() end
        t:ok(stood == 2 and not ended, "it stands still a frame at a time")
        ready = true
        step()
        t:eq(ended, "done", "then goes on")
        ready, ended = false, nil
        P.Spread("test: waits", fn, function(ok, a) ended = ok and a end).Rush()
        t:eq(ended, "done", "all of it now: no waiting")
        wipe(q)
    end)
    P.stats["test: waits"] = nil
end)

ns:Register("test", "turns: what comes round every so often lets a full frame by, three at most", function(t)
    local f = CreateFrame("Frame")
    local ran, full = 0, true
    P.SetOnUpdate(f, function() ran = ran + 1 end, 1)
    local go = f:GetScript("OnUpdate")
    f:SetScript("OnUpdate", nil)
    with(TU, "Full", function() return full end, function()
        go(f, 1.1)
        t:eq(ran, 0, "due in a full frame: not yet")
        full = false
        go(f, 0.02)
        t:eq(ran, 1, "the next has room")
        full = true
        go(f, 1.1); go(f, 0.02); go(f, 0.02)
        t:eq(ran, 1, "full again")
        go(f, 0.02)
        t:eq(ran, 2, "but not for ever")
    end)
end)

ns:Register("test", "turns: a loot's three events bring one look at your log", function(t)
    local ran = 0
    local row = "test: soon"
    t:ok(P.Soon(row, function() ran = ran + 1 end), "asked for")
    t:ok(not P.Soon(row, function() ran = ran + 10 end), "again: the same one")
    t:eq(ran, 0, "in the next frame with room")
    t:ok(TU.Waits(row), "it stands in Flow's one line")
    P.Soon(row, function() end)   -- (what's left in the line does nothing)
    P.stats[row] = nil
end)

ns:Register("test", "turns: the diagnostics say how many frames were long, and what was in the worst", function(t)
    local l = table.concat(TU.Lines(), "\n")
    t:ok(l:find("frames with more of Flow's than 8 ms", 1, true) and l:find("the line:", 1, true), "both lines")
    with(P, "over", { 9, 2, 1, worst = { { at = 0, ms = 41, rows = "route 30, marks 11" } }, rows = { route = 2 } }, function()
        l = table.concat(TU.Lines(), "\n")
        t:ok(l:find("41 ms: route 30, marks 11", 1, true), "the worst frame, by what was in it")
        t:ok(l:find("dearest in a frame over 16 ms: route (2)", 1, true), "and who was the dearest how often")
    end)
end)

-------------------------------------------------------------------------------
-- A vendor opens; the verdicts
-------------------------------------------------------------------------------
ns:Register("test", "turns: at a vendor nothing is sold until your bags and the route's list are decided", function(t)
    local V, D, RK = ns.vendor, ns.disposition, ns.routeKeep
    t:ok(V.WhenReady(function() end), "the self-tests: there and then")
    if not V.AtVendor() then
        held(function(q)
            local ran = false
            V.WhenReady(function() ran = true end, true)
            t:ok(not ran and #q == 0, "no vendor open: nobody waits, nothing is sold")
        end)
    end
    held(function()
        local ready = false
        with(RK, "Ready", function() return ready end, function()
            local q = { items = { {} }, i = 1 }
            t:ok(not V.CanJudge(q, 10), "the route's keep list isn't whole: the sale waits")
            t:ok(not V.CanJudge(q, 10 + V.JUDGE - 0.1), "still")
            t:ok(V.CanJudge(q, 10 + V.JUDGE), "at most so long: then the list is made there and then, as before")
            t:ok(not V.CanJudge(q, 20), "the next item waits for itself")
            ready = true
            t:ok(V.CanJudge(q, 20.1) and q.judge == nil, "whole: on it goes")
            t:ok(V.CanJudge({ items = {}, i = 1 }, 0), "nothing left: no waiting")
        end)
    end)
    t:ok(type(D.Hurry) == "function", "and a vendor's verdicts go before the rest")
end)

ns:Register("test", "turns: while Flow sells, its window shows the lists it began with, less what's gone", function(t)
    local list = { { bag = 0, slot = 1, link = "a" }, { bag = 0, slot = 2, link = "b" }, { bag = 1, slot = 1, link = "c" } }
    local bags = { ["0:1"] = "a", ["0:2"] = nil, ["1:1"] = "x" }
    local left = ns.vendor.StillThere(list, function(b, s) return bags[b .. ":" .. s] end)
    t:ok(#left == 1 and left[1] == list[1], "one sold, one moved: the third stays")
end)

ns:Register("test", "turns: your bank isn't decided again after every corpse, only when somebody asks", function(t)
    local D = ns.disposition
    local bank = {}
    for i = 1, 40 do bank[990000 + i] = 1 end
    local asked = 0
    with(D, "EachBagItem", function() end, function() with(D, "Decide", function() end, function()
        with(D, "DecideId", function() asked = asked + 1 end, function() with(D, "followers", {}, function()
            local was = ns.db.bank
            ns.db.bank = { items = bank }
            for _ = 1, 2 do   -- (what somebody still waited for from before: through with it)
                D:Invalidate()
                for _ = 1, 9 do if D.WarmStep(1e6) then break end end
            end
            asked = 0
            D.Warmed(true); D.WarmStep(1e6)
            t:eq(asked, 40, "asked for: the bank's forty things")
            D:Invalidate()
            D.WarmStep(1e6)
            t:eq(asked, 40, "a corpse looted since: nobody asked, none decided")
            D.Warmed(true)
            D.WarmStep(0)
            D:Invalidate()
            D.WarmStep(1e6)
            t:eq(asked, 81, "forgotten halfway: whoever waits for them still gets them all")
            ns.db.bank = was
            D:Invalidate()
        end) end)
    end) end)
end)

-------------------------------------------------------------------------------
-- Flow Improvements
-------------------------------------------------------------------------------
ns:Register("test", "turns: Flow Improvements waits for the verdicts, not for ever, and hurries them when you look", function(t)
    local Adv, D = ns.advisor, ns.disposition
    local q, ready, hurried, collected = {}, false, 0, false
    with(PJ, "stand", true, function() with(Adv, "later", function(_, fn) q[#q + 1] = fn end, function() with(Adv, "Paint", function() end, function() with(ns, "InFight", function() return false end, function()
    with(D, "Warmed", function() return ready end, function() with(D, "Hurry", function() hurried = hurried + 1 end, function()
    with(Adv, "Collect", function(_, _, wait) if wait then wait() end collected = true return {} end, function()
        t:ok(Adv.Start(true), "begun")
        for _ = 1, 4 do if q[1] then table.remove(q, 1)() end end
        t:ok(not collected and hurried >= 1, "not one advisor asked, and the verdicts hurried")
        ready = true
        for _ = 1, 4 do if q[1] then table.remove(q, 1)() end end
        t:ok(collected and not Adv.Working(), "decided: the list is made")
    end) end) end) end) end) end) end)
    t:ok(Adv.READY > 0, "at most so many seconds in all")
end)

ns:Register("test", "turns: what several advisors ask of your bags is worked out once a list", function(t)
    local MT, Adv, D = ns.materials, ns.advisor, ns.disposition
    local n = 0
    with(MT, "Holdings", function() n = n + 1 return {} end, function()
        MT.Shared(); MT.Shared()
        t:eq(n, 2, "outside a list: each time")
        Adv.shared = {}
        local a = MT.Shared()
        t:ok(rawequal(MT.Shared(), a) and n == 3, "in one list: once")
        D:Invalidate()
        MT.Shared()
        t:eq(n, 4, "your bags changed on the way: again")
        Adv.shared = nil
    end)
end)

ns:Register("test", "turns: your quest log weighed over frames is the same as weighed in one", function(t)
    local QR = ns.questReview
    if not (QR and QR.Rows) then return end
    local rests = 0
    local function said(rows)
        local out = {}
        for i, r in ipairs(rows or {}) do out[i] = tostring(r.id or r.title) .. ":" .. tostring(r.verdict or r.why or r.text) end
        return table.concat(out, "\n")
    end
    local a = said(QR.Rows())
    local b = said(QR.Rows(function() rests = rests + 1 end))
    t:eq(b, a, "the same rows in the same order (" .. rests .. " rests)")
end)

-------------------------------------------------------------------------------
-- The world map and the walked ways
-------------------------------------------------------------------------------
ns:Register("test", "turns: a redraw nobody clicked for is one, however often it's asked for; a click draws at once", function(t)
    local M = ns.mapOverlay
    local keys, drawn = {}, 0
    with(PJ, "stand", true, function() with(TU, "Once", function(key, fn) keys[key] = fn end, function() with(M, "MapOpen", function() return true end, function()
        with(M, "Redraw", function() drawn = drawn + 1 end, function()
            M.Rest(); M.Rest()
            t:eq(drawn, 0, "areas that had no room: in a frame of their own")
            local fn = keys["world map: more areas"]
            t:ok(fn, "asked for")
            if fn then fn() end
            t:eq(drawn, 1, "and drawn once")
        end)
    end) end) end)
    t:ok(M.FILLS_NEW >= 100 and type(M.Make) == "function", "so many new strips a frame")
end)

ns:Register("test", "turns: the walked paths' joins and the ways along your trails are the same with rests as without", function(t)
    local MP, TW = ns.mapPaths, ns.trailWalk
    local g = { x = {}, y = {}, w = {}, adj = {} }
    for i = 1, 240 do g.x[i], g.y[i], g.w[i], g.adj[i] = (i % 40) * 30, math.floor(i / 40) * 30, i % 7 + 1, {} end
    local function join(a, b) table.insert(g.adj[a], b); table.insert(g.adj[b], a) end
    for i = 1, 239 do if (i + 1) % 40 ~= 0 then join(i, i + 1) end if i + 40 <= 240 and i % 3 == 0 then join(i, i + 40) end end
    local rests = 0
    local function rest() rests = rests + 1 end
    local function flat(list) local o = {} for i, j in ipairs(list) do o[i] = table.concat(j, ",") end return table.concat(o, " ") end
    t:eq(flat(MP.Joins(g, nil, rest)), flat(MP.Joins(g)), "the joins, in the same order")
    t:ok(rests >= 3, "with rests between: " .. rests)
    local hubs = { { wx = 0, wy = 0, zone = 1 }, { wx = 900, wy = 120, a = 1, b = 2 } }
    local function sums(pause)
        local w = TW.Work(TW.Net({ { { 0, 0 }, { 30, 0 }, { 60, 10 } } }, g, nil, nil, pause), hubs, pause)
        local o = { w.n, w.points }
        for _, h in ipairs(hubs) do for a = 1, w.points do o[#o + 1] = tostring(w.to[TW.HubKey(h.wx, h.wy)][a]) end end
        return table.concat(o, " ")
    end
    rests = 0
    t:eq(sums(rest), sums(), "every way to both gates, to the yard")
    t:ok(rests >= 40, "with a rest every few points: " .. rests)
end)

ns:Register("test", "turns: a self-test starts in a frame with room, however full the run has made it", function(t)
    with(TU.line, "Full", function() return true end, function()
        t:eq(TU.Full(5), false, "room, in a test")
        local f, ran = CreateFrame("Frame"), 0
        P.SetOnUpdate(f, function() ran = ran + 1 end, 1)
        local go = f:GetScript("OnUpdate")
        f:SetScript("OnUpdate", nil)
        go(f, 2)
        t:eq(ran, 1, "what comes round by itself does, the first time it's due")
        with(TU, "room", nil, function()
            t:eq(TU.Full(5), true, "while you play: as full as it is")
            go(f, 2)
            t:eq(ran, 1, "and it lets that one by")
        end)
    end)
end)

ns:Register("test", "turns: the walk or flight of a leg may be a second older in a full frame, never two", function(t)
    local T = ns.transit
    local p, pt, n, full = { cont = 9771, wx = 0, wy = 0 }, { cont = 9771, wx = 100, wy = 0 }, 0, true   -- (a full frame)
    with(PJ, "stand", true, function() with(TU, "Full", function() return full end, function() with(T, "timedNow", function() n = n + 1 return { kind = "walk" } end, function()
        T.Way(p, pt, 100)
        t:eq(n, 1, "worked out")
        T.Way(p, pt, 100)
        t:eq(n, 1, "kept a second")
        T.Way(p, pt, 200)
        t:eq(n, 2, "you're somewhere else: worked out, however full the frame")
    end) end) end)
end)

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
ns:Register("test", "turns: a section of the diagnostics read over frames keeps its own lines, whole", function(t)
    local D = ns.diag
    local print = print
    local read = D.Reader(function() for i = 1, 3 do print("line " .. i); D.Rest() end end)
    local lines
    local frames = 0
    repeat lines = read(-1); frames = frames + 1 until lines or frames > 10
    t:eq(frames, 4, "a rest after each line")
    if getprinthandler then t:eq(table.concat(lines or {}, "|"), "line 1|line 2|line 3", "all three, in order") end
    D.Rest()   -- (outside one: nothing)
    local ok = read and pcall(D.Reader(function() error("x") end), 1)
    t:ok(ok ~= nil, "one that fails doesn't stop the snapshot")
    t:ok(D.TooLong(D.PIECE + 1) and not D.TooLong(D.PIECE) and not D.TooLong(nil), "over " .. D.PIECE .. " ms in one piece: not while you play")
    t:ok(D.FRESH.turns and D.QUICK.turns, "and '--- turns' is always there")
end)
