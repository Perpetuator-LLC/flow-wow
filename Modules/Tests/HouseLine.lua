-- Self-tests for the line that says which auction house this is (Items/HouseWords.lua) and for Flow's own check of it
-- (Items/HouseCheck.lua), 26.53.173. Same harness as Modules/Tests.lua.
--
-- The figures are the player's of 31 Dec 2026, 22:25, at Auctioneer Kresky, Booty Bay: 41,982 listings, 30 Heavy Leather (a vendor
-- gives 1.5s) quoted at 45s for 8 h with 9s leaving the purse, 2 Heavy Hide (2s) quoted at 12s for 24 h.
local _, ns = ...
local function coin(c) return string.format("%dc", math.floor(c + 0.5)) end
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
local function has(t, text, what, msg) t:ok((text or ""):find(what, 1, true) ~= nil, msg .. ": " .. tostring(text)) end
local LEATHER = { id = 987620001, name = "Heavy Leather", count = 30, have = 30, each = 294, vendor = 150 }
local BAG = { id = 987620002, name = "Red Woolen Bag", count = 1, have = 1, each = 1332, vendor = 700 }
-- fn with nothing learned yet, 8 hours chosen, the auction house open at `house`, and prices of its own at both.
local function at(house, fn, now)
    local HF, AH, P, HC = ns.houseFees, ns.auction, ns.posting, ns.houseCheck
    local _, _, own = AH.RealmKey()
    local neutral = own:gsub("%-[^%-]*$", "-Neutral")
    now = now or { [own] = { p = {}, t = {}, n = {} }, [neutral] = { p = {}, t = {}, n = {} } }
    swaps({ { AH, "house", house }, { P, "AtHouse", function() return true end }, { ns.db.ah, "duration", 2 }, { ns.db.ah, "now", now },
        { ns.db.ah, "sizes", { [own] = { n = 300081, at = 100 }, [neutral] = { n = 41982, at = 100 } } }, { ns.db.ah, "auctioneers", {} }, { ns.db.ah, "moves", {} },
        { HF, "kinds", { [LEATHER.id] = true, [BAG.id] = false } }, { HC, "visit", nil } }, function()
        ns.tests.WithLedger({ entries = {} }, function()
            HF.Dirty()
            fn(now[own], now[neutral], own, neutral)
        end)
    end)
    HF.Dirty()
end
local function flat(lines)
    local out = {}
    for i, l in ipairs(lines) do out[i] = type(l) == "table" and table.concat(l, " | ") or l end
    return table.concat(out, "\n")
end

ns:Register("test", "house line: every house says its name, what it keeps and the deposit, in money", function(t)
    local HF, W = ns.houseFees, ns.houseWords
    local own = HF.Own()
    at(nil, function()
        t:eq(W.Line(nil, coin), "|cffffd100" .. own .. " house:|r keeps 5% of a sale.", "at your own side's, nothing to post")
        t:eq(W.Line(LEATHER, coin), "|cffffd100" .. own .. " house:|r keeps 5% of a sale. Deposit for the next thing you post: 900c, back when it sells.", "30 Heavy Leather for 8 h")
        t:eq(W.Line(nil), "|cffffd100" .. own .. " house:|r keeps 5% of a sale.", "as Flow writes money")
    end)
    at("Neutral", function()
        t:eq(W.Line(nil), "|cffffd100Neutral house:|r keeps 15% of a sale, 10s more on 1g.", "at the neutral one")
        t:eq(W.Line(LEATHER), "|cffffd100Neutral house:|r keeps 15% of a sale, 10s more on 1g. Deposit for the next thing you post: 9s, back when it sells.", "what left the purse there, not the 45s quoted")
        has(t, W.Line(BAG), "post: 7s, back when it sells", "a single item: the whole of a vendor's price")
        for _, l in ipairs({ W.Line(LEATHER), flat(W.TipRows(LEATHER, true)) }) do t:ok(not l:find("times", 1, true), "never \"5 times\"") end
        swaps({ { HF, "Cut", function(h) return h == "Neutral" and 0.10 or 0.05 end }, { HF, "Back", function() return 0 end } }, function()
            has(t, W.Line(nil), "keeps 10% of a sale, 5s more on 1g", "by what the house asks, never by heart")
            has(t, W.Line(BAG), "7s, gone also when it sells", "nothing comes back: said")
        end)
        swaps({ { ns.posting, "AtHouse", function() return false end } }, function()
            t:eq(W.Line(nil), "No auction house is open. Flow reckons with the " .. own .. " house: it keeps 5% of a sale.", "away from both")
        end)
    end)
    swaps({ { HF, "Own", function() return "Alliance" end } }, function() t:ok(W.Name("x") == "Alliance house" and W.The("Alliance") == "the Alliance house" and W.The("Neutral") == "the neutral house", "an Alliance player's") end)
end)

ns:Register("test", "house line: pointing at it lays both houses side by side", function(t)
    local W, own = ns.houseWords, ns.houseFees.Own()
    at("Neutral", function()
        local all = flat(W.TipRows(LEATHER, false))
        has(t, all, "Neutral house: you're at this one", "which one this is")
        for what, line in pairs({ ["the cut"] = "Keeps of a sale | 5% | 15%", ["who sees them"] = "Who sees your auctions | the " .. own .. " | both sides", ["listings"] = "Listings when last seen | 300,081 | 41,982",
            ["on 1g"] = "Sells for 1g: it keeps | 5s | 15s", ["on 10g"] = "Sells for 10g: it keeps | 50s | 1.5g", ["whose deposit"] = "Deposit for Heavy Leather x30:",
            ["8 h"] = "    for 8 h | 9s | 9s", ["24 h"] = "    for 24 h | 27s | 27s", ["what becomes of it"] = "The deposit comes back when it sells. It's gone if it doesn't.",
            ["the other auctioneers"] = "Every auctioneer in this town is this one house." }) do has(t, all, line, what) end
        has(t, all, ns.posting.CTRL_HINT, "the rest under Ctrl")
        local full = flat(W.TipRows(LEATHER, true))
        has(t, full, "Deposit for one thing a vendor gives 1s for:\n    for 8 h | 20c | 1s\n    for 24 h | 60c | 3s", "with Ctrl: a single item, dearer there")
        has(t, full, "For a stack a vendor gives 1s for, the game says 3s at the neutral house for 24 h. Only 60c leaves your purse.", "and why the game's figure is another")
        has(t, flat(W.TipRows(nil, false)), "Deposit for one thing a vendor gives 1s for:", "nothing to post: a made-up one")
        has(t, flat(W.TipRows(BAG, false)), "Deposit for Red Woolen Bag:\n    for 8 h | 1.4s | 7s\n    for 24 h | 4.2s | 21s", "a bag")
        ns.db.ah.sizes = {}
        has(t, flat(W.TipRows(nil)), "Listings when last seen | not seen yet | not seen yet", "no list read yet")
    end)
    at(nil, function()
        local all = flat(W.TipRows(LEATHER, false))
        has(t, all, own .. " house: you're at this one", "at your own side's, the same")
        t:ok(not all:find("Every auctioneer", 1, true), "but for the town")
    end)
    -- Two columns on the right, each with one right edge.
    local function w(s) return #s * 5 end
    local out = W.Columns({ "title", { "a", "5%", "15%" }, { "b", "300,081", "41,982" } }, w)
    t:eq(out[1], "title", "a text stays one")
    t:ok(out[2][2]:sub(-3) == "15%" and out[3][2]:sub(-6) == "41,982", "the last one at the end")
    t:eq(w(out[2][2]) - w("5%"), w(out[3][2]) - w("300,081"), "the first ends as far from it in both")
    t:ok(W.Count(999) == "999" and W.Count(41982) == "41,982" and W.Count(1234567) == "1,234,567", "long numbers in threes")
end)

ns:Register("test", "house line: which house is better for a thing, only when both prices are known", function(t)
    local P, W, own = ns.posting, ns.houseWords, ns.houseFees.Own()
    at("Neutral", function(mine)
        local function line(row, now) return W.BothLine(row, P.CostOf(row), now) end
        t:eq(line(LEATHER, 1000), nil, "no price of your own side's: nothing")
        mine.p[LEATHER.id], mine.t[LEATHER.id] = 260, 1000
        t:eq(line(LEATHER, 1600), string.format("After fees: about 75s here, 74.1s at the %s house.", own), "30 at 2.94s less 15%, 30 at 2.6s less 5%")
        has(t, line(LEATHER, 1000 + 7200), "house (price seen 2 h ago).", "an older one says so")
        t:eq(line(LEATHER, 1000 + W.KNOWN + 1), nil, "over a day old: nothing")
        t:ok(ns.auction.house == "Neutral", "and you're still where you were")
    end)
    at(nil, function(_, there)
        there.p[BAG.id], there.t[BAG.id] = 2000, 1000
        t:eq(W.BothLine(BAG, P.CostOf(BAG), 1000), "After fees: about 12.7s here, 17s at the neutral house.", "the other way round")
        swaps({ { P, "AtHouse", function() return false end } }, function() t:eq(W.BothLine(BAG, P.CostOf(BAG), 1000), nil, "away from both: nothing") end)
    end)
end)

ns:Register("test", "click: the house line is on every view of Flow Auctions, at both houses", function(t)
    local H, P, AH, T, W, HF = ns.auctionHub, ns.posting, ns.auction, ns.trader, ns.houseWords, ns.houseFees
    if InCombatLockdown() or P.AtHouse() then return end
    local back, ctrl = H.Keep(), nil
    local ok, err = pcall(at, "Neutral", function()
        swaps({ { P, "Listed", function() return { LEATHER } end }, { P, "Share", function(fn) return fn() end }, { P, "FirstLive", function(l) return l[1] end }, { T, "Needs", function() return {} end },
            { ns.hands, "stand", { ctrl = function() return ctrl end } } }, function()
            local y
            for _, view in ipairs({ "sum", "sell" }) do
                H:Show(view)
                local f = H._Frame()
                t:ok(f.house:IsShown() and f.house:IsVisible(), view .. ": it's there")
                t:eq(f.house.text:GetText(), W.Line(LEATHER), view .. ": its words")
                local at_ = select(5, f.house:GetPoint(1))
                t:near(at_, y or at_, 0.1, view .. ": in the same place")
                y = at_
            end
            local m = H._Frame().house
            t:runs("pointed at", m:GetScript("OnEnter"), m)
            t:ok(GameTooltip:IsOwned(m) and GameTooltip:NumLines() > 8, "both houses come up")
            t:eq(P.over, m, "and Ctrl writes it again")
            t:runs("and go", m:GetScript("OnLeave"), m)
            t:eq(P.over, nil, "nothing left pointed at")
            AH.house = nil
            H:Show("sell")
            t:ok(m:IsShown() and m.text:GetText():find(HF.Own() .. " house:", 1, true) ~= nil, "at your own side's: there too, with its own: " .. tostring(m.text:GetText()))
        end)
    end)
    back()
    t:ok(ok, tostring(err))
end)

ns:Register("test", "house check: the deposit the game quotes tells the house", function(t)
    local C = ns.houseCheck
    t:eq(C.ByQuote(4500, 150, 30, 2, true), "Neutral", "45s for 30 Heavy Leather, 8 h")
    t:eq(C.ByQuote(1200, 200, 2, 3, true), "Neutral", "12s for 2 Heavy Hide, 24 h")
    t:eq(C.ByQuote(420, 700, 1, 3, false), "own", "a bag at three fifths for 24 h: your own side's")
    t:eq(C.ByQuote(180, 150, 2, 3, true), nil, "the same for a stack proves nothing: that's what the neutral one really takes")
    t:eq(C.ByQuote(3, 1, 1, 3, false), nil, "3 copper: nothing either")
    t:ok(C.ByQuote(420, 0, 1, 3) == nil and C.ByQuote(nil, 700, 1, 3) == nil and C.ByQuote(420, 700, 1, 1) == nil and C.ByQuote(1000, 700, 1, 2) == nil, "no vendor's price, no quote, 2 hours, or like neither: nothing")
end)

ns:Register("test", "house check: how long its list is tells the house", function(t)
    local C = ns.houseCheck
    t:eq(C.ByList(41982, 300081, 37241), "Neutral", "Kresky's")
    t:eq(C.ByList(277797, 300081, 37241), "own", "the Horde's")
    t:eq(C.ByList(110000, 300081, 37241), nil, "like neither")
    t:eq(C.ByList(50000, 60000, 37241), nil, "two houses alike in size: it can't say")
    t:eq(C.ByList(41982, nil, 37241), nil, "one of them never seen")
    local asks = {}
    for i, n in ipairs({ 312787, 307668, 277797, 300081, 43185 }) do asks[i] = { house = "r-Horde", n = n, at = i, done = true } end
    asks[6] = { house = "r-Neutral", n = 37241, at = 6, done = true }
    asks[7] = { house = "r-Neutral", n = 99, at = 7 }
    local s = C.SizesOf(asks)
    t:ok(s["r-Horde"].n == 300081 and s["r-Neutral"].n == 37241, "from the asks kept: not the camp's list, nor one never read whole")
end)

ns:Register("test", "house check: a house taken wrongly is put right, and remembered for its auctioneer", function(t)
    local C, AH, HF, own = ns.houseCheck, ns.auction, ns.houseFees, ns.houseFees.Own()
    if AH.IsOpen() then return end
    local moved
    at(nil, function(_, _, ownKey, neutralKey)
        local posts, entries = { { t = 50, house = own }, { t = 120, house = own } }, ns.db.ledger.entries
        entries[1] = { kind = "post", t = 120, house = own }
        local function rest(fn)
            swaps({ { ns.wholeList, "Rehouse", function(a, b) moved = { a, b } end }, { AH, "LoadHistory", function() end }, { ns.disposition, "Invalidate", function() end }, { ns.db, "postLog", { list = posts } },
                { ns.neutralHouse, "Note", function() end }, { ns.problems, "Note", function() end }, { ns.auctionHub, "IsOpen", function() return false end } }, fn)
        end
        rest(function()
            t:eq(C.Opened(own, false, 9858, "Auctioneer Test", 100), own, "taken for your own")
            t:ok(C.Quote(LEATHER, 4500, true, 2), "the quote is the neutral house's: put right")
            t:ok(AH.house == "Neutral" and HF.Cut() == 0.15, "its fees from now on")
            t:ok(moved and moved[1] == ownKey and moved[2] == neutralKey, "what is being read goes there")
            t:ok(posts[1].house == own and posts[2].house == "Neutral" and entries[1].house == "Neutral", "what was posted at this visit too, nothing older")
            local m = ns.db.ah.moves[1]
            t:ok(m and m.from == ownKey and m.to == neutralKey and m.at == 100, "and its prices, once the window is shut")
            t:ok(not C.List(300081, 101, 200), "a list against it: the quote counts")
            t:eq(C.Size("Neutral"), 41982, "and it isn't kept as that house's")
            AH.house = nil
            t:eq(C.Opened(own, true, 9858, "Auctioneer Test", 500), "Neutral", "the next time it's known from the start, whatever the auctioneer says")
            t:ok(C.NeutralBy("Auctioneer Test") == true and C.NeutralBy("Auctioneer Other") == nil and C.NeutralBy(nil) == nil, "and on the route")
            t:ok(AH.NeutralSpot({ map = 1454, npc = "Auctioneer Test" }), "a spot of that auctioneer")
            has(t, table.concat(C.Lines(), "\n"), "Auctioneer Test [9858]: Neutral, by the deposit the game quoted", "said in the diagnostics")
            -- By the list alone, and never against the auctioneer's own word.
            AH.house = nil
            C.Opened(own, false, 11, "Auctioneer List", 600)
            t:ok(C.List(41982, 601, 700) and AH.house == "Neutral", "its list is the neutral one's")
            AH.house = nil
            C.Opened(own, true, 12, "Auctioneer Mine", 800)
            t:ok(not C.List(41000, 801, 900) and AH.house == nil, "an auctioneer of your side: a short list moves nothing")
            t:ok(not C.List(41000, 100, 900), "a list asked for at the visit before says nothing of this one")
        end)
    end)
end)

ns:Register("test", "house check: the prices of such a visit move once it's over", function(t)
    local C, AH = ns.houseCheck, ns.auction
    if AH.IsOpen() or C.moving then return end
    local later = {}
    at(nil, function(_, _, ownKey, neutralKey)
        ns.db.ah.moves = { { from = ownKey, to = neutralKey, at = 100, till = 130 } }
        local hit, a, b
        swaps({ { ns.neutralHouse, "Shift", function(from, to, h, _, done) a, b, hit = from, to, h; later[#later + 1] = done end } }, function()
            C.Opened("Neutral", false, 9858, "Auctioneer Test", 100)
            C.Left()
            t:ok(C.visit == nil and a == ownKey and b == neutralKey, "from the one to the other")
            t:ok(hit(100) and hit(130) and not hit(90) and not hit(140), "only what was read at that visit")
            later[1](nil)
            t:ok(#ns.db.ah.moves == 1 and not C.moving, "no history to be had: kept for the next time")
            C.MoveOn()
            later[2](12)
            t:eq(#ns.db.ah.moves, 0, "moved: done with")
        end)
    end)
    C.moving = nil
end)
