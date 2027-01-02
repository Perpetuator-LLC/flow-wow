-- Self-tests for 26.53.36: the price read that never ended, what's looked up on each visit (each item by its own time),
-- going on after you left, and the bar's pause and X. Same harness as Modules/Tests.lua.
--
-- "There should be an X on the AH scanner progress bar to cancel the current scan, it can prevent users from posting
-- items and things, perhaps we add a pause button ... it would be great if the user left and came back if it would just
-- resume where it left off from ... then the 15 minute timer could be on a per item basis instead of global scan".
--
-- A visit is played with stand-ins for Flow's own functions (AH.Send, AH.Ready, AH.IsOpen, the whole list's WL.Ask,
-- WL.Count, WL.Row...), never the game's. The prices, the asks and the visits are the test's own.

local _, ns = ...

local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

-- An auction house of the test's own.
--   w.bags: what you carry ({ id }); w.post: { [id] = true }, what Flow would post; w.sent: the items searched, in order
--   w.price: { [id] = copper } what a search answers (nil: nobody lists it)
--   w.list: the whole list the game holds ({ { id, count, buyout } }); w.asks: how often it was asked
--   w.pass(secs): time goes by (and what waits for it runs); w.go(n): up to n searches sent and answered
--   w.visit() / w.leave(): the window opens (and a second goes by) / closes
local function house(fn)
    local AH, WL, P, D = ns.auction, ns.wholeList, ns.posting, ns.disposition
    if AH.IsOpen() or P.AtHouse() or AH.house or WL.st.job or WL.st.task then return false end   -- (never beside a real read)
    local w = { bags = {}, post = {}, sent = {}, price = {}, list = {}, asks = 0, open = false, clock = 5000, timers = {}, lines = {}, said = {}, whole = 0 }
    local key = AH.RealmKey()
    local st, keptSt = WL.st, {}
    for k, v in pairs(st) do keptSt[k] = v end
    local each = ns.Each
    local function latest() return ns.db.ah.now[key] end
    local function keep(best, at)
        local l, n = latest(), 0
        for id, u in pairs(best) do
            if not l.t[id] or l.t[id] <= at then l.p[id], l.t[id] = math.floor(u), at end
            n = n + 1
        end
        return n
    end
    function w.pass(secs)
        local till = w.clock + secs
        -- (Flow's times are the game's time(), which a test can't move: everything kept grows older instead.)
        local function older(by)
            local l = latest()
            for _, m in ipairs({ l.t, l.n, AH.looked }) do for id, at in pairs(m) do m[id] = at - by end end
            for _, a in ipairs(ns.db.ah.asks) do a.at = a.at - by end
            if st.job then st.job.at = st.job.at - by end
            if AH.scan and AH.scan.from then AH.scan.from = AH.scan.from - by end
            AH.openedAt = (AH.openedAt or time()) - by
        end
        older(secs)
        for _ = 1, 500 do
            local k
            for i, tm in ipairs(w.timers) do if tm.at <= till and (not k or tm.at < w.timers[k].at) then k = i end end
            if not k then break end
            local tm = table.remove(w.timers, k)
            w.clock = math.max(w.clock, tm.at)
            tm.fn()
        end
        w.clock = till
        if w.open then WL.Tick() end
    end
    function w.go(n)
        for _ = 1, n or 100 do
            if not AH.ChainState() then return end
            if AH.ChainState() == "wait" then AH.StepNow() end
            local state, _, id = AH.ChainState()
            if state == "asked" then AH.Answer(id, w.price[id] and { unitPrice = w.price[id], quantity = 5 } or nil) end
        end
    end
    function w.visit() w.open = true; AH.Opened(); w.pass(1.1) end
    function w.leave() w.open = false; AH.Left() end
    function w.noted(text)
        for _, l in ipairs(w.lines) do if l:find(text, 1, true) then return true end end
        return false
    end
    local function note(line) w.lines[#w.lines + 1] = tostring(line) end
    local function after(secs, f) w.timers[#w.timers + 1] = { at = w.clock + (secs or 0), fn = f } end
    local kept = { AH.scan, AH.openedAt, AH.searched, AH.priced, AH.scanFrom }
    AH.Reset()
    for k in pairs(st) do st[k] = nil end
    st.gen = 0
    local ok, err = pcall(swaps, {
        { ns.db.ah, "asks", {} }, { ns.db.ah, "visits", {} }, { ns.db.ah, "lastFull", nil }, { ns.db.ah, "watch", {} },
        { ns.db.ah, "now", { [key] = { p = {}, t = {}, n = {} } } },
        { AH, "looked", {} }, { AH, "holds", {} },
        { AH, "IsOpen", function() return w.open end }, { AH, "CanLook", function() return w.open end },
        { AH, "HasSearch", function() return true end },
        { AH, "Ready", function() return not w.busy end },
        { AH, "Send", function(id) w.sent[#w.sent + 1] = id return true, { itemID = id } end },
        { AH, "NoteHouse", function() end }, { AH, "LoadHistory", function() return {} end },
        { AH, "NoneListed", function() end },
        { AH, "WantedAll", function() local l = {} for i, id in ipairs(w.bags) do l[i] = { id = id, name = "Test " .. id } end return l end },
        { AH, "PostIds", function() return w.post end },
        { AH, "Keep", function(best) return keep(best, time()) end },
        { AH, "KeepSoon", function(best, _, at) w.keptAt = at return keep(best, at) end },
        { AH, "KeepWhole", function(best, _, _, at) w.whole = w.whole + 1 return keep(best, at) end },
        { ns.buyLog, "Problem", function(_, text) w.problem = text end },
        { AH, "Note", note }, { AH, "NoteLast", note }, { AH, "Buy", function() end },
        { AH, "CheckBarSoon", function() end }, { AH, "UpdateBar", function() end }, { AH, "Later", after },
        { ns, "Print", function(_, line) w.said[#w.said + 1] = line end }, { ns, "Debug", function() end },
        -- (Whoever follows the reads: not with made-up listings.)
        { ns, "Each", function(self, kind) if kind == "auctionRead" then return function() end end return each(self, kind) end },
        { ns, "trader", false },
        { D, "Invalidate", function() end },
        { P, "Later", function(_, f) f() end }, { P, "List", function() return {} end }, { P, "RefreshSoon", function() end },
        { WL, "Can", function() return true end }, { WL, "Ask", function() w.asks = w.asks + 1 return true end },
        { WL, "Count", function() return #w.list end },
        { WL, "Row", function(i) local r = w.list[i + 1] if r then return r[1], r[2], r[3] end end },
        { WL, "Now", function() return w.clock end }, { WL, "Clock", function() w.ms = (w.ms or 0) + 1 return w.ms end },
        { WL, "After", after }, { WL, "LEAST", 10 }, { WL, "MS", 1 }, { WL, "MARK_EVERY", 40 },
    }, function() fn(w, AH, WL, P) end)
    AH.Reset()
    for k in pairs(st) do st[k] = nil end
    for k, v in pairs(keptSt) do st[k] = v end
    AH.scan, AH.openedAt, AH.searched, AH.priced, AH.scanFrom = unpack(kept, 1, 5)
    AH.visit, AH.stats = nil, nil
    if not ok then error(err, 0) end
    return true
end
-- n made-up listings (the buyout goes up with the row, so no two are the same).
local function listings(n, from)
    local out = {}
    for i = 1, n do out[i] = { 990700 + i % 7, 2, (from or 1000) + i * 2 } end
    return out
end

-------------------------------------------------------------------------------
-- Three visits in a row
-------------------------------------------------------------------------------
ns:Register("test", "auction read: three visits in ten minutes ask for the whole list once, and each read ends", function(t)
    house(function(w, AH, WL)
        w.bags, w.post = { 990501, 990502, 990503 }, { [990501] = true }
        w.price = { [990501] = 120, [990502] = 30 }
        -- The first: the bags read, the whole list asked for, and it comes 20 s later.
        w.visit()
        t:ok(AH.Scanning(), "a read runs")
        w.go()
        t:eq(table.concat(w.sent, " "), "990501 990502 990503", "what you'd post first, then the rest")
        w.pass(2)
        t:eq(w.asks, 1, "then the whole list is asked for")
        t:ok(AH.Scanning(), "and waited for")
        w.pass(20)
        w.list = listings(95)
        WL.Came()
        w.pass(5)
        t:ok(not AH.Scanning() and w.whole == 1, "it came and was read: the read is over")
        t:near(WL.Asks()[1].came, 21, 0.5, "how long it took is kept")
        t:ok(WL.Asks()[1].done, "and that it was read")
        w.leave()
        -- The second, 4 minutes on; the third, 9: the old rule asked both times, and waited for good.
        for i, min in ipairs({ 4, 5 }) do
            w.pass(min * 60)
            w.said = {}
            w.visit()
            w.go()
            w.pass(5)
            t:eq(w.asks, 1, "visit " .. (i + 1) .. ": not asked again so soon")
            t:ok(not AH.Scanning() and AH.scan == nil, "nothing due: no read, no bar")
            t:eq(#w.said, 1, "one line in chat: " .. tostring(w.said[1]))
            w.leave()
        end
        t:eq(#w.sent, 3, "no item was looked up twice within 15 minutes, the one nobody lists included")
        -- A quarter of an hour on: all of it again.
        w.pass(7 * 60)
        w.visit()
        w.go()
        w.pass(2)
        t:ok(#w.sent == 6 and w.asks == 2, "15 minutes on: looked up again, and the whole list asked for")
        t:ok(WL.Asks()[2].gap > WL.EVERY, "with the time since the ask before")
    end)
end)

ns:Register("test", "auction read: the visits of 28 Dec: left 18 s after the ask, back 2 and 11 minutes later, and no bar that hangs", function(t)
    house(function(w, AH, WL)
        w.bags, w.post = { 990501, 990502 }, { [990501] = true }
        w.price = { [990501] = 120, [990502] = 30 }
        w.visit(); w.go(); w.pass(1.5)
        t:ok(w.asks == 1 and AH.Scanning(), "17:20:23: asked for")
        w.pass(17)
        w.leave()
        for i, away in ipairs({ 81, 442 }) do
            w.pass(away)
            w.visit(); w.go(); w.pass(3)
            t:ok(w.asks == 1 and #w.sent == 2, "back, visit " .. (i + 1) .. ": nothing asked again")
            t:ok(not AH.Scanning() and AH.scan == nil, "and nothing waited for")
            w.pass(90)
            w.leave()
        end
        w.pass(400)
        w.visit(); w.go(); w.pass(2)
        t:eq(w.asks, 2, "past 15 minutes: asked for")
    end)
end)

ns:Register("test", "auction read: a whole list that never comes ends its part, says when Flow can ask again, and is read if it comes after all", function(t)
    house(function(w, AH, WL)
        w.visit()
        w.go()
        w.pass(1.5)
        t:eq(w.asks, 1, "asked for")
        -- The game's event for the list from before (none here), and nothing else.
        t:eq(WL.Came(), false, "the event with no list: not it")
        w.pass(WL.WAIT - 5)
        t:ok(AH.Scanning(), "still waiting")
        w.pass(10)
        t:ok(not AH.Scanning() and AH.scan.full == "none", "past its time: the read is over, Read prices is free")
        t:ok(w.said[1] and w.said[1]:find("ask for it again in 15 min", 1, true) ~= nil, "and says when it can be had: " .. tostring(w.said[1]))
        t:ok(w.problem and w.problem:find("never came", 1, true) ~= nil, "and noted as a problem")
        t:ok(WL.Asks()[1].none and not WL.Asks()[1].n, "kept: it didn't come")
        w.pass(30)
        t:eq(#w.said, 1, "said once")
        w.list = listings(30)
        WL.Came()
        t:ok(AH.Scanning(), "it comes after all: read, and the bar is back")
        w.pass(1)
        t:ok(not AH.Scanning() and w.whole == 1 and WL.Asks()[1].came ~= nil, "to its end")
    end)
end)

ns:Register("test", "auction read: the list from before an ask isn't taken for the new one", function(t)
    house(function(w, AH, WL)
        w.list = listings(20)
        WL.Asks()[1] = { at = time() - 4000, house = (AH.RealmKey()), n = 20, done = true }
        w.visit(); w.go(); w.pass(1.5)
        t:eq(w.asks, 1, "asked")
        t:eq(WL.Came(), false, "the same 20 rows: the old one")
        w.list = listings(20, 5000)
        t:eq(WL.Came(), true, "as many, other prices: the new one")
        t:eq(WL.Came(), false, "and only once")
    end)
end)

ns:Register("test", "auction read: left part-way, it goes on at the row it reached; a list that's gone is asked for in its time", function(t)
    house(function(w, AH, WL)
        w.visit(); w.go(); w.pass(1.5)
        w.list = listings(100)
        WL.Came()
        -- (The test's clock lets it read ten rows a frame.)
        table.remove(w.timers).fn(); table.remove(w.timers).fn()
        local at = WL.st.job.i
        t:ok(at > 0 and at < 100, "part of it read: " .. at)
        w.leave()
        t:ok(w.keptAt ~= nil and w.whole == 0, "what was read is kept, and it isn't taken for a whole read")
        t:eq(ns.db.ah.lastFull, nil, "nor marked as one")
        w.pass(120)
        w.visit()
        t:ok(AH.Scanning(), "back two minutes later: a read")
        w.go(); w.pass(1.05)
        t:ok(w.noted("going on at " .. at .. " of 100"), "the game still holds the list: on from the same row")
        w.pass(5)
        t:ok(w.whole == 1 and w.asks == 1 and not AH.Scanning(), "read to its end, asked for once")
        t:eq(WL.st.job, nil, "and nothing left over")
        w.leave()
        -- Again, and this time the game has dropped the list.
        w.pass(1000)
        w.visit(); w.go(); w.pass(1.5)
        w.list = listings(100, 9000)
        WL.Came()
        table.remove(w.timers).fn()
        w.leave()
        w.list = {}
        w.pass(60)
        w.said = {}
        w.visit(); w.go(); w.pass(5)
        t:ok(w.asks == 2 and AH.scan == nil, "gone: not asked for before its time, and no bar that never ends")
        w.leave()
        w.pass(900)
        w.visit(); w.go(); w.pass(1.5)
        t:eq(w.asks, 3, "asked for once it may be")
    end)
end)

ns:Register("test", "auction read: a list that comes after you left, or before a reload, is read on the next visit", function(t)
    house(function(w, AH, WL)
        w.visit(); w.go(); w.pass(1.5)
        w.leave()
        t:ok(WL.Asks()[1].closed ~= nil, "left while it was on its way: kept")
        w.pass(15)
        w.list = listings(40)
        WL.Came()
        t:ok(w.noted("with the window already closed; its first listing can still be read"), "it came with the window closed: said, and whether it can be read")
        w.pass(60)
        t:eq(w.whole, 0, "not read while you're away")
        w.visit(); w.go(); w.pass(3)
        t:ok(w.whole == 1 and w.asks == 1, "read when you're back, not asked for again")
        w.leave()
        -- A reload: Flow has forgotten the list, the game may not have.
        w.pass(1000)
        w.visit(); w.go(); w.pass(1.5)
        w.list = listings(41)
        WL.Came()
        w.leave()
        for k in pairs(WL.st) do WL.st[k] = nil end
        WL.st.gen = 0
        w.pass(60)
        w.visit(); w.go(); w.pass(3)
        t:ok(w.whole == 2 and w.asks == 2, "read from what the game still holds")
        t:ok(WL.Asks()[2].done, "and the ask is done with")
    end)
end)

ns:Register("test", "auction read: what to do about the whole list, case by case", function(t)
    local WL = ns.wholeList
    local now = 100000
    local function plan(o) o.now, o.house = now, "A" return (WL.Plan(o)) end
    t:eq(plan({}), "ask", "never asked: ask")
    t:eq(plan({ lastFull = now - 300 }), "later", "read whole 5 min ago, from before asks were kept: later")
    t:eq(plan({ last = { at = now - 20, house = "A", n0 = 0 }, n = 0 }), "wait", "asked 20 s ago (a reload since): wait for it")
    t:eq(plan({ last = { at = now - 300, house = "A", n0 = 0 }, n = 0 }), "later", "asked 5 min ago, and it never came: later")
    t:eq(plan({ last = { at = now - 300, house = "A", n0 = 50 }, n = 50 }), "later", "the game holds only the list from before: later")
    t:eq(plan({ last = { at = now - 300, house = "A", n0 = 50 }, n = 60 }), "read", "it came unseen: read it")
    t:eq(plan({ last = { at = now - 300, house = "B", n0 = 50, n = 60 }, n = 60 }), "later", "another house's list: not here")
    t:eq(plan({ last = { at = now - 300, house = "A", n = 60, done = true }, n = 60 }), "later", "read whole already: later")
    t:eq(plan({ last = { at = now - 1000, house = "A", n = 60, done = true }, n = 60 }), "ask", "more than 15 min: ask")
    t:eq(plan({ job = { house = "A", at = now - 300 }, same = true, last = { at = now - 320, house = "A", n = 60 }, n = 60 }), "resume", "the same list, part-way: go on")
    t:eq(plan({ job = { house = "A", at = now - 1000 }, same = true, last = { at = now - 1020, house = "A", n = 60 }, n = 60 }), "ask", "too old to go on with: ask")
    t:eq(plan({ last = { at = now + 5000, house = "B" } }), "ask", "a clock set back holds nothing up")
end)

-------------------------------------------------------------------------------
-- Each item by its own time
-------------------------------------------------------------------------------
ns:Register("test", "auction read: each item by its own time: only what's old or never seen is looked up, whoever read it", function(t)
    house(function(w, AH, WL)
        local now = time()
        local l = ns.db.ah.now[(AH.RealmKey())]
        ns.db.ah.lastFull = now
        l.p[990501], l.t[990501] = 50, now - 100        -- seen a moment ago (a search, the whole list or yours)
        l.p[990502], l.t[990502] = 50, now - 2000       -- old
        l.p[990504], l.t[990504], l.n[990504] = 50, now - 90000, now - 200   -- old, and nobody listed it 3 min ago
        w.bags, w.post = { 990501, 990502, 990503, 990504 }, { [990501] = true, [990502] = true }
        w.price = { [990502] = 60, [990503] = 70 }
        w.visit()
        t:ok(AH.scan.bagsN == 1 and AH.scan.restN == 1 and AH.scan.fresh == 1, "two to look up, one of them yours to post; one ready already")
        w.go()
        t:eq(table.concat(w.sent, " "), "990502 990503", "the old one and the one never seen")
        t:ok(not AH.Scanning(), "and done")
        -- Read prices: everything.
        t:eq(AH.ScanNow(), true, "Read prices")
        w.go()
        t:eq(#w.sent, 6, "reads all four again")
        w.leave()
        -- A new thing in your bags is looked up at once, and only that.
        w.bags[5] = 990505
        w.pass(60)
        w.visit(); w.go()
        t:ok(#w.sent == 7 and w.sent[7] == 990505, "a minute later: only what you picked up since")
        t:eq(#AH.DueItems({ { id = 990501 } }, now, true), 1, "asked for all: all")
    end)
end)

ns:Register("test", "auction read: a price the list shows as ready is one Post takes", function(t)
    house(function(w, AH, WL, P)
        ns.db.ah.lastFull = time()
        local l = ns.db.ah.now[(AH.RealmKey())]
        w.open = true
        AH.openedAt = time()
        local row = { id = 990501, name = "Test Hide", count = 1, have = 1, each = 49, vendor = 1 }
        swaps({ { P, "AtHouse", function() return true end } }, function()
            for _, age in ipairs({ 10, 480, 895 }) do
                l.p[990501], l.t[990501] = 50, time() - age
                row.seenAt = l.t[990501]
                t:eq(P.Live(row), "ok", age .. " s old: shown as ready")
                t:eq((P.Hold(row)), nil, "and Post doesn't hold it")
                t:eq(P.StaleWords("flow", AH.SeenAt(990501), nil, AH.openedAt, time(), true, AH.FRESH + P.GRACE), nil, "nor refuse it")
            end
            -- Gone old in front of you: the list asks before a press meets it.
            l.t[990501] = time() - AH.FRESH - 5
            row.seenAt = l.t[990501]
            t:ok(P.Live(row) == "look" and P.Hold(row) == nil, "just past it: the list looks it up, a press still goes")
            P.lastList, P.lastStates, P.agedAt = { row }, { [990501] = "ok" }, nil
            local asked = 0
            swaps({ { P, "RefreshShown", function() return true end }, { P, "RefreshSoon", function() asked = asked + 1 end } }, function()
                t:ok(P.AgeCheck(1000) and asked == 1, "seen by the check every few seconds")
                t:ok(not P.AgeCheck(1001) and asked == 1, "not at every turn")
            end)
            P.lastList, P.lastStates, P.agedAt = nil, nil, nil
        end)
    end)
end)

-------------------------------------------------------------------------------
-- Pause, go on, X
-------------------------------------------------------------------------------
ns:Register("test", "auction read: paused, nothing more is asked but what you press for; going on finishes it", function(t)
    house(function(w, AH, WL, P)
        w.bags, w.post = { 990501, 990502, 990503, 990504 }, { [990501] = true, [990502] = true }
        w.price = { [990501] = 100, [990502] = 200, [990503] = 300, [990504] = 400 }
        w.visit()
        w.go(1)
        t:eq(#w.sent, 1, "one read")
        t:eq(AH.Pause(), true, "paused")
        t:ok(not AH.Scanning() and #AH.parked == 3, "Read prices is free; three wait")
        t:ok(AH.BarWords(AH.scan, 0, 0, true):find("Paused. Your bags: 1/2", 1, true) == 1, "the bar says how far: " .. AH.BarWords(AH.scan, 0, 0, true))
        local ran = false
        AH.WhenIdle("test read", function() ran = true end)
        w.go()
        w.pass(30)
        t:ok(#w.sent == 1 and w.asks == 0, "nothing asked of the game")
        t:ok(ran, "your own auctions' read goes on")
        t:ok(not AH.LookNow(990503, "x", "sell") and not AH.LookNow(990503, "x", "market"), "Flow's own look-ups are refused")
        -- Post pressed on a row that waits: its look-up goes at once, and its part of the read moves on.
        swaps({ { P, "AtHouse", function() return true end } }, function()
            local row = { id = 990502, name = "Test Hide", count = 1, have = 1, each = 1, vendor = 1 }
            t:eq(select(1, P.States({ row }))[990502], "old", "its row: looked up when you press Post")
            t:ok(P.AsksOnPost(row), "Post can be pressed")
            t:ok(P.Hold(row) ~= nil, "pressed: held for its price")
            w.go()
            t:ok(w.sent[2] == 990502 and #w.sent == 2, "which is asked for now, and nothing else")
            t:eq(P.Live(row), "ok", "answered: the next press posts")
        end)
        t:eq(AH.scan.bagsDone, 2, "and counts in the read")
        t:eq(AH.Resume(), true, "going on")
        w.go()
        t:eq(table.concat(w.sent, " "), "990501 990502 990503 990504", "the rest, each once")
        w.pass(2)
        t:eq(w.asks, 1, "then the whole list")
        -- Paused while it's read: no listing read until you go on, from the same row.
        w.list = listings(100)
        WL.Came()
        table.remove(w.timers).fn()
        AH.Pause()
        w.pass(5)
        local at = WL.st.job.i
        w.pass(60)
        t:ok(at < 100 and WL.st.job.i == at and w.whole == 0, "paused in the whole list: it stays at " .. at)
        t:eq(AH.ScanNow(), true, "Read prices takes a paused read up again")
        w.go(); w.pass(5)
        t:ok(w.whole == 1 and w.asks == 1 and not AH.paused, "to its end")
    end)
end)

ns:Register("test", "auction read: X ends it for this visit and keeps what was read; leaving while paused goes on next time", function(t)
    house(function(w, AH, WL, P)
        w.bags, w.post = { 990501, 990502, 990503 }, { [990501] = true }
        w.price = { [990501] = 100, [990502] = 200, [990503] = 300 }
        w.visit()
        w.go(1)
        -- One in flight as X is pressed, that never answers.
        AH.StepNow()
        t:eq(AH.Cancel(), true, "stopped")
        t:ok(AH.scan == nil and not AH.Scanning(), "no read, no bar")
        t:eq((AH:Price(990501)), 100, "what was read is kept")
        w.go(); w.pass(60)
        t:ok(#w.sent == 2 and w.asks == 0, "nothing more is asked at this visit")
        t:eq(AH.LookNow(990503, "x", "post"), true, "a post's own price is")
        w.go()
        t:eq(w.sent[3], 990503, "at once")
        w.leave()
        w.pass(60)
        w.visit()
        t:ok(not AH.Quiet(), "the next visit reads by itself again")
        t:ok(AH.Pause(), "paused")
        w.leave()
        t:ok(not AH.paused and #AH.parked == 0, "left: nothing stays paused")
        w.visit(); w.go(); w.pass(2)
        t:eq(w.asks, 1, "and goes on by itself")
        -- X while the whole list is read: its place is kept for later.
        w.list = listings(100)
        WL.Came()
        table.remove(w.timers).fn()
        AH.Cancel()
        w.pass(5)
        t:ok(WL.st.job ~= nil and w.whole == 0 and w.keptAt ~= nil, "X in the whole list: read so far kept, and its place")
        t:eq(AH.ScanNow(), true, "Read prices")
        w.go(); w.pass(5)
        t:ok(w.whole == 1 and w.asks == 1, "goes on with it")
    end)
end)

ns:Register("test", "click: the read's bar has pause and X at its right end, clear of its words", function(t)
    if InCombatLockdown() then return end
    local AH, H = ns.auction, ns.auctionHub
    if AH.IsOpen() then return end
    local putBack = H.Keep()
    local update = AH.UpdateBar
    local did = house(function(w)
        -- (AH.UpdateBar draws only at an open auction house: the game's window isn't there, Flow Auctions stands in.)
        w.bags, w.post = { 990501, 990502, 990503 }, { [990501] = true }
        w.price = { [990501] = 100, [990502] = 200, [990503] = 300 }
        swaps({ { AH, "UpdateBar", update } }, function()
            pcall(H.Show, H, "sum")
            w.visit()
            AH.UpdateBar()
            local bar = AH._Bar()
            t:ok(bar ~= nil and bar:IsShown(), "the bar is up")
            if not bar then return end
            t:ok(bar.pause:IsShown() and bar.stop:IsShown(), "with both buttons")
            local w1 = bar:GetWidth()
            t:ok(10 + bar.text:GetWidth() <= w1 - 24 - AH.BAR_BTN, "its words end before them")
            t:ok(pcall(bar.pause:GetScript("OnEnter"), bar.pause), "pointing at pause says what it does")
            GameTooltip:Hide()
            local ok1, err1 = pcall(bar.pause:GetScript("OnClick"), bar.pause, "LeftButton")
            t:ok(ok1 and AH.paused, "a click pauses" .. (ok1 and "" or ": " .. tostring(err1)))
            t:ok((bar.text:GetText() or ""):find("Paused.", 1, true) == 1, "the bar stays and says so: " .. tostring(bar.text:GetText()))
            t:ok(bar.pause.go:IsShown() and not bar.pause.bars[1]:IsShown(), "the button goes on now")
            pcall(bar.pause:GetScript("OnClick"), bar.pause, "LeftButton")
            t:ok(not AH.paused and AH.Scanning() and bar.pause.bars[1]:IsShown(), "clicked again: the read goes on")
            t:ok(pcall(bar.stop:GetScript("OnEnter"), bar.stop), "pointing at X says what it does")
            GameTooltip:Hide()
            local ok2 = pcall(bar.stop:GetScript("OnClick"), bar.stop, "LeftButton")
            t:ok(ok2 and AH.cancelled and not bar:IsShown(), "X: the read is over and the bar goes")
        end)
    end)
    putBack()
    if AH._Bar() then AH._Bar():Hide() end
    t:ok(did ~= nil, "played")
end)

ns:Register("test", "auction read: the bar's words fit beside its buttons at any width", function(t)
    local AH = ns.auction
    for _, host in ipairs({ 0, 300, 420, 700, 1000 }) do
        for _, words in ipairs({ 40, 260, 420, 700 }) do
            for _, share in ipairs({ AH.BAR_SHARE, 1 }) do
                local w, lines = AH.BarPlace(host, words, share, AH.BAR_BTNS)
                t:ok((w - 14 - AH.BAR_BTNS) * lines >= words, string.format("%d wide, %d of words: %d line(s) hold them", host, words, lines))
            end
        end
    end
    t:eq(AH.BarParts({ bagsN = 1, bagsDone = 1, restN = 1, restDone = 1, full = "none" }).all, 1, "a list that never came: nothing left to wait for")
    t:ok(AH.BarWords({ bagsN = 0, restN = 0, fresh = 3, full = "due" }):find("Your bags: ready to post.", 1, true) == 1, "all of yours known already: ready to post")
end)

-------------------------------------------------------------------------------
-- Posting first, and once a post
-------------------------------------------------------------------------------
ns:Register("test", "auction read: a post in the game's own window holds Flow's look-ups back too", function(t)
    local PS, P = ns.postSent, ns.posting
    local now, over = 1000, false
    local live = P.live
    PS.Unhold()
    swaps({ { PS, "Now", function() return now end }, { PS, "OverGamePost", function() return over end }, { PS, "sent", {} } }, function()
        P.live = 2
        t:eq(PS.Hold("bag"), false, "nothing going on: they go")
        PS.Placed()
        t:ok(PS.Hold("bag") and PS.Hold("sell") and not PS.Hold("post"), "something in the game's sell slot: they wait, a post's own price goes")
        now = now + PS.PLACED_HOLD + 1
        t:eq(PS.Hold("bag"), false, "not for long")
        over = true
        t:ok(PS.Hold("bag"), "the mouse on the game's button: they wait")
        now = now + PS.HOVER_HOLD + 1
        t:eq(PS.Hold("bag"), false, "not for ever")
        over = false
        PS.Hover(true)
        t:ok(PS.Hold("sell") and PS.Hold("bag"), "on Flow's own, with something ready to post: they wait")
        P.live = 0
        t:ok(not PS.Hold("sell") and PS.Hold("bag"), "nothing ready: the prices it waits for go")
    end)
    P.live = live
    PS.Unhold()
end)

ns:Register("test", "auction read: a Post moves its look-up in front of the rest of the read", function(t)
    house(function(w, AH)
        w.bags = { 990501, 990502, 990503, 990504 }
        w.busy = true
        w.visit()
        t:eq(AH.LookNow(990504, "Test", "post"), true, "a post of the last one")
        w.busy = false
        AH.StepNow()
        t:eq(w.sent[1], 990504, "goes first")
    end)
end)

ns:Register("test", "auctions: a post redraws Flow Auctions once, a moment later, with one list", function(t)
    local P, H, D = ns.posting, ns.auctionHub, ns.disposition
    if ns.auction.IsOpen() or P.AtHouse() then return end
    local putBack = H.Keep()
    local lists, later, due = 0, {}, P.refreshDue
    local rows = { { id = 990501, name = "Test Hide", count = 2, have = 2, each = 50, vendor = 1, flowEach = 50 } }
    swaps({
        { P, "List", function() lists = lists + 1 return rows end }, { P, "Live", function() return "ok" end },
        { P, "AtHouse", function() return true end }, { P, "LookUnpriced", function() return 0 end },
        { P, "Later", function(_, fn) later[#later + 1] = fn end },
        { D, "Warmed", function() return true end },
    }, function()
        P.refreshDue = nil
        for _, view in ipairs({ "sell", "sum" }) do
            H:Show(view)
            t:eq(lists, 1, view .. ": opening it makes one list")
            lists = 0
            local rec = { src = "flow", id = 990501, name = "Test Hide", qty = 2, counted = 2, each = 50, row = rows[1] }
            P.PostSettled(rec)
            P.PostSettled(rec)
            t:eq(lists, 0, "a post taken: no list in that frame")
            t:eq(#later, 1, "one for later, however many posts")
            if view == "sell" then
                local r = P._Frame().rows[1]
                t:ok(not r.post:IsEnabled() and (r.text:GetText() or ""):find("posted", 1, true) ~= nil, "its row says posted at once: " .. tostring(r.text:GetText()))
            end
            for _ = 1, 10 do local fn = table.remove(later, 1) if fn then fn() end end
            t:eq(lists, 1, "then one list, for the page and the bar")
            lists = 0
        end
    end)
    P.refreshDue = due
    putBack()
end)

ns:Register("test", "perf: long work is spread over frames, done at once when it must be, and says its error", function(t)
    local later, got = {}, nil
    local function wait(_, fn) later[#later + 1] = fn end
    local h = ns.perf.Spread("test: spread", function(breathe) for _ = 1, 3 do breathe() end return "a", "b" end, function(ok, a, b) got = { ok, a, b } end, wait)
    t:ok(got == nil and #later == 1, "nothing in this frame")
    h.Rush()
    t:ok(got and got[1] and got[2] == "a" and got[3] == "b" and h.over, "rushed: all of it, with what it returned")
    later[1]()
    t:eq(#later, 1, "and its frame has nothing left to do")
    ns.perf.Spread("test: spread", function() error("no good") end, function(ok, err) got = { ok, err } end, wait)
    local told
    ns.tests.With(ns.problems, "Job", function(name, err) told = { name, err } end, function() later[2]() end)
    t:ok(told and told[1] == "test: spread" and told[2] == got[2], "and goes to the problems list, whatever its own work does with it (26.53.159)")
    t:ok(got[1] == false and tostring(got[2]):find("no good", 1, true) ~= nil, "an error is told, not lost")
end)

ns:Register("test", "perf: work over frames says what it's at, and each frame's time goes to the part it was at (26.53.316)", function(t)
    local later, said = {}, {}
    local function wait(_, fn) later[#later + 1] = fn end
    ns.tests.With(ns.perf, "AddPart", function(name, part, ms) said[#said + 1] = part; t:ok(name == "test: spread" and ms >= 0, "a part of its own row") end, function()
        ns.perf.Spread("test: spread", function(_, _, pause, say)
            pause()                    -- (one frame with nothing said)
            say("first"); pause()      -- (a frame ends in the middle of it)
            say("second")
        end, nil, wait)
        for i = 1, 3 do later[i]() end
    end)
    t:eq(table.concat(said, ", "), "first, first, second", "in both frames it was at, and nothing for what has no name")
end)
