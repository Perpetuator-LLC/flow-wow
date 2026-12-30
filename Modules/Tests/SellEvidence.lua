-- Self-tests for what a material really sells for before Flow vendors it (26.51.27, Items/SellEvidence.lua).
-- Same harness as Modules/Tests.lua. All pure: prices, books and your sales are passed in; nothing is saved
-- and no game function is stood in for.
--
-- "Flow just sold Wild Steel Bloom and Heavy Leather, and I figured those would be better to sell in the
-- auction house."

local _, ns = ...

local HOUR, DAY = 3600, 86400
local NOW = 1797825596   -- (20 Dec 2026 21:19, the save the report came with)
local money = function(c) return tostring(math.floor(c)) .. "c" end

-- The rule as Flow Auctions runs it: 5% cut, a fifth of the vendor's price as the deposit, copper prices taken, no raise.
local function weigh(t)
    local SE = ns.sellEvidence
    return SE.Weigh({ seen = t.seen, at = t.at, now = NOW, vendor = t.vendor, cut = 0.05, dep = 0.20, allowCopper = true,
        raise = 0, book = t.book, ours = t.ours, median = t.median, rate = t.rate, looked = t.looked, none = t.none })
end
-- Flow's own functions stood in for while fn runs, then put back.
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
-- Ledger sale entries as Ledger.lua keeps them (bid: the letter's price for all of them; cut: the house's).
local function sale(name, qty, each, daysAgo)
    local bid = qty * each
    return { kind = "sale", name = name, qty = qty, bid = bid, cut = math.floor(bid * 0.05 + 0.5), t = NOW - daysAgo * DAY }
end

ns:Register("test", "sell evidence: your own sales, from the ledger, in the last 30 days", function(t)
    local SE = ns.sellEvidence
    local entries = {
        sale("Wild Steelbloom", 4, 138, 17), sale("Wild Steelbloom", 7, 74, 16), sale("Wild Steelbloom", 14, 69, 15),
        sale("Heavy Leather", 9, 243, 0.2), { kind = "post", name = "Wild Steelbloom", qty = 66, each = 68, t = NOW - 15 * DAY },
        { kind = "expired", name = "Wild Steelbloom", qty = 3, t = NOW - DAY },
    }
    local o = SE.Ours(entries, "Wild Steelbloom", NOW, 30)
    t:eq(o.n, 25, "25 sold within 30 days (15 to 17 days ago: a 14-day window would have missed them all)")
    t:ok(o.each > 50 and o.each < 90, "about the 69c a unit Flow Auctions' record shows, after the cut: " .. tostring(o.each))
    t:eq(SE.Ours(entries, "Wild Steelbloom", NOW, 14).n, 0, "none within 14 days")
    t:eq(SE.Ours(entries, "Wild Steelbloom", NOW, 14).everN, 25, "but it has sold before")
    t:eq(SE.Ours(entries, "Copper Ore", NOW, 30), nil, "never sold: nothing")
    t:eq(SE.Median({ NOW - 8 * DAY, 500, NOW - 3 * DAY, 94, NOW - 2 * DAY, 100, NOW - DAY, 221, NOW - HOUR, 50 }, NOW, 7), 97,
        "a week's median of the cheapest leaves out the 8-day-old point: 50, 94, 100, 221 -> 97")
end)

ns:Register("test", "sell evidence: Wild Steelbloom at a vendor's 50c, 5 hours old, kept for the auction house on your sales", function(t)
    local SE = ns.sellEvidence
    local ours = SE.Ours({ sale("Wild Steelbloom", 25, 73, 15) }, "Wild Steelbloom", NOW, SE.DAYS)
    local r = weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 50, ours = ours })
    t:ok(not r.pays and r.hold, "the cheapest alone doesn't pay, but it's held for the auction house")
    t:eq(r.from, "yours", "on your own sales")
    t:eq(ns.posting.BasisOf(50, r), nil, "and Flow Auctions asks from no price: it's looked up there first")
    local v = ns.disposition.MaterialVerdict("crafting material none of your professions use", 50, nil, money, false, r)
    t:eq(v.action, "ah", "the bag mark: the auction house")
    t:ok(v.reason:find("you sold 25 for", 1, true) ~= nil, "the reason says what it went by: " .. v.reason)
    t:ok(v.reason:find("Flow went by: cheapest 50c", 1, true) ~= nil, "with the price it set aside")
end)

ns:Register("test", "sell evidence: Heavy Leather's one 50c unit of 1,439 doesn't price it; the price past it does", function(t)
    local book = { t = NOW - 5 * HOUR, mn = 50, am = 1, u = 1439, dp = 450 }
    local r = weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 150, book = book })
    t:ok(r.pays, "past the one dumped unit (4.50s) it pays")
    t:eq(r.from, "past", "from the price past the cheapest few")
    t:eq(r.basis, 450, "Flow Auctions asks from 4.50s")
    t:eq(ns.posting.BasisOf(50, r), 450, "never from the 50c")
    t:ok(r.ask >= 440 and r.ask < 450, "1% under it: " .. tostring(r.ask))
    local v = ns.disposition.MaterialVerdict("crafting material none of your professions use", 50, nil, money, false, r)
    t:eq(v.action, "ah", "the bag mark: the auction house")
    t:ok(v.reason:find("1 of 1439 listed at it", 1, true) ~= nil, "and says how thin the cheapest was: " .. v.reason)
    -- Without the book (a save from before 26.51.27 kept none): your 90 sold at 2.23s each keep it.
    local SE = ns.sellEvidence
    local ours = SE.Ours({ sale("Heavy Leather", 90, 235, 3) }, "Heavy Leather", NOW, SE.DAYS)
    local r2 = weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 150, ours = ours })
    t:ok(r2.hold and r2.from == "yours", "no book: held on your own sales")
end)

ns:Register("test", "sell evidence: a true junk material, never sold over a vendor, still goes to the vendor", function(t)
    local r = weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 50 })
    t:ok(not r.pays and not r.hold, "never sold by you, no book: the vendor's")
    local SE = ns.sellEvidence
    local low = SE.Ours({ sale("Coarse Stone", 40, 52, 4) }, "Coarse Stone", NOW, SE.DAYS)
    r = weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 50, ours = low })
    t:ok(not r.hold, "sold, but for no more than a vendor pays after the cut and the deposit: still the vendor's")
    r = weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 50, median = 120 })
    t:ok(not r.hold, "a week's median alone, for something that never sold for you: not enough")
    local v = ns.disposition.MaterialVerdict("crafting material none of your professions use", 50, nil, money, false,
        weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 50 }))
    t:eq(v.action, "sell", "the bag mark: a vendor")
    t:ok(v.reason:find("never sold by you", 1, true) ~= nil, "and the reason says so: " .. v.reason)
end)

ns:Register("test", "sell evidence: a stale dump listing alone doesn't decide; a current deep one does", function(t)
    local SE = ns.sellEvidence
    local ours = SE.Ours({ sale("Wild Steelbloom", 25, 73, 15) }, "Wild Steelbloom", NOW, SE.DAYS)
    local thick = { t = NOW - 10 * 60, mn = 50, am = 900, u = 4960, dp = 50 }
    local fresh = weigh({ seen = 50, at = NOW - 10 * 60, vendor = 50, book = thick, ours = ours })
    t:ok(fresh.current and not fresh.hold and not fresh.pays, "a price 10 minutes old, 900 units deep: it says otherwise, the vendor's")
    local stale = weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 50, book = { t = NOW - 5 * HOUR, mn = 50, am = 900, u = 4960, dp = 50 }, ours = ours })
    t:ok(stale.hold, "the same 5 hours old: held for a fresh look")
    local noBook = weigh({ seen = 50, at = NOW - 10 * 60, vendor = 50, ours = ours })
    t:ok(noBook.hold, "fresh, but nothing says how deep it is: held")
    local other = weigh({ seen = 50, at = NOW - 10 * 60, vendor = 50, ours = ours, book = { t = NOW - 2 * DAY, mn = 70, am = 3, u = 800, dp = 90 } })
    t:ok(other.hold and other.book == nil, "a book of another price doesn't describe this one")
    local old = SE.Ours({ sale("Wild Steelbloom", 25, 73, 40) }, "Wild Steelbloom", NOW, SE.DAYS)
    t:ok(weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 50, ours = old, median = 97 }).hold,
        "sold for you over 30 days ago, and a week's median of 97c: held")
    t:ok(not weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 50, ours = old }).hold, "the old sales alone: the vendor's")
    t:ok(weigh({ seen = 120, at = NOW - 5 * HOUR, vendor = 50 }).pays, "a price that pays still pays, however old (it's looked up before posting)")
    t:eq(weigh({ vendor = 50 }), nil, "no price and no sales: nothing to go by")
    t:ok(weigh({ vendor = 50, ours = ours }).hold, "no price, but your sales: held")
end)

ns:Register("test", "sell evidence: Flow Seller's guard keeps a material another rule would vendor", function(t)
    local D, SE = ns.disposition, ns.sellEvidence
    local ours = SE.Ours({ sale("Heavy Leather", 90, 235, 3) }, "Heavy Leather", NOW, SE.DAYS)
    local held = weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 150, ours = ours })
    local item = { id = 4234, name = "Heavy Leather", classID = 7, sellPrice = 150, bound = false }
    local function v(rule) return { action = "sell", rule = rule, reason = "a spell reagent for other classes", whys = { { rule = rule, action = "sell" } } } end
    local w = D.KeepSold(v("otherClassReagent"), item, held, money)
    t:eq(w.action, "ah", "kept for the auction house")
    t:eq(w.whys[1].action, "ah", "and the tooltip's block says so too")
    t:ok(w.reason:find("you sold 90 for", 1, true) ~= nil, "with why: " .. w.reason)
    t:eq(D.KeepSold(v("yourChoice"), item, held, money).action, "sell", "your own choice to sell stands")
    local noPost = v("unusedMaterial"); noPost.noPost = true
    t:eq(D.KeepSold(noPost, item, held, money).action, "sell", "what this house can't take stays the vendor's")
    t:eq(D.KeepSold(v("otherClassReagent"), { id = 1, classID = 0, sellPrice = 150 }, held, money).action, "sell", "not a crafting material: not this guard's")
    t:eq(D.KeepSold(v("otherClassReagent"), item, weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 150 }), money).action, "sell",
        "no sales of yours: the vendor's")
    local weighed = v("unusedMaterial"); weighed.check = { pays = false }
    t:eq(D.KeepSold(weighed, item, held, money).action, "sell", "a verdict the one rule weighed already isn't weighed twice")
end)

ns:Register("test", "sell evidence: how the cheapest stood is kept from each look, 30 days", function(t)
    local B = ns.auctionBook
    local s = B.Summary(B.Levels({ { price = 50, q = 1 }, { price = 445, q = 100 }, { price = 455, q = 300 }, { price = 568, q = 1038 } }), 80)
    local c = B.CheapOf(s, NOW)
    t:eq(c.mn, 50, "the cheapest")
    t:eq(c.am, 1, "how many at it")
    t:eq(c.u, 1439, "how many listed")
    t:eq(c.dp, 455, "the price past the cheapest few (44 units, 3%, under it)")
    t:eq(B.CheapOf(B.Summary({}), NOW), nil, "nothing listed: nothing kept")
    local list = { [1] = { t = NOW - 31 * DAY }, [2] = { t = NOW - DAY }, [3] = "x" }
    B.PruneCheap(list, NOW, 30)
    t:ok(list[1] == nil and list[2] ~= nil and list[3] == nil, "older than 30 days: dropped")
end)

-------------------------------------------------------------------------------
-- 26.53.8: nothing marked for the auction house stays in your bags for good
-------------------------------------------------------------------------------
-- The save of 28 Dec 10:29: 30 Silk Cloth marked for the auction house, not in Flow Auctions' list ("0 things to
-- post") and not Flow Seller's. A vendor pays 1.5s; the whole read of 10:19:45 said 1.97s, your own search 20 s
-- later 1.96s (18 of 12,928 at it, 1.99s past them); you had sold 15 for 2.85s each after the cut.
local WHAT = "more than your professions need (23 kept, for First Aid: Silk Bandage)"
local function silkSales() return ns.sellEvidence.Ours({ sale("Silk Cloth", 15, 300, 10) }, "Silk Cloth", NOW, ns.sellEvidence.DAYS) end
local function silkBook() return { t = NOW - 9 * 60 + 20, mn = 196, am = 18, u = 12928, dp = 199 } end
local function mark(seen, r) return ns.disposition.MaterialVerdict(WHAT, seen, nil, money, false, r) end

ns:Register("test", "sell evidence: Silk Cloth at 1.97s against a vendor's 1.5s is the vendor's, its book read 20 seconds later", function(t)
    local r = weigh({ seen = 197, at = NOW - 9 * 60, vendor = 150, book = silkBook(), ours = silkSales(), median = 197 })
    t:ok(r.current and not r.hold and not r.pays, "nine minutes old, and its book a copper lower: a current price, too thin")
    t:eq(r.past, 199, "the price past the cheapest few was weighed too")
    local v = mark(197, r)
    t:eq(v.action, "sell", "the bag mark: a vendor, so Flow Seller sells it")
    t:ok(v.reason:find("more than a vendor, but too little", 1, true) ~= nil and v.reason:find("Flow wants 166c", 1, true) ~= nil, "the reason says what's true, with the numbers: " .. v.reason)
    t:ok(v.reason:find("18 of 12928 listed at 196c", 1, true) ~= nil, "and the book's own cheapest")
    local none = weigh({ seen = 197, at = NOW - 9 * 60, vendor = 150, ours = silkSales(), median = 197 })
    t:ok(none.current and not none.hold, "with no book at all: the same, it's what silk goes for")
    t:ok(ns.posting.Pays(230, 150, 0.05, 0.20) and not ns.posting.Pays(197, 150, 0.05, 0.20), "the strict rule stands: a tenth over the vendor after the cut and the deposit")
    t:ok(weigh({ seen = 240, at = NOW - 9 * 60, vendor = 150, book = silkBook(), ours = silkSales() }).pays, "at 2.40s it pays: the auction house")
end)

ns:Register("test", "sell evidence: whose book it is: the same look's or a later one's, never an older look at another price", function(t)
    local SE = ns.sellEvidence
    t:ok(SE.Matches({ mn = 196, t = NOW }, 197, NOW - 20), "read 20 seconds after the price: its book")
    t:ok(SE.Matches({ mn = 197, t = NOW - DAY }, 197, NOW), "older, at the same price: its book, as before")
    t:ok(not SE.Matches({ mn = 196, t = NOW - DAY }, 197, NOW), "older, at another price: not")
    t:ok(not SE.Matches({ no = true, t = NOW }, 197, NOW - 20), "a look that found nobody listing it has no book")
    t:ok(not SE.Matches({ mn = 196, t = NOW }, 197, nil), "a price of unknown age (another add-on's): only the same price")
    -- Yours is the cheapest: your own listings are left out of the book.
    local r = weigh({ seen = 160, at = NOW - 60, vendor = 150, book = { t = NOW - 60, mn = 300, am = 200, u = 900, dp = 300 }, ours = silkSales() })
    t:ok(r.pays and r.from == "past" and r.basis == 300, "yours at 1.60s, everyone else's from 3s: it pays at 3s")
    t:ok(mark(160, r).reason:find("yours or gone already", 1, true) ~= nil, "and says so")
end)

ns:Register("test", "sell evidence: a hold ends at the next look at the auction house: listed, or a vendor's", function(t)
    local SE = ns.sellEvidence
    local held = weigh({ seen = 197, at = NOW - 5 * HOUR, vendor = 150, ours = silkSales() })
    t:ok(held.hold, "a price five hours old, and you've sold it for more: held for a look")
    local v = mark(197, held)
    t:ok(v.action == "ah" and v.reason:find("until Flow has looked its price up there again", 1, true) ~= nil, "it says until when: " .. v.reason)
    t:ok(v.reason:find("is under what a vendor pays", 1, true) == nil and v.reason:find("over a vendor's 150c, but too little", 1, true) ~= nil, "1.97s is over 1.5s, and it says that")
    t:ok(mark(50, weigh({ seen = 50, at = NOW - 5 * HOUR, vendor = 150, ours = silkSales() })).reason:find("is no more than a vendor pays", 1, true) ~= nil, "under it: it says that")
    -- One odd fresh listing nobody has counted.
    local odd = weigh({ seen = 50, at = NOW - 60, vendor = 150, ours = silkSales(), median = 197 })
    t:ok(odd.hold and odd.odd and SE.UntilWords(odd):find("one odd listing", 1, true) ~= nil, "a fresh 50c, far under a week's 1.97s, with no book: held, and why")
    -- The look: thin, whether or not its book can be read.
    t:ok(not weigh({ seen = 197, at = NOW - 60, looked = NOW - 60, vendor = 150, ours = silkSales() }).hold, "looked up, still thin: the vendor's")
    t:ok(not weigh({ seen = 50, at = NOW - 60, looked = NOW - 60, vendor = 150, ours = silkSales(), median = 197 }).hold, "even a price far under the usual: it was looked up for this")
    t:ok(not weigh({ seen = 197, at = NOW - 6 * HOUR, looked = NOW - 6 * HOUR, vendor = 150, ours = silkSales() }).hold, "and it's still the vendor's six hours later: the mark doesn't turn back as the price ages")
    t:ok(not weigh({ seen = 197, looked = NOW - 60, vendor = 150, ours = silkSales() }).hold, "a price of unknown age (another add-on's), looked up: decided too")
    t:ok(weigh({ seen = 197, at = NOW - 2 * DAY, looked = NOW - 2 * DAY, vendor = 150, ours = silkSales() }).hold, "two days later it's an old price again: one more look")
    t:ok(weigh({ seen = 260, at = NOW - 60, looked = NOW - 60, vendor = 150, ours = silkSales() }).pays, "the look says 2.60s: listed")
end)

ns:Register("test", "sell evidence: a look that finds nobody listing it ends the hold too", function(t)
    local P = ns.posting
    local r = weigh({ seen = 160, at = NOW - 5 * DAY, looked = NOW - 60, none = true, vendor = 150, ours = silkSales() })
    t:ok(r.pays and not r.hold and r.from == "yours", "you've sold it for more: listed")
    t:ok(r.basis >= 298 and r.basis <= 300 and P.BasisOf(160, r) == r.basis, "at what yours went for, not at the old 1.60s: " .. tostring(r.basis))
    t:eq(P.AskHeld({ each = 90 }, r.ask, 150, 0.05, r), nil, "nor at a step in the old listings")
    t:ok(mark(160, r).reason:find("nobody else lists it", 1, true) ~= nil, "and it says so")
    local never = weigh({ looked = NOW - 60, none = true, vendor = 150 })
    t:ok(never.none and not never.pays and not never.hold, "never sold by you, never a price")
    t:eq(mark(nil, never).action, "sell", "the vendor's")
    t:eq(mark(nil, weigh({ looked = NOW - 60, none = true, vendor = 0 })).action, "ah", "no vendor buys it: not thrown away for that")
    never.rare = true
    t:ok(mark(nil, never).action == "ah" and mark(nil, never).reason:find("it's rare", 1, true) ~= nil, "nor is a rare one sold unpriced")
end)

ns:Register("test", "sell evidence: a look is kept with what a hold needs, and your own search brings the price", function(t)
    local B, SE, AH = ns.auctionBook, ns.sellEvidence, ns.auction
    local c = { t = NOW, mn = 196, am = 18, u = 12928, dp = 199 }
    local n = B.NextCheap(nil, c, NOW, { search = true, carried = true, md = 197 })
    t:ok(n.lk == NOW and n.md == 197 and n.mn == 196, "looked up while you carried it: when, and the week's median")
    n = B.NextCheap(n, { t = NOW + 60, mn = 197 }, NOW + 60, {})
    t:ok(n.lk == NOW and n.md == 197, "a whole read after it keeps both")
    t:eq(B.NextCheap(nil, { t = NOW, mn = 196 }, NOW, { search = true }).lk, nil, "looked up while you had none: nothing is decided for what you loot later")
    n = B.NextCheap(n, nil, NOW + 90, { search = true, carried = true })
    t:ok(n.no and n.lk == NOW + 90 and n.mn == nil, "nobody lists it: kept as that")
    t:eq(B.NextCheap(n, { t = NOW + 99, mn = 180 }, NOW + 99, {}).no, nil, "listed again: forgotten")
    swaps({
        { B, "Cheapest", function() return { [990020] = { t = NOW - HOUR, lk = NOW - HOUR, md = 197, no = true }, [990021] = { t = NOW - 9 * DAY, md = 500 } } end },
        { B, "Market", function() return {} end },
    }, function()
        local ev = SE.Gather(990020, "Zzz Test Cloth", NOW - HOUR, NOW)
        t:ok(ev.looked == NOW - HOUR and ev.none == true and ev.median == 197, "and read back, the price history loaded or not")
        t:eq(SE.Gather(990021, "Zzz Test Cloth", NOW, NOW).median, nil, "a median nine days old says nothing")
    end)
    local kept, price, at = {}, 197, NOW - 20
    swaps({ { AH, "Price", function() return price, at end }, { AH, "Keep", function(best) kept[#kept + 1] = best[4306] end } }, function()
        t:ok(AH.YourLook(4306, { unitPrice = 196, quantity = 18 }, NOW) and kept[1] == 196, "your search in the game's window said 1.96s: Flow's price now")
        price = 196
        t:ok(not AH.YourLook(4306, { unitPrice = 196, quantity = 18 }, NOW) and #kept == 1, "the same answer said again: nothing to do")
        t:ok(AH.YourLook(4306, { unitPrice = 196, quantity = 18 }, NOW + 120), "two minutes on: a newer look at it")
        t:ok(not AH.YourLook(4306, nil, NOW), "no answer: nothing")
    end)
end)

ns:Register("test", "sell evidence: the bag mark, Flow Auctions, Flow Seller and the route's step agree on every item", function(t)
    local P, D, LN = ns.posting, ns.disposition, ns.priceLearn
    local ours = silkSales()
    local thinBook = { t = NOW - 60, mn = 50, am = 1, u = 1439, dp = 450 }
    local cases = {
        { "thin, read just now", 197, { seen = 197, at = NOW - 9 * 60, vendor = 150, book = silkBook(), ours = ours } },
        { "thin and old, sold for more", 197, { seen = 197, at = NOW - 5 * HOUR, vendor = 150, ours = ours } },
        { "one odd listing, a good price past it", 50, { seen = 50, at = NOW - 60, vendor = 150, book = thinBook } },
        { "nobody lists it, sold for more", nil, { looked = NOW - 60, none = true, vendor = 150, ours = ours } },
        { "nobody lists it, never sold", nil, { looked = NOW - 60, none = true, vendor = 150 } },
        { "pays", 400, { seen = 400, at = NOW - 60, vendor = 150 } },
        { "never seen", nil, nil },
    }
    local rows = {}
    for i, c in ipairs(cases) do
        local r = c[3] and weigh(c[3]) or nil
        local v = mark(c[2], r)
        rows[i] = { id = 990030 + i, name = "Zzz Test " .. c[1], action = v.action, reason = v.reason, check = v.check, count = 5, stacks = 1, sell = 150, quality = 1, ah = c[2], ahAt = NOW - 60 }
    end
    local skipped, unpriced = {}, {}
    local list
    swaps({
        { D, "Inventory", function() return rows end },
        { P, "Cut", function() return 0.05 end }, { P, "Hours", function() return 24 end }, { P, "AllowCopper", function() return true end },
        -- (What its own sales say to ask: just under the cheapest, 49c, for the one with an odd listing.)
        { LN, "Ask", function(id) return id == 990033 and { each = 49, count = 5, turn = "main", plan = {} } or nil end },
    }, function() list = P.List(skipped, unpriced) end)
    local listed = {}
    for _, x in ipairs(list) do listed[x.id] = x end
    local left = {}
    for _, e in ipairs(P.LeftOut(rows, list, skipped, unpriced, nil, money)) do left[e.id] = e end
    for _, r in ipairs(rows) do
        local e = left[r.id]
        if r.action == "ah" then t:ok(listed[r.id] ~= nil or (e and e.ends and not e.odd), r.name .. ": listed, or held for a named reason with an end") end
        t:ok(r.action == "ah" or not listed[r.id], r.name .. ": a vendor's isn't listed")
    end
    t:ok(rows[1].action == "sell" and rows[5].action == "sell", "the thin one and the one nobody buys go to a vendor")
    t:ok(listed[990033] and listed[990033].each > 400, "the odd listing's: at the price past it, not 49c and left out")
    t:ok(listed[990034] and listed[990034].each > 280, "nobody lists it: at what yours sold for")
    t:ok(left[990032] and left[990032].why:find("until Flow has looked", 1, true) ~= nil, "the held one says what ends it")
    t:eq(#skipped, 0, "nothing marked for the auction house is called a vendor's by the list")
    local stacks, _, held = P.ToList(rows, true)
    t:ok(stacks == 5 and held == 1, "the route counts the same ones, and which is only to look up: " .. stacks .. ", " .. held)
    local by = {}
    for _, x in ipairs(list) do by[x.id] = x end
    local sum = ns.bagWorth.Sum(rows, { cut = 0.05, now = NOW, copper = true, row = function(r)
        if by[r.id] then return by[r.id] end
        return nil, nil, { id = r.id }
    end })
    t:eq(sum.wait, 2, "and what they'd bring counts neither the held one nor the one never seen")
end)

ns:Register("test", "sell evidence: what's held is said on the Sell page, the route's step and the diagnostics", function(t)
    local P = ns.posting
    local u = { { id = 1, name = "Silverleaf" }, { id = 2, name = "Silk Cloth", held = true } }
    local text = P.UnpricedText(u)
    t:ok(text:find("1 marked for the auction house has no price yet (Silverleaf)", 1, true) ~= nil, "the one with no price: " .. text)
    t:ok(text:find("1 held until its price is looked up here (Silk Cloth)", 1, true) ~= nil, "the held one apart: it has a price")
    t:ok(P.ShortNote(0, 0, 0, 1, "", P.HeldOf(u)):find("1 held until its price is looked up here.", 1, true) ~= nil, "and on the short line")
    t:eq(P.TripText(3, 600, false, money, 1), "Auction house: list 2 stack(s) (about 600c), look up the price of 1 more", "the step: what's to list, what's to look up")
    t:eq(P.TripText(2, 0, true, money, 2), "Bags full: Auction house: look up the price of 2 stack(s)", "only to look up: it doesn't say list")
    t:ok(P.TripWhy(3, false, 1):find("2 stacks in your bags sell best", 1, true) ~= nil and P.TripWhy(3, false, 1):find("a vendor's after that", 1, true) ~= nil, "and why")
    local rows = { { id = 7, name = "A", action = "ah", count = 2, sell = 150, ah = 160 }, { id = 8, name = "B", action = "ah", count = 1, bound = true }, { id = 9, name = "C", action = "sell", count = 1 } }
    local left = P.LeftOut(rows, {}, { { id = 7, each = 158, vendor = 150 } }, {}, nil, money)
    t:eq(#left, 2, "marked and not listed: both named, the vendor's not")
    t:ok(left[1].odd and left[1].why:find("158c", 1, true) ~= nil, "the mark and the list disagree: said, with the price: " .. left[1].why)
    t:ok(left[2].odd and left[2].why:find("soulbound", 1, true) ~= nil, "and so is one that can't be listed")
    -- (26.53.49) Kept over sessions, with what each side went by: one was gone by the time anybody looked.
    t:ok(left[1].kind == "not worth its price" and left[2].kind == "soulbound", "which way they disagree, without a name: " .. tostring(left[1].kind) .. ", " .. tostring(left[2].kind))
    rows[1].rule, rows[1].check = "oneRule", { ask = 170, vendor = 150, basis = 172 }
    local kept = P.KeepOdd({}, left[1], 1000, 16.4, 3)
    P.KeepOdd(kept, left[2], 1010, 26, 3)
    P.KeepOdd(kept, left[1], 1020, 36, 3)
    t:ok(#kept == 2 and kept[1].id == 7 and kept[1].times == 2 and kept[2].id == 8, "the same one again: one line, the newest first")
    local line = P.OddLine(kept[1], money)
    t:ok(line:find("36 s after login", 1, true) ~= nil and line:find("would ask 170c (from 172c)", 1, true) ~= nil and line:find("the list: would ask 158c", 1, true) ~= nil, "both prices, so what moved can be told: " .. line)
    for i = 1, P.ODD_KEEP + 3 do P.KeepOdd(kept, { id = 100 + i, kind = "soulbound", row = {} }, 2000 + i) end
    t:eq(#kept, P.ODD_KEEP, "only the last few")
    t:runs("a line with nothing known", P.OddLine, kept[1], money)
end)

ns:Register("test", "sell evidence: a material held from another rule's vendor is listed once its price pays", function(t)
    local D = ns.disposition
    local item = { id = 4234, name = "Heavy Leather", classID = 7, sellPrice = 150, bound = false }
    local function v() return { action = "sell", rule = "otherClassReagent", reason = "a spell reagent for other classes" } end
    t:eq(D.KeepSold(v(), item, weigh({ seen = 197, at = NOW - 5 * HOUR, vendor = 150, ours = silkSales() }), money).action, "ah", "held for a look")
    t:eq(D.KeepSold(v(), item, weigh({ seen = 260, at = NOW, looked = NOW, vendor = 150, ours = silkSales() }), money).action, "ah", "the look says 2.60s: the auction house, not the vendor for having gone up")
    t:eq(D.KeepSold(v(), item, weigh({ seen = 197, at = NOW, looked = NOW, vendor = 150, ours = silkSales() }), money).action, "sell", "still thin: the vendor's")
    t:eq(D.KeepSold(v(), item, weigh({ seen = 260, at = NOW, vendor = 150 }), money).action, "sell", "never sold by you: the other rule stands, as before")
end)

-- (26.53.60) Fourteen pages bought through Flow Trader for The Green Hills of Stranglethorn: the four left over said "bought
-- to resell: back on the auction house", at 5s against a vendor's 3.75s, and neither Flow Auctions nor Flow Seller took them.
-- One made-up thing in a bag slot, decided by Flow's real rules. o: { held (the ledger's), leftover (what the quest rule says),
-- ah, vendor, bound, copper, yours, refused, classID } -> its verdict, and the row the bags' list makes of it
local SLOT = 950
local function decided(o)
    local D, P, L = ns.disposition, ns.posting, ns.ledger
    SLOT = SLOT + 1
    local id = 990100 + SLOT
    local name = "Zzz Test Page " .. SLOT
    local link = "|cffffffff|Hitem:" .. id .. "::::::::1:::::::|h[" .. name .. "]|h|r"
    local v, row
    swaps({
        { D, "Describe", function() return { bag = 4, slot = SLOT, link = link, id = id, name = name, quality = 1, minLevel = 0, sellPrice = o.vendor, classID = o.classID or 12, bound = o.bound or false } end },
        { D, "AuctionQuote", function() return o.ah, NOW - HOUR end }, { D, "KindOf", function() return "Quest" end },
        { D, "Refused", function() return o.refused or false end }, { D, "NoCopper", function() return o.copper == false end },
        { ns.leftovers, "For", function() return o.leftover, o.leftover and "left over from a quest you've done (The Green Hills of Stranglethorn)" or nil end },
        { L, "Holding", function(n) return n == name and o.held or nil end }, { L, "BackSince", function() return 0, 0 end },
        { P, "Cut", function() return 0.05 end }, { P, "Hours", function() return 24 end }, { P, "AllowCopper", function() return o.copper ~= false end },
        { P, "GaveUp", function() return false end }, { P, "Yours", function() return o.yours end }, { ns.priceLearn, "Ask", function() return nil end },
    }, function()
        local seen = D:Decide(4, SLOT, link)
        v = {}
        for k, x in pairs(seen) do v[k] = x end
        row = { id = id, name = name, link = link, action = v.action, reason = v.reason, rule = v.rule, check = v.check, listed = v.listed, count = 1, stacks = 1,
            sell = D.VendorPays(id, o.vendor), quality = 1, bound = o.bound or nil, ah = o.ah, ahAt = NOW - HOUR }
        -- What everyone else makes of it: the list, the route's count, the sum, what's left out.
        local skipped, unpriced = {}, {}
        local list
        swaps({ { D, "Inventory", function() return { row } end } }, function() list = P.List(skipped, unpriced) end)
        v.inList, v.inRoute = #list, (P.ToList({ row }, P.AllowCopper()))
        v.odd = 0
        for _, e in ipairs(P.LeftOut({ row }, list, skipped, unpriced, nil, money)) do if e.odd then v.odd = v.odd + 1 end end
        v.sum = ns.bagWorth.Sum({ row }, { cut = 0.05, now = NOW, copper = P.AllowCopper() })
    end)
    -- (Its made-up slot is forgotten, and nothing else.)
    local partial = D.partial
    D.ForgetItems({ [id] = true })
    D.partial = partial
    return v
end

ns:Register("test", "sell evidence: what's left of a buy for your route isn't 'bought to resell'", function(t)
    -- The report: bought at 3.86s for the quest (no resale price), a vendor pays 3.75s, the cheapest is 3.86s.
    local v = decided({ held = { left = 1, each = 386 }, leftover = "sell", ah = 386, vendor = 375 })
    t:eq(v.action, "sell", "left over from a quest you've done: a vendor's")
    t:ok(not v.reason:find("bought to resell", 1, true), "and it doesn't say it was bought to resell: " .. v.reason)
    t:ok(v.inList == 0 and v.inRoute == 0 and v.sum.vendor == 375 and v.sum.ah == 0, "the list, the route and the sum say the same")
    v = decided({ held = { left = 1, each = 386 }, leftover = "keep", ah = 386, vendor = 375 })
    t:eq(v.action, "keep", "its quest still to do: kept for it, not put up for sale")
end)

ns:Register("test", "sell evidence: the mark in your bags never says auction house where Flow Auctions wouldn't list it", function(t)
    local deal = { left = 1, each = 386, resale = 500 }
    local function agrees(v, what)
        t:eq(v.odd, 0, what .. ": the mark and the list agree")
        t:eq(v.inRoute, v.inList, what .. ": the route counts what the list lists")
        t:ok((v.sum.ah > 0) == (v.inList > 0), what .. ": and what it'd bring goes by it")
    end
    -- A real resale deal, by the strict rule: 5s leaves 4s after the cut and the deposit, and 4.14s is wanted.
    local v = decided({ held = deal, leftover = "sell", ah = 386, vendor = 375 })
    t:eq(v.action, "sell", "a resale that would leave hardly more than a vendor pays: a vendor's")
    t:ok(v.reason:find("bought to resell, but the price Flow Auctions would ask (", 1, true) ~= nil, "saying why: " .. v.reason)
    agrees(v, "a thin resale")
    v = decided({ held = { left = 1, each = 386, resale = 600 }, leftover = "sell", ah = 386, vendor = 375 })
    t:ok(v.action == "ah" and v.resale and v.inList == 1, "bought to fetch 6s: back on the auction house, and listed")
    agrees(v, "a good resale")
    v = decided({ held = deal, leftover = "sell", ah = 386, vendor = 375, yours = { each = 450 } })
    t:ok(v.action == "ah" and v.inList == 1, "with a price of your own: listed, whatever it leaves")
    agrees(v, "at your price")
    -- Any other rule's mark is put to the list too.
    v = decided({ leftover = "ah", ah = 380, vendor = 375 })
    t:eq(v.action, "sell", "a rule that said the auction house by itself: a vendor's when the list wouldn't take it")
    t:ok(v.reason:find(": to a vendor", 1, true) ~= nil, "saying why: " .. v.reason)
    agrees(v, "another rule's")
    v = decided({ leftover = "ah", ah = 900, vendor = 375 })
    t:ok(v.action == "ah" and v.inList == 1, "worth it: still the auction house's")
    agrees(v, "another rule's, worth it")
    v = decided({ leftover = "ah", ah = 900, vendor = 375, bound = true })
    t:eq(v.action, "sell", "soulbound: it can't be listed")
    agrees(v, "soulbound")
    v = decided({ leftover = "ah", ah = 60, vendor = 10, copper = false })
    t:eq(v.action, "sell", "under a silver where the house takes no such price: a vendor's")
    agrees(v, "under a silver")
    v = decided({ leftover = "ah", ah = 900, vendor = 0, bound = true })
    t:ok(v.action == "keep" and v.reason:find("no vendor buys it", 1, true) ~= nil, "can't be listed and no vendor buys it: kept, and said: " .. v.reason)
    v = decided({ leftover = "ah", ah = 380, vendor = 375, refused = true })
    t:ok(v.action == "ah" and v.inList == 1, "vendors refused it: their price isn't one to beat")
    agrees(v, "refused by vendors")
end)

ns:Register("test", "sell evidence: a thing you chose to sell, not wear, is never sent to a vendor by the list", function(t)
    local D = ns.disposition
    local no = { kind = "not worth its price", why = "the price Flow Auctions would ask (5s) isn't worth posting against a vendor's 4s" }
    local v = D.NotListed({ action = "ah", listed = true, boe = true, reason = "you chose to sell it, not wear it" }, no, 400, 2)
    t:ok(v.action == "keep" and v.gaveUp and v.reason:find("wear it, or sell it to a vendor yourself", 1, true) ~= nil, "it stays, and says what you can do: " .. v.reason)
    v = D.NotListed({ action = "ah", reason = "x", price = { worth = true }, whys = { { action = "ah" } } }, no, 400, 2)
    t:ok(v.action == "sell" and v.price == nil and v.whys[1].action == "sell", "anything else goes, and nothing on it still says it's worth posting")
    v = { action = "ah", reason = "x" }
    t:ok(D.NotListed(v, nil, 400, 2) == v and v.action == "ah", "nothing against it: as it was")
end)

ns:Register("test", "sell evidence: in your own bags now, nothing is marked for the auction house and left off the list", function(t)
    local D, P = ns.disposition, ns.posting
    local rows = D:Inventory()
    local skipped, unpriced = {}, {}
    local list = P.List(skipped, unpriced)
    for _, e in ipairs(P.LeftOut(rows, list, skipped, unpriced, nil, money)) do
        t:ok(not e.odd, string.format("%s {%s}: %s", tostring(e.name), tostring(e.row.rule), e.why))
    end
    t:ok(#rows >= 0, "your bags were read")
end)

ns:Register("test", "click: your own price typed and cleared marks the thing again, by the rule", function(t)
    local P, K = ns.posting, ns.postPick
    local again = 0
    local was = ns.db.ah.yours
    ns.db.ah.yours = {}
    local ok, err = pcall(swaps, { { K, "DecideAgain", function() again = again + 1 end }, { ns.bagWorth, "Soon", function() end } }, function()
        P.SetYours(990200, nil, 450)
        t:eq(again, 1, "a price of yours: marked again (it's listed now, whatever it leaves)")
        P.SetYours(990200, nil, 460)
        t:eq(again, 1, "another price: nothing to mark again")
        P.SetYours(990200, nil, false)
        t:eq(again, 2, "cleared: by the rule again")
    end)
    ns.db.ah.yours = was
    if not ok then error(err, 0) end
end)

-- (26.53.60) Every verdict is decided again as your bags change, all of them at once as a vendor opens: the check stays cheap.
ns:Register("test", "sell evidence: asking the list about a mark reads your own sales only when the answer hangs on them", function(t)
    local D, P, LN = ns.disposition, ns.posting, ns.priceLearn
    local asked, rows = 0, 0
    local rowOf = P.RowOf
    local function item(id) return { id = id, name = "Zzz Test Hide", link = "|Hitem:" .. id .. "|h[Zzz Test Hide]|h", quality = 1, sellPrice = 100, classID = 7, bound = false } end
    local seen
    swaps({ { D, "AuctionQuote", function() return seen, NOW end }, { D, "KindOf", function() return "Trade Goods" end }, { D, "Refused", function() return false end },
        { ns.ledger, "Holding", function() return nil end }, { P, "Cut", function() return 0.05 end }, { P, "Hours", function() return 24 end },
        { P, "AllowCopper", function() return true end }, { P, "Yours", function() return nil end },
        { P, "RowOf", function(...) rows = rows + 1; return rowOf(...) end },
        { LN, "Ask", function() asked = asked + 1; return { each = 400, count = 1, turn = "main", plan = {} } end } }, function()
        seen = 300
        t:eq(D.ListRefuses({ action = "ah", rule = "x", check = { pays = true } }, item(990301)), nil, "decided by the list's own rule: taken")
        t:ok(rows == 0 and asked == 0, "and nothing is worked out for it")
        t:eq(D.ListRefuses({ action = "ah", rule = "x" }, item(990302)), nil, "the plain price pays: taken")
        t:ok(rows == 1 and asked == 0, "without a look at your own sales")
        seen = 110
        t:eq(D.ListRefuses({ action = "ah", rule = "x" }, item(990303)), nil, "the plain price doesn't, what yours sold for does: taken, as the list does")
        t:eq(asked, 1, "one look, for that one")
        t:eq(D.ListRefuses({ action = "keep", rule = "x" }, item(990304)), nil, "what's kept isn't asked about")
        t:eq(asked, 1, "no look")
    end)
end)
