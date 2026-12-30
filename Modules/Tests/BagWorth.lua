-- Self-tests for what the things in your bags would bring (26.53.60, Items/BagWorth.lua): the sum, its words, what it
-- gained this session, when it's added up, and the gold on Flow Top Bar. Same harness as Modules/Tests.lua.
-- Bags, prices and verdicts are made up and passed in; only Flow's own functions are stood in for.

local _, ns = ...

local with = ns.tests.With
local NOW, DAY = 1798000000, 86400

-- Flow's own functions stood in for while fn runs, then put back.
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
-- A row as the Sell list makes it: asked at `ask` each, all you have.
local function lists(r) return { each = r.ask, have = r.count, count = 1, vendor = r.sell } end
local function sum(rows, o)
    o = o or {}
    return ns.bagWorth.Sum(rows, { cut = 0.05, now = NOW, copper = o.copper, row = o.row or lists, unsure = o.unsure })
end
local function has(lines, words)
    for i, l in ipairs(lines) do if l:find(words, 1, true) then return i end end
    return nil
end

ns:Register("test", "bag worth: only what Flow lets go counts, each at what it really brings", function(t)
    local s = sum({
        { name = "Silk Cloth", action = "ah", count = 20, sell = 150, ask = 400, ahAt = NOW - 3600 },
        { name = "Grey Fang", action = "sell", count = 5, sell = 80 },
        { name = "Sword", action = "keep", count = 1, sell = 9000, ask = 90000 },
        { name = "Robe", action = "equip", count = 1, sell = 9000 },
        { name = "Wand", action = "de", count = 1, sell = 700 },
    })
    t:eq(s.ah, 20 * 380, "the auction house's: the price asked for all of them, less the house's 5%")
    t:eq(s.vendor, 5 * 80, "a vendor's: the vendor's price")
    t:eq(s.total, s.ah + s.vendor, "together")
    t:eq(#s.top, 2, "what's kept, worn or disenchanted isn't in it")
    t:eq(s.top[1].name, "Silk Cloth", "the dearest first")
    t:eq(sum({}).total, 0, "nothing to sell: nothing")
end)

ns:Register("test", "bag worth: the usual price where Flow would ask more, never under a vendor's", function(t)
    local function one(r) r.name, r.action, r.count = "Thing", "ah", 1; return sum({ r }) end
    t:eq(one({ sell = 10, ask = 1000, check = { median = 600 } }).ah, 570, "usually 6s, asked at 10s: counted at 6s")
    t:eq(one({ sell = 10, ask = 400, check = { median = 600 } }).ah, 380, "asked under the usual: at what's asked")
    t:eq(one({ sell = 10, ask = 1000, check = { ours = { each = 475 } } }).ah, 475, "no usual price: what yours sold for")
    t:eq(one({ sell = 900, ask = 910 }).ah, 900, "less than a vendor's after the cut: the vendor's price")
end)

ns:Register("test", "bag worth: marked for the auction house and not listed: a vendor's price; no price yet: not counted, and said", function(t)
    local rows = {
        { name = "Left out", action = "ah", count = 2, sell = 375, kind = "thin" },
        { name = "No price", action = "ah", count = 3, sell = 50, kind = "wait" },
        { name = "Your pick, no price", action = "ah", count = 1, sell = 50, kind = "none" },
        { name = "Soulbound", action = "ah", count = 1, sell = 20, bound = true, ask = 5000 },
        { name = "Under a silver", action = "ah", count = 10, sell = 4, ah = 33, ask = 32 },
        { name = "Broken", action = "ah", count = 1, sell = 7, kind = "error" },
    }
    local s = sum(rows, { copper = false, row = function(r)
        if r.kind == "thin" then return nil, { have = 2, each = 380 } end
        if r.kind == "wait" then return nil, nil, { id = 1 } end
        if r.kind == "none" then return { each = 0, have = 1, noPrice = true } end
        if r.kind == "error" then error("no") end
        return lists(r)
    end })
    t:eq(s.ah, 0, "none of them counts as the auction house's")
    t:eq(s.vendor, 750 + 20 + 40 + 7, "what the list leaves out, can't take or fails on: the vendor's price")
    t:eq(s.wait, 2, "two with no price yet: counted as such, no guess")
    t:ok(has(ns.bagWorth.Lines(0, { worth = s }), "2 things with no price yet, not counted"), "and the tooltip says so")
    s = sum({ rows[2] }, { row = function() return nil, nil, { id = 1 } end })
    t:ok(has(ns.bagWorth.Lines(0, { worth = s }), "1 thing with no price yet, not counted"), "one: said as one, with nothing else to sell")
end)

ns:Register("test", "bag worth: the sum asks the price the Sell list asks", function(t)
    local P, D = ns.posting, ns.disposition
    local rows = {
        { id = 990101, name = "Zzz Cloth", action = "ah", count = 12, stacks = 1, sell = 20, quality = 1, ah = 500, ahAt = NOW },
        { id = 990102, name = "Zzz Pearl", action = "ah", count = 1, stacks = 1, sell = 100, quality = 2, ah = 4200, ahAt = NOW },
    }
    swaps({ { D, "Inventory", function() return rows end }, { P, "Cut", function() return 0.05 end }, { P, "Hours", function() return 24 end },
            { P, "AllowCopper", function() return true end }, { ns.priceLearn, "Ask", function() return nil end } }, function()
        local list, want = P.List(), 0
        t:eq(#list, 2, "both are on the Sell list")
        for _, r in ipairs(list) do want = want + math.floor(r.each * 0.95 * r.have + 0.5) end
        t:eq(ns.bagWorth.Sum(rows, { cut = 0.05, now = NOW, copper = true }).ah, want, "its prices, all you have, less the cut")
    end)
end)

ns:Register("test", "bag worth: on the bar beside the gold; nothing under a few silver", function(t)
    local W = ns.bagWorth
    t:eq(W.BarText({ total = 24000 }), "+2.4g", "a small +2.4g")
    t:eq(W.BarText({ total = W.MIN - 1 }), nil, "under a few silver: nothing")
    t:eq(W.BarText(nil), nil, "not added up yet: nothing")
    local IB = ns.infoBar
    local tile = IB.Tiles({ "gold" }, { gold = 634000 }, nil, { worth = { total = 24000 } })[1]
    t:eq(tile.text, "63.4g", "the gold as it was")
    t:eq(tile.aside, "+2.4g", "and beside it what the bags would bring")
    t:eq(IB.Tiles({ "gold" }, { gold = 634000 }, nil, {})[1].aside, nil, "none known: the gold alone")
    t:eq(IB.Tiles({ "gold" }, {}, nil, { worth = { total = 24000 } })[1].aside, nil, "the gold not known: nothing beside it")
    t:ok(IB.TextsChanged({ gold = "63.4g" }, { tile }), "a new sum is a change")
    t:ok(not IB.TextsChanged({ gold = IB.Says(tile) }, { tile }), "the same one isn't")
    t:ok(IB.ItemWidth(30, 14, 20) > IB.ItemWidth(30, 14) + 20, "room is made for it")
end)

ns:Register("test", "bag worth: the tooltip is short, and says more with Ctrl", function(t)
    local W, TR = ns.bagWorth, ns.tipRows
    local rows = {}
    for i = 1, 7 do rows[i] = { name = "Thing " .. i, action = i == 7 and "sell" or "ah", count = i, sell = i == 7 and 1 or 10, ask = 10000, ahAt = NOW - 22 * 3600 } end
    local c = { worth = sum(rows), goldStart = 600000, gain = 8000, now = NOW }
    local s = c.worth
    local l = W.Lines(634000, c)
    t:eq(l[1], "In your bags: about " .. ns.Money(s.total) .. " (auction house " .. ns.Money(s.ah) .. ", vendor " .. ns.Money(s.vendor) .. ")", "what they'd bring, and where")
    t:eq(l[2], "Together: about " .. ns.Money(634000 + s.total), "with your gold")
    t:eq(l[3], "This session: +3.4g, and about +80s in your bags", "this session's gold, and what the bags gained")
    t:eq(l[4], TR.HINT, "then the Ctrl line")
    t:eq(#l, 4, "and nothing more: no goal, no rate, no old prices")
    c.ctrl = true
    l = W.Lines(634000, c)
    t:ok(has(l, "Thing 6 x6: 5.7g") == 4, "with Ctrl: the dearest first, with its count")
    t:ok(has(l, "Thing 2 x2") and not has(l, "Thing 1:"), "five at most")
    t:ok(has(l, "and 2 more"), "the rest counted")
    t:ok(has(l, "Prices seen 22 h ago"), "how old the prices are")
    t:ok(has(l, "After the house's 5% cut; Flow Auctions shows what it asks, before it"), "and why the Sell list's sum is higher")
    t:ok(not has(l, TR.HINT), "no hint while it's held")
    t:eq(#W.Lines(634000, {}), 0, "switched off or not known: nothing of it")
end)

ns:Register("test", "bag worth: old prices say so, when a real part of it goes by them", function(t)
    local W = ns.bagWorth
    local function rows(oldAsk) return { { name = "New", action = "ah", count = 1, sell = 1, ask = 10000, ahAt = NOW - 3600 },
        { name = "Old", action = "ah", count = 1, sell = 1, ask = oldAsk, ahAt = NOW - 5 * DAY } } end
    t:ok(has(W.Lines(0, { worth = sum(rows(9000)), now = NOW }), "Some of the prices are over 3 days old"), "half of it by a price 5 days old: said")
    t:ok(not has(W.Lines(0, { worth = sum(rows(300)), now = NOW }), "days old"), "a trifle: not")
    t:ok(has(W.Lines(0, { worth = sum(rows(300)), now = NOW, ctrl = true }), "Prices seen 1 h ago to 5 days ago"), "Ctrl says both ends")
end)

ns:Register("test", "bag worth: what you're saving for, only when there is something", function(t)
    local W = ns.bagWorth
    local ride = { what = "Learn riding", need = 900000 }
    t:eq(W.GoalLine(ride, 634000, 24000), "Learn riding, 90g: 24.2g to go with your bags sold", "what's left once the bags are sold")
    t:eq(W.GoalLine(ride, 634000, 0), "Learn riding, 90g: 26.6g to go", "empty bags: not named")
    t:eq(W.GoalLine(ride, 890000, 24000), "Learn riding, 90g: enough with your bags sold", "the bags make it up")
    t:eq(W.GoalLine(ride, 900000, 0), "Learn riding, 90g: you have it", "and when you have it")
    t:eq(W.GoalLine({ what = "Learn riding", need = 900000, level = 40 }, 0, 0, 38), "Learn riding, 90g at level 40: 90g to go", "a few levels before")
    t:eq(W.GoalLine(nil, 1, 1), nil, "nothing you're saving for: no line")
    t:ok(pcall(ns.goldPlan.Goal), "what it is comes from the Gold tab's own list of goals")
end)

ns:Register("test", "bag worth: what the bags gained this session is what you earned, not what you moved", function(t)
    local W = ns.bagWorth
    local st = {}
    t:eq(W.Book(st, 1000, 2, 0), 0, "what you came with is the start")
    t:eq(W.Book(st, 1500, 0, 5), 0, "what was still loading belongs to it")
    t:eq(W.Book(st, 1900, 0, 20), 400, "then what you loot is gained")
    t:eq(W.Book(st, 900, 0, 30), -600, "sold at a vendor: out of the bags, and into your purse")
    st.away = { bank = true }
    t:eq(W.Book(st, 5000, 0, 40), -600, "the bank open: what you take out isn't earned")
    st.away, st.anew = {}, 50
    t:eq(W.Book(st, 5200, 0, 48), -600, "nor just after, while the bags settle")
    t:eq(W.Book(st, 5300, 0, 51), -600, "the last of it")
    t:eq(W.Book(st, 5400, 0, 60), -500, "and from there it counts on")
end)

ns:Register("test", "bag worth: a mailbox, a bank, an auction house or a trade holds the count, and lets go when it closes", function(t)
    local W = ns.bagWorth
    W.Away("mail", false, 5)
    t:eq(W.book.anew, nil, "closed without being open (the game says it twice): nothing")
    W.Away("mail", true); W.Away("bank", true)
    W.Away("mail", false, 10)
    t:ok(W.book.away.bank and not W.book.away.mail, "one closed, the other still holds it")
    t:eq(W.book.anew, 10 + W.AFTER, "and a new start a few seconds after")
end)

ns:Register("test", "bag worth: it follows the verdicts and asks for none itself", function(t)
    local W, D = ns.bagWorth, ns.disposition
    local asked, soon = 0, 0
    local item = { sellPrice = 80, quality = 0 }
    swaps({
        { D, "EachBagItem", function(_, fn) for slot = 1, 3 do fn(0, slot, "|Hitem:99020" .. slot .. "|h[Zzz " .. slot .. "]|h") end end },
        { D, "Decide", function() asked = asked + 1 end },
        { D, "Cached", function(_, _, slot)
            if slot == 1 then return { action = "sell", spare = 5, item = item } end
            if slot == 2 then return { action = "keep", item = item } end
        end },
        { D, "AuctionQuote", function() return nil end }, { D, "Warmed", function() return true end },
        { ns, "InFight", function() return false end }, { W, "Take", function(s) W.sum = s end },
    }, function()
        local step
        W.Go(function(_, fn) step = fn end)
        t:ok(step ~= nil and W.sum == nil, "nothing in the same frame")
        for _ = 1, 10 do local s = step; step = nil; if not s then break end; s() end
        t:ok(W.sum and W.sum.vendor == 400, "added up from the verdicts there are")
        t:eq(asked, 0, "none is asked for")
        t:eq(W.sum and W.sum.unsure, 1, "a slot with none yet is counted as such")
    end)
    local found = false
    for _, fn in ipairs(D.followers) do found = found or fn == W.Soon end
    t:ok(found, "it's called each time all the verdicts are in")
    with(W, "Soon", function() soon = soon + 1 end, function()
        with(ns.db.ah, "yours", {}, function() ns.posting.SetYours(990201, "each", 500) end)
    end)
    t:eq(soon, 1, "and when you set a price of your own")
end)

ns:Register("test", "bag worth: nothing is added up in a fight, or before the verdicts are in", function(t)
    local W, D = ns.bagWorth, ns.disposition
    local ran = 0
    local fight, warmed = true, true
    swaps({ { ns, "InFight", function() return fight end }, { D, "Warmed", function() return warmed end },
            { ns.perf, "Spread", function() ran = ran + 1; return { over = true } end } }, function()
        W.Go()
        t:eq(ran, 0, "in a fight: not")
        fight, warmed = false, false
        W.Go()
        t:eq(ran, 0, "verdicts still to come: not")
        warmed = true
        W.Go()
        t:eq(ran, 1, "after both: once")
    end)
end)

ns:Register("test", "bag worth: the route's auction house step says the same amount", function(t)
    local W, P = ns.bagWorth, ns.posting
    local def = ns:Get("navGoal", "auctionhouse")
    local rows = { { id = 990301, name = "Zzz", action = "ah", stacks = 8, count = 8, sell = 1, ah = 999999, ahAt = NOW } }
    local function text()
        local ok, goals = pcall(def.collect)
        t:ok(ok, "no error (" .. tostring(goals) .. ")")
        return ok and goals and goals[1] and goals[1].text or nil
    end
    swaps({ { ns.disposition, "Inventory", function() return rows end }, { P, "WorthTrip", function() return "worth" end } }, function()
        local none = text()
        W.sum = { ah = 21800, vendor = 5000, total = 26800 }
        local got = text()
        if not got then return end   -- (no auction house Flow knows of from here, or one is open)
        t:ok(got:find("about 2.18g", 1, true), "the auction house's part of the sum: " .. got)
        t:ok(none and not none:find("about", 1, true), "not added up yet: no amount")
    end)
end)

ns:Register("test", "farming log: what an hour brings this session, once there's enough of it", function(t)
    local F = ns.farmLog
    local d = {}
    local value = function(id) return id == 1 and 100 or 500000 end
    F.AddItem(d, 1, "", "kills", 1, 100)
    F.AddCoin(d, 1, "", 2000)
    F.AddTime(d, 1, "", F.MIN_RATE - 30)
    t:eq(F.SessionRate(d, value), nil, "under ten minutes: nothing said")
    F.AddTime(d, 1, "", 30 + F.MIN_RATE)
    t:near(F.SessionRate(d, value), 12000 * 3, 1, "20 minutes: three times it")
    F.AddItem(d, 1, "", "kills", 2, 1)
    t:near(F.SessionRate(d, value), 12000 * 3, 1, "one lucky drop isn't an hour's rate")
    t:eq(F.SessionRate(nil, value), nil, "not out farming now: nothing")
    t:ok(has(ns.bagWorth.Lines(0, { worth = sum({}), rate = 36000 }), "Farming: about 3.6g an hour this session"), "the tooltip's words")
end)

ns:Register("test", "click: the gold on Flow Top Bar opens Flow Auctions to sell, its menu has the tick, its tip opens", function(t)
    local W, IB, H = ns.bagWorth, ns.infoBar, ns.auctionHub
    local had = ns.db.screen
    ns.db.screen = { infoBar = true, infoBarMetrics = "gold xp", infoBarProgress = false }
    W.sum = { ah = 20000, vendor = 4000, total = 24000, wait = 0, old = 0, cut = 0.05, top = { { name = "Zzz", n = 1, v = 20000, ah = true } } }
    local view, open = H.view, false
    local ok, err = pcall(swaps, {
        { ns:Get("infoBarItem", "gold"), "value", function() return "63.4g" end },   -- (whatever you have)
        { IB, "ApplyPush", function() end }, { IB, "FadeGame", function() end }, { IB, "FoldGame", function() end },
        { IB, "PopFadeGame", function() end }, { IB, "PopMove", function() return true end }, { IB, "FadeAddonButtons", function() end },
        { H, "IsOpen", function() return open end }, { H, "Show", function(_, v) open, H.view = true, v end }, { H, "Hide", function() open = false end },
    }, function()
        IB.Refresh()
        local b
        for _, x in ipairs(IB.Buttons()) do if x.id == "gold" and x:IsShown() then b = x end end
        t:ok(b ~= nil, "the gold is on the bar")
        if not b then return end
        t:ok(b.aside:IsShown() and b.aside:GetText() == "+2.4g", "with what the bags would bring beside it: " .. tostring(b.aside:GetText()))
        t:runs("a click", b:GetScript("OnClick"), b, "LeftButton")
        t:ok(open and H.view == "sell", "Flow Auctions, on what to sell")
        t:runs("another", b:GetScript("OnClick"), b, "LeftButton")
        t:ok(not open, "and away again")
        t:runs("pointing at it", b:GetScript("OnEnter"), b)
        t:runs("leaving it", b:GetScript("OnLeave"), b)
        local tip = IB.ItemTip("gold", 634000, { worth = W.sum })
        t:ok(tip[#tip]:find("Click: what to sell, in Flow Auctions", 1, true) ~= nil, "the tip says what a click does")
        local row
        for _, r in ipairs(IB.ItemRows("gold")) do if r.kind == "bagworth" then row = r end end
        t:ok(row and row.checked == true, "its menu has the tick, on at first")
        if not row then return end
        t:runs("unticking it", row.func)
        t:ok(ns.db.screen.infoBarBagWorth == false and not b.aside:IsShown(), "unticked: the gold alone, at once")
        t:runs("ticking it", row.func)
        t:ok(ns.db.screen.infoBarBagWorth == nil and b.aside:IsShown(), "ticked: back")
    end)
    H.view = view
    ns.db.screen = had
    pcall(IB.Refresh)
    if not ok then error(err, 0) end
end)

ns:Register("test", "bag worth: Flow Auctions' Gold tab says the same for what to list", function(t)
    local P = ns.posting
    local rows = { { name = "Hide", action = "ah", count = 5, sell = 10, ask = 700, check = { median = 600 } }, { name = "Cloth", action = "ah", count = 40, sell = 1, ask = 50 } }
    local function row(r) return { name = r.name, each = r.ask, have = r.count, count = 1, vendor = r.sell, usual = P.UsualOf(r, 0.05) } end
    local s = sum(rows, { row = row })
    local list = ns.goldPlan.ToList({ row(rows[1]), row(rows[2]) }, 0.05)
    t:near(list.total, s.ah, 1, "all you have of each, at the usual price where Flow would ask more")
    t:eq(P.WorthOf({ each = 0, noPrice = true, have = 3 }, 0.05), nil, "picked with no price yet: nothing to say")
end)

ns:Register("test", "bag worth: the sum takes a small share of a frame", function(t)
    local W, D = ns.bagWorth, ns.disposition
    local todo = {}
    swaps({ { ns, "InFight", function() return false end }, { D, "Warmed", function() return true end }, { D, "Inventory", function() return {}, 0, 0, 0 end },
        { W, "Take", function() end } }, function()
        local job = W.Go(function(_, fn) todo[#todo + 1] = fn end)
        t:ok(job and job.ms == W.MS and W.MS <= 2, "2 ms of one at most")
        t:ok(not job.over, "none of it in the frame that asked")
        job.Rush()
        t:ok(job.over, "and it gets done")
    end)
end)
