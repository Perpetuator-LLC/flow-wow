-- Self-tests for the auction house's look-ups (0.35.1053): what you'd post is looked up first, one chain of
-- searches (never two), an answer that comes is used, and a Post held for its price posts at the new one on the
-- next click. Same harness as Modules/Tests.lua.
--
-- "As I got there and I started scanning it, it said that it scanned the whole auction house. Normally it would
-- scan the things in my bag first ... every time I click post, it says Flow's price for it is from 6 days ago.
-- Looking it up now. Click again in a moment."
--
-- The game's parts (the search slot, sending a search, posting) are Flow's own functions here (AH.Ready, AH.Send,
-- P.PostNow), and the tests stand in for those, never for the game's. Nothing is saved: prices go to a list of
-- the test's own (AH.Keep, AH.Price stood in for), and the chain is put back (AH.Reset) after.

local _, ns = ...

-- Stands in for several of Flow's own functions (never a game one) for the length of fn.
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
-- Was a line like this noted?
local function noted(lines, text)
    for _, l in ipairs(lines) do if tostring(l):find(text, 1, true) then return true end end
    return false
end

ns:Register("test", "auction lookups: what you'd post is looked up first, then the rest of your bags and the watch list", function(t)
    local AH = ns.auction
    local list = { { id = 1, name = "Linen" }, { id = 2, name = "Peacebloom" }, { id = 3, name = "Ring" }, { id = 4, name = "Mageroyal" } }
    local out, n = AH.PostFirst(list, { [2] = true, [4] = true }, { [3] = { name = "Ring" } })
    t:eq(n, 2, "two you'd post")
    t:eq(out[1].id, 2, "what you'd post comes first")
    t:eq(out[2].id, 4, "in bag order")
    t:eq(out[3].id, 1, "then the rest of your bags")
    t:eq(out[1].kind, "sell", "each says why it's looked up: to sell")
    t:eq(out[3].kind, "bag", "the rest: a bag item")
    t:eq(out[4].kind, "watch", "the watch list's")
    local none, z = AH.PostFirst({ { id = 9 } }, {}, {})
    t:ok(z == 0 and none[1].kind == "bag", "nothing you'd post: the bag items as they are")
end)

ns:Register("test", "auction lookups: a Post's look-up during a wait for the search slot isn't lost (one chain, never two)", function(t)
    local AH = ns.auction
    if AH.IsOpen() then return end   -- (at an auction house its own searches are running)
    local ready, sent, kept, lines = false, {}, {}, {}
    local searched, priced = AH.searched, AH.priced
    AH.Reset()
    AH.searched = nil
    swaps({
        { AH, "IsOpen", function() return true end },
        { AH, "CanLook", function() return true end },
        { AH, "Ready", function() return ready end },
        { AH, "Send", function(id) sent[#sent + 1] = id; return true, { itemID = id } end },
        { AH, "Keep", function(best) for id, u in pairs(best) do kept[id] = u end return 1 end },
        { AH, "Note", function(line) lines[#lines + 1] = line end },
    }, function()
        -- The Market view's round starts the chain; the game gives no search slot yet.
        t:eq(AH.LookNow(990001, "Test Herb", "market"), true, "a look-up asked")
        local state, gen0 = AH.ChainState()
        t:eq(state, "wait", "the chain waits for the game's search slot")
        t:eq(#sent, 0, "nothing sent while there's no slot")
        -- A Post click meanwhile: queued first, and no second chain.
        t:eq(AH.LookNow(990002, "Test Hide", "post"), true, "a Post's look-up asked during the wait")
        local _, gen1 = AH.ChainState()
        t:eq(gen1, gen0, "it joins the chain that's waiting (none started beside it)")
        t:ok(AH.Pending(990002) and AH.Busy(), "it's pending")
        -- The slot comes: the chain's waiting step sends the Post's search first.
        ready = true
        AH.StepNow()
        local st, gen2, inFlight = AH.ChainState()
        t:ok(st == "asked" and inFlight == 990002, "the Post's search went first")
        t:eq(#sent, 1, "one search sent")
        -- A step from before (the second chain the old code started) does nothing to the search in flight.
        AH.StepNow(gen0)
        local _, _, still = AH.ChainState()
        t:eq(still, 990002, "an older step doesn't drop the search in flight")
        t:eq(#sent, 1, "and sends nothing")
        t:eq(AH.LookNow(990002, "Test Hide", "post"), true, "a second Post click while it's asked")
        t:eq(#sent, 1, "doesn't ask again")
        -- Its answer: kept, looked at this visit, and the chain goes on.
        t:eq(AH.Answer(990002, { unitPrice = 375, quantity = 40 }), true, "the answer is used")
        t:eq(kept[990002], 375, "its price is kept")
        t:ok(AH.LookedAt(990002) ~= nil, "it counts as looked up this visit")
        t:ok(not AH.Pending(990002), "and isn't pending any more")
        local _, gen3 = AH.ChainState()
        t:ok(gen3 > gen2, "the chain's next step is on its way")
        -- An answer for an item still waiting in the queue counts for it.
        t:eq(AH.Answer(990001, { unitPrice = 12, quantity = 5 }), true, "an answer for a queued item counts")
        t:ok(kept[990001] == 12 and not AH.Pending(990001), "it's priced and leaves the queue")
        t:eq(AH.Answer(990003, { unitPrice = 1 }), false, "an answer for something Flow didn't ask for (your own search) isn't Flow's")
        t:ok(noted(lines, "while asking for another: used for it"), "an answer while asking for another is said in the visit's lines")
        -- What waits for the searches (your own auctions' read) runs once they're done.
        local ran = false
        t:eq(AH.WhenIdle("test read", function() ran = true end), false, "your own auctions' read waits for the searches")
        AH.StepNow()
        t:ok(ran, "and runs once they're done")
        t:ok(not AH.Busy(), "the chain is idle")
        t:eq(AH.WhenIdle("test read", function() ran = "again" end), true, "with nothing searching it runs at once")
        t:eq(ran, "again", "it ran")
        -- A search that can't be sent is asked once more, then counts as nothing listed (a Post isn't held for ever).
        swaps({ { AH, "Send", function() return false, "test" end } }, function()
            AH.LookNow(990004, "Test Stone", "post")
            t:ok(AH.Pending(990004), "not sent: asked again")
            AH.StepNow()
            t:ok(not AH.Pending(990004) and AH.LookedAt(990004) ~= nil, "twice: counted as nothing listed")
        end)
        t:ok(noted(lines, "asked again") and noted(lines, "counted as nothing listed"), "both said in the visit's lines")
        -- (26.53.8) Answered with nobody listing it: that ends a hold (SellEvidence.lua). A row that couldn't be read doesn't.
        local none = {}
        swaps({ { AH, "NoneListed", function(id) none[#none + 1] = id end } }, function()
            AH.LookNow(990005, "Test Dust", "post")
            t:ok(AH.Answer(990005, nil) and none[1] == 990005, "nobody lists it: kept as that")
            AH.LookNow(990006, "Test Dust Two", "post")
            t:ok(AH.Answer(990006, nil, true) and #none == 1, "its row couldn't be read: nothing learned")
        end)
        t:ok(noted(lines, "search sent: Test Hide [990002] (post)"), "each search is noted with its kind")
    end)
    AH.Reset()
    for _, id in ipairs({ 990001, 990002, 990003, 990004, 990005, 990006 }) do AH.looked[id] = nil end
    AH.ForgetForTest({ [990005] = 1, [990006] = 1 })
    AH.searched, AH.priced = searched, priced
end)

-- (26.52.9: a price from before this visit waits for this visit's read once it's on its way, however young:
-- "the prices suggested for sale are from the last scan".)
ns:Register("test", "auction lookups: a price read this visit posts while another search of it is queued; an older one waits for its read", function(t)
    local P = ns.posting
    local now, opened = 100000, 99000
    t:eq(P.Fresh(now - 60, nil, true, opened, now, true), "wait", "a minute old, from before this visit, its read on its way: wait for it")
    t:eq(P.Fresh(now - 60, nil, false, opened, now, true), "ok", "a minute old and no read coming (the read skipped): post")
    t:eq(P.Fresh(now - 6 * 86400, opened + 10, true, opened, now, true), "ok", "looked up this visit: post, the Market's search of it can wait")
    t:eq(P.Fresh(now - 6 * 86400, nil, true, opened, now, true), "wait", "six days old and its search under way: wait")
end)

ns:Register("test", "click: a Sell row with an old price reads it first, its Post greyed, then posts at the price that came back", function(t)
    if InCombatLockdown() then return end
    local AH, P, H = ns.auction, ns.posting, ns.auctionHub
    if AH.IsOpen() or P.AtHouse() then return end   -- (at an auction house its own searches are running)
    local id, name = 2447, "Peacebloom"
    local old = time() - 6 * 86400
    local prices = { [id] = { 60, old } }
    local sent, posted, lines = {}, nil, {}
    local searched, priced = AH.searched, AH.priced
    local putBack = H.Keep and H.Keep() or function() end
    AH.Reset()
    AH.looked[id] = nil
    AH.searched = nil
    local function listed()
        local p = prices[id]
        return { { id = id, name = name, count = 20, have = 20, each = p[1] - 1, seen = p[1], seenAt = p[2], vendor = 10, flowEach = p[1] - 1 } }
    end
    swaps({
        { AH, "IsOpen", function() return true end },
        { AH, "CanLook", function() return true end },
        { AH, "Ready", function() return true end },
        { AH, "Send", function(i) sent[#sent + 1] = i; return true, { itemID = i } end },
        { AH, "Keep", function(best) for i, u in pairs(best) do prices[i] = { math.floor(u), time() } end return 1 end },
        { AH, "Price", function(_, i) local p = prices[i]; if p then return p[1], p[2] end end },
        { AH, "Note", function(line) lines[#lines + 1] = line end },
        { P, "AtHouse", function() return true end },
        { P, "List", listed },
        { P, "PostNow", function(row, at) posted = { each = row.each, count = row.count, at = at }; return true, nil, row end },
    }, function()
        local okS = pcall(H.Show, H, "sell")
        local pf = P._Frame()
        t:ok(okS and pf ~= nil, "Flow Auctions opens on Sell")
        if not pf then return end
        local r = pf.rows[1]
        t:ok(r.row ~= nil and r.row.id == id, "the row is listed")
        if not (r.row and r.row.id == id) then r.row = listed()[1] end
        local click = r.post and r.post:GetScript("OnClick")
        t:ok(click ~= nil, "the row has a Post button")
        if not click then return end
        -- (26.52.9) Opened with a six-day-old price: the row reads its price, its Post buttons greyed, no old price in
        -- its boxes, and its look-up already sent.
        t:ok(r.reading == true, "the row is reading its price")
        t:ok((r.text:GetText() or ""):find(P.READING, 1, true) ~= nil, "and says so: " .. tostring(r.text:GetText()))
        t:ok(not r.post:IsEnabled() and not r.one:IsEnabled(), "its Post buttons are greyed until its read is in")
        t:eq((r.gold:GetText() or "") .. (r.silver:GetText() or "") .. (r.copper:GetText() or ""), "", "the old price isn't in its boxes")
        t:ok(#sent == 1 and sent[1] == id, "its search went out as the list opened")
        -- A click anyway (a key, a macro): it waits, and neither asks again nor posts.
        local ok1, err1 = pcall(click, r.post, "LeftButton")
        t:ok(ok1, "clicking Post works" .. (ok1 and "" or (": " .. tostring(err1))))
        local status = pf.status and pf.status:GetText() or ""
        t:ok(status:find("still looking up", 1, true) ~= nil, "a click before the answer waits: " .. status)
        t:ok(#sent == 1 and posted == nil, "nothing posted at the old price, nothing asked again")
        -- The answer comes: 75c the cheapest. The list follows it (a moment later in the game: P.REFRESH_AFTER).
        t:eq(AH.Answer(id, { unitPrice = 75, quantity = 400 }), true, "the answer arrives and is used")
        P.RefreshNow(nil, true)
        t:ok(not r.reading, "the row is live once its read is in")
        t:ok(r.post:IsEnabled() and r.one:IsEnabled(), "its Post buttons are enabled")
        t:eq(P.PriceFromParts(r.gold:GetText(), r.silver:GetText(), r.copper:GetText()), 74, "with the new price in its boxes (1c under 75c)")
        -- The click: posted at the new price.
        local ok3 = pcall(click, r.post, "LeftButton")
        t:ok(ok3 and posted ~= nil, "the next click posts")
        t:eq(posted and posted.each, 74, "at the price that came back (1c under 75c), not the old one")
        t:ok(posted and posted.at and time() - posted.at < 60, "from a price seen just now")
        status = pf.status and pf.status:GetText() or ""
        t:ok(status:find("Posting 20 x Peacebloom", 1, true) ~= nil, "it says it's posting (\"Posted\" once it's up: PostSent.lua): " .. status)
        -- A row made before the answer came (the old price on it) is priced again before it goes up.
        posted = nil
        P:Click({ id = id, name = name, count = 20, have = 20, each = 59, seen = 60, seenAt = old, vendor = 10 })
        t:eq(posted and posted.each, 74, "a row with the old price on it posts at the new one")
        t:ok(noted(lines, "post re-priced: Peacebloom"), "and says so in the visit's lines")
        t:ok(noted(lines, "post held: Peacebloom") and noted(lines, "search sent: Peacebloom [2447] (sell)"), "the hold and the search are in the visit's lines")
    end)
    AH.Reset()
    AH.looked[id] = nil
    AH.searched, AH.priced = searched, priced
    putBack()
end)

ns:Register("test", "auction lookups: each visit keeps its own lines, with what came of its searches", function(t)
    local AH = ns.auction
    local sum = AH.VisitSum({ sent = 33, answered = 30, other = 1, retried = 2, dropped = 2, waited = 12.34 }, 95, 3)
    t:ok(sum:find("closed after 95 s: 33 search(es) sent, 30 answered, 1 answered while asking for another, 2 asked again, 2 counted as nothing listed", 1, true) ~= nil, "the counts: " .. sum)
    t:ok(sum:find("waited 12.3 s in all", 1, true) ~= nil and sum:find("3 never asked", 1, true) ~= nil, "the wait and what was left")
    if AH.IsOpen() then return end
    local was, visit, stats = ns.db.ah.visits, AH.visit, AH.stats
    ns.db.ah.visits = nil
    local realLog = ns.Log
    ns.Log = function() end   -- (the test's lines stay out of your log)
    local ok, err = pcall(function()
        AH.StartVisit(1000)
        AH.Note("search sent: Test Herb [990001] (sell)", true)
        AH.EndVisit(1060, 0)
        local out = table.concat(AH.VisitLines(), "\n")
        t:ok(out:find("search sent: Test Herb [990001] (sell)", 1, true) ~= nil, "the visit's search is in the diagnostics")
        t:ok(out:find("closed after 60 s", 1, true) ~= nil, "with how it ended")
        for i = 1, AH.VISITS + 1 do AH.StartVisit(2000 + i) end
        t:eq(#ns.db.ah.visits, AH.VISITS, "only the last visits are kept")
    end)
    ns.Log = realLog
    ns.db.ah.visits, AH.visit, AH.stats = was, visit, stats
    t:ok(ok, "the visit's record works" .. (ok and "" or (": " .. tostring(err))))
end)

-- (26.51.2) "I have a few things in my bags ... they say auction house, crafting materials, none of your professions
-- use ... but then it doesn't give me the option when I'm at the auction house. So there's Silverleaf, but it is showing
-- me that the auction price is the same as the vendor price ... Same as going with Raptor Hide."
ns:Register("test", "auction rule: worth posting is the price less the cut and the deposit, a tenth over the vendor", function(t)
    local P = ns.posting
    -- Raptor Hide: 2.28s seen, Flow asks 2.25s, a vendor pays 2.08s.
    t:eq(math.floor(P.Net(225, 208, 0.05, 0.20) + 0.5), 172, "2.25s less 5% and the deposit (20% of 2.08s): about 1.72s")
    t:ok(not P.Pays(225, 208, 0.05, 0.20), "under a vendor's 2.08s: the vendor's")
    t:ok(not P.Pays(10, 10, 0.05, 0.20), "the same as a vendor: the vendor's")
    t:ok(P.Pays(17, 10, 0.05, 0.20), "Silverleaf at 17c against a vendor's 10c: worth posting")
    -- 16c against 10c: 15.2c after the cut, less a 2c deposit for 8 h (13.2c, over the 12c needed) or 6c for 24 h (9.2c).
    t:ok(P.Pays(16, 10, 0.05, 0.20) and not P.Pays(16, 10, 0.05, 0.60), "16c: worth it for 8 h; the 24 h deposit is three times that: not any more")
    t:ok(P.Pays(500, 0, 0.05, 0.20), "no vendor price: anything that leaves a copper")
    t:ok(not P.Pays(nil, 10, 0.05, 0.20), "no price: nothing to post")
    t:near(P.PaysNeed(100), 111, 1e-6, "it has to leave a tenth and a copper over the vendor")
end)

ns:Register("test", "auction rule: the bag mark and Flow Auctions' list agree, by the one rule", function(t)
    local P, D = ns.posting, ns.disposition
    local money = function(c) return c .. "c" end
    local id = 990010   -- (no posts of it, so no raise)
    for _, case in ipairs({ { 228, 208 }, { 18, 10 }, { 10, 10 }, { 11, 10 }, { 400, 100 }, { 2500, 300 }, { 150, 140 } }) do
        local seen, vendor = case[1], case[2]
        local v = D.MaterialVerdict("crafting material none of your professions use", seen, nil, money, D.NoCopper(), D.CheckOf(id, seen, vendor))
        local ask = P.Price(seen, nil, nil, P.AllowCopper(), P.Raise(id))
        local listed = ask ~= nil and P.Beats(ask, vendor, 1, P.Cut())
        t:eq(v.action == "ah", listed, string.format("seen %dc, vendor %dc: the mark (%s) and the list (%s) agree", seen, vendor, v.action, tostring(listed)))
    end
    local v = D.MaterialVerdict("crafting material none of your professions use", 10, nil, money, false, { pays = false, ask = 9, net = 6.55, need = 12, vendor = 10 })
    t:eq(v.action, "sell", "Silverleaf at the vendor's price: the vendor's")
    t:ok(v.reason:find("a vendor pays 10c", 1, true) ~= nil and v.reason:find("to a vendor", 1, true) ~= nil, "and it says the numbers: " .. v.reason)
    t:ok(v.ahCandidate, "still looked up at the auction house (a better price turns it back)")
    v = D.MaterialVerdict("crafting material none of your professions use", nil, nil, money, false, nil)
    t:ok(v.action == "ah" and v.reason:find("no auction price known yet", 1, true) ~= nil, "no price: held for the auction house, looked up there first")
    t:ok(v.reason:find("%dc") == nil, "and no price made up: " .. v.reason)
end)

ns:Register("test", "auction sell: rows past the first ten scroll, and what has no price yet is said and looked up first", function(t)
    local P = ns.posting
    t:eq(P.Offset(20, 18), 8, "scrolled past the end: the last ten")
    t:eq(P.Offset(-3, 18), 0, "before the start: the first")
    t:eq(P.Offset(5, 4), 0, "a short list: from the top")
    t:eq(P.MoreText(0, 18, 10), " Rows 1-10 of 18: scroll for the rest.", "says there are more")
    t:eq(P.MoreText(0, 9, 10), "", "all shown: nothing")
    local one = P.UnpricedText({ { id = 765, name = "Silverleaf" } })
    t:ok(one:find("1 marked for the auction house has no price yet (Silverleaf)", 1, true) ~= nil, "one with no price: " .. one)
    t:eq(P.UnpricedText({}), "", "none: nothing")
    local AH = ns.auction
    local asked = {}
    swaps({
        { AH, "CanLook", function() return true end },
        { AH, "Pending", function(i) return i == 2 end },
        { AH, "LookedAt", function(i) return i == 3 and 1 or nil end },
        { AH, "LookNow", function(i, _, kind) asked[#asked + 1] = { i, kind } return true end },
    }, function()
        t:eq(P.LookUnpriced({ { id = 1, name = "A" }, { id = 2, name = "B" }, { id = 3, name = "C" } }), 1, "only the one not asked yet this visit")
    end)
    t:ok(#asked == 1 and asked[1][1] == 1 and asked[1][2] == "sell", "looked up as something you'd sell, first")
end)

ns:Register("test", "click: the Sell page's wheel shows the rows past the first ten (Silverleaf was 13th of 18)", function(t)
    if InCombatLockdown() then return end
    local P, H = ns.posting, ns.auctionHub
    local putBack = H.Keep and H.Keep() or function() end
    local rows = {}
    for i = 1, 18 do rows[i] = { id = 990100 + i, name = (i == 13 and "Silverleaf" or ("Test Herb " .. i)), count = 1, have = 1, each = 2000 - i, vendor = 1, gain = 100 } end
    local wasOffset = P.offset
    swaps({
        { P, "List", function(_, unpriced) if unpriced then unpriced[1] = { id = 990200, name = "Raptor Hide" } end return rows end },
        { P, "LookUnpriced", function() return 0 end },
    }, function()
        P.offset = 0
        local okS = pcall(H.Show, H, "sell")
        local pf = P._Frame()
        t:ok(okS and pf ~= nil, "Flow Auctions opens on Sell")
        if not pf then return end
        pcall(P.Fill, P)
        t:eq(pf.rows[1].row and pf.rows[1].row.id, 990101, "the first row first")
        local note = pf.note:GetText() or ""
        t:ok(note:find("Rows 1-10 of 18", 1, true) ~= nil, "the note says there are more: " .. note)
        t:ok((pf.noteFull or ""):find("has no price yet (Raptor Hide)", 1, true) ~= nil and note:find("1 with no price yet", 1, true) ~= nil, "and what has no price yet (named when you point at the line)")
        local wheel = pf:GetScript("OnMouseWheel")
        t:ok(wheel ~= nil, "the page takes the mouse wheel")
        if not wheel then return end
        local okW = pcall(wheel, pf, -1)
        okW = pcall(wheel, pf, -1) and okW
        t:ok(okW, "turning the wheel works")
        local seen = false
        for i = 1, P.ROWS do if pf.rows[i]:IsShown() and pf.rows[i].row and pf.rows[i].row.name == "Silverleaf" then seen = true end end
        t:ok(seen, "Silverleaf shows after scrolling down")
        t:eq(P.offset, 6, "two turns down: from row 7")
        pcall(wheel, pf, 5)
        t:eq(P.offset, 0, "back up: the top")
    end)
    P.offset = wasOffset or 0
    pcall(P.Fill, P)
    putBack()
end)
