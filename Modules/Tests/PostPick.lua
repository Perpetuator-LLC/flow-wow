-- Self-tests for posting what you pick (Modules/Items/PostPick.lua, 26.53.24), for what lies in the profession pouch,
-- and for the coins on the tooltip's vendor line. Same harness as Modules/Tests.lua.
--
-- "We should allow a user to just pick something from their bag and say, I want to post this, even though we don't
-- really think at the time that the user would want to do it."
--
-- The bags, the prices and the auction house are the test's own, through Flow's functions, never the game's.

local _, ns = ...
local K, D, P, H, AH = ns.postPick, ns.disposition, ns.posting, ns.auctionHub, ns.auction
local SILK, SEED, RING = 990411, 990412, 990413

local function linkOf(id, name) return string.format("|cffffffff|Hitem:%d::::::::20:::::|h[%s]|h|r", id, name) end
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

-- Bags of the test's own. w.things: { { id, name, bag, slot, n, vendor, ah, class, bound, keep (why Flow keeps it) } }; w.held: what
-- the cursor holds ({ bag, slot }); w.takes: the game's word on auctioning; w.asked: prices looked up; w.said: the lines.
local function shop(things, fn)
    local w = { things = things, asked = {}, said = {}, sent = {}, free = true, now = 1000 }
    local PS = ns.postSent
    local function at(bag, slot) for _, x in ipairs(w.things) do if x.bag == bag and x.slot == slot then return x end end end
    local function of(link) local id = tonumber(tostring(link):match("item:(%d+)")) for _, x in ipairs(w.things) do if x.id == id then return x end end end
    for _, x in ipairs(things) do x.link = linkOf(x.id, x.name) end
    local ah = {}
    for k, v in pairs(ns.db.ah) do ah[k] = v end
    ah.yours, ah.posts, ah.duration, ah.copper = {}, {}, 2, true
    local putBack = H.Keep()
    -- (Flow's own rule for each: kept for its reason, else a vendor's.)
    local rules = { { key = "postPick", r = ns:Get("disposition", "postPick") } }
    local function decide(_, bag, slot)
        local x = at(bag, slot)
        local item = { id = x.id, name = x.name, link = x.link, bag = bag, slot = slot, sellPrice = x.vendor, classID = x.class or 7, quality = 1, bound = x.bound }
        local v = rules[1].r.check(item)
        if v then v.rule = "postPick"
        else v = x.keep and { action = "keep", reason = x.keep, rule = "neverSell" } or { action = "sell", reason = "nothing you need", rule = "unusedMaterial" } end
        v.item = item
        return v
    end
    local ok, err = pcall(swaps, {
        { ns.db, "ah", ah },
        { D, "PouchBag", function() return 5 end },
        { D, "EachBagItem", function(_, each, pouch) for _, x in ipairs(w.things) do if x.bag ~= 5 or pouch then each(x.bag, x.slot, x.link) end end end },
        { D, "IsBound", function(_, bag, slot) local x = at(bag, slot) return x and x.bound or false end },
        { D, "Decide", decide }, { D, "Redecide", decide },
        { D, "AuctionQuote", function(_, link) local x = of(link) return x and x.ah, x and x.ah and time() - 60, true end },
        { D, "Warmed", function() return true end },
        { K, "LinkAt", function(bag, slot) local x = at(bag, slot) return x and x.link end },
        { K, "GameTakes", function() return w.takes end },
        { K, "Held", function() if w.held then return "item", w.held[1], w.held[2] end end },
        { K, "LetGo", function() w.held = nil end },
        { P, "AtHouse", function() return not w.away end },
        { P, "Hold", function(row) return nil, row, time() end },
        { P, "Live", function() return "ok" end },
        { P, "Send", function(row) w.sent[#w.sent + 1] = { id = row.id, n = row.count, each = row.each } return true, { commodity = true, deposit = 1 } end },
        { P, "Cut", function() return 0.05 end },
        { P, "GaveUp", function() return false end },
        { AH, "Price", function(_, id) for _, x in ipairs(w.things) do if x.id == id then return x.ah, x.ah and time() end end end },
        { AH, "CanLook", function() return true end },
        { AH, "LookNow", function(id) w.asked[#w.asked + 1] = id return true end },
        { ns.priceLearn, "Ask", function() return nil end },
        { ns.priceLadder, "NextRung", function() return nil end }, { ns.priceLadder, "LearnedPrice", function() return nil end },
        { ns.experiments, "Held", function() return nil end }, { ns.experiments, "NotePost", function() end },
        { ns.ledger, "Holding", function() return nil end }, { ns.ledger, "Posted", function() w.taught = (w.taught or 0) + 1 end },
        { ns.routeKeep, "PostKeeps", function() return w.route end },
        { ns.trader, "deals", {} }, { ns.trader, "Needs", function() return {} end },
        { PS, "sent", {} }, { PS, "done", {} }, { PS, "seen", {} }, { PS, "Now", function() return w.now end }, { PS, "After", function() end },
        { PS, "SlotFree", function() return w.free end }, { PS, "Info", function() return nil end },
        { PS, "Bags", function(id) for _, x in ipairs(w.things) do if x.id == id then return x.n end end return 0 end },
    }, function()
        -- (D:Inventory asks the game for each stack: the test's own.)
        swaps({ { D, "Inventory", function()
            local slots, used = {}, 0
            for _, x in ipairs(w.things) do
                local v = decide(D, x.bag, x.slot)
                if x.bag ~= 5 or D.LETS_GO[v.action] then
                    slots[#slots + 1] = { id = x.id, name = x.name, count = x.n, action = v.action, reason = v.reason, rule = v.rule, sell = x.vendor,
                        quality = 1, bound = x.bound, ah = x.ah, ahAt = x.ah and time() - 60, link = x.link, check = v.check, listed = v.listed, pouch = x.bag == 5 or nil }
                    if x.bag ~= 5 then used = used + 1 end
                end
            end
            return D.InventoryRows(slots), used, 16
        end } }, function() fn(w) end)
    end)
    putBack()
    if not ok then error(err, 0) end
end
local function silk(more)
    local x = { id = SILK, name = "Test Silk", bag = 1, slot = 3, n = 53, vendor = 150, ah = 197, keep = "you bought it back before" }
    for k, v in pairs(more or {}) do x[k] = v end
    return x
end
local function firstRow() return P._Frame().rows[1] end
local function said() return P._Frame().status:GetText() or "" end
-- What dragging it from the bags onto Flow Auctions does: the window's own scripts.
local function drop(w, bag, slot)
    w.held = { bag, slot }
    K.CursorChanged()
    local over = K.Over(H._Frame())
    local shown = over:IsShown()
    over:GetScript("OnReceiveDrag")(over)
    return shown, over
end

ns:Register("test", "click: something dragged from your bags onto Flow Auctions is the Sell page's first row", function(t)
    shop({ silk(), { id = RING, name = "Test Dust", bag = 0, slot = 1, n = 5, vendor = 10, ah = 900 } }, function(w)
        H:Show("sum")
        t:eq(#P.List(), 0, "nothing Flow would post")
        local shown, over = drop(w, 1, 3)
        t:ok(shown, "while you hold it the window says to drop it there")
        t:ok(not over:IsShown() and w.held == nil, "dropped: the item back in its slot, the words gone")
        t:eq(H.view, "sell", "from the Summary, the Sell page comes up")
        local r = firstRow()
        t:ok(r:IsShown() and r.row and r.row.id == SILK, "its row is the first")
        t:eq(r.row.count, 53, "all you carry")
        t:ok(r.row.each > 0 and r.row.each <= 197, "at Flow's price: " .. tostring(r.row.each))
        t:eq(w.asked[1], SILK, "looked up now")
        t:ok((r.text:GetText() or ""):find("Flow would keep it: you bought it back before", 1, true) ~= nil, "what Flow thinks: " .. tostring(r.text:GetText()))
        t:ok(said():find("on your list", 1, true) ~= nil, said())
        -- Another one after it goes on top.
        drop(w, 0, 1)
        t:eq(firstRow().row.id, RING, "the last one you picked is on top")
        t:eq(H.NextToPost(P.List()).id, RING, "and the first that Post next and the Flow key post")
        -- A price you type stays with the pick.
        P.SetYours(SILK, 20, 250)
        t:eq(ns.db.ah.yours[SILK], nil, "nothing typed is kept beyond it")
        t:eq(P.Yours(SILK).each, 250, "your price on its row")
        t:runs("the row's tooltip", P.HoverRow, firstRow())
        P.LeaveRow(firstRow())
    end)
end)

ns:Register("test", "click: a right-click in your bags with Flow Auctions open puts it on the Sell page", function(t)
    shop({ silk({ keep = false, ah = 140 }) }, function(w)
        -- (A window of the test's own, told what to sell as the game tells its own.)
        local calls = 0
        local game = { SetPostItem = function() calls = calls + 1 end }
        local loc = { GetBagAndSlot = function() return 1, 3 end }
        swaps({ { K, "followed", nil } }, function()
            t:ok(K.Follow(game), "Flow follows the window")
            t:ok(not K.Follow(game), "once")
        end)
        H:Hide()
        game:SetPostItem(loc)
        t:ok(not H.IsOpen() and not K.Of(SILK), "Flow Auctions shut: the click is the game's alone")
        H:Show("market")
        game:SetPostItem(loc)
        t:eq(calls, 2, "the game's own part always runs")
        t:ok(K.Of(SILK) ~= nil and H.view == "sell", "open: on the Sell page")
        t:eq(firstRow().row.id, SILK, "the first row")
        t:ok((firstRow().text:GetText() or ""):find("vendor", 1, true) ~= nil, "a price that isn't worth it says so: " .. tostring(firstRow().text:GetText()))
        t:eq(w.held, nil, "nothing on the cursor")
    end)
end)

ns:Register("test", "click: a right-click on a row you picked takes it off, and Flow's rules decide again", function(t)
    shop({ silk() }, function(w)
        H:Show("sell")
        drop(w, 1, 3)
        local v = D:Decide(1, 3)
        t:ok(v.action == "ah" and v.listed and v.rule == "postPick", "while it's on the list: the auction house's, no vendor's and no bank's")
        local r = firstRow()
        r:GetScript("OnMouseUp")(r, "RightButton")
        t:eq(K.Of(SILK), nil, "off")
        t:eq(#P.List(), 0, "no row")
        t:eq(D:Decide(1, 3).action, "keep", "kept, as before")
        t:ok(said():find("off the list", 1, true) ~= nil, said())
        drop(w, 1, 3)
        K.EndAll()
        t:eq(D:Decide(1, 3).action, "keep", "leaving the auction house ends it too")
    end)
end)

ns:Register("test", "click: posting what you picked asks nothing of Flow's rules, teaches its prices, and ends the pick", function(t)
    shop({ silk() }, function(w)
        w.route = "Test Bandage, 2 more"
        H:Show("sell")
        drop(w, 1, 3)
        local r = firstRow()
        r.one:GetScript("OnClick")(r.one)
        t:eq(w.sent[1] and w.sent[1].n, 1, "Post 1 sends one, though the route keeps it")
        w.things[1].n = 52
        ns.postSent.Created(77001)
        t:eq(w.taught, 1, "in the ledger, as any post")
        t:eq(K.Of(SILK) and K.Of(SILK).n, 52, "the rest stays on the list")
        P:Fill()
        r = firstRow()
        t:eq(r.row and r.row.count, 52, "and on its row")
        r.post:GetScript("OnClick")(r.post)
        t:eq(w.sent[2] and w.sent[2].n, 52, "Post sends them")
        w.things[1].n = 0
        ns.postSent.Created(77002)
        t:eq(K.Of(SILK), nil, "all up: the pick is done")
        t:eq(D:Decide(1, 3).action, "keep", "a new one is Flow's to judge: kept")
        -- Without the pick the route holds it.
        local ok, why = P:Post({ id = SILK, name = "Test Silk", count = 1, each = 190, vendor = 150 })
        t:ok(not ok and tostring(why):find("the route keeps it", 1, true) ~= nil, "not picked: held for the route: " .. tostring(why))
        -- Your own number: the rest isn't what you asked for.
        w.things[1].n = 53
        drop(w, 1, 3)
        P.SetYours(SILK, 20, nil)
        P:Fill()
        r = firstRow()
        r.post:GetScript("OnClick")(r.post)
        w.things[1].n = 33
        ns.postSent.Created(77003)
        t:ok(w.sent[3] and w.sent[3].n == 20 and not K.Of(SILK), "20 typed, 20 posted: done, the other 33 stay yours")
    end)
end)

ns:Register("test", "post pick: what the game won't auction says so instead of making a row", function(t)
    t:ok(K.CantWhy(true, nil, 7):find("soulbound", 1, true) ~= nil, "soulbound")
    t:ok(K.CantWhy(false, false, 12):find("quest item", 1, true) ~= nil, "a quest item")
    t:ok(K.CantWhy(false, false, 7) ~= nil, "anything else it refuses")
    t:eq(K.CantWhy(false, true, 7), nil, "fine")
    t:eq(K.CantWhy(false, nil, 7), nil, "the game doesn't say: the post itself asks")
    shop({ silk({ bound = true }) }, function(w)
        H:Show("sell")
        drop(w, 1, 3)
        t:eq(K.Of(SILK), nil, "no pick")
        t:ok(said():find("Test Silk: it's soulbound", 1, true) ~= nil, said())
        w.things[1].bound, w.takes = false, false
        drop(w, 1, 3)
        t:ok(not K.Of(SILK) and #P.List() == 0, "no row either way")
        w.takes = nil
        drop(w, 7, 1)
        t:ok(said():find("isn't in your bags", 1, true) ~= nil, "from the bank: " .. said())
        w.away = true
        t:ok(not K.Pick(1, 3), "nor away from an auction house")
    end)
end)

ns:Register("test", "post pick: one nobody lists waits for your price, and never blocks Post next", function(t)
    local x = silk({ ah = false })
    x.ah = nil
    shop({ x, { id = RING, name = "Test Dust", bag = 0, slot = 1, n = 1, vendor = 10, ah = 900 } }, function(w)
        H:Show("sell")
        drop(w, 0, 1)
        drop(w, 1, 3)
        local r = firstRow()
        t:ok(r.row and r.row.id == SILK and r.row.noPrice, "on the list with no price")
        t:ok((r.text:GetText() or ""):find(K.NO_PRICE, 1, true) ~= nil and not r.post:IsEnabled(), "says what it waits for: " .. tostring(r.text:GetText()))
        t:eq(H.NextToPost(P.List()).id, RING, "Post next goes on to the one with a price")
        t:ok(not P:Post(r.row), "no post at nothing")
        P.SetYours(SILK, nil, 300)
        P:Fill()
        r = firstRow()
        t:ok(r.row.each == 300 and not r.row.noPrice and r.post:IsEnabled(), "your price: it can go")
    end)
end)

ns:Register("test", "post pick: a few words of what Flow thinks, and the page's hint only when the line is free", function(t)
    local coin = function(c) return c .. "c" end
    local mine = ns:Get("disposition", "postPick").order
    for key, r in ns:Each("disposition") do
        if key ~= "postPick" and (r.order or 100) <= mine then t:ok(false, "the rule " .. key .. " comes before your pick") end
    end
    t:eq(K.WasWords({ action = "keep", reason = "for First Aid" }), "Flow would keep it: for First Aid", "kept, and why")
    t:eq(K.WasWords({ action = "sell", reason = "x" }), nil, "a vendor's: the price says it")
    t:eq(K.VendorWords(150, 120, false, coin), "a vendor pays more: 150c", "less than a vendor")
    t:eq(K.VendorWords(150, 155, false, coin), "hardly more than a vendor's 150c", "hardly more")
    t:eq(K.VendorWords(150, 300, true, coin), nil, "worth it")
    t:ok(P.ShortNote(0, 0, 0, 0, "", 0, K.HINT):find(K.HINT, 1, true) ~= nil, "said on an empty page")
    t:ok(not P.ShortNote(3, 0, 2, 0, "", 0, K.HINT):find(K.HINT, 1, true), "not when there's more to say")
    local a, b, c = { link = "a", bound = true }, { link = "b" }, { link = "c" }
    t:ok(P.SlotToPost({ a, b, c }, "c") == c and P.SlotToPost({ a, b, c }) == b and P.SlotToPost({ a }) == a, "posted from the one you picked, never a soulbound one first")
end)

ns:Register("test", "bags: what Flow lets go from the profession pouch is sold and posted, and fills no bag slot", function(t)
    local seed = { id = SEED, name = "Test Seed", bag = 5, slot = 1, n = 4, vendor = 50, ah = 247 }
    local kept = { id = RING, name = "Test Ashwood", bag = 5, slot = 2, n = 5, vendor = 50, keep = "a reagent for Rebirth" }
    for _, x in ipairs({ seed, kept }) do x.link = linkOf(x.id, x.name) end
    swaps({
        { D, "PouchBag", function() return 5 end },
        { D, "EachBagItem", function(_, fn, pouch) if pouch then fn(5, 1, seed.link) fn(5, 2, kept.link) end end },
        { D, "Decide", function(_, _, slot)
            local x = slot == 1 and seed or kept
            return { action = x.keep and "keep" or "sell", spare = 4, reason = "Rebirth now takes Ashwood Seed", item = { id = x.id, sellPrice = 50, quality = 1 } }
        end },
        { D, "AuctionQuote", function() return nil end },
        { ns.vendor, "StackAt", function() return 4 end },
    }, function()
        local rows, used = D:Inventory()
        t:ok(#rows == 1 and rows[1].id == SEED, "the outgrown seed is listed, the one you need isn't")
        t:ok(rows[1].stacks == 0 and used == 0, "and no bag slot counted")
        rows[1].action, rows[1].ah = "ah", 247
        t:eq((P.ToList(rows)), 0, "no trip to an auction house for the pouch alone")
        local _, proposed = ns.vendor:Candidates()
        t:ok(proposed[1] and proposed[1].id == SEED and proposed[1].bag == 5, "Flow Seller has it")
    end)
    local plain, all, seen = 0, 0, 0   -- (and the real bags)
    D:EachBagItem(function(bag) plain = plain + 1; if bag > 4 then seen = seen + 1 end end)
    D:EachBagItem(function() all = all + 1 end, true)
    t:ok(all >= plain and seen == 0, "the pouch only when it's asked for")
end)

ns:Register("test", "tooltips: what a vendor asks is in coins, as the auction price beside it", function(t)
    local IS = ns.itemSource
    local lines = {}
    local tt = { AddLine = function(_, text) lines[#lines + 1] = text end }
    swaps({ { IS, "On", function() return true end },
        { IS, "Info", function() return { price = 850, vendors = { { name = "Kaga" } }, droppers = {}, objectNames = {} } end } }, function()
        IS._addLine(tt, SILK)
    end)
    local text = table.concat(lines, "\n")
    t:ok(text:find("To buy from a vendor: 8|T" .. ns.COIN_ICONS[2], 1, true) ~= nil, text)
    t:ok(text:find("50|T" .. ns.COIN_ICONS[3], 1, true) ~= nil and not text:find("8.5s", 1, true), "silver and copper, no letters")
    local tip
    ns.bagIcons.PriceTip({ AddLine = function(_, l) tip = l end }, { price = D.PriceFacts(197, 150, 0.05, { at = time(), own = true }) })
    t:ok(tip and tip:find(ns.COIN_ICONS[2], 1, true) ~= nil, "Flow Seller's numbers under Ctrl too: " .. tostring(tip))
end)
