-- Self-tests for 26.52.35: a post counts once the auction house has taken it (Modules/Items/PostSent.lua), a ladder
-- never goes past a rung that didn't go up and uses what you hold (PriceLadder.lua), each auction of yours stands for
-- one post (OwnedAuctions.lua), and the Sell row's buttons are as wide as their words. Same harness as Modules/Tests.lua.
--
-- "Let's say I have 4 items, and I'll say I want to do 4 stacks of 1 each ... when I hit post 1 of 4, 2 of 4, 3 of 4,
-- or 4 of 4 at the end, I still have 2 left."
--
-- The game's parts are Flow's own functions here (P.Send, PS.SlotFree, PS.Bags, PS.Info, PS.Now, PS.After), and the
-- tests stand in for those, never for the game's. The ledger, the post log, the ladders, the experiments and the items'
-- records are the test's own.

local _, ns = ...

local ID, NAME = 2319, "Medium Leather"

local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

-- An auction house of the test's own: w.bags (how many you carry), w.free (the message slot), w.now (the clock),
-- w.calls (posts called), w.lines (the action log's), w.said (the window's lines). w.go(sec): time passes.
local function house(fn)
    local PS, P, BL = ns.postSent, ns.posting, ns.buyLog
    local w = { bags = 4, free = true, now = 1000, calls = {}, lines = {}, said = {}, timers = {}, commodity = true, info = {}, problems = {} }
    function w.go(sec)
        local till = w.now + sec
        while true do
            local k
            for i, tm in ipairs(w.timers) do if tm.at <= till and (not k or tm.at < w.timers[k].at) then k = i end end
            if not k then break end
            local tm = table.remove(w.timers, k)
            w.now = math.max(w.now, tm.at)
            tm.fn()
        end
        w.now = till
    end
    function w.logged(text)
        for _, l in ipairs(w.lines) do if l:find(text, 1, true) then return true end end
        return false
    end
    function w.last() return w.said[#w.said] or "" end
    -- The auction house takes n of them (nil: one stack of `n`), and says so with the auction's number.
    function w.takes(aid, n) w.bags = w.bags - (n or 1); return PS.Created(aid) end
    swaps({
        { PS, "sent", {} }, { PS, "done", {} }, { PS, "seen", {} },
        { PS, "Now", function() return w.now end },
        { PS, "After", function(sec, f) w.timers[#w.timers + 1] = { at = w.now + sec, fn = f } end },
        { PS, "Bags", function() return w.bags end },
        { PS, "SlotFree", function() return w.free end },
        { PS, "Info", function(aid) return w.info[aid] end },
        { P, "Send", function(row) w.calls[#w.calls + 1] = { count = row.count, each = row.each }; return true, { commodity = w.commodity, deposit = 10 } end },
        { P, "AtHouse", function() return true end },
        { P, "Hold", function(row) return nil, row, nil end },
        { P, "Say", function(text) w.said[#w.said + 1] = text end },
        { P, "PaintPosts", function() w.greyed = PS.Waiting() end },
        { P, "RefreshNow", function() end },
        { BL, "Add", function(_, text) w.lines[#w.lines + 1] = text end },
        { BL, "Problem", function(where, text) w.problems[#w.problems + 1] = where .. ": " .. text end },
        { ns, "Log", function() end },
        { ns.auction, "Note", function() end },
        { ns.db.ah, "posts", {} },
        { ns.db.ah, "copper", true },
        { ns.db, "exps", {} },
    }, function()
        ns.tests.WithLedger({}, function()
            PS.Unhold()
            PS.warnedAt, PS.early = nil, nil
            local ok, err = pcall(fn, w, PS, P)
            PS.Unhold()
            PS.warnedAt, PS.early, PS.watching = nil, nil, nil
            if not ok then error(err, 0) end
        end)
    end)
end
local function row(count, each) return { id = ID, name = NAME, count = count or 1, have = 4, each = each or 93, vendor = 25, yours = true } end
local function kept() return #(ns.db.ledger.entries or {}), #((ns.db.postLog or {}).list or {}) end

ns:Register("test", "posts: one counts only when the auction house has taken it", function(t)
    house(function(w, PS, P)
        t:eq(P:Click(row(2)), true, "sent")
        t:ok(w.last():find("Posting 2 x Medium Leather", 1, true) ~= nil, "it says it's posting: " .. w.last())
        local l, g = kept()
        t:ok(l == 0 and g == 0 and ns.db.ah.posts[ID] == nil, "nothing counted yet: not in the ledger, the post log or the item's record")
        t:eq(w.greyed, PS.WAITING, "the Post buttons wait for the answer")
        w.go(0.8)
        w.takes(651007517, 2)
        l, g = kept()
        t:ok(l == 1 and g == 1 and ns.db.ah.posts[ID].posted == 1, "taken: counted, once in each")
        local e = ns.db.ledger.entries[1]
        t:ok(e.qty == 2 and e.each == 93 and e.deposit == 10 and e.by == "game" and e.aid == 651007517, "with its count, price, deposit and the auction's number")
        t:eq(ns.db.postLog.list[1].aid, 651007517, "the post log keeps the number too")
        t:ok(w.last():find("Posted 2 x Medium Leather", 1, true) ~= nil, "it says posted: " .. w.last())
        t:eq(w.greyed, nil, "the buttons are back")
        t:ok(w.logged("sent 2 x Medium Leather") and w.logged("0.8 s after the press"), "sent, and confirmed after how long, in the action log")
        PS.Created(651007517)
        w.go(10)
        t:eq((kept()), 1, "the same auction said again, and the wait running out: still one")
    end)
end)

ns:Register("test", "posts: while the message slot is busy nothing is sent, the buttons grey, and they come back with it", function(t)
    house(function(w, PS, P)
        w.free = false
        local ok, why = P:Click(row())
        t:ok(ok == false and why == PS.BUSY and #w.calls == 0, "not sent: " .. tostring(why))
        t:eq(w.greyed, PS.BUSY, "greyed for the moment")
        t:ok(w.logged("message slot was busy"), "in the action log")
        w.go(0.5)
        t:eq(w.greyed, PS.BUSY, "still greyed while it's busy")
        w.free = true
        w.go(0.3)
        t:eq(w.greyed, nil, "live again once it's free")
        t:eq(#w.calls, 0, "nothing was posted by itself")
        t:eq(P:Click(row()), true, "the next press posts")
        t:eq(#w.calls, 1, "once")
    end)
end)

ns:Register("test", "posts: a dropped message or no answer isn't counted, and your bags settle which it was", function(t)
    house(function(w, PS, P)
        P:Click(row())
        PS.Suspect("the game dropped a message")
        t:eq((kept()), 0, "dropped: nothing yet")
        w.go(PS.LOOK + 0.1)
        t:eq((kept()), 0, "still in your bags: it didn't go up, not counted")
        t:ok(w.last():find("The auction house was busy: that one didn't go up. Press again.", 1, true) ~= nil, "and says so: " .. w.last())
        t:eq(w.greyed, nil, "the buttons are back for the next press")
        -- No answer at all.
        P:Click(row())
        w.go(PS.WAIT - 0.5)
        t:eq(#PS.sent, 1, "it waits a few seconds")
        w.go(1)
        t:ok(#PS.sent == 0 and (kept()) == 0 and w.logged("no answer"), "no answer, still in your bags: not counted")
        -- A dropped message that was another one of Flow's: the post itself left your bags.
        P:Click(row())
        PS.Suspect("the game dropped a message")
        w.bags = 3
        w.go(PS.LOOK + 0.1)
        t:eq((kept()), 1, "gone from your bags: it went up")
        t:eq(ns.db.ledger.entries[1].by, "bags", "by your bags")
        t:ok(PS.Created(77) ~= nil, "its answer, late, is known for its own")
        t:eq((kept()), 1, "and doesn't count it again")
        -- The auction house's own words.
        P:Click(row())
        PS.Suspect("the auction house said: you don't hold that many", PS.ERRORS[12])
        w.go(PS.LOOK + 0.1)
        t:ok(w.last():find("you don't hold that many", 1, true) ~= nil and (kept()) == 1, "an error: said in its words, not counted: " .. w.last())
    end)
end)

ns:Register("test", "posts: a late answer counts once, and never for another post", function(t)
    house(function(w, PS, P)
        P:Click(row(1, 93))
        w.go(PS.WAIT + 0.1)
        t:eq((kept()), 0, "given up on")
        w.takes(501)
        t:eq((kept()), 1, "its answer comes after all: counted")
        t:ok(w.last():find("It went up after all.", 1, true) ~= nil, "and said: " .. w.last())
        w.go(1)
        t:eq(PS.Created(502), nil, "an auction with no post behind it counts for nothing")
        t:eq((kept()), 1, "still one")
        -- Given up on, pressed again: two answers are two auctions, one answer is one.
        P:Click(row(1, 112))
        w.go(PS.WAIT + 0.1)
        P:Click(row(1, 112))
        w.takes(503)
        t:eq((kept()), 2, "one answer: one more")
        w.takes(504)
        t:eq((kept()), 3, "the other's, late: one more")
        -- The answer to a post counted by your bags isn't given to the next one.
        w.bags = 4
        w.go(PS.LATE)
        P:Click(row(1, 131))
        PS.Suspect("the game dropped a message")
        w.bags = 3
        w.go(PS.LOOK + 0.1)
        t:eq((kept()), 4, "counted by your bags")
        P:Click(row(1, 150))
        PS.Created(505)
        t:eq((kept()), 4, "its own answer: the next post still waits")
        t:eq(#PS.sent, 1, "it does")
        w.go(PS.WAIT + 0.1)
        t:eq((kept()), 4, "and didn't go up")
        -- The game names the auction: only a post of that item and price fits.
        w.info[506] = { id = 999, price = 150 }
        P:Click(row(1, 150))
        t:eq(PS.Created(506), nil, "another item's auction isn't this post's")
        w.info[507] = { id = ID, price = 150 }
        w.takes(507)
        t:eq((kept()), 5, "its own is")
    end)
end)

ns:Register("test", "posts: two quick presses send one post", function(t)
    house(function(w, PS, P)
        t:eq(P:Click(row()), true, "the first is sent")
        local ok, why = P:Click(row())
        t:ok(ok == false and why == PS.WAITING, "the second waits for its answer: " .. tostring(why))
        t:eq(#w.calls, 1, "one call")
        w.takes(601)
        t:eq((kept()), 1, "one counted")
        t:eq(P:Click(row()), true, "answered: the next press posts")
        -- Your bags show the first gone only now: that isn't the second going up.
        w.bags = 4
        PS.done[#PS.done].counted, PS.done[#PS.done].before = 1, 4
        t:eq(PS.Before(ID), 3, "what the first took is off the count at once")
    end)
end)

ns:Register("test", "posts: several single things go up one auction each, and only those that did count", function(t)
    house(function(w, PS, P)
        w.commodity = false
        P:Click(row(3, 500))
        w.takes(701); w.takes(702)
        t:eq((kept()), 0, "two of three: it waits for the third")
        w.go(PS.WAIT + 0.1)
        t:eq((kept()), 1, "it never came: the post is counted")
        t:eq(ns.db.ledger.entries[1].qty, 2, "for the two that went up")
        t:ok(w.last():find("2 of 3 x Medium Leather went up", 1, true) ~= nil, "and says so: " .. w.last())
    end)
end)

ns:Register("test", "posts: one made in the game's own window counts by the same rule", function(t)
    house(function(w, PS)
        PS.FromGame(ID, NAME, 1, 120, true)
        t:eq((kept()), 0, "sent, not counted")
        w.takes(801)
        t:eq((kept()), 1, "taken: counted")
        t:ok(ns.db.ledger.entries[1].src == "game" and ns.db.postLog.list[1].src == "game", "as the game window's")
        PS.FromGame(ID, NAME, 1, 120, true)
        PS.Suspect("the game dropped a message")
        w.go(PS.LOOK + 0.1)
        t:eq((kept()), 1, "dropped: not counted")
        t:eq(#w.said, 0, "and nothing said about it in Flow's window")
        -- "Are you sure": nothing is sent until you say yes.
        PS.FromGame(ID, NAME, 1, 9000, true)
        PS.Asked()
        t:eq(#PS.sent, 0, "the game asks first: not waiting for an answer")
        w.go(PS.WAIT + 0.1)
        PS.FromGame(ID, NAME, 1, 9000, true, true)
        w.takes(802)
        t:eq((kept()), 2, "you said yes, and it went up: counted once")
        -- (The game may ask during the call itself, before Flow hears of the call.)
        PS.Asked()
        t:eq(PS.FromGame(ID, NAME, 1, 9000, true), nil, "asked in the same moment: not sent")
    end)
end)

ns:Register("test", "posts: Flow's look-ups wait while you post, and what you pressed for still goes", function(t)
    house(function(w, PS, P)
        t:eq(PS.Hold("sell"), false, "nothing posted: they go")
        P:Click(row())
        t:ok(PS.Hold("sell") and PS.Hold("buy") and PS.Hold(nil), "a post waiting for its answer: nothing goes")
        w.takes(901)
        t:ok(PS.Hold("sell") and PS.Hold(nil), "just after a press: your next press comes first")
        t:ok(not PS.Hold("buy") and not PS.Hold("post"), "a purchase and a post's own price still go")
        w.go(PS.PRESS_HOLD + 0.1)
        t:eq(PS.Hold("sell"), false, "a few seconds on: they go again")
        PS.Hover(true)
        t:ok(PS.Hold("sell"), "pointing at a Post button: they wait")
        w.go(PS.HOVER_HOLD + 1)
        t:eq(PS.Hold("sell"), false, "but not for ever")
        PS.Hover(false)
        t:eq(ns.auction.holds.post ~= nil, true, "the searches ask it")
    end)
end)

-- 4 held, 4 stacks of 1, the player's own case, with a message dropped on the way.
ns:Register("test", "price ladder: 4 held and 4 stacks of 1 all go up, and a dropped one stays the next rung", function(t)
    house(function(w, PS, P)
        local LD = ns.priceLadder
        local l = LD.Start(ID, NAME, 82, { n = 4, size = 1, lo = 0.9, hi = 1.6, have = 4 })
        t:eq(l and #l.rungs, 4, "four rungs")
        local function press()
            local rung, i = LD.NextRung(ID)
            if not rung then return nil end
            local r = row(1, rung.p)
            r.yours, r.rung, r.rungI, r.rungN = nil, rung, i, 4
            P:Click(r)
            return i
        end
        t:eq(press(), 1, "rung 1")
        w.takes(1001)
        t:ok(w.last():find("Rung 1 of 4 up.", 1, true) ~= nil, "up: " .. w.last())
        t:eq(press(), 2, "rung 2")
        PS.Suspect("the game dropped a message")
        w.go(PS.LOOK + 0.1)
        t:eq(l.rungs[2].t, nil, "dropped: rung 2 isn't posted")
        t:eq(press(), 2, "the same button posts rung 2 again")
        w.takes(1002)
        t:eq(press(), 3, "rung 3")
        w.takes(1003)
        t:eq(press(), 4, "rung 4")
        w.takes(1004)
        t:eq(w.bags, 0, "none left in your bags")
        t:ok(w.last():find("4 of 4 up.", 1, true) ~= nil, "the end says so: " .. w.last())
        t:eq(LD.Next(l), nil, "no rung left")
        t:eq((kept()), 4, "four posts counted, of five sent")
        t:ok(l.rungs[4].aid == 1004 and l.rungs[4].by == "game", "each rung keeps its auction's number")
        t:eq(#w.problems, 0, "no problem noted")
        -- A rung counted with nothing to show for it is noted.
        LD.Start(ID, NAME, 82, { n = 1, size = 1, lo = 0.9, hi = 0.9 })
        ns.ledger.Posted(ID, NAME, 1, LD.NextRung(ID).p, 0, 25)
        t:eq(#w.problems, 1, "a rung counted without an answer goes on Flow Problems")
    end)
end)

ns:Register("test", "price ladder: the window says how many it uses and what is left, and the prices spread over the stacks there are", function(t)
    local LD = ns.priceLadder
    local function said(have, n, size) return LD.PlanWords(LD.Plan(have, n, size), n, size) end
    t:eq(said(4, 4, 1), "Uses all 4.", "4 held, 4 stacks of 1")
    t:eq(said(4, 2, 1), "Leaves 2 in your bags.", "2 stacks of 1")
    t:eq(said(45, 3, 20), "The last stack is 5. Uses all 45.", "45 in stacks of 20: the third is short")
    t:eq(said(45, 8, 20), "You hold enough for 3 stacks, not 8. The last stack is 5. Uses all 45.", "8 asked for: 3")
    t:eq(said(3, 1, 20), "The last stack is 3. Uses all 3.", "less than one stack")
    local p = LD.Plan(40, 2, 20)
    t:ok(p.n == 2 and p.used == 40 and p.left == 0 and p.last == 20, "40 in 2 stacks of 20: whole stacks")
    ns.tests.WithLedger({}, function()
        local l = LD.Start(ID, NAME, 100, { n = 8, size = 20, lo = 0.9, hi = 1.6, have = 45 })
        t:ok(#l.rungs == 3 and l.rungs[1].p == 90 and l.rungs[2].p == 125 and l.rungs[3].p == 160, "three rungs, from the low price to the high one in even steps")
    end)
    local function coin(c) return c .. "c" end
    local l = LD.Make(NAME, 100, { n = 4, size = 1, lo = 0.9, hi = 1.6 }, 1000, 12)
    l.rungs[1].t, l.rungs[2].t = 1001, 1002
    t:eq(LD.UpWords(l, 2, 2, coin), "Rung 2 of 4 up. Next: " .. l.rungs[3].p .. "c each.", "on the way")
    t:eq(LD.UpWords(l, 2, 0, coin), "2 of 4 up: none left in your bags.", "your bags ran out")
    t:eq(LD.Apply(l, { kind = "post", id = ID, each = l.rungs[3].p + 1, qty = 1, t = 1003 }), nil, "a post 1c from the rung's price isn't the rung")
end)

ns:Register("test", "owned auctions: each auction stands for one post, by its number where the game gave one", function(t)
    local OW = ns.ownedAuctions
    local function up(aid, price, q) return { id = ID, aid = aid, price = price, q = q or 1, status = "up" } end
    -- 24 Dec: a 93c rung that never went up, beside an earlier post at 94c.
    local posts = { { id = ID, each = 94, qty = 1, t = 100 }, { id = ID, each = 93, qty = 1, t = 200 } }
    t:eq(OW.MarkAll(posts, {}, { up(1, 94) }, 1000), 1, "one auction, one post marked")
    t:ok(posts[1].upAt == 1000 and posts[2].upAt == nil, "the 94c one, not the 93c")
    -- Two ladders' rungs at 1.31s, one of 2 and one of 1; only the single one is up.
    posts = { { id = ID, each = 131, qty = 2, t = 100 }, { id = ID, each = 131, qty = 1, t = 200 } }
    OW.MarkAll(posts, {}, { up(2, 131) }, 1000)
    t:ok(posts[1].upAt == nil and posts[2].upAt == 1000, "the stack of 1")
    -- Two alike: the number says which sold.
    posts = { { id = ID, each = 90, qty = 1, t = 100, aid = 11 }, { id = ID, each = 90, qty = 1, t = 200, aid = 12 } }
    OW.MarkAll(posts, {}, { up(11, 90), { id = ID, aid = 12, price = 90, q = 1, status = "sold" } }, 1000)
    t:ok(posts[1].upAt == 1000 and posts[1].soldSeen == nil and posts[2].soldSeen == 1000, "by the auction's own number")
    -- The rung is one of the posts and takes its mark; a sold one's price is the whole auction's.
    local ladder = { size = 2, rungs = { { p = 74, t = 300, q = 2 }, { p = 107, t = 301, q = 2 }, { p = 150 } } }
    posts = { { id = ID, each = 74, qty = 2, t = 300 }, { id = ID, each = 107, qty = 2, t = 301 } }
    t:eq(OW.MarkAll(posts, { [ID] = ladder }, { { id = ID, aid = 21, price = 148, q = 2, status = "sold" } }, 1000), 2, "one auction: the post and its rung")
    t:ok(posts[1].soldSeen == 1000 and ladder.rungs[1].soldSeen == 1000, "both seen sold")
    t:ok(posts[2].upAt == nil and ladder.rungs[2].upAt == nil and ladder.rungs[2].soldSeen == nil, "the rung with no auction isn't marked")
    -- An auction bigger than the post is never its; part of a stack still up is.
    posts = { { id = ID, each = 50, qty = 5, t = 100 } }
    t:eq(OW.MarkAll(posts, {}, { up(31, 50, 20) }, 1000), 0, "20 up isn't a post of 5")
    t:eq(OW.MarkAll(posts, {}, { up(32, 50, 3) }, 1000), 1, "3 left of its 5 is")
    t:eq(OW.Read({ auctionID = 650850380, itemKey = { itemID = ID }, quantity = 8, buyoutAmount = 176, status = 1 }).aid, 650850380, "a read keeps the auction's number")
end)

ns:Register("test", "click: a Sell row's Post waits for the auction house's answer, greyed, then says Posted", function(t)
    if InCombatLockdown() then return end
    local AH, P, H, PS = ns.auction, ns.posting, ns.auctionHub, ns.postSent
    if AH.IsOpen() or P.AtHouse() then return end   -- (never press Post at a real auction house)
    local putBack = H.Keep and H.Keep() or function() end
    local paint, say = P.PaintPosts, P.Say
    house(function(w)
        local rows = { row(1, 93) }
        rows[1].seenAt = time()
        swaps({
            { P, "PaintPosts", paint }, { P, "Say", say },
            { P, "List", function() return rows end },
            { P, "Live", function() return "ok" end },
            { P, "LookUnpriced", function() return 0 end },
        }, function()
            local okS = pcall(H.Show, H, "sell")
            local pf = P._Frame()
            t:ok(okS and pf ~= nil, "Flow Auctions opens on Sell")
            if not pf then return end
            local r = pf.rows[1]
            t:ok(r.one:IsEnabled(), "Post 1 is live")
            local ok1, err = pcall(r.one:GetScript("OnClick"), r.one, "LeftButton")
            t:ok(ok1 and #w.calls == 1, "a click sends it" .. (ok1 and "" or (": " .. tostring(err))))
            t:ok(not r.one:IsEnabled() and not pf.next:IsEnabled(), "Post 1 and Post next are greyed while it waits")
            t:ok((pf.status:GetText() or ""):find("Posting 1 x", 1, true) ~= nil, "it says posting: " .. tostring(pf.status:GetText()))
            pcall(r.one:GetScript("OnClick"), r.one, "LeftButton")
            t:eq(#w.calls, 1, "a second click meanwhile (a macro) sends nothing")
            w.takes(1101)
            t:ok(r.one:IsEnabled() and pf.next:IsEnabled(), "answered: live again")
            t:ok((pf.status:GetText() or ""):find("Posted 1 x", 1, true) ~= nil, "and it says posted: " .. tostring(pf.status:GetText()))
            -- The bar's own Post button, and a slot that's busy.
            w.free = false
            local okB, sentB = pcall(H.PostNext, H)
            t:ok(okB and not sentB and #w.calls == 1, "the bar's Post, the slot busy: nothing sent")
            t:ok(not r.one:IsEnabled(), "greyed")
            w.free = true
            w.go(0.3)
            t:ok(r.one:IsEnabled(), "and back once it's free")
            -- Pointing at the button makes Flow's look-ups wait.
            pcall(r.one:GetScript("OnEnter"), r.one)
            t:ok(PS.hoverAt ~= nil, "pointing at it holds the look-ups")
            pcall(r.one:GetScript("OnLeave"), r.one)
            t:eq(PS.hoverAt, nil, "leaving lets them go")
        end)
    end)
    pcall(P.Fill, P)
    putBack()
end)

ns:Register("test", "click: Flow Price Ladder says how many it uses as you type the stacks", function(t)
    if InCombatLockdown() then return end
    local LD = ns.priceLadder
    local f = LD._Frame()
    if f and f:IsShown() then return end   -- (yours is open)
    ns.tests.WithLedger({}, function()
        LD.Open({ id = ID, name = NAME, have = 4, seen = 82 })
        f = LD._Frame()
        ns.ui.Put(f.boxes.n, 4); ns.ui.Put(f.boxes.size, 1)
        LD.Preview()
        t:ok((f.text:GetText() or ""):find("Uses all 4.", 1, true) ~= nil, "4 stacks of 1: " .. tostring(f.text:GetText()))
        ns.ui.Put(f.boxes.n, 2)
        LD.Preview()
        t:ok((f.text:GetText() or ""):find("Leaves 2 in your bags.", 1, true) ~= nil, "2 stacks of 1")
        ns.ui.Put(f.boxes.n, 8)
        LD.Preview()
        local ok = pcall(f.start:GetScript("OnClick"), f.start, "LeftButton")
        local l = LD.Get(ID)
        t:ok(ok and l and #l.rungs == 4, "8 asked for with 4 held: Start makes 4 rungs")
        f:Hide()
    end)
end)

ns:Register("test", "auction sell: the row's buttons are as wide as their words, with room each side", function(t)
    if InCombatLockdown() then return end
    local P, F, H = ns.posting, ns.textFit, ns.auctionHub
    local putBack = H.Keep and H.Keep() or function() end
    local okS = pcall(H.Show, H, "sell")
    local pf = P._Frame()
    if not (okS and pf) then t:ok(false, "Flow Auctions opens on Sell") putBack() return end
    local a, b = pf.rows[1], pf.rows[2]
    local keepA, keepB = a.row, b.row
    a.row, b.row = row(20), row(1)
    a.post:SetText("Rung 10/10"); b.post:SetText("Post 20"); a.one:SetText("Post 1")
    P.SizeButtons(pf)
    for _, x in ipairs({ { a.ladder, "Ladder" }, { a.post, "Rung 10/10" }, { b.post, "Post 20" }, { a.one, "Post 1" } }) do
        t:ok(x[1]:GetWidth() + 0.5 >= F.Need(x[1], P.BUTTON_PAD), string.format("%s: %d wide, needs %d", x[2], math.floor(x[1]:GetWidth()), F.Need(x[1], P.BUTTON_PAD)))
    end
    t:near(a.post:GetWidth(), b.post:GetWidth(), 0.5, "one width a column, so the boxes stay in line")
    local left, right = a.text:GetLeft(), a.ladder:GetLeft()
    if left and right then t:ok(right - left >= 120, "the item's name keeps its room: " .. math.floor(right - left)) end
    a.row, b.row = keepA, keepB
    pcall(P.Fill, P)
    putBack()
    -- What TextFit notes: words close to both edges, not those a row starts at its left edge.
    t:ok(F.Near({ l = 1, r = 45 }, { l = 0, r = 46 }), "1 px each side: nearly touching")
    t:ok(not F.Near({ l = 9, r = 55 }, { l = 0, r = 64 }), "9 px each side: fine")
    t:ok(not F.Near({ l = 0, r = 40 }, { l = 0, r = 200 }), "words at a row's left edge: fine")
end)
