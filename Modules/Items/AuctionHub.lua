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
-- with three views, as Flow Banker has:
--   Summary  what there is to sell and to buy, in a few lines, and "Post
--            next": each click lists the next thing, the dearest first. (One
--            click an auction: the game takes a posting only from a click of
--            yours, so "all in one go" is one button pressed a few times.)
--   Sell     the list of what Flow would post, with a button for each (the
--            window that was "Flow Auctions")
--   Buy      listings worth buying, a button for each (it was "Flow Trader")
-- The Sell and Buy lists are the same windows as before, docked under the
-- bar; this file only shows one of them at a time. Buying stays a click per
-- purchase on its own view: nothing on the Summary spends your gold.

local _, ns = ...
local H = {}
ns.auctionHub = H

H.ICON = "Interface\\Icons\\INV_Misc_Coin_01"
H.VIEWS = {
    { key = "sum", label = "Summary" },
    { key = "sell", label = "Sell" },
    { key = "buy", label = "Buy" },
}
H.view = "sum"
H.WIDTH, H.LINES = 680, 5   -- (0.35.528: as wide as Flow Trader's table, docked under it)
H.CHECKS_H = 26             -- (0.35.658) room for the Summary's two switches

-- Pure: the Summary's lines.
--   sell: P.List's rows ({ count, each }); deals: the Trader's ({ gain, cost });
--   needs: what your route needs from here ({ ... }); atHouse: it's open
function H.SumLines(sell, deals, needs, atHouse, money)
    money = money or ns.Money
    local out = {}
    local n, total = 0, 0
    for _, r in ipairs(sell or {}) do
        n = n + 1
        total = total + (r.each or 0) * (r.count or 1)
    end
    if n > 0 then
        out[#out + 1] = string.format("|cff66ccffTo sell:|r %d thing(s) from your bags, about %s in all. %s", n, money(math.floor(total)),
            atHouse and "Post next lists them one click at a time; Sell shows each." or "At an auction house, Post next lists them.")
    else
        out[#out + 1] = "|cff66ccffTo sell:|r nothing in your bags is for the auction house."
    end
    local d, gain, cost = 0, 0, 0
    for _, r in ipairs(deals or {}) do
        d = d + 1
        gain, cost = gain + (r.gain or 0), cost + (r.cost or 0)
    end
    if d > 0 then
        out[#out + 1] = string.format("|cffffd100To buy:|r %d listing(s) worth buying at Flow's last read: %s to spend, about +%s. Buy shows each; every purchase is your click there.",
            d, money(math.floor(cost)), money(math.floor(gain)))
    else
        out[#out + 1] = "|cffffd100To buy:|r no listing worth buying at Flow's last read."
    end
    if #(needs or {}) > 0 then
        out[#out + 1] = string.format("|cff33e64dFor your route:|r %d thing(s) a step needs can be bought here (Buy lists them first).", #needs)
    end
    return out, n, d
end

-- Pure: the next thing "Post next" lists: the first row (the dearest), or nil.
function H.NextToPost(sell) return sell and sell[1] or nil end

local frame
local function parts()
    local P, T = ns.posting, ns.trader
    return P, T, P and P._Frame and P._Frame() or nil, T and T._Frame and T._Frame() or nil
end

local function build()
    local f = CreateFrame("Frame", "FlowAuctionHub", UIParent)
    f:SetSize(H.WIDTH, 56 + H.LINES * 26)
    f:SetFrameStrata("DIALOG")
    ns.db.ah = ns.db.ah or {}
    local p = ns.db.ah.hubPoint
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -140) end
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Auctions", H.ICON)
    f:EnableMouse(true)
    ns:MakeMovable(f, setmetatable({}, { __newindex = function(_, key, v)
        if key == "point" then ns.db.ah.hubPoint = v end end }), true)
    tinsert(UISpecialFrames, "FlowAuctionHub")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() H:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    -- The views, as words under the title: the one showing is gold (as Flow Banker's).
    f.tabs = {}
    for i, v in ipairs(H.VIEWS) do
        local tb = CreateFrame("Button", nil, f)
        tb.text = tb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tb.text:SetPoint("LEFT")
        tb.text:SetText(v.label)
        tb:SetSize(math.max(30, (tb.text:GetStringWidth() or 60)), 16)
        if i == 1 then tb:SetPoint("TOPLEFT", 8, -27) else tb:SetPoint("LEFT", f.tabs[H.VIEWS[i - 1].key], "RIGHT", 14, 0) end
        tb:SetScript("OnClick", function() H:Show(v.key) end)
        f.tabs[v.key] = tb
    end
    f.lines = {}
    for i = 1, H.LINES do
        local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", 10, -50 - (i - 1) * 26)
        l:SetPoint("TOPRIGHT", -10, -50 - (i - 1) * 26)
        l:SetJustifyH("LEFT")
        f.lines[i] = l
    end
    f.next = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.next:SetSize(150, 22)
    f.next:SetPoint("BOTTOMRIGHT", -10, 8)
    f.next:SetScript("OnClick", function() H:PostNext() end)
    f.next:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Post next", 1, 0.82, 0)
        GameTooltip:AddLine("Lists the next thing from your bags at the price Flow would ask, the dearest first. One click an auction: the game takes a posting only from a click of yours.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.next:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT", 10, 12)
    f.status:SetPoint("RIGHT", f.next, "LEFT", -8, 0)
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

-- A list's own title bar and close button, on or off (0.35.471: "it's just
-- weird that you have the titles underneath it ... those extra headers should
-- go away"). Docked, the bar above is its title and its close button.
function H.Bare(f, bare)
    if not f then return end
    if f.head then f.head:SetShown(not bare) end
    if f.closeButton then f.closeButton:SetShown(not bare) end
    f.flowDocked = bare and true or nil
    H.DockDrag(f, bare)
end
-- While a list is docked, Ctrl + drag on it moves the whole Flow Auctions
-- window (0.35.537: "it actually moved the bottom part of the Flow Auctions,
-- not the entire thing ... Those should be part of the same window"). Its own
-- drag (it moved itself, away from the bar) comes back when it's undocked.
function H.DockDrag(f, docked)
    if not (f and f.GetScript and f.SetScript) then return end
    if docked then
        if not f.flowOwnDrag then f.flowOwnDrag = { start = f:GetScript("OnDragStart"), stop = f:GetScript("OnDragStop") } end
        f:SetScript("OnDragStart", function()
            if frame and ns.MoveKeyDown() then frame:StartMoving() end
        end)
        f:SetScript("OnDragStop", function()
            if not frame then return end
            frame:StopMovingOrSizing()
            local a, _, b, x, y = frame:GetPoint()
            ns.db.ah.hubPoint = { a, b, x, y }
            if ns.screenChange then ns.screenChange.AfterDrag(frame) end   -- (0.35.547: the game keeps no copy of its own)
        end)
    elseif f.flowOwnDrag then
        f:SetScript("OnDragStart", f.flowOwnDrag.start)
        f:SetScript("OnDragStop", f.flowOwnDrag.stop)
        f.flowOwnDrag = nil
    end
end
-- Pure: how far a docked list is pulled up under the bar: by its title bar's
-- height, so the strip where its title was is covered and no gap shows.
function H.DockOffset(titleHeight) return (titleHeight or 0) end

-- One of the two lists under the bar, the other put away.
local function dock(show, hide)
    if hide then
        if hide:IsShown() then hide:Hide() end
        H.Bare(hide, false)
    end
    if show then
        H.Bare(show, true)
        show:ClearAllPoints()
        show:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, H.DockOffset(ns.theme.TITLE_H))
        show:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, H.DockOffset(ns.theme.TITLE_H))
        -- (The bar lies over the strip where the list's title was.)
        frame:SetFrameLevel((show:GetFrameLevel() or 1) + 20)
    end
end

function H:Fill()
    local f = frame
    if not f then return end
    local P, T, pf, tf = parts()
    for key, tb in pairs(f.tabs) do
        if key == H.view then tb.text:SetTextColor(1, 0.82, 0) else tb.text:SetTextColor(0.6, 0.6, 0.6) end
    end
    local summary = H.view == "sum"
    f:SetHeight(summary and (56 + H.LINES * 26 + H.CHECKS_H) or 48)
    for _, l in ipairs(f.lines) do l:SetShown(summary) end
    f.next:SetShown(summary)
    f.status:SetShown(summary)
    for _, b in ipairs(f.checks or {}) do
        b:SetShown(summary)
        b:SetChecked(b.def.get() and true or false)
    end
    if H.view == "sell" then
        if P and P.Open then pcall(P.Open, P) end
        pf = P and P._Frame and P._Frame() or nil
        dock(pf, tf)
    elseif H.view == "buy" then
        if T and T.Show then pcall(T.Show, T) end
        tf = T and T._Frame and T._Frame() or nil
        dock(tf, pf)
    else
        dock(nil, pf); dock(nil, tf)
        local okS, sell = pcall(function() return P and P.List and P.List() or {} end)
        local okN, needs = pcall(function() return T and T.Needs and T.Needs() or {} end)
        local atHouse = P and P.AtHouse and P.AtHouse() or false
        local lines, n = H.SumLines(okS and sell or {}, T and T.deals or {}, okN and needs or {}, atHouse,
            ns.auction and ns.auction.Money or nil)
        for i, l in ipairs(f.lines) do l:SetText(lines[i] or "") end
        f.next:SetEnabled(atHouse and n > 0)
        f.next:SetText(atHouse and "Post next" or "At an auction house")
    end
end

function H:PostNext()
    local P = ns.posting
    if not (P and P.List and P.Click) then return false end
    local row = H.NextToPost(P.List())
    if not row then return false end
    local ok, why = P:Click(row)
    if frame then
        frame.status:SetText(ok and string.format("|cff66ff66Posted %d x %s.|r", row.count or 1, tostring(row.name))
            or ("|cffff7070" .. tostring(row.name) .. ": " .. tostring(why) .. "|r"))
    end
    if C_Timer then C_Timer.After(1, function() if frame and frame:IsShown() then H:Fill() end end) end
    return ok, why
end

-- Opens it on a view ("sum" when none is named).
function H:Show(view)
    frame = frame or build()
    local known = false
    for _, v in ipairs(H.VIEWS) do if v.key == view then known = true end end
    H.view = known and view or "sum"
    frame:Show()
    H:Fill()
end
function H:Hide()
    local _, _, pf, tf = parts()
    -- (Put away with their own titles back on: opened by themselves they're whole windows.)
    if pf then pf:Hide(); H.Bare(pf, false) end
    if tf then tf:Hide(); H.Bare(tf, false) end
    if frame then frame:Hide() end
end
function H.IsOpen() return frame ~= nil and frame:IsShown() end
function H._FrameForTests() return frame end
function H:Toggle()
    if H.IsOpen() then H:Hide() else H:Show("sum") end
end
H._Frame = function() return frame end

ns:On("AUCTION_HOUSE_CLOSED", function() if frame then H:Hide() end end)
-- (What's in your bags changed, or a read came in: the Summary follows.)
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "AUCTION_HOUSE_SHOW" }) do
    ns:On(ev, function() if H.IsOpen() and H.view == "sum" then pcall(H.Fill, H) end end)
end
