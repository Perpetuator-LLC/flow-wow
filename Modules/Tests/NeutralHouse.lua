-- Whose auction house is this? A neutral one outside the goblin towns (Items/NeutralHouse.lua), 26.53.136.
local _, ns = ...
local function with(...) return ns.tests.With(...) end
local CAMP = { map = 1413, x = 0.4992, y = 0.2946 }
local function flat(_, map, x, y) return 1, (map - 1400) * 20000 + x * 10000, y * 6700 end   -- (a made-up world: yards)

ns:Register("test", "neutral house: the camp by the Crossroads is known from afar, and one you find is remembered", function(t)
    local NH, AH = ns.neutralHouse, ns.auction
    if AH.house then return end
    with(ns.nav, "ToWorld", flat, function()
        with(ns.db.ah, "camps", {}, function()
            t:ok(AH.NeutralSpot(CAMP), "its auctioneer")
            t:ok(not AH.NeutralSpot({ map = 1413, x = 0.52, y = 0.30 }), "200 yards off: not a spot of that house")
            t:ok(AH.InNeutralTown({ map = 1413, x = 0.52, y = 0.30 }), "but near enough to buy there")
            t:ok(not AH.InNeutralTown({ map = 1413, x = 0.62, y = 0.38 }), "Ratchet isn't")
            t:ok(not AH.NeutralSpot({ map = 1456, x = 0.4, y = 0.5 }) and not AH.NeutralSpot({ map = 1413 }), "nor Thunder Bluff, nor a map with no place on it")
            local far = { map = 1440, x = 0.3, y = 0.3 }
            t:ok(not AH.NeutralSpot(far), "a camp nobody has seen")
            NH.Note("Neutral", nil, { 1440 }, "Horde", far)
            t:ok(AH.NeutralSpot(far), "once its auctioneer had no side: known")
            NH.Note("Neutral", nil, { 1440 }, "Horde", { map = 1440, x = 0.302, y = 0.3 })
            t:eq(#ns.db.ah.camps, 1, "and kept once")
        end)
    end)
end)

ns:Register("test", "neutral house: a house that said your side stays yours when the game is late", function(t)
    local NH = ns.neutralHouse
    with(ns.db.ah, "sided", {}, function()
        t:ok(not NH.Sided({ 1456, 1414 }, "Horde"), "not heard yet")
        NH.Note("Horde", "Horde", { 1456, 1414 }, "Horde", nil)
        t:ok(NH.Sided({ 1456, 1414 }, "Horde"), "heard once: known")
        t:ok(not NH.Sided({ 1413, 1414 }, "Horde") and not NH.Sided({ 1456 }, "Alliance"), "that map and that side only")
    end)
end)

ns:Register("test", "neutral house: prices read there before go to it, and your own side's are the look before", function(t)
    local NH = ns.neutralHouse
    local hit = NH.During({ 5000, 5300 }, 200)
    t:ok(hit(5000) and hit(5200) and hit(5400) and not hit(4900) and not hit(5250), "which looks were at that window")
    local own = {
        list = { p = { [1] = 19500, [2] = 70, [3] = 9 }, t = { [1] = 5100, [2] = 4000, [3] = 5350 }, n = { [4] = 5100, [5] = 4000 } },
        hist = { [1] = { price = 19500, at = 5100, h = { 3000, 4600, 4000, 4890, 5100, 19500 }, f = { 4000, 4800, 5100, 19500 }, qty = 6, qtyAt = 5100, qtyPrev = 109, qtyPrevAt = 4000 },
                 [2] = { price = 70, at = 4000, h = { 4000, 70 } }, [3] = { price = 9, at = 5350, h = { 5100, 8, 5350, 9 }, qty = 2, qtyAt = 5350, qtyPrev = 3, qtyPrevAt = 5100 } },
    }
    local there = { list = { p = { [3] = 7 }, t = { [3] = 6000 }, n = {} }, hist = {} }
    local breaths = 0
    t:eq(NH.Move(own, there, hit, function() breaths = breaths + 1 end), 2, "two were the camp's")
    t:eq(breaths, 2, "a little at a time")
    t:ok(own.list.p[1] == 4890 and own.list.t[1] == 4000, "the manual: 48.9s again, not 1.95g")
    t:ok(own.hist[1].price == 4890 and #own.hist[1].h == 4 and own.hist[1].qty == 109 and own.hist[1].qtyPrev == nil, "its history too")
    t:ok(there.list.p[1] == 19500 and there.hist[1].price == 19500 and #there.hist[1].h == 2, "1.95g is the neutral house's")
    t:ok(own.list.p[2] == 70, "what was read at home is left alone")
    t:ok(own.list.p[3] == nil and own.hist[3] == nil, "seen only at the camp: no price of your own")
    t:ok(there.list.p[3] == 7, "a newer one at the neutral house stands")
    t:ok(own.list.n[4] == nil and own.list.n[5] == 4000, "nor is \"nobody lists it\" believed from there")
end)

ns:Register("test", "neutral house: the plans go by your own side's price wherever you stand", function(t)
    local BW, AH = ns.buyWays, ns.auction
    local town, there = false, 19500
    with(AH, "InNeutralTown", function() return town end, function()
        with(AH, "PriceAt", function(_, _, neutral) if neutral then return there end return 4890 end, function()
            t:eq(BW.Prices()(16113), 4890, "away from it: your own")
            town = true
            t:eq(BW.Prices()(16113), 4890, "at it, dearer there: your own")
            there = 3000
            t:eq(BW.Prices()(16113), 3000, "cheaper there: that one")
            there = nil
            t:eq(BW.Prices()(16113), 4890, "nothing seen there")
        end)
    end)
end)
