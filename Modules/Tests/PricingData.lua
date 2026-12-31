-- Self-tests for the auction data that pricing will be judged by (0.35.919): each auction house's prices
-- apart (Auction.lua AH.HouseOf), no post from a price older than this visit (Posting.lua P.Fresh), the book
-- of an item's listings (AuctionBook.lua) and each post with what became of it (PostLog.lua).
-- "I want you to help me figure out how to look at this like an experiment and maximize profits by placing
-- our price where it will probably sell, without just matching the outliers."
-- Same harness as Modules/Tests.lua. Saved data touched for a moment (the neutral house's part of the
-- price history, B.live) is put back.

local _, ns = ...

ns:Register("test", "auction house: a neutral town's house is told apart from your faction's", function(t)
    local AH = ns.auction
    t:eq(AH.HouseOf("Horde", { 1454, 1414 }, "Horde"), "Horde", "a Horde auctioneer in Orgrimmar: the Horde house")
    t:eq(AH.HouseOf(nil, { 1446, 1414 }, "Horde"), "Neutral", "no faction said, in Tanaris (Gadgetzan): the neutral house")
    t:eq(AH.HouseOf(nil, { 9999, 1434 }, "Horde"), "Neutral", "a place inside Stranglethorn Vale (Booty Bay): neutral too")
    t:eq(AH.HouseOf(nil, { 1452 }, "Alliance"), "Neutral", "Everlook, for the Alliance as well")
    t:eq(AH.HouseOf(nil, { 1454 }, "Horde"), "Horde", "no faction said, in Orgrimmar: your own")
    t:eq(AH.HouseOf(nil, { 1413, 1414 }, "Horde", true), "Neutral", "an auctioneer who is there and has no side, at a camp in the Barrens: neutral")
    t:eq(AH.HouseOf("Horde", { 1413, 1414 }, "Horde", true), "Horde", "one of yours there: yours")
    t:eq(AH.HouseOf(nil, {}, "Horde"), "Horde", "nothing known: your own (where you sell)")
    t:eq(AH.HouseOf("Horde", { 1446 }, "Horde"), "Horde", "the auctioneer's own word comes first")
    local was = AH.house
    AH.house = "Neutral"
    local key, faction, home = AH.RealmKey()
    t:ok(key:sub(-8) == "-Neutral", "at a neutral house the prices go under its own key: " .. tostring(key))
    t:eq(home, (key:gsub("%-Neutral$", "")) .. "-" .. faction, "and your faction's key stays known (old prices fold into that one)")
    t:eq(AH.House(), "Neutral", "the house open now")
    -- (With the history loaded, the neutral house reads its own part of it.)
    if AH.root then
        local hadPart, hadNow = AH.root[key] ~= nil, ns.db.ah.now and ns.db.ah.now[key] ~= nil
        local before = AH.hist
        local h = AH:Prices(true)
        t:ok(AH.histKey == key and h ~= nil and (h ~= before or before == nil), "the neutral house's prices are a list of their own")
        AH.house = was
        AH:Prices(true)
        t:ok(AH.histKey ~= key, "away from it, your own again")
        if not hadPart and AH.root[key] and not next(AH.root[key]) then AH.root[key] = nil end
        if not hadNow and ns.db.ah.now then ns.db.ah.now[key] = nil end
    end
    AH.house = was
    t:ok(AH.RealmKey():sub(-8) ~= "-Neutral" or was == "Neutral", "put back")
end)

ns:Register("test", "auctions: Flow posts only from a price it read this visit", function(t)
    local P = ns.posting
    local now, opened = 100000, 99000
    -- The 5 Dec Medium Hide: Flow's price from a read 19 h old, its search not back yet.
    t:eq(P.Fresh(now - 19 * 3600, nil, true, opened, now, true), "wait", "its search is under way: wait for it")
    t:eq(P.Fresh(now - 19 * 3600, nil, false, opened, now, true), "look", "a price from yesterday and no search coming: look it up first")
    t:eq(P.Fresh(now - 19 * 3600, opened + 30, false, opened, now, true), "ok", "searched this visit (even with nothing listed): post")
    t:eq(P.Fresh(now - 19 * 3600, opened - 60, false, opened, now, true), "look", "a search from the visit before doesn't count")
    t:eq(P.Fresh(now - 300, nil, false, opened, now, true), "ok", "a price five minutes old: post")
    t:eq(P.Fresh(now - 19 * 3600, nil, false, opened, now, false), "ok", "a house Flow can't search: the price it has")
    t:eq(P.Fresh(nil, nil, false, opened, now, true), "look", "no price at all: look it up")
    t:ok(P.FreshWhy("wait"):find("still looking up", 1, true) ~= nil, "it says why it waits: " .. P.FreshWhy("wait"))
    t:ok(P.FreshWhy("look", 19 * 3600):find("19 h ago", 1, true) ~= nil, "and how old the price was: " .. P.FreshWhy("look", 19 * 3600))
    local AH = ns.auction
    t:ok(type(AH.LookNow) == "function" and type(AH.Pending) == "function" and type(AH.LookedAt) == "function", "the auction house can be asked for one item now")
    t:eq(AH.LookNow(nil), false, "nothing to look up: no search")
    if not P.AtHouse() then
        local ok, why = P:Post({ id = 4232, name = "Medium Hide", count = 1, each = 393 })
        t:ok(not ok and tostring(why):find("open the auction house", 1, true) ~= nil, "away from a house nothing is posted: " .. tostring(why))
    end
end)

ns:Register("test", "auction book: the prices at 5-50% of the units, the deep price and how many are under a post", function(t)
    local B = ns.auctionBook
    local lv = B.Levels({ { price = 120, q = 30 }, { price = 100, q = 2 }, { price = 130, q = 50 }, { price = 110, q = 8 }, { price = 120, q = 10 } })
    t:eq(#lv, 4, "rows at one price become one level")
    t:eq(lv[1].price, 100, "cheapest first")
    t:eq(lv[3].q, 40, "and their units add up")
    local s = B.Summary(lv, 7)
    t:eq(s.u, 100, "100 units listed")
    t:eq(s.n, 7, "in 7 auctions")
    t:eq(s.mn, 100, "the cheapest")
    t:eq(s.am, 2, "2 units at it")
    t:eq(s.p5, 110, "the 5th unit costs 110")
    t:eq(s.p10, 110, "the 10th 110")
    t:eq(s.p25, 120, "the 25th 120")
    t:eq(s.p50, 120, "the 50th 120")
    t:eq(s.mean, 124, "the mean, weighted by units")
    t:eq(s.mx, 130, "the dearest")
    t:eq(s.dp, 120, "deep price: past the cheapest 5 units (2 at 100, 8 at 110), the first price with that many under it")
    t:eq(B.Ahead(lv, 115), 10, "a post at 115 waits for 10 units")
    t:eq(B.Ahead(lv, 100), 0, "a post at the cheapest waits for none")
    t:eq(B.Deep(B.Levels({ { price = 100, q = 2 } })), nil, "a market of 2 units has no deep price")
    t:eq(B.Summary({}, 0).u, 0, "nothing listed: no units")
    local back = B.Unflat(B.Flat(lv, 2))
    t:eq(#back, 2, "the cheapest levels kept")
    t:eq(back[2].price, 110, "with their prices")
    t:eq(back[2].q, 8, "and units")
    t:ok(B.Words(s, function(c) return c .. "c" end):find("deep 120c", 1, true) ~= nil, "in words: " .. B.Words(s, function(c) return c .. "c" end))
    -- A search's whole answer (AH.Rows): yours left out of the book, kept as the book "now".
    local rows = ns.auction.Rows(3, function(i)
        return ({ { unitPrice = 393, quantity = 7, numOwnerItems = 7 }, { unitPrice = 325, quantity = 4 }, { bidAmount = 5 } })[i]
    end)
    t:eq(#rows, 2, "a row without a buyout is left out")
    t:eq(rows[1].price, 325, "cheapest first")
    t:eq(rows[2].ours, 7, "the units that are yours are known")
    local id = 999999901
    local reg = ns:Get("auctionRead", "book")
    t:ok(reg and reg.search and reg.listing and reg.done, "it follows whole reads and searches")
    local old, oldPlayer = B.live[id], B.playerAt
    pcall(reg.search, id, rows, true)
    local fp = B.ForPost(id, 393)
    t:ok(fp and fp.src == "search", "a post now goes with this visit's search")
    t:eq(fp and fp.ahead, 4, "4 units under ours (our own 7 aren't in the book)")
    t:eq(fp and fp.s and fp.s.ours, 7, "ours counted apart")
    t:ok(B.playerAt ~= oldPlayer, "a search Flow didn't ask for is the player's own: Flow's looks wait")
    B.live[id], B.playerAt = old, oldPlayer
end)

ns:Register("test", "post log: a sale letter for two posts, an expiry and the game's sale line find their posts", function(t)
    local PL = ns.postLog
    local h = 3600
    local list = {
        PL.Make(1, { t = 0, id = 4232, name = "Medium Hide", qty = 1, each = 393 }, { house = "Horde", src = "flow", priceAt = -7 * 60,
            book = { src = "read", age = 420, s = { u = 1441, mn = 397, p10 = 400, p25 = 410, p50 = 450, dp = 400 }, ahead = 0 } }),
        PL.Make(2, { t = 19 * h, id = 4232, name = "Medium Hide", qty = 6, each = 393 }, { house = "Horde", src = "flow", priceAt = 19 * h - 60 }),
        PL.Make(3, { t = 19 * h, id = 2319, name = "Medium Leather", qty = 85, each = 94 }, { src = "game" }),
        PL.Make(4, { t = 20 * h, id = 2319, name = "Medium Leather", qty = 4, each = 90 }, { src = "flow" }),
    }
    t:eq(list[1].bk.mn, 397, "a post keeps the book beside it")
    -- The game's line: the cheapest open post of that item is the one a buyer takes.
    local heard = PL.Heard(list, "Medium Leather", 21 * h)
    t:eq(heard and heard.n, 4, "of two Medium Leather posts, the one at 90 sells first")
    t:eq(list[4].heard, 21 * h, "and when is kept")
    -- One letter, 7 at 3.93s: our 1 and our 6, bought together.
    local touched, unplaced = PL.Sold(list, "Medium Hide", 7, 2751 / 7, 22 * h)
    t:eq(#touched, 2, "one letter covers both posts")
    t:eq(unplaced, 0, "all 7 placed")
    t:eq(list[1].out, "sold", "the first sold")
    t:eq(list[2].out, "sold", "and the second")
    t:ok(list[1].merged and list[2].merged, "both marked: one letter for two posts")
    -- An expired letter can't be for a post younger than the shortest auction.
    local _, notYet = PL.Back(list, "Medium Leather", 4, "expired", 22 * h)
    t:eq(notYet, 4, "a post 2 hours old didn't expire")
    t:eq(list[3].back, 0, "nor on the older one: 3 hours isn't long enough to have expired either")
    PL.Back(list, "Medium Leather", 85, "expired", 50 * h)
    t:eq(list[3].out, "expired", "the 85 came back two days later")
    local tot = PL.Totals(list)
    t:eq(tot.posts, 4, "4 posts")
    t:eq(tot.sold, 2, "2 sold")
    t:eq(tot.back, 1, "1 back")
    t:eq(tot.open, 1, "1 still up")
    t:eq(tot.stale, 0, "none posted from a price over an hour old")
    local line = PL.Line(list[1], function(c) return math.floor(c) .. "c" end, function() return "12-05" end)
    t:ok(line:find("min 397c", 1, true) and line:find("1 sold (one letter with another post)", 1, true), "in one line: " .. line)
    t:ok(ns:Get("ledgerEntry", "postLog") ~= nil, "it follows the ledger")
    local ok, lines = pcall(PL.Lines, 3)
    t:ok(ok and type(lines) == "table" and tostring(lines[1]):find("Flow: posts kept", 1, true) ~= nil, "the diagnostics' lines build" .. (ok and "" or (": " .. tostring(lines))))
end)

-- (0.35.923) What sells, who sells it, how soon we're undercut (AuctionBook.lua B.Observe, Market.lua).
ns:Register("test", "auction market: units gone between two looks, and the sellers at the cheapest", function(t)
    local B = ns.auctionBook
    local prev = { { price = 100, q = 5 }, { price = 110, q = 10 }, { price = 120, q = 20 } }
    local cur = { { price = 95, q = 3 }, { price = 110, q = 4 }, { price = 120, q = 25 } }
    t:eq(B.Gone(prev, cur), 11, "5 gone at 100 and 6 at 110; the new 3 at 95 and the 5 more at 120 hide nothing")
    t:eq(B.Gone(prev, {}), 35, "sold out: everything went")
    t:eq(B.Gone(nil, cur), 0, "no look before: nothing to compare")
    local a, n = B.Sellers({ { price = 100, o = "A" }, { price = 100, o = "B" }, { price = 104, o = "C" }, { price = 110, o = "D" }, { price = 100, o = "A" } }, 100)
    t:eq(a, 2, "2 sellers at the cheapest (one of them twice)")
    t:eq(n, 3, "3 within 5% of it")
    t:eq(B.Sellers({ { price = 100 } }, 100), nil, "the game named nobody: not known")
    local d = B.AddSample({}, 1, 1, 1, 2)
    B.AddSample(d, 2, 2, 2, 2); B.AddSample(d, 3, 3, 3, 2)
    t:eq(#d, 6, "at most 2 comparisons kept")
    t:eq(d[1], 2, "the oldest goes")
    local dm = B.Demand({ 0, 10, 3600, 0, 5, 300 })
    t:near(dm.perHour, 15 / 3900 * 3600, 0.01, "units gone an hour over all looks")
    t:near(dm.short, 60, 0.01, "and between looks minutes apart (nearly all bought)")
    t:eq(dm.n, 2, "two comparisons")
    t:eq(B.Demand({}), nil, "none: nothing to say")
    -- A look compared with the one before (Flow's own saved market, put back after).
    local id = 999999902
    local db = ns.db.ah
    local hadMkt = db.mkt ~= nil
    local m = B.Market()
    local hadKey = next(m) ~= nil
    local e = { lv = { t = 1000, src = "read", l = B.Flat(prev) } }
    B.Observe(id, e, cur, 1600, "search", nil)
    t:ok(m[id] and m[id].d[2] == 11 and m[id].d[3] == 600, "11 gone in 10 minutes, kept")
    t:eq(e.lv.t, 1600, "and this look is the one the next is compared with")
    B.Observe(id, e, cur, 1660, "search", nil)
    t:eq(#m[id].d, 3, "a look a minute later isn't compared")
    B.Observe(id, e, cur, 1660 + 13 * 3600, "read", nil, { sm = 4, s5 = 6 })
    t:eq(#m[id].d, 3, "nor one 13 hours later (too much happens between)")
    t:eq(m[id].sm, 4, "a whole read's sellers at the cheapest are kept")
    m[id] = nil
    if not hadKey then db.mkt[ns.auction.RealmKey()] = nil end
    if not hadMkt then db.mkt = nil end
end)

ns:Register("test", "post log: how soon a post at the front was undercut", function(t)
    local PL = ns.postLog
    local function post(n, ahead, house)
        return PL.Make(n, { t = 0, id = 4232, name = "Medium Hide", qty = 3, each = 393 },
            { house = house, src = "flow", hours = 24, book = { src = "search", age = 10, s = { u = 100, mn = 397 }, ahead = ahead } })
    end
    local list = { post(1, 0, "Horde"), post(2, 4, "Horde"), post(3, 0, "Neutral") }
    local same = { { price = 393, q = 5 }, { price = 400, q = 10 } }
    t:eq(PL.SeenIn(list, 4232, same, 30, "Horde"), 0, "a look within the minute after posting doesn't count")
    PL.SeenIn(list, 4232, same, 600, "Horde")
    t:eq(list[1].ok, 600, "10 minutes on, others at the same price only: still in front")
    t:eq(list[1].cut, nil, "not undercut")
    PL.SeenIn(list, 4232, { { price = 390, q = 2 } }, 2400, "Horde")
    t:eq(list[1].cut, 2400, "40 minutes on, 2 under ours: undercut")
    PL.SeenIn(list, 4232, { { price = 380, q = 2 } }, 3000, "Horde")
    t:eq(list[1].cut, 2400, "only the first time counts")
    t:ok(not list[2].cut and not list[2].ok, "a post with units under it from the start isn't followed")
    t:ok(not list[3].cut and not list[3].ok, "nor a look at another house")
    local st = PL.ItemStats(list, 4232, 2 * 86400)
    t:eq(st.posts, 3, "3 posts of it")
    t:eq(st.front, 1, "1 at the front, followed")
    t:eq(st.cut[1], 40, "undercut after 40 minutes")
    local line = PL.Line(list[1], function(c) return c .. "c" end, function() return "12-11" end)
    t:ok(line:find("undercut after 40 min", 1, true) ~= nil, "in its line: " .. line)
end)

ns:Register("test", "auction market: Flow looks again at what you sell every 5 minutes, never while you search", function(t)
    local M, B, PL = ns.market, ns.auctionBook, ns.postLog
    local ids = M.Pick({ 5, 6 }, { { id = 6 }, { id = 7 }, { id = 8 } }, function(id) return id ~= 8 end, 3)
    t:eq(table.concat(ids, ","), "5,6,7", "what you have up first, then what you hold that's listed there")
    t:eq(#M.Pick({ 5, 6 }, { { id = 7 } }, function() return true end, 2), 2, "at most so many a round")
    local now = 100000
    t:eq(M.Due(now, now - M.EVERY, 0, true, true, false), true, "5 minutes on: look again")
    t:eq(select(2, M.Due(now, now - 100, 0, true, true, false)), "not yet", "not sooner")
    t:eq(select(2, M.Due(now, now - M.EVERY, now - 30, true, true, false)), "you're searching", "not while you search yourself")
    t:eq(select(2, M.Due(now, now - M.EVERY, 0, true, true, true)), "searching", "not while Flow's own searches run")
    t:eq(select(2, M.Due(now, now - M.EVERY, 0, false, true, false)), "off", "not when it's turned off")
    t:eq(select(2, M.Due(now, now - M.EVERY, 0, true, false, false)), "can't search here", "not where it can't search")
    local was = M.On()
    M.SetOn(false); t:eq(M.On(), false, "the tick box turns it off")
    M.SetOn(true); t:eq(M.On(), true, "and on")
    M.SetOn(was)
    local found
    for _, def in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if tostring(def.label):find("every 5 minutes at the auction house", 1, true) then found = def end
    end
    t:ok(found and found.group == "loot" and found.topic == "auctions", "its tick box is with loot and selling, filed under auctions")
    local list = { PL.Make(1, { t = 0, id = 4232, name = "Medium Hide", qty = 1, each = 393 }, { book = { s = { u = 1 }, ahead = 0 } }) }
    list[1].cut = 2400
    local line = M.Line("Medium Hide", { sm = 3, s5 = 5, st = now - 60 }, B.Demand({ 0, 10, 3600 }), PL.ItemStats(list, 4232, now), now)
    t:ok(line:find("10.0 gone an hour", 1, true) and line:find("3 sellers at the cheapest", 1, true) and line:find("undercut median 40 min", 1, true),
        "an item in one line: " .. line)
    local ok, lines = pcall(M.Lines, 5)
    t:ok(ok and tostring(lines[1]):find("Flow: the market at", 1, true) ~= nil, "the diagnostics' lines build" .. (ok and "" or (": " .. tostring(lines))))
    t:ok(type(ns.commands.market) == "function", "/flow market")
end)
