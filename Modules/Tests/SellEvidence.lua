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

-- The rule as Flow Auctions runs it: 5% cut, 24 h auctions, copper prices taken, no raise.
local function weigh(t)
    local SE = ns.sellEvidence
    return SE.Weigh({ seen = t.seen, at = t.at, now = NOW, vendor = t.vendor, cut = 0.05, hours = 24, allowCopper = true,
        raise = 0, book = t.book, ours = t.ours, median = t.median, rate = t.rate })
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
