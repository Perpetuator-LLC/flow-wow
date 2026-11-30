-- Flow Auctions: post what Flow marks for the auction house, a click an item.
--
-- "Can we get it to auto-post my AH items? If they don't sell after some
-- time, where the fees are going to cost us more than just vendoring, it
-- handles that too and switches it to a vendor item with a note." (0.35.214)
--
-- The game wants a click of yours for every auction (its posting calls only
-- work from a key or mouse press), so it can't be fully automatic. What Flow
-- does: at the auction house a small window lists the items Flow marks
-- "auction house" (Disposition.lua: a price Flow has seen that beats the
-- vendor), each with the price it would ask and the deposit. "Post" on a
-- row, or "Post next" at the bottom, puts that one up: every one of that
-- item in your bags, at one silver under the cheapest buyout Flow last saw
-- (the game takes whole silver only), for the time you pick.
--
-- Giving up: Flow counts the deposits each item has cost you. A deposit is
-- lost when an auction runs out unsold ("Your auction of X has expired").
-- Once the deposits lost on an item reach what the auction house would have
-- earned over the vendor, Flow stops marking it for the auction house: it
-- becomes "sell", with the reason "didn't sell at auction N times (deposits
-- ...)". A sale ("A buyer has been found...") wipes the count.
--
-- Nothing is posted without your click. /flow auctions lists it all.

local _, ns = ...
local A = ns.api
local P = {}
ns.posting = P

P.UNDERCUT = 100            -- one silver under the cheapest seen
P.MIN = 100                 -- the game takes whole silver: nothing under one
P.CUT = 0.05                -- the house's cut of a sale, until your sale letters say (P.Cut)
-- The cut your sale letters show (Ledger.lua, 0.35.524: 15% on 13 of 14).
function P.Cut()
    local L = ns.ledger
    local ok, c = pcall(L and L.Cut or function() return P.CUT end)
    return ok and tonumber(c) or P.CUT
end
-- Pure: what posting `count` at `each` earns over selling them to a vendor,
-- after the house's cut. A deposit comes back with a sale; it's lost only
-- when the auction comes back unsold (P.Verdict counts those).
function P.Gain(each, vendor, count, cut)
    return ((each or 0) * (1 - (cut or P.CUT)) - (vendor or 0)) * (count or 1)
end
P.ROWS = 10
P.DURATIONS = { { 1, "12 h" }, { 2, "24 h" }, { 3, "48 h" } }

ns:OnLoad(function(saved)
    saved.ah = saved.ah or {}
    saved.ah.posts = saved.ah.posts or {}
end)
local function posts() return ns.db.ah.posts end
local CA = C_AuctionHouse

-------------------------------------------------------------------------------
-- Things worth under a silver each (0.35.471)
-------------------------------------------------------------------------------
-- "I go to the auctioneer, and it's not telling me to sell my Light Leather
-- and my Medium Leather, even though that's what the icon is and that's what
-- the tooltip says ... when I'm at the auctioneer, it doesn't try to do
-- anything. So something's disconnected there."
-- It was: Flow marks every material you don't need for the auction house,
-- whatever it's worth, and this list left out anything Flow had seen under a
-- silver each (Light Leather 33c, Medium Leather 90c, Silverleaf 19c), on the
-- belief that the game takes whole silver only. Those listings exist, so
-- somebody posts them. Whether this client takes such a price from Flow isn't
-- known, so Flow now tries, and goes by the game's answer:
--   * such a thing is listed at 5% under what Flow saw, in copper;
--   * after the first one is posted Flow looks at your bags: gone means the
--     game takes copper prices (ns.db.ah.copper = true, and that's that);
--     still there, or an error, means it doesn't (= false);
--   * once it's known not to, such things aren't listed, don't count towards
--     a trip to the auction house, and are marked for a vendor (Disposition.lua
--     D.MaterialVerdict), so the marks, the tooltip and this list agree.
P.COPPER_UNDER = 0.95
function P.Copper() return ns.db and ns.db.ah and ns.db.ah.copper end
function P.AllowCopper() return P.Copper() ~= false end
-- Pure: what the game's answer was. before, after: how many you carried
-- before the post and a moment after; failed: the call itself errored;
-- known: what was known already. -> true | false
function P.CopperVerdict(before, after, failed, known)
    if known ~= nil then return known end
    if failed then return false end
    return (after or 0) < (before or 0)
end

-- Pure: the price each to ask, in whole silver: `undercut` under what Flow
-- last saw, never under one silver. nil: no price seen, or it's worth under
-- a silver each (the game won't take copper prices).
--   allowCopper (0.35.471): a thing worth under a silver each is asked at 5%
--   under what Flow saw, in copper (P.AllowCopper: until the game has refused one).
function P.Price(seen, undercut, min, allowCopper)
    seen = tonumber(seen)
    min = min or P.MIN
    if not seen or seen <= 0 then return nil end
    if seen < min then
        if not allowCopper then return nil end
        return math.max(1, math.floor(seen * P.COPPER_UNDER))
    end
    local ask = math.floor((seen - (undercut or P.UNDERCUT)) / 100) * 100
    if ask < min then ask = math.floor(seen / 100) * 100 end
    return math.max(min, ask)
end

-- Pure: keep posting, or give up? each: the price asked; vendor: the
-- vendor's price each; count: how many; lost: deposits lost on unsold
-- auctions of this item so far; deposit: the next one.
--   -> "post" or "vendor", and the gain over vendoring that's still there.
function P.Verdict(each, vendor, count, lost, deposit, cut)
    local gain = P.Gain(each, vendor, count, cut)
    local left = gain - (lost or 0) - (deposit or 0)
    if left <= 0 then return "vendor", left end
    return "post", left
end

-- Pure: the game's "sold" or "expired" line -> "sold" | "expired", item name.
-- soldFmt / expiredFmt: the game's own texts with %s for the item.
function P.Parse(msg, soldFmt, expiredFmt)
    if type(msg) ~= "string" then return nil end
    local function try(fmt)
        if type(fmt) ~= "string" then return nil end
        local pat = "^" .. fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$"
        return msg:match(pat)
    end
    local name = try(soldFmt)
    if name then return "sold", name end
    name = try(expiredFmt)
    if name then return "expired", name end
    return nil
end

-- Has Flow given up on this item at the auction house? -> true, why.
function P.GaveUp(id)
    local rec = id and ns.db and ns.db.ah and ns.db.ah.posts and ns.db.ah.posts[id]
    if not (rec and rec.gaveUp) then return false end
    local money = ns.Money
    return true, string.format("didn't sell at auction %d time(s) (deposits %s)", rec.expired or 0, money(rec.lost or 0))
end

-- Pure: one more outcome on an item's record. gain: what the auction house
-- would have earned over the vendor for that auction (nil: unknown).
function P.Note(rec, what, deposit, gain)
    rec = rec or {}
    if what == "posted" then
        rec.posted = (rec.posted or 0) + 1
        rec.lastDeposit = deposit or 0
        rec.lastGain = gain
    elseif what == "expired" then
        rec.expired = (rec.expired or 0) + 1
        rec.lost = (rec.lost or 0) + (rec.lastDeposit or 0)
        if rec.lastGain and rec.lost >= rec.lastGain then rec.gaveUp = true end
    elseif what == "sold" then
        rec.expired, rec.lost, rec.gaveUp = 0, 0, nil
    end
    return rec
end

-------------------------------------------------------------------------------
-- What to post right now
-------------------------------------------------------------------------------
function P.Duration()
    local d = tonumber(ns.db.ah.duration)
    return (d == 1 or d == 3) and d or 2
end

-- Pure: is it worth posting at all? Only when the price Flow would ask, less
-- the house's cut, beats the vendor (0.35.524: Long Tail Feather, Medium
-- Hide, Small Lustrous Pearl, Flask of Oil, Sharp Claw and Flint and Tinder
-- were posted at a loss: the price Flow saw beat the vendor, but not the
-- silver under it Flow asked, after a cut three times what Flow reckoned).
function P.Beats(each, vendor, count, cut)
    return P.Gain(each, vendor, count, cut) > 0
end

-- Pure: the price to ask for something you hold from a Flow Trader resale buy
-- (0.35.529). "Rusted Chain Boots" were bought at 11s 11c each and posted at
-- 10s: Flow asks a silver under the cheapest it last saw, and the cheapest it
-- had seen were the very ones you'd just bought. Now never under the price
-- the deal counted on (h.resale), nor under what it cost you once the house
-- has its cut, in whole silver as P.Price asks.
--   each: the usual ask (nil: none); h: Ledger's L.Holding (nil: not a resale buy)
--   -> the price to ask, and "resale" when it was raised
function P.ResaleAsk(each, h, cut, min)
    if not h then return each, nil end
    local floor = 0
    if tonumber(h.each) and h.each > 0 then floor = math.ceil(h.each / (1 - (cut or P.CUT))) end
    if tonumber(h.resale) then floor = math.max(floor, h.resale) end
    if floor >= (min or P.MIN) then floor = math.ceil(floor / 100) * 100 end
    if floor > 0 and (not each or floor > each) then return floor, "resale" end
    return each, nil
end

-- Rows: { id, name, count, each (the price asked), seen, vendor, gain }.
-- skipped: when given, filled with the rows left out ({ name, gain }).
function P.List(skipped)
    local D = ns.disposition
    if not (D and D.Inventory) then return {} end
    local ok, rows = pcall(D.Inventory, D)
    if not ok or type(rows) ~= "table" then return {} end
    local out, cut = {}, P.Cut()
    for _, r in ipairs(rows) do
        local each = (r.action == "ah") and P.Price(r.ah, nil, nil, P.AllowCopper()) or nil
        -- (0.35.529) Bought to resell: never posted under what it was bought to fetch.
        local raised
        if r.action == "ah" and ns.ledger and ns.ledger.Holding then
            local okH, h = pcall(ns.ledger.Holding, r.name)
            if okH and h then each, raised = P.ResaleAsk(each, h, cut) end
        end
        if each and r.id and not r.bound then
            local row = { id = r.id, name = r.name, count = r.count or 1, each = each, seen = r.ah, vendor = r.sell or 0, resale = raised and true or nil }
            row.gain = P.Gain(row.each, row.vendor, row.count, cut)
            if P.Beats(row.each, row.vendor, row.count, cut) then out[#out + 1] = row
            elseif skipped then skipped[#skipped + 1] = row end
        end
    end
    table.sort(out, function(a, b) return a.each * a.count > b.each * b.count end)
    return out
end

local function locate(id)
    local found
    ns.disposition:EachBagItem(function(bag, slot, link)
        if not found and tonumber(link:match("item:(%d+)")) == id then found = { bag, slot } end
    end)
    if not (found and ItemLocation and ItemLocation.CreateFromBagAndSlot) then return nil end
    return ItemLocation:CreateFromBagAndSlot(found[1], found[2])
end

local open = false
function P.AtHouse() return open end

-- The deposit for a row (nil: the game won't say yet).
function P.Deposit(row, loc, commodity)
    if not CA then return nil end
    local ok, d
    if commodity and CA.CalculateCommodityDeposit then ok, d = pcall(CA.CalculateCommodityDeposit, row.id, P.Duration(), row.count)
    elseif loc and CA.CalculateItemDeposit then ok, d = pcall(CA.CalculateItemDeposit, loc, P.Duration(), row.count) end
    return ok and tonumber(d) or nil
end

-- Posts one row. Only from your click, at an open auction house.
-- -> true, or false and why.
function P:Post(row)
    if not open then return false, "open the auction house first" end
    if not (CA and CA.PostItem and CA.GetItemCommodityStatus) then return false, "this client has no posting calls" end
    local loc = locate(row.id)
    if not loc then return false, "it isn't in your bags any more" end
    if CA.IsSellItemValid then
        local okV, valid = pcall(CA.IsSellItemValid, loc, false)
        if okV and valid == false then return false, "the auction house won't take it" end
    end
    local okS, status = pcall(CA.GetItemCommodityStatus, loc)
    status = okS and tonumber(status) or 0
    if status == 0 then return false, "the game is still loading it: click again in a moment" end
    local commodity = status == 2
    local deposit = P.Deposit(row, loc, commodity)
    -- (A price under a silver: the game's answer is learned from this one. Above.)
    local copper = row.each % 100 ~= 0
    local before = copper and ns.api.Count and ns.api.Count(row.id) or nil
    local ok, needs
    -- (P.posting: Flow's own post, which keeps itself in the ledger below with its real
    -- deposit; Experiments.lua notes the posts made in the game's window too.)
    P.posting = true
    if commodity then ok, needs = pcall(CA.PostCommodity, loc, P.Duration(), row.count, row.each)
    else ok, needs = pcall(CA.PostItem, loc, P.Duration(), row.count, nil, row.each) end
    P.posting = nil
    if copper and P.Copper() == nil then
        local function settle(failed)
            local took = P.CopperVerdict(before, ns.api.Count and ns.api.Count(row.id) or 0, failed, P.Copper())
            ns.db.ah.copper = took
            ns:Log("ah", string.format("a price under a silver (%s at %dc): the game %s", tostring(row.name), row.each, took and "took it" or "didn't take it"))
            if not took then
                ns:Print("This auction house didn't take a price under a silver. Flow now marks things worth less than a silver each for a vendor.")
            end
            if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
            if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
        end
        if not ok then settle(true) elseif C_Timer then C_Timer.After(2.5, function() pcall(settle, false) end) end
    end
    if not ok then
        ns:Log("ah", "post failed: " .. tostring(row.name) .. ": " .. tostring(needs))
        return false, "the game refused: " .. tostring(needs)
    end
    if needs then   -- (the game wants it confirmed: its price is far from the others')
        local confirm = commodity and CA.ConfirmPostCommodity or CA.ConfirmPostItem
        if confirm then
            if commodity then pcall(confirm, loc, P.Duration(), row.count, row.each)
            else pcall(confirm, loc, P.Duration(), row.count, nil, row.each) end
        end
    end
    local gain = P.Gain(row.each, row.vendor, row.count, P.Cut())
    posts()[row.id] = P.Note(posts()[row.id], "posted", deposit, gain)
    posts()[row.id].name = row.name
    -- (0.35.524) Kept for good in the ledger: what it was asked at, its deposit, what a vendor pays.
    if ns.ledger and ns.ledger.Posted then pcall(ns.ledger.Posted, row.id, row.name, row.count, row.each, deposit, row.vendor) end
    ns:Log("ah", string.format("posted %d x %s at %d each (%s, deposit %s, duration %d)", row.count, tostring(row.name), row.each,
        commodity and "commodity" or "item", tostring(deposit), P.Duration()))
    return true
end

-- "A buyer has been found for your auction of X" / "Your auction of X has expired".
ns:On("CHAT_MSG_SYSTEM", function(msg)
    msg = A.Safe(msg)
    local what, name = P.Parse(msg, _G.ERR_AUCTION_SOLD_S, _G.ERR_AUCTION_EXPIRED_S)
    if not what then return end
    for id, rec in pairs(posts()) do
        if rec.name == name then
            posts()[id] = P.Note(rec, what)
            ns:Log("ah", string.format("%s: %s (expired %d, deposits lost %d%s)", name, what, rec.expired or 0, rec.lost or 0, rec.gaveUp and ", given up: vendor" or ""))
            if rec.gaveUp then
                ns:Print(string.format("%s didn't sell at auction (%d time(s)): the deposits now cost more than it would earn over a vendor. Flow marks it to sell to a vendor.", name, rec.expired or 0))
                if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
            end
        end
    end
end)

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local frame
local function money(c) return ns.Money(c) end

local function build()
    local f = CreateFrame("Frame", "FlowAuctions", UIParent)
    f:SetSize(380, 96 + P.ROWS * 20)
    f:SetFrameStrata("DIALOG")
    local p = ns.db.ah.postPoint
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("LEFT", UIParent, "LEFT", 40, -120) end
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Auctions", "Interface\\Icons\\INV_Misc_Coin_01")
    f:EnableMouse(true)
    ns:MakeMovable(f, setmetatable({}, { __newindex = function(_, key, v)
        if key == "point" then ns.db.ah.postPoint = v end end }), true)
    tinsert(UISpecialFrames, "FlowAuctions")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    f.closeButton = close   -- (AuctionHub.lua hides it, and the title, while this list is docked under its bar)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 10, -28)
    f.note:SetPoint("TOPRIGHT", -10, -28)
    f.note:SetJustifyH("LEFT")
    f.rows = {}
    for i = 1, P.ROWS do
        local r = CreateFrame("Frame", nil, f)
        r:SetSize(360, 20)
        r:SetPoint("TOPLEFT", 10, -48 - (i - 1) * 20)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT")
        r.text:SetWidth(290)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.post = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.post:SetSize(60, 18)
        r.post:SetPoint("RIGHT")
        r.post:SetText("Post")
        r.post:SetScript("OnClick", function() P:Click(r.row) end)
        f.rows[i] = r
    end
    -- How long: 12, 24 or 48 hours.
    f.durations = {}
    for i, d in ipairs(P.DURATIONS) do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(46, 20)
        b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * 50, 10)
        b:SetText(d[2])
        b:SetScript("OnClick", function() ns.db.ah.duration = d[1]; P:Fill() end)
        f.durations[i] = b
    end
    f.next = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.next:SetSize(110, 22)
    f.next:SetPoint("BOTTOMRIGHT", -10, 9)
    f.next:SetText("Post next")
    f.next:SetScript("OnClick", function()
        local list = P.List()
        P:Click(list[1])
    end)
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("BOTTOMLEFT", 10, 36)
    f.status:SetPoint("BOTTOMRIGHT", -10, 36)
    f.status:SetJustifyH("LEFT")
    f:Hide()
    return f
end

function P:Fill()
    local f = frame
    if not f then return end
    local skipped = {}
    local list = P.List(skipped)
    f.note:SetText(#list == 0 and ("Nothing in your bags that Flow would put on the auction house (it needs a price it has seen that beats the vendor, after the house's cut)."
            .. (#skipped > 0 and string.format(" %d left for a vendor: the price to ask doesn't beat one.", #skipped) or ""))
        or string.format("%d thing(s) for the auction house, just under the cheapest Flow last saw; green: what each earns over a vendor, after the house's %d%%.%s%s", #list,
            math.floor(P.Cut() * 100 + 0.5),
            #skipped > 0 and string.format(" %d left for a vendor (it pays more).", #skipped) or "",
            P.Copper() == nil and " (Flow is finding out whether this auction house takes prices under a silver.)" or ""))
    for i = 1, P.ROWS do
        local r, row = f.rows[i], list[i]
        r.row = row
        if row then
            local rec = posts()[row.id]
            r.text:SetText(string.format("%d x %s  |cffffd100%s|r each  |cff66dd66+%s|r%s", row.count, tostring(row.name), money(row.each),
                money(math.floor((row.gain or 0) + 0.5)),
                ((rec and (rec.expired or 0) > 0) and string.format("  |cffff9933(unsold %dx)|r", rec.expired) or "")
                    .. (row.resale and "  |cff999999(resale: not under what you paid)|r" or "")))
            r.post:SetEnabled(open)
            r:Show()
        else
            r:Hide()
        end
    end
    for i, d in ipairs(P.DURATIONS) do
        if d[1] == P.Duration() then f.durations[i]:LockHighlight() else f.durations[i]:UnlockHighlight() end
    end
    f.next:SetEnabled(open and #list > 0)
    f.next:SetText(open and "Post next" or "At an auction house")
end

-- A click on "Post" (or "Post next").
function P:Click(row)
    if not row then return false end
    local ok, why = P:Post(row)
    if frame then
        frame.status:SetText(ok and string.format("|cff66ff66Posted %d x %s at %s each.|r", row.count, tostring(row.name), money(row.each))
            or ("|cffff7070" .. tostring(row.name) .. ": " .. tostring(why) .. "|r"))
    end
    if ok and C_Timer then C_Timer.After(1, function() if frame and frame:IsShown() then P:Fill() end end) end
    return ok, why
end

function P:Open()
    frame = frame or build()
    P:Fill()
    frame:Show()
end
function P:Toggle()
    if frame and frame:IsShown() then frame:Hide() else P:Open() end
end
function P._Frame() return frame end

ns:On("AUCTION_HOUSE_SHOW", function()
    open = true
    if ns.db.ah.postOff then return end
    -- (Once the bag lookups have had a moment: the prices decide what's listed.)
    if C_Timer then C_Timer.After(3, function()
        -- (0.35.470: on the Summary of the one Flow Auctions window, not straight on the list.)
        if open and #P.List() > 0 then
            if ns.auctionHub then ns.auctionHub:Show("sum") else P:Open() end
        end
    end) end
end)
ns:On("AUCTION_HOUSE_CLOSED", function()
    open = false
    if frame and frame:IsShown() then frame:Hide() end
end)

ns:Register("gameButton", "auctionhouse", {
    order = 60,
    frames = { "AuctionHouseFrame", "AuctionFrame" },
    label = "Flow Auctions",
    icon = "Interface\\Icons\\INV_Misc_Coin_01",
    -- (0.35.470: one tab for selling and buying: AuctionHub.lua. It opens on a Summary.)
    tip = "Selling and buying here: a Summary, what in your bags Flow would list (one click posts each), and listings worth buying.",
    isOpen = function()
        if ns.auctionHub then return ns.auctionHub.IsOpen() end
        return frame ~= nil and frame:IsShown()
    end,
    click = function()
        if ns.auctionHub then ns.auctionHub:Toggle() else P:Toggle() end
    end,
})

-------------------------------------------------------------------------------
-- On the route: the auction house, when your bags hold things to list (0.35.469)
-------------------------------------------------------------------------------
-- "It is telling me that I need to go ahead and fly down to Camp Taurajo, but
-- it still has all those things in my bags from earlier that it was going to
-- tell me to auction off ... it should either tell me to put all those items
-- back in my bank or to go to Thunder Bluff and auction them."
-- 38 of 68 bag slots held things marked for the auction house, one slot was
-- free, and nothing on the route led to an auction house: Flow had a step for
-- a vendor when your bags fill, none for an auctioneer. Now there is one:
--   * with your bags full (one slot free or none) and anything to list, it's
--     a real step, planned even with a detour, as the vendor's is;
--   * with P.TRIP_STACKS stacks or more to list, or a few and nearly full
--     bags, it's on the route when an auction house is roughly on your way.
-- It goes to an auctioneer that's always there: not one that takes turns
-- with a banker on the same spot (the Crossroads; Banker.lua B.TakesTurns).
P.TRIP_STACKS = 6
-- Pure: bag slots of things to list, and what they'd bring. rows: D.Inventory's.
--   allowCopper: false once the game has refused a price under a silver:
--   what's worth less than one each can't be listed, and isn't counted.
function P.ToList(rows, allowCopper)
    local stacks, value = 0, 0
    for _, r in ipairs(rows or {}) do
        local cant = allowCopper == false and type(r) == "table" and type(r.ah) == "number" and r.ah < P.MIN
        if type(r) == "table" and r.action == "ah" and not r.bound and not cant then
            stacks = stacks + (r.stacks or 1)
            value = value + (type(r.ah) == "number" and r.ah or 0) * (r.count or 1)
        end
    end
    return stacks, math.floor(value)
end
-- Pure: is the trip worth it? -> "must" (bags full), "worth", or nil.
function P.WorthTrip(stacks, free, min)
    stacks = stacks or 0
    if stacks <= 0 then return nil end
    if free ~= nil and free <= 1 then return "must" end
    if stacks >= (min or P.TRIP_STACKS) then return "worth" end
    if free ~= nil and free <= 3 then return "worth" end
    return nil
end
-- Pure: the step's words.
function P.TripText(stacks, value, must, money)
    return string.format("%sAuction house: list %d stack(s)%s", must and "Bags full: " or "", stacks or 0,
        (value or 0) > 0 and (" (about " .. (money or ns.Money)(value) .. ")") or "")
end
ns:Register("navGoal", "auctionhouse", {
    collect = function()
        if ns.db.ah and ns.db.ah.off then return nil end
        if open then return nil end
        local D, S, B = ns.disposition, ns.services, ns.banker
        if not (D and D.Inventory and S and S.All) then return nil end
        local ok, rows = pcall(D.Inventory, D)
        if not ok then return nil end
        local stacks, value = P.ToList(rows, P.AllowCopper())
        local free = ns.export and ns.export.BagsFree and ns.export.BagsFree() or nil
        local worth = P.WorthTrip(stacks, free)
        if not worth then return nil end
        local okA, auctioneers = pcall(S.All, S, "auction", 20)
        local okB, bankers = pcall(S.All, S, "bank", 20)
        local points = {}
        for _, a in ipairs(okA and auctioneers or {}) do
            if not (B and B.TakesTurns and B.TakesTurns(a, okB and bankers or {})) then
                points[#points + 1] = { map = a.map, x = a.x, y = a.y }
            end
        end
        if #points == 0 then return nil end
        local must = worth == "must"
        return { {
            key = "auctionhouse", kind = "merchant", optional = not must or nil, weight = must and 0.8 or 1.2, points = points,
            title = "Flow Auctions",
            text = P.TripText(stacks, value, must, ns.auction and ns.auction.Money or nil),
            details = { "Things in your bags Flow would put on the auction house (materials your professions don't need, and what's over what they do need).",
                        "At the auctioneer, the Flow Auctions tab lists them with the price it would ask: one click posts each.",
                        must and "Your bags are full: planned even if it's a detour." or "Only planned when an auction house is roughly on your way." },
        } }
    end,
})

-------------------------------------------------------------------------------
-- /flow auctions
-------------------------------------------------------------------------------
function P.Lines()
    local skipped = {}
    local list = P.List(skipped)
    local out = { string.format("Flow Auctions: %d thing(s) to post%s; posting calls: %s; the house's cut Flow reckons with: %.1f%% (from your sale letters; %d%% until one is read)",
        #list, ns.db.ah.postOff and " (window off)" or "",
        (CA and CA.PostItem and CA.PostCommodity) and "there" or "missing", P.Cut() * 100, math.floor(P.CUT * 100 + 0.5)) }
    for _, r in ipairs(list) do
        out[#out + 1] = string.format("  %d x %s [%d]: ask %s each (seen %s, vendor %s): %s over a vendor", r.count, tostring(r.name), r.id, money(r.each), money(r.seen), money(r.vendor),
            money(math.floor((r.gain or 0) + 0.5))) .. (r.resale and " (a resale buy: asked at no less than it was bought to fetch)" or "")
    end
    for _, r in ipairs(skipped) do
        out[#out + 1] = string.format("  left for a vendor: %d x %s [%d]: ask %s each, vendor %s: %s less than a vendor", r.count, tostring(r.name), r.id, money(r.each), money(r.vendor),
            money(math.floor(math.abs(r.gain or 0) + 0.5)))
    end
    for id, rec in pairs(posts()) do
        out[#out + 1] = string.format("  record %s [%d]: posted %d, unsold since its last sale %d, deposits lost since then %s%s", tostring(rec.name), id, rec.posted or 0, rec.expired or 0,
            money(rec.lost or 0), rec.gaveUp and "; given up: to a vendor" or "")
    end
    return out
end
ns.commands.auctions = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then ns.db.ah.postOff = (arg == "off") or nil; ns:Print("Flow Auctions window " .. arg) return end
    if arg == "show" then P:Open() return end
    if arg == "forget" then ns.db.ah.posts = {}; ns:Print("Flow Auctions: forgot what didn't sell") return end
    for i, l in ipairs(P.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow auctions show   /flow auctions on|off   /flow auctions forget (what didn't sell)")
end
ns:Register("help", "auctions", { order = 57, title = "Flow Auctions", lines = {
    "At the auction house, a window lists what Flow would post, with its price: one click posts each (the game needs your click).",
    "An item that keeps coming back unsold until the deposits outweigh the gain becomes a vendor item. /flow auctions.",
} })
