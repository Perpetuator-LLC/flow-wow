-- Self-tests for the hitches of 0.35.924 (0.35.930): work that took 50 ms and more in one frame, now
-- spread over frames or made smaller. Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- anything they touch is put back.
--   bags: marks on the slots    the bank's slots, 53.7 ms        -> a few slots each frame (B.Drain)
--   trails: joining walked tracks   100 ms and more              -> a job, a slice each frame (N.TidyJob)
--   event AUCTION_HOUSE_SHOW    190 ms, FlowPrices' 9.4 MB read  -> the history saved packed (AH.Pack)
--   gather: banker              up to 67 ms                      -> the bag look in two later frames

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

ns:Register("test", "hitches: the bags' and bank's slots are painted a few each frame (0.35.930)", function(t)
    local B = ns.bagIcons
    t:ok(B and B.Drain and B.Waiting, "the queue is there")
    if not (B and B.Drain) then return end
    -- Five slots, 4 values each; the clock moves 1 ms each time it's read.
    local list, seen = {}, {}
    for i = 1, 5 do list[#list + 1], list[#list + 2], list[#list + 3], list[#list + 4] = "b" .. i, i, i * 10, false end
    local now = 0
    local function clock() now = now + 1 return now end
    local function paint(b, bag, slot, inBank) seen[#seen + 1] = { b, bag, slot, inBank } end
    local i = B.Drain(list, 1, #list, 2, clock, paint)
    t:eq(#seen, 2, "a budget of 2 ms: two slots this frame")
    t:eq(i, 9, "the next frame starts at the third")
    t:eq(seen[2] and seen[2][1], "b2", "in order")
    t:eq(seen[2] and seen[2][3], 20, "with its bag and slot")
    i = B.Drain(list, i, #list, 0, clock, paint)
    t:eq(#seen, 3, "no time left at all: still one a frame, never none")
    i = B.Drain(list, i, #list, 100, clock, paint)
    t:eq(#seen, 5, "the rest")
    t:ok(i > #list, "and it's done")
    t:eq(B.Drain(list, i, #list, 100, clock, paint), i, "nothing left: nothing painted")
    t:eq(#seen, 5, "nothing painted twice")
    t:ok(B.SLOT_MS > 0 and B.SLOT_MS <= 10, "a frame's share is a few ms: " .. tostring(B.SLOT_MS))
    t:ok(B.Waiting() >= 0, "how many wait is known")
end)

ns:Register("test", "hitches: joining walked tracks runs a slice each frame and comes out the same (0.35.930)", function(t)
    local N = ns.nav
    t:ok(N and N.TidyJob and N.ConvergeInPlace, "the job is there")
    if not (N and N.TidyJob) then return end
    local all = ns.db.nav.graphs
    local A, B = 98768, 98769
    local function net()
        -- Two tracks walked side by side, 3 yd apart along, 2 yd across: they join into one.
        local g = { x = {}, y = {}, adj = {}, w = {} }
        for k = 1, 2 do
            for i = 1, 150 do
                local n = #g.x + 1
                g.x[n], g.y[n], g.w[n] = i * 3, (k - 1) * 2, k
                g.adj[n] = {}
                if i > 1 then table.insert(g.adj[n], n - 1); table.insert(g.adj[n - 1], n) end
            end
        end
        g.added = 300
        return g
    end
    local verA, verB, told = N.graphVersion[A], N.graphVersion[B], N.fullTold[B]
    local ms = N.TIDY_MS
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function()
        with(ns.perf, "Idle", function() end, function()
            all[A], all[B] = net(), net()
            local stA = N.ConvergeInPlace(A)   -- (the radius the job uses: yours)
            N.TIDY_MS = 0   -- (stops at every chance it has)
            local step, steps, done, okJ, st = N.TidyJob(B), 0, false, nil, nil
            local during
            while not done and steps < 10000 do
                done, okJ, st = step()
                steps = steps + 1
                if steps == 1 then during = N.tidying end
            end
            N.TIDY_MS = ms
            t:ok(done and okJ, "the job finished: " .. tostring(okJ and "" or st))
            t:ok(steps > 1, "over several frames: " .. steps)
            t:eq(during, B, "while it ran, walking there wasn't recorded")
            t:eq(N.tidying, nil, "and is again once it's done")
            t:eq(st and st.outcome, stA and stA.outcome, "the same outcome as all at once: " .. tostring(stA and stA.outcome))
            t:eq(#all[B].x, #all[A].x, "the same number of points: " .. #all[A].x)
            local same = true
            for i = 1, #all[A].x do
                if all[A].x[i] ~= all[B].x[i] or all[A].y[i] ~= all[B].y[i] then same = false end
            end
            t:ok(same, "at the same places")
            t:ok(#all[A].x < 300, "and the tracks did join")
            -- Anywhere but the job it never stops (a coroutine of someone else's included).
            all[B] = net()
            local co = coroutine.create(function() return N.ConvergeInPlace(B) end)
            N.TIDY_MS = 0
            local okC = coroutine.resume(co)
            N.TIDY_MS = ms
            t:ok(okC and coroutine.status(co) == "dead", "outside the job: all at once")
        end)
        end)
    end)
    N.TIDY_MS = ms
    N.tidying = nil
    all[A], all[B] = nil, nil
    N.graphVersion[A], N.graphVersion[B], N.fullTold[B] = verA, verB, told
    t:ok(ok, "ran: " .. tostring(err or ""))
end)

ns:Register("test", "hitches: the price history is saved packed and unpacks when an item is read (0.35.930)", function(t)
    local AH = ns.auction
    t:ok(AH and AH.Pack and AH.Unpack and AH.PackEntry, "packing is there")
    if not (AH and AH.Pack) then return end
    t:eq(AH.Pack({ 1794780930, 1500, 1794791821, 3099 }), "1794780930,1500,1794791821,3099", "a list as one string")
    local back = AH.Unpack("1794780930,1500,1794791821,3099")
    t:eq(#back, 4, "and back")
    t:eq(back[4], 3099, "as numbers")
    t:eq(#AH.Unpack(""), 0, "an empty list")
    t:eq(#AH.Unpack(nil), 0, "nothing")
    -- An entry as it's saved, and read again.
    local e = { price = 1474, at = 100, h = { 10, 1500, 20, 1400 }, f = { 20, 1400 } }
    AH.PackEntry(e)
    t:eq(rawget(e, "h"), nil, "saved without the list")
    t:eq(rawget(e, "hs"), "10,1500,20,1400", "but packed")
    t:eq(rawget(e, "fs"), "20,1400", "both lists")
    t:eq(e.h and e.h[3], 20, "asked for, it unpacks")
    t:eq(rawget(e, "hs"), nil, "and isn't kept twice")
    t:eq(e.f and #e.f, 2, "the other one too")
    -- An entry read from the file (no metatable yet), the way LoadHistory finds it.
    local root = { ["-Horde"] = { [7] = { price = 5, at = 1, hs = "1,5" }, [8] = { price = 6, at = 2, h = { 2, 6 } } } }
    t:eq(AH.UnpackedAll(root), 2, "every entry gone over")
    local r7 = root["-Horde"][7]
    t:eq(r7.h and r7.h[2], 5, "a packed one reads as before")
    t:eq(r7.f, nil, "a list it hasn't: nothing")
    -- Recorded into, and merged: the lists as before.
    AH.Record(root["-Horde"], 7, 4, 10000)
    t:eq(#r7.h, 4, "a look recorded into an unpacked entry")
    local m = AH.MergeEntry(AH.PackEntry({ price = 9, at = 50, h = { 1, 9 } }), AH.PackEntry({ price = 3, at = 60, h = { 5000, 3 } }))
    t:eq(m.h and #m.h, 4, "two packed entries merge their lists")
    t:eq(m.price, 3, "the newer price stands")
    -- As you log out: all packed again.
    t:eq(AH.PackAll(root), 2, "every entry packed again")
    t:eq(rawget(r7, "h"), nil, "no lists left unpacked")
    t:eq(rawget(r7, "hs"), "1,5,10000,4", "with the new look in it")
    t:eq(rawget(root["-Horde"][8], "hs"), "2,6", "an old-style entry is packed too")
    -- Readers that go by e.h / e.f still work.
    if ns.priceChart and ns.priceChart.Points then
        local pts = ns.priceChart.Points(AH.PackEntry({ h = { 1, 2, 3, 4 } }))
        t:eq(#pts, 2, "Flow Prices' chart reads a packed entry")
    end
end)

ns:Register("test", "hitches: Flow Banker looks at your bags in two later frames, not while the route gathers (0.35.930)", function(t)
    local B = ns.banker
    t:ok(B and B.BagLookStart and B._bagLook, "the look is there")
    if not (B and B.BagLookStart and B._bagLook) then return end
    local L = B._bagLook
    local saved = { L.stacks, L.free, L.take, L.at, L.busy, L.dirty }
    local steps, asked, lists = {}, 0, 0
    local ok, err = pcall(function()
        with(B, "List", function() lists = lists + 1 return {} end, function()
        with(B, "Stacks", function() return 4 end, function()
        with(B, "TakeOut", function() return { { id = 1, action = "sell" } } end, function()
        with(ns.nav, "RequestCollect", function() asked = asked + 1 end, function()
            L.busy, L.stacks = false, nil   -- (no look yet: this one has news)
            local began = B.BagLookStart(function(fn) steps[#steps + 1] = fn end)
            t:ok(began, "a look begins")
            t:eq(lists, 0, "but nothing is read in this frame")
            t:ok(L.busy, "it's under way")
            t:eq(B.BagLookStart(function(fn) steps[#steps + 1] = fn end), false, "a second one waits for it")
            t:eq(#steps, 1, "one part waiting")
            steps[1]()
            t:eq(lists, 1, "the next frame: what Flow Banker keeps")
            t:eq(#steps, 2, "then one more part")
            t:ok(L.busy, "still under way")
            steps[2]()
            t:ok(not L.busy, "the frame after: done")
            t:eq(L.stacks, 4, "stacks to put away")
            t:eq(L.take and #L.take, 1, "and what to take out")
            t:eq(asked, 1, "and the route is gathered again")
            -- (0.35.936) A look that finds the same asks for nothing.
            t:ok(B.BagLookStart(function(fn) steps[#steps + 1] = fn end), "another look begins")
            steps[3](); steps[4]()
            t:ok(not L.busy, "done")
            t:eq(asked, 1, "the same found: the route isn't gathered again for it")
        end)
        end)
        end)
        end)
    end)
    L.stacks, L.free, L.take, L.at, L.busy, L.dirty = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
    t:ok(ok, "ran: " .. tostring(err or ""))
end)
