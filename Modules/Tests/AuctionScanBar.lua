-- Self-tests for the price read's bar and the Sell list that follows it (26.52.9). Same harness as Modules/Tests.lua.
--
-- "I just went to the auction house in org and I never see the scanning progress meter, it would be nice if it showed
-- immediately ... the progress bar should also have a colored portion that is the items in my bag which are
-- prioritized for sell ... It would also be great if the posting prices used the current scan results".
--
-- Pure parts take their inputs; the rest stands in for Flow's own functions (AH.IsOpen, AH.Scan, AH.Scanning,
-- P.AtHouse, P.List, P.RefreshNow), never for a game one. Saved data a test touches (the time of the last read)
-- is put back.

local _, ns = ...

-- Stands in for several of Flow's own functions (never a game one) for the length of fn.
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

ns:Register("test", "auction read bar: two parts, your bags first, then the market", function(t)
    local AH = ns.auction
    -- 8 you'd post, 28 more, no whole list: the bags are 8 of 36.
    local p = AH.BarParts({ bagsN = 8, bagsDone = 2, restN = 28, restDone = 0 })
    t:near(p.bagsW, 8 / 36, 1e-6, "the bags' part is its share of the read")
    t:near(p.bags, 0.25, 1e-6, "2 of 8 read: a quarter of it")
    t:eq(p.market, 0, "the market not begun")
    t:near(p.all, 2 / 36, 1e-6, "the whole bar: 2 of 36")
    -- With the whole list: it counts as AH.FULL_UNITS look-ups, read by its share.
    p = AH.BarParts({ bagsN = 8, bagsDone = 8, restN = 28, restDone = 28, full = "reading" }, 500, 1000)
    local market = 28 + AH.FULL_UNITS
    t:near(p.bagsW, 8 / (8 + market), 1e-6, "the whole list widens the market's part")
    t:eq(p.bags, 1, "the bags all read")
    t:near(p.market, (28 + AH.FULL_UNITS / 2) / market, 1e-6, "half the whole list read: the market's share")
    t:eq(AH.BarParts({ bagsN = 8, bagsDone = 8, restN = 4, restDone = 4, full = "done" }).all, 1, "all read: full")
    t:eq(AH.BarParts({ bagsN = 0, bagsDone = 0, restN = 0, restDone = 0 }), nil, "nothing to read: no bar")
    t:eq(AH.BarParts({ starting = true }), nil, "not begun: no parts yet")
    p = AH.BarParts({ bagsN = 0, bagsDone = 0, restN = 5, restDone = 1 })
    t:ok(p.bagsW == 0 and p.bags == 1, "nothing you'd post: the bar is all market")
    -- Never past full, whatever the counts say.
    p = AH.BarParts({ bagsN = 2, bagsDone = 5, restN = 3, restDone = 9 })
    t:ok(p.bags == 1 and p.market == 1 and p.all == 1, "counts over the total stop at full")
end)

ns:Register("test", "auction read bar: its words say each part and when your bags are ready to post", function(t)
    local AH = ns.auction
    t:ok(AH.BarWords({ starting = true }):find("about to read prices", 1, true) ~= nil, "from the moment the window opens")
    t:eq(AH.BarWords({ bagsN = 8, bagsDone = 3, restN = 28, restDone = 0 }), "Reading prices. Your bags: 3/8, then the market: 0/28", "the bags' part first")
    local w = AH.BarWords({ bagsN = 8, bagsDone = 8, restN = 28, restDone = 12, full = "due" })
    t:ok(w:find("Your bags: 8/8, ready to post.", 1, true) == 1, "the bags read: ready to post: " .. w)
    t:ok(w:find("The market: 12/28, every auction after", 1, true) ~= nil, "the market's part, then every auction: " .. w)
    w = AH.BarWords({ bagsN = 8, bagsDone = 8, restN = 28, restDone = 28, full = "reading" }, 250, 1000)
    t:eq(w, "Your bags: 8/8, ready to post. The market: 28/28, every auction 25%", "every auction by its share, and nothing after it")
    t:ok(not w:find("walk away", 1, true), "no word about walking away (26.52.23): " .. w)
    w = AH.BarWords({ bagsN = 0, bagsDone = 0, restN = 0, restDone = 0, full = "asked" })
    t:ok(w:find("Nothing in your bags to post", 1, true) ~= nil and w:find("asked the game", 1, true) ~= nil, "only the whole list, asked: " .. w)
    t:eq(AH.BarWords({ bagsN = 8, bagsDone = 8, restN = 28, restDone = 28 }), nil, "all read: nothing to say")
    t:eq(AH.BarWords(nil), nil, "no read: no words")
    t:ok(AH.ScanDone({ bagsN = 1, bagsDone = 1, restN = 0, restDone = 0, full = "done" }), "all parts done")
    t:ok(not AH.ScanDone({ bagsN = 1, bagsDone = 1, restN = 0, restDone = 0, full = "asked" }), "the whole list still to come: not done")
    t:ok(not AH.ScanDone({ starting = true }), "not begun: not done")
    -- The problem check: a read under way, a window to put it on, and no bar.
    t:ok(AH.BarMissing(true, false, true) ~= nil, "a read with no bar on screen: a problem")
    t:eq(AH.BarMissing(true, true, true), nil, "the bar showing: fine")
    t:eq(AH.BarMissing(false, false, true), nil, "no read: fine")
    t:eq(AH.BarMissing(true, false, false), nil, "nothing to put it on (the windows shut): not the bar's fault")
end)

ns:Register("test", "auction read bar: chat says when Flow doesn't read again, and when the next read is", function(t)
    local AH = ns.auction
    local w = AH.SkipWords(420, 600, false)
    t:ok(w:find("prices read 7 min ago, not reading your bags again yet (next after 3 min", 1, true) == 1, "7 min ago, next after 3: " .. w)
    t:ok(w:find("/flow ah scan", 1, true) ~= nil and w:find("Read prices", 1, true) ~= nil, "and how to read now")
    t:ok(w:find("every auction", 1, true) == nil, "no whole list due: not said")
    w = AH.SkipWords(30, 300, true)
    t:ok(w:find("prices read under a minute ago", 1, true) == 1, "a moment ago: " .. w)
    t:ok(w:find("next after 5 min", 1, true) ~= nil, "the next a whole five minutes on (rounded up)")
    t:ok(w:find("reading every auction now", 1, true) ~= nil, "the whole list still read when it's due")
    t:ok(AH.SkipWords(299, 300, false):find("next after 1 min", 1, true) ~= nil, "never 'next after 0 min'")
end)

ns:Register("test", "auction read bar: each item's read moves its part on, and the bags' part ends once", function(t)
    local AH, P = ns.auction, ns.posting
    local was, wasAt = AH.scan, AH.scanAt
    local answers, refreshed = {}, {}
    swaps({
        { P, "OnAnswer", function(id, unit, kind) answers[#answers + 1] = { id, unit, kind } end },
        { P, "RefreshNow", function(why) refreshed[#refreshed + 1] = why or "-" end },
    }, function()
        AH.scan = { at = GetTime(), bagsN = 2, bagsDone = 0, restN = 1, restDone = 0 }
        local a = { id = 990301, kind = "sell", seg = "bags" }
        local b = { id = 990302, kind = "sell", seg = "bags" }
        local c = { id = 990303, kind = "bag", seg = "market" }
        AH.Told(a, 120)
        t:eq(AH.scan.bagsDone, 1, "one of the bags read")
        t:eq(#refreshed, 0, "the bags' part not over yet")
        AH.Told(a, 120)
        t:eq(AH.scan.bagsDone, 1, "the same item twice counts once")
        AH.Told(c, nil)
        t:eq(AH.scan.restDone, 1, "a market item moves the market on (nothing listed counts too)")
        t:eq(refreshed[1], "market", "the Sell list hears the market's searches ended")
        AH.Told(b, 300)
        t:eq(AH.scan.bagsDone, 2, "both bags read")
        t:eq(refreshed[2], "bags", "and that the bags' part ended")
        AH.Told({ id = 990304, kind = "post" }, 5)
        t:eq(#refreshed, 2, "each only once")
        t:ok(AH.ScanDone(AH.scan), "every part done")
        t:eq(#answers, 5, "the Sell list hears every answer")
        t:ok(answers[1][1] == 990301 and answers[1][2] == 120 and answers[1][3] == "sell", "with the item, its price and who asked")
    end)
    AH.scan, AH.scanAt = was, wasAt
end)

ns:Register("test", "auction sell list: follows each fresh read, says what moved, never posts a price older than the read", function(t)
    local P = ns.posting
    -- What an answer touches.
    t:ok(P.Touches(5, "bag", { [5] = 100 }, {}), "a row on the list")
    t:ok(P.Touches(6, "bag", {}, { [6] = true }), "a row reading its price")
    t:ok(P.Touches(7, "sell", {}, {}), "something you'd sell, not listed yet")
    t:ok(not P.Touches(8, "market", {}, {}), "the market's other items: no repaint")
    t:ok(not P.Touches(nil, "sell", {}, {}), "no item: nothing")
    -- The buy log's words.
    local m = function(c) return c .. "c" end
    t:eq(P.RefreshWords("Heavy Leather", 248, 149, m), "post list refreshed from fresh read: Heavy Leather 149c each (was 248c)", "a price that moved")
    t:eq(P.RefreshWords("Kingsblood", nil, 59, m), "post list refreshed from fresh read: Kingsblood 59c each, live", "a row that was reading")
    t:eq(P.RefreshWords("Kingsblood", 59, 59, m), nil, "the same price: nothing to say")
    t:ok(P.RefreshWords("Raptor Hide", 225, nil, m):find("left the list", 1, true) ~= nil, "off the list")
    -- The note.
    t:eq(P.ReadingText(0), "", "none reading: nothing")
    t:ok(P.ReadingText(3):find("3 reading their price", 1, true) ~= nil, "three reading: " .. P.ReadingText(3))
    -- Post next takes the first whose price is live.
    local rows = { { id = 1 }, { id = 2 }, { id = 3 } }
    t:eq(P.FirstLive(rows, function(r) return r.id >= 2 end).id, 2, "the first live row")
    t:eq(P.FirstLive(rows, function() return false end).id, 1, "none live: the first (its click says it's reading)")
    t:eq(P.FirstLive({}, function() return true end), nil, "nothing to post: nothing")
    -- Never a post at Flow's price from before this visit's read.
    local opened = 100000
    t:ok(P.StaleWords("flow", opened - 3600, nil, opened) ~= nil, "Flow's price an hour old, not read this visit: refused")
    t:eq(P.StaleWords("flow", opened - 3600, opened + 5, opened), nil, "read this visit (even with nothing listed): fine")
    t:eq(P.StaleWords("flow", opened + 5, nil, opened), nil, "a price seen this visit: fine")
    t:eq(P.StaleWords("yours", opened - 86400, nil, opened), nil, "your own price: yours to post")
    t:eq(P.StaleWords("rung", opened - 86400, nil, opened), nil, "a ladder rung: the ladder's price")
    t:eq(P.StaleWords("flow", opened - 3600, nil, nil), nil, "no read this visit (skipped): the price Flow has stands")
end)

-- (26.52.84) "a post at Flow's price from before this visit's read" x7: a visit two minutes after the last. Your bags
-- weren't read again, only the whole list was asked for, and every Post was refused once for a read that never came.
ns:Register("test", "auction read: with your bags not read again, a price from minutes ago is one to post at", function(t)
    local AH, P = ns.auction, ns.posting
    if AH.IsOpen() or P.AtHouse() then return end
    local scan, at, due, lastScan, lastFull = AH.scan, AH.scanAt, AH.ScanDue, ns.db.ah.lastScan, ns.db.ah.lastFull
    local said = 0
    swaps({
        { ns, "Print", function() said = said + 1 end }, { AH, "Note", function() end }, { AH, "Buy", function() end },
        { AH, "CheckBarSoon", function() end },
    }, function()
        AH.scanAt = nil
        ns.db.ah.lastScan, ns.db.ah.lastFull = time() - 60, 0
        t:runs("the skipped read is said", AH.Skipped, time())
        t:eq(AH.scanAt, nil, "whether the whole list is asked for or not: your bags aren't being read")
        t:eq(P.StaleWords("flow", time() - 120, nil, AH.scanAt), nil, "so a price two minutes old is posted at")
    end)
    AH.Reset()   -- (the whole list isn't due any more)
    AH.scan, AH.scanAt, AH.ScanDue = scan, at, due
    ns.db.ah.lastScan, ns.db.ah.lastFull = lastScan, lastFull
    t:eq(said, 1, "once in chat")
end)

ns:Register("test", "auction read: left half way, what was read goes in over the next frames, none lost", function(t)
    local AH = ns.auction
    if AH.IsOpen() or AH.house then return end
    AH.KeepRest()
    local best, frames, kept = {}, {}, {}
    for i = 1, AH.KEEP_A_FRAME * 2 + 10 do best[987600000 + i] = i end
    swaps({
        { AH, "Record", function(_, id, unit) kept[id] = (kept[id] or 0) + 1 return { price = unit, at = 1 } end },
        { AH, "LoadHistory", function() return {} end },
        { ns.disposition, "Invalidate", function() end },
    }, function()
        local function n() local c = 0 for _ in pairs(kept) do c = c + 1 end return c end
        t:eq(AH.KeepSoon(best, function(_, fn) frames[#frames + 1] = fn end), AH.KEEP_A_FRAME * 2 + 10, "all counted")
        t:eq(n(), 0, "none in the frame the window closed")
        frames[1]()
        t:eq(n(), AH.KEEP_A_FRAME, "a share the next frame")
        AH.KeepRest()
        t:eq(n(), AH.KEEP_A_FRAME * 2 + 10, "a reload in the middle keeps the rest")
        frames[2]()
        local twice = 0
        for _, c in pairs(kept) do if c > 1 then twice = twice + 1 end end
        t:eq(twice, 0, "and none twice")
        t:eq(#frames, 2, "then nothing more to do")
    end)
    AH.ForgetForTest(best)
end)

ns:Register("test", "click: Read prices reads at an auction house, says why not elsewhere, and waits while a read runs", function(t)
    if InCombatLockdown() then return end
    local AH, P, H = ns.auction, ns.posting, ns.auctionHub
    if AH.IsOpen() or P.AtHouse() then return end   -- (at an auction house its own read is running)
    local putBack = H.Keep and H.Keep() or function() end
    local lastScan = ns.db.ah.lastScan
    local scans, scanning, atHouse = 0, false, false
    swaps({
        { P, "List", function() return {} end },
        { P, "AtHouse", function() return atHouse end },
        { AH, "Scanning", function() return scanning end },
    }, function()
        local okS = pcall(H.Show, H, "sell")
        local pf = P._Frame()
        t:ok(okS and pf ~= nil and pf.read ~= nil, "Flow Auctions' Sell page has a Read prices button")
        if not (pf and pf.read) then return end
        local click = pf.read:GetScript("OnClick")
        t:ok(click ~= nil, "it can be clicked")
        if not click then return end
        P.PaintRead(pf)
        t:ok(not pf.read:IsEnabled(), "away from an auction house: greyed")
        -- Clicked away from the house: it says why, and reads nothing.
        local ok1 = pcall(click, pf.read, "LeftButton")
        local status = pf.status:GetText() or ""
        t:ok(ok1 and status:find("open an auction house first", 1, true) ~= nil, "it says to open an auction house: " .. status)
        swaps({
            { AH, "IsOpen", function() return true end },
            { AH, "Scan", function() scans = scans + 1; scanning = true end },
        }, function()
            atHouse = true
            P.PaintRead(pf)
            t:ok(pf.read:IsEnabled() and pf.read:GetText() == "Read prices", "at the house: Read prices, enabled")
            local ok2 = pcall(click, pf.read, "LeftButton")
            t:ok(ok2 and scans == 1, "a click reads prices now")
            status = pf.status:GetText() or ""
            t:ok(status:find("Reading prices now", 1, true) ~= nil, "and says so: " .. status)
            t:ok(not pf.read:IsEnabled() and pf.read:GetText() == "Reading...", "while it reads: Reading..., greyed")
            -- Another click meanwhile (a macro): no second read.
            pcall(click, pf.read, "LeftButton")
            t:eq(scans, 1, "no second read while one runs")
            status = pf.status:GetText() or ""
            t:ok(status:find("reading prices already", 1, true) ~= nil, "it says one is running: " .. status)
        end)
    end)
    ns.db.ah.lastScan = lastScan
    putBack()
end)

ns:Register("test", "click: the Sell rows' Post buttons are greyed while reading, live with a read price, and Post next skips the reading", function(t)
    if InCombatLockdown() then return end
    local AH, P, H = ns.auction, ns.posting, ns.auctionHub
    if AH.IsOpen() or P.AtHouse() then return end
    local putBack = H.Keep and H.Keep() or function() end
    local now = time()
    local rows = {
        { id = 990401, name = "Test Hide", count = 4, have = 4, each = 500, seen = 501, seenAt = now - 86400, vendor = 10, flowEach = 500 },
        { id = 990402, name = "Test Herb", count = 3, have = 3, each = 90, seen = 91, seenAt = now, vendor = 10, flowEach = 90 },
    }
    local live = { [990401] = "wait", [990402] = "ok" }
    swaps({
        { P, "List", function() return rows end },
        { P, "AtHouse", function() return true end },
        { P, "Live", function(row) return live[row.id] or "ok" end },
        { P, "LookUnpriced", function() return 0 end },
    }, function()
        local okS = pcall(H.Show, H, "sell")
        local pf = P._Frame()
        t:ok(okS and pf ~= nil, "Flow Auctions opens on Sell")
        if not pf then return end
        pcall(P.Fill, P)
        local r1, r2 = pf.rows[1], pf.rows[2]
        t:ok(r1.reading and not r1.post:IsEnabled() and not r1.one:IsEnabled(), "a row reading its price: both Post buttons greyed")
        t:ok((r1.text:GetText() or ""):find(P.READING, 1, true) ~= nil, "it says it's reading")
        t:ok(not r2.reading and r2.post:IsEnabled() and r2.one:IsEnabled(), "a row with this visit's price: live")
        t:eq(P.PriceFromParts(r2.gold:GetText(), r2.silver:GetText(), r2.copper:GetText()), 90, "with its price in the boxes")
        t:ok(pf.next:IsEnabled(), "Post next: one row is live")
        t:eq(H.NextToPost(rows, P.RowLive).id, 990402, "Post next takes the live row, not the reading one first")
        local note = pf.note:GetText() or ""
        t:ok(note:find("1 reading its price", 1, true) ~= nil, "the note says one is reading: " .. note)
        -- Its read lands: live, with the new price.
        live[990401] = "ok"
        rows[1].each, rows[1].seenAt = 450, now
        pcall(P.Fill, P)
        t:ok(not r1.reading and r1.post:IsEnabled() and r1.one:IsEnabled(), "read: its Post buttons come on")
        t:eq(P.PriceFromParts(r1.gold:GetText(), r1.silver:GetText(), r1.copper:GetText()), 450, "with the new price")
        -- Everything reading: Post next greyed.
        live[990401], live[990402] = "wait", "wait"
        pcall(P.Fill, P)
        t:ok(not pf.next:IsEnabled(), "nothing live: Post next greyed")
    end)
    pcall(P.Fill, P)
    putBack()
end)
