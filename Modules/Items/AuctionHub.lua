-- Flow Auctions, one tab for selling and buying (0.35.470).
--
-- "The Flow Auctions and Flow Trader should be combined into a single tab with
-- an icon. And then when that's clicked, both of these actions can happen in
-- it ... look at Flow Banker with the tabs to do the different actions. And
-- then maybe at the front is another summary where you can do it all in one
-- go or something like that."
--
-- The auction house had two Flow tabs side by side, each opening its own
-- window. Now it has one, "Flow Auctions", with a coin on it. It opens a bar
-- with its views, as Flow Banker has:
--   Summary  what there is to sell and to buy, in a few lines, and "Post
--            next": each click lists the next thing, the dearest first. (One
--            click an auction: the game takes a posting only from a click of
--            yours, so "all in one go" is one button pressed a few times.)
--   Sell     the list of what Flow would post, with a button for each (the
--            window that was "Flow Auctions")
--   Buy      listings worth buying, a button for each (it was "Flow Trader")
--   Market   (0.35.940) what sells here, one row an item: price, what goes an hour, the gold in it,
--            who else sells it, what farming it brought (Market.lua's page)
--   Gold     (26.53.53) a plan for more gold and what makes you the most an hour (GoldPlan.lua's page). It opens anywhere
--            (/flow gold): away from an auction house the bar has no Post and Buy buttons then, only the views
-- The Sell and Buy lists are pages of this one window (0.35.920), shown one at
-- a time under the bar. Buying stays a click per purchase on its own view:
-- nothing on the Summary spends your gold.
--
-- (0.35.920) "The Summary, Sell, Buy, and the buttons at the very top go behind
-- the bottom frame until I click on the top frame. So it appears that you still
-- have two separate frames there." They were: the bar was one Flow window and
-- each list another, docked under it, each with its own title bar (hidden),
-- position and place in the stack, so a click on a list raised the list over
-- the bar. Now the lists are made inside this frame (P.Page, T.Page): one
-- window, raised, dragged, shown and hidden whole, its rect the bar and the
-- page together. Only this frame is a Flow window.

local _, ns = ...
local H = {}
ns.auctionHub = H

H.ICON = "Interface\\Icons\\INV_Misc_Coin_01"
H.VIEWS = {
    { key = "sum", label = "Summary" },
    { key = "sell", label = "Sell" },
    { key = "buy", label = "Buy" },
    { key = "market", label = "Market" },   -- (0.35.940) what sells here, one row an item (Market.lua)
    { key = "gold", label = "Gold" },       -- (26.53.53) a plan, and what makes you the most gold an hour (GoldPlan.lua)
}
H.view = "sum"
-- Every page under the bar is as wide as the window and asks here. (26.53.77: it was 680. The total each Sell row shows since
-- 26.53.73 left an item's name 107, where it wants 120 at least: "Craftsman's Writ" and no more of it.)
H.WIDTH, H.LINES = 744, 5
H.CHECKS_H = 26             -- (0.35.658) room for the Summary's two switches
H.HOUSE_Y = 46              -- (26.53.173) the line that says which auction house this is, under the views' words on every view
H.BAR_H = 64                -- (0.35.920) the bar's height: a page, or the Summary's first line, starts under it
H.BAR_BUTTON_W = 200       -- (0.35.940) on the bar, beside the views' words (26.53.53: five of them, it was 225)
H.BUTTON_W = 250           -- (0.35.730) the buttons on the Summary's rows and the bar (0.35.732: was 130,
                            -- "Buy for my route (none)" ran off it; now each also names its item and price)

-- (0.35.732) "On the buttons, it would be nice if it display the name, a proper wow item link with color
-- and all that can be CTRL clicked into chat, and the price with the gold silver copper icons."
H.COIN = { "Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon", "Interface\\MoneyFrame\\UI-CopperIcon" }
-- Pure: copper as the game writes money: "1[g] 20[s] 5[c]" with the coin icons (parts that are 0 left out).
function H.Coins(copper)
    copper = math.max(0, math.floor(tonumber(copper) or 0))
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local out = {}
    local function add(n, i) out[#out + 1] = n .. "|T" .. H.COIN[i] .. ":0:0:2:0|t" end
    if g > 0 then add(g, 1) end
    if s > 0 then add(s, 2) end
    if c > 0 or #out == 0 then add(c, 3) end
    return table.concat(out, " ")
end
-- Pure: a button's words with its item. verb: "Post", "Buy", or the step a purchase is at ("Pay 1g");
-- row: the item ({ name, count, each | cost | price }); link: its link (nil: its name in white).
function H.ItemLabel(kind, verb, row, link)
    local name = link or ("|cffffffff[" .. tostring(row.name or "?") .. "]|r")
    if kind == "post" then
        local n = row.count or 1
        return string.format("%s %s%s  %s", verb, name, n > 1 and (" x" .. n) or "", row.each and H.Coins(row.each) or "")
    end
    local cost = row.cost or row.price or row.each
    -- (26.52.30) How many, for a step on your route: "Buy 9 [Rockscale Cod]". Not beside "Buy 9" or "Pay 1s": said already.
    local n = verb == "Buy" and (row.qty or 1) > 1 and string.format("%s %d", verb, row.qty) or verb
    return string.format("%s %s  %s", n, name, cost and H.Coins(cost) or "")
end
-- Pure: what a modified click on a button does: "link" (Shift or Ctrl: the item's link into chat) or nil
-- (a plain click: the button's own job). A modified click never posts or buys.
function H.ClickKind(shift, ctrl) return (shift or ctrl) and "link" or nil end

-- Pure: the Summary's lines.
--   sell: P.List's rows ({ count, each }); deals: the Trader's ({ gain, cost });
--   needs: what your route needs from here ({ ... }); atHouse: it's open
--   more (26.53.73): { lines }: what's up at the house you're not at
function H.SumLines(sell, deals, needs, atHouse, money, more)
    money = money or ns.Money
    local out = {}
    local n, total = 0, 0
    for _, r in ipairs(sell or {}) do
        n = n + 1
        total = total + (r.each or 0) * (r.count or 1)
    end
    if n > 0 then
        -- (0.35.732: shorter, the buttons being wider: the button itself names the next one.)
        out[#out + 1] = string.format("|cff66ccffTo sell:|r %d thing(s) from your bags, about %s in all. %s", n, money(math.floor(total)),
            atHouse and "Post next: one click each." or "Post next, at an auction house.")
    else
        out[#out + 1] = "|cff66ccffTo sell:|r nothing in your bags is for the auction house."
    end
    local d, gain, cost = 0, 0, 0
    for _, r in ipairs(deals or {}) do
        d = d + 1
        gain, cost = gain + (r.gain or 0), cost + (r.cost or 0)
    end
    if d > 0 then
        out[#out + 1] = string.format("|cffffd100To buy:|r %d listing(s) worth buying: %s to spend, about +%s. Each is your click.",
            d, money(math.floor(cost)), money(math.floor(gain)))
    else
        out[#out + 1] = "|cffffd100To buy:|r no listing worth buying at Flow's last read."
    end
    -- (0.35.730: always a line, so Buy for my route always has its row.)
    if #(needs or {}) > 0 then
        -- (26.52.30: by name. "I get to the AH and Flow Auctions has no clue what to buy.")
        local T = ns.trader
        out[#out + 1] = "|cff33e64dFor your route:|r buy " .. T.NeedWords(needs) .. "."
    else
        out[#out + 1] = "|cff33e64dFor your route:|r nothing a step needs is bought here."
    end
    for _, l in ipairs(more or {}) do out[#out + 1] = l end
    return out, n, d
end

-- (26.53.73) The Summary's last line: what's up at the house you're not at. (Which house this is: H.PaintHouse, on every view.)
function H.HouseLines()
    local ok, other = pcall(ns.ownedAuctions.OtherLine)
    return { ok and other or nil }
end

-- (0.35.730) "It'd be kind of cool if in our bags that it highlighted what we were about to sell ... and
-- then buy from the route. Maybe if that showed." Pointing at a button names the next thing it does, and
-- the bags light it up. Pure: the words. row: P.List's or Flow Trader's row; money: a formatter.
function H.NextWords(kind, row, money)
    money = money or ns.Money
    if not row then return "Next: nothing" end
    if kind == "post" then
        return string.format("Next: %d x %s%s", row.count or 1, tostring(row.name or "?"),
            row.each and (" at " .. money(math.floor(row.each)) .. " each") or "")
    end
    local cost = row.cost or row.price or row.each
    return string.format("Next: %s%s", tostring(row.name or "?"), cost and (", " .. money(math.floor(cost))) or "")
end

-- Pure: the next thing "Post next" lists: the first row (the dearest), or nil.
-- (26.52.9) The first whose price is this visit's read (Posting.lua P.FirstLive); live: passed in by tests.
function H.NextToPost(sell, live)
    local P = ns.posting
    if P and P.FirstLive then return P.FirstLive(sell, live) end
    return sell and sell[1] or nil
end

local frame

local function build()
    local f = CreateFrame("Frame", "FlowAuctionHub", UIParent)
    f:SetSize(H.WIDTH, H.BAR_H + 8 + H.LINES * 26)
    f:SetFrameStrata("DIALOG")
    ns.db.ah = ns.db.ah or {}
    local p = ns.db.ah.hubPoint
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -140) end
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Auctions", H.ICON)
    f:EnableMouse(true)
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.ah end, "hubPoint"), true)
    tinsert(UISpecialFrames, "FlowAuctionHub")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() H:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    -- The views, as words under the title: the one showing is gold (as Flow Banker's).
    f.tabs = {}
    for _, v in ipairs(H.VIEWS) do
        local tb = CreateFrame("Button", nil, f)
        tb.text = tb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tb.text:SetPoint("LEFT")
        tb.text:SetText(v.label)
        tb:SetSize(math.max(30, (tb.text:GetStringWidth() or 60)), 16)
        tb:SetScript("OnClick", function() H:Show(v.key) end)
        f.tabs[v.key] = tb
    end
    -- (0.35.724) "The Flow Auctions thing seems to just stop if we're doing stuff. So why don't we put
    -- post next next to sell, and then a buy next next to buy on the far right ... and on the bottom one
    -- for as part of my route." Post next was only on the Summary: on Sell or Buy it was gone. Now the
    -- bar carries both, whatever the view: Summary, Sell, [Post next] on the left; Buy, [Buy next] on the
    -- right. The Summary's bottom button buys what your route needs.
    -- (0.35.730) Each button names the next thing it does, and the bags light that item up while you point.
    local function barButton(label, width, onClick, tipTitle, tipText, kind)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(width, 18)
        b:SetText(label)
        b.flowKind = kind
        -- (0.35.732) Long words are cut at the button's edge, never spill past it.
        local fs = b:GetFontString()
        if fs then
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", 6, 0); fs:SetPoint("RIGHT", -6, 0)
            fs:SetWordWrap(false)
        end
        -- (0.35.732) Shift or Ctrl + click: the item's link into your chat line, as anywhere in the game.
        b.flowAct = onClick
        b:SetScript("OnClick", function(self)
            H.Click(self, ns.hands.Shift(), ns.hands.Ctrl())
        end)
        -- (26.52.68) Alt + click: the price chart of the item it names; nothing is posted or bought.
        ns.priceChart.AltClick(b, function(self)
            local row = H.NextRow(self.flowKind)
            return row and row.id
        end)
        b:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_TOP")
            GameTooltip:AddLine(tipTitle, 1, 0.82, 0)
            local row = H.NextRow(self.flowKind)
            GameTooltip:AddLine(H.NextWords(self.flowKind, row, ns.auction and ns.auction.Money or nil), 0.4, 1, 0.4)
            -- (26.53.73) Post next: what it brings and costs, as on Sell's own Post buttons.
            local P = ns.posting
            local priced = self.flowKind == "post" and P.AtHouse() and P.AddCost(row)
            if self.flowKind == "post" then P.Over(self) end
            if not priced then GameTooltip:AddLine(tipText, 1, 1, 1, true) end
            if self.flowWhy then GameTooltip:AddLine(self.flowWhy, 1, 0.5, 0.5, true) end   -- (26.51.41: why it is greyed)
            local hint = ns.priceChart.ClickHint(self)
            if hint then GameTooltip:AddLine(hint, 0.4, 0.8, 1, true) end
            GameTooltip:Show()
            H.Light(row and row.id or nil)
            if self.flowKind == "post" and ns.postSent then ns.postSent.Hover(true) end   -- (26.52.35: Flow's look-ups leave the slot to your press)
        end)
        b:SetScript("OnLeave", function(self)
            GameTooltip:Hide(); H.Light(nil)
            ns.posting.Over(nil)
            if self.flowKind == "post" and ns.postSent then ns.postSent.Hover(false) end
        end)
        return b
    end
    -- (0.35.730) "I don't like how the Flow Auctions Buy tab now is on the far right": the three views
    -- side by side again.
    f.tabs.sum:SetPoint("TOPLEFT", 8, -27)
    f.tabs.sell:SetPoint("LEFT", f.tabs.sum, "RIGHT", 14, 0)
    f.tabs.buy:SetPoint("LEFT", f.tabs.sell, "RIGHT", 14, 0)
    f.tabs.market:SetPoint("LEFT", f.tabs.buy, "RIGHT", 14, 0)
    f.tabs.gold:SetPoint("LEFT", f.tabs.market, "RIGHT", 14, 0)
    f.postBar = barButton("Post next", H.BUTTON_W, function() H:PostNext() end, "Post next",
        "Lists the next thing from your bags at the price Flow would ask, the dearest first. One click an auction: the game takes a posting only from a click of yours.", "post")
    f.buyBar = barButton("Buy next", H.BUTTON_W, function() H:BuyNext("deal") end, "Buy next",
        "The best deal at Flow's last read, a click a step: look it up, buy, pay. Nothing is bought without your click, and never more than your share of gold for trading.", "deal")
    -- (26.53.173) Whose auction house this is and what it costs, at every house and in the same place on every view, both houses
    -- side by side when you point at it (HouseWords.lua). "We should indicate clearly which kind of auction house we're
    -- currently looking at, which fees are currently applicable."
    f.house = CreateFrame("Frame", nil, f)
    f.house:SetHeight(15)
    f.house:SetPoint("TOPLEFT", 10, -H.HOUSE_Y)
    f.house:SetPoint("TOPRIGHT", -10, -H.HOUSE_Y)
    f.house.text = f.house:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.house.text:SetAllPoints()
    f.house.text:SetJustifyH("LEFT")
    f.house.text:SetWordWrap(false)
    f.house:EnableMouse(true)
    ns.TipOnHover(f.house, function() return ns.houseWords.TipLines(f.house.row, ns.hands.Ctrl()) end)
    f.house:HookScript("OnEnter", function(self) ns.posting.Over(self) end)   -- (Ctrl pressed or let go: its tooltip again)
    f.house:HookScript("OnLeave", function() ns.posting.Over(nil) end)
    f.lines = {}
    for i = 1, H.LINES do
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", 10, -H.BAR_H - 2 - (i - 1) * 26)
        l:SetPoint("TOPRIGHT", i > 3 and -10 or -(H.BUTTON_W + 20), -H.BAR_H - 2 - (i - 1) * 26)   -- (room for the row's button)
        l:SetJustifyH("LEFT")
        f.lines[i] = l
    end
    -- (0.35.724) What a step of your route needs, bought here (a click a step). On its Summary row (0.35.730).
    f.next = barButton("Buy for my route", H.BUTTON_W, function() H:BuyNext("route") end, "Buy for my route",
        "What a step of your route needs from the auction house (the Deadly Blunderbuss for Warsong Supplies, say), at no more than Flow reckons it's worth. A click a step: look it up, buy, pay.", "route")
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT", 10, 12)
    f.status:SetPoint("RIGHT", f, "BOTTOMRIGHT", -10, 12)
    f.status:SetJustifyH("LEFT")
    f.status:SetWordWrap(false)
    -- (0.35.658) Both switches where they're used. "We had /flow trader on, is that different? ... is flow
    -- money a new window or in sell view?" Two commands with alike names, and neither on a window.
    f.checks = {}
    for i, c in ipairs(H.CHECKS) do
        local b = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        b:SetSize(22, 22)
        if i == 1 then b:SetPoint("BOTTOMLEFT", 8, 32) else b:SetPoint("LEFT", f.checks[i - 1].label, "RIGHT", 16, 0) end
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.label:SetPoint("LEFT", b, "RIGHT", 2, 0)
        b.label:SetText(c.label)
        b.def = c
        b:SetScript("OnClick", function(self) H.SetCheck(self.def, self:GetChecked() and true or false) end)
        b:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.def.label, 1, 0.82, 0)
            GameTooltip:AddLine(self.def.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.checks[i] = b
    end
    f:Hide()
    return f
end

-- The Summary's two switches: selling with your Flow key (MoneyMode.lua) and Flow Trader's deals.
H.CHECKS = {
    { key = "sell", label = "Sell with my Flow key (experimental)", command = "/flow money on | off",
      tip = "Your Flow key takes out what's for the auction house at the bank, and here posts the next thing at Flow's price, "
          .. "one press an auction. Off: Post next and Flow Banker wait for your clicks.",
      get = function() return ns.moneyMode ~= nil and ns.moneyMode.On() end,
      set = function(on) if ns.moneyMode then ns.moneyMode.Set(on) end end },
    { key = "buy", label = "Find deals to buy", command = "/flow trader on | off",
      tip = "Flow Trader says in chat when the auction house has something worth buying to resell, and the Buy view lists it. "
          .. "It never buys by itself: each purchase is your click there.",
      get = function() return ns.trader ~= nil and ns.trader.On() end,
      set = function(on) ns.db.trader = ns.db.trader or {}; ns.db.trader.off = (not on) or nil end },
}
function H.SetCheck(def, on)
    if not def then return end
    def.set(on)
    if not H.quiet then ns:Print(string.format("%s: %s (%s)", def.label, def.get() and "on" or "off", def.command)) end
    if frame and frame:IsShown() then H:Fill() end
end

-- (0.35.537) "It actually moved the bottom part of the Flow Auctions, not the entire thing ... Those
-- should be part of the same window": Ctrl + drag on a page moves the whole window. (The page itself
-- never moves: it has no place of its own.)
function H.PageDrag(f)
    if not (f and f.SetScript) or f.flowHubDrag then return end
    f.flowHubDrag = true
    if f.RegisterForDrag then f:RegisterForDrag("LeftButton") end
    f:SetScript("OnDragStart", function()
        if frame and ns.MoveKeyDown() and ns.MovableNow(frame) then frame:StartMoving() end   -- (26.51.47: in a fight too)
    end)
    f:SetScript("OnDragStop", function()
        if not frame then return end
        frame:StopMovingOrSizing()
        local a, _, b, x, y = frame:GetPoint()
        ns.db.ah.hubPoint = { a, b, x, y }
        if ns.screenChange then ns.screenChange.AfterDrag(frame) end   -- (0.35.547: the game keeps no copy of its own)
    end)
end

-- Pure: the window's height. pageH: the page under the bar (nil on the Summary: summaryH).
function H.HeightWith(pageH, summaryH)
    if not pageH then return summaryH end
    return H.BAR_H + pageH
end

-- One of the pages under the bar, the others put away. (0.35.920: a page is part of this frame and
-- lies inside it, under the bar: nothing of it overlaps the tabs, and no level is set by hand.)
local function dock(show, ...)
    for i = 1, select("#", ...) do
        local hide = select(i, ...)
        if hide and hide:IsShown() then hide:Hide() end
    end
    if show then
        H.PageDrag(show)
        show:ClearAllPoints()
        show:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -H.BAR_H)
        show:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -H.BAR_H)
        local was = show:IsShown()
        show:Show()
        -- (26.52.35) A page's buttons are fitted and checked when it comes up: they were only when the window opened, on
        -- the Summary, so "0 with words past their edges" never spoke of the Sell page's Ladder.
        if not was and ns.textFit then ns.textFit.SweepSoon(show, "Flow Auctions") end
    end
end
-- The pages (nil: not made yet). make: a view's key: its page is made inside this window
-- the first time. -> the Sell page, the Buy page, the Market page, the Gold page
function H.Pages(make)
    local P, T, M, GP = ns.posting, ns.trader, ns.market, ns.goldPlan
    if make == "gold" and frame then pcall(GP.Page, frame) end
    if make == "market" and frame and M and M.Page then pcall(M.Page, frame) end
    if make == "sell" and frame and P and P.Page then pcall(P.Page, frame) end
    if make == "buy" and frame and T and T.Page then pcall(T.Page, frame) end
    return P and P._Frame and P._Frame() or nil, T and T._Frame and T._Frame() or nil, M and M._Frame and M._Frame() or nil, GP and GP._Frame() or nil
end

-- (0.35.730) "There's 3 rows on the summary ... right across on the right side from 2 sell should be post
-- next. And on the right from 2 buy should be buy next. And then ... buy from my route should be on the
-- right of my route." On the Summary each button sits at the end of its row; on Sell and Buy, Post next
-- and Buy next are at the bar's right end, so they're there whatever you're doing.
-- away (26.53.53): the Gold view with no auction house open: neither button, nothing there can be posted or bought.
function H.Place(f, summary, away)
    f.postBar:SetShown(not away); f.buyBar:SetShown(not away)
    for _, b in ipairs({ f.postBar, f.buyBar, f.next }) do b:ClearAllPoints() end
    f.postBar:SetWidth(summary and H.BUTTON_W or H.BAR_BUTTON_W)
    f.buyBar:SetWidth(summary and H.BUTTON_W or H.BAR_BUTTON_W)
    if summary then
        for i, b in ipairs({ f.postBar, f.buyBar, f.next }) do b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -H.BAR_H - 2 - (i - 1) * 26 + 4) end
        f.next:Show()
    else
        f.buyBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -26)
        f.postBar:SetPoint("RIGHT", f.buyBar, "LEFT", -6, 0)
        f.next:Hide()
    end
end

-- The row a button would act on now. kind: "post", "deal" or "route".
function H.NextRow(kind)
    local P, T = ns.posting, ns.trader
    if kind == "post" then
        local ok, list = pcall(function() return P and P.Listed and P.Listed() or {} end)
        return H.NextToPost(ok and list or {})
    end
    if not T then return nil end
    local list = T.deals or {}
    if kind == "route" then
        local ok, needs = pcall(function() return T.Needs and T.Needs() or {} end)
        list = ok and needs or {}
    end
    return H.BuyRow(T.job, list)
end
-- Lights the item up in your bags (nil: none).
function H.Light(id)
    local B = ns.bagIcons
    if B and B.Highlight then pcall(B.Highlight, id) end
end

-- (26.53.36: one list for the page and the bar: P.Share.)
function H:Fill()
    if not frame then return end
    local P = ns.posting
    if H.view == "gold" then return H.FillNow() end   -- (it makes its own list, some rows a frame)
    if P and P.Share then return P.Share(H.FillNow) end
    return H.FillNow()
end
function H.FillNow()
    local f = frame
    local P, T = ns.posting, ns.trader
    local pf, tf, mf, gf = H.Pages(H.view)
    for key, tb in pairs(f.tabs) do
        if key == H.view then tb.text:SetTextColor(1, 0.82, 0) else tb.text:SetTextColor(0.6, 0.6, 0.6) end
    end
    local summary = H.view == "sum"
    local summaryH = H.BAR_H + 8 + H.LINES * 26 + H.CHECKS_H
    for _, l in ipairs(f.lines) do l:SetShown(summary) end
    H.Place(f, summary, H.view == "gold" and not (P and P.AtHouse and P.AtHouse()))
    f.status:SetShown(summary)
    for _, b in ipairs(f.checks or {}) do
        b:SetShown(summary)
        b:SetChecked(b.def.get() and true or false)
    end
    if H.view == "sell" then
        if pf then pcall(P.Fill, P) end
        dock(pf, tf, mf, gf)
        f:SetHeight(H.HeightWith(pf and pf:GetHeight() or 0, summaryH))
    elseif H.view == "buy" then
        if tf then pcall(T.Fill, T) end
        dock(tf, pf, mf, gf)
        f:SetHeight(H.HeightWith(tf and tf:GetHeight() or 0, summaryH))
    elseif H.view == "market" then
        if mf then pcall(ns.market.Fill) end
        dock(mf, pf, tf, gf)
        f:SetHeight(H.HeightWith(mf and mf:GetHeight() or 0, summaryH))
    elseif H.view == "gold" then
        dock(gf, pf, tf, mf)
        f:SetHeight(H.HeightWith(gf and gf:GetHeight() or 0, summaryH))
        if gf then pcall(ns.goldPlan.Fill) end
        H.PaintHouse(f.house.row)
        return H.PaintButtons(true)   -- (what's next to post is named once the list is made: GP.Look)
    else
        dock(nil, pf, tf, mf, gf)
        f:SetHeight(summaryH)
        local okS, sell = pcall(function() return P and P.Listed and P.Listed() or {} end)
        local okN, needs = pcall(function() return T and T.Needs and T.Needs() or {} end)
        local atHouse = P and P.AtHouse and P.AtHouse() or false
        local lines = H.SumLines(okS and sell or {}, T and T.deals or {}, okN and needs or {}, atHouse,
            ns.auction and ns.auction.Money or nil, H.HouseLines())
        for i, l in ipairs(f.lines) do l:SetText(lines[i] or "") end
    end
    H.PaintButtons()
end

-- (0.35.724) Pure: the row a buy button works on: the one Flow Trader is in the middle of buying (if it's
-- of this list), else the list's first. job: T.job; list: the deals or the route's needs.
function H.BuyRow(job, list)
    if job then
        for _, r in ipairs(list or {}) do if r.id == job.id then return r end end
    end
    return list and list[1] or nil
end
-- Pure: a buy button's words and whether it can be pressed. label, ok: T.Button's; first: its idle words.
function H.BuyWords(row, label, ok, first)
    if not row then return first .. " (none)", false end
    if label == "Buy" then return first, ok and true or false end
    return label, ok and true or false
end
-- Pure (26.51.41): the row a buy button names, with the price that goes with its words: what Flow found
-- once it's looked (job.cost), none beside "Pay 7s" (the sum is in the words already).
function H.LabelRow(row, job, label)
    if not row then return nil end
    local out = { id = row.id, name = row.name, count = row.count, qty = row.kind == "route" and row.qty or nil, cost = row.cost, price = row.price, each = row.each }
    if type(label) == "string" and label:find("^Pay ") then out.cost, out.price, out.each = nil, nil, nil
    elseif job and job.id == row.id and job.cost then out.cost = job.cost end
    return out
end
-- Pure (26.51.41): where a purchase stands, after a press, in words.
function H.StageWords(job)
    if not job then return "bought: it comes by mail" end
    local s = job.stage
    if s == "search" then return "looking it up (first in line)" end
    if s == "ready" then return job.commodity and string.format("%d found: press again to ask the price", job.qty or 0) or "found: press again to buy the next" end
    if s == "quoting" then return "asking the game its price" end
    if s == "quoted" then return "press Pay to pay" end
    if s == "paying" then return "paying" end
    return tostring(s)
end
-- An item's link in its quality's colour (nil while the game loads it: then its name).
function H.LinkOf(id)
    local T = ns.trader
    if T and T.LinkOf then return T.LinkOf(id) end
    return nil
end
-- A link into the chat line: into the one being typed, else a new one opened with it.
function H.InsertLink(link)
    if not link then return false end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return true end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(link) return true end
    return false
end
-- A click on one of the buttons. shift, ctrl: the keys held. -> what it did ("link", "act", or nil)
function H.Click(btn, shift, ctrl)
    if H.ClickKind(shift, ctrl) == "link" then
        local row = H.NextRow(btn.flowKind)
        local link = row and (H.LinkOf(row.id) or row.link)
        return (link and H.InsertLink(link)) and "link" or nil
    end
    if btn.flowAct then btn.flowAct() return "act" end
    return nil
end

-- The bar's buttons and the Summary's, as things stand. buying (26.53.36): only the buy buttons (Flow Trader's steps
-- redraw them as the game's slot comes and goes, which is twice a post; the Post button needs the whole list).
function H.PaintButtons(buying)
    if not frame then return end
    if not buying then H.PaintNext() end
    H.PaintBuy()
end
-- row: the next thing to post: the line says its deposit. (Before this visit's prices are read, the list's first.)
function H.PaintHouse(row)
    frame.house.row = row
    frame.house.text:SetText(ns.houseWords.Line(row))
end
function H.PaintNext()
    local f, P = frame, ns.posting
    local atHouse = P and P.AtHouse and P.AtHouse() or false
    local okS, sell = pcall(function() return P and P.Listed and P.Listed() or {} end)
    local first = H.NextToPost(okS and sell or {})
    H.PaintHouse(first or okS and sell[1] or nil)
    -- (26.52.9) Greyed while nothing's price is this visit's read yet (each row says "reading price...").
    local live = first ~= nil and not (P and P.RowLive and not (P.RowLive(first) or P.AsksOnPost(first)))
    local typed = first and first.noPrice and P.Live(first) == "ok"   -- (26.53.24: one you picked that nobody lists)
    local waits = ns.postSent and ns.postSent.Waiting()   -- (26.52.35: a post on its way)
    f.postBar.flowWaits = waits and true or nil
    f.postBar.flowLive = atHouse and live
    f.postBar:SetEnabled(atHouse and live and not waits)
    f.postBar.flowWhy = (atHouse and typed) and string.format("No auction price seen for %s: type yours in its row on Sell.", tostring(first.name))
        or (atHouse and first and not live) and "Reading prices: Post waits for this visit's price of each (the bar above shows how far)."
        or waits and ("Not now: " .. waits .. ".") or nil
    -- (0.35.732) The item it lists, as a link in its colour, and the price in coins.
    f.postBar:SetText(first and H.ItemLabel("post", "Post", first, H.LinkOf(first.id)) or "Post next")
end
function H.PaintBuy()
    local f, P, T = frame, ns.posting, ns.trader
    local atHouse = P and P.AtHouse and P.AtHouse() or false
    local has = (T and T.Has) and select(2, pcall(T.Has)) or {}
    if type(has) ~= "table" then has = {} end
    if T and T.SlotReady then has.slot = T.SlotReady() end
    local function paint(btn, list, idle)
        local row = H.BuyRow(T and T.job, list)
        local label, ok, why = "Buy", has.search, nil
        if row and T and T.Button then label, ok, why = T.Button(T.job, row.id, has, atHouse, row.kind == "route" and T.DearOf and T.DearOf(row.id) or nil) end
        local words, can = H.BuyWords(row, label, ok, idle)
        if row then words = H.ItemLabel("buy", label == "Buy" and "Buy" or label, H.LabelRow(row, T and T.job, label), H.LinkOf(row.id)) end
        btn:SetText(words)
        btn:SetEnabled(atHouse and can)
        -- (26.51.41) Greyed: the reason, in its tooltip.
        btn.flowWhy = not (atHouse and can) and row and (why or (not atHouse and "Open the auction house first.") or nil) or nil
    end
    paint(f.buyBar, T and T.deals or {}, "Buy next")
    local okN, needs = pcall(function() return T and T.Needs and T.Needs() or {} end)
    paint(f.next, okN and needs or {}, "Buy for my route")
end

-- A buy button pressed: the next step of buying its row (Flow Trader's own clicks: look up, buy, pay).
function H:BuyNext(kind)
    local T = ns.trader
    if not (T and T.Click) then return false end
    local list = kind == "route" and (T.Needs and T.Needs() or {}) or (T.deals or {})
    local row = H.BuyRow(T.job, list)
    if not row then return false end
    local ok, why = T:Click(row)
    if frame then
        -- (26.51.41: what happens now, or the press's own reason: "not now (... Flow not reading prices)" was
        -- said for every refusal, whatever it was.)
        frame.status:SetText(ok and string.format("|cff66ff66%s: %s|r", tostring(row.name), H.StageWords(T.job))
            or ("|cffff7070" .. tostring(row.name) .. ": " .. tostring(why or "not now") .. "|r"))
    end
    if C_Timer then C_Timer.After(0.6, function() if frame and frame:IsShown() then pcall(H.PaintButtons, true) end end) end
    return ok
end

function H:PostNext()
    local P = ns.posting
    if not (P and P.List and P.Click) then return false end
    local row = H.NextToPost(P.List())
    if not row then return false end
    -- (26.52.35: it says what came of it here too, through H.Say: "Posting...", then "Posted" once it's up.)
    local ok, why = P:Click(row)
    if not ok and C_Timer then C_Timer.After(1, function() if frame and frame:IsShown() then H:Fill() end end) end
    return ok, why
end
function H.Say(text) if frame then frame.status:SetText(text) end end
-- (26.52.35) The bar's Post button while a post is on its way (why: PostSent.lua PS.Waiting's words; nil: none is).
function H.PaintPost(why)
    if not frame then return end
    if not why then
        -- (26.53.36: live again as it was; what it lists next comes with the list, a moment later.)
        if frame.postBar.flowWaits then
            frame.postBar.flowWaits, frame.postBar.flowWhy = nil, nil
            frame.postBar:SetEnabled(frame.postBar.flowLive or false)
        end
        return
    end
    frame.postBar.flowWaits = true
    frame.postBar:SetEnabled(false)
    frame.postBar.flowWhy = "Not now: " .. why .. "."
end

-- Opens it on a view ("sum" when none is named).
function H:Show(view)
    frame = frame or build()
    local known = false
    for _, v in ipairs(H.VIEWS) do if v.key == view then known = true end end
    H.view = known and view or "sum"
    frame:Show()
    H:Fill()
    if ns.postPick then ns.postPick.Opened() end
end
function H:Hide()
    H.Light(nil)
    local pf, tf, mf, gf = H.Pages()
    if pf then pf:Hide() end
    if tf then tf:Hide() end
    if mf then mf:Hide() end
    if gf then gf:Hide() end
    if frame then frame:Hide() end
end
function H.IsOpen() return frame ~= nil and frame:IsShown() end
-- (0.35.920) For the tests: opening the Sell or Buy list opens this window. -> a function that puts it
-- back as it was (open on its view, or shut).
function H.Keep()
    local open, view = H.IsOpen(), H.view
    return function()
        if open then pcall(H.Show, H, view) else pcall(H.Hide, H) end
    end
end
function H._FrameForTests() return frame end
function H:Toggle()
    if H.IsOpen() then H:Hide() else H:Show("sum") end
end
H._Frame = function() return frame end

-- (0.35.724) Flow Trader's steps answer later (a lookup's results, a price quoted): its own redraw repaints
-- the bar's buy buttons too, so they always say the next step.
do
    local T = ns.trader
    if T and T.Fill and not T.flowHubWrapped then
        local fill = T.Fill
        T.Fill = function(self, ...)
            local r = fill(self, ...)
            if H.IsOpen() then pcall(H.PaintButtons, true) end
            return r
        end
        T.flowHubWrapped = true
    end
end
ns:On("AUCTION_HOUSE_CLOSED", function() if frame then H:Hide() end end)
-- (What's in your bags changed, or a read came in: the Summary follows.)
-- (26.53.36: the Sell page too, and a moment later, some rows a frame: the Summary's own list was 168 ms at worst.)
-- (26.53.53: with Gold left open on the way there, Post next and Buy next come back.)
ns:On("AUCTION_HOUSE_SHOW", function() if H.IsOpen() and H.view == "gold" then H:Fill() end end)
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "AUCTION_HOUSE_SHOW" }) do
    ns:On(ev, function() if H.IsOpen() and (H.view == "sum" or H.view == "sell") and ns.posting then ns.posting.RefreshSoon(ns.posting.SETTLE_AFTER) end end)
end
