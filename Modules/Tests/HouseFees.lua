-- Self-tests for what each auction house keeps (26.53.73). Same harness as Modules/Tests.lua.
--
-- The figures are the player's of 29 and 30 Dec 2026: 26 posts at the neutral house in Booty Bay (24 h: 3 times the vendor's
-- price as the deposit, 8 h: once), five sale letters from there (a cut of 15%), and the Horde's own (60%, 20%; 5%).

local _, ns = ...

local HOUR = 3600
local function coin(c) return string.format("%dc", math.floor(c + 0.5)) end
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
-- The post log's posts as they went up at Booty Bay: { id, name, count, asked each, vendor }.
local function posted(n, id, name, qty, each, vendor, house, dur, t)
    local HF = ns.houseFees
    return { n = n, t = t or 1000, id = id, name = name, qty = qty, each = each, house = house, dur = dur, hrs = ns.posting.HoursOf(dur),
        dep = vendor * qty * HF.GUESS[HF.Side(house)].quote[dur], com = qty > 1 or nil, sold = 0, back = 0 }
end
local function ledgerPost(house, dur, vendor, qty, paid)
    local HF = ns.houseFees
    local d = vendor * qty * HF.GUESS[HF.Side(house)].quote[dur]
    return { kind = "post", name = "X", house = house, dur = dur, vendor = vendor, qty = qty, deposit = d, com = qty > 1 or nil, paid = paid and d * paid or nil }
end
-- The five letters: name, count, bid, cut, what the letter held, the vendor's price.
local LETTERS = {
    { "Kingsblood", 35, 1715, 257, 2088, 30 }, { "Fadeleaf", 7, 1449, 217, 1757, 125 }, { "Medium Leather", 40, 3120, 468, 3852, 50 },
    { "Thick Leather", 12, 5868, 880, 7148, 300 }, { "Red Woolen Bag", 1, 1332, 199, 3233, 700 },
}
local function letter(l, t)
    return { kind = "sale", name = l[1], qty = l[2], bid = l[3], cut = l[4], money = l[5], back = l[5] - l[3] + l[4], vendor = l[6], t = t or 5000 }
end

ns:Register("test", "house fees: the cut and the deposit are learned a house at a time", function(t)
    local HF, L = ns.houseFees, ns.ledger
    ns.tests.WithLedger({ entries = {} }, function()
        HF.Dirty()
        local own = HF.Own()
        t:ok(HF.Cut(own) == 0.05 and HF.Cut("Neutral") == 0.15, "nothing learned: 5% at your own, 15% at the neutral one")
        t:ok(HF.Quote(own, 2) == 0.2 and HF.Quote(own, 3) == 0.6 and HF.Quote("Neutral", 2) == 1 and HF.Quote("Neutral", 3) == 3, "and the deposits read on 29 Dec")
        t:near(HF.Times(2), 5, 0.01, "five times as high")
        local e = ns.db.ledger.entries
        for _ = 1, 30 do e[#e + 1] = { kind = "sale", name = "X", qty = 1, bid = 1000, cut = 40, house = own } end
        for _ = 1, 4 do e[#e + 1] = ledgerPost(own, 2, 100, 3) end
        for _ = 1, 25 do e[#e + 1] = ledgerPost("Neutral", 3, 100, 10) end
        for _, l in ipairs(LETTERS) do local x = letter(l); x.house = "Neutral"; e[#e + 1] = x end
        HF.Dirty()
        t:near(HF.Cut(own), 0.04, 0.001, "your own house's letters, whatever came from the other since")
        t:near(HF.Cut("Neutral"), 0.15, 0.001, "the neutral one's by its own")
        t:near(L.Cut(own), 0.04, 0.001, "the ledger's cut is this one")
        t:near(L.DepositRateOf(e, nil, own), 0.2, 0.001, "25 posts at the neutral house since: your own deposit is still a fifth")
        t:near(L.DepositRateOf(e, nil, "Neutral"), 3, 0.001, "and the neutral one 3 times the vendor's price")
        t:near(L.DepositRateOf({}, nil, "Neutral", 1), 1, 0.001, "no post there: what the house is first taken for")
        -- What the purse says, once it was measured twice.
        e[#e + 1] = ledgerPost("Neutral", 3, 100, 10, 0.2)
        HF.Dirty()
        t:eq(HF.Paid("Neutral", true), 1, "one measurement: not yet")
        e[#e + 1] = ledgerPost("Neutral", 3, 100, 10, 0.2)
        HF.Dirty()
        t:near((HF.Paid("Neutral", true)), 0.2, 0.001, "two: a fifth of the quote")
        t:near(HF.Dep("Neutral", 3, true), 0.6, 0.001, "so a post costs that")
        t:near(HF.Sunk("Neutral", 3, true), 0, 0.001, "and all of it comes back with a sale")
        t:eq((HF.Paid("Neutral", false)), 1, "single items are counted apart")
        t:eq((HF.Paid(own, true)), 1, "and so is the other house")
    end)
    HF.Dirty()
    t:eq(HF.HouseOfCut(5868, 880, "Horde"), "Neutral", "15% of 58.68s: the neutral house's letter")
    t:eq(HF.HouseOfCut(5868, 293, "Horde"), "Horde", "5%: your own")
    t:eq(HF.HouseOfCut(8, 0, "Horde"), nil, "8 copper: can't tell")
end)

ns:Register("test", "house fees: a letter finds its house and its post, and says what was kept of the deposit", function(t)
    local HF, PL = ns.houseFees, ns.postLog
    local own = HF.Own()
    local list = {
        posted(1, 4304, "Thick Leather", 12, 489, 300, own, 3), posted(2, 4304, "Thick Leather", 12, 489, 300, "Neutral", 3, 2000),
        posted(3, 5763, "Red Woolen Bag", 1, 1332, 700, "Neutral", 3),
    }
    local e = letter(LETTERS[4])
    PL.Letter(list, e)
    t:ok(list[2].out == "sold" and list[1].sold == 0, "the same thing up at both for the same price: the 15% letter is the neutral post's")
    t:ok(e.house == "Neutral" and e.com, "and the ledger's entry is that house's")
    t:ok(e.quoted == 10800 and e.back == 2160 and e.kept == 8640, "1.08g quoted, 21.6s back: the rest counted as kept (" .. tostring(e.kept) .. ")")
    local bag = letter(LETTERS[5])
    PL.Letter(list, bag)
    t:ok(bag.back == 2100 and bag.quoted == 2100 and bag.kept == nil and not bag.com, "the bag: all 21s back, nothing kept")
    -- What comes back unsold: the one whose time is up, with its own deposit.
    list = { posted(1, 1, "Kingsblood", 8, 50, 30, own, 3, 0), posted(2, 1, "Kingsblood", 8, 50, 30, "Neutral", 2, 100) }
    local back = { kind = "expired", name = "Kingsblood", qty = 8, t = 9 * HOUR, deposit = 1 }
    PL.Letter(list, back)
    t:ok(list[2].out ~= nil and list[1].out == nil, "after 9 hours it's the 8-hour one's, not the 24-hour one's")
    t:ok(back.house == "Neutral" and back.deposit == 240, "with the deposit of that post: " .. tostring(back.deposit))
end)

ns:Register("test", "house fees: what's lost at one house never gives a thing up at the other", function(t)
    local HF, P, AH, L = ns.houseFees, ns.posting, ns.auction, ns.ledger
    local ID, NAME = 990021, "Test Hide"
    swaps({ { ns.db.ah, "posts", {} }, { ns.db.ah, "postsNeutral", {} }, { AH, "house", nil }, { ns.api, "ItemInfo", function() return NAME end } }, function()
        ns.tests.WithLedger({ entries = {} }, function()
            local e = ns.db.ledger.entries
            for i = 1, P.MAX_UNSOLD + 1 do e[i] = { kind = "expired", name = NAME, qty = 1, deposit = 900, house = "Neutral", t = i } end
            for _, house in ipairs({ HF.Own(), "Neutral" }) do P.Records(house)[ID] = { name = NAME, posted = 9, lastDeposit = 900, lastGain = 50, postedAt = 1 } end
            t:eq((L.BackSince(NAME)), 0, "at home nothing came back")
            t:ok(not P.GaveUp(ID), "so it isn't given up there")
            AH.house = "Neutral"
            t:ok(L.BackSince(NAME) > P.MAX_UNSOLD, "at the neutral house it did")
            t:ok(P.GaveUp(ID), "and is given up there")
            t:ok(not HF.Home(P.GaveUp, ID) and AH.house == "Neutral", "asked as if at home, and back again after")
        end)
    end)
    HF.Dirty()
end)

ns:Register("test", "house fees: what was kept before is parted by house, once", function(t)
    local HF = ns.houseFees
    local log = { posted(1, 1, "A", 2, 50, 10, "Horde", 3, 10), posted(2, 1, "A", 2, 50, 10, "Neutral", 3, 20), posted(3, 2, "B", 1, 50, 10, "Horde", 2, 30) }
    local entries = { { kind = "post", id = 1, t = 20 }, { kind = "post", id = 2, t = 30 }, { kind = "sale", bid = 1449, cut = 217 }, { kind = "sale", bid = 1449, cut = 72 }, { kind = "buy" },
        { kind = "sale", name = "A", qty = 2, bid = 100, cut = 15, money = 97 } }
    log[2].sold = 2
    t:eq(HF.TagOld(entries, log, "Horde"), 3, "a post and two sales were the neutral house's")
    t:ok(entries[6].quoted == 60 and entries[6].back == 12 and entries[6].kept == 48, "an old letter: 12 of the 60 quoted came back")
    t:ok(entries[1].house == "Neutral" and entries[1].dur == 3 and entries[2].house == "Horde" and entries[3].house == "Neutral" and entries[4].house == "Horde", "each named")
    local recs, neutral = { { name = "A", posted = 2, lastDeposit = 60, lastGain = 65, postedAt = 20 }, { name = "B", posted = 1, lastDeposit = 2, postedAt = 30 } }, {}
    t:eq(HF.PartRecords(recs, neutral, log, function() return 10 end, 0.05), 1, "one record held the neutral house's last post")
    t:ok(neutral[1].lastDeposit == 60 and neutral[1].posted == 1, "that's the neutral one's now")
    t:ok(recs[1].postedAt == 10 and recs[1].posted == 1 and recs[1].lastDeposit == 12, "and your own has its own last post back")
    t:near(recs[1].lastGain, 75, 0.01, "with what that one was to bring")
    t:eq(HF.PartRecords(recs, neutral, log, function() return 10 end, 0.05), 0, "a second time: nothing left to part")
end)

ns:Register("test", "house fees: what a post cost is read from your purse, or left as not known", function(t)
    local PS, PL = ns.postSent, ns.postLog
    t:eq(PS.PaidOf({ m0 = 50000, m1 = 47840, moves = 1 }, 10800), 2160, "one fall of 21.6s after a quote of 1.08g: that's what it cost")
    for why, p in pairs({ ["didn't change"] = { m0 = 1, moves = 0 }, ["more than once"] = { m0 = 9, m1 = 5, moves = 2 }, ["went up"] = { m0 = 5, m1 = 9, moves = 1 },
        ["more left"] = { m0 = 90000, m1 = 10, moves = 1 }, ["before hadn't"] = { m0 = 9, m1 = 5, moves = 1, mixed = true }, ["not all"] = { m0 = 9, m1 = 5, moves = 1, part = true } }) do
        local paid, said = PS.PaidOf(p, 100)
        t:ok(paid == nil and tostring(said):find(why, 1, true) ~= nil, "not known: " .. tostring(said))
    end
    -- As it happens: sent, taken, and the gold a moment later.
    local gold, later = 50000, nil
    swaps({ { PS, "Money", function() return gold end }, { PS, "After", function(_, fn) later = fn end } }, function()
        ns.tests.WithLedger({ entries = {} }, function()
            local rec = { id = 4304, name = "Thick Leather", qty = 12, each = 489, deposit = 10800, t = 77, commodity = true }
            PS.PurseStart(rec)
            PL.Add({ id = 4304, name = "Thick Leather", qty = 12, each = 489, deposit = 10800, t = 77, house = "Neutral", dur = 3, com = true }, "flow")
            ns.db.ledger.entries[1] = { kind = "post", id = 4304, qty = 12, each = 489, deposit = 10800, t = 77 }
            rec.counted = 12
            PS.PurseSoon(rec)
            gold = 47840
            PS.MoneyMoved(); PS.MoneyMoved()
            later()
            local p = ns.db.postLog.list[#ns.db.postLog.list]
            t:ok(p.paid == 2160 and p.m0 == 50000 and p.m1 == 47840, "kept on the post: " .. tostring(p.paid))
            t:eq(ns.db.ledger.entries[1].paid, 2160, "and in the ledger, where the house's share is learned")
            t:ok(PL.Line(p, coin, function() return "12-30" end):find("deposit 10800c quoted, 2160c paid", 1, true) ~= nil, "quote against paid in the diagnostics")
            t:eq(PS.purse, nil, "done with")
        end)
    end)
    ns.houseFees.Dirty()
end)

ns:Register("test", "post tooltip: each, in all, what reaches you, and the deposit", function(t)
    local P = ns.posting
    local function lines(c, full)
        local out = {}
        for i, l in ipairs(P.CostLines(P.Reckon(c), coin, full)) do out[i] = l[1] end
        return out, table.concat(out, "\n")
    end
    -- At your own house: 6 at 1.31s, a vendor's price of 50c, 24 hours.
    local l, all = lines({ n = 6, each = 131, cut = 0.05, vendor = 50, hours = 24, quote = 180 })
    t:eq(l[1], "6 at 131c each: 786c in all", "each and the total")
    t:eq(l[2], "If all sell you get 747c, after the 5% cut", "what reaches you")
    t:eq(l[3], "Deposit now: 180c for 24 h. Back if it sells, lost if not.", "and the deposit")
    t:eq(#l, 3, "three lines: " .. all)
    t:eq((lines({ n = 1, each = 131, cut = 0.05, vendor = 50, hours = 24, quote = 30 }))[1], "One at 131c", "Post 1: just the one")
    l = lines({ n = 6, each = 131, cut = 0.05, vendor = 50, hours = 24, quote = 180 }, true)
    t:ok(l[4] and l[4]:find("A vendor pays 300c for them: selling here leaves 447c more", 1, true) ~= nil, "with Ctrl, against a vendor: " .. tostring(l[4]))
    -- 12 Thick Leather at the neutral house.
    local thick = { n = 12, each = 489, cut = 0.15, vendor = 300, hours = 24, quote = 10800, back = 0.2 }
    local rows = P.CostLines(P.Reckon(thick), coin)
    t:ok(rows[3][1]:find("Only about 2160c of it comes back if it sells", 1, true) ~= nil, "a fifth comes back: " .. rows[3][1])
    t:ok(rows[3][2] and rows[4] and rows[4][2] and rows[4][1]:find("more than the sale leaves", 1, true) ~= nil and #rows == 4, "1.08g to sell for 49.9s: in the warning's colour, and said")
    t:ok(P.RowTotal(thick, coin):find("5868c !", 1, true) ~= nil, "and marked on its row")
    -- All of the list in a line.
    local tot = P.Totals({ thick, P.Reckon{ n = 6, each = 131, cut = 0.05, vendor = 50, quote = 180 } })
    t:ok(tot.n == 2 and tot.all == 5868 + 786 and tot.cost == 10980 and tot.returns == 2340 and tot.heavy, "all of them together")
    t:ok(P.TotalText(tot, coin):find("All 2 together: asked |cffffffff6654c|r", 1, true) ~= nil and P.TotalText(tot, coin):find("10980c", 1, true) ~= nil, P.TotalText(tot, coin))
    t:eq(P.TotalText(P.Totals({}), coin), "", "an empty list: no line")
end)

ns:Register("test", "click: pointing at Post 6, Post 1 and Post next says what they bring and cost", function(t)
    if InCombatLockdown() then return end
    local P, H = ns.posting, ns.auctionHub
    local row = { id = 2319, name = "Medium Leather", count = 6, have = 8, each = 131, vendor = 50, yours = true }
    local said, asked = {}, 0
    local putBack = H.Keep()
    swaps({ { P, "AddCost", (function(was) return function(r, one)
            asked = asked + 1
            said[#said + 1] = r and P.CostLines(P.CostOf(one and P.ForPost(r, true) or r), coin)[1][1] or "nothing"
            return was(r, one)
        end end)(P.AddCost) },
        { P, "FeeFor", function() return 180 end }, { P, "AtHouse", function() return true end }, { P, "Listed", function() return { row } end }, { P, "FirstLive", function(l) return l[1] end } }, function()
        H:Show("sell")
        local pf = P._Frame()
        local r = pf.rows[1]
        local was = r.row
        r.row = row
        for _, b in ipairs({ r.post, r.one, pf.next, H._Frame().postBar }) do
            local ok, err = pcall(function() b:GetScript("OnEnter")(b); b:GetScript("OnLeave")(b) end)
            t:ok(ok, "pointing at it: " .. tostring(err))
        end
        r.row = was
    end)
    putBack()
    t:eq(said[1], "6 at 131c each: 786c in all", "Post 6")
    t:eq(said[2], "One at 131c", "Post 1")
    t:eq(said[3], said[1], "the page's Post next")
    t:eq(said[4], said[1], "and the bar's")
    t:eq(asked, 4, "one row's deposit asked for each, never the list's")
    t:eq(P.over, nil, "nothing left pointed at")
end)

ns:Register("test", "neutral house: what pays only at your own side's keeps its mark and isn't put up", function(t)
    local HF, P, D, AH = ns.houseFees, ns.posting, ns.disposition, ns.auction
    -- Something at 1s, a vendor pays 50c: worth it at home (a fifth down), not there (all of a vendor's price down).
    t:ok(P.Pays(100, 50, 0.05, HF.GUESS.own.quote[2]), "at home it pays")
    t:ok(not P.Pays(100, 50, 0.15, HF.GUESS.Neutral.quote[2]), "at the neutral house it doesn't: 15% and the whole vendor's price")
    local v = D.Elsewhere({ action = "sell", reason = "a vendor" }, { action = "ah", reason = "worth 131c" })
    t:ok(v.action == "ah" and v.elsewhere and v.reason:find("not this one", 1, true) ~= nil, "its mark stays the auction house, and says which")
    t:eq(D.Elsewhere({ action = "sell" }, { action = "sell" }).action, "sell", "a vendor's at both is a vendor's")
    swaps({ { AH, "house", "Neutral" }, { P, "Yours", function() return nil end } }, function()
        local r = { id = 990022, name = "Test Leather", count = 7, action = "ah", ah = 131, sell = 50, elsewhere = true, reason = "x" }
        local row, left, waits = P.RowOf(r, 0.15)
        t:ok(row == nil and waits == nil and left and left.elsewhere and left.have == 7, "not on the list, and known as left for home")
        local out = P.LeftOut({ r }, {}, { left }, {}, nil, coin)
        t:ok(out[1] == nil or not out[1].odd, "not a disagreement of mark and list")
    end)
    t:ok(P.HomeText(7):find("7 left for your own auction house: worth posting there, not here", 1, true) ~= nil, "said shortly")
    t:ok(P.ShortNote(3, 0, 0, 0, "", 0, nil, nil, P.HomeText(7)):find("7 left for your own", 1, true) ~= nil and P.HomeText(0) == "", "on the list's line")
end)

-- 31 Dec: O'reely's window had the line, Graves', a few steps away in the same house, didn't: it came once in seven days.
ns:Register("test", "neutral house: said at every visit, by that house's own numbers, and never at your own side's", function(t)
    local HF, H, AH, OW = ns.houseFees, ns.auctionHub, ns.auction, ns.ownedAuctions
    local function words() return table.concat(H.HouseLines(), " / ") end
    t:eq(HF.Differs(0.15, 5), "15% cut, deposits 5 times your own side's", "the words")
    t:eq(HF.Differs(0.15, 5, true), "15% cut, 5x deposits", "and the short ones, for the Sell page")
    t:eq(HF.Differs(0.12, 1.2), "12% cut", "a deposit like your own side's isn't said to be dearer")
    swaps({ { AH, "house", nil }, { OW, "OtherLine", function() return nil end }, { ns.db.ah, "duration", 2 } }, function()
        ns.tests.WithLedger({ entries = {} }, function()
            HF.Dirty()
            t:eq(words(), "", "at your own side's: nothing")
            AH.house = "Neutral"
            local first = words()
            t:eq(first, "|cffc69bffNeutral house:|r 15% cut, deposits 5 times your own side's.", "at a neutral one: the line")
            AH.house = nil   -- (its window closed)
            t:eq(words(), "", "and at your own side's right after: nothing")
            AH.house = "Neutral"
            t:eq(words(), first, "the next auctioneer, minutes later: the same line")
            swaps({ { OW, "OtherLine", function() return "yours at home" end } }, function()
                t:ok(#H.HouseLines() == 2 and #H.SumLines({}, {}, {}, true, coin, H.HouseLines()) <= H.LINES, "with what's up at home: both have a row of the Summary")
            end)
            swaps({ { HF, "Cut", function(h) return h == "Neutral" and 0.10 or 0.05 end }, { HF, "Times", function() return 3 end } }, function()
                t:ok(words():find("10% cut, deposits 3 times", 1, true) ~= nil, "it goes by what the house asks: " .. words())
                t:ok(HF.TipLines()[2]:find("10% cut, deposits 3 times your own side's. Your own side's house keeps 5%", 1, true) ~= nil, "the tooltip too")
            end)
        end)
    end)
    HF.Dirty()
end)

ns:Register("test", "neutral house: the Sell page says it beside Post next, at a neutral house only", function(t)
    local HF, H, P, AH, T = ns.houseFees, ns.auctionHub, ns.posting, ns.auction, ns.trader
    if InCombatLockdown() or P.AtHouse() then return end
    local back = H.Keep()
    local ok, err = pcall(swaps, { { AH, "house", "Neutral" }, { P, "Listed", function() return {} end }, { P, "Share", function(fn) return fn() end },
        { T, "Needs", function() return {} end } }, function()
        H:Show("sell")
        local m = P._Frame().house
        t:ok(m:IsShown() and m.text:GetText() == HF.Here(true), "at a neutral house: " .. tostring(m.text:GetText()))
        t:runs("pointed at", m:GetScript("OnEnter"), m)
        t:ok(GameTooltip:IsOwned(m), "the fuller words come up")
        t:runs("and go", m:GetScript("OnLeave"), m)
        AH.house = nil
        H:Show("sell")
        t:ok(not m:IsShown(), "then at your own side's: no mark")
        AH.house = "Neutral"
        H:Show("sell")
        t:ok(m:IsShown(), "and back at a neutral one: there again")
    end)
    back()
    t:ok(ok, tostring(err))
end)

ns:Register("test", "neutral house: the route's step says when its auctioneer is a neutral one", function(t)
    local P, N, AH = ns.posting, ns.nav, ns.auction
    local spot = { map = 1434, x = 0.27, y = 0.77 }
    local goal = { key = "auctionhouse", points = { spot } }
    t:ok(AH.NeutralSpot(spot) and not AH.NeutralSpot({ map = 1454 }) and not AH.NeutralSpot(nil), "Booty Bay's zone, not Orgrimmar, not nowhere")
    swaps({ { N, "Spot", function() return spot end } }, function()
        local lines = P.TripNote(goal)
        t:ok(lines and lines[1]:find("neutral auction house: " .. ns.houseFees.NeutralWords(), 1, true) ~= nil, "on its card: " .. tostring(lines and lines[1]))
        t:eq(P.TripNote({ key = "repair", points = { spot } }), nil, "not on another step there")
        spot = { map = 1454 }
        t:eq(P.TripNote(goal), nil, "the route picks your own side's: nothing")
    end)
end)

ns:Register("test", "neutral house: its auctions are kept apart, and shown from the other", function(t)
    local OW, HF = ns.ownedAuctions, ns.houseFees
    local own, now = HF.Own(), 10000
    local posts = { posted(1, 2319, "Medium Leather", 5, 78, 50, "Neutral", 3), posted(2, 2319, "Medium Leather", 5, 78, 50, own, 3, 1100) }
    OW.MarkAll(posts, {}, { { id = 2319, q = 5, price = 390, status = "sold" } }, now, own)
    t:ok(posts[1].soldSeen == nil and posts[2].soldSeen == now, "sold at your own house: the one at the neutral house isn't")
    OW.MarkAll(posts, {}, {}, now + 1, own)
    t:ok(posts[1].out == nil and posts[1].soldSeen == nil, "your own list without it: it's still up")
    local list = OW.FromPosts(posts, "Neutral", now)
    t:ok(#list == 1 and list[1].q == 5 and list[1].status == "up" and list[1].left == 1000 + 24 * HOUR - now, "from the posts: 5 up, and when they end")
    t:eq(#OW.FromPosts(posts, "Neutral", now + 30 * HOUR, now + 29 * HOUR), 0, "ended, and the mailbox opened since: not counted for ever")
    swaps({ { ns.db, "owned", { at = 9000, list = {} } }, { ns.auction, "house", nil } }, function()
        ns.tests.WithLedger({ entries = {} }, function()
            ns.db.postLog.list = posts
            local h = OW.Houses(now)
            t:ok(h[1].house == own and #h[1].list == 0 and h[2].house == "Neutral" and #h[2].list == 1, "read at home since, and the neutral one's still known")
            local line = OW.OtherLine(now, coin)
            t:ok(line and line:find("At the neutral house", 1, true) ~= nil and line:find("1 up, 332c if all sell, the last ends about", 1, true) ~= nil, "the Summary's line: " .. tostring(line))
            t:ok(line and line:find("reach any mailbox", 1, true) ~= nil, "and where its gold comes")
            ns.db.postLog.list = {}
            t:eq(OW.OtherLine(now, coin), nil, "nothing there: no line")
        end)
    end)
    HF.Dirty()
end)

ns:Register("test", "price learn: the length and the deposit go by the house you're at", function(t)
    local LN, HF = ns.priceLearn, ns.houseFees
    local list = { posted(1, 1, "A", 10, 50, 10, HF.Own(), 2, 10), posted(2, 1, "A", 10, 50, 10, "Neutral", 3, 20) }
    t:near(LN.Visit(list, 1, 0, HF.Own()).dep, 2, 0.001, "at home: a fifth of a vendor's price, not the last post's")
    t:near(LN.Visit(list, 1, 0, "Neutral").dep, 10, 0.001, "at the neutral house: its own")
    t:eq(LN.Length(1000, 0.4, 1, 0, 200), 2, "a deposit that isn't given back: the long one costs three times that even sold")
    t:near(ns.posting.Gain(100, 50, 2, 0.05, 20), 50, 0.001, "and it comes off the gain")
end)
