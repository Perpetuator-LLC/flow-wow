-- Self-tests for Flow Auctions' Sell page as items, its price reset, and the chart's dot strip
-- (0.35.1005 on). Same harness as Modules/Tests.lua.
--
-- "In Flow Auctions' Sell tab, when I hover over Kingsblood (I wish it showed as an item, with its icon), it
-- should highlight the item in my bag so I can find it, then alt-click it for the price chart and history."

local _, ns = ...

-- Stands in for one of Flow's own functions (never a game one) for the length of fn.
local function swap(tbl, key, value, fn)
    local was = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = was
    if not ok then error(err, 0) end
end

ns:Register("test", "auction sell: a row's name is in its quality's colour", function(t)
    local P = ns.posting
    local colors = { [2] = { hex = "|cff1eff00" }, [3] = { r = 0, g = 0.44, b = 0.87 } }
    t:eq(P.NameText({ name = "Pagan Mitts", quality = 2 }, colors), "|cff1eff00Pagan Mitts|r", "a green is green")
    t:eq(P.NameText({ name = "Blue Thing", quality = 3 }, colors), "|cff0070dd" .. "Blue Thing|r", "a colour with no hex is written from r, g, b")
    t:eq(P.NameText({ name = "Kingsblood" }, colors), "Kingsblood", "no quality: the plain name")
    t:ok(#P.HoverLines(0) == 2 and P.HoverLines(0)[1]:find("Open your bags") ~= nil, "bags shut: says to open them")
    t:ok(P.HoverLines(2)[1]:find("2 slots") ~= nil, "lit: says how many slots")
    t:ok(P.HoverLines(0, nil, true)[2]:find("Alt + click the row", 1, true) ~= nil, "Alt + click on the row is said")
    t:ok(P.HoverLines(0, nil, false)[2]:find("Alt", 1, true) == nil, "and not with that click turned off")
end)

ns:Register("test", "click: Flow Auctions' Sell row lights the item in your bags and its icon opens the price chart", function(t)
    if InCombatLockdown() then return end
    local H, P, B, PC = ns.auctionHub, ns.posting, ns.bagIcons, ns.priceChart
    local putBack = H.Keep and H.Keep() or function() end
    local okS = pcall(H.Show, H, "sell")
    local pf = P._Frame()
    t:ok(okS and pf ~= nil, "Flow Auctions opens on Sell")
    if not pf then putBack() return end
    local r = pf.rows[1]
    t:ok(r.icon ~= nil and r.icon.tex ~= nil, "each row has the item's icon")
    local keep = r.row
    r.row = { id = 3356, name = "Kingsblood", count = 5, have = 5, each = 200, quality = 1 }
    -- (0.35.1038) Shown, as a row you point at is: with no row of your own the row was hidden, and a tooltip
    -- owned by a hidden frame never shows ("the game's item tooltip shows" failed on 0.35.1024).
    local wasShown = r:IsShown()
    pf:Show(); r:Show()
    local lit, shown = {}, nil
    swap(B, "Highlight", function(id) lit[#lit + 1] = id or false; return id and 2 or 0 end, function()
        local okE, errE = pcall(r:GetScript("OnEnter"), r)
        t:ok(okE, "pointing at the row works" .. (okE and "" or (": " .. tostring(errE))))
        t:eq(lit[1], 3356, "pointing at the row lights Kingsblood in the bags")
        t:eq(r.flowLit, 2, "the row knows how many slots it lit")
        t:ok(GameTooltip:IsShown(), "the game's item tooltip shows")
        local okL = pcall(r:GetScript("OnLeave"), r)
        t:ok(okL and lit[2] == false, "leaving the row puts the bags back")
    end)
    swap(PC, "Show", function(_, id) shown = id; return true end, function()
        local okC, errC = pcall(r.icon:GetScript("OnClick"), r.icon, "LeftButton")
        t:ok(okC, "clicking the icon works" .. (okC and "" or (": " .. tostring(errC))))
        t:eq(shown, 3356, "clicking the icon opens Kingsblood's price chart")
    end)
    r.row = keep
    if not wasShown then r:Hide() end
    GameTooltip:Hide()
    putBack()
end)

-- (0.35.1006) "There should be a reset on the price: I adjusted the price and there's no way back to Flow's
-- suggestion ... a little reset button."
ns:Register("test", "auction sell: the reset button shows on your price only and says what Flow's price is based on", function(t)
    local P = ns.posting
    t:ok(not P.CanReset({ each = 100 }), "Flow's own price: no reset")
    t:ok(P.CanReset({ each = 100, yours = true }), "your price: the reset shows")
    t:ok(not P.CanReset({ each = 100, yours = true, held = true }), "an experiment's planned price: no reset")
    local money = function(c) return c .. "c" end
    local lines = P.ResetLines({ each = 147, flowEach = 86, seen = 100, seenAt = 1000, raise = 0.1 }, 1000 + 3600, money)
    local all = table.concat(lines, " | ")
    t:ok(all:find("86c each") ~= nil and all:find("yours: 147c") ~= nil, "names Flow's price and yours: " .. all)
    t:ok(all:find("cheapest listing Flow last saw: 100c") ~= nil, "says it's from the cheapest listing seen")
    t:ok(all:find("Raised 10%%") ~= nil, "says when it's raised for selling fast")
    t:ok(table.concat(P.ResetLines({ each = 147 }, 0, money), " "):find("no price of its own") ~= nil, "no price of Flow's: says so")
end)

ns:Register("test", "click: the reset button beside a Sell row's price puts back Flow's price", function(t)
    if InCombatLockdown() then return end
    local H, P = ns.auctionHub, ns.posting
    local putBack = H.Keep and H.Keep() or function() end
    pcall(H.Show, H, "sell")
    local pf = P._Frame()
    if not (pf and pf.rows[1].reset) then t:ok(false, "the Sell row has a reset button") putBack() return end
    local r, id = pf.rows[1], 999991
    local keep, keepYours = r.row, P.Yours(id)
    P.SetYours(id, 3, 147)
    r.row = { id = id, name = "Test Leather", count = 3, have = 8, each = 147, flowEach = 86, yours = true }
    local ok, err = pcall(r.reset:GetScript("OnClick"), r.reset, "LeftButton")
    t:ok(ok, "clicking reset works" .. (ok and "" or (": " .. tostring(err))))
    local y = P.Yours(id)
    t:ok(not (y and y.each), "your price is gone: Flow's price is back")
    t:eq(y and y.count, 3, "the count you set stays")
    P.SetYours(id, false, false)
    if keepYours then P.SetYours(id, keepYours.count or false, keepYours.each or false) end
    r.row = keep
    pcall(P.Fill, P)
    putBack()
end)

-- (0.35.1007) "When I hover a dot, show its details in a strip under the chart."
ns:Register("test", "price chart: the strip words a look, your post with what became of it, and a sale", function(t)
    local PC, PL = ns.priceChart, ns.postLog
    local coin = function(c) return c .. "c" end
    local look = PC.DotText({ at = 1000, price = 147 }, nil, 1000 + 7200, coin)
    t:ok(look:find("147c each") ~= nil and look:find("not a sale") ~= nil, "a look: its price, and that it's the cheapest listed, not a sale: " .. look)
    local post = { id = 1, t = 2000, qty = 5, sold = 2, back = 3, backKind = "expired", src = "flow", hrs = 48, heard = 2000 + 3600 * 3 }
    local s = PC.DotText({ mark = { kind = "post", at = 2000, price = 169, qty = 5 } }, post, 2000 + 86400 * 3, coin)
    t:ok(s:find("You posted 5 at 169c") ~= nil and s:find("by Flow Auctions") ~= nil and s:find("48 h") ~= nil, "a post: how many, the price, who, how long: " .. s)
    t:ok(s:find("2 sold") ~= nil and s:find("3 back unsold") ~= nil and s:find("first buyer 3.0 h") ~= nil, "a post: what became of it")
    t:ok(PC.DotText({ mark = { kind = "post", at = 1, price = 1, qty = 1 } }, nil, 2, coin):find("isn't known") ~= nil, "a post with no record says so")
    t:ok(PC.DotText({ mark = { kind = "sale", at = 1, price = 160, qty = 2 } }, nil, 2, coin):find("Sold 2 at 160c") ~= nil, "a sale")
    t:eq(PL.NearIn({ { id = 5, t = 100 }, { id = 5, t = 300 } }, 5, 304).t, 300, "the post record nearest the mark's time")
    t:eq(PL.NearIn({ { id = 5, t = 100 } }, 5, 500), nil, "none within 10 s: none")
end)

ns:Register("test", "click: pointing at a price chart dot fills the strip under the chart and leaving puts the hint back", function(t)
    if InCombatLockdown() then return end
    local PC = ns.priceChart
    local was = PC.frame and PC.frame:IsShown()
    local wasItem = PC.item
    local ok = pcall(PC.Show, PC, 2318)
    local f = PC._Frame()
    t:ok(ok and f and f.strip ~= nil, "Flow Prices has a strip")
    if not (f and f.strip) then return end
    t:eq(f.strip:GetText(), PC.HINT, "the strip starts with its hint")
    local d = PC._Dot(f, #f.dots + 1)
    d.at, d.price = time() - 3600, 147
    local okE = pcall(d:GetScript("OnEnter"), d)
    local text = f.strip:GetText() or ""
    t:ok(okE and text:find("not a sale") ~= nil, "pointing at a dot puts what it was in the strip: " .. text)
    t:ok(not GameTooltip:IsOwned(d), "no tooltip far away")
    pcall(d:GetScript("OnLeave"), d)
    t:eq(f.strip:GetText(), PC.HINT, "leaving it puts the hint back")
    d:Hide()
    if wasItem then PC.item = wasItem; pcall(PC.Fill, PC) end
    if not was then f:Hide() end
end)

-- (0.35.1011) "I'm not convinced you're really doing these pricing experiments: can I have a window that shows
-- the pricing experiments and the data we're collecting? ... behind a developer setting."
ns:Register("test", "price experiments: the answer says what Flow learns by itself and when the sale notice was never heard", function(t)
    local PX, P, PL = ns.priceExperiments, ns.posting, ns.postLog
    local a = table.concat(PX.Answer({ exps = 0, posts = 78, heard = 0 }), " ")
    t:ok(a:find("None has been started") ~= nil, "no experiment: says so")
    t:ok(a:find("Flow learns by itself", 1, true) ~= nil, "says Flow tries prices itself (26.52.69)")
    t:ok(a:find("Never heard") ~= nil and a:find("0 time%(s%) in 78") ~= nil, "a sale notice never heard is called out: " .. a)
    local b = table.concat(PX.Answer({ exps = 4, active = 1, expPosts = 9, posts = 10, heard = 3 }), " ")
    t:ok(b:find("4 experiment") ~= nil and b:find("Never heard") == nil, "with experiments and notices heard")
    t:eq(PX.Source({ yours = true }):sub(1, 10), "your price", "your price is named")
    t:eq(PX.Source({ held = true, yours = true }), "an experiment's planned price", "an experiment's price wins")
    t:eq(P.HowOf({ yours = true }), "yours", "a post's price source: yours")
    t:eq(P.HowOf({}), "flow", "a post's price source: Flow's")
    local lines = table.concat(PX.ItemLines({ name = "Kingsblood", count = 5, each = 169, yours = true, flowEach = 343, seen = 347, seenAt = 0 },
        { mn = 348, p10 = 350, p25 = 365, p50 = 380, u = 2145, t = 0 }, nil, 120, function(c) return c .. "c" end), " | ")
    t:ok(lines:find("Flow's own price 343c") ~= nil and lines:find("51%% under the cheapest") ~= nil, "Kingsblood at 1.69s against 3.48s: " .. lines)
    local texts = PL.Texts(1, "A buyer has been found for your auction of Kingsblood.", nil, true)
    t:eq(#texts, 1, "only an event's strings are read as sale lines")
end)

ns:Register("test", "click: /flow priceexp opens Flow Price Experiments only in developer mode", function(t)
    if InCombatLockdown() then return end
    local PX = ns.priceExperiments
    local f0 = PX._Frame()
    local was = f0 and f0:IsShown()
    swap(ns, "Dev", function() return false end, function()
        if PX._Frame() then PX._Frame():Hide() end
        local shown = PX:Open()
        t:ok(not shown and not (PX._Frame() and PX._Frame():IsShown()), "not in developer mode: it stays shut")
    end)
    swap(ns, "Dev", function() return true end, function()
        local ok, err = pcall(ns.commands.priceexp, "")
        local f = PX._Frame()
        t:ok(ok and f and f:IsShown(), "in developer mode /flow priceexp opens it" .. (ok and "" or (": " .. tostring(err))))
        t:ok(f and (f.text:GetText() or ""):find("Are pricing experiments running") ~= nil, "it starts with the answer")
        pcall(ns.commands.priceexp, "")
        t:ok(not f:IsShown(), "again: it closes")
    end)
    if was then PX:Open() end
end)

-- (0.35.1015) "Almost all my green items that are BoE are just getting vendored, and sometimes they sell for 2 or
-- 3 times the price on the auction house; why aren't we trying to sell those?"
ns:Register("test", "auction sell: bind-on-equip greens worth listing are kept for the auction house with their own mark", function(t)
    local D = ns.disposition
    -- A green with a 25s vendor price: the old rule wanted about 2.4x (60.5s); listing now pays from about 1.8x.
    t:ok(D.BoeWorth(5000, 2500, 0.05), "at 2x the vendor's price: listed")
    t:ok(not D.WorthAuction(5000, 2500, 0.05), "(the old rule sent that one to a vendor)")
    t:ok(D.BoeWorth(7500, 2500, 0.05), "at 3x: listed")
    t:ok(not D.BoeWorth(3000, 2500, 0.05), "at 1.2x: a vendor (the cut and deposit eat it)")
    t:ok(not D.BoeWorth(nil, 2500, 0.05), "no price seen: not listed by this rule")
    t:ok(not D.BoeWorth(200, 100, 0.05), "cheap things need a silver more than the vendor (2s against 1s: 70c more after the cut and deposit)")
    t:near(D.BoeNeed(2500, 0.05), (3750 + 500) / 0.95, 0.01, "the least listing worth it")
    local rule = ns:Get("disposition", "boeList")
    t:ok(rule and rule.check, "the rule is registered")
    if not (rule and rule.check) then return end
    local item = { gear = {}, bound = false, quality = 2, sellPrice = 2500, link = "|cff1eff00|Hitem:999992::::::::|h[Test Mitts]|h|r" }
    local v
    local api = ns.api
    local keepSkill, keepQuote = api.Skill, D.AuctionQuote
    api.Skill = function() return nil end
    D.AuctionQuote = function() return 5500, time() - 3600, true end
    local ok, err = pcall(function() v = rule.check(item) end)
    t:ok(ok, "the rule runs" .. (ok and "" or (": " .. tostring(err))))
    t:ok(v and v.action == "ah" and v.boe == true, "a green BoE at 2.2x: for the auction house, marked BoE")
    t:ok(v and v.reason:find("^list it") ~= nil and v.reason:find("bind on equip") ~= nil, "its reason says list it: " .. tostring(v and v.reason))
    local bound = { gear = {}, bound = true, quality = 2, sellPrice = 2500, link = item.link }
    t:eq(rule.check(bound), nil, "a soulbound one: not this rule")
    api.Skill = function(name) return name == "Enchanting" and 50 or nil end
    t:eq(rule.check(item), nil, "an enchanter: disenchanting comes first")
    api.Skill, D.AuctionQuote = keepSkill, keepQuote
    local mark = ns:Get("bagMark", "boe")
    t:ok(mark and mark.wants({ v = { action = "ah", boe = true } }) and not mark.wants({ v = { action = "ah" } }), "the BoE mark shows only on these")
    local picked = ns.bagIcons.PickMarks(ns.bagIcons.MarkList(), { v = { action = "ah", boe = true } })
    t:eq(picked.kind, "boe", "the BoE mark sits top right, as what it is (0.35.1028)")
    t:ok(picked.action == "ah" or picked.action == "ahLetters", "top left: the auction house, what Flow does")
end)

-- (0.35.1027) "What if we did a stack of 20 at different price intervals so we could learn? I don't want to edit
-- the price 8 times ... Can the experiments have some kind of stepping concept built in?"
ns:Register("test", "price ladder: rungs step from under the cheapest to well above, and what sold becomes the price", function(t)
    local LD = ns.priceLadder
    local r = LD.Rungs(100, 8, 0.9, 1.6)
    t:eq(#r, 8, "8 rungs")
    t:eq(r[1], 90, "the first under the cheapest")
    t:eq(r[8], 160, "the last at 160%")
    for i = 2, #r do t:ok(r[i] > r[i - 1], "rising, none the same: " .. r[i]) end
    t:eq(#LD.Rungs(3, 5, 0.9, 1.0), 5, "cheap things still get distinct prices")
    local d = LD.Defaults(300, 20)
    t:ok(d.size == 20 and d.n == 8, "300 held, stacks of 20: 8 rungs of 20")
    t:ok(LD.Defaults(50, 20).n == 2, "50 held: 2 rungs")
    t:eq(LD.Defaults(5, 20).size, 5, "fewer than a stack: one rung of what you hold")
    local o = LD.FromBoxes({ n = "6", size = "", lo = "80", hi = "200" }, d)
    t:ok(o.n == 6 and o.size == 20 and o.lo == 0.8 and o.hi == 2, "the window's boxes; empty keeps Flow's")
    -- A ladder through the ledger: posts, two sales, the rest back unsold.
    local l = LD.Make("Peacebloom", 100, { n = 4, size = 20, lo = 0.9, hi = 1.5 }, 1000, 12)
    local ps = {}
    for i, rg in ipairs(l.rungs) do ps[i] = rg.p end
    for i = 1, 4 do t:ok(LD.Apply(l, { kind = "post", id = 2447, each = ps[i], qty = 20, t = 1000 + i }) ~= nil, "rung " .. i .. " posted") end
    t:eq(LD.Apply(l, { kind = "post", id = 2447, each = 5, qty = 20, t = 1100 }), nil, "a post at another price isn't a rung")
    t:ok(LD.Apply(l, { kind = "sale", name = "Peacebloom", qty = 20, bid = ps[1] * 20, t = 5000 }) ~= nil, "the cheapest sold")
    t:ok(LD.Apply(l, { kind = "sale", name = "Peacebloom", qty = 20, bid = ps[3] * 20, t = 6000 }) ~= nil, "the third sold")
    t:eq(LD.Learned(l), nil, "nothing learned while rungs are out")
    LD.Apply(l, { kind = "expired", name = "Peacebloom", qty = 20, t = 50000 })
    LD.Apply(l, { kind = "expired", name = "Peacebloom", qty = 20, t = 50001 })
    t:ok(LD.Settled(l), "all back: settled")
    t:eq(LD.Learned(l), ps[3], "the highest that sold is the learned price")
    local text = LD.LearnedText(l, function(c) return c .. "c" end)
    t:ok(text:find("^Learned: sells at up to " .. ps[3] .. "c within 12 h %(4 rungs") ~= nil, "worded: " .. text)
    t:ok(LD.RungLine(1, l.rungs[1], 20, function(c) return c .. "c" end):find("letter read") ~= nil, "a rung's time says it's the letter's")
end)

ns:Register("test", "click: a Sell row's Ladder button opens Flow Price Ladder and Start makes the row post rung 1", function(t)
    if InCombatLockdown() then return end
    local H, P, LD = ns.auctionHub, ns.posting, ns.priceLadder
    local putBack = H.Keep and H.Keep() or function() end
    pcall(H.Show, H, "sell")
    local pf = P._Frame()
    if not (pf and pf.rows[1].ladder) then t:ok(false, "the Sell row has a Ladder button") putBack() return end
    local r, id = pf.rows[1], 999993
    local keep = r.row
    local was = LD._store()[id]
    r.row = { id = id, name = "Test Bloom", count = 200, have = 200, each = 99, seen = 100 }
    local ok, err = pcall(r.ladder:GetScript("OnClick"), r.ladder, "LeftButton")
    local f = LD._Frame()
    t:ok(ok and f and f:IsShown(), "Flow Price Ladder opens" .. (ok and "" or (": " .. tostring(err))))
    if f then
        t:eq(f.boxes.n:GetText(), "8", "8 stacks offered for 200")
        t:ok((f.text:GetText() or ""):find("20 at") ~= nil, "it lays out the rungs")
        local okS = pcall(f.start:GetScript("OnClick"), f.start, "LeftButton")
        local rung, i = LD.NextRung(id)
        t:ok(okS and rung and i == 1 and rung.p == 90, "Start: the row posts rung 1 at 90% of the cheapest next")
        t:ok(not f:IsShown(), "the window closes")
    end
    LD._store()[id] = was
    r.row = keep
    pcall(P.Fill, P)
    putBack()
end)

-- (0.35.1038) Your own auctions as the house lists them: whether a post is still up, and when it sold, to within
-- two reads (the sale notice is never heard and a letter's time is the mailbox's).
ns:Register("test", "owned auctions: the house's list marks posts and ladder rungs still up or sold", function(t)
    local OW = ns.ownedAuctions
    local e = OW.Read({ itemKey = { itemID = 3356 }, quantity = 5, buyoutAmount = 169, status = 0, timeLeftSeconds = 3600 })
    t:ok(e and e.id == 3356 and e.q == 5 and e.price == 169 and e.status == "up", "an entry read: Kingsblood x5 at 1.69s, up")
    t:eq(OW.Read({ itemLink = "|Hitem:2447::|h", quantity = 20, buyoutAmount = 2000, status = 1 }).status, "sold", "status 1 is sold")
    t:eq(OW.Read({ quantity = 1 }), nil, "no item: nothing")
    t:ok(OW.Matches({ id = 1, price = 169, q = 5 }, 1, 169, 5), "a price each matches")
    t:ok(OW.Matches({ id = 1, price = 845, q = 5 }, 1, 169, 5), "a whole auction's price matches too")
    t:ok(not OW.Matches({ id = 1, price = 300, q = 5 }, 1, 169, 5), "another price doesn't")
    local post = { t = 1000, each = 169, qty = 5 }
    t:eq(OW.Mark(post, 3356, { { id = 3356, price = 169, q = 5, status = "up" } }, 1000 + 3600 * 9), "up", "still up at the first read")
    t:eq(OW.Mark(post, 3356, { { id = 3356, price = 169, q = 5, status = "sold" } }, 1000 + 3600 * 12), "sold", "sold at the next")
    t:eq(post.soldSeen, 1000 + 3600 * 12, "the read it was first seen sold")
    t:ok(OW.Words(post):find("seen sold on the house 12.0 h after posting %(still up 9.0 h after%)") ~= nil, "worded: " .. OW.Words(post))
    t:eq(OW.Mark({ t = 1000, p = 90, q = 20 }, 2447, { { id = 3356, price = 90, q = 20, status = "sold" } }, 2000), nil, "another item: nothing")
    local rung = { t = 1000, p = 90, q = 20 }
    OW.Mark(rung, 2447, { { id = 2447, price = 90, q = 20, status = "sold" } }, 1000 + 1800)
    t:ok(ns.priceLadder.RungLine(1, rung, 20, function(c) return c .. "c" end):find("seen sold on the house 0.5 h") ~= nil, "a rung says it too")
    local up, sold = OW.Counts({ { status = "up" }, { status = "sold" }, { status = "up" } })
    t:ok(up == 2 and sold == 1, "counts")
end)

ns:Register("test", "price ladder: a rung seen sold on the house counts before its letter is read", function(t)
    local LD = ns.priceLadder
    local l = LD.Make("Mageroyal", 100, { n = 2, size = 20, lo = 1, hi = 1.5 }, 1000, 12)
    l.rungs[1].t, l.rungs[2].t = 1001, 1002
    l.rungs[1].soldSeen = 5000
    t:ok(not LD.Settled(l), "one still up: not settled")
    l.rungs[2].out = "expired"
    t:ok(LD.Settled(l), "seen sold and back unsold: settled")
    t:eq(LD.Learned(l), l.rungs[1].p, "the rung seen sold is what it learned")
end)
