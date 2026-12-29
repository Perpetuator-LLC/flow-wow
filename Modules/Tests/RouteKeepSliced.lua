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
        { P, "Later", function(_, fn) fn() end },   -- (26.53.36: no frame to wait for here)
        { BL, "Add", function(_, words) lines[#lines + 1] = words end },
    }, function()
        P.refreshDue, P.refreshBags, P.dirty = nil, nil, {}
        t:eq(P.RefreshNow("bags"), nil, "deciding again under way: it waits")
        P.RefreshNow()
        t:eq(lists, 0, "no list made in the frame the prices forgot the verdicts")
        t:eq(#waiting, 1, "one wait, however many ask")
        warmed = true
        waiting[1]()
        t:eq(lists, 1, "once every slot is decided: the list, once")
        t:ok(lines[1] and lines[1]:find("your bags' part done", 1, true) ~= nil, "with the bags' line it waited with: " .. tostring(lines[1]))
        t:eq(P.refreshDue, nil, "and the wait is over")
        P.dirty = {}
        t:eq(P.RefreshNow(), nil, "nothing shown, moved or to say: nothing done")
        t:eq(lists, 1, "no list made for it")
    end)
    P.refreshBags, P.refreshDue = nil, nil
end)

-- (26.52.36) "bags: the route's keep list: one run took 50 ms or more" (24 Dec 08:42): one source, the Well Fed food
-- pick, asking the game about every priced item in one go.
ns:Register("test", "route keep: a slow source gives a piece a frame, and nothing is judged on half of it", function(t)
    local RK, D = ns.routeKeep, ns.disposition
    local clock = { t = 0 }
    local function now() return clock.t end
    local WANTS = { { id = 7003, count = 1, reason = "a cook step's dish" } }
    local asked = 0
    local function sliced(pieces, failsAt)
        return { key = "test slow", src = {
            wants = function() asked = asked + 1 return WANTS end,
            slices = function()
                local n = 0
                return function()
                    n = n + 1
                    clock.t = clock.t + 5
                    if n == failsAt then error("a test's piece") end
                    if n < pieces then return false end
                    return true, WANTS
                end
            end } }
    end
    keepingLists(function()
        local err = RK.lastErr
        local old = { [7001] = { n = 3, reason = "the dish the route wanted" } }
        local function begin(s)
            RK.TestState({ last = old, lastAt = GetTime() - 10, lastKey = D.keyGen, lastRoute = RK.Route() })
            return RK.Start(GetTime(), { s, src("test after", nil, 0, clock) })
        end
        local b = begin(sliced(3))
        t:eq(RK.Step(4, now), false, "the first piece took the frame's share")
        t:eq(b.i, 1, "the source isn't done")
        t:ok(RK.Wants()[7001] ~= nil and RK.Wants()[7003] == nil, "meanwhile the last whole list holds")
        t:eq(RK.Step(4, now), false, "the second")
        RK.Step(4, now)
        t:eq(b.i, 2, "the third ends it")
        t:ok(RK.Wants()[7003] ~= nil, "and what it wants is kept")
        t:eq(RK.Step(4, now), true, "then the next source, and the list is whole")
        t:ok(RK.Wants()[7003] ~= nil and RK.Wants()[7001] == nil, "the new list alone")
        t:eq(asked, 0, "it was never asked whole")
        -- Before something leaves your bags: all the pieces at once.
        begin(sliced(5))
        RK.Step(4, now)
        local whole = RK.Settle()
        t:ok(RK.TestState().build == nil and whole[7003] ~= nil and whole[7001] == nil, "a sale finishes every piece first")
        -- A piece that fails: the source asked whole, the same answer.
        begin(sliced(3, 2))
        RK.Step(math.huge, now)
        t:eq(asked, 1, "a piece failed: asked whole, once")
        t:ok(RK.Wants()[7003] ~= nil, "with its answer")
        t:ok(tostring(RK.lastErr):find("a test's piece", 1, true) ~= nil, "and the diagnostics say why")
        RK.lastErr = err
        -- No list at all yet (after a /reload): the bags' round of verdicts waits; one item asked for doesn't.
        RK.TestState({ last = old, lastAt = GetTime(), lastKey = D.keyGen, lastRoute = RK.Route() })
        t:eq(RK.FirstWait(), false, "a list is there: no wait")
        RK.TestState({ lastAt = -100, lastKey = -1 })
        RK.Start(GetTime(), { sliced(3) })
        t:eq(RK.FirstWait(), true, "none yet: the round of verdicts waits")
        t:ok(RK.Wants()[7003] ~= nil, "a verdict asked for by itself has it made whole")
        t:eq(RK.FirstWait(), false, "and the wait is over")
    end)
end)

ns:Register("test", "route keep: the Well Fed food pick gathers in pieces, with the same answer as in one go", function(t)
    local XB, N = ns.xpBonus, ns.nav
    local src = ns:Get("routeKeep", "xpbonus")
    local goal = ns:Get("navGoal", "xpbonus")
    t:ok(src and type(src.slices) == "function" and goal and type(goal.slices) == "function", "both sides give pieces")
    local function sorted(list)
        local out = {}
        for _, b in ipairs(list or {}) do out[#out + 1] = b.from .. ":" .. b.id .. ":" .. b.price end
        table.sort(out)
        return table.concat(out, "|")
    end
    -- A clock that has always run out: it stops at every look.
    local tick = 0
    local function late() tick = tick + 10 return tick end
    local function run(fn)
        local step, n = N.Sliced(fn, 1, late), 0
        while n < 20000 do
            n = n + 1
            local done, res = step()
            if done then return res, n end
        end
    end
    XB._FreshBuys(function(forget)
        local whole = XB.Buys()
        forget()
        local pieces, n = run(function(pause) return XB.Buys(nil, pause) end)
        t:eq(sorted(pieces), sorted(whole), "the same food to buy")
        t:ok(#whole == 0 or n > 1, "in " .. tostring(n) .. " pieces")
        local function said(c) return table.concat({ tostring(c.kind), tostring(c.count), tostring(c.have), tostring(c.buy and c.buy.id), tostring(c.recipe and c.recipe.name) }, " ") end
        local a = XB.Choice()
        forget()
        local b = run(function(pause) return XB.Choice(pause) end)
        t:ok(b ~= nil, "the choice in pieces is made")
        t:eq(b and said(b), said(a), "and is the same choice")
    end)
end)
