-- Self-tests for 26.52.47: work done once instead of over and over.
--   * the arrow's search for a trail: "no way there" is kept, and a dear look is not made again each second
--     (Nav.lua N.NoPathKnown, N.LookWait);
--   * the drops a search asks about (Drops.lua D.Allowed);
--   * whether a profession keeps an item: once a verdict (Disposition.lua), by a lookup of the guides;
--   * a tick in "Route includes" gathers the route over frames (Nav.lua N.Ticked).

local _, ns = ...
local with = ns.tests.With

ns:Register("test", "trails: \"no way there\" is kept until the network joins the two (26.52.47)", function(t)
    local N = ns.nav
    local C = 98772   -- (a continent of the test's own)
    local all, ver, had = ns.db.nav.graphs, N.graphVersion[C], N.noPath
    -- 1-2-3 here, 4-5 over there.
    local g = { x = { 0, 10, 20, 500, 510 }, y = { 0, 0, 0, 0, 0 }, adj = { { 2 }, { 1, 3 }, { 2 }, { 5 }, { 4 } } }
    all[C] = g
    local ok, err = pcall(function()
        N.noPath = nil
        local path, _, points = N._astar(C, 1, 4)
        t:ok(path == nil and points == 3, "no way: every point it can reach was looked at: " .. tostring(points))
        path, _, points = N._astar(C, 3, 5)
        t:ok(path == nil and points == 0, "from another of them to another over there: known, nothing looked at")
        t:ok(N._astar(C, 1, 3) ~= nil, "a way within them is still found")
        t:ok(N._astar(C, 4, 5) ~= nil, "and one over there")
        N.noPath = nil
        N._astar(C, 1, 4)
        -- You walk on from 3: the new point is on this side too.
        g.x[6], g.y[6] = 30, 0
        N.NoPathJoin(g, 6, 3)
        g.adj[6], g.adj[3] = { 3 }, { 2, 6 }
        _, _, points = N._astar(C, 6, 4)
        t:eq(points, 0, "the next step of the trail you're walking: still known")
        -- And up to 4.
        N.NoPathJoin(g, 6, 4)
        g.adj[6], g.adj[4] = { 3, 4 }, { 5, 6 }
        path = N._astar(C, 1, 5)
        t:eq(path and #path, 6, "joined: the way is found")
        t:ok(N.NoPathKnown({ g = g, ver = 1, drops = 2, seen = { [1] = true } }, g, 1, 2, 1, 4), "kept for this network")
        t:ok(not N.NoPathKnown({ g = g, ver = 1, drops = 2, seen = { [1] = true } }, g, 2, 2, 1, 4), "not once it was tidied")
        t:ok(not N.NoPathKnown({ g = g, ver = 1, drops = 2, seen = { [1] = true } }, g, 1, 3, 1, 4), "nor after another fall")
        t:ok(not N.NoPathKnown({ g = g, ver = 1, drops = 2, seen = { [1] = true } }, {}, 1, 2, 1, 4), "nor for another network")
    end)
    all[C], N.graphVersion[C], N.noPath = nil, ver, had
    N._ForgetGrid(C)
    if not ok then error(err, 0) end
end)

ns:Register("test", "arrow: a dear look for a trail isn't made again each second (26.52.47)", function(t)
    local N = ns.nav
    local W = function(last, key, cont, gen, now) return N.LookWait(last, key, cont, gen, now) end
    local dear = { key = "a", cont = 1, gen = 4, at = 100, points = 3000 }
    t:near(W(dear, "a", 1, 4, 101), 3000 / N.LOOK_PER - 1, 0.001, "3,000 points looked at: some seconds until the next look")
    t:eq(W(dear, "a", 1, 4, 100 + N.LOOK_MAX), 0, "then again")
    t:ok(W({ key = "a", cont = 1, gen = 4, at = 100, points = 1e6 }, "a", 1, 4, 100) <= N.LOOK_MAX, "never longer than N.LOOK_MAX")
    t:eq(W({ key = "a", cont = 1, gen = 4, at = 100, points = 30 }, "a", 1, 4, 101), 0, "a cheap one: each second, as before")
    t:eq(W(dear, "b", 1, 4, 101), 0, "another step: at once")
    t:eq(W(dear, "a", 0, 4, 101), 0, "another continent: at once")
    t:eq(W(dear, "a", 1, 5, 101), 0, "the network changed: at once")
    t:eq(W(nil, "a", 1, 4, 101), 0, "no look yet: at once")
    t:ok(N.LOOK_MAX <= 15, "short enough to catch a trail you walk up to")
end)

ns:Register("test", "drops: the quick answer for a short join is the one a full look gives (26.52.47)", function(t)
    local D = ns.drops
    local cells = D.Grid({ { 0, 0, 20, 0, 1.3, 1, 0 }, { 300, 300, 300, 330, 2, 1, 0 } })
    local yes, no = 0, 0
    for _, a in ipairs({ { 20, 0 }, { 0, 0 }, { 10, 5 }, { 300, 330 }, { 300, 300 }, { 900, 900 } }) do
        for dx = -40, 40, 20 do
            for dy = -40, 40, 20 do
                local bx, by = a[1] + dx, a[2] + dy
                local want = not (D.Blocks(a[1], a[2], bx, by, { 0, 0, 20, 0, 1.3, 1, 0 })
                    or D.Blocks(a[1], a[2], bx, by, { 300, 300, 300, 330, 2, 1, 0 }))
                if want then yes = yes + 1 else no = no + 1 end
                if D.Allowed(cells, a[1], a[2], bx, by) ~= want then
                    t:ok(false, string.format("from %d, %d to %d, %d", a[1], a[2], bx, by))
                end
            end
        end
    end
    t:ok(yes > 0 and no > 0, "both kinds were tried: " .. yes .. " allowed, " .. no .. " not")
end)

ns:Register("test", "bags: whether a profession keeps an item is worked out once a verdict (26.52.47)", function(t)
    local D, L = ns.disposition, ns.leftovers
    local rule = ns:Get("disposition", "professionMaterial")
    -- A material the guides take, so there's something to say.
    local id
    for _, g in ns:Each("profGuide") do
        for _, s in ipairs(g.steps or {}) do id = id or next(s.mats or {}) end
    end
    t:ok(id ~= nil, "a guide's material")
    local asked = 0
    local uses = D.GuideUses
    with(D, "GuideUses", function(i) asked = asked + 1 return uses(i) end, function()
        local item = { id = id, name = "Test Material", classID = 7, subclassID = 5, memo = {} }
        local first = rule.check(item)
        local keeps = L.ProfessionKeeps(item, rule)
        t:eq(asked, 1, "three rules ask, one looks")
        t:ok(rawequal(rule.check(item), first), "the same answer each time")
        t:eq(keeps, first ~= nil and first.action == "keep", "read the same by the others")
        item.memo = nil
        rule.check(item)
        t:eq(asked, 2, "asked outside a verdict: worked out afresh")
    end)
    -- The lookup says what the guides say.
    local bad = 0
    for prof, g in ns:Each("profGuide") do
        for _, s in ipairs(g.steps or {}) do
            for mid in pairs(s.mats or {}) do
                local found = false
                for _, u in ipairs(D.GuideUses(mid)) do found = found or u[1] == prof end
                if not found then bad = bad + 1 end
            end
        end
    end
    t:eq(bad, 0, "every guide's materials are in the lookup")
    t:eq(#D.GuideUses(-1), 0, "no guide takes it: none")
    t:eq(#D.GuideUses(nil), 0, "nothing: none")
end)

ns:Register("test", "route: a tick in Route includes gathers over frames, not in the click (26.52.47)", function(t)
    local N = ns.nav
    local nav = ns.db.nav
    local whole = 0
    local kinds, custom, profs = {}, {}, nav.professions
    for k, v in pairs(nav.kinds or {}) do kinds[k] = v end
    for k, v in pairs(nav.focusKinds or {}) do custom[k] = v end
    with(nav, "kinds", kinds, function() with(nav, "focusKinds", custom, function() with(N, "Collect", function() whole = whole + 1 end, function()
        local on = N:Includes("professions")
        with(N, "GatherNow", function() return "now" end, function()
            N:SetKind("professions", not on)
            t:eq(N:Includes("professions"), not on, "ticked at once")
            t:eq(whole, 0, "the route follows over the next frames")
            t:ok(N.Busy == nil or N.Busy(), "and says it's being worked out")
        end)
        with(N, "GatherNow", function() return "later" end, function() N:SetKind("professions", on) end)
        t:eq(whole, 0, "in a fight too, where a gathering nobody asked for waits (26.53.55)")
        t:ok(N.Busy == nil or N.Busy(), "it's under way there as well")
    end) end) end)
    nav.professions = profs
end)

ns:Register("test", "settings: a tick's window by the start of its words is looked up once, and again when the list grows (26.52.47)", function(t)
    local by = ns.settings._ByPrefix
    local list = { { "The arrow", "arrow" }, { "The", "tracker" } }
    t:eq(by(list, "The arrow's size"), "arrow", "the first that fits")
    t:eq(by(list, "The arrow's size"), "arrow", "the same when asked again")
    t:eq(by(list, "Sounds"), nil, "none fits")
    t:eq(by(list, "Sounds"), nil, "none, asked again")
    list[3] = { "Sound", "sounds" }
    t:eq(by(list, "Sounds"), "sounds", "a new entry counts at once")
    t:eq(by(list, nil), nil, "no words: none")
    t:eq(by({ { "The", "other" } }, "The arrow's size"), "other", "another list has its own answers")
end)

ns:Register("test", "improvements: switching the button on or off doesn't ask every advisor again (26.52.47)", function(t)
    local Adv = ns.advisor
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local asked, painted, was = 0, 0, Adv.listed
    with(ns.db.advisor, "enabled", Adv.Enabled(), function()
    with(Adv, "Collect", function() asked = asked + 1 return {} end, function()
    with(Adv, "Paint", function() painted = painted + 1 end, function()
        Adv.listed = true
        Adv.SetEnabled(false); Adv.SetEnabled(true)
        t:ok(asked == 0 and painted == 2, "drawn again from the list it has")
        Adv.listed = nil
        with(Adv, "Refresh", function() asked = asked + 1 end, function() Adv.SetEnabled(true) end)
        t:eq(asked, 1, "no list yet: gathered")
    end) end) end)
    Adv.listed = was
end)
