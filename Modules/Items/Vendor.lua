-- Vendor drawer: next to the merchant window.
--   [x] Sell all junk      every grey item, however many (on by default)
--   Also vendor (up to 12) gear and items with a lower Flow score than what
--                          you have for every role and gear set, not needed
--                          for a quest, not worth the auction house, not for
--                          disenchanting or crafting (see Disposition.lua).
--                          Each has its own Sell button.
--   Sell All               junk first, then up to 12 of the proposed items,
--                          so the proposed ones are the last sold and stay in
--                          the merchant's 12-slot buyback tab.
--   Sold this visit        each with "Buy back"; buying back teaches Flow to
--                          never sell that item again.
--   Lines under those      (26.53.106) what you sold by hand and Flow would have kept ("Just this once.", with "Always
--                          sell it"), and a choice you just made, with "Undo" (SellChoice.lua).
-- Buttons grey out when there's nothing left, and the drawer folds away when
-- there's nothing to sell or buy back, leaving the normal vendor window.

local _, ns = ...
local D = ns.disposition
local V = {}
ns.vendor = V

local BATCH = 12
local panel
local sold = {}         -- this visit: { { link, id, price } } (non-junk, can be bought back)
local junkSold = 0

local CC = C_Container
local function stackCount(bag, slot)
    if CC and CC.GetContainerItemInfo then
        local info = CC.GetContainerItemInfo(bag, slot)
        return info and info.stackCount or 1, info and info.isLocked
    end
    local _, count, locked = GetContainerItemInfo(bag, slot)
    return count or 1, locked
end
V.StackAt = stackCount   -- (the self-tests stand in for it)
local useItem = (CC and CC.UseContainerItem) or UseContainerItem

local function money(c)
    return ns.Money(math.floor(c))
end

-- (0.35.650) Bags nearly full: things meant for the auction house that fetch little there go to the vendor
-- too. "I just went there and I can only sell one thing ... I have over 60 things in my bag ... I need help
-- cleaning these bags." Pure: should this auction house item be vendored now? free: free bag slots;
-- vendor, ah: copper for the whole stack (ah nil: no price seen).
-- (0.35.751) "It sold Sharp Claw, Wool Cloth, Kingsblood, Heavy Hide, Wild Steelbloom, Medium Hide ...
-- I'm pretty sure we can get a lot more on the auction house." It did: a whole stack worth under 25s
-- there went to the vendor, so two Kingsblood (about 2.29s each there, 30c at a vendor) were sold for
-- 60c. Now only what the auction house barely pays more for, after its cut, or a stack worth less
-- than a listing is worth (2s) goes to the vendor; the rest waits for the auction house (or your bank).
-- (26.51.44) The cut is the one your sale letters show (D.Cut: 15% on 13 of 14 sales, 0.35.524), as the rest
-- of Flow reads it; it was fixed at 5% here, so the Seller thought the auction house paid more than it does.
-- cut: the auction house's share (nil: D.Cut).
V.TIGHT = 4            -- free slots or fewer
V.SMALL_AH = 200       -- copper a stack at the auction house: less is not worth listing
V.AH_TIMES = 1.25      -- or the auction house, after its cut, pays no more than this many times the vendor
local function cutOf(cut) return tonumber(cut) or (D.Cut and D.Cut()) or D.AH_CUT end
V.CutOf = cutOf
function V.TightSell(free, vendor, ah, cut)
    if not (free and free <= V.TIGHT) or not vendor or vendor <= 0 then return false end
    if not ah or ah <= 0 then return true end
    return ah <= V.SMALL_AH or ah * (1 - cutOf(cut)) <= vendor * V.AH_TIMES
end

-- (0.35.752) A button's text small and staying small: its own fonts set (normal white, yellow while
-- pointed at, grey when off), not only the text's (the button put its large fonts back on hover).
function V.SmallText(b)
    if not b then return end
    if b.SetNormalFontObject then b:SetNormalFontObject("GameFontHighlightSmall") end
    if b.SetHighlightFontObject then b:SetHighlightFontObject("GameFontNormalSmall") end
    if b.SetDisabledFontObject then b:SetDisabledFontObject("GameFontDisableSmall") end
    local fs = b.GetFontString and b:GetFontString()
    if fs then fs:SetFontObject("GameFontHighlightSmall") end
end

-- (0.35.752) Pure: the words for a "make room" item: its vendor price, the auction house's, and what
-- you'd give up. vendor, ah: copper for the stack (ah nil: no price seen).
function V.RoomLine(name, count, vendor, ah, cut)
    local head = string.format("%s%s: a vendor %s", tostring(name), (count or 1) > 1 and (" x" .. count) or "", money(vendor or 0))
    if not ah then return head .. ", no auction house price seen" end
    local lose = math.max(0, ah * (1 - cutOf(cut)) - (vendor or 0))
    return string.format("%s, the auction house about %s (you'd give up about %s)", head, money(ah), money(lose))
end
-- Pure: the "make room" list's totals. -> vendor, ah (only those with a price), given up.
function V.RoomTotals(room, cut)
    local vendor, ah, lose, keep = 0, 0, 0, 1 - cutOf(cut)
    for _, e in ipairs(room or {}) do
        vendor = vendor + (e.price or 0)
        if e.ah then ah = ah + e.ah; lose = lose + math.max(0, e.ah * keep - (e.price or 0)) end
    end
    return vendor, ah, lose
end

-- junk = all grey items; proposed = other items Flow would vendor (best value first); room (0.35.752):
-- auction house items that could go to the vendor to make room, offered, never sold by themselves.
-- "That needs to not happen again. That can cost a lot of money. If you're going to do something like
-- that, it needs to ask the user ... a button that says also sell crafting items to make room ... show
-- them ... here's what you're going to get from the vendor, here's what you'd get on the auction house."
function V:Candidates()
    local junk, proposed, ah, de, room = {}, {}, 0, 0, {}
    local free = ns.export and ns.export.BagsFree and ns.export.BagsFree() or nil
    local cut = cutOf()   -- (26.51.44: once, the cut your sale letters show)
    D:EachBagItem(function(bag, slot, link)
        local v = D:Decide(bag, slot, link)
        if not v then return end
        if v.action == "ah" and not v.listed and v.item.sellPrice > 0 and free and free <= V.TIGHT and bag ~= D.PouchBag() then   -- (26.52.76: listed is your choice, the auction house's; 26.53.24: the pouch makes no room)
            local count, locked = V.StackAt(bag, slot)
            count = v.spare or count   -- (26.51.44: only what's over what a quest or a profession keeps)
            local each = D.AuctionPrice and D:AuctionPrice(link) or nil
            if not locked and V.TightSell(free, v.item.sellPrice * count, each and each * count, cut) then
                room[#room + 1] = { bag = bag, slot = slot, link = link, id = v.item.id, count = count, split = v.spare,
                    name = link and link:match("%[(.-)%]") or tostring(v.item.id), price = v.item.sellPrice * count, ah = each and each * count or nil,
                    reason = "you chose to sell it to make room (the auction house pays more)" }
            end
        end
        if v.action == "ah" then ah = ah + 1 elseif v.action == "de" then de = de + 1 end
        if v.action == "sell" and v.item.sellPrice > 0 then
            local count, locked = V.StackAt(bag, slot)
            count = v.spare or count
            if not locked then
                local e = { bag = bag, slot = slot, link = link, id = v.item.id, split = v.spare, count = count,
                            price = v.item.sellPrice * count, reason = v.reason, facts = v.price,
                            diffs = v.item.gear and v.item.gear.canUse and v.item.gear.diffs or nil }
                if v.item.quality == 0 then junk[#junk + 1] = e else proposed[#proposed + 1] = e end
            end
        end
    end, true)   -- (26.53.24: the profession pouch's too)
    table.sort(proposed, function(a, b) return a.price > b.price end)
    table.sort(room, function(a, b) return (a.ah or 0) - a.price < (b.ah or 0) - b.price end)   -- (the least given up first)
    return junk, proposed, ah, de, room
end

local function buybackIndex(link)
    local id = tonumber(link:match("item:(%d+)"))
    for i = (GetNumBuybackItems and GetNumBuybackItems() or 0), 1, -1 do
        local l = GetBuybackItemLink and GetBuybackItemLink(i)
        if l and (l == link or tonumber(l:match("item:(%d+)")) == id) then return i end
    end
end

-- (26.53.5) What Flow Seller sold that a quest of yours asks for now is bought back first, for what the vendor paid: two
-- pages of the Green Hills were sold a minute before their quests were taken. Only what Flow sold itself (yours is
-- yours), only while a step still misses it.
-- Pure: tab: SalesLog.lua's SL.Tab(); sales: its list; missing(id) -> how many your quests still miss; money: copper
-- -> the entries of the tab to take, the last place first (taking one moves those after it)
function V.WantBack(tab, sales, missing, money)
    local mine, out, got = {}, {}, {}
    for _, s in ipairs(sales or {}) do if s.why and not s.back then mine[s.id] = (mine[s.id] or 0) + 1 end end
    for i = #(tab or {}), 1, -1 do
        local e = tab[i]
        if e.id and (mine[e.id] or 0) > 0 and (got[e.id] or 0) < missing(e.id) and (e.price or 0) <= money then
            money, mine[e.id], got[e.id] = money - (e.price or 0), mine[e.id] - 1, (got[e.id] or 0) + (e.n or 1)
            out[#out + 1] = e
        end
    end
    return out
end
-- How many of each thing your quests' steps still miss: { [item] = n }
function V.QuestMissing()
    local out, N, RD = {}, ns.nav, ns.rareDrops
    for _, g in ipairs(RD.With(N:Goals(), N.alongGoals)) do
        if g.item and not g.parts and not g.helping and type(g.key) == "string" and g.key:find("^%d+:") then
            out[g.item] = (out[g.item] or 0) + RD.Left(g)
        end
    end
    return out
end
V.BACK_PACE = 0.3   -- seconds between two: the tab moves up after each
V.TakeBack = function(i) BuybackItem(i) end   -- (tests stand in for this)
local takingBack = false
-- Takes them one at a time, then goes on. open(): the vendor is still there.
function V.BuyBack(list, open, done)
    local e = table.remove(list, 1)
    if not e or not open() then return done() end
    local i = buybackIndex(e.link)
    if i then
        takingBack = true
        local ok, err = pcall(V.TakeBack, i)
        takingBack = false
        if ok then
            if ns.salesLog then ns.salesLog.Back(e.id) end
            D:Invalidate()
            ns:Print(string.format("bought back %s for %s: a quest of yours asks for it now.", e.link, money(e.price or 0)))
        else ns:Log("sell", "buying back " .. tostring(e.link) .. ": " .. tostring(err)) end
    end
    C_Timer.After(V.BACK_PACE, function() V.BuyBack(list, open, done) end)
end

-- The vendor is open from MERCHANT_SHOW until MERCHANT_CLOSED. (Checking the
-- vendor window itself failed: it is shown just AFTER the event, so the
-- drawer never appeared.)
local merchantOpen = false
local function canSell() return merchantOpen end

-------------------------------------------------------------------------------
-- Selling, one item at a time (0.35.315). "When it sells all of my items, it
-- doesn't sell the junk first ... what it shows that I can get back, I
-- actually can't. If you look at the vendor, it's got some of the junk
-- items." Flow asked the game to sell everything in the same instant, junk
-- first, and the game didn't finish them in that order: some junk went last
-- and pushed your own items out of the vendor's 12-slot buyback tab. Now each
-- item is sold and Flow waits until it has left your bags before the next:
-- all the junk, then the rest, so your own items are the last 12 sold.
-------------------------------------------------------------------------------

V.WAIT = 1.5    -- seconds an item may take to leave your bags before Flow goes on without it
V.PACE = 0.05   -- seconds between looks
V.SPLIT_SETTLE = 0.6   -- (26.51.44) seconds a part split off a stack gets to settle before it's sold
-- Part of a stack into an empty bag slot (Flow Banker's, which the bank's take-out uses): -> ok, bag, slot.
function V.SplitOff(bag, slot, n)
    local B = ns.banker
    if not (B and B.SplitOut) then return false end
    return B.SplitOut(bag, slot, n)
end

-- Pure: what to sell, in order: every grey item first (when junkOn), then
-- up to `batch` of the others (best value first, as Candidates sorts them).
function V.SellOrder(junk, proposed, junkOn, batch)
    local out = {}
    if junkOn then
        for _, e in ipairs(junk or {}) do e.junk = true; out[#out + 1] = e end
    end
    proposed = proposed or {}
    for i = 1, math.min(batch or BATCH, #proposed) do out[#out + 1] = proposed[i] end
    return out
end

-- One step of a sale. q: { items, i = 1, sold = {} }; now: seconds;
-- linkAt(bag, slot): the link of what's there now; use(bag, slot): sells it.
-- -> "sold" (the item sent last has left your bags; it's added to q.sold),
-- "sent", "waiting", "gave up" (it didn't go within V.WAIT), "skipped" (it
-- had moved or gone already) or "done", and the item.
-- (26.51.44) "split" too: part of a stack was split off to be sold next. split(bag, slot, n): -> ok, bag, slot
-- of the part (nil: V.SplitOff).
-- (26.52.29) "kept" too: still(e) -> why, when the route's keep list, finished there and then, keeps it now
-- (V.StillKept): a sale is never made from a half-built or out-of-date list (Items/RouteKeep.lua RK.Settle).
function V.Step(q, now, linkAt, use, split, still)
    local e = q.waiting
    if e then
        if linkAt(e.bag, e.slot) ~= e.link then
            q.waiting = nil
            q.sold[#q.sold + 1] = e
            return "sold", e
        end
        if now - q.since < V.WAIT then return "waiting", e end
        q.waiting = nil
        q.failed = (q.failed or 0) + 1
        return "gave up", e
    end
    e = q.items[q.i]
    if not e then return "done" end
    q.i = q.i + 1
    -- (26.51.44) Part of a stack (e.split: what's over what a quest or a profession keeps): split off into an
    -- empty slot first, then sold from there once the game has set it down (V.SPLIT_SETTLE).
    if e.splitAt and now - e.splitAt < V.SPLIT_SETTLE then q.i = q.i - 1; return "waiting", e end
    if linkAt(e.bag, e.slot) ~= e.link then
        if e.splitAt and now - e.splitAt < V.WAIT then q.i = q.i - 1; return "waiting", e end
        return "skipped", e
    end
    if still then
        local why = still(e)
        if why then return "kept", e, why end
    end
    if e.split then
        local n = e.split
        e.split = nil
        local ok, toBag, toSlot = (split or V.SplitOff)(e.bag, e.slot, n)
        if not (ok and toBag and toSlot) then return "skipped", e end
        e.bag, e.slot, e.splitAt = toBag, toSlot, now
        q.i = q.i - 1
        return "split", e
    end
    use(e.bag, e.slot)
    q.waiting, q.since = e, now
    return "sent", e
end

-- Pure: how many are still to go in a sale.
function V.Left(q)
    if not q then return 0 end
    return math.max(0, #q.items - q.i + 1) + (q.waiting and 1 or 0)
end

-- (Flow's own, so the tests can stand in for them.)
function V.LinkAt(bag, slot)
    if CC and CC.GetContainerItemLink then return (CC.GetContainerItemLink(bag, slot)) end
    return GetContainerItemLink and GetContainerItemLink(bag, slot)
end
function V.UseItem(bag, slot) useItem(bag, slot) end
-- (26.52.29) Does the route keep it now, on a whole list? -> why, or nil. (The list is built a share a frame, and a
-- verdict meanwhile goes by the last one and the part built; a sale waits for it whole.)
function V.StillKept(e)
    local RK = ns.routeKeep
    if not (RK and RK.KeepsNow and e and e.id) then return nil end
    return RK.KeepsNow(e.id, e.bag, e.slot)
end

-- (26.52.15) Something that stayed in your bags at a vendor: logged, and noted (D.NoteRefused). Once it has stayed
-- put D.REFUSE_TRIES times it isn't offered to a vendor again (the auction house, or marked to drop). -> its record
function V.GaveUp(e)
    ns:Log("sell", "didn't leave your bags within " .. V.WAIT .. " s, went on: " .. tostring(e and e.link))
    local D = ns.disposition
    local id = e and (tonumber(e.id) or (type(e.link) == "string" and tonumber(e.link:match("item:(%d+)"))))
    if not (D and D.NoteRefused and id) then return nil end
    local name = type(e.link) == "string" and e.link:match("%[(.-)%]") or nil
    local r = D.NoteRefused(id, name)
    if r and r.n >= (D.REFUSE_TRIES or 2) then
        ns:Log("sell", string.format("a vendor won't take %s (stayed in your bags %d times): Flow stops offering it to vendors", tostring(name or id), r.n))
    end
    return r
end

-- (26.53.66) Is the route's keep list there to judge the next item by? Each thing sold changes your bags, and the list was
-- made again in one frame before the next went: 50 ms and more an item. Now it's made over frames and the sale waits for it,
-- V.JUDGE seconds an item at most (then as before: V.StillKept has it made there and then).
V.JUDGE = 2
function V.CanJudge(q, now)
    local RK = ns.routeKeep
    if q.waiting or not q.items[q.i] or not (RK and RK.Ready and ns.planJob.On()) then return true end
    if RK.Ready() then q.judge = nil return true end
    q.judge = q.judge or now
    if now - q.judge < V.JUDGE then return false end
    q.judge = nil
    return true
end
-- (26.53.66) fn() once every bag slot has its verdict (list: and the route's keep list is whole), a few ms a frame before
-- the rest of Flow's work: V.READY seconds at most. A vendor opened decided the whole bag in one frame, 160 ms of it.
-- Nothing is ever sold undecided: whoever comes after asks for each slot, and one with no verdict yet gets it there.
V.READY = 3
function V.WhenReady(fn, list)
    if not ns.planJob.On() then fn() return true end
    local since, visit = GetTime(), V.visit
    local function look()
        if not canSell() or visit ~= V.visit then return end   -- (the vendor closed: another one asks for itself)
        local RK = ns.routeKeep
        local ready = not list or not (RK and RK.Ready) or RK.Ready()
        ready = D.Warmed() and ready
        if ready or GetTime() - since >= V.READY then fn() return end
        D.Hurry()
        ns.turns.Next(look, { hand = true })
    end
    look()
    return false
end

local running            -- the sale under way, or nil
local finish             -- (below: says what went, tidies the bags)
local runner = CreateFrame("Frame")
runner:Hide()
local paceAcc = 0
ns.perf.SetOnUpdate(runner, function(self, dt)
    paceAcc = paceAcc + dt
    if paceAcc < V.PACE then return end
    paceAcc = 0
    local q = running
    if not q then self:Hide() return end
    if not canSell() then running = nil; self:Hide(); finish(q, true) return end
    if not V.CanJudge(q, GetTime()) then paceAcc = V.PACE return end   -- (looked at again the next frame)
    -- An item that's gone (or was already) doesn't cost a beat.
    for _ = 1, 4 do
        local what, e, why = V.Step(q, GetTime(), V.LinkAt, V.UseItem, nil, V.StillKept)
        if what == "sold" then
            if ns.disposition and ns.disposition.ClearRefused then ns.disposition.ClearRefused(e.id) end
            if ns.salesLog then ns.salesLog.Note(e) end   -- (26.52.119: the last 200, with why)
            if e.junk then junkSold = junkSold + 1
            else
                sold[#sold + 1] = { link = e.link, id = e.id, price = e.price, diffs = e.diffs }
                while #sold > BATCH do table.remove(sold, 1) end  -- older ones left the buyback tab
            end
        elseif what == "kept" then
            ns:Log("sell", "not sold, the route keeps it: " .. tostring(e and e.link) .. " (" .. tostring(why) .. ")")
        elseif what == "gave up" then
            V.GaveUp(e)
        end
        if what == "done" then running = nil; self:Hide(); finish(q) return end
        if what ~= "sold" and what ~= "skipped" and what ~= "kept" then break end
    end
end)

-- Sells a list in order (V.SellOrder), one at a time. done(count) runs when
-- it's over; say: print what was sold. false when a sale is already under way.
function V.Sell(list, done, say)
    if running or not canSell() then return false end
    if #list == 0 then
        if done then done(0) end
        return true
    end
    running = { items = list, i = 1, sold = {}, done = done, say = say }
    paceAcc = V.PACE
    runner:Show()
    return true
end
function V.Selling() return running ~= nil, V.Left(running) end

local function sellOne(e)
    if not canSell() then return end
    V.Sell({ e })
end

-------------------------------------------------------------------------------
-- Drawer UI
-------------------------------------------------------------------------------

-- (0.35.917) Pure: the sell log's line for one item sold, with the numbers it was decided on and the
-- price's age, so the diagnostics answer "the auction house had it for more":
--   "  sold Spiked Chain Shield of the Wolf: tradeable gear ...; vendor 25.2s, cheapest listing 28s: Flow
--   auctions it from about 61s (price: any suffix, seen 1 day ago)"
function V.SoldLine(e, now)
    local line = "  sold " .. tostring(e.link and e.link:match("%[(.-)%]") or e.id or "?") .. ": " .. tostring(e.reason or "no reason kept")
    local D = ns.disposition
    local seen = e.facts and D and D.PriceSeen and D.PriceSeen(e.facts, now)
    if seen then line = line .. " (price: " .. seen .. ")" end
    return line
end

local ROW_H = 22

local function makeRow(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(316, 20)
    r:EnableMouse(true)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT")
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.name:SetWidth(150)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.price = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.price:SetPoint("RIGHT", -74, 0)
    r.btn = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.btn:SetSize(68, 18)
    r.btn:SetPoint("RIGHT")
    -- (0.35.752) Small white text that stays small: "they start out as small white text, and then when I
    -- hover it goes to large yellow text, and it never goes back." Only the text's font was set, and the
    -- button put its own (large) fonts back on hover. Its own fonts are small now: white, yellow while
    -- pointed at, grey when it can't be pressed.
    V.SmallText(r.btn)
    r.btn:SetScript("OnClick", function() if r.act then r.act() end end)   -- (r.act: what it does for the item shown, V:Refresh)
    -- (26.52.68) Alt + click on the item or its button: its price chart, and nothing is sold or bought back.
    -- (26.53.76) A click on one it would sell: keep it (V.Keep; r.keep: V:Refresh).
    r:SetScript("OnMouseUp", function(self, button) if button == "LeftButton" and self.keep then V.Keep(self.keep) end end)
    ns.priceChart.AltClick(r, function() return r.link end)
    ns.priceChart.AltClick(r.btn, function() return r.link end)
    -- Gear: the same spec badge as in your bags (Gear/SpecBadge.lua).
    r.specs = ns:SpecBadge(r, 9)
    r.specs:SetPoint("LEFT", r, "LEFT", 176, 0)
    r:SetScript("OnEnter", function(self)
        if not self.link then return end
        ns.Tip(self, "ANCHOR_LEFT")
        GameTooltip:SetHyperlink(self.link)
        if self.reason then GameTooltip:AddLine("Flow: " .. self.reason, 1, 0.82, 0.25, true) end
        -- (0.35.917) The numbers it was decided on, with the price's age (Disposition.lua D.PriceWords).
        local D = ns.disposition
        local words = self.facts and D and D.PriceWords and D.PriceWords(self.facts, time(), ns.auction and ns.auction.Money or nil)
        if words then GameTooltip:AddLine(words, 0.75, 0.7, 0.55, true) end
        if self.keep then GameTooltip:AddLine("Click: keep it, Flow won't sell it. Overrides undoes it.", 0.6, 0.6, 0.6, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end
-- Your click on a thing Flow would sell: it's kept, by your choice (SellChoice.lua). Not while a sale is under way.
-- e: { id, link }; quiet: no chat line (the self-tests). -> true when it changed
function V.Keep(e, quiet)
    if running or not (e and e.id) then return false end
    local line = ns.sellChoice.Make(e.id, "keep", "a click in Flow Seller", e.link)
    if not line then return false end
    ns.sellChoice.Say(line, quiet)
    V:Refresh()
    return true
end
-- (26.53.106) A line of what you sold by hand, or of a choice just made, with its one button (SellChoice.lua).
local SAY_W, SAY_BTN = 276, 98
local function makeSay(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetWidth(380)
    r:EnableMouse(true)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetPoint("LEFT")
    r.text:SetWidth(SAY_W)
    r.text:SetJustifyH("LEFT")
    r.btn = ns.theme.PanelButton(r, "Always sell it", SAY_BTN, 18)
    r.btn:SetPoint("RIGHT")
    V.SmallText(r.btn)
    r.btn:SetScript("OnClick", function()
        if r.line and ns.sellChoice.Click(r.line) then V:Refresh() end
    end)
    local function tip() return r.line and ns.sellChoice.Tip(r.line) or {} end
    ns.TipOnHover(r, tip)
    ns.TipOnHover(r.btn, tip)
    return r
end
-- Draws them from y down. -> y under the last one
function V.DrawLines(f, y)
    local lines = ns.sellChoice.Now()
    if #lines > 0 then y = y - 6 end
    for i, r in ipairs(f.sayRows) do
        local line = lines[i]
        r.line = line
        if line then
            local words, button = ns.sellChoice.Words(line)
            r.text:SetText(words)
            r.btn:SetText(button)
            local h = math.max(20, (r.text:GetStringHeight() or 0) + 4)   -- (a long name takes two lines)
            r:SetHeight(h)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, y)
            y = y - h - 2
        end
        r:SetShown(line ~= nil)
    end
    return y
end
-- Is Flow Seller open to say something in? (Folded by itself, it opens for a line as for a sale; folded by you, it stays.)
function V.Says() return panel ~= nil and canSell() and ns.db.sell.enabled and V.visitCollapsed ~= true or false end

local function build()
    local f = CreateFrame("Frame", "FlowVendorPanel", UIParent)
    f:SetWidth(400)   -- (room in the header for Auto-sell and Auto-cleanup)
    f:SetFrameStrata("HIGH")
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    -- Flow's title bar (Theme.lua), the same as the Flow Tracker's and Flow
    -- Router's: a coin for the seller. It opens and closes the drawer. It stays
    -- on screen at every vendor, collapsed when there's nothing to sell, so you
    -- can see it's working ("0 items to sell") and open it to check.
    f.head = ns.theme:TitleBar(f, "Flow Seller", "Interface\\Icons\\INV_Misc_Coin_01", "Button")
    f.title = f.head.text
    f.head.pm = f.head:CreateTexture(nil, "ARTWORK")
    f.head.pm:SetSize(16, 16); f.head.pm:SetPoint("RIGHT", -8, 0)
    f.head.hl = f.head:CreateTexture(nil, "HIGHLIGHT"); f.head.hl:SetAllPoints(); f.head.hl:SetColorTexture(1, 1, 1, 0.06)
    f.head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.head:SetScript("OnClick", function(_, button)
        if button == "RightButton" then ns.settings:OpenFor("seller") return end   -- (26.53.210: its settings, as its cog)
        V.visitCollapsed = not f.collapsed; V:Refresh()
    end)
    -- Auto-sell on/off, right in the header (also in its menu).
    f.auto = CreateFrame("CheckButton", nil, f.head, "UICheckButtonTemplate")
    f.auto:SetSize(20, 20)
    f.auto:SetPoint("RIGHT", f.head.pm, "LEFT", -6, 0)
    f.auto.label = f.head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.auto.label:SetPoint("RIGHT", f.auto, "LEFT", 0, 0)
    f.auto.label:SetText("Auto-sell")
    f.auto:SetChecked(ns.db.sell.autoAll == true)
    f.auto:SetScript("OnClick", function(self)
        ns.db.sell.autoAll = self:GetChecked() and true or false
        ns:Print("auto-sell at vendors " .. (ns.db.sell.autoAll and "on" or "off") .. " (grey junk: " .. (ns.db.sell.autoJunk and "on" or "off") .. ")")
    end)
    f.auto:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Auto-sell", 1, 1, 1)
        GameTooltip:AddLine("When you open a vendor, sell what Flow marks to sell (up to 12, so you can buy any back). Grey junk has its own switch: right-click this title bar.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.auto:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Auto-cleanup on/off, beside it: the game's Clean Up Bags after auto-sell.
    f.clean = CreateFrame("CheckButton", nil, f.head, "UICheckButtonTemplate")
    f.clean:SetSize(20, 20)
    f.clean:SetPoint("RIGHT", f.auto.label, "LEFT", -8, 0)
    f.clean.label = f.head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.clean.label:SetPoint("RIGHT", f.clean, "LEFT", 0, 0)
    f.clean.label:SetText("Auto-cleanup")
    f.clean:SetChecked(ns.db.sell.autoCleanup ~= false)
    f.clean:SetScript("OnClick", function(self)
        ns.db.sell.autoCleanup = self:GetChecked() and true or false
        ns:Print("clean up bags after auto-sell " .. (ns.db.sell.autoCleanup and "on" or "off"))
    end)
    f.clean:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Auto-cleanup", 1, 1, 1)
        GameTooltip:AddLine(V.CanCleanup() and "After auto-sell sells something, Flow tidies your bags with the game's Clean Up Bags (the broom on your bags)."
            or "This client has no Clean Up Bags, so there's nothing for Flow to run.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.clean:SetScript("OnLeave", function() GameTooltip:Hide() end)

    f.junk = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.junk:SetSize(22, 22)
    f.junk:SetPoint("TOPLEFT", 8, -28)
    f.junkLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.junkLabel:SetPoint("LEFT", f.junk, "RIGHT", 2, 0)
    f.junk:SetScript("OnClick", function(self)
        ns.db.sell.junkAll = self:GetChecked() and true or false
        V:Refresh()
    end)
    f.junk:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Sells every grey item with Sell All, not just 12.", 1, 1, 1, true)
        GameTooltip:AddLine("Junk is sold first, so your proposed items are the ones that stay in the buyback tab.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.junk:SetScript("OnLeave", function() GameTooltip:Hide() end)

    f.propHeader = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.propHeader:SetJustifyH("LEFT")
    f.propHeader:SetWidth(320)
    f.soldHeader = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.soldHeader:SetJustifyH("LEFT")
    f.soldHeader:SetWidth(320)
    f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.footer:SetJustifyH("LEFT")
    f.footer:SetWidth(320)

    f.propRows, f.soldRows, f.sayRows = {}, {}, {}
    for i = 1, ns.sellChoice.MAX do f.sayRows[i] = makeSay(f) end
    for i = 1, BATCH do f.propRows[i] = makeRow(f); f.soldRows[i] = makeRow(f) end

    f.sellAll = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.sellAll:SetSize(190, 24)   -- (0.35.466: narrower, it was 230: room for Overrides beside it; 190 since 0.35.469)
    f.sellAll:SetPoint("BOTTOMLEFT", 10, 10)
    f.sellAll:SetScript("OnClick", function() V:SellAll() end)
    -- Overrides (0.35.466): "a button to open a dialog that shows all of the
    -- auto-ignored items, or items that Flow will no longer sell, and the user
    -- can control it there." That list is a page of Flow Banker's (B:ShowOverrides).
    f.overrides = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.overrides:SetSize(84, 24)
    f.overrides:SetPoint("LEFT", f.sellAll, "RIGHT", 6, 0)
    f.overrides:SetText("Overrides")
    f.overrides:SetScript("OnClick", function() if ns.banker and ns.banker.ShowOverrides then ns.banker:ShowOverrides() end end)
    f.overrides:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Overrides", 1, 0.82, 0)
        GameTooltip:AddLine("What you chose to sell or keep, and what you bought back from a vendor (Flow never sells that again). Click a line there to flip it; right-click to let Flow decide again.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.overrides:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (0.35.752) Bags nearly full: crafting materials the auction house pays more for are offered here,
    -- never sold by themselves. Its tooltip lists each with the vendor's price, the auction house's and
    -- what you'd give up.
    f.room = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.room:SetSize(380, 20)
    V.SmallText(f.room)
    f.room:SetScript("OnClick", function() V:SellRoom() end)
    f.room:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Also sell crafting items to make room", 1, 0.82, 0)
        GameTooltip:AddLine("Your bags are nearly full. These would fetch more at the auction house; sold here they make room now.", 1, 1, 1, true)
        local cut = cutOf()
        for _, e in ipairs(self.room or {}) do GameTooltip:AddLine(V.RoomLine(e.name, e.count, e.price, e.ah, cut), 0.85, 0.85, 0.85, true) end
        local vendor, ah, lose = V.RoomTotals(self.room, cut)
        GameTooltip:AddLine(string.format("A vendor pays %s in all; the auction house about %s. You'd give up about %s.", money(vendor), money(ah), money(lose)), 1, 0.6, 0.3, true)
        GameTooltip:AddLine("Nothing is sold unless you click. Bought back here, Flow won't sell it again.", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    f.room:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.room:Hide()
    f.close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.close:SetSize(80, 24)
    f.close:SetPoint("BOTTOMRIGHT", -10, 10)
    f.close:SetText("Close")
    -- (0.35.759) Close folds it to its title bar by the vendor window (with no tab on your bags, a
    -- hidden one would be gone until the next vendor).
    f.close:SetScript("OnClick", function() V.visitCollapsed = true; V:Refresh() end)
    f:Hide()
    return f
end

-- (26.53.66) What Flow Seller shows while it sells: the lists the sale began with, less what has gone. Each thing sold had
-- the whole bag decided again for it.
local shown
function V.StillThere(list, linkAt)
    local out = {}
    for _, e in ipairs(list) do if linkAt(e.bag, e.slot) == e.link then out[#out + 1] = e end end
    return out
end
-- Refreshed once your bags are decided: for what changes by itself (a bag change, the vendor's own update; several in one
-- frame are one). Your own clicks call V:Refresh, which answers there and then.
function V.RefreshSoon()
    if not panel or not canSell() then return end
    if running and shown and ns.planJob.On() then V:Refresh() return end
    if V.refreshing then return end
    V.refreshing = true
    V.WhenReady(function() V.refreshing = nil; V:Refresh() end)
end
function V:Refresh()
    if not panel or not canSell() then return end
    local junk, proposed, ah, de, room
    if running and shown and ns.planJob.On() then
        junk, proposed, ah, de, room = V.StillThere(shown[1], V.LinkAt), V.StillThere(shown[2], V.LinkAt), shown[3], shown[4], shown[5]
    else
        junk, proposed, ah, de, room = self:Candidates()
        shown = { junk, proposed, ah, de, room }
        ns.sellChoice.Offered(proposed)
    end
    local f = panel

    -- Collapsed (just the header) when there's nothing to sell or buy back,
    -- unless you opened it this visit; open otherwise unless you closed it.
    local nothing = #junk == 0 and #proposed == 0 and #sold == 0 and #ns.sellChoice.Now() == 0 and not running
    local collapsed = V.visitCollapsed
    if collapsed == nil then collapsed = nothing end
    f.collapsed = collapsed
    local nSell = (ns.db.sell.junkAll ~= false and #junk or 0) + #proposed
    f.title:SetText(string.format("Flow Seller  |cff%s%d item%s to sell|r", nSell > 0 and "ffffff" or "888888",
        nSell, nSell == 1 and "" or "s"))
    ns.ui.FoldSign(f.head.pm, collapsed)
    f.auto:SetChecked(ns.db.sell.autoAll == true)
    f.clean:SetChecked(ns.db.sell.autoCleanup ~= false)
    f.clean:SetEnabled(V.CanCleanup())
    local parts = { f.junk, f.junkLabel, f.propHeader, f.soldHeader, f.footer, f.sellAll, f.close, f.overrides }
    for _, r in ipairs(f.propRows) do parts[#parts + 1] = r end
    for _, r in ipairs(f.soldRows) do parts[#parts + 1] = r end
    for _, r in ipairs(f.sayRows) do parts[#parts + 1] = r end
    if ns.gameButtons then ns.gameButtons:Attach() end   -- (the tab is there at a vendor)
    if V._tabSoon then V._tabSoon() end                  -- (and shows whether the panel is open)
    if collapsed then
        for _, p in ipairs(parts) do p:Hide() end
        f.room:Hide()
        -- Folded to its title bar, by the vendor window (V.Place: on top by default, 0.35.863; no tab on your bags since 0.35.759).
        f:SetHeight(ns.theme.TITLE_H)
        V.Place(f)
        f:Show()
        return
    end
    for _, p in ipairs({ f.junk, f.junkLabel, f.propHeader, f.soldHeader, f.footer, f.sellAll, f.close, f.overrides }) do p:Show() end
    f:Show()

    local junkValue = 0
    for _, e in ipairs(junk) do junkValue = junkValue + e.price end
    local junkOn = ns.db.sell.junkAll ~= false
    f.junk:SetChecked(junkOn)
    f.junk:SetEnabled(#junk > 0)
    f.junkLabel:SetText(#junk > 0 and string.format("Sell all junk: %d item(s), %s", #junk, money(junkValue))
        or ("|cff888888No junk left|r" .. (junkSold > 0 and string.format(" |cff888888(%d grey item%s sold this visit)|r",
            junkSold, junkSold == 1 and "" or "s") or "")))

    local y = -58
    f.propHeader:ClearAllPoints()
    f.propHeader:SetPoint("TOPLEFT", 10, y)
    f.propHeader:SetText(#proposed > 0
        and string.format("Also vendor (%d%s): lower Flow score than your gear for every role and set; not needed for quests, AH, DE or crafting",
            math.min(BATCH, #proposed), #proposed > BATCH and (" of " .. #proposed) or "")
        or "|cff888888Nothing else to vendor.|r")
    y = y - (f.propHeader:GetStringHeight() + 6)

    local batchValue = junkOn and junkValue or 0
    for i = 1, BATCH do
        local r, e = f.propRows[i], proposed[i]
        r.keep = e
        if e then
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, y); y = y - ROW_H
            r.link, r.reason, r.facts = e.link, e.reason, e.facts
            -- C_Item.GetItemIcon wants an item location, not a link: use the by-ID call.
            local id = e.link and tonumber(e.link:match("item:(%d+)"))
            local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
            r.icon:SetTexture(get and id and get(id) or nil)
            r.name:SetText(e.link)
            if e.diffs then r.specs:Set(e.diffs) else r.specs:Hide() end
            r.price:SetText(money(e.price))
            r.btn:SetText("Sell")
            r.btn:Show()
            r.act = function() sellOne(e); C_Timer.After(0.3, V.RefreshSoon) end
            r:Show()
            batchValue = batchValue + e.price
        else
            r:Hide()
        end
    end

    -- Sold this visit, and still in the vendor's buyback tab (not what was
    -- pushed out of it: "what it shows that I can get back, I actually can't").
    local back = V.InBuyback(sold, GetNumBuybackItems and function(link) return buybackIndex(link) ~= nil end or nil)
    if #back > 0 then
        y = y - 6
        f.soldHeader:ClearAllPoints()
        f.soldHeader:SetPoint("TOPLEFT", 10, y)
        f.soldHeader:SetText("Sold this visit (buy back from the vendor's buyback tab):")
        f.soldHeader:Show()
        y = y - 16
    else
        f.soldHeader:Hide()
    end
    for i = 1, BATCH do
        local r, e = f.soldRows[i], back[#back - i + 1]   -- newest first
        if e then
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, y); y = y - ROW_H
            r.link, r.reason, r.facts = e.link, nil, nil
            -- C_Item.GetItemIcon wants an item location, not a link: use the by-ID call.
            local id = e.link and tonumber(e.link:match("item:(%d+)"))
            local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
            r.icon:SetTexture(get and id and get(id) or nil)
            r.name:SetText(e.link)
            if e.diffs then r.specs:Set(e.diffs) else r.specs:Hide() end
            r.price:SetText(money(e.price))
            r.btn:SetText("Buy back")
            r.act = function()
                local idx = buybackIndex(e.link)
                if not idx then ns:Print("that item is no longer in the buyback tab") return end
                -- The buyback hook remembers it and says so (V.BoughtBack; here for a client without the hook).
                BuybackItem(idx)
                if e.id and not ns.db.sell.never[e.id] then V.BoughtBack(e.id, e.link) end
                for k, s in ipairs(sold) do if s == e then table.remove(sold, k) break end end
                D:Invalidate()
                C_Timer.After(0.3, V.RefreshSoon)
            end
            r:Show()
        else
            r:Hide()
        end
    end
    y = V.DrawLines(f, y)

    local kept = {}
    if ah > 0 then kept[#kept + 1] = ah .. " for the auction house" end
    if de > 0 then kept[#kept + 1] = de .. " to disenchant" end
    y = y - 6
    f.footer:ClearAllPoints()
    f.footer:SetPoint("TOPLEFT", 10, y)
    local held = V.HeldNote(#sold, #proposed, BATCH)
    f.footer:SetText((held and ("|cffffd100" .. held .. "|r\n") or "")
        .. (#kept > 0 and ("Kept: " .. table.concat(kept, ", ") .. ". ") or "") .. "Hover an item to see why.")
    y = y - (f.footer:GetStringHeight() + 6)
    -- (0.35.752) The "make room" offer, under the footer, only while your bags are tight and there's something.
    f.room.room = room
    if room and #room > 0 and not running then
        local vendor, ahTotal = V.RoomTotals(room)
        f.room:ClearAllPoints()
        f.room:SetPoint("TOPLEFT", 10, y)
        f.room:SetText(V.RoomButtonText(#room, vendor, ahTotal))
        f.room:Show()
        y = y - 26
    else
        f.room:Hide()
    end
    y = y - 38
    f:SetHeight(-y)
    V.Place(f)   -- (open, it may not fit above the vendor window: beside it then)

    local anything = (junkOn and #junk > 0) or #proposed > 0
    f.sellAll:SetEnabled(anything)
    -- Say what it sells: how many items, and for how much (the coin icons alone
    -- read like a count).
    nSell = (junkOn and #junk or 0) + math.min(BATCH, #proposed)
    f.sellAll:SetText(anything and string.format("Sell %d item%s for %s", nSell, nSell == 1 and "" or "s", money(batchValue))
        or "Nothing to sell")
    if running then
        f.sellAll:SetEnabled(false)
        f.sellAll:SetText(string.format("Selling... %d left", V.Left(running)))
    end
    -- (26.53.76) What's under the mouse changed (sold, kept, the list moved up): its tooltip says so at once.
    local says = {}
    for i, r in ipairs(f.sayRows) do says[i] = r.btn end
    ns.TipAgain(f.propRows, f.soldRows, f.sayRows, says, f.room)
end

-- Pure: the items sold this visit that the vendor can still sell back
-- (has(link) -> true when it's in the buyback tab; nil: can't ask, all).
function V.InBuyback(list, has)
    if not has then return list or {} end
    local out = {}
    for _, e in ipairs(list or {}) do
        if e.link and has(e.link) then out[#out + 1] = e end
    end
    return out
end

-- Why some are still here (0.35.275). "It sold the 12, then it says Sell 7
-- items, and it's not clear why: we need some words that we're not selling
-- everything so they can buy back, and that if they click that button they
-- won't be able to." Pure: the words, or nil when nothing was held back.
--   sold: how many Flow sold this visit; left: how many more it would sell.
function V.HeldNote(sold, left, batch)
    batch = batch or BATCH
    if (left or 0) <= 0 or (sold or 0) < batch then return nil end
    return string.format("Flow sold %d and stopped there on purpose: a vendor keeps only your last %d sales to buy back. "
        .. "The %d below are still to sell. Sell them now and the first ones can no longer be bought back; or leave them for your next visit.",
        sold, batch, left)
end

-- Sell every grey item right away (no confirmation), when you open a vendor.
-- Setting: "Auto-sell junk at vendors" in /flow setup (on by default).
function V:SellJunk()
    if not canSell() then return end
    local junk = self:Candidates()
    V.Sell(V.SellOrder(junk, nil, true), nil, true)
    return #junk
end

-------------------------------------------------------------------------------
-- Auto-cleanup: after auto-sell sold something, the game's Clean Up Bags
-- (the broom on your bags) tidies them, once the sales have gone through.
-- Checkbox "Auto-cleanup" in the Flow Seller's header (on).
-------------------------------------------------------------------------------

local function sortBags() return (C_Container and C_Container.SortBags) or _G.SortBags end
function V.CanCleanup() return sortBags() ~= nil end

function V.ShouldCleanup(sold, on, canSort, inCombat)
    return (sold or 0) > 0 and on ~= false and canSort and not inCombat
end

function V:Cleanup(sold)
    if not V.ShouldCleanup(sold, ns.db.sell.autoCleanup, V.CanCleanup(), InCombatLockdown()) then return end
    -- A moment later: the sold items leave your bags first.
    C_Timer.After(1, function()
        if InCombatLockdown() then return end
        local ok, err = pcall(sortBags())
        ns:Log("sell", ok and string.format("cleaned up bags after selling %d item(s)", sold) or ("bag cleanup failed: " .. tostring(err)))
    end)
end

-- Junk first (all of it, if ticked), then up to 12 proposed items. Runs from
-- a click (some clients require a real click to sell).
function V:SellAll()
    if not canSell() then return end
    local junk, proposed = self:Candidates()
    V.Sell(V.SellOrder(junk, proposed, ns.db.sell.junkAll ~= false, BATCH), nil, true)
    V:Refresh()
end

-- (0.35.752) Pure: the "make room" button's words.
function V.RoomButtonText(n, vendor, ah)
    return string.format("Also sell %d crafting item%s to make room: %s here%s", n, n == 1 and "" or "s", money(vendor or 0),
        (ah and ah > 0) and (", about " .. money(ah) .. " at the auction house") or "")
end
-- Sells the "make room" list: only from your click on its button.
function V:SellRoom()
    if not canSell() then return end
    local _, _, _, _, room = self:Candidates()
    if #room == 0 then return end
    ns:Log("sell", string.format("you chose to sell %d crafting item(s) to make room", #room))
    V.Sell(room, nil, true)
    V:Refresh()
end

-------------------------------------------------------------------------------
-- Where Flow Seller stands at a vendor (0.35.863)
-------------------------------------------------------------------------------
-- Its place has moved back and forth: beside the vendor window (0.12 to 0.35.758), under it (0.35.759:
-- "I prefer it under the vendor window"; it covered the vendor's Merchant and Buyback tabs there), and
-- now "they're supposed to be at the top". So it's a setting with both places (Flow Settings, Loot and
-- selling: "Flow Seller under the vendor window"), on top by default. Either way it clears the tabs on
-- that window, the game's own and Flow's, and takes the window's scale. When there's no room on the
-- screen for it there (open in full above a window near the top), it stands beside the window, tops level.
V.GAP = 2   -- between the Seller and the window (or the tab it clears)

-- "top" (the default) or "under".
function V.PlaceSetting() return (ns.db.sell and ns.db.sell.place == "under") and "under" or "top" end
function V.SetPlaceSetting(under)
    ns.db.sell = ns.db.sell or {}
    ns.db.sell.place = under and "under" or nil
    if panel and panel:IsShown() then V.Place(panel) end
end

-- Pure: where the Seller goes, all in the window's scale. want: "top" or "under"; winTop/winBottom the
-- window's edges; tabsTop the highest top of a tab standing on the window's top (nil: none), tabsBottom
-- the lowest bottom of one hanging under its bottom (nil: none); screenTop the screen's top (the bottom is
-- 0); h the Seller's height. Returns the spot ("top", "under" or "beside") and its y from the window:
-- top, the Seller's bottom above the window's top; under, its top from the window's bottom; beside, its
-- top from the window's top (lowered to stay on the screen).
function V.SpotFor(want, winTop, winBottom, tabsTop, tabsBottom, screenTop, h)
    h = h or ns.theme.TITLE_H
    if want == "under" then
        local top = math.min(winBottom, tabsBottom or winBottom) - V.GAP
        if top - h >= -0.5 then return "under", top - winBottom end
    else
        local bottom = math.max(winTop, tabsTop or winTop) + V.GAP
        if not screenTop or bottom + h <= screenTop + 0.5 then return "top", bottom - winTop end
    end
    local y = 0
    if screenTop and winTop > screenTop then y = screenTop - winTop end
    return "beside", y
end

-- A frame's rectangle in another scale (ws): left, bottom, right, top. nil when it isn't laid out.
local function rectIn(fr, ws)
    local ok, l, b, w, h = pcall(fr.GetRect, fr)
    if not (ok and l and b and w and h) then return nil end
    local k = (fr:GetEffectiveScale() or ws) / ws
    return l * k, b * k, (l + w) * k, (b + h) * k
end
V._RectIn = rectIn

-- The tabs on a window: the game's own (a shown child named ...Tab1, ...Tab2: the vendor's Merchant and
-- Buyback) and Flow's (GB.PlaceTab's, on this window and standing on it). Returns the list (each
-- { l, b, r, t, name } in the window's scale), the highest top of those above the window's top and the
-- lowest bottom of those under its bottom.
function V.TabsOf(win)
    local ws = win:GetEffectiveScale() or 1
    local okT, wt = pcall(win.GetTop, win)
    local okB, wb = pcall(win.GetBottom, win)
    if not (okT and okB and wt and wb) then return {}, nil, nil end
    local list, top, bottom = {}, nil, nil
    local function add(fr, name)
        local l, b, r, t = rectIn(fr, ws)
        if not l then return end
        list[#list + 1] = { l = l, b = b, r = r, t = t, name = name }
        if t > wt + 0.5 and (not top or t > top) then top = t end
        if b < wb - 0.5 and (not bottom or b < bottom) then bottom = b end
    end
    for _, c in ipairs({ win:GetChildren() }) do
        pcall(function()
            local name = c.GetName and c:GetName()
            if name and name:find("Tab%d+$") and c:IsShown() then add(c, name) end
        end)
    end
    local GB = ns.gameButtons
    for _, tab in ipairs(GB and GB.Placed and GB.Placed() or {}) do
        pcall(function()
            if tab.tabPlace and tab.tabPlace.win == win and tab:IsShown() then add(tab, "a Flow tab") end
        end)
    end
    return list, top, bottom
end

-- Puts the Seller (f) at its place by the vendor window (win: MerchantFrame unless the tests pass one;
-- want: the setting unless given), in the window's scale. Sets f.spot. Again at every Refresh: open, it's
-- taller and may not fit above.
function V.Place(f, win, want)
    if not f then return nil end
    win = win or MerchantFrame
    f:ClearAllPoints()
    if not win then
        f:SetPoint("CENTER", UIParent, "CENTER", 0, -120)
        f.spot = nil
        return nil
    end
    local ok, err = pcall(function()
        local ws = win:GetEffectiveScale() or 1
        local us = UIParent:GetEffectiveScale() or 1
        -- (Its parent is UIParent: this makes its scale the window's, so its offsets are in the window's too.)
        f:SetScale(ws / us)
        local wt, wb = win:GetTop(), win:GetBottom()
        local spot, y = "top", V.GAP
        if wt and wb then
            local _, tabsTop, tabsBottom = V.TabsOf(win)
            local st = UIParent:GetTop()
            spot, y = V.SpotFor(want or V.PlaceSetting(), wt, wb, tabsTop, tabsBottom, st and st * us / ws, f:GetHeight())
        end
        f.spot = spot
        if spot == "top" then f:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 0, y)
        elseif spot == "under" then f:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 0, y)
        else f:SetPoint("TOPLEFT", win, "TOPRIGHT", V.GAP, y) end
    end)
    if not ok then
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 0, V.GAP)
        f.spot = "top"
        ns:Log("sell", "placing Flow Seller: " .. tostring(err))
    end
    if f == panel and f.spot ~= V.lastSpot then
        V.lastSpot = f.spot
        ns:Log("sell", "Flow Seller stands " .. V.SpotWords(f.spot, V.PlaceSetting()))
    end
    return f.spot
end

-- Pure: where it stands, in words (the log, the diagnostics).
function V.SpotWords(spot, want)
    if spot == "top" then return "on top of the vendor window" end
    if spot == "under" then return "under the vendor window" end
    if spot == "beside" then return "beside the vendor window (no room " .. (want == "under" and "under" or "above") .. " it on the screen)" end
    return "in the middle of the screen (no vendor window)"
end

if ns.settings and ns.settings.AddCheck then
    -- (26.53.210: here from Flow Settings' own rows. The header's two ticks follow.)
    local function header() if panel then panel.auto:SetChecked(ns.db.sell.autoAll == true); panel.clean:SetChecked(ns.db.sell.autoCleanup ~= false) end end
    ns.settings:AddCheck{ group = "loot", topic = "bags", label = "Flow Seller: auto-sell at vendors",
        tip = "When you open a vendor, sell everything Flow marks to sell: up to 12 a visit, so you can buy any back (Flow then never sells it again).",
        synonyms = { "junk", "sell all", "trash" },
        get = function() return ns.db.sell.autoAll == true end, set = function(on) ns.db.sell.autoAll = on and true or false; header() end }
    ns.settings:AddCheck{ group = "loot", topic = "bags", label = "Flow Seller: auto-sell grey junk",
        tip = "Sells every grey item as soon as you open a vendor.", synonyms = { "junk", "trash", "greys" },
        get = function() return ns.db.sell.autoJunk == true end, set = function(on) ns.db.sell.autoJunk = on and true or false end }
    ns.settings:AddCheck{ group = "loot", topic = "bags", label = "Flow Seller: auto-cleanup after selling",
        tip = "After the Flow Seller sells something, your bags are tidied with the game's Clean Up Bags (the broom on your bags).",
        synonyms = { "tidy", "clean up", "broom" },
        get = function() return ns.db.sell.autoCleanup ~= false end, set = function(on) ns.db.sell.autoCleanup = on and true or false; header() end }
    ns.settings:AddCheck{ group = "loot", topic = "bags", label = "Flow Seller under the vendor window",
        tip = "Ticked: Flow Seller stands under the vendor window, below its Merchant and Buyback tabs. "
            .. "Unticked (the default): on top of it. Where there's no room on the screen, it stands beside the window.",
        synonyms = { "seller", "vendor", "place", "top", "bottom" },
        get = function() return V.PlaceSetting() == "under" end, set = V.SetPlaceSetting }
end

-- The panel, built the first time it's needed (a vendor, or the tests).
function V:Panel()
    panel = panel or build()
    return panel
end

-------------------------------------------------------------------------------
-- Its tab on your bags (0.35.466)
-------------------------------------------------------------------------------
-- "Flow Banker appears above the backpack. Flow Seller should appear up there
-- too ... when the user clicks it, [it] should open the whole thing. If they
-- collapse it, then it should collapse to the tab." At a vendor a Flow Seller
-- tab stands on your bags, over Flow Banker's (a row up: the gear set icons
-- sit beside that one). Closed, the Seller is just this tab.
function V.AtVendor() return merchantOpen end
function V.IsOpen() return panel ~= nil and panel:IsShown() and not panel.collapsed end
function V.TabShowing()
    local GB = ns.gameButtons
    local b = GB and GB._Buttons and GB._Buttons().seller
    return b ~= nil and b:IsVisible() == true
end
-- Pure: after a click on the tab, is it collapsed? (open: it's showing in full now)
function V.NextCollapsed(open) return open and true or false end
function V:Toggle()
    if not merchantOpen then return false end
    V:Panel()
    V.visitCollapsed = V.NextCollapsed(V.IsOpen())
    V:Refresh()
    return true
end
-- (0.35.759) No tab on your bags any more: "The Flow Seller tab only shows up on my bags ... when I talk
-- to a vendor, it'd be nice if it was on top of the vendor window ... I prefer it under the vendor window
-- ... the one in Banker could have the same view, Seller overrides ... then we don't need a Flow Seller tab
-- on my bags." At a vendor it stands by the vendor window (V.Place: on top, or under it), folded to its title bar or open (a click on
-- the title bar), and your overrides are a page of Flow Banker's, from anywhere (Windows,
-- Seller overrides, in Flow's menus).
-- (Kept for the log: what the game's other tabs did at this vendor.)
local function tabSoon()
    C_Timer.After(0, function()
        local GB = ns.gameButtons
        if not GB then return end
        GB:Attach()
        GB.Repaint("seller")
        -- (0.35.468: "I don't see the Flow Seller tab showing up at all." What the
        -- tab did at this vendor, for the diagnostics.)
        local b = GB._Buttons and GB._Buttons().seller
        local bags = (ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown()) or (ContainerFrame1 and ContainerFrame1:IsShown())
        local state = V.TabState(merchantOpen, GB.On(), b ~= nil, b ~= nil and b:IsShown(), b ~= nil and b:IsVisible(), bags and true or false)
        if state ~= V.lastTabState then
            V.lastTabState = state
            ns:Log("buttons", "Flow Seller tab: " .. state)
        end
    end)
end
-- Pure: where the tab stands, in words.
function V.TabState(atVendor, on, made, shown, visible, bagsOpen)
    if not atVendor then return "no vendor open: hidden" end
    if not on then return "at a vendor, but Flow's buttons on the game's windows are off (Flow Settings, On your screen)" end
    if not made then return "at a vendor, but the tab wasn't made (your bag window wasn't found)" end
    if visible then return "at a vendor: showing on your bags" end
    if shown and not bagsOpen then return "at a vendor: ready, but your bags are shut (it stands on them)" end
    if shown then return "at a vendor: set to show, your bags open, yet not visible (its bag window isn't the one that's open)" end
    return "at a vendor, but it wasn't shown"
end
V._tabSoon = tabSoon
ns:On("MERCHANT_SHOW", tabSoon)
ns:On("MERCHANT_CLOSED", tabSoon)

-------------------------------------------------------------------------------
-- Auto-repair
-------------------------------------------------------------------------------

-- At a vendor who repairs: repair everything, if you can afford it
-- (Options: "Auto-repair at vendors").
-- What to do about repairs at this vendor:
--   "none"   they don't repair, or nothing is worn
--   "off"    auto-repair is off (Flow says the cost once, repairs nothing)
--   "poor"   not enough money (yet: a sale may still be coming in)
--   "repair" repair now
function V.RepairDecision(canRepair, cost, have, autoOn)
    if not canRepair or type(cost) ~= "number" or cost <= 0 then return "none" end
    if not autoOn then return "off" end
    if type(have) ~= "number" or have < cost then return "poor" end
    return "repair"
end

-- When to repair on opening a vendor: "afterSale" when auto-sell just sold
-- something (its money lands a moment later and may be what pays), else "now".
function V.RepairWhen(sellOn, soldCount)
    return (sellOn and (soldCount or 0) > 0) and "afterSale" or "now"
end

-- final: this is the last try of the visit, so say it when you can't pay.
-- (Auto-repair off: Flow says nothing. The vendor's own repair button is
-- right there, and a line at every vendor visit would only nag.)
local saidPoor, lastRepair
function V:AutoRepair(final)
    if not (CanMerchantRepair and GetRepairAllCost and RepairAllItems) then return "none" end
    local cost, needed = GetRepairAllCost()
    cost = tonumber(cost) or 0
    local have = GetMoney and GetMoney() or nil
    local d = V.RepairDecision(CanMerchantRepair() and needed ~= false, cost, have, ns.db.sell.autoRepair ~= false)
    lastRepair = d
    if d == "repair" then
        if ns.repair and ns.repair.NoteCost then pcall(ns.repair.NoteCost, cost) end   -- (26.51.5: Flow Top Bar's estimate)
        RepairAllItems()
        ns:Print("repaired your gear for " .. money(cost))
        ns:Log("repair", "repaired for " .. tostring(cost))
    elseif d == "poor" and final and not saidPoor then
        saidPoor = true
        ns:Print(string.format("can't afford to repair your gear here (%s; you have %s)", money(cost), money(have or 0)))
        ns:Log("repair", string.format("can't afford: cost %s, have %s", tostring(cost), tostring(have)))
    end
    return d
end

-- Money came in while a vendor is open and the repair was unaffordable: try again.
ns:On("PLAYER_MONEY", function()
    if merchantOpen and lastRepair == "poor" then V:AutoRepair(false) end
end)

ns:On("MERCHANT_SHOW", function()
    merchantOpen, V.visit = true, (V.visit or 0) + 1
    saidPoor, lastRepair = nil, nil
    if not ns.db.sell.enabled then V:AutoRepair(true) return end
    V:Panel()
    wipe(sold); junkSold = 0
    V.visitCollapsed = nil  -- each visit starts open if there's something to sell, else collapsed
    D:Invalidate()
    shown, V.refreshing = nil, nil
    -- Next frame, once the vendor window is on screen to anchor to.
    C_Timer.After(0, function()
        if not merchantOpen then return end
        V.Place(panel)   -- (0.35.863: on top of the vendor window, or under it: a setting)
        -- (26.53.5) What a quest asks for now and Flow sold is bought back before anything pushes it out of the tab.
        local okB, back = pcall(function() return V.WantBack(ns.salesLog.Tab(), ns.db.sales, (function(m) return function(id) return m[id] or 0 end end)(V.QuestMissing()), GetMoney() or 0) end)
        if not okB then ns:Log("sell", "what to buy back: " .. tostring(back)); back = {} end
        V.BuyBack(back, function() return merchantOpen end, function()
            if not merchantOpen then return end
            V.WhenReady(V.Opened, true)
        end)
    end)
end)
-- Your bags are decided, and so is what your route keeps.
function V.Opened()
    -- Junk first, then what Flow marks to sell, one at a time (V.Sell);
    -- the bags are tidied when it's done (finish), then your gear repaired.
    local junk, proposed = V:Candidates()
    local list = V.SellOrder(junk, ns.db.sell.autoAll and proposed or {}, ns.db.sell.autoJunk, BATCH)
    local started = V.Sell(list, function(n)
        if not merchantOpen then return end
        -- Repair after selling, so what you just sold helps pay for it
        -- (its gold comes in a moment later; PLAYER_MONEY tries again too).
        if V.RepairWhen(true, n) == "now" then
            V:AutoRepair(true)
        else
            C_Timer.After(0.8, function() if merchantOpen then V:AutoRepair(false) end end)
            C_Timer.After(2.5, function() if merchantOpen and lastRepair == "poor" then V:AutoRepair(true) end end)
        end
    end, true)
    if not started then V:AutoRepair(true) end
    V:Refresh()
end

-- Auto-sell (Options: "Auto-sell everything Flow marks to sell"): the
-- non-junk items Flow says you don't need, as soon as you open a vendor.
-- At most 12 a visit, the vendor's buyback tab: anything sold by mistake can
-- be bought back there (the drawer lists them with "Buy back"), and buying
-- it back tells Flow never to sell that item again. More than 12: the rest
-- go on the next visit.
function V:SellProposed()
    if not canSell() then return end
    local _, proposed = self:Candidates()
    local n = math.min(BATCH, #proposed)
    V.Sell(V.SellOrder(nil, proposed, false, BATCH), nil, true)
    return n
end

-- Pure: which of your own items went, for the log (0.35.340: "I feel like
-- it keeps getting sold", and the log only had how many).
function V.SoldNames(sold, max)
    local names = {}
    for _, e in ipairs(sold or {}) do
        if not e.junk then names[#names + 1] = tostring(e.link and e.link:match("%[(.-)%]") or e.id or "?") end
    end
    if #names == 0 then return "" end
    max = max or 15
    local more = #names - max
    return ": " .. table.concat(names, ", ", 1, math.min(max, #names)) .. (more > 0 and string.format(" and %d more", more) or "")
end

-- A sale is over (or the vendor closed): say what went, tidy the bags.
finish = function(q, stopped)
    local nJunk, vJunk, nOwn, vOwn = 0, 0, 0, 0
    for _, e in ipairs(q.sold) do
        if e.junk then nJunk, vJunk = nJunk + 1, vJunk + (e.price or 0)
        else nOwn, vOwn = nOwn + 1, vOwn + (e.price or 0) end
    end
    if q.say then
        if nJunk > 0 then ns:Print(string.format("sold %d junk item(s) for %s", nJunk, money(vJunk))) end
        if nOwn > 0 then
            ns:Print(string.format("sold %d item(s) you don't need for %s. Wrong one? Buy it back in the Flow Seller: Flow won't sell it again.",
                nOwn, money(vOwn)))
        end
    end
    if stopped and V.Left(q) > 0 then
        ns:Print(string.format("stopped selling: the vendor closed (%d not sold).", V.Left(q)))
    end
    ns:Log("sell", string.format("sold %d junk, then %d of yours%s%s%s", nJunk, nOwn,
        (q.failed or 0) > 0 and string.format("; %d didn't go", q.failed) or "", stopped and "; the vendor closed" or "", V.SoldNames(q.sold)))
    -- (0.35.751) And why each went: "it sold Wool Cloth and Silk Cloth ... can you verify?" The names alone
    -- couldn't say which rule sold them.
    local said = 0
    for _, e in ipairs(q.sold) do
        if not e.junk and said < 15 then
            said = said + 1
            ns:Log("sell", V.SoldLine(e, time()))
        end
    end
    D:Invalidate()
    V:Cleanup(#q.sold)   -- Auto-cleanup: tidy your bags after the sale
    V.RefreshSoon()
    if q.done then q.done(#q.sold) end
end

ns:On("MERCHANT_CLOSED", function()
    merchantOpen, V.refreshing = false, nil
    if panel then panel:Hide() end
end)
ns:On("BAG_UPDATE_DELAYED", function()
    if panel and canSell() then D:Invalidate(); V.RefreshSoon() end
end)
ns:On("MERCHANT_UPDATE", function() V.RefreshSoon() end)

-------------------------------------------------------------------------------
-- Bought back from the vendor's own Buyback tab: never sold again either.
-- "It sold my bronze and I bought it back and it sold it again": only Flow's
-- own "Buy back" button used to remember. Flow watches the game's buyback
-- call (hooksecurefunc: after it, nothing replaced) and reads which item sat
-- at that index, from the tab as Flow last saw it, else as it is now.
-------------------------------------------------------------------------------
local buybackSeen = {}
local function seeBuyback()
    wipe(buybackSeen)
    for i = 1, (GetNumBuybackItems and GetNumBuybackItems() or 0) do
        buybackSeen[i] = GetBuybackItemLink and GetBuybackItemLink(i) or nil
    end
end

-- Pure: the item id bought back at `index`. seen: the tab's links as Flow
-- last saw them; live(index): the link there now. nil: can't tell.
function V.BoughtBackId(index, seen, live)
    local link = (seen and seen[index]) or (live and live(index))
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- Remember it: Flow never sells it again (Disposition's "neverSell"). -> true, and the line that says so (nil: it stood already)
function V.RememberBoughtBack(id, name)
    if not id then return false end
    local line = ns.sellChoice.Make(id, "back", "buying it back at a vendor", name)
    if ns.salesLog then ns.salesLog.Back(id) end
    return true, line
end
-- And says it, with "Undo" (SellChoice.lua).
function V.BoughtBack(id, name)
    local ok, line = V.RememberBoughtBack(id, name)
    if line then ns.sellChoice.Say(line) elseif ok then ns.sellChoice.TookBack(id) end   -- (it was never sold already)
    if ok then V.RefreshSoon() end
    return ok
end

ns:On("MERCHANT_SHOW", function() seeBuyback() end)
ns:On("MERCHANT_UPDATE", function() seeBuyback() end)
if hooksecurefunc and type(BuybackItem) == "function" then
    hooksecurefunc("BuybackItem", function(index)
        if takingBack then return end   -- (Flow's own, for a quest: V.BuyBack says so, and it may be sold once the quest is done)
        V.BoughtBack(V.BoughtBackId(index, buybackSeen, GetBuybackItemLink), buybackSeen[index])
    end)
end

ns:OnLoad(function(saved)
    if saved.sell.enabled == nil then saved.sell.enabled = true end
    if saved.sell.junkAll == nil then saved.sell.junkAll = true end
    if saved.sell.autoJunk == nil then saved.sell.autoJunk = true end
    -- Auto-sell the rest of Flow's "sell" items too (you asked for it).
    if saved.sell.autoAll == nil then saved.sell.autoAll = true end
    if saved.sell.autoRepair == nil then saved.sell.autoRepair = true end
end)

ns:Register("setupItem", "autoRepair", {
    order = 17, label = "Auto-repair at vendors",
    why = "Repairs all your gear when you open a vendor who repairs, after auto-sell so the sale helps pay (Flow says what it cost, or that you can't afford it).",
    isOn = function() return ns.db.sell.autoRepair ~= false end,
    set = function(on) ns.db.sell.autoRepair = on end,
    suggested = true, default = true, isNew = true,
})

ns:Register("setupItem", "autoAll", {
    order = 16, label = "Auto-sell everything Flow marks to sell",
    why = "At a vendor, also sells the gear, food and other items Flow says you don't need (up to 12 a visit, so you can buy any back; Flow then never sells it again).",
    isOn = function() return ns.db.sell.autoAll == true end,
    set = function(on) ns.db.sell.autoAll = on end,
    suggested = true, default = false, isNew = true,
})

ns:Register("setupItem", "autoJunk", {
    order = 15, label = "Auto-sell junk at vendors",
    why = "Sells every grey item as soon as you open a vendor, with no confirmation.",
    isOn = function() return ns.db.sell.autoJunk == true end,
    set = function(on) ns.db.sell.autoJunk = on end,
    suggested = true, default = false,
})

ns.commands.sell = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        ns.db.sell.enabled = (arg == "on")
        ns:Print("Flow Seller " .. arg)
    elseif arg == "forget" then
        local ids = {}
        for id in pairs(ns.db.sell.never) do ids[#ids + 1] = id end
        for _, id in ipairs(ids) do D.SetNever(id, false, "/flow sell forget") end
        ns:Print("forgot your never-sell list")
    else
        local n = 0
        for _ in pairs(ns.db.sell.never) do n = n + 1 end
        ns:Print(string.format("Flow Seller %s; %d item(s) on your never-sell list. /flow sell on|off|forget",
            ns.db.sell.enabled and "on" or "off", n))
    end
end

-------------------------------------------------------------------------------
-- Merchant step on the route, only when it's worth it:
--   what Flow would sell is worth at least ~5 silver per character level, or
--   your bags are nearly full (3 or fewer free slots) and there's something
--   to sell.
-- It's an optional step, so the planner only keeps it when a merchant is
-- roughly on your way (and drops it otherwise). Merchants come from the ones
-- you've visited (Flow remembers where) and the innkeepers it knows.
-------------------------------------------------------------------------------

local function freeBagSlots()
    local free = 0
    local fn = (CC and CC.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    if not fn then return 99 end
    for bag = 0, 4 do
        local n, bagType = fn(bag)
        if (bagType or 0) == 0 then free = free + (n or 0) end
    end
    return free
end

ns:Register("navGoal", "merchant", {
    collect = function()
        if not (ns.db.sell and ns.db.sell.enabled) then return nil end
        local junk, proposed = V:Candidates()
        local count, value = #junk + #proposed, 0
        for _, e in ipairs(junk) do value = value + e.price end
        for _, e in ipairs(proposed) do value = value + e.price end
        if count == 0 then return nil end
        local free = freeBagSlots()
        local worth = value >= UnitLevel("player") * 500 or free <= 3
        if not worth then return nil end
        local points = {}
        for name, spot in pairs(ns.db.places or {}) do
            if spot.kind == "vendor" then points[#points + 1] = { map = spot.map, x = spot.x, y = spot.y, npc = name } end
        end
        for _, inn in ns:Each("innkeeper") do
            for _, pt in ipairs(ns.places:Points(inn.name)) do pt.npc = inn.name; points[#points + 1] = pt end
        end
        if #points == 0 then return nil end
        -- Bags full (1 slot or none): loot is being lost, so it's a real step,
        -- planned even with a detour. Otherwise only when you pass a merchant.
        local full = free <= 1
        return { {
            emptiesBags = free <= 3 or nil,   -- (26.52.66: sold in the camp you're leaving, not at the end of the trip: Beside.lua)
            key = "merchant", optional = not full or nil, weight = full and 0.8 or 1.2, points = points,
            urgentYards = full and 500 or nil,   -- (0.35.624: first while your bags are full, once a merchant is within 500 yd: not a hearthstone trip to sell one item)
            title = "Merchant",
            text = string.format("%sSell %d item(s) (%s) at a merchant", full and "Bags full: " or "", count, money(value)),
            because = full and "Your bags are full." or free <= 3 and string.format("Your bags are nearly full (%d free).", free)
                or string.format("You carry enough to sell for a stop (%s).", money(value)),
            details = { free <= 3 and string.format("Your bags are nearly full (%d free).", free)
                            or "Enough to sell to be worth a short detour.",
                        full and "Full bags lose loot: planned even if it's a detour."
                            or "Only planned when a merchant is roughly on your way (passing a town)." },
        } }
    end,
})

ns:On("MERCHANT_CLOSED", function() if ns.nav then ns.nav.RequestCollect("a merchant's window closed") end end)
