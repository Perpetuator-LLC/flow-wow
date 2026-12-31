-- Self-tests for the work that waits inside a dungeon or a raid (26.53.32, InsidePause.lua). Same harness as Modules/Tests.lua.
--
-- "We don't want to be doing calculations etc while the user is in a dungeon or raid": Flow used 66.8 ms of every second in
-- Razorfen Downs, much of it for a route that can't be shown in there. Each test says where you are with ns.inside.stand;
-- only Flow's own functions are stood in for, never a game one.

local _, ns = ...

local DUNGEON = { kind = "party", name = "A Test's Dungeon", difficulty = 1, id = 999901 }
local RAID = { kind = "raid", name = "A Test's Raid", difficulty = 9, id = 999902 }
local BG = { kind = "pvp", name = "A Test's Field", difficulty = 0, id = 999903 }

-- tbl[name] = value for each { tbl, name, value } while fn runs. (A value of "nil" is written as false in the list.)
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
-- These fields as they are, put back after fn.
local function keeping(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]] end
    local ok, err = pcall(fn)
    for i, s in ipairs(list) do s[1][s[2]] = was[i] end
    if not ok then error(err, 0) end
end

ns:Register("test", "inside pause: a dungeon and a raid, not a battleground, not with the tick off", function(t)
    local W, I = ns.insidePause.Why, ns.inside
    t:eq(W(true, "party", nil), "in a dungeon", "a dungeon")
    t:eq(W(true, "raid", nil), "in a raid", "a raid")
    t:eq(W(true, "pvp", nil), nil, "a battleground: you have a position there, lite mode as before")
    t:eq(W(true, "arena", nil), nil, "an arena: too")
    t:eq(W(false, "none", nil), nil, "outside, in a raid group or not")
    t:eq(W(true, "party", false), nil, "the tick off: nothing waits")
    swaps({ { ns.db.perf, "lite", nil } }, function()
        t:eq(ns.Paused(), nil, "a test begins outside")
        I.stand = DUNGEON
        t:eq(ns.Paused(), "in a dungeon", "the place changed: asked again at once")
        I.stand = BG
        t:eq(ns.Paused(), nil, "a battleground")
    end)
end)

ns:Register("test", "inside pause: a job of the outside waits; one that has something to put away runs once more", function(t)
    local IP, I = ns.insidePause, ns.inside
    local plain, last = IP.Gate("a test's job", true), IP.Gate("a test's other job", "last")
    swaps({ { ns.db.perf, "lite", nil } }, function()
        t:eq(plain(), false, "outside it runs")
        t:eq(last(), false, "and so does the other")
        I.stand = DUNGEON
        t:eq(plain(), true, "inside it waits")
        t:eq(last(), false, "the other runs once, to put away what it shows")
        t:eq(last(), true, "and then waits")
        t:eq(last(), true, "for as long as you're in there")
        I.stand = I.OUTSIDE
        t:eq(plain(), false, "out again: both run")
        t:eq(last(), false, "the other too")
        I.stand = RAID
        t:eq(last(), false, "in the next one: once more")
        t:eq(last(), true, "and it waits")
    end)
    t:ok(IP.IsRow("a test's job"), "its row is one that should wait")
    t:ok(IP.IsRow("gather: pickups"), "so is a step source")
    t:ok(not IP.IsRow("rotation: choosing the spell"), "your rotation isn't")
    IP.rows["a test's job"], IP.rows["a test's other job"] = nil, nil
end)

ns:Register("test", "inside pause: no route is gathered in there, and what you tick is gathered when you're out", function(t)
    local N, I = ns.nav, ns.inside
    keeping({ { N, "litePending" }, { N, "heldSince" } }, function()
        swaps({ { ns.db.perf, "lite", nil } }, function()
            I.stand = DUNGEON
            N.litePending = nil
            local before = N._Goals()
            N:Collect()
            t:ok(N._Goals() == before, "asked for there and then: the steps stay those you went in with")
            t:eq(N.litePending, true, "and it's owed")
            t:eq(N.GatherNow(), "later", "a gathering a few steps a frame waits too")
            N.liteGatherAt, before = -1000, N.liteGatherAt
            t:eq(N.GatherNow(), "later", "however long ago the last one was")
            N.liteGatherAt = before
        end)
    end)
end)

ns:Register("test", "inside pause: coming out asks for one gathering, and the step you had stays until it's in", function(t)
    local IP, N, I = ns.insidePause, ns.nav, ns.inside
    local stay = IP._Stay()
    keeping({ { N, "cameOutAt" }, { N, "litePending" }, { IP, "since" }, { ns.disposition, "partial" }, { ns.advisor, "owed" }, { ns.routeSettle, "pending" } }, function()
        swaps({ { ns.db.perf, "lite", nil } }, function()
            IP._Stay(false)
            IP.since, N.cameOutAt, ns.disposition.partial, ns.advisor.owed = nil, nil, nil, false
            I.stand = DUNGEON
            t:eq(IP.Check(1000), "came", "in")
            t:eq(IP.since, 1000, "since then")
            t:eq(IP.Check(1040), nil, "a wing further: still in")
            t:eq(IP._Stay().name, "A Test's Dungeon", "what the stay costs is counted")
            I.stand = I.OUTSIDE
            t:eq(IP.Check(1000), "went", "out")
            t:ok(N.cameOutAt ~= nil, "the steps are asked for again")
            t:eq(IP.Check(1000), nil, "once")
            t:eq(IP._Stay(), nil, "the stay is over")
        end)
    end)
    IP._Stay(stay or false)
    t:ok(N.Awaits(100, 101), "a second later: the plan waits for the steps")
    t:ok(not N.Awaits(nil, 101), "they're in: it doesn't")
    t:ok(not N.Awaits(100, 100 + N.AWAIT), "never longer than this")
end)

ns:Register("test", "inside pause: the step you were heading for is still promised when you're out", function(t)
    local LP, RW, B, N, RS = ns.loginPromise, ns.routeWatch, ns.beside, ns.nav, ns.routeSettle
    keeping({ { RW, "loadedAt" }, { RW, "since" }, { RW, "trip0" }, { B, "loadedAt" }, { B, "owed" }, { N, "loadedAt" }, { N, "trip" },
        { LP, "login" }, { RS, "pending" } }, function()
        N.trip, B.owed = nil, nil
        LP.login = { key = "t:1", at = 500 }
        RW.trip0 = { key = "t:1", t = 480 }
        local nav = { trip = { key = "t:1", till = 900 }, arrivedHold = { key = "t:1", at = 450 } }
        t:ok(LP.CameOut(nav, 1800) >= 1, "half an hour inside: the holds move on")
        t:eq(nav.trip.till, 2700, "the step you set off for is held as long as it had left")
        t:eq(LP.login.at, 2300, "the login's promise too")
        t:eq(RW.trip0.t, 2280, "and the promise the route is watched by")
        t:eq(LP.CameOut(nav, 0), 0, "no time inside: nothing moves")
        t:eq(nav.trip.till, 2700, "as it was")
    end)
end)

ns:Register("test", "inside pause: what a stay cost, and what ran though it should have waited", function(t)
    local IP = ns.insidePause
    local from = { ["rotation: a test"] = { 100, 50, 10 }, ["gather: a test"] = { 4, 40, 8 } }
    local to = { ["rotation: a test"] = { 1100, 850, 2010 }, ["gather: a test"] = { 6, 60, 12 }, ["route: order steps"] = { 1, 30, 1 },
        ["test: a test"] = { 1, 500, 5 }, ["idle"] = { 0, 0, 0 } }
    local c = IP.Cost(from, to, 100, IP.IsRow, { ["route: order steps"] = 1 })
    t:near(c.ms, 8.5, 0.001, "850 ms in 100 s, the self-tests apart")
    t:near(c.kb, 20.05, 0.001, "and the garbage")
    t:near(c.tests, 500, 0.001, "the self-tests' own")
    t:eq(c.top[1].name, "rotation: a test", "the dearest first")
    t:eq(#c.ran, 1, "one job ran that should have waited (the other was meant to)")
    t:eq(c.ran[1].name, "gather: a test", "this one")
    t:eq(c.ran[1].n, 2, "twice")
    local s = { name = "A Test's Dungeon", kind = "party", t = 0, cost = c, on = true }
    local text = table.concat(IP.StayLines(s), "\n")
    t:ok(text:find("8.5 ms a second", 1, true) ~= nil, "said: " .. text)
    t:ok(text:find("! ran though it should have waited: gather: a test 2x", 1, true) ~= nil, "and which")
    c.ran = {}
    t:ok(table.concat(IP.StayLines(s), "\n"):find("(none ran)", 1, true) ~= nil, "none: said so")
    s.on = false
    t:ok(table.concat(IP.StayLines(s), "\n"):find("easing off is turned off", 1, true) ~= nil, "the tick off: said")
    -- /flow perf reset in there: the counts begin again.
    c = IP.Cost({ a = { 10, 100, 0 } }, { a = { 2, 20, 0 } }, 10, IP.IsRow)
    t:near(c.ms, 2, 0.001, "fewer runs than before: all of them are since the reset")
    -- What runs under a self-test is kept apart by the timing itself.
    local snap = IP.Snap({ a = { calls = 5, total = 50, kb = 9, test = { calls = 2, total = 30, kb = 4 } } })
    t:eq(snap.a[1], 3, "a row's runs without the self-tests'")
    t:near(snap.a[2], 20, 0.001, "and its time")
    t:runs("the lines of /flow perf", IP.Lines)
end)

ns:Register("test", "inside pause: a loot decides only its own item again, and a fight holds it", function(t)
    local D, I = ns.disposition, ns.inside
    local bags = { { 0, 1, "|Hitem:999911:|h[Cloth]|h", 5 }, { 0, 2, "|Hitem:999912:|h[Ore]|h", 1 }, { 1, 1, "|Hitem:999911:|h[Cloth]|h", 20 } }
    local function key(b) return b[3] .. ":" .. b[1] .. ":" .. b[2] end
    local function fill() wipe(D._cache); for _, b in ipairs(bags) do D._cache[key(b)] = { action = "keep" } end end
    keeping({ { D, "partial" } }, function()
        swaps({ { ns.db.perf, "lite", nil },
            { D, "EachBagItem", function(_, fn) for _, b in ipairs(bags) do fn(b[1], b[2], b[3]) end end },
            { D, "CountAt", function(bag, slot) for _, b in ipairs(bags) do if b[1] == bag and b[2] == slot then return b[4] end end end } }, function()
            fill()
            t:eq(D.Changed("BAG_UPDATE_DELAYED"), "all", "outside every verdict is forgotten, as ever")
            t:eq(next(D._cache), nil, "all of them")
            I.stand = DUNGEON
            t:eq(D.Changed("BAG_UPDATE_DELAYED"), "all", "the first change inside: there's nothing to compare with")
            fill()
            t:eq(D.Changed("BAG_UPDATE_DELAYED"), "none", "nothing moved: nothing is decided again")
            bags[1][4] = 9
            t:eq(D.Changed("BAG_UPDATE_DELAYED"), "some", "some cloth looted")
            t:eq(D._cache[key(bags[1])], nil, "its stack is decided again")
            t:eq(D._cache[key(bags[3])], nil, "and the other stack of it: how many are kept counts both")
            t:ok(D._cache[key(bags[2])] ~= nil, "the ore's verdict stays")
            t:eq(D.partial, true, "the rest is owed")
            fill()
            local gone = table.remove(bags, 2)
            t:eq(D.Changed("BAG_UPDATE_DELAYED"), "some", "the ore is gone")
            t:eq(D._cache[key(gone)], nil, "and so is its verdict")
            t:eq(D.Changed("SKILL_LINES_CHANGED"), "later", "a weapon skill went up: not in there")
            t:ok(next(D._cache) ~= nil, "(the cloth's verdicts stand)")
            t:eq(D.Whole(), true, "before a sale, and once you're out: everything")
            t:eq(next(D._cache), nil, "all decided again")
            t:eq(D.Whole(), false, "once")
            I.stand = I.OUTSIDE
            D.Changed("BAG_UPDATE_DELAYED")   -- (what the test's bags held is forgotten)
        end)
    end)
    t:eq(D.WarmHolds("in a dungeon", true), true, "a fight in there: the bags wait for its end")
    t:eq(D.WarmHolds("in a dungeon", false), false, "after it: a few a frame")
    t:eq(D.WarmHolds(nil, true), false, "outside: as before")
end)

ns:Register("test", "inside pause: Flow Improvements waits, but answers when you ask", function(t)
    local Adv, I = ns.advisor, ns.inside
    local n = 0
    keeping({ { Adv, "owed" } }, function()
        swaps({ { ns.db.perf, "lite", nil }, { Adv, "Gather", function() n = n + 1 return true end } }, function()
            Adv:Refresh()
            local calm = n   -- (0 in a fight: it never runs in one)
            I.stand = DUNGEON
            t:eq(Adv:Refresh() or false, false, "by itself: not in a dungeon")
            t:eq(n, calm, "nothing is gathered")
            if calm == 1 then
                t:eq(Adv.owed, true, "it's owed when you're out")
                Adv:Refresh(true)
                t:eq(n, 2, "the list opened: gathered")
                t:eq(Adv.owed, false, "and nothing is owed")
            end
        end)
    end)
end)

ns:Register("test", "perf: a job that looks a few times a second costs nothing in the frames between", function(t)
    -- (A frame with room: the self-tests' own is full, and a full one is let by, tests "turns: what comes round ...".)
    ns.tests.With(ns.turns, "Full", function() return false end, function()
    local f, runs, got = CreateFrame("Frame"), 0, 0
    local soon = ns.perf.SetOnUpdate(f, function(_, dt) runs, got = runs + 1, dt end, 0.2)
    local tick = f:GetScript("OnUpdate")
    f:SetScript("OnUpdate", nil)
    tick(f, 0.1)
    t:eq(runs, 0, "a tenth of a second: not yet")
    tick(f, 0.15)
    t:eq(runs, 1, "a quarter: once")
    t:near(got, 0.25, 0.001, "told how long it was")
    tick(f, 0.01)
    t:eq(runs, 1, "and it counts from there")
    soon()
    tick(f, 0.01)
    t:eq(runs, 2, "asked to look now: the next frame, not a fifth of a second later")
    tick(f, 0.01)
    t:eq(runs, 2, "once")
    local gap = math.huge
    ns.perf.SetOnUpdate(f, function() runs = runs + 1 end, function() return gap end)
    tick = f:GetScript("OnUpdate")
    f:SetScript("OnUpdate", nil)
    tick(f, 5)
    t:eq(runs, 2, "nothing to look at: never")
    gap = 0.05
    tick(f, 0.01)
    t:eq(runs, 3, "something is: at once")
    end)
end)
