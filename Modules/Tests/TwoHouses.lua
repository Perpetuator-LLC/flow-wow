-- Self-tests for both auction houses' prices beside each other (26.53.111): the item tooltip's lines, the price chart, and
-- what the game still says of a neutral house after its window closed. Same harness as Modules/Tests.lua.

local _, ns = ...

local ID, OTHER = 987610001, 987610002   -- (no such items)
local function coin(c) return string.format("%dc", math.floor(c + 0.5)) end
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
-- fn with prices of its own at both houses: now[own side's key], now[the neutral one's], each { p, t, n }.
local function twoHouses(fn)
    local AH = ns.auction
    if AH.IsOpen() or AH.house or ns.wholeList.st.task then return false end   -- (never beside a real visit)
    local _, _, own = AH.RealmKey()
    local neutral = own:gsub("%-[^%-]*$", "-Neutral")
    local now = { [own] = { p = {}, t = {}, n = {} }, [neutral] = { p = {}, t = {}, n = {} } }
    local ah = ns.db.ah
    swaps({
        { ah, "now", now }, { AH, "root", { [own] = {}, [neutral] = {} } }, { AH, "hist", nil }, { AH, "histKey", nil },
        { ns.disposition, "Invalidate", function() end },
    }, function() fn(AH, now[own], now[neutral], own, neutral) end)
    -- (What Flow remembers of them besides: gone too.)
    AH.ForgetForTest(now[own].p)
    AH.At("Neutral", AH.ForgetForTest, now[neutral].p)
    return true
end
local function put(list, id, price, at) list.p[id], list.t[id] = price, at end
local function has(t, text, what, msg) t:ok((text or ""):find(what, 1, true) ~= nil, msg .. ": " .. tostring(text)) end

ns:Register("test", "two houses: the tooltip's lines by where you are and which prices are known", function(t)
    local AH = ns.auction
    local own = { house = "Horde", price = 100, at = 1000 }
    local there = { house = "Neutral", price = 150, at = 1000 + 3600 }
    local function lines(houses, town, full)
        return AH.TipLines(houses, { now = 1000 + 7200, town = town, full = full, coin = coin, stack = 3 })
    end
    local out, top = lines({ own, there })
    t:eq(out[1], "Auction (Horde): 300c (100c each)", "your own side's, by name")
    t:eq(top, 1, "anywhere else: that one line")
    out, top = lines({ own, there }, true)
    t:ok(top == 2 and out[2] == "Auction (Neutral): 450c (150c each)", "in a neutral town: the neutral one's right under it: " .. tostring(out[2]))
    out, top = lines({ own, there }, false, true)
    t:eq(top, 2, "holding Ctrl, anywhere: both")
    local all = table.concat(out, "\n")
    has(t, all, "  Horde: seen 2 h ago", "when each was seen")
    has(t, all, "  Neutral: seen 1 h ago", "the other's too")
    out, top = lines({ own })
    t:ok(top == 1 and not table.concat(out, "\n"):find("Neutral", 1, true), "no neutral price: no line of it")
    _, top = lines({ own }, true)
    t:eq(top, 1, "in its town neither")
    out, top = lines({ there })
    t:ok(top == 0 and out[1] == "Auction (Neutral): 450c (150c each)", "only the neutral price, elsewhere: all of it under Ctrl")
    _, top = lines({ there }, true)
    t:eq(top, 1, "in a neutral town: shown")
    out, top = lines({})
    t:ok(#out == 0 and top == 0, "no price at either: nothing")
    out = lines({ { house = "Alliance", price = 100, at = 1000 }, there }, true)
    t:eq(out[1], "Auction (Alliance): 300c (100c each)", "an Alliance player's own side is the Alliance")
end)

ns:Register("test", "two houses: under Ctrl every number says which house it's of", function(t)
    local AH, PC = ns.auction, ns.priceChart
    local function points(a, b) return { { at = 1000, price = a }, { at = 90000, price = b } } end
    local own = { house = "Horde", price = 100, at = 90000, points = points(80, 100), entry = { qty = 41, auctions = 12, qtyAt = 90000 } }
    local there = { house = "Neutral", price = 300, at = 90000, points = points(200, 300), entry = { qty = 7, auctions = 2, qtyAt = 90000 } }
    local o = { now = 90060, full = true, coin = coin, vendor = 20, bags = 5, bank = 0, stats = PC.Stats, avgLine = PC.AvgLine, change = PC.ChangeText }
    local all = table.concat((AH.TipLines({ own, there }, o)), "\n")
    has(t, all, "  All you have (Horde): 5 in your bags 500c", "what you carry, at your own side's")
    has(t, all, "  Horde: 2 looks, lowest 80c, highest 100c, average 90c, up 25% since the first", "the looks")
    has(t, all, "  Horde: average last 7 days 90c", "the averages")
    has(t, all, "  Horde: 41 listed in 12 auctions", "how many are listed")
    has(t, all, "A vendor pays 20c (the Horde auction house 5x that)", "and the vendor beside it")
    t:ok(not all:find("Neutral: 2 looks", 1, true), "away from its town, the neutral one says only its price and when")
    o.town = true
    all = table.concat((AH.TipLines({ own, there }, o)), "\n")
    has(t, all, "  Neutral: 2 looks, lowest 200c, highest 300c", "in its town, the rest too")
    has(t, all, "  Neutral: 7 listed in 2 auctions", "with what's listed there")
    o.town, o.vendor = nil, 500
    has(t, table.concat((AH.TipLines({ there }, o)), "\n"), "A vendor pays 500c: more than the Neutral auction house", "the only price there is")
end)

ns:Register("test", "two houses: the tooltip keeps both prices on top, over Flow's rule", function(t)
    local IT = ns.itemTip
    local L = function(s) return { text = s } end
    local lines = { L("Auction (Horde): 1"), L("Auction (Neutral): 2"), L("  Horde: seen now") }
    local rows = IT.Layout({ { key = "auction", top = 2, lines = lines } }, false)
    t:ok(rows[1] == lines[1] and rows[2] == lines[2] and rows[3].rule and rows[4].hint and #rows == 4, "both, then only the hint")
    rows = IT.Layout({ { key = "auction", top = true, lines = lines } }, false)
    t:ok(rows[1] == lines[1] and rows[2].rule and rows[3].hint and #rows == 3, "one, and the hint for the rest")
    rows = IT.Layout({ { key = "auction", top = 0, lines = lines } }, false)
    t:ok(#rows == 2 and rows[1].rule and rows[2].hint, "none on top: only that Ctrl has more")
    rows = IT.Layout({ { key = "auction", top = 2, lines = lines } }, true)
    t:ok(rows[2] == lines[2] and rows[3].rule and rows[4] == lines[3], "holding Ctrl: the rest under the rule")
end)

ns:Register("test", "two houses: the item tooltip as it's written, by town, and your own side's even at a neutral auctioneer", function(t)
    local part = ns:Get("itemTipPart", "auction")
    twoHouses(function(AH, own, there)
        put(own, ID, 100, time() - 7200); put(there, ID, 150, time() - 600)
        put(there, OTHER, 70, time())
        local town, side = false, "Horde"
        local function write(id, full)
            local rec = ns.itemTip.Recorder({})
            rec.flowFull = full or false
            part.write(rec, nil, id)
            return rec
        end
        swaps({
            { AH, "InNeutralTown", function() return town end }, { AH, "Icons", coin },
            { ns.houseFees, "Own", function() return side end }, { ns.hands, "Ctrl", function() return false end },
        }, function()
            local rec = write(ID)
            t:ok(rec.flowTop == 1 and rec.lines[1].text == "Auction (Horde): 100c", "in the wild: your own side's: " .. tostring(rec.lines[1] and rec.lines[1].text))
            town = true
            rec = write(ID)
            t:ok(rec.flowTop == 2 and rec.lines[2].text == "Auction (Neutral): 150c", "in a neutral town: both")
            AH.At("Neutral", function() rec = write(ID) end)
            t:eq(rec.lines[1].text, "Auction (Horde): 100c", "at the neutral auctioneer: your own side's first all the same")
            town, side = false, "Alliance"
            t:ok(write(ID, true).flowTop == 2, "holding Ctrl: both, wherever you are")
            t:eq(write(ID).lines[1].text, "Auction (Alliance): 100c", "for the Alliance")
            t:eq(write(OTHER).flowTop, 0, "only a neutral price: nothing until Ctrl")
            t:eq(#write(ID + 7).lines, 0, "no price at all: nothing")
        end)
    end)
end)

ns:Register("test", "two houses: a neutral town is the town, not all of its zone", function(t)
    local AH, N = ns.auction, ns.nav
    if AH.house then return end
    local world = function(_, map, x, y) return 1, x * 6000, y * 4000 end
    swaps({ { N, "ToWorld", world }, { N, "ZoneOf", function(m) return m end } }, function()
        local function at(map, x, y) return AH.InNeutralTown({ map = map, x = x, y = y, cont = 1, wx = x * 6000, wy = y * 4000 }) end
        t:ok(at(1434, 0.266, 0.765) and at(1434, 0.259, 0.731), "Booty Bay: at the auctioneer and on the dock")
        t:ok(not at(1434, 0.32, 0.29), "Grom'gol, in the same zone: no")
        t:ok(at(1446, 0.51, 0.29) and not at(1446, 0.60, 0.60), "Gadgetzan, not the desert")
        t:ok(at(1452, 0.61, 0.38) and not at(1452, 0.30, 0.45), "Everlook, not the rest of the snow")
        t:ok(not at(1454, 0.5, 0.5), "Orgrimmar: no")
        t:ok(AH.InNeutralTown({ map = 1434, x = 0.32, y = 0.29 }), "where it can't be measured: the zone says")
        t:ok(AH.At("Neutral", AH.InNeutralTown, { map = 1454 }), "a neutral auctioneer's window open: always")
    end)
end)

ns:Register("test", "two houses: a neutral house's window closes, and your own side's prices are back", function(t)
    twoHouses(function(AH, own, there)
        put(own, ID, 100, 1000); put(there, ID, 150, 1000)
        local WL, again = ns.wholeList, 0
        swaps({
            { WL, "Closed", function() again = again + (AH.house == "Neutral" and 100 or 0) end }, { AH, "Reset", function() end },
            { AH, "EndVisit", function() end }, { ns.disposition, "Invalidate", function(_, why) if why == "prices" then again = again + 1 end end },
        }, function()
            AH.house = "Neutral"
            t:eq(AH:Price(ID), 150, "while it's open: its prices")
            t:ok(ns.houseFees.AtNeutral(), "and its fees")
            local ok, err = pcall(AH.Left)
            local house = AH.house
            AH.house = nil
            t:ok(ok, tostring(err))
            t:eq(house, nil, "closed: your own side's")
            t:eq(AH:Price(ID), 100, "its prices")
            t:ok(not ns.houseFees.AtNeutral(), "its fees")
            t:eq(again, 101, "what the close still does was done as at the neutral one, and your bags are judged again, once")
        end)
    end)
end)

ns:Register("test", "two houses: an answer that comes after the window closed is filed at the house it's from", function(t)
    twoHouses(function(AH, own, there)
        put(own, ID, 100, 1000)
        local function look() AH.YourLook(ID, { unitPrice = 170 }, time()) end
        swaps({ { AH, "leftHouse", "Neutral" } }, function()
            AH.AsRead(look)
            t:eq(there.p[ID], 170, "a search's answer: the neutral house's price")
            t:eq(own.p[ID], 100, "your own side's isn't touched")
            t:eq(AH.house, nil, "and you're away from it still")
            local house
            AH.AsRead(function() house = ns.houseFees.House() end)
            t:eq(house, "Neutral", "your own auctions' list: that house's too")
            pcall(AH.AsRead, error, "x")
            t:eq(AH.house, nil, "an error on the way changes nothing")
        end)
        AH.leftHouse = nil
        AH.AsRead(look)
        t:eq(own.p[ID], 170, "after your own side's house: your own side's")
    end)
end)

ns:Register("test", "two houses: a read left at a neutral house is kept over the next frames, under that house", function(t)
    twoHouses(function(AH, own, there)
        AH.KeepRest()
        local best, frames = {}, {}
        for i = 1, AH.KEEP_A_FRAME + 10 do best[ID + i] = i end
        AH.house = "Neutral"
        local ok, n = pcall(AH.KeepSoon, best, function(_, fn) frames[#frames + 1] = fn end, 5000)
        AH.house = nil   -- (the window closed)
        t:ok(ok and n == AH.KEEP_A_FRAME + 10, "all counted")
        t:eq(next(there.p), nil, "none in the frame it closed in")
        frames[1]()
        AH.KeepRest()
        local c = 0
        for _ in pairs(there.p) do c = c + 1 end
        t:eq(c, AH.KEEP_A_FRAME + 10, "all of them at the neutral house")
        t:eq(next(own.p), nil, "none at your own side's")
        t:eq(AH.house, nil, "and you're away from it still")
    end)
end)

ns:Register("test", "two houses: what follows a whole read goes on as at its house after you left", function(t)
    twoHouses(function(AH, _, _, _, key)
        local WL = ns.wholeList
        if WL.st.job or WL.st.tasks then return end
        local later, seen = {}, {}
        swaps({
            { WL, "After", function(_, fn) later[#later + 1] = fn end }, { WL, "KeepAll", function() seen[#seen + 1] = AH.House() end },
            { ns.trader, "ReadDone", function() seen[#seen + 1] = AH.House() end }, { ns, "Each", function() return function() end end },
        }, function()
            WL.Finish({ house = key, at = 5000 })
            t:eq(#seen, 0, "not in the frame the read ended in")
            for _ = 1, 10 do local fn = table.remove(later, 1) if fn then fn() end end
            t:ok(#seen == 2 and seen[1] == "Neutral" and seen[2] == "Neutral", "the prices and the deals: " .. table.concat(seen, ", "))
            t:ok(WL.st.task == nil and AH.house == nil, "done, and you're away from it still")
            WL.Finish({ house = key, at = 5000 })
            WL.Rush()
            t:ok(#seen == 4 and seen[4] == "Neutral" and WL.st.task == nil, "the game saving: the rest now, at that house too")
        end)
    end)
end)

ns:Register("test", "two houses: a post decided after you left is recorded with its own house's prices", function(t)
    local PS, P, AH = ns.postSent, ns.posting, ns.auction
    if AH.house then return end
    local at
    swaps({ { P, "Record", function(_, _, sent) at = { AH.House(), sent.house } end } }, function()
        PS.Count({ src = "flow", id = ID, qty = 5, counted = 0, house = "Neutral" }, 5, "bags")
        t:ok(at and at[1] == "Neutral" and at[2] == "Neutral", "as at the neutral house")
        PS.Count({ src = "flow", id = ID, qty = 5, counted = 0, house = ns.houseFees.Own() }, 5, "bags")
        t:eq(at[1], ns.houseFees.Own(), "one at your own side's: at yours")
        t:eq(AH.house, nil, "and you're where you were")
    end)
end)

ns:Register("test", "two houses: the chart's axes go by your own side's prices, a very dear neutral one stands at the top", function(t)
    local PC = ns.priceChart
    local own = { { at = 100, price = 90 }, { at = 300, price = 110 } }
    local t0, t1, lo, hi = PC.Scale(own, { { at = 50, price = 120 }, { at = 400, price = 150 } })
    t:ok(t0 == 50 and t1 == 400 and lo == 90 and hi == 150, "both houses' times and prices")
    local dear = { { at = 200, price = 9000 }, { at = 300, price = 130 } }
    t0, t1, lo, hi = PC.Scale(own, dear)
    t:eq(hi, 110 * PC.REACH, "one at eighty times the price: the chart stops at twice your own side's highest")
    local range = { t0, t1, lo, hi }
    local mine, theirs = PC.Place(own, 400, 100, nil, range), PC.Place(dear, 400, 100, nil, range)
    t:ok(mine[2].y - mine[1].y > 10 and not mine[1].off, "your own side's line still moves")
    t:ok(theirs[1].off and theirs[1].y == 100 and not theirs[2].off, "the dear one at the top edge, the next in its place")
    t:near(theirs[2].x, mine[2].x, 0.01, "the same moment, the same place across")
    t0 = PC.Scale({}, {})
    t:eq(t0, nil, "nothing: no axes")
    t:eq((select(4, PC.Scale({}, dear))), 9000, "the neutral house alone: by its own prices")
end)

ns:Register("test", "two houses: the chart's words and the strip say which house", function(t)
    local PC = ns.priceChart
    local now = 90000
    local own = { house = "Horde", points = { { at = 10000, price = 100 }, { at = 80000, price = 120 } }, entry = { qty = 41, auctions = 12, qtyAt = 80000 } }
    local there = { house = "Neutral", points = { { at = 86400, price = 300 } }, entry = {} }
    local head, stats = PC.Words(ID, { own, there }, now)
    has(t, head, PC.HouseName("Horde") .. ")", "the title: your own side's price")
    local a, b = stats:find("Horde", 1, true), stats:find("Neutral", 1, true)
    t:ok(a and b and a < b, "your own side's words first")
    has(t, stats, PC.HouseName("Horde") .. ": 41 listed in 12 auctions", "how many are listed, and where")
    has(t, stats, "One look so far.", "the other with one look")
    for l in stats:gmatch("[^\n]+") do t:ok(l:find("^|cff%x+%a+|r: ") ~= nil, "every line begins with its house: " .. l) end
    has(t, (PC.Words(ID, { there }, now)), PC.HouseName("Neutral"), "only the neutral one: still named")
    local strip = PC.DotText({ at = 1000, price = 147, house = "Neutral", off = true }, nil, 8200, coin)
    has(t, strip, PC.HouseName("Neutral"), "a dot's strip names the house")
    has(t, strip, "off the top of the chart", "and says it's dearer than the chart reaches")
    has(t, PC.DotText({ mark = { kind = "sale", at = 1, price = 160, qty = 2, house = "Neutral" } }, nil, 2, coin), PC.HouseName("Neutral"), "a sale's too")
    t:ok(not PC.DotText({ mark = { kind = "sale", at = 1, price = 160, qty = 2 } }, nil, 2, coin):find("Neutral", 1, true), "one whose house isn't known doesn't")
    t:eq(PC.Marks({ { kind = "post", id = ID, qty = 1, each = 5, t = 9, house = "Neutral" } }, ID)[1].house, "Neutral", "your posts keep their house")
    -- The names by the lines: apart, and inside.
    local s = PC.NameSpots({ { x = 384, y = 50 }, { x = 384, y = 54 } }, 384, 150)
    t:ok(s[1].y < 50 and s[2].y > 54, "two lines that end together: one name under, one over")
    for _, y in ipairs({ 0, 150 }) do
        s = PC.NameSpots({ { x = 384, y = y }, { x = 384, y = y } }, 384, 150)
        t:ok(math.abs(s[1].y - s[2].y) >= PC.NAME_H and math.min(s[1].y, s[2].y) > 0 and math.max(s[1].y, s[2].y) < 150, "both at an edge: inside, and apart")
    end
end)

ns:Register("test", "click: Alt + click opens Flow Prices with both houses' lines, or one, each named", function(t)
    if InCombatLockdown() then return end
    local PC, AH = ns.priceChart, ns.auction
    local was, wasItem = PC._Frame() and PC._Frame():IsShown(), PC.item
    local now = time()
    local own = { price = 120, at = now, h = { now - 90000, 100, now - 50000, 140, now, 120 } }
    local there = { price = 200, at = now, h = { now - 60000, 9000, now, 200 } }
    local marks = { { kind = "post", id = ID, name = "x", qty = 1, each = 190, t = now - 3600, house = "Neutral" } }
    swaps({
        { AH, "EntryAt", function(_, neutral) if neutral then return there end return own end },
        { PC, "Held", function() return true, false, false end }, { PC, "ClickOn", function() return true end },
    }, function()
        ns.tests.WithLedger({ entries = marks }, function()
            local row = CreateFrame("Button")
            PC.AltClick(row, function() return ID end)
            t:runs("the click", row:GetScript("OnClick"), row, "LeftButton")
            local f = PC._Frame()
            t:ok(f and f:IsShown() and PC.item == ID, "the chart is open")
            if not f then return end
            local function shown(list) local n = 0 for _, x in ipairs(list) do if x:IsShown() then n = n + 1 end end return n end
            t:ok(shown(f.dots) == 5 and shown(f.lines) == 3, "three looks and two, each joined up by itself: " .. shown(f.dots) .. " dots, " .. shown(f.lines) .. " lines")
            t:ok(f.dots[3].house == ns.houseFees.Own() and f.dots[4].house == "Neutral" and f.dots[4].off, "each dot knows its house; the dear one is off the top")
            has(t, f.houseLabels[1]:GetText(), ns.houseFees.Own(), "your own side's line has its name")
            has(t, f.houseLabels[2]:GetText(), "Neutral", "and so has the other")
            t:ok(f.marks[1] and f.marks[1]:IsShown() and f.marks[1].mark.house == "Neutral", "your post there is marked")
            t:runs("pointing at a dot", f.dots[4]:GetScript("OnEnter"), f.dots[4])
            has(t, f.strip:GetText(), "Neutral", "pointing at a dot says which house")
            t:runs("leaving it", f.dots[4]:GetScript("OnLeave"), f.dots[4])
            there = nil
            t:runs("one house", PC.Fill, PC)
            t:ok(shown(f.dots) == 3 and shown(f.lines) == 2, "one house: one line")
            has(t, f.houseLabels[1]:GetText(), ns.houseFees.Own(), "still named")
            t:eq(f.houseLabels[2]:GetText() or "", "", "and no other name")
        end)
    end)
    PC.item = wasItem
    if was then pcall(PC.Fill, PC) elseif PC._Frame() then PC._Frame():Hide() end
end)
