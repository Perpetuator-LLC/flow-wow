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
-- ...)". A sale ("A buyer has been found...") wipes the count. (26.52.31: also after P.MAX_UNSOLD back in a row, and
-- counted from the auction house's letters in your mail too, L.BackSince: the chat line never came on Forever.)
--
-- Nothing is posted without your click. /flow auctions lists it all.

local _, ns = ...
local A = ns.api
local P = {}
ns.posting = P

P.UNDERCUT = 100            -- one silver under the cheapest seen
P.MIN = 100                 -- the game takes whole silver: nothing under one
P.CUT = 0.05                -- the house's cut of a sale, until your sale letters say (P.Cut)
-- The cut your sale letters show (Ledger.lua, 0.35.524: 15% on 13 of 14). 26.51.39: the one reader,
-- Disposition's (its fallback, D.AH_CUT, is P.CUT's 5%).
P.Cut = ns.disposition.Cut
-- Pure: what posting `count` at `each` earns over selling them to a vendor,
-- after the house's cut. A deposit comes back with a sale; it's lost only
-- when the auction comes back unsold (P.Verdict counts those).
-- (26.53.73) sunk: copper each the house keeps of the deposit though it sold (HouseFees.lua HF.Sunk; nil: none).
function P.Gain(each, vendor, count, cut, sunk)
    return ((each or 0) * (1 - (cut or P.CUT)) - (vendor or 0) - (sunk or 0)) * (count or 1)
end
P.ROWS = 10
P.ROW_STEP = 24   -- (0.35.543: a little room between rows; it was 22)
P.BOX_GAP = 9     -- (0.35.543) space between a coin and the next box
-- (26.52.71) The three lengths in hours. The newer auction house's window calls them 12, 24 and 48; on Forever the
-- middle one is 8: 21 auctions read on 27 Dec had 8.0 h from post to end, and ones posted at 22:32 were back by 08:26.
-- 2, 8 and 24 were classic's, with these very deposits (a fifth of the vendor's price for 8). The other two aren't
-- read yet: the house's own list says as soon as one is up (OwnedAuctions.lua OW.Lives, ns.db.ah.lives).
P.HOURS = { 2, 8, 24 }
P.DURATIONS = { { 1 }, { 2 }, { 3 }, { 0, "Auto" } }
function P.HoursOf(d)
    local seen = ns.db and ns.db.ah and ns.db.ah.lives and tonumber(ns.db.ah.lives[d])
    return seen and math.max(1, math.floor(seen / 3600 + 0.5)) or P.HOURS[d] or P.HOURS[2]
end

ns:OnLoad(function(saved)
    saved.ah = saved.ah or {}
    saved.ah.posts = saved.ah.posts or {}
end)
-- (26.53.73) Each item's record is one house's: your own side's (ns.db.ah.posts) or the neutral one's (postsNeutral), so that
-- deposits lost at one never have Flow give a thing up at the other. house: nil: the one you're at, else your own side's.
function P.Records(house)
    local ah = ns.db and ns.db.ah
    if not ah then return {} end
    local HF = ns.houseFees
    local key = HF.Side(house or HF.House()) == "Neutral" and "postsNeutral" or "posts"
    ah[key] = ah[key] or {}
    return ah[key]
end
local function posts() return P.Records() end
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
--   * the first one the auction house takes says the game takes copper prices
--     (ns.db.ah.copper = true, and that's that); an error, or no answer twice,
--     says it doesn't (= false). A dropped message says nothing (26.52.35);
--   * once it's known not to, such things aren't listed, don't count towards
--     a trip to the auction house, and are marked for a vendor (Disposition.lua
--     D.MaterialVerdict), so the marks, the tooltip and this list agree.
P.COPPER_UNDER = 0.95
function P.Copper() return ns.db and ns.db.ah and ns.db.ah.copper end
function P.AllowCopper() return P.Copper() ~= false end

-- Pure: the price each to ask, in whole silver: `undercut` under what Flow
-- last saw, never under one silver. nil: no price seen, or it's worth under
-- a silver each (the game won't take copper prices).
--   allowCopper (0.35.471): a thing worth under a silver each is asked at 5%
--   under what Flow saw, in copper (P.AllowCopper: until the game has refused one).
-- (0.35.653) A game that takes copper prices (this one does: ns.db.ah.copper) is asked 1% under what
-- Flow saw (at least 1c), not a silver under and then down to whole silver: Wool Cloth seen at 1s 99c
-- went up at 1s, and sold the minute it was posted. "We were not competitive. We were just undercutting
-- everyone significantly, or enough to trigger bots." raise: how much over that to ask (P.Raise).
P.UNDER_SHARE = 0.01
function P.Price(seen, undercut, min, allowCopper, raise)
    seen = tonumber(seen)
    min = min or P.MIN
    if not seen or seen <= 0 then return nil end
    if allowCopper == true then
        local ask = math.floor(seen - math.max(1, seen * P.UNDER_SHARE))
        ask = math.floor(ask * (1 + (raise or 0)))
        return math.max(1, ask)
    end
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
-- (26.52.11) Also once it came back unsold P.MAX_UNSOLD times in a row (P.GivesUp), whatever the deposits: an
-- Eggscilloscope Prototype came back 35 times and a Craftsman's Writ 28, each deposit 0c, so the deposits never
-- "ate the gain" and Flow posted them again at every visit while they sat in your bags.
P.MAX_UNSOLD = 10
-- (26.52.31) back, lost: what the ledger has come back unsold since the last sale (Ledger.lua L.BackSince: the
-- letters in your mail). Counted with the record's own: on Forever the record's count stayed 0 for every item.
function P.GivesUp(rec, back, lost)
    rec = type(rec) == "table" and rec or {}
    if rec.gaveUp == true then return true end
    if math.max(tonumber(rec.expired) or 0, tonumber(back) or 0) >= P.MAX_UNSOLD then return true end
    local gone = math.max(tonumber(rec.lost) or 0, tonumber(lost) or 0)
    return rec.lastGain ~= nil and (tonumber(back) or 0) > 0 and gone >= rec.lastGain or false
end
-- At the house you're at, else your own side's.
function P.GaveUp(id)
    local rec = id and posts()[id]
    local back, lost = 0, 0
    local L = ns.ledger
    local name = id and L and L.BackSince and ns.api and ns.api.ItemInfo and ns.api.ItemInfo(id)
    if name then back, lost = L.BackSince(name) end
    if not P.GivesUp(rec, back, lost) then return false end
    rec = type(rec) == "table" and rec or {}
    local money = ns.Money
    return true, string.format("didn't sell at auction %d time(s) (deposits %s)", math.max(rec.expired or 0, back),
        money(math.max(rec.lost or 0, lost)))
end

-- Pure: one more outcome on an item's record. gain: what the auction house
-- would have earned over the vendor for that auction (nil: unknown).
-- (0.35.653) now: time(); sold within P.FAST seconds of its posting counts as too cheap (rec.fast, P.Raise);
-- a slow sale takes one back.
P.FAST, P.RAISE_STEP, P.RAISE_MAX = 900, 0.05, 0.25
function P.Note(rec, what, deposit, gain, now)
    rec = rec or {}
    if what == "posted" then
        rec.posted = (rec.posted or 0) + 1
        rec.lastDeposit = deposit or 0
        rec.lastGain = gain
        rec.postedAt = now or rec.postedAt
    elseif what == "expired" then
        rec.expired = (rec.expired or 0) + 1
        rec.lost = (rec.lost or 0) + (rec.lastDeposit or 0)
        if (rec.lastGain and rec.lost >= rec.lastGain) or rec.expired >= P.MAX_UNSOLD then rec.gaveUp = true end
    elseif what == "sold" then
        rec.expired, rec.lost, rec.gaveUp = 0, 0, nil
        if now and rec.postedAt then
            rec.lastSoldIn = now - rec.postedAt
            if rec.lastSoldIn <= P.FAST then rec.fast = math.min((rec.fast or 0) + 1, P.RAISE_MAX / P.RAISE_STEP)
            else rec.fast = math.max(0, (rec.fast or 0) - 1) end
        end
    end
    return rec
end
-- Pure: how much over the usual to ask for an item, from how fast it sold before. -> share (0..P.RAISE_MAX)
function P.RaiseOf(rec)
    return math.min(P.RAISE_MAX, ((rec and rec.fast) or 0) * P.RAISE_STEP)
end
function P.Raise(id) return P.RaiseOf(id and posts()[id]) end

-------------------------------------------------------------------------------
-- What to post right now
-------------------------------------------------------------------------------
function P.Duration()
    local d = tonumber(ns.db.ah.duration)
    return (d == 1 or d == 3) and d or 2
end
-- (26.52.71) Auto (the usual): Flow picks each thing's length by what it earns (PriceLearn.lua LN.Length). A length you
-- clicked holds for everything.
function P.AutoLength()
    local d = tonumber(ns.db.ah.duration)
    return d == nil or d == 0
end
function P.DurationOf(row)
    if P.AutoLength() and row and row.learn and row.learn.dur then return row.learn.dur end
    return P.Duration()
end

-- Pure: is it worth posting at all? Only when the price Flow would ask, less
-- the house's cut, beats the vendor (0.35.524: Long Tail Feather, Medium
-- Hide, Small Lustrous Pearl, Flask of Oil, Sharp Claw and Flint and Tinder
-- were posted at a loss: the price Flow saw beat the vendor, but not the
-- silver under it Flow asked, after a cut three times what Flow reckoned).
-- (26.51.2) One rule for "the auction house or a vendor", read by this list and by the bag marks
-- (Disposition.lua D.MaterialVerdict, through P.Check): "it looks like it wants me to sell them, but then it
-- doesn't give me the option when I'm at the auction house ... the auction price is the same as the vendor price,
-- so ... why it's not just saying the vendor". Materials were marked for the auction house whatever they were
-- worth, while this list left out what didn't beat a vendor: Raptor Hide (2.28s seen, a vendor pays 2.08s)
-- beat one by under 6c each, so any fresher price a little lower took it off the list and left the mark. Now
-- one sold leaves its price less the house's cut and the deposit (counted as lost: a share of the vendor's
-- price, Bristlebark Boots 1.59s on 7.95s), and that has to beat the vendor by a tenth
-- and a copper (P.PAYS_X, P.PAYS_MORE). Anything less is the vendor's, in both places.
-- (26.53.73) The deposit is the house's own for the length (HouseFees.lua): a fifth of a vendor's price for 8 hours and three
-- fifths for 24 at your own side's, five times that at the neutral one. A fifth was reckoned for every house and length.
-- With Auto a thing is judged by the 8 hours' deposit, and goes up for 24 only where it pays by the 24's (P.RowOf, LN.Ask).
P.DEPOSIT, P.PAYS_X, P.PAYS_MORE = 0.20, 1.10, 1
-- The deposit a thing is judged by, as a share of a vendor's price, at the house you're at (else your own side's).
-- dur: 1, 2 or 3 (nil: the length you chose; with Auto the 8 hours).
function P.DepShare(id, dur)
    local HF = ns.houseFees
    return HF.Dep(nil, dur or P.Duration(), HF.Commodity(id))
end
-- What the house keeps of one's deposit though it sells, copper.
function P.SunkOf(id, vendor, dur)
    local HF = ns.houseFees
    return math.max(0, tonumber(vendor) or 0) * HF.Sunk(nil, dur or P.Duration(), HF.Commodity(id))
end
-- Pure: what one sold at `each` leaves after the cut and the deposit. dep: the deposit as a share of the vendor's price.
function P.Net(each, vendor, cut, dep)
    return (tonumber(each) or 0) * (1 - (cut or P.CUT)) - math.max(0, tonumber(vendor) or 0) * (dep or P.DEPOSIT)
end
-- Pure: what it has to leave to be worth posting.
function P.PaysNeed(vendor) return math.max(0, tonumber(vendor) or 0) * P.PAYS_X + P.PAYS_MORE end
-- Pure: worth posting at `each`?
function P.Pays(each, vendor, cut, dep)
    if not (tonumber(each) and each > 0) then return false end
    return P.Net(each, vendor, cut, dep) >= P.PaysNeed(vendor)
end
function P.Beats(each, vendor, _, cut, dep)
    return P.Pays(each, vendor, cut, dep or P.DepShare())
end
-- SE.Weigh with this house's terms (the cut, the length, whether it takes copper, your raise). seen may be nil.
function P.Weigh(id, seen, vendor, ev)
    return ns.sellEvidence.Weigh({ seen = seen, at = ev.at, now = ev.now or time(), vendor = vendor, cut = P.Cut(), dep = P.DepShare(id),
        allowCopper = P.AllowCopper(), raise = P.Raise(id), book = ev.book, ours = ev.ours, median = ev.median, rate = ev.rate,
        looked = ev.looked, none = ev.none })
end
-- The rule for an item from the cheapest listing Flow saw (seen) and a vendor's price: the price Flow would ask
-- (as this list asks it) and whether that pays. -> { pays, ask, net, need, vendor }, or nil with no price to ask from.
-- (26.51.27) ev: what else Flow knows of it (SellEvidence.lua SE.Gather: when the price was seen, its book, your
-- own sales, a week's median); then SE.Weigh decides, and may hold it for the auction house (hold) or ask from
-- the price past a thin cheapest (basis). Without ev, the cheapest alone, as before.
function P.Check(id, seen, vendor, ev)
    if not (tonumber(seen) and seen > 0) then return nil end
    local SE = ns.sellEvidence
    if SE and SE.Weigh then return P.Weigh(id, seen, vendor, ev or {}) end
    local ask = P.Price(seen, nil, nil, P.AllowCopper(), P.Raise(id))
    if not ask then return nil end
    local net = P.Net(ask, vendor, P.Cut(), P.DepShare(id))
    local need = P.PaysNeed(vendor)
    return { pays = net >= need, ask = ask, net = net, need = need, vendor = math.max(0, tonumber(vendor) or 0), basis = seen }
end

-- Pure: the price to ask for something you hold from a Flow Trader resale buy
-- (0.35.529). "Rusted Chain Boots" were bought at 11s 11c each and posted at
-- 10s: Flow asks a silver under the cheapest it last saw, and the cheapest it
-- had seen were the very ones you'd just bought. Now never under the price
-- the deal counted on (h.resale), nor under what it cost you once the house
-- has its cut, in whole silver as P.Price asks.
--   each: the usual ask (nil: none); h: Ledger's L.Holding (nil: not a resale buy)
--   -> the price to ask, and "resale" when it was raised
-- (0.35.655) unsold: it has come back unsold since its last sale. Then the price the deal counted on
-- is gone (the market moved), and only what it cost you holds: two Eggscilloscope Prototypes bought
-- at 70s, when they went for 11g, came back unsold 5 times while the market fell to 2g.
P.RESALE_BACK = 2
function P.ResaleAsk(each, h, cut, min, unsold)
    if not h then return each, nil end
    local floor = 0
    if tonumber(h.each) and h.each > 0 then floor = math.ceil(h.each / (1 - (cut or P.CUT))) end
    if tonumber(h.resale) and not unsold then floor = math.max(floor, h.resale) end
    if floor >= (min or P.MIN) then floor = math.ceil(floor / 100) * 100 end
    if floor > 0 and (not each or floor > each) then return floor, "resale" end
    return each, nil
end

-------------------------------------------------------------------------------
-- Your own count and price for a row (0.35.537). "There isn't really a way for
-- me to change what we're posting these items at ... we bought at around 11
-- silver. So we could post them back at 20 silver ... maybe we only want to
-- post 1 there. Or let's try posting 1 at 35 silver." Each row has a box for
-- how many and one for the price each. What you type is kept for that item
-- until you change it or empty the box (0.35.539; it was for one post). It's
-- listed even where Flow wouldn't list it (under a vendor's price, under a
-- resale's floor): your call, and the row says what it gains or loses
-- against a vendor.
-------------------------------------------------------------------------------
-- Pure: copper from what you type: "35s", "1g20s", "1g 20s 5c", "50c", "1.5g", or a
-- plain number (silver: "35" is 35s). nil: not a price.
function P.ParseMoney(text)
    if type(text) ~= "string" then return nil end
    local t = text:lower():gsub("%s+", "")
    if t == "" then return nil end
    local bare = tonumber(t)
    if bare then return bare > 0 and math.floor(bare * 100 + 0.5) or nil end
    local total, found = 0, false
    for n, unit in t:gmatch("(%d+%.?%d*)([gsc])") do
        total = total + tonumber(n) * (unit == "g" and 10000 or unit == "s" and 100 or 1)
        found = true
    end
    if not found or t:gsub("%d+%.?%d*[gsc]", "") ~= "" then return nil end
    total = math.floor(total + 0.5)
    return total > 0 and total or nil
end
-- Pure: a price from its gold, silver and copper boxes (numbers; empty is 0) ->
-- copper, or nil when it's nothing or a box holds something that isn't a number.
function P.PriceFromParts(g, s, c)
    local total = 0
    for i, v in ipairs({ g or "", s or "", c or "" }) do
        v = tostring(v):gsub("%s+", "")
        if v ~= "" then
            local n = tonumber(v)
            if not n or n < 0 then return nil end
            total = total + math.floor(n) * (i == 1 and 10000 or (i == 2 and 100 or 1))
        end
    end
    return total > 0 and total or nil
end
-- Pure: copper as the three boxes show it: gold, silver, copper (as text; "" for none above).
function P.PriceParts(c)
    c = math.floor((tonumber(c) or 0) + 0.5)
    local g, s, k = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
    return g > 0 and tostring(g) or "", (g > 0 or s > 0) and tostring(s) or "", tostring(k)
end
-- Pure: copper as you'd type it back: "1g20s", "35s", "50c".
function P.MoneyText(c)
    c = math.floor((tonumber(c) or 0) + 0.5)
    local g, s, k = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
    local out = (g > 0 and (g .. "g") or "") .. (s > 0 and (s .. "s") or "") .. (k > 0 and (k .. "c") or "")
    return out ~= "" and out or "0c"
end
-- Pure: the gain against a vendor as the row says it: "+12s over a vendor" (green)
-- or "-3s against a vendor" (red). coin(copper) -> text
-- (0.35.663) "It's flagging ... 23 silver over a vendor ... is it trying to tell me that I can go buy this
-- item for less ... or can I sell this item to a vendor at that?" The second: what posting earns over
-- selling the same to a vendor. Now it says so. (0.35.666: "the text runs off the page, how can we make it
-- clear in 3 or 4 words?" "+23s vs vendor sale"; the row's tooltip says it in full.)
function P.GainText(gain, coin)
    gain = math.floor((gain or 0) + 0.5)
    if gain >= 0 then return string.format("|cff66dd66+%s vs vendor sale|r", coin(gain)) end
    return string.format("|cffff6666-%s vs vendor sale|r", coin(-gain))
end
-- Pure: a row with your count and price on it. ov: { count, each } (nil: as it is).
function P.WithYours(row, ov, cut)
    if not (row and ov) then return row end
    if tonumber(ov.count) and ov.count >= 1 then row.count = math.min(math.floor(ov.count), row.have or row.count) end
    if tonumber(ov.each) and ov.each > 0 then row.each = math.floor(ov.each) end
    row.yours = true
    row.gain = P.Gain(row.each, row.vendor, row.count, cut, row.sunk)
    return row
end
-- (26.53.24) For something you picked to post (PostPick.lua) what you type is the pick's, and ends with it.
local function yours(id)
    local pick = ns.postPick and ns.postPick.Of(id)
    if pick then return pick.yours end
    ns.db.ah.yours = ns.db.ah.yours or {}
    return ns.db.ah.yours
end
function P.Yours(id) return id and yours(id)[id] or nil end
-- Sets your count or price for an item (false: clear that one).
function P.SetYours(id, count, each)
    if not id then return end
    local y = yours(id)
    local cur = y[id] or {}
    if count ~= nil then cur.count = count or nil end
    if each ~= nil then cur.each = each or nil end
    local had = y[id] ~= nil
    y[id] = (cur.count or cur.each) and cur or nil
    -- (26.53.60) With a price of yours it's listed whatever it leaves, without one by the rule: marked again by that.
    if had ~= (y[id] ~= nil) and ns.postPick then ns.postPick.DecideAgain(id) end
    if ns.bagWorth then ns.bagWorth.Soon() end   -- (what your bags would bring goes by your price too)
end

-- Pure: how many to post at once (0.35.655). Things worth P.FEW_FROM or more each go up P.FEW at a
-- time: the market for them is thin (Craftsman's Writ: Nightscape Shoulders, about 17 sold a day on
-- every US realm together; you hold 200), and a pile of them only teaches the bots your floor. As
-- those sell, the next few go up. One that sold within minutes of posting (rec.fast) goes up twice as
-- many. Cheap things (cloth, leather, herbs) still go up all at once. Your own count (the box) wins.
P.FEW, P.FEW_FROM = 5, 500
function P.Few(count, each, rec)
    count = count or 1
    if not (tonumber(each) and each >= P.FEW_FROM) then return count end
    local few = P.FEW * (((rec and rec.fast) or 0) > 0 and 2 or 1)
    return math.min(count, few)
end

-- Pure (0.35.663): the ask, no more than P.VENDOR_X times what a vendor sells it for (buyBack: copper each
-- at a vendor, nil: none known). Dyes and spices go for up to about half again their vendor's price on the
-- auction house (13 days of prices); over that, a buyer walks to the vendor.
P.VENDOR_X = 1.5
-- Pure (0.35.665): is it the kind the cap is for? Plain (white or grey) armour and weapons. kind: "Armor: Mail".
function P.CappedKind(kind, quality)
    if type(kind) ~= "string" or (tonumber(quality) or 1) > 1 then return false end
    if kind:find("Fishing", 1, true) or kind:find("Miscellaneous", 1, true) then return false end   -- (a tool: a Strong Fishing Pole)
    return kind:find("^Armor") ~= nil or kind:find("^Weapon") ~= nil
end
function P.VendorCap(each, buyBack)
    if not (each and tonumber(buyBack) and buyBack > 0) then return each end
    return math.min(each, math.floor(buyBack * P.VENDOR_X))
end

-- (26.51.27) Pure: the price Flow Auctions asks from, given the cheapest it saw (ah) and the bag rule's check
-- (SellEvidence.lua SE.Weigh's): the price past a thin cheapest when that's what paid; nil when it's held on your
-- own sales with no current price (then it's looked up first, never posted at an old price).
function P.BasisOf(ah, check)
    if type(check) ~= "table" then return ah end
    if check.hold then return nil end
    return check.basis or ah
end

-- (26.53.8) Pure: what the item's own sales say to ask (a: PriceLearn.lua LN.Ask's), or nil: Flow's plain price (each)
-- stands. Not when that price would leave it out of the list while the plain one is worth posting: the bag mark went
-- by the plain one, so it stayed marked for the auction house and was never listed. (Heavy Leather with one odd unit
-- at 50c: the plain price is 1% under the ones past it, a price "just under the cheapest" is 49c.) Nor when nobody
-- lists it: the learned prices are steps in a book that's gone.
function P.AskHeld(a, each, vendor, cut, check, dep)
    if not (a and a.each) or (type(check) == "table" and check.none) then return nil end
    if P.Beats(each, vendor or 0, 1, cut, dep) and not P.Beats(a.each, vendor or 0, 1, cut, dep) then return nil end
    return a
end

-- (26.53.60) Pure: what a row of this list brings, all you have of it: the price asked, or what it usually goes for where that's
-- lower, after the cut, and never under a vendor's. One number for Flow Top Bar, the route's step and Flow Auctions' Gold tab.
-- (nil: no price yet.) usual: P.UsualOf's.
function P.WorthOf(row, cut, usual)
    if row.noPrice or not row.each then return nil end
    return math.max(math.min(row.each, usual or row.each) * (1 - cut) - (row.sunk or 0), row.vendor or 0) * (row.have or row.count or 1)
end
-- What it usually goes for, by what the bag rule gathered (r: D.Inventory's), or nil
function P.UsualOf(r, cut)
    return r.check and ns.sellEvidence.Usual({ median = r.check.median, ours = r.check.ours, cut = cut }) or nil
end
-- One of D.Inventory's rows as Flow Auctions lists it: the price asked, how many. (26.53.60: a function of its own, so that
-- what your bags would bring, BagWorth.lua, goes by the very price this list asks.)
-- -> its row; or nil and the row that's left out (a vendor pays more); or nil, nil and what's marked for the auction house
-- with no price to ask yet; or nothing (it isn't for the auction house)
-- plain (26.53.60): without what this item's own sales say to ask, for P.Refuses.
function P.RowOf(r, cut, plain)
    -- (26.53.24) You picked it to post (PostPick.lua): always a row, the first, whatever it's worth and priced or not.
    local pick = r.rule == "postPick" and ns.postPick and ns.postPick.Of(r.id) or nil
    if pick and pick.n then r.count = math.min(r.count or 1, pick.n) end
    -- (26.53.73) At the neutral house, and worth posting only at your own side's (Disposition.lua): not listed here, unless
    -- it's your pick or your price.
    if r.elsewhere and not pick and not (P.Yours(r.id) or {}).each then
        return nil, { id = r.id, name = r.name, count = r.count or 1, have = r.count or 1, each = r.ah or 0, vendor = r.sell or 0, gain = 0, elsewhere = true }
    end
    local dep = P.DepShare(r.id)
    -- (26.51.27) The price the bag rule went by (SellEvidence.lua): past a thin cheapest when that's what paid;
    -- none when it's held on your own sales with no current price (looked up first, never posted at an old one).
    local basis = P.BasisOf(r.ah, r.check)
    local each = (r.action == "ah" and basis) and P.Price(basis, nil, nil, P.AllowCopper(), P.Raise(r.id)) or nil   -- (0.35.653: and more for what sold at once)
    -- (26.52.69) What this item's own sales say to ask (PriceLearn.lua); 1% under the cheapest when that can't tell.
    local ask
    if each and r.id and ns.priceLearn and not plain then
        local okA, a = pcall(ns.priceLearn.Ask, r.id, { have = r.count or 1, vendor = r.sell or 0, cut = cut, pricedAt = r.ahAt,
            dep = (r.sell or 0) * P.DepShare(r.id, 2), sunk = P.SunkOf(r.id, r.sell, 2),
            long = function(p) return P.Pays(p, r.sell or 0, cut, P.DepShare(r.id, 3)) end,
            most = function(p) return P.Few(r.count or 1, p, posts()[r.id]) end })
        ask = okA and P.AskHeld(a, each, r.sell, cut, r.check, dep) or nil
        if ask then each = ask.each end
    end
    -- (0.35.529) Bought to resell: never posted under what it was bought to fetch.
    local raised
    if r.action == "ah" and ns.ledger and ns.ledger.Holding then
        local okH, h = pcall(ns.ledger.Holding, r.name)
        local rec = r.id and posts()[r.id]
        -- (26.52.71) What came back is read from the letters (rec.expired never counted on Forever), and after
        -- P.RESALE_BACK times what you paid no longer holds the price: 3 Greater Mystic Essence bought at 28s each
        -- went up at 30s five times while the market paid 23 to 25s. The gold is spent; what they fetch now isn't.
        local back = ns.ledger.BackSince and ns.ledger.BackSince(r.name) or 0
        back = math.max(back, rec and rec.expired or 0)
        if okH and h and not (each and back >= P.RESALE_BACK) then each, raised = P.ResaleAsk(each, h, cut, nil, back > 0) end
    end
    -- (0.35.663) Something a vendor sells: asked at no more than half again that vendor's price
    -- (P.VendorCap). Rusted Chain Boots at 25s, which a vendor sells for far less, never sold.
    -- (0.35.665: plain armour and weapons only, P.CappedKind. Thunder Bluff's vendors against 13 days of
    -- prices: recipes and limited stock go for 2 to 5 times their vendor price, a Strong Fishing Pole
    -- 9s at Sewa Mistrunner and about 44s at auction; it's vendor gear that a buyer walks to the vendor for.)
    if P.CappedKind(r.kind, r.quality) then
        each = P.VendorCap(each, r.id and ns.db.prices and ns.db.prices[r.id] or nil)
    end
    -- (0.35.537) Your price for it: listed even with no price Flow saw.
    local mine = (r.action == "ah" and r.id) and P.Yours(r.id) or nil
    local flowEach = each   -- (0.35.1006: Flow's own price, for the reset button)
    if not each and mine and mine.each then each = mine.each end
    -- (0.35.725) An experiment's item: at the plan's price, or not at all (posting it is yours).
    local X = ns.experiments
    local held = X and X.Held and X.Held(r.id, r.name)
    if held and not (pick and not held.price) then
        each = held.price
        mine = held.price and { each = held.price } or nil
    end
    -- (0.35.1027) Flow Price Ladder (PriceLadder.lua): a running ladder posts its next rung; a settled one
    -- says what it learned. (26.52.69) Its rungs are posts like any other to PriceLearn.lua, which prices the item from
    -- then on: the ladder's one best price stood for good, whatever the market did after.
    local LDm = ns.priceLadder
    local rung, rungI, ladder, learnedText
    if LDm and r.id and not held then
        rung, rungI, ladder = LDm.NextRung(r.id)
        local lp = not ask and LDm.LearnedPrice(r.id)
        if lp and not rung and not (mine and mine.each) and (P.Beats(lp, r.sell or 0, 1, cut, dep) or not P.Beats(each, r.sell or 0, 1, cut, dep)) then each = lp end
        if ladder and not rung and not ask then learnedText = LDm.LearnedText(ladder) end
        if rung then each, mine = rung.p, nil end
    end
    local noPrice = pick ~= nil and not each or nil
    if noPrice then each = 0 end
    if not each and r.action == "ah" and r.id and not r.bound then
        return nil, nil, { id = r.id, name = r.name, held = r.check and r.check.hold or nil }
    end
    if each and r.id and not r.bound then
        local row = { id = r.id, name = r.name, count = P.Few(r.count or 1, each, posts()[r.id]), have = r.count or 1, each = each, seen = r.ah, vendor = r.sell or 0,
                      resale = raised and true or nil, quality = r.quality, link = r.link,
                      flowEach = flowEach, seenAt = r.ahAt, raise = P.Raise(r.id), held = held and true or nil,
                      why = P.WHY_RULES[r.rule or ""] and r.reason or nil, pick = pick, noPrice = noPrice }
        if pick then row.link = pick.link or row.link end
        row.sunk = P.SunkOf(row.id, row.vendor, P.DurationOf(row))
        row.gain = P.Gain(row.each, row.vendor, row.count, cut, row.sunk)
        row.usual = P.UsualOf(r, cut)
        -- (0.35.539) Where it sits in the list: by what Flow itself would ask for all of it,
        -- so changing your count or price never moves it to another line.
        row.flowValue = row.each * row.have
        if ask and each == ask.each and not held and not rung and not (mine and mine.each) then   -- (not one a floor or a cap changed)
            row.learn, row.count = ask, math.min(ask.count, row.have)
            row.raise = nil
            row.sunk = P.SunkOf(row.id, row.vendor, P.DurationOf(row))   -- (its length may be the long one now)
            row.gain = P.Gain(row.each, row.vendor, row.count, cut, row.sunk)
        end
        P.WithYours(row, mine, cut)
        if rung then   -- (0.35.1027) a ladder's next rung: its price, its stack
            row.rung, row.rungI, row.rungN = rung, rungI, #ladder.rungs
            row.count = math.min(ladder.size or row.count, row.have or row.count)
            row.gain = P.Gain(row.each, row.vendor, row.count, cut, row.sunk)
        end
        row.learned = learnedText
        -- (How many you want up in all: the number you typed, else all you have.)
        if pick then row.want = mine and mine.count and row.count or row.have end
        if row.pick or row.rung or row.yours or P.Beats(row.each, row.vendor, row.count, cut, dep) then return row end
        return nil, row
    end
    return nil
end

-- Rows: { id, name, count, each (the price asked), seen, vendor, gain }.
-- skipped: when given, filled with the rows left out ({ name, gain }).
-- unpriced (26.51.2): when given, filled with what's marked for the auction house with no price to ask yet ({ id, name,
-- held (26.53.8): there's a price, too thin or too old, and it waits for its look-up here }).
-- breathe (26.53.36): called between items, by who builds it over several frames (P.RefreshGo).
function P.List(skipped, unpriced, breathe)
    local D = ns.disposition
    if not (D and D.Inventory) then return {} end
    local ok, rows
    if breathe then ok, rows = true, D:Inventory(breathe) else ok, rows = pcall(D.Inventory, D) end
    if not ok or type(rows) ~= "table" then return {} end
    local out, cut = {}, P.Cut()
    for _, r in ipairs(rows) do
        if breathe then breathe() end
        local row, thin, wait = P.RowOf(r, cut)
        if row then out[#out + 1] = row
        elseif thin and skipped then skipped[#skipped + 1] = thin
        elseif wait and unpriced then unpriced[#unpriced + 1] = wait end
    end
    table.sort(out, function(a, b)
        local pa, pb = a.pick and a.pick.seq or 0, b.pick and b.pick.seq or 0
        if pa ~= pb then return pa > pb end   -- (what you picked first, the last one on top)
        if (a.flowValue or 0) ~= (b.flowValue or 0) then return (a.flowValue or 0) > (b.flowValue or 0) end
        return (a.id or 0) < (b.id or 0)
    end)
    return out
end

-- (26.53.36) One list for everything drawn at once. A post redrew the window with four lists of its own (the Sell page,
-- the bar's button before and after it, the refresh itself), and all of them again 0.6 s later: 58 ms a post on average,
-- 91 at worst (28 Dec, 22 posts). P.With(list, skipped, unpriced, fn): inside fn, P.Listed gives that list; P.Share(fn):
-- the same with one made now, or the one already shared. (The list is read, never changed.)
local shared
function P.Listed(skipped, unpriced)
    if not shared then return P.List(skipped, unpriced) end
    for i, x in ipairs(skipped and shared.skipped or {}) do skipped[i] = x end
    for i, x in ipairs(unpriced and shared.unpriced or {}) do unpriced[i] = x end
    return shared.list
end
function P.With(list, skipped, unpriced, fn)
    local was = shared
    shared = { list = list, skipped = skipped, unpriced = unpriced }
    local ok, err = pcall(fn)
    shared = was
    if not ok then error(err, 0) end
end
function P.Share(fn)
    if shared then return fn() end
    local skipped, unpriced = {}, {}
    local ok, list = pcall(P.List, skipped, unpriced)
    return P.With(ok and list or {}, skipped, unpriced, fn)
end

-- (26.53.8) Pure: what's marked for the auction house and not in Flow Auctions' list, each with why. Such a
-- thing isn't Flow Seller's either, so without an end to it, it never leaves your bags (Silk Cloth, 28 Dec). rows: D.Inventory's; list, skipped, unpriced: P.List's; ago(s) -> text.
-- -> { { id, name, count, why, ends (it's held, and its next look-up ends that), odd (the mark and the list disagree),
-- kind (26.53.49: which way they do, in a word with no name in it), row, ask (what the list would ask) } }
function P.LeftOut(rows, list, skipped, unpriced, ago, coin)
    local SE = ns.sellEvidence
    coin = coin or ns.Money
    local function by(l) local m = {} for _, x in ipairs(l or {}) do if x.id then m[x.id] = x end end return m end
    local listed, thin, wait = by(list), by(skipped), by(unpriced)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if type(r) == "table" and r.action == "ah" and not (r.id and listed[r.id]) then
            local e = { id = r.id, name = r.name, count = r.count or 1, row = r }
            local c = type(r.check) == "table" and r.check or nil
            if r.bound then e.why, e.odd, e.kind = "it's soulbound: it can't be listed", true, "soulbound"
            elseif r.elsewhere then e.why, e.ends = "it's worth posting at your own side's auction house, not at this one with its deposit and cut", true
            elseif c and c.hold then
                e.why, e.ends = SE.Against(c, coin) .. "; " .. SE.WhyHeld(c, coin) .. "; " .. SE.UntilWords(c, ago), true
            elseif c and c.none then e.why, e.ends = "nobody lists it at the auction house now, and it isn't sold to a vendor: looked up again at each visit", true
            elseif r.id and thin[r.id] then
                e.why, e.odd = string.format("the price Flow Auctions would ask (%s) isn't worth posting against a vendor's %s", coin(thin[r.id].each or 0), coin(thin[r.id].vendor or 0)), true
                e.kind, e.ask = "not worth its price", thin[r.id].each
            elseif r.id and wait[r.id] and not r.ah then e.why, e.ends = "no auction price seen yet: looked up first at the auction house", true
            elseif r.id and wait[r.id] then e.why, e.odd, e.kind = "no price to ask from the one Flow saw (" .. coin(r.ah) .. ")", true, "no price to ask"
            else e.why, e.odd, e.kind = "not known why", true, "not known why" end
            out[#out + 1] = e
        end
    end
    return out
end
-- (26.53.60) What this list would leave out though it's marked for the auction house: asked as a thing is marked
-- (Disposition.lua D.ListRefuses), so that the mark never says what the list doesn't. r: as D.Inventory's rows.
-- -> P.LeftOut's line for it, or nil (it's listed, or its price is looked up first)
-- (It's asked inside each verdict, as your bags change and as a vendor opens, so the dear part is left out while the answer
-- can't hang on it: what your own sales say to ask only ever lists more, never less (P.AskHeld), so it's read only for what the
-- plain price wouldn't list.)
function P.Refuses(r, cut)
    cut = cut or P.Cut()
    if (P.RowOf(r, cut, true)) then return nil end
    local row, thin, wait = P.RowOf(r, cut)
    if row then return nil end
    local e = P.LeftOut({ r }, nil, { thin }, { wait }, ns.auction and ns.auction.Ago or nil, ns.auction and ns.auction.Money or nil)[1]
    return e and e.odd and e.kind ~= "not known why" and e or nil
end
-- (26.53.49) Those where the mark and the list disagreed, kept over sessions: on 29 Dec one was noted 16 s after login and
-- gone by the next reload, and nothing said which item or why. Each with what the mark went by and what the list would do,
-- so the two can be told apart. (On this computer only: the problems list has the kind, never the item.)
P.ODD_KEEP = 6
-- Pure but for `kept`: puts e (P.LeftOut's) first in it; the same item in the same way again is the same line.
-- now: time(); up: seconds since login; n: how many the list had
function P.KeepOdd(kept, e, now, up, n)
    local r = e.row or {}
    local c = type(r.check) == "table" and r.check or {}
    local times = 1
    for i = #kept, 1, -1 do
        if kept[i].id == e.id and kept[i].kind == e.kind then times = (kept[i].times or 1) + 1; table.remove(kept, i) end
    end
    table.insert(kept, 1, { at = now, up = up and math.floor(up) or nil, times = times, id = e.id, name = e.name, count = e.count, kind = e.kind, ask = e.ask,
        rule = r.rule, sell = r.sell, ah = r.ah, ahAt = r.ahAt, checkAsk = c.ask, checkVendor = c.vendor, basis = c.basis, listed = n })
    while #kept > P.ODD_KEEP do table.remove(kept) end
    return kept
end
-- Pure: one of them in words.
function P.OddLine(o, coin)
    coin = coin or ns.Money
    local function c(v) return type(v) == "number" and coin(v) or "none" end
    return string.format("%s x%d, %s s after login: %s x %s [%s]: %s. The mark: rule %s, would ask %s (from %s) against a vendor's %s; the list: would ask %s against %s, %s other thing(s) in it; auction price seen %s, %s old",
        date("%d %b %H:%M", o.at or 0), o.times or 1, tostring(o.up or "?"), tostring(o.count or 1), tostring(o.name), tostring(o.id), tostring(o.kind), tostring(o.rule),
        c(o.checkAsk), c(o.basis), c(o.checkVendor), c(o.ask), c(o.sell), tostring(o.listed or "?"), c(o.ah), o.ahAt and string.format("%.1f h", ((o.at or 0) - o.ahAt) / 3600) or "?")
end

-- Pure: which of an item's bag slots to post from. slots: { { bag, slot, link, bound } } in bag order; link: the one you
-- picked (nil: any) -> that very one, else one that isn't soulbound, else the first
function P.SlotToPost(slots, link)
    local free
    for _, s in ipairs(slots) do
        if not s.bound then
            if link and s.link == link then return s end
            free = free or s
        end
    end
    return free or slots[1]
end
-- (26.53.24: the profession pouch's too, after the bags.)
local function locate(id, link)
    local D, slots = ns.disposition, {}
    D:EachBagItem(function(bag, slot, l)
        if tonumber(l:match("item:(%d+)")) == id then slots[#slots + 1] = { bag = bag, slot = slot, link = l, bound = D:IsBound(bag, slot) == true } end
    end, true)
    local found = P.SlotToPost(slots, link)
    if not (found and ItemLocation and ItemLocation.CreateFromBagAndSlot) then return nil end
    return ItemLocation:CreateFromBagAndSlot(found.bag, found.slot)
end

local open = false
function P.AtHouse() return open end
local PSmall = 2   -- copper: a difference the game's rounding makes

-- The deposit for a row (nil: the game won't say yet).
function P.Deposit(row, loc, commodity)
    if not CA then return nil end
    local ok, d
    if commodity and CA.CalculateCommodityDeposit then ok, d = pcall(CA.CalculateCommodityDeposit, row.id, P.DurationOf(row), row.count)
    elseif loc and CA.CalculateItemDeposit then ok, d = pcall(CA.CalculateItemDeposit, loc, P.DurationOf(row), row.count) end
    return ok and tonumber(d) or nil
end

-- (0.35.668) The deposit for a row as it would be posted now (nil: not at an auction house, or the game won't say).
function P.FeeFor(row)
    if not (open and row and row.id and CA and CA.GetItemCommodityStatus) then return nil end
    local loc = locate(row.id, row.pick and row.link)
    if not loc then return nil end
    local okS, status = pcall(CA.GetItemCommodityStatus, loc)
    status = okS and tonumber(status) or 0
    if status == 0 then return nil end
    return P.Deposit(row, loc, status == 2)
end
-- (26.53.73) What a post brings and costs, in all: "when the user hovers over post, it would be nice if it said how much each of
-- those were going to go for ... if it showed the total ... versus the per item listing".
-- Pure. c: { n, each, cut, vendor (each), quote (the deposit for all n, copper; about: by what this house asks, the game hasn't
-- said it), paid, back (HouseFees.lua: what your purse loses, and what a sale brings back, as shares of the quote) }
-- -> it, with all (asked in all), net (what reaches you if all sell), cost (gone if none does), returns (back with the sale),
-- heavy (the deposit is more than the sale leaves)
function P.Reckon(c)
    c.all = (c.each or 0) * c.n
    c.net = c.all * (1 - (c.cut or P.CUT))
    c.cost = (c.quote or 0) * (c.paid or 1)
    c.returns = math.min(c.cost, (c.quote or 0) * (c.back or 1))
    c.heavy = c.cost > c.net
    return c
end
-- For a row as it would be posted (count: P.ForPost's one, or its own). ask: the game is asked for the deposit (only for the row
-- pointed at); else, and away from an auction house, by the house's own share of a vendor's price.
function P.CostOf(row, ask)
    local HF = ns.houseFees
    local dur, com = P.DurationOf(row), HF.Commodity(row.id)
    local fee
    if ask then
        local ok, d = pcall(P.FeeFor, row)
        fee = ok and d or nil
    end
    local paid, known = HF.Paid(nil, com)
    return P.Reckon{ n = row.count or 1, each = row.each, cut = P.Cut(), vendor = row.vendor or 0, hours = P.HoursOf(dur), paid = paid, known = known,
        back = (HF.Back(nil, com)), quote = fee or (row.vendor or 0) * (row.count or 1) * HF.Quote(nil, dur), about = fee == nil or nil }
end
-- Pure: that in words, a line each. coin(copper) -> text; full: Ctrl is held. -> { { text, warn } }
function P.CostLines(c, coin, full)
    local function m(v) return coin(math.floor(v + 0.5)) end
    local out = {}
    local function add(text, warn) out[#out + 1] = { text, warn or nil } end
    if c.n > 1 then add(string.format("%d at %s each: %s in all", c.n, m(c.each), m(c.all))) else add("One at " .. m(c.each)) end
    add(string.format("If %s you get %s, after the %d%% cut", c.n > 1 and "all sell" or "it sells", m(c.net), math.floor(c.cut * 100 + 0.5)))
    local whole = c.returns >= c.cost - PSmall
    add(string.format("Deposit now: %s%s for %d h. %s", c.about and "about " or "", m(c.cost), c.hours,
        c.cost < 1 and "Nothing to lose." or whole and "Back if it sells, lost if not."
            or string.format("Only about %s of it comes back if it sells, none if not.", m(c.returns))), c.heavy)
    if c.heavy then add("The deposit is more than the sale leaves you.", true) end
    if not full then return out end
    if c.vendor > 0 then
        local more = c.net - (c.cost - c.returns) - c.vendor * c.n
        add(string.format("A vendor pays %s for %s: selling here leaves %s %s", m(c.vendor * c.n), c.n > 1 and "them" or "it", m(math.abs(more)), more >= 0 and "more" or "less"))
    end
    if c.known and c.paid < 0.98 then add(string.format("The game quotes a deposit of %s; your purse has lost about %d%% of that here", m(c.quote), math.floor(c.paid * 100 + 0.5)))
    elseif not whole then add("That's what the letters of your sales here showed. Flow measures what really leaves your purse as you post.") end
    return out
end
P.CTRL_HINT = "Ctrl: more"
local function ctrlHeld() return ns.hands.Ctrl() end
-- Onto the tooltip that's open: for a row, one of it or all (never the whole list: the game is asked for this one's deposit).
function P.AddCost(row, one)
    if not row or row.noPrice or not row.each then return false end
    local full = ctrlHeld()
    for i, l in ipairs(P.CostLines(P.CostOf(one and P.ForPost(row, true) or row, true), ns.auction and ns.auction.Money or ns.Money, full)) do
        if l[2] then GameTooltip:AddLine(l[1], 1, 0.45, 0.35, true)
        elseif i == 1 then GameTooltip:AddLine(l[1], 1, 0.82, 0, true)
        else GameTooltip:AddLine(l[1], 1, 1, 1, true) end
    end
    if not full then GameTooltip:AddLine(P.CTRL_HINT, 0.6, 0.6, 0.6) end
    return true
end
-- Ctrl pressed or let go with the mouse on a Post button (over: the button whose tooltip is open): its tooltip again.
function P.Over(button) P.over = button end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    local b = P.over
    if not (b and type(key) == "string" and key:find("CTRL", 1, true)) then return end
    if b:IsVisible() and GameTooltip:IsOwned(b) then b:GetScript("OnEnter")(b) else P.over = nil end
end)
-- Pure: all the rows together, each as many as its Post button posts. costs: P.CostOf's. -> { n, all, net, cost, returns, heavy }
function P.Totals(costs)
    local t = { n = 0, all = 0, net = 0, cost = 0, returns = 0 }
    for _, c in ipairs(costs) do
        t.n = t.n + 1
        for _, k in ipairs({ "all", "net", "cost", "returns" }) do t[k] = t[k] + c[k] end
    end
    t.heavy = t.cost > t.net
    return t
end
function P.TotalsOf(list)
    local costs = {}
    for _, row in ipairs(list or {}) do if row.each and not row.noPrice then costs[#costs + 1] = P.CostOf(row) end end
    return P.Totals(costs)
end
-- Pure: the line under the list. "" with nothing in it.
function P.TotalText(t, coin)
    if t.n == 0 then return "" end
    local function m(v) return coin(math.floor(v + 0.5)) end
    local tail = t.returns >= t.cost - PSmall and "back as they sell" or string.format("about %s of it back if all sell", m(t.returns))
    if t.heavy then tail = tail .. ": more than the sales leave" end
    return string.format("%s together: asked |cffffffff%s|r, after the cut %s. Deposits about %s%s|r, %s.", t.n == 1 and "This one" or "All " .. t.n,
        m(t.all), m(t.net), t.heavy and "|cffff7359" or "|cffffffff", m(t.cost), tail)
end

-- (0.35.919) Pure: may Flow post at the price it has? "ok", "wait" (its search is under way) or "look"
-- (the price is older than this visit and no search of it is coming: ask one). On 5 Dec, 7 Medium Hide
-- went up at 3.93s from a read 19 hours old; Flow's own search came back 18 s later with 4.88s.
--   priceAt: when Flow's price was seen; lookedAt: when this visit's search answered (nil: none);
--   pending: a search of it is queued or running; openedAt: when this visit began; now: time();
--   canLook: this house can be searched (else the old price is all there is: "ok").
-- (0.35.1053) A price read this visit posts even while another search of it is still queued (the Market view's
-- round): "wait" only when there's nothing fresh to post from.
-- (26.52.9) A price from before this visit waits for this visit's read once that read is on its way, however young:
-- "It would also be great if the posting prices used the current scan results, they seem to be delayed as if the
-- prices suggested for sale are from the last scan." With the read under way it's a few seconds (your bags first);
-- with none coming (the read skipped: prices read minutes ago), a price under AH.FRESH old is still this one.
function P.Fresh(priceAt, lookedAt, pending, openedAt, now, canLook, fresh)
    if lookedAt and lookedAt >= (openedAt or 0) then return "ok" end
    if pending then return "wait" end
    if priceAt and (now or 0) - priceAt <= (fresh or 900) then return "ok" end
    if not canLook then return "ok" end
    return "look"
end
-- (26.53.36) How long past AH.FRESH a post still goes at a price the list shows as ready: the list asks for it again at
-- AH.FRESH (P.AgeCheck, every P.AGE_EVERY seconds), so a press never meets a refusal for one gone old in between.
P.GRACE, P.AGE_EVERY = 15, 5
-- When this house last said what an item costs, or that nobody lists it.
local function seenAt(id)
    local AH = ns.auction
    if AH.SeenAt then return AH.SeenAt(id) end
    return select(2, AH:Price(id))
end
-- Pure: what the player is told when Flow holds a post back. age: seconds since the price was seen (nil: none).
function P.FreshWhy(state, age)
    if state == "wait" then return "Flow is still looking up its price here: click again in a moment" end
    return string.format("Flow's price for it is %s: looking it up now, click again in a moment",
        age and ("from " .. (ns.auction and ns.auction.Ago and ns.auction.Ago(age) or (math.floor(age / 60) .. " min ago"))) or "not from this visit")
end

-- A line for the log and the auction visit's own record (Auction.lua AH.Note, 0.35.1053).
local function note(line)
    local AH = ns.auction
    if AH and AH.Note then return AH.Note(line) end
    ns:Log("ah", line)
end
-- (0.35.1053) The row as Flow Auctions lists it now (its price from the latest answer), your count kept.
-- -> that row, or nil when it isn't listed any more
function P.RowNow(row)
    if not (row and row.id) then return nil end
    for _, x in ipairs(P.List()) do
        if x.id == row.id then
            local copy = {}
            for k, v in pairs(x) do copy[k] = v end
            copy.count = math.min(row.count or copy.count or 1, copy.have or row.count or 1)
            copy.gain = P.Gain(copy.each, copy.vendor, copy.count, P.Cut(), copy.sunk)
            return copy
        end
    end
    return nil
end
-- (0.35.919) Flow's own price only from this visit's look at it (your own price is yours to post).
-- (0.35.1053) And at the price that look brought: a row made before its answer came is priced again
-- (P.RowNow), so the click after "looking it up now" posts at the new price.
-- -> nil (post), the row to post, and when its price was seen; or why it's held
function P.Hold(row, now)
    local AH = ns.auction
    if row.yours or not (AH and AH.Price) then return nil, row, nil end
    now = now or time()
    local _, at = AH:Price(row.id)
    local looked = AH.LookedAt(row.id)
    local state = P.Fresh(seenAt(row.id), looked, AH.Pending(row.id), AH.openedAt, now, AH.CanLook(), AH.FRESH + P.GRACE)
    if state ~= "ok" then
        if state == "look" then AH.LookNow(row.id, row.name, "post") end
        note(string.format("post held: %s, Flow's price %s from %s (%s)", tostring(row.name), row.each and AH.Money(row.each) or "-",
            at and AH.Ago(now - at) or "never", state == "look" and "looking it up" or "its look-up is under way"))
        return P.FreshWhy(state, at and (now - at) or nil)
    end
    if at and row.seenAt and at > row.seenAt and not (row.held or row.rung) then
        local fresh = P.RowNow(row)
        if not fresh then
            note(string.format("post held: %s, its price changed (%s now) and it isn't listed any more", tostring(row.name), AH.Money((AH:Price(row.id)))))
            return "its price changed and Flow no longer lists it for the auction house: see the list"
        end
        note(string.format("post re-priced: %s, %s each (was %s), from the price seen %s", tostring(row.name), AH.Money(fresh.each), AH.Money(row.each or 0), AH.Ago(now - at)))
        row = fresh
    end
    return nil, row, at
end

-- (26.52.9) A row's state on the Sell page: "ok" (its price is this visit's, or yours: Post is live), "wait" (its
-- read is under way: "reading price...", Post greyed), "look" (old, and nothing coming: Flow asks for it). Off the
-- auction house: "ok" (nothing to post anyway).
function P.Live(row, now)
    local AH = ns.auction
    if not (row and row.id) or row.yours or not (AH and AH.Price and AH.CanLook and P.AtHouse()) then return "ok" end
    now = now or time()
    return P.Fresh(seenAt(row.id), AH.LookedAt(row.id), AH.Pending(row.id), AH.openedAt, now, AH.CanLook(), AH.FRESH)
end
-- (26.53.24) noPrice: one you picked that nobody lists: it waits for the price you type.
function P.RowLive(row) return not row.noPrice and P.Live(row) == "ok" end
-- (26.53.36) Its price is old, and the read is paused or stopped: it's looked up when you press Post, not before.
function P.AsksOnPost(row)
    local AH = ns.auction
    return AH ~= nil and AH.Quiet ~= nil and AH.Quiet() and P.Live(row) == "look"
end
-- The first row to post: the first whose price is live (live: P.RowLive, passed in by tests), else the first (its
-- click then says it's reading). -> the row, or nil
function P.FirstLive(list, live)
    live = live or P.RowLive
    for _, row in ipairs(list or {}) do
        if live(row) then return row end
    end
    return list and list[1] or nil
end
-- (26.52.9; by each item's own time since 26.53.36) Pure: a post at Flow's own price that nobody has seen here for a
-- while. how: P.HowOf; at: when this house last said it (AH.SeenAt); lookedAt: when this visit's search of it answered;
-- openedAt: when this visit began; canLook: this house can be searched (else the old price is all there is); fresh:
-- seconds. -> the problem's words, or nil
function P.StaleWords(how, at, lookedAt, openedAt, now, canLook, fresh)
    if how ~= "flow" or not canLook then return nil end
    if lookedAt and lookedAt >= (openedAt or 0) then return nil end
    if at and now - at <= fresh then return nil end
    return string.format("a post at a price of Flow's seen more than %d min ago", math.floor(fresh / 60))
end

-- Posts one row. Only from your click, at an open auction house.
-- -> true, or false and why; then the row as posted.
-- (26.52.35) True means sent: whether it went up is told a moment later (P.PostSettled).
function P:Post(row)
    if not P.AtHouse() then return false, "open the auction house first" end
    -- (26.52.35) One at a time, and only while the game takes a message: it drops one sent while it's busy, and the
    -- ladder went past two rungs that way (PostSent.lua).
    local PS = ns.postSent
    PS.Press()
    local busy = PS.Block()
    if busy then return false, busy end
    local why, at
    why, row, at = P.Hold(row)
    if why then return false, why end
    if row.noPrice then return false, "no auction price seen for it: type yours in the row first" end
    -- (26.52.29) Never what the route keeps, judged on a whole keep list (Items/RouteKeep.lua RK.PostKeeps: the list
    -- is built a share a frame, and the Sell list may come from one half built). Your own "sell" choice still wins.
    local RK, D = ns.routeKeep, ns.disposition
    -- (26.53.24) And what you picked by hand goes up, route or no route: its row says Flow would keep it.
    local kept = RK and RK.PostKeeps and not row.pick and not (D and D.Choice and (D.Choice(row.id) == "sell" or D.Choice(row.id) == "list")) and RK.PostKeeps(row.id, row.count)
    if kept then
        note(string.format("post refused: %s, the route keeps it: %s", tostring(row.name), kept))
        return false, "the route keeps it: " .. kept
    end
    -- (26.52.9) Never at an old price: refused, and noted as a problem (P.Hold should have held it).
    local AH = ns.auction
    local stale = AH and AH.Price and P.StaleWords(row.rung and "rung" or P.HowOf(row), seenAt(row.id), AH.LookedAt(row.id), AH.openedAt, time(), AH.CanLook(), AH.FRESH + P.GRACE)
    if stale then
        note(string.format("post refused: %s, %s", tostring(row.name), stale))
        local BL = ns.buyLog
        if BL and BL.Problem then BL.Problem("post", stale) end
        if AH.LookNow then AH.LookNow(row.id, row.name, "post") end
        return false, "Flow's price for it is old: looking it up now, click again in a moment"
    end
    return P.PostNow(row, at)
end
-- The game's part of a post (the self-tests stand in for this one): the posting call, and its second step when the
-- game wants the price confirmed.
-- -> true and { commodity, deposit }; or false, why, and "error" when the game's own call failed
function P.Send(row)
    if not (CA and CA.PostItem and CA.GetItemCommodityStatus) then return false, "this client has no posting calls" end
    local loc = locate(row.id, row.pick and row.link)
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
    local function call(one, many)
        if commodity then return pcall(many, loc, P.DurationOf(row), row.count, row.each) end
        return pcall(one, loc, P.DurationOf(row), row.count, nil, row.each)
    end
    -- (P.posting: Flow's own post. Experiments.lua follows the ones made in the game's window.)
    P.posting = true
    local ok, needs = call(CA.PostItem, CA.PostCommodity)
    if ok and needs then   -- (the game wants it confirmed: its price is far from the others')
        if not ns.postSent.SlotFree() then
            P.posting = nil
            return false, ns.postSent.BUSY
        end
        if CA.ConfirmPostItem and CA.ConfirmPostCommodity then ok, needs = call(CA.ConfirmPostItem, CA.ConfirmPostCommodity) end
        note(string.format("the game asked to confirm the price of %s: confirmed", tostring(row.name)))
    end
    P.posting = nil
    if not ok then return false, "the game refused: " .. tostring(needs), "error" end
    return true, { commodity = commodity, deposit = deposit }
end
-- Sends a row, and keeps it as sent: it's counted when the auction house has taken it (PostSent.lua, 26.52.35).
-- at: when Flow's price was seen (nil: yours). -> true, or false and why; then the row as sent.
function P.PostNow(row, at)
    local PS = ns.postSent
    local before = PS.Before(row.id)
    local ok, info, kind = P.Send(row)
    if not ok then
        note("post failed: " .. tostring(row.name) .. ": " .. tostring(info))
        if kind == "error" then P.CopperAnswer(row, false) end
        return false, info
    end
    PS.Sent({ id = row.id, name = row.name, qty = row.count, each = row.each, commodity = info.commodity, deposit = info.deposit,
              before = before, src = "flow", row = row, seenAt = at })
    return true, nil, row
end
-- (A price under a silver: the game's answer is learned from the first one. Above.) took: true, or false when it's
-- known not to have; nil when it can't be told (a dropped message).
function P.CopperAnswer(row, took)
    if took == nil or P.Copper() ~= nil or (row.each or 0) % 100 == 0 then return end
    ns.db.ah.copper = took
    ns:Log("ah", string.format("a price under a silver (%s at %dc): the game %s", tostring(row.name), row.each, took and "took it" or "didn't take it"))
    if not took then
        ns:Print("This auction house didn't take a price under a silver. Flow now marks things worth less than a silver each for a vendor.")
    end
    if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
end
-- Pure: what a decided post says about prices under a silver. rec: PostSent.lua's; unanswered: how many such posts
-- got no answer at all before this one. -> true | false | nil (can't be told)
function P.CopperVerdict(rec, unanswered)
    if (rec.counted or 0) > 0 then return true end
    if rec.badPrice then return false end
    if rec.why then return nil end                       -- (dropped, or refused for something else)
    if (unanswered or 0) >= 1 then return false end      -- (no answer twice: it doesn't take them)
    return nil
end
-- The auction house has taken n of a post: into the item's record, the ledger (which the post log and the ladder
-- follow) and the experiments. sent: PostSent.lua PS.Count's (src, by, aid, t).
function P.Record(rec, n, sent)
    local row = rec.row or rec
    local HF = ns.houseFees
    local mine = P.Records(rec.house)   -- (26.53.73: that house's own)
    local deposit = rec.deposit and math.floor(rec.deposit * n / math.max(1, rec.qty) + 0.5) or nil
    local gain = P.Gain(rec.each, row.vendor, n, P.Cut(rec.house), row.sunk)
    mine[rec.id] = P.Note(mine[rec.id], "posted", deposit and math.floor(deposit * (HF.Paid(rec.house, rec.commodity)) + 0.5), gain, rec.t)
    mine[rec.id].name = rec.name
    -- (26.53.24) One you picked is done with once all you wanted up is up; after Post 1, or Flow's first few of many, the
    -- rest stays on the list.
    if row.pick then ns.postPick.Posted(rec.id, (row.want or rec.qty) - (rec.counted or n)) end
    -- (0.35.524) Kept for good in the ledger: what it was asked at, its deposit, what a vendor pays.
    -- (0.35.1011) Where the price came from, kept with the post (PostLog.lua): Kingsblood went up at 1.69s seven
    -- times while the house said 2 to 3.5s, and nothing said it was a price kept in the row.
    P.postHow = P.HowOf(row)
    P.postPlan = row.learn and row.learn.turn or nil
    P.postDur = P.DurationOf(row)
    if sent then sent.dur = P.postDur end
    if ns.ledger and ns.ledger.Posted then pcall(ns.ledger.Posted, rec.id, rec.name, n, rec.each, deposit, row.vendor, "flow", sent) end
    P.postHow, P.postPlan, P.postDur = nil, nil, nil
    if ns.experiments and ns.experiments.NotePost then pcall(ns.experiments.NotePost, rec.id, rec.name, n, rec.each, sent) end
    -- (0.35.1053) With the price it went by: whose, and how old Flow's was ("the price Post read, with its age").
    local AH, at = ns.auction, rec.seenAt
    local by = row.yours and "your price" or row.rung and "a ladder rung" or row.held and "an experiment's price"
        or (at and AH and AH.Ago) and string.format("Flow's price, seen %s%s", AH.Ago(time() - at), (AH.LookedAt and AH.LookedAt(rec.id)) and ", looked up this visit" or "")
        or "Flow's price"
    note(string.format("posted %d x %s at %d each (%s, deposit %s, duration %d; %s)", n, tostring(rec.name), rec.each,
        rec.commodity and "commodity" or "item", tostring(deposit), P.DurationOf(row), by))
end
-- Pure: what a decided post says in the window. rec: PostSent.lua's (qty, counted, said, late); rung: what the ladder
-- says of it (PriceLadder.lua LD.UpWords; nil: not a rung); coin(copper) -> text. -> the words, went up (all of it)
function P.SettledWords(rec, rung, coin)
    local n, name = rec.counted or 0, tostring(rec.name)
    if n <= 0 then
        if rec.said then return string.format("%s didn't go up: the auction house said %s.", name, rec.said), false end
        return ns.postSent.FAILED, false
    end
    if n < rec.qty then return string.format("%d of %d x %s went up. Press again for the rest.", n, rec.qty, name), false end
    return (rec.late and "It went up after all. " or "") .. (rung or string.format("Posted %d x %s at %s each.", n, name, coin(rec.each))), true
end

-- "A buyer has been found for your auction of X" / "Your auction of X has expired".
-- (0.35.1011: also fed by the auction house's own notices, PostLog.lua PL.Notice.)
function P.OnSaleLine(msg)
    msg = A.Safe(msg)
    local what, name = P.Parse(msg, _G.ERR_AUCTION_SOLD_S, _G.ERR_AUCTION_EXPIRED_S)
    if not what then return end
    -- (26.53.73: the line doesn't say which house: the one it was posted at last.)
    local own, neutral, hits = P.Records(ns.houseFees.Own()), P.Records("Neutral"), {}
    for _, recs in ipairs({ own, neutral }) do
        local other = recs == own and neutral or own
        for id, rec in pairs(recs) do
            if rec.name == name and not (other[id] and (other[id].postedAt or 0) > (rec.postedAt or 0)) then hits[#hits + 1] = { recs, id, rec } end
        end
    end
    for _, hit in ipairs(hits) do
        do
            local recs, id, rec = hit[1], hit[2], hit[3]
            local fastBefore = rec.fast or 0
            recs[id] = P.Note(rec, what, nil, nil, time())
            ns:Log("ah", string.format("%s: %s (expired %d, deposits lost %d%s%s)", name, what, rec.expired or 0, rec.lost or 0, rec.gaveUp and ", given up: vendor" or "",
                (what == "sold" and rec.lastSoldIn) and string.format("; sold %d min after posting", math.floor(rec.lastSoldIn / 60)) or ""))
            -- (0.35.653) Gone the moment it was posted: too cheap. Said, and asked more next time.
            if what == "sold" and (rec.fast or 0) > fastBefore then
                ns:Print(string.format("%s sold %d min after you posted it: it was priced under what buyers pay. Flow asks %d%% more for it next time.",
                    name, math.floor((rec.lastSoldIn or 0) / 60), math.floor(P.RaiseOf(rec) * 100 + 0.5)))
            end
            if rec.gaveUp then
                ns:Print(string.format("%s didn't sell at auction (%d time(s)): Flow stops posting it and marks it to sell to a vendor.", name, rec.expired or 0))
                if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
            end
        end
    end
end
ns:On("CHAT_MSG_SYSTEM", function(msg) P.OnSaleLine(msg) end)

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local frame
local money = ns.Money

-- (0.35.920) The Sell page of Flow Auctions, made inside its window (parent: AuctionHub.lua's frame).
-- It was a window of its own docked under the bar, raised apart from it: "the Summary, Sell, Buy, and
-- the buttons at the very top go behind the bottom frame until I click on the top frame". No title bar,
-- strata, position or close button of its own: the window has those.
P.TOTAL_H = 16    -- (26.53.73) the line with all of them together
P.TOTAL_W = 62    -- and each row's total, beside its count
local function build(parent)
    local f = CreateFrame("Frame", "FlowAuctions", parent)
    f:SetSize(ns.auctionHub.WIDTH, 72 + P.TOTAL_H + P.ROWS * P.ROW_STEP)   -- (0.35.537: wider, for each row's count and price boxes; 0.35.541: three price boxes; 0.35.543: room around them)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f:EnableMouse(true)
    -- (26.51.2) The wheel goes down the list: it showed its first P.ROWS rows only, so Silverleaf, 13th of 18, never
    -- showed at the auction house though its bag mark said "auction house".
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) P.Scroll(-delta * 3) end)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 10, -4)
    f.note:SetPoint("TOPRIGHT", -10, -4)
    f.note:SetJustifyH("LEFT")
    -- (26.52.31) One line that can't wrap into the rows below ("flow auctioneer, sell, has text run over": three lines
    -- over the first row on 24 Dec), the whole of it when you point at it (f.noteFull, P.ShortNote).
    f.note:SetWordWrap(false)
    f.noteHit = CreateFrame("Frame", nil, f)
    f.noteHit:SetPoint("TOPLEFT", f.note, "TOPLEFT")
    f.noteHit:SetPoint("BOTTOMRIGHT", f.note, "BOTTOMRIGHT")
    f.noteHit:EnableMouse(true)
    f.noteHit:SetScript("OnEnter", function(self)
        if not f.noteFull or f.noteFull == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(f.noteFull, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.noteHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.rows = {}
    -- (0.35.537) A box for the price each and one for how many; 0.35.539: what you type
    -- is kept when you press Enter, click away, or press a Post button (it was kept only
    -- on Enter: clicking Post threw it away, "it just resets everything"); Escape puts
    -- back what it was. Kept until you change it or empty the box.
    -- (26.52.33) That is the house rule now, in Flow's own box (UI/TextBox.lua). Tab stays in the row: form = r.
    local function box(r, w, max, tip, apply)
        local b = ns.ui.TextBox(r, { form = r, width = w, height = 18, numeric = true, max = max, justify = "RIGHT", tip = tip,
            onCommit = function(self) P.Commit(r, self) end,
            onLeave = function() P:Fill() end })
        b.flowApply = apply
        return b
    end
    local function button(r, w, label, tip, one)
        local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        b:SetSize(w, 18)
        b:SetText(label)
        b:SetScript("OnClick", function() P.PostRow(r, one) end)
        b:SetScript("OnEnter", function(self)
            ns.postSent.Hover(true)   -- (26.52.35: Flow's look-ups leave the slot to your press)
            P.Over(self)
            ns.Tip(self, "ANCHOR_TOP")
            -- (0.35.668) What posting costs: "the tooltip ... should show what the fee is, the cost to do the post".
            -- (26.53.73: and what it brings, in all.)
            if not P.AddCost(r.row, one) then GameTooltip:AddLine(tip, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() ns.postSent.Hover(false); P.Over(nil); GameTooltip:Hide() end)
        return b
    end
    for i = 1, P.ROWS do
        local r = CreateFrame("Frame", nil, f)
        r:SetHeight(20)
        r:SetPoint("TOPLEFT", 10, -24 - (i - 1) * P.ROW_STEP)
        r:SetPoint("RIGHT", f, "RIGHT", -10, 0)
        -- Right to left: Post 1, Post N (the count in the box), the count, the price.
        r.one = button(r, 52, "Post 1", "Posts one, at the price in the boxes.", true)
        r.one:SetPoint("RIGHT")
        r.post = button(r, 64, "Post", "Posts as many as the box says, each at the price in the boxes.", false)
        r.post:SetPoint("RIGHT", r.one, "LEFT", -4, 0)
        r.count = box(r, 34, nil, "How many the Post button posts (Post 1 always posts one). Kept until you change it. Tab: to the gold.",
            function(row, text)
                local n = tonumber(text)
                if not text:match("%S") then P.SetYours(row.id, false, nil)
                elseif n and n >= 1 then P.SetYours(row.id, math.floor(n), nil)
                elseif frame then frame.status:SetText("|cffff7070How many: a number, 1 or more.|r") end
            end)
        -- (26.53.73) What they come to, beside how many: "or if we could see the total somewhere, versus the per item listing".
        r.total = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.total:SetPoint("RIGHT", r.post, "LEFT", -8, 0)
        r.total:SetWidth(P.TOTAL_W)
        r.total:SetJustifyH("RIGHT")
        r.total:SetWordWrap(false)
        r.count:SetPoint("RIGHT", r.total, "LEFT", -2, 0)
        r.x = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.x:SetPoint("RIGHT", r.count, "LEFT", -9, 0)
        r.x:SetText("x")
        -- (0.35.541) The price each in three boxes, gold, silver and copper, numbers only
        -- ("a gold column, a copper column, and a silver column ... I can tab through"):
        -- what they say together is the price both Post buttons use. All three empty:
        -- Flow's price again.
        local function applyPrice(row)
            local g, s, c = r.gold:GetText(), r.silver:GetText(), r.copper:GetText()
            if not ((g or ""):match("%S") or (s or ""):match("%S") or (c or ""):match("%S")) then P.SetYours(row.id, nil, false) return end
            local each = P.PriceFromParts(g, s, c)
            if each then P.SetYours(row.id, nil, each)
            elseif frame then frame.status:SetText("|cffff7070A price above nothing: some gold, silver or copper.|r") end
        end
        local tip = "The price each, for both Post buttons: gold, silver and copper. Kept until you change it; empty all three for Flow's price. Tab: to the next box."
        local function coin(after, icon)
            local t = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            t:SetPoint("RIGHT", after, "LEFT", -P.BOX_GAP, 0)
            t:SetText("|T" .. icon .. ":12:12|t")
            return t
        end
        r.copperIcon = coin(r.x, "Interface\\MoneyFrame\\UI-CopperIcon")
        r.copper = box(r, 30, 2, tip, function(row) applyPrice(row) end)
        r.copper:SetPoint("RIGHT", r.copperIcon, "LEFT", -3, 0)
        r.silverIcon = coin(r.copper, "Interface\\MoneyFrame\\UI-SilverIcon")
        r.silver = box(r, 30, 2, tip, function(row) applyPrice(row) end)
        r.silver:SetPoint("RIGHT", r.silverIcon, "LEFT", -3, 0)
        r.goldIcon = coin(r.silver, "Interface\\MoneyFrame\\UI-GoldIcon")
        r.gold = box(r, 44, 5, tip, function(row) applyPrice(row) end)
        r.gold:SetPoint("RIGHT", r.goldIcon, "LEFT", -3, 0)
        -- Tab through them: gold, silver, copper, how many (Shift + Tab: back).
        ns.ui.TabOrder(r, { r.gold, r.silver, r.copper, r.count })
        r.price = r.gold   -- (the first price box: older callers and tests name it so)
        -- (0.35.1005) The item as the game shows it: its icon (click: its price chart and history, as Alt +
        -- click in the bags), its name in its quality's colour, the game's tooltip on hover, and while you
        -- point at the row its slots light up in your bags ("I don't know where it is in my bags").
        r.icon = CreateFrame("Button", nil, r)
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT")
        r.icon.tex = r.icon:CreateTexture(nil, "ARTWORK")
        r.icon.tex:SetAllPoints()
        r.icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r.icon:SetScript("OnClick", function(_, mouse)
            if mouse == "RightButton" then P.RightClick(r) else P.IconClick(r) end
        end)
        r:SetScript("OnMouseUp", function(_, mouse) if mouse == "RightButton" then P.RightClick(r) end end)
        r.icon:SetScript("OnEnter", function() P.HoverRow(r) end)
        r.icon:SetScript("OnLeave", function() P.LeaveRow(r) end)
        r:EnableMouse(true)
        r:SetScript("OnEnter", function() P.HoverRow(r) end)
        r:SetScript("OnLeave", function() P.LeaveRow(r) end)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
        -- (0.35.1006) Back to Flow's price: "there's no way back to Flow's suggestion (I delete the numbers
        -- and tab over, but most users won't know): a little reset button." Shown only on your own price.
        r.reset = CreateFrame("Button", nil, r)
        r.reset:SetSize(16, 16)
        r.reset:SetPoint("RIGHT", r.gold, "LEFT", -6, 0)
        r.reset:SetNormalTexture("Interface\\Buttons\\UI-RefreshButton")
        r.reset:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        r.reset:SetScript("OnClick", function() P.ResetRow(r) end)
        r.reset:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_TOP")
            for k, l in ipairs(P.ResetLines(r.row, time(), money)) do
                if k == 1 then GameTooltip:AddLine(l, 1, 0.82, 0, true) else GameTooltip:AddLine(l, 1, 1, 1, true) end
            end
            GameTooltip:Show()
        end)
        r.reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r.reset:Hide()
        -- (0.35.1027) Flow Price Ladder: N stacks at stepped prices, to learn what it sells at (PriceLadder.lua).
        r.ladder = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.ladder:SetSize(46, 18)   -- (its width comes from its word: P.SizeButtons)
        r.ladder:SetText("Ladder")
        r.ladder:SetPoint("RIGHT", r.reset, "LEFT", -4, 0)
        r.ladder:SetScript("OnClick", function() P.LadderClick(r) end)
        r.ladder:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Flow Price Ladder: post it in stacks at stepped prices, low to high, to learn what it sells at. Each press of Post posts the next rung; once all are back, the highest that sold becomes Flow's price for it.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r.ladder:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- (26.52.68) Alt + click anywhere on the row: its price chart. On its buttons too, so it never posts.
        for _, part in ipairs({ r, r.icon, r.one, r.post, r.reset, r.ladder }) do
            ns.priceChart.AltClick(part, function() return r.row and r.row.id end)
        end
        r.text:SetPoint("RIGHT", r.ladder, "LEFT", -4, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        f.rows[i] = r
    end
    -- How long: one length for all, or Auto.
    f.durations = {}
    for i, d in ipairs(P.DURATIONS) do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(46, 20)
        b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * 50, 10)
        b:SetText(d[2] or (P.HoursOf(d[1]) .. " h"))
        b:SetScript("OnClick", function()
            ns.db.ah.duration = d[1]
            -- (26.51.2: the deposit counted in "worth posting" follows the length: the bag marks too.)
            if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
            P:Fill()
        end)
        f.durations[i] = b
    end
    -- (26.52.9) Read prices again now, whenever Flow last read them (/flow ah scan does the same).
    f.read = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.read:SetSize(100, 20)
    f.read:SetPoint("BOTTOMLEFT", 10 + #P.DURATIONS * 50 + 14, 10)
    f.read:SetText("Read prices")
    f.read:SetScript("OnClick", function() P.ReadClick() end)
    f.read:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Read prices", 1, 0.82, 0)
        GameTooltip:AddLine("Reads this auction house's prices again now: what in your bags you'd post first, then the rest. By itself, Flow looks up only what it hasn't seen here for 15 minutes. The bar above shows how far.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.read:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.next = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.next:SetSize(110, 22)
    f.next:SetPoint("BOTTOMRIGHT", -10, 9)
    f.next:SetText("Post next")
    f.next:SetScript("OnClick", function()
        P:Click(P.FirstLive(P.Listed()))   -- (26.52.9: the first whose price is this visit's)
    end)
    f.next:SetScript("OnEnter", function(self)
        ns.postSent.Hover(true)
        P.Over(self)
        local row = P.FirstLive(P.Listed())
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine(row and "Next: " .. P.NameText(row) or "Nothing to post", 1, 0.82, 0)
        P.AddCost(row)
        GameTooltip:Show()
    end)
    f.next:SetScript("OnLeave", function() ns.postSent.Hover(false); P.Over(nil); GameTooltip:Hide() end)
    -- (26.53.110) At a neutral house: that it is one, beside the lengths, which set the deposit (HouseFees.lua). On one line
    -- between Read prices and Post next; the fuller words when you point at it.
    f.house = CreateFrame("Frame", nil, f)
    f.house:SetHeight(20)
    f.house:SetPoint("LEFT", f.read, "RIGHT", 14, 0)
    f.house:SetPoint("RIGHT", f.next, "LEFT", -10, 0)
    f.house.text = f.house:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.house.text:SetAllPoints()
    f.house.text:SetJustifyH("LEFT")
    f.house.text:SetWordWrap(false)
    ns.TipOnHover(f.house, ns.houseFees.TipLines)
    -- (26.53.73) All of them together: what's asked, and the deposits.
    f.total = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.total:SetPoint("BOTTOMLEFT", 10, 36 + P.TOTAL_H)
    f.total:SetPoint("BOTTOMRIGHT", -10, 36 + P.TOTAL_H)
    f.total:SetJustifyH("LEFT")
    f.total:SetWordWrap(false)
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
    local here = ns.houseFees.Here(true)
    f.house.text:SetText(here or "")
    f.house:SetShown(here ~= nil)
    local skipped, unpriced = {}, {}
    local list = P.Listed(skipped, unpriced)
    P.offset = P.Offset(P.offset, #list)
    -- (26.51.2) What's marked for the auction house with no price yet: said, and looked up first here.
    P.LookUnpriced(unpriced)
    local atHouse = P.AtHouse()
    -- (26.52.9) Each row's state: its price from this visit's read (live), or that read still to come ("reading
    -- price...", Post greyed). An old price with no read coming is asked for now.
    local states, reading = P.States(list)   -- ("old": looked up when you press Post)
    local quiet = P.Quiet()
    local waiting = ns.postSent.Waiting()   -- (26.52.35: a post on its way: the Post buttons wait for its answer)
    P.shown, P.shownReading = {}, {}
    local typed = 0   -- (rows waiting for a price of yours)
    for _, row in ipairs(list) do
        if row.noPrice or states[row.id] ~= "ok" then P.shownReading[row.id] = true else P.shown[row.id] = row.each end
        if row.noPrice and states[row.id] == "ok" then typed = typed + 1 end
    end
    for _, u in ipairs(unpriced) do P.shownReading[u.id] = true end
    -- (26.53.73) What waits for your own side's auction house, apart from what's a vendor's; and all of them together, of what
    -- has this visit's price.
    local home, priced = 0, {}
    for i = #skipped, 1, -1 do if skipped[i].elsewhere then home = home + 1; table.remove(skipped, i) end end
    for _, row in ipairs(list) do if P.shown[row.id] then priced[#priced + 1] = row end end
    f.total:SetText(P.TotalText(P.TotalsOf(priced), money))
    f.noteFull = ((#list == 0 and ("Nothing in your bags that Flow would put on the auction house (it needs a price it has seen that beats the vendor, after the house's cut and the deposit)."
            .. (#skipped > 0 and string.format(" %d left for a vendor: the price to ask doesn't beat one.", #skipped) or ""))
        or string.format("%d thing(s) for the auction house, %s; \"vs vendor sale\": what each earns over selling it to a vendor, after the house's %d%%.%s%s%s%s", #list,
            (ns.priceLearn and ns.priceLearn.On()) and "at the price that has earned you most (point at a row's icon for why; a few of a stack go up dearer after the rest, to learn)"
                or "just under the cheapest Flow last saw",
            math.floor(P.Cut() * 100 + 0.5),
            #skipped > 0 and string.format(" %d left for a vendor (it pays more).", #skipped) or "",
            P.Copper() == nil and " (Flow is finding out whether this auction house takes prices under a silver.)" or "",
            P.ReadingText(reading),
            P.MoreText(P.offset, #list, P.ROWS)))
        .. P.UnpricedText(unpriced)) .. P.HomeText(home) .. (atHouse and " " .. ns.postPick.HINT or "")
    local held = P.HeldOf(unpriced)
    f.note:SetText(P.ShortNote(#list, #skipped, reading, #unpriced - held, P.MoreText(P.offset, #list, P.ROWS), held, atHouse and ns.postPick.HINT, quiet, P.HomeText(home)))
    for i = 1, P.ROWS do
        local r, row = f.rows[i], list[P.offset + i]
        r.row = row
        local old = row and states[row.id] == "old"
        r.reading = row and not old and (states[row.id] ~= "ok" or row.noPrice) or nil   -- (no Post on it)
        if row and (r.reading or old) then
            -- (26.52.9) Its read still to come: no price shown that isn't this visit's, and no Post.
            r.icon.tex:SetTexture(P.IconOf(row))
            r.total:SetText("")
            r.reset:Hide()
            r.text:SetText(string.format("%s%s  |cffaaaaaa%s|r", P.NameText(row), (row.have or row.count) > row.count and string.format(" (of %d)", row.have) or "",
                states[row.id] == "ok" and ns.postPick.NO_PRICE or old and P.OLD or P.READING))
            if not r.count:HasFocus() then r.count:SetText(tostring(row.count)); r.count.flowShown = tostring(row.count) end
            for _, b in ipairs({ r.gold, r.silver, r.copper }) do
                if not b:HasFocus() then b:SetText(""); b.flowShown = "" end
            end
            r.post:SetText("Post " .. row.count)
            r.post:SetShown(P.ShowPostN(row))
            r.post:SetEnabled(old and atHouse and not waiting or false)
            r.one:SetEnabled(old and atHouse and not waiting or false)
            r.one:SetShown(not row.rung)
            r:Show()
        elseif row then
            local rec = posts()[row.id]
            -- (0.35.537) The count and price are in the boxes; the line says the rest,
            -- and what it gains or loses against a vendor (your price may be under one).
            r.icon.tex:SetTexture(P.IconOf(row))
            local c = P.CostOf(row)
            r.total:SetText(P.RowTotal(c, money))
            r.reset:SetShown(P.CanReset(row))
            -- (26.53.24) One you picked: what Flow thinks of it, in the gain's place.
            local thinks = row.pick and ns.postPick.Words(row, money)[1]
            r.text:SetText(string.format("%s%s  %s%s", P.NameText(row), (row.have or row.count) > row.count and string.format(" (of %d)", row.have) or "",
                thinks and ("|cffffd100" .. thinks .. "|r") or P.GainText(row.gain, money),
                ((rec and (rec.expired or 0) > 0) and string.format("  |cffff9933(unsold %dx)|r", rec.expired) or "")
                    .. (row.rung and "  |cff66ff99(ladder)|r" or (row.yours and "  |cff66ccff(your price)|r" or (row.resale and "  |cff999999(resale: not under what you paid)|r" or
                        (row.learn and row.learn.turn == "try" and "  |cff66ff99(a try)|r" or ""))))
                    .. (row.learned and ("  |cff66ff99" .. row.learned .. "|r") or "")))
            if not r.count:HasFocus() then r.count:SetText(tostring(row.count)); r.count.flowShown = tostring(row.count) end
            -- (0.35.541) The price in its three boxes; a box you're typing in is left alone.
            local pg, ps, pc = P.PriceParts(row.each)
            for _, pair in ipairs({ { r.gold, pg }, { r.silver, ps }, { r.copper, pc } }) do
                if not pair[1]:HasFocus() then pair[1]:SetText(pair[2]); pair[1].flowShown = pair[2] end
            end
            -- (0.35.541) One to post: only Post 1 ("if there's only one item to sell ... hide one of them").
            r.post:SetText("Post " .. row.count)
            r.post:SetShown(P.ShowPostN(row))
            r.post:SetEnabled(atHouse and not waiting)
            r.one:SetEnabled(atHouse and not waiting)
            r.one:SetShown(not row.rung)   -- (0.35.1027: a ladder posts whole rungs)
            if row.rung then r.post:SetText(string.format("Rung %d/%d", row.rungI, row.rungN)); r.post:Show() end
            r:Show()
        else
            r:Hide()
        end
    end
    for i, d in ipairs(P.DURATIONS) do
        f.durations[i]:SetText(d[2] or (P.HoursOf(d[1]) .. " h"))
        if d[1] == (P.AutoLength() and 0 or P.Duration()) then f.durations[i]:LockHighlight() else f.durations[i]:UnlockHighlight() end
    end
    f.liveRows = #list - reading - typed
    f.next:SetEnabled(atHouse and f.liveRows > 0 and not waiting)
    f.next:SetText(atHouse and "Post next" or "At an auction house")
    P.SizeButtons(f)
    P.PaintRead(f)
end
-- (26.52.35) "The ladder button text almost goes off at the edges": the row's buttons are as wide as their words with
-- P.BUTTON_PAD each side, whatever the UI scale makes of the font; one width a column, so the boxes stay in line.
P.BUTTON_PAD = 9
function P.SizeButtons(f)
    local F = ns.textFit
    if not (f and F and F.Need) then return end
    for key, least in pairs({ one = 52, post = 64, ladder = 46 }) do
        local w = least
        for _, r in ipairs(f.rows) do if r.row then w = math.max(w, F.Need(r[key], P.BUTTON_PAD)) end end
        for _, r in ipairs(f.rows) do if math.abs(r[key]:GetWidth() - w) > 0.5 then r[key]:SetWidth(w) end end
    end
end
-- (26.52.35) Only the Post buttons, live or greyed, as a post goes out and its answer comes (P:Fill does the rest).
function P.PaintPosts()
    local why = ns.postSent.Waiting()
    local on = P.AtHouse() and not why
    if frame then
        for _, r in ipairs(frame.rows) do
            if r.row then
                r.post:SetEnabled(on and not r.reading)
                r.one:SetEnabled(on and not r.reading)
            end
        end
        frame.next:SetEnabled(on and (frame.liveRows or 0) > 0)
    end
    local H = ns.auctionHub
    if H and H.PaintPost then H.PaintPost(why) end
end
-- The line under the list, and the Summary's.
function P.Say(text)
    if frame then frame.status:SetText(text) end
    local H = ns.auctionHub
    if H and H.Say then H.Say(text) end
end
-- (26.53.36) All of a row went up: said on it at once, its buttons greyed, until the list is made again.
function P.MarkPosted(rec)
    for _, r in ipairs(frame and frame.rows or {}) do
        if r.row and r.row.id == rec.id and (rec.counted or 0) >= (r.row.have or r.row.count or 0) then
            r.reading = true
            r.text:SetText(P.NameText(r.row) .. "  |cff66ff66posted|r")
        end
    end
end
-- A post is decided (PostSent.lua): said at once, and the list made again a moment later, once, some of it a frame
-- (26.53.36: your bags have changed by then; a change after that has it made again, AuctionHub.lua).
P.SETTLE_AFTER = 0.3
function P.PostSettled(rec)
    if rec.src == "flow" then
        local took = P.CopperVerdict(rec, P.copperNone)
        if took == nil and not rec.why and rec.each % 100 ~= 0 then P.copperNone = (P.copperNone or 0) + 1 end
        P.CopperAnswer(rec, took)
        local LD, row = ns.priceLadder, rec.row
        local rung = row and row.rung and LD and LD.UpWords and LD.UpWords(LD.Get(rec.id), row.rungI, ns.postSent.Before(rec.id), money) or nil
        local words, up = P.SettledWords(rec, rung, money)
        P.Say((up and "|cff66ff66" or "|cffff7070") .. words .. "|r")
    end
    P.MarkPosted(rec)
    P.PaintPosts()
    P.RefreshSoon(P.SETTLE_AFTER)
end
-- (26.52.9) Each row's state (P.Live); an old price with nothing coming is asked for now (kind "sell", first).
-- -> { [id] = "ok" | "wait" | "look" | "old" (26.53.36: with the read paused or stopped, it's looked up when you press
-- Post) }, how many are being read
P.READING = "reading price..."
P.OLD = "old price: Post looks it up first"
function P.Quiet() local AH = ns.auction return AH ~= nil and AH.Quiet ~= nil and AH.Quiet() or false end
-- What the list last drawn held (P.live: how many of its rows are ready to post, which PS.Hold goes by): of this visit only.
ns:Register("testAside", "sell list", { of = function() return P end, none = { "live", "lastList", "lastStates", "agedAt" } })
ns:On("AUCTION_HOUSE_CLOSED", function() P.live, P.lastList, P.lastStates, P.agedAt = nil, nil, nil, nil end)
function P.States(list)
    local AH = ns.auction
    local out, n, live, quiet = {}, 0, 0, P.Quiet()
    for _, row in ipairs(list or {}) do
        local st = P.Live(row)
        if st == "look" and quiet then st = "old"
        elseif st == "look" and AH and AH.LookNow and AH.LookNow(row.id, row.name, "sell") then st = P.Live(row) end
        out[row.id] = st
        if st == "ok" then live = live + 1 elseif st ~= "old" then n = n + 1 end
    end
    P.live, P.lastList, P.lastStates = live, list, out
    return out, n
end
-- Pure: the note's words for rows still reading (" 3 reading their price here: Post waits for it.", or "").
-- (26.52.31) Pure: the Sell page's one line (the whole of it shows when you point at it: f.noteFull). n: rows to
-- post; skipped: left for a vendor; reading: rows reading their price; unpriced: marked with no price yet; more:
-- P.MoreText's words.
-- held (26.53.8): marked, with a price that doesn't settle it: looked up here first.
-- hint (26.53.24): how to add a thing of yours (PostPick.lua), said when nothing else needs the line.
-- quiet (26.53.36): the read is paused or stopped: nothing is looked up by itself.
-- home (26.53.73): P.HomeText's words, or nil.
function P.ShortNote(n, skipped, reading, unpriced, more, held, hint, quiet, home)
    local parts = {}
    if (n or 0) > 0 then parts[1] = string.format((ns.priceLearn and ns.priceLearn.On()) and "%d to post, at what has earned you most."
        or "%d to post, a little under the cheapest Flow saw.", n)
    else parts[1] = "Nothing in your bags for the auction house." end
    if home and home ~= "" then parts[#parts + 1] = home:gsub("^ ", "") end
    if (reading or 0) > 0 then parts[#parts + 1] = string.format("%d reading %s price.", reading, reading == 1 and "its" or "their") end
    if quiet and (unpriced or 0) + (held or 0) > 0 then
        local k = (unpriced or 0) + (held or 0)
        parts[#parts + 1] = string.format("%d with no price yet: Read prices looks %s up.", k, k == 1 and "it" or "them")
        unpriced, held = 0, 0
    end
    if (unpriced or 0) > 0 then parts[#parts + 1] = string.format("%d with no price yet: Flow looks %s up first.", unpriced, unpriced == 1 and "it" or "them") end
    if (held or 0) > 0 then parts[#parts + 1] = string.format("%d held until %s price is looked up here.", held, held == 1 and "its" or "their") end
    if (skipped or 0) > 0 then parts[#parts + 1] = string.format("%d left for a vendor.", skipped) end
    if hint and #parts == 1 and (more or "") == "" then return parts[1] .. " " .. hint end
    return table.concat(parts, " ") .. (more or "") .. " Point here for more."
end
-- (26.53.73) Pure: " 7 left for your own auction house: worth posting there, not here.", or "" (n 0). (26.53.110: how much dearer
-- it is here is said by the mark at the bottom, f.house.)
function P.HomeText(n)
    if (n or 0) <= 0 then return "" end
    return string.format(" %d left for your own auction house: worth posting there, not here.", n)
end
-- Pure: a row's total beside its count, "= 58.7s"; in the warning's colour when its deposit is more than the sale leaves.
function P.RowTotal(c, coin)
    local text = "= " .. coin(math.floor(c.all + 0.5))
    return c.heavy and "|cffff7359" .. text .. " !|r" or text
end
function P.ReadingText(n)
    if (n or 0) <= 0 then return "" end
    return string.format(" %d reading %s price at this visit: %s Post waits for it.", n, n == 1 and "its" or "their", n == 1 and "its" or "their")
end
-- (26.52.9) The Read prices button: "Reading..." while a read runs, else a read now (AH.ScanNow).
function P.PaintRead(f)
    f = f or frame
    if not (f and f.read) then return end
    local AH = ns.auction
    local busy = AH and AH.Scanning and AH.Scanning() or false
    f.read:SetText(busy and "Reading..." or "Read prices")
    f.read:SetEnabled(P.AtHouse() and not busy)
end
function P.ReadClick()
    local AH = ns.auction
    if not (AH and AH.ScanNow) then return false end
    local ok, why = AH.ScanNow()
    if frame then
        frame.status:SetText(ok and "Reading prices now: your bags first. The bar above shows how far." or ("|cffff7070" .. tostring(why) .. "|r"))
    end
    P.PaintRead()
    return ok, why
end

-- (26.52.9) The list follows each read as it lands: "update immediately after the scan so they are as accurate as
-- possible". It was filled when Flow Auctions opened (3 s into the visit, two of 36 bag items read on 23 Dec) and
-- again only when you clicked: the rest of the visit it showed the prices of the read before. Now an answer for
-- something on the list (or reading) repaints Flow Auctions a moment later (P.REFRESH_AFTER: a few answers at once
-- are one repaint), and the buy log says what moved.
P.REFRESH_AFTER = 0.3
P.shown, P.shownReading, P.dirty = {}, {}, {}
-- Pure: does an answer for `id` (kind: who asked) change what Flow Auctions shows? shown, reading: P.shown, P.shownReading.
function P.Touches(id, kind, shown, reading)
    if not id then return false end
    return (shown and shown[id] ~= nil) or (reading and reading[id] == true) or kind == "sell" or kind == "post"
end
function P.OnAnswer(id, _, kind)
    if not P.Touches(id, kind, P.shown, P.shownReading) then return false end
    P.dirty[id] = true
    P.RefreshSoon(P.REFRESH_AFTER)
    return true
end
-- Pure: the buy log's line for one item. was: the price shown before (nil: it was reading); now: the row's price now
-- (nil: it left the list); money(copper) -> text.
function P.RefreshWords(name, was, now, money)
    money = money or tostring
    if not now then return string.format("post list refreshed from fresh read: %s left the list (a vendor pays as much now)", tostring(name)) end
    if not was then return string.format("post list refreshed from fresh read: %s %s each, live", tostring(name), money(now)) end
    if was == now then return nil end
    return string.format("post list refreshed from fresh read: %s %s each (was %s)", tostring(name), money(now), money(was))
end
-- Repaints Flow Auctions with what's read, and says in the buy log what moved. why: "bags" when the bags' part ended.
-- (26.52.29) It waits for every bag slot to be decided again (D.WhenWarm: a few a frame), and does nothing when
-- nothing is shown, moved or to say: at the end of the whole read on 23 Dec 22:53 it decided the whole bag in the
-- frame the new prices forgot the verdicts (one of them 65 ms).
-- (26.53.36) And the list is made some rows a frame (P.RefreshGo), one at a time however many ask (P.RefreshSoon).
-- now: there and then (the self-tests). -> the list, or nil when it comes later or there's nothing to do
function P.RefreshShown()
    local H = ns.auctionHub
    return (H and H.IsOpen and H.IsOpen()) or (frame and frame:IsShown()) or false
end
function P.Later(secs, fn) if C_Timer and C_Timer.After then ns.perf.Later(secs, fn) else fn() end end   -- (the self-tests stand in for it)
function P.RefreshSoon(secs, why)
    if why == "bags" then P.refreshBags = true end
    if P.refreshDue then return end
    P.refreshDue = true
    P.Later(secs or 0, P.RefreshGo)
end
local function nothingToDo() return not P.refreshBags and not next(P.dirty) and not P.RefreshShown() end
local building
-- The list, made some rows a frame: done(list, skipped, unpriced).
function P.Spread(done)
    local skipped, unpriced = {}, {}
    return ns.perf.Spread("Flow Auctions: its list, some rows a frame", function(breathe) return P.List(skipped, unpriced, breathe) end,
        function(ok, list) done(ok and list or {}, skipped, unpriced) end, P.Later)
end
function P.RefreshGo()
    local D = ns.disposition
    if D and D.Warmed and D.WhenWarm and not D.Warmed() then D.WhenWarm(P.RefreshGo) return end
    P.refreshDue = nil
    if building then building.Stop(); building = nil end
    if nothingToDo() then return end
    local gen = D and D.gen
    local h = P.Spread(function(list, skipped, unpriced)
        building = nil
        P.Apply(P.refreshBags and "bags" or nil, list, skipped, unpriced)
        if D and D.gen ~= gen then P.RefreshSoon(P.REFRESH_AFTER) end   -- (something was decided again meanwhile)
    end)
    if not h.over then building = h end
end
function P.RefreshNow(why, now)
    if not now then P.RefreshSoon(0, why) return nil end
    if why == "bags" then P.refreshBags = true end
    P.refreshDue = nil
    if nothingToDo() then return nil end
    local skipped, unpriced = {}, {}
    local ok, list = pcall(P.List, skipped, unpriced)
    return P.Apply(why, ok and list or {}, skipped, unpriced)
end
-- A list just made: what moved said in the buy log, old prices asked for, and Flow Auctions drawn with it.
function P.Apply(why, list, skipped, unpriced)
    P.refreshBags = nil
    local dirty = P.dirty
    P.dirty = {}
    local was, wasReading = P.shown or {}, P.shownReading or {}
    local AH = ns.auction
    local BL = ns.buyLog
    local byId = {}
    for _, row in ipairs(list) do byId[row.id] = row end
    for id in pairs(dirty) do
        local row = byId[id]
        local live = row and P.Live(row) == "ok"
        if (was[id] ~= nil or wasReading[id]) and (live or not row) then
            local words = P.RefreshWords(row and row.name or (ns.api.ItemInfo and ns.api.ItemInfo(id)) or ns.itemName.Diag(id), was[id], row and row.each or nil, AH and AH.Money)
            if words and BL and BL.Add then pcall(BL.Add, "post", words, id) end
        end
    end
    if P.AtHouse() then P.States(list) end   -- (on the Summary too: an old price with nothing coming is asked for)
    if why == "bags" and BL and BL.Add then
        local live = 0
        for _, row in ipairs(list) do if P.Live(row) == "ok" then live = live + 1 end end
        pcall(BL.Add, "post", string.format("post list refreshed from fresh read: your bags' part done, %d of %d to post live", live, #list))
    end
    local H = ns.auctionHub
    pcall(P.With, list, skipped, unpriced, function()
        if H and H.IsOpen and H.IsOpen() then H:Fill() elseif frame and frame:IsShown() then P:Fill() end
    end)
    return list
end
-- The read was paused, taken up again or stopped (Auction.lua): the rows say what they wait for now.
function P.ReadChanged()
    P.PaintRead()
    if P.RefreshShown() then P.RefreshSoon(0) end
end
-- (26.53.36) A price shown as ready that has gone old while you stand there: asked for again before a press meets it.
-- -> true when one had
function P.AgeCheck(now)
    now = now or GetTime()
    if now - (P.agedAt or 0) < P.AGE_EVERY then return false end
    P.agedAt = now
    if not (P.lastList and P.AtHouse() and P.RefreshShown()) then return false end
    for _, row in ipairs(P.lastList) do
        if P.lastStates[row.id] == "ok" and P.Live(row) ~= "ok" then P.RefreshSoon(0) return true end
    end
    return false
end
ns:Register("auctionRead", "postList", {
    answer = function(id, unit, kind) P.OnAnswer(id, unit, kind) end,
    partDone = function(part) P.RefreshNow(part) end,
    done = function() P.RefreshNow() end,
})

-- (26.51.2) The Sell page past its first P.ROWS rows: the mouse wheel moves it (P.Scroll).
P.offset = 0
-- Pure: the first row shown, kept within the list. offset: wanted; n: rows in the list.
function P.Offset(offset, n)
    return math.max(0, math.min(tonumber(offset) or 0, (n or 0) - P.ROWS))
end
-- Pure: " Rows 1-10 of 18: scroll for the rest.", or "" when they all show.
function P.MoreText(offset, n, rows)
    if (n or 0) <= rows then return "" end
    return string.format(" Rows %d-%d of %d: scroll for the rest.", offset + 1, math.min(n, offset + rows), n)
end
function P.Scroll(by)
    P.offset = (P.offset or 0) + (by or 0)
    if frame and frame:IsShown() then P:Fill() else P.offset = math.max(0, P.offset) end
end
-- Pure: what's marked for the auction house with no price yet, said: " 2 marked for the auction house have no price
-- yet (Silverleaf, Raptor Hide): Flow looks them up first, and they show here once it has one." ("" for none)
-- (26.53.8) And what's held with a price that doesn't settle it, apart: it has a price, and it may turn out a vendor's.
function P.HeldOf(unpriced)
    local n = 0
    for _, u in ipairs(unpriced or {}) do if u.held then n = n + 1 end end
    return n
end
function P.UnpricedText(unpriced)
    local none, held = {}, {}
    for _, u in ipairs(unpriced or {}) do local l = u.held and held or none; l[#l + 1] = tostring(u.name) end
    local function names(l) return table.concat(l, ", ", 1, math.min(#l, 3)) .. (#l > 3 and ", ..." or "") end
    local out = ""
    if #none > 0 then
        out = string.format(" %d marked for the auction house %s no price yet (%s): Flow looks %s up first, and %s here once it has one.",
            #none, #none == 1 and "has" or "have", names(none), #none == 1 and "it" or "them", #none == 1 and "it shows" or "they show")
    end
    if #held > 0 then
        out = out .. string.format(" %d held until %s price is looked up here (%s): you've sold %s for more than the last price Flow saw. Then %s listed here, or a vendor's.",
            #held, #held == 1 and "its" or "their", names(held), #held == 1 and "it" or "them", #held == 1 and "it's" or "they're")
    end
    return out
end
-- At an auction house: each of those looked up first (once a visit; Auction.lua AH.LookNow, kind "sell").
function P.LookUnpriced(unpriced)
    local AH = ns.auction
    if not (unpriced and #unpriced > 0 and AH and AH.CanLook and AH.CanLook()) then return 0 end
    local n = 0
    for i = #unpriced, 1, -1 do
        local u = unpriced[i]
        if not (AH.Pending(u.id) or AH.LookedAt(u.id) or AH.IsFresh(u.id)) and AH.LookNow(u.id, u.name, "sell") then n = n + 1 end
    end
    return n
end

-- (0.35.1011) Pure: where a row's price came from: "exp" (an experiment's plan), "yours" (typed in the row), "flow".
function P.HowOf(row)
    if not row then return nil end
    return row.held and "exp" or (row.yours and "yours" or "flow")
end

-- (0.35.1005) Pure: an item's name in its quality's colour (as the game writes it in bags and links).
-- colors: ITEM_QUALITY_COLORS (passed in by tests).
function P.NameText(row, colors)
    if not row then return "" end
    colors = colors or _G.ITEM_QUALITY_COLORS
    local c = row.quality and colors and colors[row.quality]
    local hex = c and (c.hex or (c.r and string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)))
    return hex and (hex .. tostring(row.name) .. "|r") or tostring(row.name)
end
function P.IconOf(row)
    local get = ns.api and ns.api.ItemIcon
    local ok, tex = pcall(function() return get and row and row.id and get(row.id) end)
    return ok and tex or "Interface\\Icons\\INV_Misc_QuestionMark"
end
-- Lights the row's item in your bags (Flow's yellow frame round each slot: BagIcons.lua B.Highlight).
-- -> how many slots were lit (0: the bags are shut, or it's in none of them)
function P.LightRow(row)
    local B = ns.bagIcons
    if not (B and B.Highlight) then return 0 end
    local ok, n = pcall(B.Highlight, row and row.id or nil)
    return ok and n or 0
end
-- (26.51.10) Rules whose reason a Sell row's tooltip says, word for word: a Waylaid Crate's (CrateValue.lua),
-- what it fetches empty against what filling it would cost.
-- (26.52.76) And your own choice's.
P.WHY_RULES = { waylaidCrate = true, yourChoice = true }
-- Pure: the lines under the game's tooltip. lit: slots lit in the bags; why: the row's reason (P.WHY_RULES), or nil;
-- alt: Alt + click opens the chart (the setting); price: why it asks what it asks (PriceLearn.lua LN.Why), or nil.
function P.HoverLines(lit, why, alt, price)
    local out = {}
    if type(price) == "string" and price ~= "" then out[#out + 1] = price end
    if type(why) == "string" and why ~= "" then out[#out + 1] = "Why it's listed: " .. why end
    out[#out + 1] = (lit or 0) > 0 and string.format("Lit up in your bags (%d slot%s).", lit, lit == 1 and "" or "s")
        or "Open your bags: Flow lights up each slot that holds it while you point here."
    out[#out + 1] = (alt and "Alt + click the row, or click the icon" or "Click the icon") .. ": its price chart and history."
    return out
end
-- A right-click on a row: off the list when you picked it (26.53.24), else its choices, if it has any.
function P.RightClick(r)
    if r and r.row and r.row.pick then
        GameTooltip:Hide()
        P.LightRow(nil)
        return ns.postPick.End(r.row.id)
    end
    return P.ChoiceClick(r)
end
-- (26.52.76) Sell it, or wear it after all, for gear that isn't bound (SellNotWear.lua).
-- -> true when its menu opened
function P.ChoiceClick(r)
    local row, SN = r and r.row, ns.sellNotWear
    if not (row and SN) then return false end
    GameTooltip:Hide()
    return SN.OpenMenu(row.id, row.name)
end
function P.HoverRow(r)
    local row = r and r.row
    if not row then return end
    local lit = P.LightRow(row)
    ns.Tip(r.icon or r, "ANCHOR_LEFT")
    local ok = pcall(function()
        if row.link then GameTooltip:SetHyperlink(row.link) else GameTooltip:SetItemByID(row.id) end
    end)
    if not ok then GameTooltip:AddLine(tostring(row.name), 1, 1, 1) end
    local K = ns.postPick
    if row.pick then
        for _, l in ipairs(K.Words(row, ns.auction.Icons)) do GameTooltip:AddLine(l:gsub("^%l", string.upper) .. ".", 1, 0.82, 0, true) end
        GameTooltip:AddLine(K.ENDS, 1, 1, 1, true)
    end
    for _, l in ipairs(P.HoverLines(lit, row.why, ns.priceChart and ns.priceChart.ClickOn(), row.learn and row.learn.why)) do GameTooltip:AddLine(l, 0.4, 0.8, 1, true) end
    if row.pick then GameTooltip:AddLine(K.OFF, 0.4, 0.8, 1, true)
    elseif ns.sellNotWear and ns.sellNotWear.CanChoose(row.id) then GameTooltip:AddLine(ns.sellNotWear.MENU_HINT, 0.4, 0.8, 1, true) end
    GameTooltip:Show()
    r.flowLit = lit
end
function P.LeaveRow(r)
    GameTooltip:Hide()
    P.LightRow(nil)
    if r then r.flowLit = nil end
end
-- The icon's click: the price chart and history (PriceChart.lua), as Alt + click.
function P.IconClick(r)
    local id = r and r.row and r.row.id
    local PC = ns.priceChart
    if not (id and PC and PC.Show) then return false end
    return (pcall(PC.Show, PC, id))
end

-- (0.35.1006) Pure: does a row get the reset button? Only when your own price is on it (not an
-- experiment's planned price: that one is the experiment's, `/flow exp price`).
function P.CanReset(row)
    return row ~= nil and row.yours == true and not row.held
end
-- Pure: the reset button's tooltip: Flow's price and what it's based on. now: time(); money: copper -> text.
function P.ResetLines(row, now, money)
    money = money or ns.Money
    local out = { "Back to Flow's price" }
    if not row then return out end
    if not row.flowEach then
        out[#out + 1] = "Flow has no price of its own for this yet (it hasn't seen one listed): the boxes empty, and the row goes until it has."
        return out
    end
    out[#out + 1] = string.format("Flow's price: %s each (yours: %s).", money(row.flowEach), money(row.each))
    if row.learn then out[#out + 1] = row.learn.why
    elseif row.seen then
        local age = row.seenAt and now and (now - row.seenAt) or nil
        out[#out + 1] = string.format("Based on the cheapest listing Flow last saw: %s%s, asked %s.", money(row.seen),
            age and (", " .. ((ns.auction and ns.auction.Ago) and ns.auction.Ago(age) or (math.floor(age / 60) .. " min")) .. " ago") or "",
            P.AllowCopper() and "1% under it" or "a silver under it, in whole silver")
    end
    if (row.raise or 0) > 0 then
        out[#out + 1] = string.format("Raised %d%%: this item sold within minutes of posting before.", math.floor(row.raise * 100 + 0.5))
    end
    if row.resale then out[#out + 1] = "Not under what you paid for it (bought to resell)." end
    return out
end
-- The reset button's click: your price goes, Flow's comes back (the count you set stays).
-- (0.35.1027) The row's Ladder button: Flow Price Ladder for it.
function P.LadderClick(r)
    local LD = ns.priceLadder
    if not (r and r.row and LD and LD.Open) then return false end
    return LD.Open(r.row)
end
function P.ResetRow(r)
    local row = r and r.row
    if not (row and row.id) then return false end
    P.SetYours(row.id, nil, false)
    for _, b in ipairs({ r.gold, r.silver, r.copper }) do ns.ui.Revert(b) end
    P:Fill()
    if frame then frame.status:SetText(string.format("%s: back to Flow's price%s.", tostring(row.name), row.flowEach and (" (" .. money(row.flowEach) .. ")") or "")) end
    return true
end

-- A click on "Post" (or "Post next").
-- (0.35.539) Keeps what a row's box holds, when it isn't what Flow showed in it
-- (so a click on Post never turns Flow's own price into "yours").
function P.Commit(r, b)
    if not (r and r.row and b and b.flowApply) then return false end
    local text = b:GetText() or ""
    if text == (b.flowShown or "") then return false end
    b.flowApply(r.row, text)
    b.flowShown = text
    return true
end
-- Pure: is the "Post N" button worth showing? Not when it would post just one:
-- then "Post 1" says it all.
function P.ShowPostN(row)
    return row ~= nil and (row.count or 1) > 1
end
-- Pure: the row a Post button posts: as listed, or one of it (Post 1).
function P.ForPost(row, one)
    if not row then return nil end
    if not one then return row end
    local copy = {}
    for k, v in pairs(row) do copy[k] = v end
    copy.count = 1
    return copy
end
-- A row's Post button (one: Post 1): what's in its boxes first, then the post.
function P.PostRow(r, one)
    if not (r and r.row) then return false end
    local id = r.row.id
    -- (0.35.541: the price in its three boxes: one changed box keeps all three together.)
    if not P.Commit(r, r.gold) then if not P.Commit(r, r.silver) then P.Commit(r, r.copper) end end
    P.Commit(r, r.count)
    local row
    for _, x in ipairs(P.List()) do if x.id == id then row = x end end
    return P:Click(P.ForPost(row or r.row, one))
end

function P:Click(row)
    if not row then return false end
    local ok, why, posted = P:Post(row)
    row = posted or row   -- (0.35.1053: priced again when its look-up came back after the row was made)
    -- (26.52.35: "Posted" is said once the auction house has taken it: P.PostSettled.)
    P.Say(ok and string.format("Posting %d x %s at %s each...", row.count, tostring(row.name), money(row.each))
        or ("|cffff7070" .. tostring(row.name) .. ": " .. tostring(why) .. "|r"))
    P.PaintPosts()
    -- (0.35.919: after a post held for its price's look-up, so the window shows the new price.)
    if not ok and C_Timer then C_Timer.After(2.5, function() if frame and frame:IsShown() then P:Fill() end end) end
    return ok, why, row
end

-- The Sell page, made inside Flow Auctions' window (parent) the first time.
function P.Page(parent)
    if not frame and parent then frame = build(parent) end
    return frame
end
-- (0.35.920) Opened by itself (/flow auctions show): Flow Auctions on its Sell view, the one window.
function P:Open()
    local H = ns.auctionHub
    if H then H:Show("sell") end
end
function P:Toggle()
    local H = ns.auctionHub
    if not H then return end
    if H.IsOpen() and H.view == "sell" then H:Hide() else H:Show("sell") end
end
function P._Frame() return frame end

ns:On("AUCTION_HOUSE_SHOW", function()
    open = true
    if ns.db.ah.postOff then return end
    -- (Once the bag lookups have had a moment: the prices decide what's listed.)
    if C_Timer then C_Timer.After(3, function()
        -- (0.35.470: on the Summary of the one Flow Auctions window, not straight on the list.)
        if not open then return end
        P.Spread(function(list, skipped, unpriced)
            if not open then return end
            P.LookUnpriced(unpriced)   -- (26.53.8: a hold ends here, whether or not there's anything to post or the bags were read again)
            if #list == 0 then return end
            P.With(list, skipped, unpriced, function() if ns.auctionHub then ns.auctionHub:Show("sum") else P:Open() end end)
        end)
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
-- Pure: bag slots of things to list. rows: D.Inventory's. (26.53.60: what they'd bring is ns.bagWorth's, the one sum the
-- Flow Top Bar shows too: it was the cheapest price Flow had seen, before the house's cut, whatever Flow would ask.)
--   allowCopper: false once the game has refused a price under a silver:
--   what's worth less than one each can't be listed, and isn't counted.
-- (26.52.76) And how many of them you chose to sell, not wear (SellNotWear.lua).
-- (26.53.8) And how many of the slots are only held for a look at the price: not said to be listed (they may turn out a
-- vendor's).
-- -> slots, chosen, held
function P.CantList(r, allowCopper) return allowCopper == false and type(r.ah) == "number" and r.ah < P.MIN end
function P.ToList(rows, allowCopper)
    local stacks, chosen, held = 0, 0, 0
    for _, r in ipairs(rows or {}) do
        if type(r) == "table" and r.action == "ah" and not r.bound and not P.CantList(r, allowCopper) then
            stacks = stacks + (r.stacks or 1)
            if r.listed then chosen = chosen + 1 end
            local c = type(r.check) == "table" and r.check or nil
            if c and c.hold then held = held + (r.stacks or 1) end
        end
    end
    return stacks, chosen, held
end
-- Pure: is the trip worth it? -> "must" (bags full), "worth", or nil. chosen: P.ToList's: one is enough.
function P.WorthTrip(stacks, free, min, chosen)
    stacks = stacks or 0
    if stacks <= 0 then return nil end
    if free ~= nil and free <= 1 then return "must" end
    if stacks >= (min or P.TRIP_STACKS) or (chosen or 0) > 0 then return "worth" end
    if free ~= nil and free <= 3 then return "worth" end
    return nil
end
-- Pure: the step's words. held: how many of the stacks are only to look up (P.ToList).
function P.TripText(stacks, value, must, money, held)
    held = held or 0
    local list = (stacks or 0) - held
    local parts = {}
    if list > 0 or held == 0 then
        parts[1] = string.format("list %d stack(s)%s", list, (value or 0) > 0 and (" (about " .. (money or ns.Money)(value) .. ")") or "")
    end
    if held > 0 then parts[#parts + 1] = string.format("look up the price of %d%s", held, list > 0 and " more" or " stack(s)") end
    return (must and "Bags full: " or "") .. "Auction house: " .. table.concat(parts, ", ")
end
-- Pure: why it's on the route. The held ones aren't said to sell best there: that's what the look-up tells.
function P.TripWhy(stacks, must, held)
    held = held or 0
    local list = (stacks or 0) - held
    local parts = {}
    if list > 0 then parts[1] = string.format("%d stack%s in %s sell best at the auction house", list, list == 1 and "" or "s", must and "them" or "your bags") end
    if held > 0 then parts[#parts + 1] = string.format("%d %s held until Flow has looked the price up there: listed, or a vendor's after that", held, held == 1 and "is" or "are") end
    return (must and "Your bags are full, and " or "") .. table.concat(parts, "; ") .. "."
end
ns:Register("navGoal", "auctionhouse", {
    collect = function()
        if ns.db.ah and ns.db.ah.off then return nil end
        if open then return nil end
        local D, S, B = ns.disposition, ns.services, ns.banker
        if not (D and D.Inventory and S and S.All) then return nil end
        local ok, rows = pcall(D.Inventory, D)
        if not ok then return nil end
        local stacks, chosen, held = P.ToList(rows, P.AllowCopper())
        local sum = ns.bagWorth and ns.bagWorth.sum   -- (nil for a moment after login: the step says no amount then)
        local value = sum and sum.ah or 0
        local free = ns.export and ns.export.BagsFree and ns.export.BagsFree() or nil
        local worth = P.WorthTrip(stacks, free, nil, chosen)
        if not worth then return nil end
        local okA, auctioneers = pcall(S.All, S, "auction", 20)
        local okB, bankers = pcall(S.All, S, "bank", 20)
        local points = {}
        for _, a in ipairs(okA and auctioneers or {}) do
            if not (B and B.TakesTurns and B.TakesTurns(a, okB and bankers or {})) then
                points[#points + 1] = { map = a.map, x = a.x, y = a.y, npc = a.name }
            end
        end
        if #points == 0 then return nil end
        local must = worth == "must"
        -- (0.35.651) Bags full pulls it forward only when an auction house is near (as a hand-in that frees
        -- slots, QuestBags.lua): a vendor near you takes the cheap things now (Vendor.lua V.TightSell).
        local near = true
        local QG = ns.questBags
        if must and QG and QG.YardsTo then
            local okY, yards = pcall(QG.YardsTo, { points = points })
            near = not (okY and yards and yards > QG.NEAR * 2)
        end
        return { {
            key = "auctionhouse", kind = "merchant", optional = not must or nil, weight = (must and near) and 0.8 or 1.2, points = points,
            title = "Flow Auctions",
            text = P.TripText(stacks, value, must, ns.auction and ns.auction.Money or nil, held),
            because = P.TripWhy(stacks, must, held),
            details = { "Things in your bags Flow would put on the auction house (materials your professions don't need, and what's over what they do need).",
                        "At the auctioneer, the Flow Auctions tab lists them with the price it would ask: one click posts each.",
                        must and "Your bags are full: planned even if it's a detour." or "Only planned when an auction house is roughly on your way." },
        } }
    end,
})

-- (26.53.110) On the step's card: the auctioneer it leads to is a neutral one. The step's words can't say it: it may lead to
-- any of several, and the route picks which.
function P.TripNote(goal)
    if goal.key ~= "auctionhouse" or not ns.auction.NeutralSpot(ns.nav:Spot(goal)) then return nil end
    return { "This one is a neutral auction house: " .. ns.houseFees.NeutralWords() .. ". What the step says you'd list is by your own side's prices and fees." }
end
ns:Register("stepNote", "neutralHouse", { order = 13, lines = P.TripNote })

-------------------------------------------------------------------------------
-- /flow auctions
-------------------------------------------------------------------------------
function P.Lines()
    local skipped, unpriced = {}, {}
    local list = P.List(skipped, unpriced)
    local out = { string.format("Flow Auctions: %d thing(s) to post%s; posting calls: %s; the house's cut Flow reckons with: %.1f%% (from your sale letters; %d%% until one is read)",
        #list, ns.db.ah.postOff and " (window off)" or "",
        (CA and CA.PostItem and CA.PostCommodity) and "there" or "missing", P.Cut() * 100, math.floor(P.CUT * 100 + 0.5)),
        ns.bagWorth and ns.bagWorth.Line() or nil }
    for _, r in ipairs(list) do
        out[#out + 1] = string.format("  %d x %s [%d]: ask %s each (seen %s, vendor %s): %s over a vendor", r.count, tostring(r.name), r.id, money(r.each), money(r.seen), money(r.vendor),
            money(math.floor((r.gain or 0) + 0.5))) .. (r.resale and " (a resale buy: asked at no less than it was bought to fetch)" or "")
    end
    for _, r in ipairs(skipped) do
        out[#out + 1] = string.format("  left for a vendor: %d x %s [%d]: ask %s each, vendor %s: %s less than a vendor", r.count, tostring(r.name), r.id, money(r.each), money(r.vendor),
            money(math.floor(math.abs(r.gain or 0) + 0.5)))
    end
    -- (26.53.8) Marked for the auction house and not in the list above: each with why. One where the mark and the list
    -- disagree is on the problems list too, by its rule (no names), so the next kind shows by itself.
    local okI, rows = pcall(function() return ns.disposition:Inventory() end)
    local left = okI and P.LeftOut(rows, list, skipped, unpriced, ns.auction and ns.auction.Ago or nil, money) or {}
    if #left == 0 then out[#out + 1] = okI and "  marked for the auction house, not listed: nothing" or "  marked for the auction house, not listed: the bags couldn't be read" end
    for _, e in ipairs(left) do
        out[#out + 1] = string.format("  marked for the auction house, not listed: %d x %s [%s]%s: %s", e.count, tostring(e.name), tostring(e.id), e.odd and " TO FIX" or "", e.why)
        if e.odd and ns.problems and ns.problems.Note then
            ns.problems.Note("auctions", "Posting.lua P.List", "marked for the auction house, but Flow Auctions doesn't list it and Flow Seller won't sell it: " .. tostring(e.kind))
        end
        if e.odd and not (ns.tests and ns.tests.running) then
            ns.db.ah.odd = P.KeepOdd(ns.db.ah.odd or {}, e, time(), ns.devMode and ns.devMode.loginAt and GetTime() - ns.devMode.loginAt or nil, #list)
        end
    end
    for i, o in ipairs(ns.db.ah.odd or {}) do
        if i == 1 then out[#out + 1] = "  where the mark and the list disagreed (the last ones, any session):" end
        out[#out + 1] = "    " .. P.OddLine(o, money)
    end
    for _, house in ipairs({ ns.houseFees.Own(), "Neutral" }) do for id, rec in pairs(P.Records(house)) do
        out[#out + 1] = string.format("  record at %s: %s [%d]: posted %d, unsold since its last sale %d, deposits lost since then %s%s", house, tostring(rec.name), id, rec.posted or 0, rec.expired or 0,
            money(rec.lost or 0), rec.gaveUp and "; given up: to a vendor" or "")
    end end
    return out
end
ns.commands.auctions = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then ns.db.ah.postOff = (arg == "off") or nil; ns:Print("Flow Auctions window " .. arg) return end
    if arg == "show" then P:Open() return end
    if arg == "forget" then ns.db.ah.posts, ns.db.ah.postsNeutral = {}, nil; ns:Print("Flow Auctions: forgot what didn't sell") return end
    for i, l in ipairs(P.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow auctions show   /flow auctions on|off   /flow auctions forget (what didn't sell)")
end
ns:Register("help", "auctions", { order = 57, title = "Flow Auctions", lines = {
    "Post anything else of yours: with Flow Auctions open, right-click it in your bags or drag it onto the window. Right-click its row to take it off.",
    "At the auction house, a window lists what Flow would post, with its price: one click posts each (the game needs your click).",
    "An item that keeps coming back unsold until the deposits outweigh the gain becomes a vendor item. /flow auctions.",
} })
