-- Self-tests for 26.52.38: what the diagnostics of 24 Dec 09:25 still showed. Same harness as Modules/Tests.lua;
-- only Flow's own functions are stood in for, and what a test touches is put back.

local _, ns = ...

local with = ns.tests.With

-- 24 Dec 08:50, at Thunder Bluff's flight master: "Fly from Thunder Bluff to Ratchet: direct: the trail ends here
-- (after path: a trail you've walked; about 0 yd away)", the one flip since 26.52.7's margin and hold.
ns:Register("test", "route: a short trail no different from straight isn't taken, one round a corner is (26.52.38)", function(t)
    local N, RW = ns.nav, ns.routeWatch
    t:ok(N.TRAIL_SHORT / 7 > RW.HOW_SECS, "a trail as long as the limit takes longer to walk than a flip's window")
    t:eq(N.TrailTellsNothing(24, 13, "direct"), true, "13 yd straight, 24 by the trail's points: straight stays")
    t:eq(N.TrailTellsNothing(60, 50, "direct"), true, "60 against 50: straight stays")
    t:eq(N.TrailTellsNothing(80, 30, "direct"), false, "80 against 30: the way in is round the other side, taken")
    t:eq(N.TrailTellsNothing(200, 190, "direct"), false, "a long one: taken, it leads for a while")
    t:eq(N.TrailTellsNothing(24, 13, nil), false, "nothing chosen for the step yet: as before")
    t:eq(N.TrailTellsNothing(24, 13, "path"), false, "on a trail already: as before")
    t:eq(N.TrailTellsNothing(24, 13, "entrance"), false, "through the way in: as before")
end)

ns:Register("test", "route: a new step isn't led along the last step's trail (26.52.38)", function(t)
    local N = ns.nav
    local all, C = ns.db.nav.graphs, 98772   -- (a continent of the test's own)
    local kept, ver, paths, why0 = N._Route(), N.graphVersion[C], ns.db.nav.arrowPaths, N.howWhy
    local ok, err = pcall(function()
        ns.db.nav.arrowPaths = true
        local g = { x = {}, y = {}, adj = {} }
        for i = 1, 30 do
            g.x[i], g.y[i], g.adj[i] = (i - 1) * 10, 0, {}
            if i > 1 then table.insert(g.adj[i], i - 1); table.insert(g.adj[i - 1], i) end
        end
        all[C] = g
        N._ForgetGrid(C)
        local old = { goalKey = "test:last", cont = C, nodes = {}, idx = 1, gen = N.graphVersion[C] or 0, xs = g.x }
        for i = 1, 30 do old.nodes[i] = i end
        -- Twice in a moment: the second call is within the second in which no trail is looked for.
        local p, pt = { cont = C, wx = 0, wy = 0 }, { cont = C, wx = 600, wy = 150 }
        for k = 1, 2 do
            N._Route(true, old)
            local x, y, how = N._steerTo(p, pt, 618, "test:new" .. k, false)
            t:eq(how, "direct", "look " .. k .. ": no trail goes there, so straight at it")
            t:ok(x == 600 and y == 150, "look " .. k .. ": at the new step, not along the old trail (" .. tostring(x) .. ", " .. tostring(y) .. ")")
            t:ok(N._Route() ~= old, "look " .. k .. ": the old trail is let go")
        end
    end)
    all[C] = nil
    N._ForgetGrid(C)
    N._Route(true, kept)
    N.graphVersion[C], ns.db.nav.arrowPaths, N.howWhy = ver, paths, why0
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "route: a flip's record says why the way was straight to begin with (26.52.38)", function(t)
    local RW = ns.routeWatch
    t:eq(RW.FlipWhy("direct", "the trail ends here", "path", "a trail you've walked", 3, "no trail near you"),
        "direct: the trail ends here (after path: a trail you've walked; before that direct: no trail near you; about 0 yd away)", "all three")
    t:eq(RW.FlipWhy("direct", "close by", "path", "x", 3, "close by"), "direct: close by (after path: x; about 0 yd away)", "the same reason isn't said twice")
end)

ns:Register("test", "perf: a hitch on Flow Problems says its slowest part (26.52.38)", function(t)
    local P, noted = ns.perf, {}
    with(ns.problems, "Note", function(kind, where, text)
        noted = { kind = kind, where = where, text = text, slow = "an old one" }
        return noted
    end, function()
        P.Watch({ ["gather: a test's row"] = { max = 62, parts = { Cooking = { max = 14 }, ["First Aid"] = { max = 48 } } } })
        t:eq(noted.slow, "First Aid, 48 ms of 62", "which part, and how much of it")
        t:ok(noted.text and not noted.text:find("First Aid", 1, true), "not in the words the problem is counted by: " .. tostring(noted.text))
        P.Watch({ ["gather: another test's row"] = { max = 70 } })
        t:eq(noted.slow, nil, "no parts timed: nothing said, and no old part left standing")
    end)
    local lines = table.concat(ns.problems.LinesOf({ { kind = "perf", where = "x", text = "y", slow = "First Aid, 48 ms of 62" } }), "\n")
    t:ok(lines:find("its slowest part, the last time: First Aid, 48 ms of 62", 1, true) ~= nil, "and the diagnostics list it: " .. lines)
end)

ns:Register("test", "skill plan: an item's sellers are read from the quest data once a session (26.52.38)", function(t)
    local SP, Q = ns.skillPlan, ns.quests
    local questie = ns:Get("questSource", "questie")
    local reads, ready = 0, false
    local item = -98773   -- (no item of the game's)
    with(questie, "available", function() return ready end, function()
        with(Q, "QuestieGet", function(_, what, id)
            reads = reads + 1
            if what == "GetItem" then return id == item and { vendors = { 1, 2, 3 } } or nil end
            if id == 3 then return { name = "Nowhere" } end   -- (no place known)
            return { name = "Seller " .. id, spawns = { [1] = { { 10, 10 } } }, friendlyToFaction = id == 1 and "A" or "H" }
        end, function()
            local s = SP.SellersOf(item)
            t:eq(#s, 2, "two with a place")
            t:ok(s[1].name == "Seller 1" and s[1].faction == "A" and s[2].faction == "H", "whose side each is on is kept, not decided")
            t:eq(reads, 4, "the item and its three sellers")
            SP.SellersOf(item)
            t:eq(reads, 8, "the quest data still loading: read again, nothing kept")
            ready = true
            SP.SellersOf(item)
            local n = reads
            t:ok(SP.SellersOf(item) == SP.SellersOf(item), "ready: the same list each time")
            t:eq(reads, n, "and not read again")
            t:eq(#SP.SellersOf(item - 1), 0, "an item the data doesn't have: no sellers")
            t:eq(SP.sellers[item - 1], nil, "and not kept")
        end)
    end)
    SP.sellers[item] = nil
end)
