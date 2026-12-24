-- Self-tests for the route's keep list built a share a frame (26.52.29, Items/RouteKeep.lua). Same harness as
-- Modules/Tests.lua.
--
-- "perf x1 bags: deciding an item: one run took 50 ms or more" (23 Dec 22:53, at the auction house): every price
-- read forgot the verdicts, and the next verdict built the route's keep list again inside it, once in 59 ms.
--
-- The sources a build asks are the test's own (RK.Start's srcs), the clock is the test's own, and the lists as they
-- stood are put back after each test (RK.TestState). Flow's own functions are stood in for (D.Warmed, D.WhenWarm,
-- P.List, P.RefreshShown, the buy log), never a game one.

local _, ns = ...

-- Stands in for several of Flow's own functions (never a game one) for the length of fn.
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

-- The route's lists as they stand, put back after fn (a test's build never stays behind).
local function keepingLists(fn)
    local RK = ns.routeKeep
    local s = RK.TestState()
    local builds, settled = RK.builds, RK.settled
    local ok, err = pcall(fn)
    RK.TestState(s)
    RK.builds, RK.settled = builds, settled
    if not ok then error(err, 0) end
end

local function src(key, wants, cost, clock)
    return { key = key, src = { wants = function()
        clock.t = clock.t + (cost or 0)
        return wants
    end } }
end

ns:Register("test", "route keep: a new auction price keeps the route's list, a bag change builds it again", function(t)
    local RK, D = ns.routeKeep, ns.disposition
    keepingLists(function()
        local list = { [7001] = { n = 3, reason = "a test's dish" } }
        RK.TestState({ last = list, lastAt = GetTime(), lastKey = D.keyGen, lastRoute = RK.Route() })
        local gen, key = D.gen, D.keyGen
        D:Invalidate("prices")
        t:eq(D.gen, gen + 1, "a price forgets the verdicts")
        t:eq(D.keyGen, key, "but not their key")
        t:ok(RK.Wants() == list, "the route's list is the one from before the price")
        t:ok(RK.TestState().build == nil, "and nothing is built again")
        t:ok(RK.Settled(), "it's a whole list of now")
        D:Invalidate()
        t:eq(D.keyGen, key + 1, "a bag change moves the key")
        t:ok(not RK.Settled(), "the list is from before it")
        t:ok(RK.Wants() == list, "a verdict still goes by the last whole list")
        t:ok(RK.TestState().build ~= nil, "and a build is begun for RK's frame, not made inside the verdict")
        t:ok(RK.Due(GetTime() + RK.AGAIN) == false, "one under way isn't begun twice")
    end)
    t:ok(RK.MemoFresh(true, 10, 4, 11, 4, 2), "pure: same key, young: good to go by")
    t:ok(not RK.MemoFresh(true, 10, 4, 13, 4, 2), "too old: not")
    t:ok(not RK.MemoFresh(true, 10, 4, 11, 5, 2), "another key: not")
    t:ok(not RK.MemoFresh(false, 10, 4, 11, 4, 2), "no list: not")
    -- (The potions and food by tier are kept across a price too: BagSweep.lua.)
    local BS = ns.bagSweep
    if BS and BS.Groups then
        local g1 = BS.Groups()
        D:Invalidate("prices")
        t:ok(BS.Groups() == g1, "the potions and food by tier aren't worked out again for a price")
    end
end)

ns:Register("test", "route keep: a route or quest change forgets the list", function(t)
    local RK, D = ns.routeKeep, ns.disposition
    keepingLists(function()
        local list = { [7001] = { n = 3, reason = "a test's dish" } }
        RK.TestState({ last = list, lastAt = GetTime(), lastKey = D.keyGen, lastRoute = RK.Route() })
        t:ok(RK.Settled(), "on the route's step list as it stands: a list of now")
        -- Another step list (the route gathered again after a quest was taken, handed in, or a step added).
        RK.TestState({ last = list, lastAt = GetTime(), lastKey = D.keyGen, lastRoute = {} })
        t:ok(not RK.Settled(), "from another step list: not a list of now")
        t:ok(RK.Wants() == list, "a verdict goes by it meanwhile")
        t:ok(RK.TestState().build ~= nil, "and a build is begun")
        t:ok(RK.TestState().build.route == RK.Route(), "on the step list of now")
    end)
end)

ns:Register("test", "route keep: the list is built a share a frame, and an item on the last list or the new is kept meanwhile", function(t)
    local RK, D = ns.routeKeep, ns.disposition
    keepingLists(function()
        local clock = { t = 0 }
        local function now() return clock.t end
        local old = { [7001] = { n = 3, reason = "the dish the route wanted" }, [7002] = { n = 20, reason = "food" } }
        RK.TestState({ last = old, lastAt = GetTime() - 10, lastKey = D.keyGen, lastRoute = RK.Route() })
        local srcs = {
            src("test a", { { id = 7002, count = 20, reason = "food" } }, 6, clock),
            src("test b", { { id = 7003, count = 1, reason = "a cook step's dish" } }, 6, clock),
            src("test c", nil, 1, clock),
        }
        local b = RK.Start(GetTime(), srcs)
        t:ok(RK.Start() == b, "a second start is the same build")
        t:eq(RK.Step(4, now), false, "one source took the frame's share: not done")
        t:eq(b.i, 2, "one source asked, always at least one")
        local mid = RK.Wants()
        t:ok(mid[7001] ~= nil, "what the last list kept is kept while it's built (it may still want it)")
        t:ok(mid[7002] ~= nil and mid[7003] == nil, "with what's gathered so far")
        local gen, key, builds = D.gen, D.keyGen, RK.builds
        t:eq(RK.Step(4, now), false, "the next frame: the next source")
        t:ok(RK.Wants()[7003] ~= nil, "what it wants is kept from then on")
        t:eq(RK.Step(4, now), true, "then the last, and it's done")
        local whole = RK.Wants()
        t:ok(whole[7001] == nil and whole[7002] ~= nil and whole[7003] ~= nil, "the whole list: the new one alone")
        t:eq(RK.builds, builds + 1, "counted")
        t:eq(D.gen, gen + 1, "it keeps something else: the verdicts are worked out again")
        t:eq(D.keyGen, key, "without moving their key (no build again for it)")
        t:ok(RK.Settled(), "a whole list of now")
    end)
    t:ok(RK.Same({ [1] = { n = 2 } }, { [1] = { n = 2, reason = "x" } }), "pure: the same items and counts are the same")
    t:ok(not RK.Same({ [1] = { n = 2 } }, { [1] = { n = 3 } }), "another count isn't")
    t:ok(not RK.Same({ [1] = { n = 2 } }, { [1] = { n = 2 }, [2] = { n = 1 } }), "another item isn't")
    local e = RK.Either({ [1] = { n = 5, reason = "old" } }, { { { id = 1, count = 8, reason = "new" } }, { { id = 2, count = 1 } } })
    t:ok(e[1].n == 8 and e[2] ~= nil, "pure: either list, at the larger count")
end)

ns:Register("test", "route keep: nothing is sold or posted on a half-built list", function(t)
    local RK, D, V = ns.routeKeep, ns.disposition, ns.vendor
    keepingLists(function()
        local clock = { t = 0 }
        local function now() return clock.t end
        RK.TestState({ last = {}, lastAt = GetTime(), lastKey = D.keyGen, lastRoute = RK.Route() })
        RK.Start(GetTime(), {
            src("test a", nil, 6, clock),
            src("test b", { { id = 7003, count = 1, reason = "a cook step's dish" } }, 6, clock),
        })
        RK.Step(4, now)
        t:ok(RK.Wants()[7003] == nil, "half built: the dish isn't on it yet")
        -- A vendor sale of it: the list is finished there and then, and the dish stays.
        local used = {}
        local q = { items = { { bag = 0, slot = 1, link = "dish", id = 7003 } }, i = 1, sold = {} }
        local what, _, why = V.Step(q, 100, function() return "dish" end, function(bag, slot) used[#used + 1] = bag .. ":" .. slot end, nil, V.StillKept)
        t:eq(what, "kept", "the sale stops: the route keeps it")
        t:eq(#used, 0, "nothing was sold")
        t:ok(type(why) == "string" and why:find("a cook step's dish", 1, true) ~= nil, "and says why: " .. tostring(why))
        t:ok(RK.TestState().build == nil and RK.Settled(), "the list was finished before the sale")
        t:ok(RK.PostKeeps(7003, 1) ~= nil, "a post of it is refused too")
        -- Something the route doesn't keep sells as before.
        local q2 = { items = { { bag = 0, slot = 1, link = "rag", id = 7009 } }, i = 1, sold = {} }
        t:eq(V.Step(q2, 100, function() return "rag" end, function(bag, slot) used[#used + 1] = bag .. ":" .. slot end, nil, V.StillKept), "sent", "what it doesn't keep goes")
    end)
    t:eq(RK.TooFew({ n = 20, reason = "food" }, 40, 20), nil, "pure: posting 20 of 40 leaves the 20 kept")
    t:ok(RK.TooFew({ n = 20, reason = "food" }, 40, 21) ~= nil, "21 would leave too few")
    t:eq(RK.TooFew(nil, 1, 1), nil, "not kept: no reason")
end)

ns:Register("test", "auctions: the Sell list's refresh waits for the bags to be decided again, and skips when nothing shows", function(t)
    local P, D, BL = ns.posting, ns.disposition, ns.buyLog
    if not (P and P.RefreshNow and BL) then t:ok(true, "no posting here") return end
    local waiting, lists, lines = {}, 0, {}
    local warmed = false
    swaps({
        { D, "Warmed", function() return warmed end },
        { D, "WhenWarm", function(fn) waiting[#waiting + 1] = fn return false end },
        { P, "List", function() lists = lists + 1 return {} end },
        { P, "RefreshShown", function() return false end },
        { BL, "Add", function(_, words) lines[#lines + 1] = words end },
    }, function()
        P.refreshWaiting = nil
        t:eq(P.RefreshNow("bags"), nil, "deciding again under way: it waits")
        P.RefreshNow()
        t:eq(lists, 0, "no list made in the frame the prices forgot the verdicts")
        t:eq(#waiting, 1, "one wait, however many ask")
        warmed = true
        waiting[1]()
        t:eq(lists, 1, "once every slot is decided: the list, once")
        t:ok(lines[1] and lines[1]:find("your bags' part done", 1, true) ~= nil, "with the bags' line it waited with: " .. tostring(lines[1]))
        t:eq(P.refreshWaiting, nil, "and the wait is over")
        P.dirty = {}
        t:eq(P.RefreshNow(), nil, "nothing shown, moved or to say: nothing done")
        t:eq(lists, 1, "no list made for it")
    end)
    P.refreshWaiting, P.refreshDue = nil, nil
end)
