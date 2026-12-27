-------------------------------------------------------------------------------
-- Tests: prices learned from your own sales (Items/PriceLearn.lua, 26.52.69), and which letter goes with which post.
-------------------------------------------------------------------------------
local _, ns = ...

local DAY = 86400
local BOOK = { mn = 100, p10 = 110, p25 = 120, p50 = 140, u = 5000 }
local function post(id, day, each, sold, book)
    return { id = id, t = day * DAY, qty = 10, each = each, bk = book or BOOK, sold = sold and 10 or 0, back = sold and 0 or 10, out = sold and "sold" or "expired" }
end
local function plan(list, day, id, book)
    local LN = ns.priceLearn
    return LN.Plan(LN.Evidence(list, day * DAY), id or 1, { book = book or BOOK, cut = 0.05, dep = 2, vendor = 20, now = day * DAY })
end

ns:Register("test", "auction prices learned: a price is read by where it stands in the listings", function(t)
    local LN = ns.priceLearn
    local p = LN.Prices(BOOK)
    t:eq(table.concat(p, " "), "99 109 119 139 175 224", "the six steps of a book")
    t:eq(LN.StepOf(99, BOOK), 1, "under the cheapest")
    t:eq(LN.StepOf(50, BOOK), 1, "far under it: the same step")
    t:eq(LN.StepOf(119, BOOK), 3, "past the cheapest quarter")
    t:eq(LN.StepOf(500, BOOK), 6, "well over the middle price")
    t:eq(LN.StepOf(100, nil), nil, "no book: not known")
    local one = LN.Prices({ mn = 100, u = 3 })
    t:ok(one[1] == 99 and one[2] >= one[1] and one[6] == 160, "one listing: still a price at each step, going up")
    t:eq(LN.Result({ qty = 5 }), nil, "still up: no result")
    t:eq(LN.Result({ qty = 5, soldSeen = 9 }), 1, "seen sold on the house: sold")
    t:eq(LN.Result({ qty = 5, sold = 2, back = 3, out = "part", backKind = "expired" }), 0.4, "2 of 5 sold")
    t:eq(LN.Result({ qty = 5, back = 5, out = "cancelled", backKind = "cancelled" }), nil, "taken down: says nothing about the price")
end)

ns:Register("test", "auction prices learned: asks more while it sells, less when it comes back, and tries again later", function(t)
    local list = {}
    local p = plan(list, 1)
    t:eq(p.step, 1, "nothing known: the bulk goes just under the cheapest")
    t:ok(p.tryStep and p.tryStep > 1, "and a few go up dearer, to learn")
    -- Dear posts sell: the price climbs, a step at a time, further than under the cheapest.
    local day = 1
    for _ = 1, 12 do
        day = day + 0.5
        p = plan(list, day)
        list[#list + 1] = post(1, day, p.prices[p.step], true)
        if p.tryStep then list[#list + 1] = post(1, day, p.prices[p.tryStep], p.tryStep <= 4) end
    end
    p = plan(list, day + 0.5)
    t:ok(p.step >= 3, "it sold dearer each time: asks at step " .. p.step .. " now")
    t:ok(p.step <= 4, "but not where it came back")
    local high = p.step
    -- Then they come back unsold.
    for _ = 1, ns.priceLearn.RUN do
        day = day + 0.5
        list[#list + 1] = post(1, day, p.prices[high], false)
    end
    p = plan(list, day + 0.5)
    t:ok(p.step < high, "it stopped selling: down from step " .. high .. " to " .. p.step)
    -- A step that failed for long is still tried again after LN.RETRY.
    local bad = {}
    for d = 1, 30 do bad[#bad + 1] = post(1, d, 99, true); bad[#bad + 1] = post(1, d, 175, false); bad[#bad + 1] = post(1, d, 109, false) end
    t:eq(plan(bad, 30.5).tryStep, nil, "failed yesterday and 29 times before: no try today")
    t:ok(plan(bad, 34).tryStep ~= nil, "days later one goes up again: buyers may be back")
end)

ns:Register("test", "auction prices learned: other items teach a new one, by its kind of market", function(t)
    local LN = ns.priceLearn
    local few = { mn = 100, p10 = 110, p25 = 120, p50 = 140, u = 8 }
    local list = {}
    for i = 1, 8 do list[#list + 1] = post(100 + i, 1, 139, true); list[#list + 1] = post(200 + i, 1, 109, false, few) end
    local ev = LN.Evidence(list, DAY)
    local many, thin = LN.Chances(ev, 1, "many"), LN.Chances(ev, 1, "few")
    t:ok(many[4] > 0.6 and thin[4] < 0.2, "the middle price sold in big markets, came back in thin ones")
    for i = 2, #LN.STEPS do t:ok(many[i] <= many[i - 1] and thin[i] <= thin[i - 1], "a dearer step never sells more often: " .. i) end
    -- Twenty rungs in a minute are one market's word, not twenty.
    local rungs = {}
    for i = 1, 20 do rungs[i] = post(1, 1, 200 + i % 5, false) end
    local _, seen = LN.Chances(LN.Evidence(rungs, DAY), 1, "many")
    t:near(seen[6], 1, 0.001, "one result")
    -- A ladder with one sale and four back at one step: every cheaper step has a whole sale to its name.
    local mixed = { post(1, 1, 139, true) }
    for i = 1, 4 do mixed[#mixed + 1] = post(1, 1, 139 + i, false) end
    local ladder, behind = LN.Chances(LN.Evidence(mixed, DAY), 1, "many")
    t:near(behind[3], 1, 0.001, "one result for the cheaper step")
    t:ok(ladder[3] > LN.PRIOR[3] and ladder[4] < LN.PRIOR[4], "it reads better, the ladder's own step worse")
    -- Never worth less than a vendor pays, less the deposits.
    t:ok(LN.Worth(100, 0, 2, 50) >= 48, "nothing sells: a vendor's price is left")
end)

ns:Register("test", "auction prices learned: the bulk goes up first, then a few dearer ones", function(t)
    local LN = ns.priceLearn
    local p = { price = 99, tryStep = 2, tryPrice = 109 }
    local turn, n = LN.Turn(p, 20, {})
    t:ok(turn == "main" and n == 16, "16 of 20 first: " .. turn .. " " .. n)
    turn, n = LN.Turn(p, 4, { mainQty = 16 })
    t:ok(turn == "try" and n == 4, "then the other 4 as a try: " .. turn .. " " .. n)
    turn, n = LN.Turn(p, 40, { mainQty = 16, tried = true })
    t:ok(turn == "main" and n == 40, "one try a visit: the rest at the usual price")
    turn, n = LN.Turn(p, 200, { most = 5 })
    t:ok(turn == "main" and n == 5, "a dear thing still goes up a few at a time")
    t:eq(LN.Turn(p, 1, {}), "main", "a single one: no try")
    t:eq(LN.Turn(p, 1, { lastSold = true }), "try", "unless the last one sold")
    t:eq(LN.Turn({ price = 99 }, 20, {}), "main", "nothing worth a try: all of it")
    local list = { { id = 1, t = 50, plan = "main", qty = 9, dep = 90 }, { id = 1, t = 200, plan = "main", qty = 16, dep = 32 }, { id = 2, t = 300, plan = "try", qty = 1 } }
    local v = LN.Visit(list, 1, 100)
    t:ok(v.mainQty == 16 and not v.tried and v.dep == 2, "this visit's posts of this item only")
    local real = plan({}, 1)
    local coin = function(c) return c .. "c" end
    local why = LN.Why({ turn = "main", each = real.price, plan = real }, coin)
    t:ok(why:find("99c is just under the cheapest", 1, true) and why:find("to learn", 1, true), "said in words: " .. why)
    why = LN.Why({ turn = "try", each = real.tryPrice, plan = real }, coin)
    t:ok(why:find("A try at 109c", 1, true) ~= nil, "a try too: " .. why)
end)

ns:Register("test", "auction prices learned: Flow Auctions asks it, your own price still wins, and off is as before", function(t)
    local LN, P, B, D = ns.priceLearn, ns.posting, ns.auctionBook, ns.disposition
    local id = 999981
    local now = time()
    local keep = { log = ns.db.postLog, learn = ns.db.ah.learn, live = B.live[id], inv = rawget(D, "Inventory"), copper = ns.db.ah.copper, cache = LN.cache }
    local yours = P.Yours(id)
    local list = {}
    for i = 1, 8 do list[i] = post(id, 0, 119, true); list[i].t = now - 3 * DAY - i * 7200 end
    local ok, err = pcall(function()
        ns.db.postLog = { list = list, n = 8, testPairsGone = true, replayed = true }
        ns.db.ah.learn, ns.db.ah.copper = true, true
        LN.Dirty()
        B.live[id] = { at = now, levels = {}, s = BOOK, complete = true }
        D.Inventory = function() return { { id = id, name = "Test Leather", count = 20, action = "ah", ah = 100, ahAt = now, sell = 5 } } end
        local row = P.List()[1]
        t:ok(row and row.learn and row.each >= 119, "sold at 1.19s eight times: asks that or more, not 99c (" .. tostring(row and row.each) .. ")")
        t:ok(row and row.count < 20, "a few held back for a try")
        t:ok(P.HoverLines(0, nil, false, row.learn.why)[1] == row.learn.why, "the tooltip says why first")
        P.SetYours(id, nil, 77)
        row = P.List()[1]
        t:ok(row and row.each == 77 and not row.learn, "your own price wins")
        P.SetYours(id, nil, false)
        ns.db.ah.learn = false
        row = P.List()[1]
        t:ok(row and row.each == 99 and not row.learn and row.count == 20, "off: 1% under the cheapest, all of it")
    end)
    ns.db.postLog, ns.db.ah.learn, ns.db.ah.copper, B.live[id], D.Inventory = keep.log, keep.learn, keep.copper, keep.live, keep.inv
    P.SetYours(id, yours and yours.count or false, yours and yours.each or false)
    LN.cache = keep.cache
    t:ok(ok, "no error" .. (ok and "" or (": " .. tostring(err))))
    local okL, lines = pcall(LN.Lines)
    t:ok(okL and #lines >= 3, "the diagnostics' lines build" .. (okL and "" or (": " .. tostring(lines))))
end)

ns:Register("test", "auction prices learned: how long to list, in the hours an auction really has", function(t)
    local LN, P, L, B, D = ns.priceLearn, ns.posting, ns.ledger, ns.auctionBook, ns.disposition
    t:eq(LN.Length(1000, 0.4, 1, 0), 3, "a small deposit: the longest, for a dear price's sake")
    t:eq(LN.Length(80, 0.05, 30, 50), 2, "a deposit that eats the gain, and it hardly sells: the shorter")
    local ah = ns.db.ah
    local keep = { lives = ah.lives, dur = ah.duration, copper = ah.copper, learn = ah.learn, hold = L.Holding, back = L.BackSince, inv = rawget(D, "Inventory"), live = B.live[999982] }
    local ok, err = pcall(function()
        ah.lives = nil
        t:eq(P.HoursOf(2), 8, "the middle length is 8 hours here")
        ah.lives = { [3] = 47.98 * 3600 }
        t:eq(P.HoursOf(3), 48, "what the house's list says goes before what Flow supposes")
        ah.duration = nil
        local row = { learn = { dur = 3 } }
        t:eq(P.DurationOf(row), 3, "Auto: the row's own length")
        t:eq(P.DurationOf({}), 2, "nothing learned for it: the middle one")
        ah.duration = 1
        t:eq(P.DurationOf(row), 1, "a length you picked holds for everything")
        ah.duration = nil
        -- Bought to resell: what it cost holds the price until it has come back twice.
        ah.copper, ah.learn = true, true
        local back = 0
        L.Holding = function() return { left = 3, each = 2800 } end
        L.BackSince = function() return back, 0 end
        B.live[999982] = { at = time(), levels = {}, s = { mn = 2467, p10 = 2473, p25 = 2500, p50 = 2500, u = 700 }, complete = true }
        D.Inventory = function() return { { id = 999982, name = "Test Essence", count = 3, action = "ah", ah = 2467, ahAt = time(), sell = 1 } } end
        local r = P.List()[1]
        t:ok(r and r.resale and r.each >= 2800, "never back: not under what it cost")
        back = 2
        r = P.List()[1]
        t:ok(r and not r.resale and r.each < 2600 and r.learn ~= nil, "back twice: at what it fetches now (" .. tostring(r and r.each) .. ")")
    end)
    ah.lives, ah.duration, ah.copper, ah.learn = keep.lives, keep.dur, keep.copper, keep.learn
    L.Holding, L.BackSince, D.Inventory, B.live[999982] = keep.hold, keep.back, keep.inv, keep.live
    LN.Dirty()
    t:ok(ok, "no error" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "post log: what comes back is the dearest left, not the oldest; the letters are matched again once", function(t)
    local PL = ns.postLog
    local h = 3600
    local function make()
        local list = {}
        for i, x in ipairs({ { 12, 147 }, { 2, 74 }, { 2, 94 }, { 2, 107 }, { 2, 131 }, { 1, 131 } }) do
            list[i] = PL.Make(i, { t = i == 1 and 0 or 10 * h, id = 2319, name = "Medium Leather", qty = x[1], each = x[2] }, { src = "flow" })
        end
        return list
    end
    local list = make()
    list[1].soldSeen = 9 * h
    PL.Back(list, "Medium Leather", 12, "expired", 9.9 * h)
    t:eq(list[1].out, "expired", "12 back within 10 hours: the post of 12")
    t:eq(list[1].soldSeen, nil, "and it wasn't sold, whatever the house's list seemed to say")
    PL.Back(list, "Medium Leather", 2, "expired", 40 * h)
    t:eq(list[5].out, "expired", "2 back: the dearest 2")
    PL.Back(list, "Medium Leather", 1, "expired", 40 * h)
    t:eq(list[6].out, "expired", "1 back: the single one")
    t:ok(not list[2].out and not list[3].out, "the cheap ones aren't marked")
    local again = make()
    again[2].back, again[2].out = 2, "expired"
    local letters = { { t = 0, kind = "post" }, { t = 20 * h, kind = "sale", name = "Medium Leather", qty = 2, bid = 148 },
                      { t = 40 * h, kind = "expired", name = "Medium Leather", qty = 2 } }
    t:ok(PL.Replay(again, letters), "the letters put on again")
    t:ok(again[2].out == "sold" and again[5].out == "expired", "the 74c sold, the 1.31s came back")
    t:ok(not PL.Replay(again, { { t = 5, kind = "sale" } }), "a ledger that starts after the posts: left alone")
    t:eq(again[2].out, "sold", "nothing changed")
    -- A sale goes to the post at its very price, not to an older one a copper off.
    local two = { PL.Make(1, { t = 0, name = "Light Leather", id = 2318, qty = 20, each = 37 }), PL.Make(2, { t = 10 * h, name = "Light Leather", id = 2318, qty = 2, each = 38 }) }
    PL.Sold(two, "Light Leather", 2, 38, 20 * h)
    t:ok(two[2].out == "sold" and two[1].sold == 0, "2 at 38c: the 38c post sold, the old 37c one untouched")
    PL.Sold(two, "Light Leather", 20, 37.4, 20 * h)
    t:eq(two[1].out, "sold", "a letter's rounded price still finds its post")
    -- The sale notice carries the auction's number.
    list[3].aid = 77
    t:eq(PL.SoldNotice(list, 11 * h, 4, 77), list[3], "sold: the post with that number")
    t:eq(list[3].heard, 11 * h, "at that moment")
    t:eq(PL.SoldNotice(list, 11 * h, 3, 77), nil, "another notice: nothing")
    -- How long an auction really has.
    list[4].dur = 2
    local lives = {}
    list[4].aid = 78
    t:eq(ns.ownedAuctions.Lives(list, { { aid = 78, status = "up", left = 5 * h } }, 13 * h, lives), 1, "one read")
    t:eq(lives[2], 8 * h, "kept for that length")
    t:eq(list[4].life, 8 * h, "3 hours up and 5 left: 8 hours")
end)
