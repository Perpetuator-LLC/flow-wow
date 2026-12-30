-------------------------------------------------------------------------------
-- Flow - Items/Trader.lua
-- Flow Trader: deals on the auction house, each with a button (0.35.352).
--
-- "Look for arbitrage opportunities ... I can just sit there with the auction
-- house open and it will open up, and as it starts to identify opportunities
-- it can have buttons that I just click to execute the trades."
--
-- When Flow reads every listing of the auction house (it does when you open
-- it, at most every 15 minutes), each listing is checked for two things:
--
--   vendor   it's listed for less than a vendor pays for it. Buy it, sell it
--            to any vendor: the gain is certain, and it's small.
--   resell   it's listed at half or less of what this item has usually gone
--            for when Flow looked (the middle of its price history, from at
--            least four visits). Buy it, post it again: the gain is a guess.
--            The auction house keeps 5% of a sale, and that's taken off; the
--            deposit isn't, and nothing says it will sell.
--
-- Only things Flow wouldn't keep for you are offered (not a material your
-- professions use: a thing bought to sell must be one Flow sells). What you
-- buy comes by mail; from your bags the Flow Seller vendors it or Flow
-- Auctions posts it, by the rules they already go by.
--
-- Nothing is bought without a click, and the game wants a click for each
-- payment anyway:
--   Buy      looks the item up now (the scan may be minutes old) and works
--            out how many are still at or under the price, within what you
--            let Flow spend on one trade (a share of your gold);
--   Confirm  asks the game for the price of that many (stackable things), or
--            buys the next auction (single things);
--   Pay      (stackable things) pays the price the game quoted, if it's
--            still within the limit.
-- If the price moved above the limit meanwhile, the trade is dropped.
--
-- The game's auction calls differ between clients: which ones this one has
-- is in /flow trader and the diagnostics, and a missing one greys the button.
-------------------------------------------------------------------------------

local _, ns = ...
local T = {}
ns.trader = T

T.DEAL = 0.5          -- "resell": at this share of the usual price, or less
T.CUT = 0.05          -- the auction house's share of a sale, until your sale letters say (T.Cut)
-- (0.35.524) The share your sale letters show (Ledger.lua): a resale's gain is reckoned with it (26.51.39:
-- Disposition's reader, the one all three use).
T.Cut = ns.disposition.Cut
-- (0.35.525) The price Flow Auctions will ask for a thing seen at `price`
-- (Posting.lua's P.Price: a silver under, whole silver), or nil when it
-- wouldn't post it at all.
function T.Ask(price)
    local P = ns.posting
    if not (P and P.Price) then return price end
    local ok, ask = pcall(P.Price, price, nil, nil, P.AllowCopper and P.AllowCopper())
    if ok then return ask end
    return price
end
T.MIN_LOOKS = 4       -- visits an item's usual price needs
T.MIN_GAIN = 50       -- copper: a trade worth less than this isn't listed
T.SHARE = 0.25        -- of your gold, at most, on one trade
T.ROWS = 10
T.WIDTH = 680       -- (0.35.528: the table's columns; Flow Auctions is as wide)

local CA = C_AuctionHouse

function T.On() return not (ns.db and ns.db.trader and ns.db.trader.off) end
local function money(c) return (ns.auction and ns.auction.Money or ns.Money)(c) end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- The middle price of a flat history { at, price, at, price, ... }, and how
-- many visits it's from; nil with fewer than `min`.
function T.Usual(h, min)
    local prices = {}
    for i = 2, #(h or {}), 2 do prices[#prices + 1] = h[i] end
    if #prices < (min or T.MIN_LOOKS) then return nil, #prices end
    table.sort(prices)
    local mid = math.floor((#prices + 1) / 2)
    return (#prices % 2 == 1) and prices[mid] or (prices[mid] + prices[mid + 1]) / 2, #prices
end

-- One listing against an item's two limits. agg: that item's totals so far
-- (nil: none yet). -> agg (made when the listing is a deal), or nil.
--   vendor: what a vendor pays for one; usual: its usual price (either may be nil)
function T.Listing(agg, count, buyout, vendor, usual)
    if not (count and buyout) or count <= 0 or buyout <= 0 then return agg end
    local unit = buyout / count
    local underVendor = vendor and vendor > 0 and unit < vendor
    local underUsual = usual and usual > 0 and unit <= usual * T.DEAL
    if not (underVendor or underUsual) then return agg end
    agg = agg or { vq = 0, vc = 0, dq = 0, dc = 0, vendor = vendor, usual = usual }
    if underVendor then agg.vq, agg.vc = agg.vq + count, agg.vc + buyout end
    if underUsual then agg.dq, agg.dc = agg.dq + count, agg.dc + buyout end
    return agg
end

-------------------------------------------------------------------------------
-- Is it a market, and is this the exception? (0.35.455)
-------------------------------------------------------------------------------
-- "The Flow Trader is showing me some pretty ridiculous numbers ... there's so
-- many of these on the auction house that I don't know that we're going to
-- really get to play arbitrage. It needs to do a better job of realizing what's
-- currently market. Look at all the open orders."
--
-- 561 "deals", the first "2 x item 14557 for 2000g: usually 10000g each, about
-- +17000g". Checked against a day's public prices for the realm, not one of
-- the first ten was a deal: each was listed at or above what the item sells
-- for. Three things were wrong:
--   * "usually" was the middle of the cheapest price Flow had seen on each
--     visit, and a visit could be one page of a search, where the cheapest on
--     the page is whatever happens to be there. It ran 2 to 40 times over the
--     market. It's now from whole-house reads only (Auction.lua keeps those
--     apart, e.f), so it starts again from nothing: four reads before any
--     resale deal is listed.
--   * nothing looked at the other listings. Now every listing of an item is
--     counted (T.Seen), and a resale deal needs: enough listings to call it a
--     market (T.MIN_LISTINGS); the cheap ones to be the exception, at most
--     T.MAX_SHARE of what's listed (when most of the supply is at that price,
--     that IS the price); and a next seller above them, whose price is what
--     you could resell just under. The gain is worked out against that next
--     price when it's below the usual one.
--   * nothing looked at your gold. A deal is cut to what one trade may spend
--     (T.SHARE of your gold), and left out when that buys none.
T.MIN_LISTINGS = 5    -- auctions of an item, at least, for its prices to mean something
T.MAX_SHARE = 0.3     -- of what's listed: more than this at the low price is the market, not a deal

-- Pure: one listing into an item's count. depth: { q = units listed, n =
-- auctions, next = the cheapest price above `limit` } (nil: none yet).
function T.Seen(depth, count, unit, limit)
    if not (count and unit) or count <= 0 or unit <= 0 then return depth end
    depth = depth or { q = 0, n = 0 }
    depth.q, depth.n = depth.q + count, depth.n + 1
    if limit and unit > limit and (not depth.next or unit < depth.next) then depth.next = unit end
    return depth
end

-- Pure: do the other listings bear a resale deal out? -> true, or false and why.
--   cheap: units at the low price; depth: T.Seen's
function T.Sound(cheap, depth)
    if not depth then return false, "no count of its listings" end
    if (depth.n or 0) < T.MIN_LISTINGS then return false, "too few listings to call it a market" end
    if (cheap or 0) > (depth.q or 0) * T.MAX_SHARE then return false, "most of what's listed is at that price: that's the market" end
    if not depth.next then return false, "nobody is selling above it" end
    return true
end

-------------------------------------------------------------------------------
-- Only good bets, with a margin of safety (0.35.530)
-------------------------------------------------------------------------------
-- "Did you seriously suggest that I buy a bent spoon? It looks like it sells
-- for 37 copper to a vendor ... posted on the auction house for 49 silver.
-- Somebody's manipulating the data ... they were holding it on the auction
-- house at 2 gold for a week. And then all of a sudden they dropped it down
-- to almost 50 silver. And then we bought it." And: "account for the amount
-- of gold that we need to repost ... even if we have to post it twice and it
-- fails, we're more likely going to break even ... the vendor flips, we
-- probably only want to do those if they're over like 10, 20, maybe 50
-- silver in profit."
--
-- How it's done: someone lists a worthless thing (a Bent Spoon, grey boots)
-- at a high price and keeps it there for days. Nobody buys it, but every read
-- of the house sees it, so "its usual price" becomes that asking price. Then
-- they list one at a quarter of it: to anything that compares with the usual
-- price, that's a bargain, and it's their only real sale. So a resale deal
-- now also needs:
--   * not a grey (poor) thing, ever;
--   * a plain (white) thing, other than trade goods and recipes, whose usual
--     price is at most T.JUNK_X times what a vendor pays: past that it's an
--     asking price nobody pays (the spoon: over 500 times);
--   * a price that held still before this read: the highest of its earlier
--     reads at most T.SWING times the lowest (Rusted Chain Boots: 5g, 19s,
--     5g, 20s, 3g, 11s);
--   * a gain after the house's cut and one lost deposit (the first post
--     comes back unsold, the second sells) of at least the resale minimum
--     (50s unless you set it: /flow trader min resale <silver>);
--   * and if it never sells, what you lose selling it to a vendor after two
--     lost deposits at most half that gain. A thing a vendor pays well for is
--     a small risk (the Deadly Throwing Axe: 20s paid, 15s from a vendor), a
--     thing a vendor pays nothing for is all risk.
-- A vendor flip needs at least the vendor minimum (20s unless you set it:
-- /flow trader min vendor <silver>). The deposit is what your own posts cost
-- (Ledger.lua's L.DepositRate: a fifth of what a vendor pays, on this game).
T.JUNK_X = 20         -- a plain thing's usual price, at most this many times the vendor's
T.SWING = 4           -- its earlier reads: highest at most this many times the lowest
T.SAFETY = 2          -- the gain, at least this many times what it loses if it never sells
T.VENDOR_X = 1.5      -- (0.35.663) a thing a vendor sells: resold for at most this many times its price there
T.MIN_VENDOR = 2000   -- copper: a vendor flip worth less isn't listed
T.MIN_RESALE = 5000   -- copper: a resale worth less (after a lost deposit) isn't listed
function T.MinVendor() return tonumber(ns.db and ns.db.trader and ns.db.trader.minVendor) or T.MIN_VENDOR end
function T.MinResale() return tonumber(ns.db and ns.db.trader and ns.db.trader.minResale) or T.MIN_RESALE end

-- Pure: how far an item's earlier reads swing: the highest over the lowest,
-- leaving out the newest (that's the read that found the deal). nil: too few.
function T.Swing(h)
    local prices = {}
    for i = 2, #(h or {}), 2 do prices[#prices + 1] = h[i] end
    prices[#prices] = nil
    if #prices < 2 then return nil end
    local lo, hi = math.huge, 0
    for _, p in ipairs(prices) do
        if p > 0 then lo, hi = math.min(lo, p), math.max(hi, p) end
    end
    if hi <= 0 or lo == math.huge then return nil end
    return hi / lo
end

-- Pure: what a resale stands to gain and to lose. -> upside, downside, deposit
--   row: { qty, cost, resale }; vendor: for one; rate: deposit per copper of vendor price
function T.Risk(row, vendor, cut, rate)
    local qty = row.qty or 1
    local deposit = math.floor((rate or 0.2) * (vendor or 0) * qty + 0.5)
    local upside = (row.resale or 0) * (1 - (cut or T.CUT)) * qty - (row.cost or 0) - deposit
    local downside = math.max(0, (row.cost or 0) - (vendor or 0) * qty) + 2 * deposit
    return upside, downside, deposit
end

-- Pure: why a deal isn't worth taking, or nil when it is.
--   info: { quality, class (item class number), vendor, hist (whole-house reads) }
--   opts: { cut, rate, minVendor, minResale }
function T.Judge(row, info, opts, coin)
    coin = coin or money
    info, opts = info or {}, opts or {}
    if row.kind == "vendor" then
        if (row.gain or 0) < (opts.minVendor or T.MIN_VENDOR) then
            return "a vendor flip under " .. coin(opts.minVendor or T.MIN_VENDOR)
        end
        return nil
    end
    if row.kind ~= "resell" then return nil end
    if info.quality == 0 then return "a grey thing: never bought to resell" end
    -- (0.35.663) A vendor sells it: nobody pays much over that. "Round Buckler, our tooltip now tells me
    -- that these things can be bought from a vendor, so we know that they're trash ... they bid us by
    -- positioning the prices much higher": listings from 94s down to 7s, and Flow bought at 7s to resell
    -- at the middle. On the auction house a vendor's goods go for up to about half again its price
    -- (T.VENDOR_X; dyes and spices, 13 days of prices), not the wall someone painted.
    -- (0.35.665: plain armour and weapons only: recipes and limited stock do fetch 2 to 5 times.)
    local gear = (info.class == 2 or info.class == 4) and (info.quality or 1) <= 1
    local resale = row.resale or row.usual or 0
    if gear and info.vendorBuy and resale > info.vendorBuy * T.VENDOR_X then
        return string.format("a vendor sells it for %s: it won't fetch %s", coin(info.vendorBuy), coin(resale))
    end
    if gear and info.vendorSold and not info.vendorBuy then
        return "a vendor sells it, at a price Flow hasn't seen yet: it can't fetch much more than that"
    end
    local vendor = info.vendor or 0
    if info.quality == 1 and info.class ~= 7 and info.class ~= 9 and vendor > 0 and (row.usual or 0) > vendor * T.JUNK_X then
        return "a plain thing whose usual price is far over what a vendor pays: an asking price, not a market"
    end
    local swing = T.Swing(info.hist)
    if swing and swing > T.SWING then return "its price swings too much between reads: someone is playing it" end
    local up, down, deposit = T.Risk(row, vendor, opts.cut, opts.rate)
    row.upside, row.downside, row.deposit = up, down, deposit
    if up < (opts.minResale or T.MIN_RESALE) then return "less than " .. coin(opts.minResale or T.MIN_RESALE) .. " after a lost deposit" end
    if down * T.SAFETY > up then return "too much to lose if it never sells" end
    return nil
end

-- Pure: a deal cut to what you may spend. -> qty, cost (0, 0: none affordable).
function T.Afford(qty, cost, budget)
    if not budget then return qty, cost end
    if qty <= 0 or cost <= 0 then return 0, 0 end
    if cost <= budget then return qty, cost end
    local each = cost / qty
    local n = math.floor(budget / each)
    if n <= 0 then return 0, 0 end
    return n, math.floor(each * n + 0.5)
end

-- The deals, the most gain first. aggs: { [itemID] = agg }; name(id) -> name;
-- ok(id) -> may this item be traded (false: Flow keeps it for you).
--   -> { { id, name, kind = "vendor" | "resell", qty, cost, gain, limit } }
-- A vendor deal is listed for an item when there is one (certain beats a guess).
-- depths (0.35.455): { [itemID] = T.Seen's count }: with it, a resale deal has
-- to be borne out by the item's other listings (T.Sound) and its gain is
-- against the next seller's price; budget: copper one trade may spend
-- (T.Afford). Without them: as before (the tests of the older rules).
-- -> the deals, and how many were left out by each reason: { [why] = n }
-- breathe (26.53.36): called between items, by who spreads it over frames (WholeList.lua: thousands of items).
function T.Deals(aggs, name, ok, minGain, depths, budget, cut, askOf, guard, breathe)
    local out, dropped = {}, {}
    local function drop(why) dropped[why] = (dropped[why] or 0) + 1 end
    for id, a in pairs(aggs or {}) do
        if breathe then breathe() end
        if not ok or ok(id) then
            local row
            if a.vq > 0 then
                local qty, cost = T.Afford(a.vq, a.vc, budget)
                if qty > 0 then
                    row = { id = id, kind = "vendor", qty = qty, cost = cost, gain = a.vendor * qty - cost, limit = a.vendor }
                else
                    drop("more than one trade may spend")
                end
            elseif a.dq > 0 then
                local depth = depths and depths[id] or nil
                local sound, why = true, nil
                if depths then sound, why = T.Sound(a.dq, depth) end
                if not sound then
                    drop(why)
                else
                    -- What it could be sold for: just under the next seller, never over the usual price.
                    local resale = a.usual
                    if depth and depth.next and depth.next < resale then resale = depth.next end
                    -- (0.35.525) And what Flow Auctions will really ask for it: a silver under
                    -- that, in whole silver (T.Ask). For a thing worth a silver or two, that
                    -- silver was most of the gain Flow Trader counted on.
                    resale = (askOf or T.Ask)(resale) or 0
                    local qty, cost = T.Afford(a.dq, a.dc, budget)
                    if qty <= 0 then
                        drop("more than one trade may spend")
                    else
                        row = { id = id, kind = "resell", qty = qty, cost = cost,
                                gain = resale * (1 - (cut or T.Cut())) * qty - cost, limit = a.usual * T.DEAL, usual = a.usual,
                                next = depth and depth.next or nil, listed = depth and depth.q or nil, resale = resale }
                    end
                end
            end
            -- (0.35.530) Only good bets: the thresholds, the quality, the market's
            -- history and the margin of safety (T.Judge).
            if row and guard then
                local okG, why = pcall(guard, id, row, a)
                if okG and why then drop(why); row = nil end
            end
            if row and row.gain >= (minGain or T.MIN_GAIN) then
                row.name = (name and name(id)) or ("item " .. id)
                out[#out + 1] = row
            elseif row then
                drop("too little to gain")
            end
        end
    end
    table.sort(out, function(x, y)
        if x.gain ~= y.gain then return x.gain > y.gain end
        return x.id < y.id
    end)
    return out, dropped
end

-- What to buy from an item's listings as they are now. listings: cheapest
-- first, { { unit, qty, auction = id or nil, buyout = n or nil } }; limit:
-- the most to pay for one; budget: copper to spend at most.
-- Stackable things can be bought in part; a single auction is all or nothing.
--   -> { qty, cost, auctions = { { id, buyout } } }
-- max: buy this many at most (a step that needs 8 buys 8; nil: all of them).
function T.Pick(listings, limit, budget, max)
    local pick = { qty = 0, cost = 0, auctions = {} }
    for _, l in ipairs(listings or {}) do
        if not (l.unit and l.qty) or l.unit > limit or l.qty <= 0 then break end
        if max and pick.qty >= max then break end
        local left = (budget or math.huge) - pick.cost
        if l.auction then
            local price = l.buyout or (l.unit * l.qty)
            if price <= left then
                pick.qty, pick.cost = pick.qty + l.qty, pick.cost + price
                pick.auctions[#pick.auctions + 1] = { id = l.auction, buyout = price, qty = l.qty }   -- (qty: 0.35.529, for the log)
            end
        else
            local n = math.min(l.qty, math.floor(left / l.unit), max and (max - pick.qty) or l.qty)
            if n <= 0 then break end
            pick.qty, pick.cost = pick.qty + n, pick.cost + n * l.unit
        end
    end
    return pick
end

-- What your route has you buy at the auction house (0.35.353). "The route is
-- telling me to go to the auction house and buy 8 Dig Rats ... it'd be really
-- nice if Flow had a button that would search for that item right away, since
-- it's part of my current objective." Those steps head Flow Trader's list,
-- each with the same Buy button.
T.ROUTE_OVER = 3   -- a step's item is bought at up to this many times the price Flow last saw
-- Pure: goals: the route's steps. What each buys, how many, for how much and where is its goal.buys, set by whoever
-- makes the step (26.52.30, Nav/BuySteps.lua): a vendor's isn't listed, and nothing is read from its words or its
-- kind. "Buy 9 Rockscale Cod" for Well Fed food had another kind and was left out without a word.
--   -> { { id, name, kind = "route", qty, cost, limit, text, need, held, parts } }, and the steps whose
--      need is met by what you hold: { { id, name, need, held, parts } }
-- (26.51.41) extraOf(id, name, quest) -> what you hold of it that the step's count doesn't know of, and
-- its parts ({ bags, bank, mail, coming }). "After I buy things on the buy window, it doesn't update, and
-- so it just keeps showing them. So I don't know if I'm like overbuying stuff": what you buy comes by
-- mail, and a quest counts only your bags, so the step said "Buy 2 Bloodbelly Fish" until you took the
-- letter, and each click bought 2 more. Now a quest's step (g.questLeft: what the quest still lacks, your
-- bags counted) takes off your bank, your mailbox and what's on its way (BuyLog.lua); any other buy step
-- takes off your mailbox and what's on its way. Nothing left to buy: off the list, at once.
function T.RouteNeeds(goals, extraOf)
    local out, met = {}, {}
    for _, it in ipairs(ns.buySteps.Merge(goals, extraOf)) do
        if it.left > 0 then
            local each = it.price and it.price > 0 and it.price or nil
            out[#out + 1] = { id = it.id, name = it.name, kind = "route", qty = it.left, cost = each and math.ceil(each * it.left - 1e-6) or nil,
                              limit = each and each * T.ROUTE_OVER or math.huge, text = table.concat(it.texts, "; and "), max = it.left,
                              need = it.need, held = it.held, parts = it.parts }
        else
            met[#met + 1] = { id = it.id, name = it.name, need = it.need, held = it.held, parts = it.parts }
        end
    end
    return out, met
end
-- What you hold of an item that a buy step's count doesn't know of (BuyLog.lua BL.Held). quest: the step
-- is a quest's (its count is your bags): the bank too.
function T.ExtraOf(id, name, quest)
    local BL = ns.buyLog
    if not (BL and BL.Held) then return 0, nil end
    local parts = BL.Held(id, name)
    local n = (parts.mail or 0) + (parts.coming or 0) + (quest and (parts.bank or 0) or 0)
    return n, parts
end
function T.Needs()
    local BS = ns.buySteps
    if not (ns.nav and ns.nav.Goals and BS) then return {}, {} end
    local ok, rows, met = pcall(function() return T.RouteNeeds(BS.Goals(), T.ExtraOf) end)
    if not ok then
        -- (26.52.30: an empty list with no reason is how a step was lost; said now.)
        if ns.buyLog and ns.buyLog.Problem then ns.buyLog.Problem("buy list", "the route's buy list couldn't be made: " .. tostring(rows)) end
        return {}, {}
    end
    return rows, met
end
-- Pure (26.52.30): the route's rows in a few words: "9 Rockscale Cod, 5 Earthroot and 2 more".
function T.NeedWords(rows, most)
    local out = {}
    most = most or 3
    for i, r in ipairs(rows or {}) do
        if i <= most then out[#out + 1] = string.format("%d %s", r.qty or 1, tostring(r.name or "?")) end
    end
    local more = #(rows or {}) - #out
    return table.concat(out, ", ") .. (more > 0 and string.format(" and %d more", more) or "")
end
-- Pure (26.52.30): the filter to open with. One you left on "Vendor flips" or "Resale" hid what your route sent you for.
function T.OpenFilter(filter, routeRows)
    if (routeRows or 0) > 0 and filter ~= "route" then return "all" end
    return filter
end
-- The window's lines: what your route needs, then the deals.
local nameOf   -- (below: an item's name)
function T.Rows()
    local out = T.Needs()
    for _, d in ipairs(T.deals) do
        -- A name the game didn't have at the read: asked again each time the list is drawn.
        if type(d.name) == "string" and d.name:find("^item %d+$") and nameOf then d.name = nameOf(d.id) or d.name end
        out[#out + 1] = d
    end
    return out
end

-- Pure: a deal's line.
function T.Line(row, coin)
    coin = coin or money
    if row.kind == "route" then
        return string.format("%d x %s  |cff66ccfffor your route|r%s", row.qty, row.name, row.cost and ("  (about " .. coin(row.cost) .. ")") or "")
    end
    if row.kind == "vendor" then
        return string.format("%d x %s for %s: a vendor pays %s  |cff40ff40+%s|r", row.qty, row.name, coin(row.cost), coin(row.limit * row.qty), coin(row.gain))
    end
    if row.next then
        return string.format("%d x %s for %s: the next seller asks %s each (%d listed)  |cffffd100about +%s|r", row.qty, row.name, coin(row.cost),
            coin(row.next), row.listed or 0, coin(row.gain))
    end
    return string.format("%d x %s for %s: usually %s each  |cffffd100about +%s|r", row.qty, row.name, coin(row.cost), coin(row.usual), coin(row.gain))
end

-------------------------------------------------------------------------------
-- The list as a table (0.35.528). "It shows the number times, and then it just
-- says an ID ... It'd be nice if that was an actual wow item, with the
-- brackets, and I could click on it and see what the item is, and then it
-- explains what it's going to do ... it runs off the page ... maybe use a
-- table with the actual list of items and what's going to happen and why ...
-- filters for just vendor markup arbitrage opportunities versus actually
-- thinking we're going to play the market."
-------------------------------------------------------------------------------
-- The filters: what kind of trade each shows.
T.FILTERS = {
    { key = "all",    label = "All" },
    { key = "vendor", label = "Vendor flips", tip = "Listed under what a vendor pays: buy, sell to any vendor. The gain is certain." },
    { key = "resell", label = "Resale", tip = "Listed far under its usual price: buy, post again. A bet on the market: it may not sell, and the deposit is lost when it doesn't." },
    { key = "route",  label = "For your route", tip = "Things a step on your route needs." },
}
function T.Filter() return (ns.db and ns.db.trader and ns.db.trader.filter) or "all" end
-- Pure: the rows a filter shows, and how many each filter would.
function T.FilterRows(rows, key)
    local out, counts = {}, { all = 0, vendor = 0, resell = 0, route = 0 }
    for _, r in ipairs(rows or {}) do
        local k = r.kind or "resell"
        counts.all = counts.all + 1
        counts[k] = (counts[k] or 0) + 1
        if key == nil or key == "all" or key == k then out[#out + 1] = r end
    end
    return out, counts
end

-- An item's link ([Name] in its colour), or nil while the game loads it.
function T.LinkOf(id)
    if not id then return nil end
    local ok, _, link = pcall(function() return ns.api.ItemInfo and ns.api.ItemInfo(id) end)
    if ok and type(link) == "string" and link ~= "" then return link end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nil
end

-- Pure: a deal's cells: what you pay, what then happens, the gain.
--   name: its link or name; coin(copper) -> text
function T.Cells(d, name, coin)
    coin = coin or money
    local item = string.format("%d x %s", d.qty or 1, tostring(name or d.name or ("item " .. tostring(d.id))))
    if d.kind == "route" then
        return item, d.cost and coin(d.cost) or "?", "|cff66ccffa step on your route needs it|r", ""
    end
    local pay = coin(d.cost or 0)
    local after
    if d.kind == "vendor" then
        after = string.format("sell to a vendor: %s each", coin(d.limit or 0))
    else
        after = string.format("post at %s each%s", coin(d.resale or d.usual or 0),
            d.next and string.format(" (next %s, %d listed)", coin(d.next), d.listed or 0) or "")
    end
    local gain = string.format(d.kind == "vendor" and "|cff40ff40+%s|r" or "|cffffd100+%s|r", coin(math.floor((d.gain or 0) + 0.5)))
    return item, pay, after, gain
end

-- Pure: the button of a row at the job's stage: its words (what a press does next), whether it can be
-- pressed, and why not. has: T.Has's calls, with slot = false while the game's message slot is busy;
-- open: the auction house is (false: shut; nil: not said).
-- (26.51.41) "It says quoting, and then it comes back ... sometimes it yells at me and says it can't do
-- this while it's scanning." A press while Flow read prices was refused with a line in chat; the button
-- never said so. Now a press is never refused for that (the look-up goes first in line, Auction.lua),
-- and what can't be done now is greyed with its reason.
T.PURCHASE = { quoting = true, quoted = true, paying = true }
-- dear: this row's item was found listed over Flow's limit a moment ago (T.DearOf): greyed, with the price,
-- instead of a press that looks it up, finds it too dear, and leaves the row for the next press, again.
function T.Button(job, id, has, open, dear)
    has = has or {}
    if open == false then return "Buy", false, "Open the auction house first." end
    if not job or job.id ~= id then
        if job and T.PURCHASE[job.stage] then return "Buy", false, string.format("Finishing %s first.", tostring(job.name)) end
        if dear then
            return "Too dear", false, string.format("Listed at %s each now; Flow pays at most %s for your route (%d times what it last saw). It asks again in %d min.",
                money(math.floor(dear.unit or 0)), money(math.floor(dear.limit or 0)), T.ROUTE_OVER, math.ceil(T.DEAR_SECS / 60))
        end
        if not has.search then return "Buy", false, "This game has no auction search Flow can use." end
        return "Buy", true, nil
    end
    if job.stage == "search" then return "Looking up...", false, "Flow is looking it up: the button comes back with what's listed." end
    if job.stage == "quoting" then return "Getting price...", false, "The game is working out the price." end
    if job.stage == "paying" then return "Paying...", false, "The game is taking the payment." end
    local busy = has.slot == false and "The game is busy with another message: the button comes back in a moment." or nil
    if job.stage == "ready" then
        if job.commodity then
            if not has.commodity then return "Buy " .. (job.qty or 0), false, "This game can't buy stackable things through Flow." end
            return "Buy " .. (job.qty or 0), not busy, busy
        end
        local label = string.format("Buy %d of %d", (job.done or 0) + 1, #(job.auctions or {}))
        if not has.item then return label, false, "This game can't buy auctions through Flow." end
        return label, not busy, busy
    end
    if job.stage == "quoted" then
        if not has.commodity then return "Pay " .. money(job.total or 0), false, "This game can't buy stackable things through Flow." end
        return "Pay " .. money(job.total or 0), not busy, busy
    end
    return "Buy", has.search and true or false, nil
end

-- Pure: copper to spend on one trade.
function T.Budget(gold, share) return math.floor((gold or 0) * (share or T.SHARE)) end

-------------------------------------------------------------------------------
-- Reading the full list (Auction.lua calls these)
-------------------------------------------------------------------------------
local aggs, vendorOf, usualOf, depths = {}, {}, {}, {}
T.deals, T.readAt = {}, nil

local function vendorPrice(id)
    local v = vendorOf[id]
    if v == nil then
        local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local ok, name, _, _, _, _, _, _, _, _, _, price = pcall(get, id)
        -- (Not loaded: false for this read; the game is asked, the next read has it.)
        v = (ok and name and tonumber(price)) or false
        if not (ok and name) and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
        vendorOf[id] = v
    end
    return v or nil
end
local function usualPrice(id)
    local u = usualOf[id]
    if u == nil then
        local prices = ns.auction and ns.auction.Prices and ns.auction:Prices() or {}
        local e = prices[id]
        -- (0.35.455: from whole-house reads only, e.f: a page of a search isn't the market.)
        u = (e and e.f and T.Usual(e.f)) or false
        usualOf[id] = u
    end
    return u or nil
end
function T.ReadStart()
    wipe(aggs); wipe(vendorOf); wipe(usualOf); wipe(depths)
end
function T.ReadListing(id, count, buyout)
    local usual = usualPrice(id)
    aggs[id] = T.Listing(aggs[id], count, buyout, vendorPrice(id), usual)
    -- Every listing is counted, deal or not (T.Seen): the others say whether a cheap one is a deal.
    if count and buyout and count > 0 then
        depths[id] = T.Seen(depths[id], count, buyout / count, usual and usual * T.DEAL or nil)
    end
end
-- An item's name: what the game has now, asked for when it hasn't (0.35.455:
-- "it says 2 x item, but it doesn't tell me what item").
nameOf = function(id)
    local ok, name = pcall(function() return ns.api.ItemInfo and ns.api.ItemInfo(id) end)
    if ok and type(name) == "string" and name ~= "" then return name end
    if C_Item and C_Item.GetItemNameByID then
        local okN, n = pcall(C_Item.GetItemNameByID, id)
        if okN and type(n) == "string" and n ~= "" then return n end
    end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nil
end
-- May Flow trade this item for you? Not one it keeps (a material, a quest thing).
function T.Tradable(id)
    local D = ns.disposition
    if not (D and D.DecideId) then return true end
    local ok, v = pcall(D.Paced, D.DecideId, D, id)   -- (T.Deals rests between two)
    if not ok or type(v) ~= "table" then return true end
    return v.action ~= "keep" and v.action ~= "equip"
end
-- (0.35.530) What T.Judge needs to know of an item: its quality, kind, the
-- vendor's price and its whole-house reads.
function T.InfoOf(id)
    local info = { vendor = vendorPrice(id) }
    -- (0.35.663) What a vendor sells it for (seen at a vendor), and whether one does at all.
    info.vendorBuy = ns.db.prices and ns.db.prices[id] or nil
    local IS = ns.itemSource
    local okS, src = pcall(function() return IS and IS.Info and IS.Info(id) end)
    info.vendorSold = (okS and src and #(src.vendors or {}) > 0) or info.vendorBuy ~= nil
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, _, quality, _, _, _, _, _, _, _, _, class = pcall(get, id)
    if ok and name then info.quality, info.class = tonumber(quality), tonumber(class) end
    if info.quality == nil and C_Item and C_Item.GetItemQualityByID then
        local okQ, q = pcall(C_Item.GetItemQualityByID, id)
        if okQ then info.quality = tonumber(q) end
    end
    local prices = ns.auction and ns.auction.Prices and ns.auction:Prices() or {}
    info.hist = prices[id] and prices[id].f or nil
    return info
end
function T.Guard(id, row)
    local L = ns.ledger
    return T.Judge(row, T.InfoOf(id), { cut = T.Cut(), rate = L and L.DepositRate and L.DepositRate() or 0.2,
        minVendor = T.MinVendor(), minResale = T.MinResale() })
end
-- at: when the list came (nil: now). Said and shown only while you're at the auction house (you may have left).
function T.ReadDone(at, breathe)
    local gold = T.Budget(GetMoney and GetMoney() or 0, ns.db.trader and ns.db.trader.share)
    T.deals, T.dropped = T.Deals(aggs, nameOf, T.Tradable, nil, depths, gold, nil, nil, T.Guard, breathe)
    T.readAt = at or time()
    local why = {}
    for reason, n in pairs(T.dropped or {}) do why[#why + 1] = n .. " " .. reason end
    table.sort(why)
    ns:Log("trader", string.format("full scan: %d deal(s)%s", #T.deals, #why > 0 and ("; left out: " .. table.concat(why, "; ")) or ""))
    if #T.deals > 0 and T.On() and T.IsOpen() then
        local best = T.deals[1]
        ns:Print(string.format("Flow Trader: %d deal(s) on the auction house; the best: %s", #T.deals, T.Line(best)))
        -- (0.35.528: "Flow Trader opened even though Flow Auctions was already open ... the
        -- sell and buy tab is really the same as that window." It opened as a window of
        -- its own beside Flow Auctions, whose Summary still said "no listing worth buying".
        -- Now it's Flow Auctions' Buy view: the open window follows; a shut one opens on Buy.)
        if not (ns.db.trader and ns.db.trader.quiet) then T.ShowDeals() end
    end
    local H, P = ns.auctionHub, ns.posting
    if H and H.IsOpen and H.IsOpen() and P then P.RefreshSoon(0) elseif T.frame and T.frame:IsShown() then T:Fill() end
end
-- Pure: where a read's deals go. hub: Flow Auctions is there; hubOpen: it's open.
--   -> "hub" (it follows by itself), "buy" (open it on Buy), "window" (no Flow Auctions)
function T.DealsGoTo(hub, hubOpen)
    if not hub then return "window" end
    return hubOpen and "hub" or "buy"
end
function T.ShowDeals()
    local H = ns.auctionHub
    local where = T.DealsGoTo(H ~= nil and H.Show ~= nil, H ~= nil and H.IsOpen ~= nil and H.IsOpen())
    if where == "buy" then H:Show("buy") elseif where == "window" then T:Show() end
    return where
end

-------------------------------------------------------------------------------
-- Buying: a click a step
T.job = nil
local ahOpen = false
-- Is the auction house open? (Flow's own function: the self-tests stand in for it.)
function T.IsOpen() return ahOpen end

-- (26.51.41) How long each step may take before Flow says so (and the buy log notes it).
T.SEARCH_WAIT = 20   -- seconds: a purchase's look-up, waiting in line behind one search in flight, the slot, one retry
T.QUOTE_WAIT = 8     -- seconds: the game's price for a quote
T.PAY_WAIT = 10      -- seconds: the game's word on a payment
T.READY_HOLD = 90    -- seconds a found listing holds Flow's other look-ups back, waiting for your press
T.DEAR_SECS = 300    -- (26.51.41) seconds a route item found over its limit stays greyed as "Too dear"
T.dear = {}
-- A route item found listed over its limit a moment ago: { unit, limit, at }, or nil.
function T.DearOf(id)
    local d = id and T.dear[id]
    if d and GetTime() - (d.at or 0) < T.DEAR_SECS then return d end
    return nil
end

-- The calls this client has.
function T.Has()
    return {
        search = CA ~= nil and CA.SendSearchQuery ~= nil and CA.MakeItemKey ~= nil,
        commodity = CA ~= nil and CA.StartCommoditiesPurchase ~= nil and CA.ConfirmCommoditiesPurchase ~= nil,
        item = CA ~= nil and CA.PlaceBid ~= nil,
    }
end
-- The game's calls, as Flow's own functions (the self-tests stand in for these, never for the game's).
function T.Quote(id, qty) return pcall(CA.StartCommoditiesPurchase, id, qty) end
function T.Pay(id, qty) return pcall(CA.ConfirmCommoditiesPurchase, id, qty) end
function T.Bid(auction, buyout) return pcall(CA.PlaceBid, auction, buyout) end
function T.CancelQuote() if CA and CA.CancelCommoditiesPurchase then pcall(CA.CancelCommoditiesPurchase) end end
function T.SlotReady()
    local AH = ns.auction
    if not (AH and AH.Ready) then return true end
    local ok, ready = pcall(AH.Ready)
    return not ok or ready ~= false
end
-- A purchase's look-up: first in line of Flow's one chain of searches (Auction.lua AH.LookNow, kind "buy"),
-- so it never meets another of Flow's searches and waits for the game's slot like them. (26.51.41: it was
-- sent beside the chain, and refused outright while the chain ran: "Flow is still reading prices; try
-- again in a moment", at every press for the minutes your bags and the whole list took.)
-- -> ok, how ("queued", "sent", or why not)
function T.Search(id, name)
    local AH = ns.auction
    if AH and AH.CanLook and AH.LookNow and AH.CanLook() then
        return AH.LookNow(id, name, "buy") and true or false, "first in line"
    end
    local okK, key = pcall(CA.MakeItemKey, id)
    if not (okK and key) then return false, "the game made no item key" end
    local ok, err = pcall(CA.SendSearchQuery, key, {}, false)
    return ok, ok and "sent" or tostring(err)
end
-- Pure: does a job hold Flow's other searches back? A quote or payment under way does, and a listing found
-- and waiting for your press (for T.READY_HOLD seconds): another search then could lose the quote.
function T.Holds(job, now)
    if not job then return false end
    if T.PURCHASE[job.stage] then return true end
    return job.stage == "ready" and (now or 0) - (job.readyAt or 0) < T.READY_HOLD
end
do
    local AH = ns.auction
    if AH and AH.holds then AH.holds.trader = function(kind) return kind ~= "buy" and T.Holds(T.job, GetTime()), "a purchase is under way" end end
end

local function log(kind, text, id) local BL = ns.buyLog if BL and BL.Add then BL.Add(kind, text, id) end end
local function drop(why)
    if T.job and T.job.stage == "quoted" then T.CancelQuote() end
    if why then
        ns:Print("Flow Trader: " .. why)
        log("dropped", tostring(T.job and T.job.name) .. ": " .. why, T.job and T.job.id)
    end
    T.job = nil
    if T.frame and T.frame:IsShown() then T:Fill() end
end
T._drop = drop

local function budget() return T.Budget(GetMoney and GetMoney() or 0, ns.db.trader and ns.db.trader.share) end

-- (26.51.41) What a route row still needs, counted now: your bags, bank, mailbox and what's on its way.
-- -> left (nil: not a route row: a deal has no need), need, held parts
function T.LeftOf(row)
    if not (row and row.kind == "route") then return nil end
    local rows, met = T.Needs()
    for _, r in ipairs(rows or {}) do if r.id == row.id then return r.qty, r.need, r.parts end end
    for _, r in ipairs(met or {}) do if r.id == row.id then return 0, r.need, r.parts end end
    return 0, row.need or row.qty, nil   -- (no step needs it any more)
end
-- Pure: the words when a route row's need is met. left/need/parts: T.LeftOf's.
function T.EnoughWords(name, left, need, parts)
    local BL = ns.buyLog
    if parts and need and BL and BL.EnoughWords then return BL.EnoughWords(name, need - math.max(0, left or 0), need, parts) end
    return string.format("No step on your route needs %s now: not buying it.", tostring(name))
end
-- How many route rows there are now (for the log: the list before and after).
local function listCount() local rows = T.Needs() return #(rows or {}) end

-- The button of a row was pressed: the next step of buying it. -> ok, why not
function T:Click(row)
    if not row then return false, "nothing to buy" end
    local function refuse(why)
        log("refused", string.format("%s: %s", tostring(row.name), why), row.id)
        return false, why
    end
    if not T.IsOpen() then return refuse("Open the auction house first.") end
    local has = T.Has()
    has.slot = T.SlotReady()
    local job = T.job
    local label, can, why = T.Button(job, row.id, has, true, row.kind == "route" and T.DearOf(row.id) or nil)
    local BL = ns.buyLog
    if BL and BL.Clicked then BL.Clicked(string.format("%s on %s (%s)", label, tostring(row.name), (job and job.id == row.id) and job.stage or "new"), row.id) end
    if not can then return refuse(why or "not now") end
    -- (26.51.41) Never past what a step needs: counted again at every press.
    local left, need, parts = T.LeftOf(row)
    if left and left <= 0 then
        local words = T.EnoughWords(row.name, left, need, parts)
        if job and job.id == row.id then drop(nil) end
        if not (ns.tests and ns.tests.running) then ns:Print("Flow Trader: " .. words) end
        if T.frame and T.frame:IsShown() then T:Fill() end
        return refuse(words)
    end
    if not job or job.id ~= row.id then
        -- Buy: look it up now.
        if job then drop(nil) end
        local okK, key = pcall(function() return CA.MakeItemKey(row.id) end)
        if not (okK and key) then return refuse("the game made no item key") end
        T.job = { id = row.id, name = row.name, kind = row.kind, limit = row.limit, max = left or row.max, need = need, stage = "search", key = key, at = GetTime(),
                  listBefore = listCount(),
                  resale = row.kind == "resell" and row.resale or nil }   -- (0.35.529: the price it was bought to be resold at, Ledger.lua)
        local ok, how = T.Search(row.id, row.name)
        log("search", string.format("%s [%d]%s: %s", tostring(row.name), row.id, left and string.format(", %d still needed of %d", left, need or left) or "",
            ok and how or ("not sent: " .. tostring(how))), row.id)
        if not ok then drop("the game refused the search.") return false, "the game refused the search" end
        local mine = T.job
        C_Timer.After(T.SEARCH_WAIT, function()
            if T.job == mine and mine.stage == "search" then
                drop(string.format("no answer from the auction house for %s in %d s. Press Buy again.", tostring(mine.name), T.SEARCH_WAIT))
                if BL and BL.Problem then BL.Problem("buy search", string.format("no answer in %d s", T.SEARCH_WAIT)) end
            end
        end)
        T:Fill()
        return true
    end
    if job.stage == "ready" and job.commodity then
        local qty = left and math.min(job.qty, left) or job.qty
        if qty < job.qty then
            log("capped", string.format("%s: %d found, %d still needed: asking for %d", tostring(job.name), job.qty, qty, qty), job.id)
            job.cost, job.qty = math.floor((job.cost or 0) * qty / job.qty + 0.5), qty
        end
        local ok, err = T.Quote(job.id, qty)
        log("quote", string.format("asked the price of %d x %s (Flow's pick %s, at most %s each): %s", qty, tostring(job.name), money(job.cost or 0),
            job.limit == math.huge and "no limit" or money(math.floor(job.limit or 0)), ok and "asked" or tostring(err)), job.id)
        if not ok then drop("the game refused to quote a price.") return false, "the game refused to quote a price" end
        job.stage, job.quoteAt = "quoting", GetTime()
        C_Timer.After(T.QUOTE_WAIT, function()
            if T.job == job and job.stage == "quoting" then
                drop(string.format("the game gave no price for %s in %d s. Press Buy again.", tostring(job.name), T.QUOTE_WAIT))
                if BL and BL.Problem then BL.Problem("buy quote", string.format("no price in %d s", T.QUOTE_WAIT)) end
            end
        end)
        T:Fill()
        return true
    elseif job.stage == "quoted" then
        if left and job.qty > left then
            drop(string.format("the price was for %d, and %d are still needed. Press Buy again.", job.qty, left))
            return false, "more than still needed"
        end
        local ok, err = T.Pay(job.id, job.qty)
        log("pay", string.format("paid %s for %d x %s: %s", money(job.total or 0), job.qty, tostring(job.name), ok and "sent" or tostring(err)), job.id)
        if not ok then drop("the game refused the purchase.") return false, "the game refused the purchase" end
        job.stage, job.payAt = "paying", GetTime()
        -- Counted as on its way now, so nothing more is bought while the game answers (taken off if it fails).
        if BL and BL.AddComing then BL.AddComing(job.id, job.qty, job.name) end
        C_Timer.After(T.PAY_WAIT, function()
            if T.job == job and job.stage == "paying" then
                log("pay", string.format("no word from the game on %d x %s in %d s: counted as bought; your mail will say", job.qty, tostring(job.name), T.PAY_WAIT), job.id)
                if BL and BL.Problem then BL.Problem("buy payment", string.format("no word from the game in %d s", T.PAY_WAIT)) end
                T.job = nil
                T:Fill()
            end
        end)
        T:Fill()
        return true
    elseif job.stage == "ready" then
        local a = job.auctions[(job.done or 0) + 1]
        if not a then drop(nil) return false, "nothing left of it" end
        local ok, err = T.Bid(a.id, a.buyout)
        log("pay", string.format("bought out %s for %s (%s in it): %s", tostring(job.name), money(a.buyout), tostring(a.qty or "?"), ok and "sent" or tostring(err)), job.id)
        if not ok then drop("the game refused the buyout.") return false, "the game refused the buyout" end
        job.done = (job.done or 0) + 1
        job.spent = (job.spent or 0) + a.buyout
        job.got = (job.got or 0) + (a.qty or 1)
        if BL and BL.AddComing then BL.AddComing(job.id, a.qty or 1, job.name) end
        -- (left counted this auction's units as still to buy: what's left after it is that less them.)
        if job.done >= #job.auctions or (left and left - (a.qty or 1) <= 0) then
            ns:Print(string.format("Flow Trader: bought %s for %s. It comes by mail.", tostring(job.name), money(job.spent)))
            -- (0.35.506: kept, so /flow trades can say whether it paid: Ledger.lua.)
            if ns.ledger then pcall(ns.ledger.Bought, job.id, job.name, job.got or job.done, job.spent, job.resale) end
            T.Done(job)
        end
        T:Fill()
        return true
    end
    return false, "not now"
end

-- A deal that's been taken leaves the list.
function T:Bought(id)
    for i, r in ipairs(T.deals) do if r.id == id then table.remove(T.deals, i) break end end
end
-- (26.51.41) A purchase done: off the list at once, the route told, the list before and after logged, and a
-- look a moment later that nothing still shows it.
function T.Done(job)
    T:Bought(job.id)
    T.job = nil
    local after = listCount()
    log("bought", string.format("%d x %s for %s; the route's buy list %d -> %d", job.got or job.qty or 0, tostring(job.name), money(job.total or job.spent or 0),
        job.listBefore or after, after), job.id)
    local N = ns.nav
    if N and N.Poke then pcall(N.Poke) end
    if T.frame and T.frame:IsShown() then T:Fill() end
    if C_Timer and C_Timer.After then C_Timer.After(1.5, function() pcall(T.CheckStale) end) end
end
-- Pure: the route rows a page shows whose need is met now. shown: the rows on the page; fresh: T.Needs().
function T.Stale(shown, fresh)
    local still = {}
    for _, r in ipairs(fresh or {}) do still[r.id] = r.qty end
    local BL = ns.buyLog
    if not (BL and BL.StillShown) then return {} end
    return BL.StillShown(shown, function(r) if r.kind == "route" then return still[r.id] or 0 end end)
end
-- A route row still shown after its need is met: a problem (the list didn't follow).
function T.CheckStale()
    local shown = {}
    local f = T.frame
    if f and f:IsShown() then for _, r in ipairs(f.rows) do if r:IsShown() and r.deal then shown[#shown + 1] = r.deal end end end
    local H = ns.auctionHub
    if H and H.IsOpen and H.IsOpen() and H.NextRow then
        local ok, r = pcall(H.NextRow, "route")
        if ok and r then shown[#shown + 1] = r end
    end
    for _, r in ipairs(T.Stale(shown, (T.Needs()))) do
        log("stale", string.format("%s [%d] still shown after its need was met", tostring(r.name), r.id), r.id)
        local BL = ns.buyLog
        if BL and BL.Problem then BL.Problem("buy list", string.format("item %d still shown after its need was met", r.id)) end
    end
end

-- Pure: a search's answer in words: how many listings, the cheapest, what Flow picked.
function T.AnswerWords(listings, pick, limit, secs)
    local first = listings and listings[1]
    local n = 0
    for _, l in ipairs(listings or {}) do n = n + (l.qty or 0) end
    return string.format("%d listing(s), %d listed, cheapest %s each; picked %d for %s (at most %s each), %.1f s after the press",
        #(listings or {}), n, first and money(math.floor(first.unit)) or "none", pick.qty or 0, money(math.floor(pick.cost or 0)),
        limit == math.huge and "no limit" or money(math.floor(limit or 0)), secs or 0)
end
-- The search answered: what's still at or under the limit?
local function results(listings, commodity)
    local job = T.job
    if not (job and job.stage == "search") then return end
    -- (A step on your route may take all your gold: it's what you came for.)
    local pick = T.Pick(listings, job.limit, job.kind == "route" and (GetMoney and GetMoney() or 0) or budget(), job.max)
    log("answer", tostring(job.name) .. ": " .. T.AnswerWords(listings, pick, job.limit, GetTime() - (job.at or GetTime())), job.id)
    if pick.qty <= 0 then
        local first = listings[1]
        local why
        if not first then
            why = tostring(job.name) .. " isn't listed any more."
        elseif first.unit > (job.limit or math.huge) then
            why = string.format("%s is at %s each now, over your limit of %s: not bought.", tostring(job.name), money(math.floor(first.unit)), money(math.floor(job.limit)))
            -- (26.51.41) A route row stays (the step still needs it), greyed "Too dear" a while, not looked up again at every press.
            if job.kind == "route" then T.dear[job.id] = { unit = first.unit, limit = job.limit, at = GetTime() } end
        else
            why = string.format("%s is at %s each: more than you can pay now.", tostring(job.name), money(math.floor(first.unit)))
        end
        local id, kind = job.id, job.kind
        drop(why)
        if kind ~= "route" then T:Bought(id) end
        if T.frame and T.frame:IsShown() then T:Fill() end
        return
    end
    job.stage, job.commodity, job.qty, job.cost, job.auctions, job.readyAt = "ready", commodity, pick.qty, pick.cost, pick.auctions, GetTime()
    ns:Log("trader", string.format("%s: %d at or under %s for %s (%s)", tostring(job.name), pick.qty, money(job.limit), money(pick.cost), commodity and "stackable" or "single"))
    if T.frame and T.frame:IsShown() then T:Fill() end
end
T._Results = results   -- (the self-tests: an answer as the game would give it)
ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID)
    local job = T.job
    if not (job and job.stage == "search" and CA and CA.GetNumCommoditySearchResults) then return end
    if itemID and itemID ~= job.id then return end
    local okN, n = pcall(CA.GetNumCommoditySearchResults, job.id)
    local list = {}
    for i = 1, math.min(okN and n or 0, 40) do
        local ok, r = pcall(CA.GetCommoditySearchResultInfo, job.id, i)
        if ok and type(r) == "table" and r.unitPrice and r.quantity then list[#list + 1] = { unit = r.unitPrice, qty = r.quantity } end
    end
    results(list, true)
end)
ns:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
    local job = T.job
    if not (job and job.stage == "search" and CA and CA.GetNumItemSearchResults) then return end
    if type(itemKey) == "table" and itemKey.itemID and itemKey.itemID ~= job.id then return end
    local okN, n = pcall(CA.GetNumItemSearchResults, job.key)
    local list = {}
    for i = 1, math.min(okN and n or 0, 40) do
        local ok, r = pcall(CA.GetItemSearchResultInfo, job.key, i)
        if ok and type(r) == "table" and r.auctionID and (r.buyoutAmount or 0) > 0 then
            -- (0.35.656) Never more in one listing than the item stacks to: six writs were written down
            -- as 209 (Ledger.lua L.BuyCounts mends the record from the letters). The game's number is logged.
            local qty = r.quantity or 1
            local stack = select(8, ns.api.ItemInfo(job.id))
            if tonumber(stack) and stack >= 1 and qty > stack then
                ns:Log("trader", string.format("%s: a listing said %d in it; it stacks to %d", tostring(job.name), qty, stack))
                qty = stack
            end
            list[#list + 1] = { unit = r.buyoutAmount / qty, qty = qty, auction = r.auctionID, buyout = r.buyoutAmount }
        end
    end
    table.sort(list, function(a, b) return a.unit < b.unit end)
    results(list, false)
end)
-- The game's price for a quote (unit, total: copper). Flow's own function, so the self-tests can give one.
function T.Priced(unit, total)
    local job = T.job
    if not (job and job.stage == "quoting") then return end
    total = tonumber(total) or 0
    log("quoted", string.format("%s for %d x %s (%s each), %.1f s after asking", money(total), job.qty or 0, tostring(job.name), money(tonumber(unit) or 0),
        GetTime() - (job.quoteAt or GetTime())), job.id)
    if total <= 0 or total > job.limit * job.qty + 1 then
        drop(string.format("the price of %s moved: %s for %d is over your limit. Not bought.", tostring(job.name), money(total), job.qty))
        return
    end
    job.stage, job.total = "quoted", total
    if T.frame and T.frame:IsShown() then T:Fill() end
end
ns:On("COMMODITY_PRICE_UPDATED", function(unit, total) T.Priced(unit, total) end)
ns:On("COMMODITY_PURCHASE_SUCCEEDED", function()
    local job = T.job
    if not (job and job.stage == "paying") then
        log("game", "a purchase went through (not one Flow was paying for)")
        return
    end
    ns:Print(string.format("Flow Trader: bought %d x %s for %s. It comes by mail.", job.qty, tostring(job.name), money(job.total or 0)))
    if ns.ledger then pcall(ns.ledger.Bought, job.id, job.name, job.qty, job.total or 0, job.resale) end
    job.got = job.qty
    T.Done(job)
end)
ns:On("COMMODITY_PURCHASE_FAILED", function()
    local job = T.job
    log("game", "the purchase failed" .. (job and (" (" .. tostring(job.name) .. ", " .. tostring(job.stage) .. ")") or ""), job and job.id)
    if job and (job.stage == "paying" or job.stage == "quoting") then
        local BL = ns.buyLog
        if job.stage == "paying" and BL and BL.AddComing then BL.AddComing(job.id, -(job.qty or 0), job.name) end
        drop("the purchase of " .. tostring(job.name) .. " failed (someone was quicker, or the price changed).")
    end
end)
-- (26.51.41) The buttons follow the game: a stage that answers, the game's slot coming free. A look twice a
-- second while the auction house is open; the page is drawn again only when something changed.
local tickSig
function T.Tick()
    local f, H = T.frame, ns.auctionHub
    if not ((f and f:IsShown()) or (H and H.IsOpen and H.IsOpen())) then return end
    local job = T.job
    local sig = string.format("%s:%s:%s", job and job.id or "-", job and job.stage or "-", tostring(T.SlotReady()))
    if sig == tickSig then return end
    tickSig = sig
    if f then pcall(T.Fill, T) elseif H and H.PaintButtons then pcall(H.PaintButtons, true) end
end
ns:On("AUCTION_HOUSE_SHOW", function()
    ahOpen = true
    if C_Timer and C_Timer.NewTicker and ns.perf and ns.perf.NewTicker and not T.ticker then T.ticker = ns.perf.NewTicker(0.5, function() pcall(T.Tick) end) end
    -- Your route sent you here to buy something: the window opens on it.
    C_Timer.After(0.8, function()
        if not ahOpen then return end
        local rows, met = T.Needs()
        if #rows > 0 then
            if ns.db.trader then ns.db.trader.filter = T.OpenFilter(ns.db.trader.filter, #rows) end
            if T.On() and ns.db.trader and not ns.db.trader.quiet then
                -- (0.35.470: on the Buy view of the one Flow Auctions window.)
                if ns.auctionHub then ns.auctionHub:Show("buy") else T:Show() end
            else
                -- (26.52.30: it doesn't open by itself for you: one line instead.)
                ns:Print(string.format("Your route has you buy here: %s. Flow Auctions has the button: Buy for my route.", T.NeedWords(rows)))
            end
        end
        log("list", string.format("the route's buy list: %d (%s)", #rows, #rows > 0 and T.NeedWords(rows, 20) or "nothing"))
        -- (26.52.30) Every step that buys here has its row, or it's on Flow's problems list.
        if ns.buySteps then pcall(ns.buySteps.Check, rows, met) end
    end)
end)
ns:On("AUCTION_HOUSE_CLOSED", function()
    ahOpen = false
    if T.ticker then T.ticker:Cancel(); T.ticker = nil end
    tickSig = nil
    if T.job then drop(nil) end
    if T.frame then T.frame:Hide() end
end)

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
-- (0.35.920) Flow Auctions' Buy page, made inside its window (parent: AuctionHub.lua's frame). It was a
-- window of its own ("Flow Trader") docked under the bar and raised apart from it. No title bar, strata,
-- position or close button of its own: the window has those.
local function build(parent)
    local f = CreateFrame("Frame", "FlowTrader", parent)
    f:SetSize(T.WIDTH, 108 + T.ROWS * 22)   -- (0.35.528: a table, with filters and a header)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f:EnableMouse(true)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 10, -6); f.note:SetPoint("TOPRIGHT", -10, -6)
    f.note:SetJustifyH("LEFT")
    -- (0.35.528) The filters: all, vendor flips, resale, for your route.
    f.filters = {}
    for i, fl in ipairs(T.FILTERS) do
        local b = CreateFrame("Button", nil, f)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.text:SetPoint("LEFT")
        b:SetSize(110, 16)
        if i == 1 then b:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -6) else b:SetPoint("LEFT", f.filters[T.FILTERS[i - 1].key], "RIGHT", 10, 0) end
        b:SetScript("OnClick", function() ns.db.trader.filter = fl.key; T:Fill() end)
        b:SetScript("OnEnter", function(self)
            if not fl.tip then return end
            ns.Tip(self, "ANCHOR_TOP")
            GameTooltip:AddLine(fl.label, 1, 0.82, 0)
            GameTooltip:AddLine(fl.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.filter = fl.key
        f.filters[fl.key] = b
    end
    -- The columns: what, what you pay, what then happens, the gain, the button.
    local COLS = { { "item", 210 }, { "pay", 64 }, { "after", 190 }, { "gain", 66 } }
    local function cells(parent, font)
        local out, x = {}, 0
        for _, c in ipairs(COLS) do
            local fs = parent:CreateFontString(nil, "OVERLAY", font)
            fs:SetPoint("LEFT", x, 0)
            fs:SetWidth(c[2])
            fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
            out[c[1]] = fs
            x = x + c[2] + 6
        end
        return out
    end
    f.header = CreateFrame("Frame", nil, f)
    f.header:SetHeight(16)
    f.header:SetPoint("TOPLEFT", f.filters[T.FILTERS[1].key], "BOTTOMLEFT", 0, -6)
    f.header:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    local hc = cells(f.header, "GameFontDisableSmall")
    hc.item:SetText("Item (point at it)"); hc.pay:SetText("You pay"); hc.after:SetText("Then"); hc.gain:SetText("Gain")
    f.rows = {}
    for i = 1, T.ROWS do
        local r = CreateFrame("Frame", nil, f)
        r:SetHeight(20)
        r:SetPoint("TOPLEFT", f.header, "BOTTOMLEFT", 0, -4 - (i - 1) * 22)
        r:SetPoint("RIGHT", f, "RIGHT", -10, 0)
        r.btn = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.btn:SetSize(86, 20)
        r.btn:SetPoint("RIGHT", 0, 0)
        r.cells = cells(r, "GameFontHighlightSmall")
        -- Pointing at the item: the game's own tooltip for it, then what Flow would do and why.
        r.hit = CreateFrame("Button", nil, r)
        r.hit:SetPoint("TOPLEFT"); r.hit:SetPoint("BOTTOMLEFT")
        r.hit:SetWidth(COLS[1][2])
        local function tip(self)
            local d = r.deal
            if not d then return end
            ns.Tip(self, "ANCHOR_RIGHT")
            local link = T.LinkOf(d.id)
            local okL = link and pcall(GameTooltip.SetHyperlink, GameTooltip, link)
            if not okL then GameTooltip:AddLine(tostring(d.name), 1, 1, 1) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Flow Trader", 1, 0.82, 0)
            for _, l in ipairs(T.Tip(d, T.job)) do GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
            if self == r.btn and r.btn.flowWhy then GameTooltip:AddLine(r.btn.flowWhy, 1, 0.5, 0.5, true) end
            GameTooltip:Show()
        end
        r.hit:SetScript("OnEnter", tip)
        r.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- (Shift-click: the item's link into your chat line, as anywhere in the game.)
        r.hit:SetScript("OnClick", function()
            local link = r.deal and T.LinkOf(r.deal.id)
            if link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
        end)
        r.btn:SetScript("OnClick", function() T:Click(r.deal) end)
        r.btn:SetScript("OnEnter", tip)
        r.btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- (26.52.68) Alt + click on the item or its button: its price chart, and nothing is bought.
        ns.priceChart.AltClick(r.hit, function() return r.deal and r.deal.id end)
        ns.priceChart.AltClick(r.btn, function() return r.deal and r.deal.id end)
        r:Hide()
        f.rows[i] = r
    end
    f.foot = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.foot:SetPoint("BOTTOMLEFT", 10, 8); f.foot:SetPoint("BOTTOMRIGHT", -10, 8)
    f.foot:SetJustifyH("LEFT")
    f:Hide()
    return f
end

-- Pure: a deal's tooltip.
function T.Tip(d, job)
    local out = {}
    if d.kind == "route" then
        out[#out + 1] = "A step on your route: " .. tostring(d.text or "buy it at the auction house") .. "."
        out[#out + 1] = d.cost and string.format("Flow buys the %d cheapest, at up to %d times the price it last saw (%s each at most).", d.qty, T.ROUTE_OVER, money(d.limit))
            or string.format("Flow buys the %d cheapest. It has seen no price for this, so look at the sum before you pay.", d.qty)
        -- (26.51.41) What it counts as yours: never more than still needed.
        if d.need and (d.held or 0) > 0 then
            local BL = ns.buyLog
            out[#out + 1] = string.format("Needed: %d; you have %d of them (%s), so %d to buy.", d.need, d.held, BL and BL.HeldWords(d.parts) or "", d.qty)
        end
        out[#out + 1] = "Never more than the step still needs: what you bought counts at once, on its way by mail."
        if job and job.id == d.id and job.stage == "ready" then out[#out + 1] = string.format("Now: %d for %s.", job.qty or 0, money(job.cost or 0)) end
        return out
    end
    -- (0.35.528: what Flow would have you do, step by step, and why it's suggested.)
    if d.kind == "vendor" then
        out[#out + 1] = string.format("Why: it's listed for less than a vendor pays for it (%s each).", money(d.limit))
        out[#out + 1] = string.format("What happens: Flow buys %d for %s; you sell them to any vendor for %s. The gain is certain: no auction, no deposit.",
            d.qty or 1, money(d.cost or 0), money((d.limit or 0) * (d.qty or 1)))
    else
        out[#out + 1] = string.format("Why: it's listed at half or less of its usual price here (%s each, from Flow's own looks at this auction house).", money(d.usual))
        out[#out + 1] = string.format("What happens: Flow buys %d for %s; Flow Auctions then posts them at about %s each%s, and keeps them for the auction house, never a vendor.",
            d.qty or 1, money(d.cost or 0), money(d.resale or d.usual or 0), d.next and string.format(", just under the next seller (%s)", money(d.next)) or "")
        out[#out + 1] = string.format("The gain is after the house's cut (%d%%, from your sale letters). It's a bet on the market: it may not sell, and each time it comes back unsold the deposit is lost.",
            math.floor(T.Cut() * 100 + 0.5))
        -- (0.35.530) The margin of safety, in money.
        if d.upside and d.downside then
            out[#out + 1] = string.format("Sells on the second post: +%s (one deposit of about %s lost). Never sells, so to a vendor after two posts: -%s.",
                money(math.floor(d.upside + 0.5)), money(d.deposit or 0), money(math.floor(d.downside + 0.5)))
        end
    end
    out[#out + 1] = string.format("Flow pays at most %s each, and spends at most %d%% of your gold on one trade.", money(d.limit), math.floor(((ns.db.trader and ns.db.trader.share) or T.SHARE) * 100))
    if job and job.id == d.id and job.stage == "ready" then
        out[#out + 1] = string.format("Now: %d at or under that, for %s.", job.qty or 0, money(job.cost or 0))
    end
    return out
end

function T:Fill()
    local f = T.frame
    if not f then return end
    local has = T.Has()
    has.slot = T.SlotReady()
    local rows = T.Rows()
    local n = #rows
    local route = 0
    for _, r in ipairs(rows) do if r.kind == "route" then route = route + 1 end end
    if route > 0 then
        -- (26.52.36) T.FilterRows' first answer alone: its second, the counts, was taken for how many to name, an
        -- error that stopped the page drawing whenever the route had something to buy (26.52.30).
        local needs = T.FilterRows(rows, "route")
        f.note:SetText(string.format("Your route has you buy %s here: each press of its button does the next step: look it up, ask the price, pay.%s", T.NeedWords(needs),
            n > route and string.format(" Below: %d deal(s) from Flow's last read.", n - route) or ""))
    elseif not T.readAt then
        f.note:SetText("No full read of the auction house yet this session. Flow reads every listing when you open it (at most every 15 minutes); /flow ah scan asks now.")
    elseif n == 0 then
        f.note:SetText(string.format("No deals in the last read (%s). Flow looks for listings under the vendor's price, and at half an item's usual price or less.", ns.banker and ns.banker.Ago(time() - T.readAt) or "just now"))
    else
        f.note:SetText(string.format("%d deal(s) from the read %s. Point at an item for what it is and what Flow would do. Buy looks it up again, then you confirm.", n, ns.banker and ns.banker.Ago(time() - T.readAt) or "just now"))
    end
    -- (0.35.528) The filter, each with how many it shows.
    local filter = T.Filter()
    local shown, counts = T.FilterRows(rows, filter)
    for _, fl in ipairs(T.FILTERS) do
        local b = f.filters and f.filters[fl.key]
        if b then
            b.text:SetText(string.format("%s (%d)", fl.label, counts[fl.key] or 0))
            b:SetWidth(math.max(40, (b.text:GetStringWidth() or 60) + 4))
            if fl.key == filter then b.text:SetTextColor(1, 0.82, 0) else b.text:SetTextColor(0.6, 0.6, 0.6) end
        end
    end
    local waiting = false
    for i = 1, T.ROWS do
        local r, d = f.rows[i], shown[i]
        r.deal = d
        if d then
            local link = T.LinkOf(d.id)
            if not link then waiting = true end
            local item, pay, after, gain = T.Cells(d, link or d.name)
            r.cells.item:SetText(item); r.cells.pay:SetText(pay); r.cells.after:SetText(after); r.cells.gain:SetText(gain)
            local label, can, why = T.Button(T.job, d.id, has, ahOpen, d.kind == "route" and T.DearOf(d.id) or nil)
            r.btn:SetText(label)
            r.btn:SetEnabled(can and true or false)
            r.btn.flowWhy = (not can) and why or nil
            r:Show()
        else
            r:Hide()
        end
    end
    T.waitingNames = waiting
    f.foot:SetText(#shown > T.ROWS and string.format("... and %d more after these.", #shown - T.ROWS)
        or (not has.search and "This client has no auction search Flow can use: the list is to read, not to click.") or "")
end

-- (0.35.528) The game has loaded an item Flow asked about: its link, in place
-- of "item 12286" ("It shows the number times, and then it just says an ID").
local refillAt = 0
ns:On("GET_ITEM_INFO_RECEIVED", function()
    if not (T.waitingNames and T.frame and T.frame:IsShown()) then return end
    local now = GetTime()
    if now - refillAt < 0.3 then return end
    refillAt = now
    C_Timer.After(0.2, function() if T.frame and T.frame:IsShown() then pcall(T.Fill, T) end end)
end)

-- The Buy page, made inside Flow Auctions' window (parent) the first time.
function T.Page(parent)
    if not T.frame and parent and ns.db.trader then T.frame = build(parent) end
    return T.frame
end
-- (0.35.920) Opened by itself (/flow trader show, its tab): Flow Auctions on its Buy view, the one window.
function T:Show()
    local H = ns.auctionHub
    if ns.db.trader and H then H:Show("buy") end
end
function T:Toggle()
    local H = ns.auctionHub
    if not H then return end
    if H.IsOpen() and H.view == "buy" then H:Hide() else T:Show() end
end
-- Pure: the Buy page is what's showing. open: Flow Auctions is; view: its view.
function T.ShowingIn(open, view) return open and view == "buy" or false end
function T._Frame() return T.frame end

ns:Register("gameButton", "auctiontrader", {
    order = 61,
    frames = { "AuctionHouseFrame", "AuctionFrame" },
    label = "Flow Trader",
    icon = "Interface\\Icons\\INV_Misc_Coin_01",   -- (Flow Auctions' own, AuctionHub.lua's H.ICON: that file loads after this one)
    x = -170,
    -- (0.35.470: its tab is folded into Flow Auctions' one tab (AuctionHub.lua,
    -- the Buy view), so this one never shows. It stays registered: its click
    -- still opens the list, for /flow buttons and the tests.)
    when = function() return false end,
    tip = "Listings under a vendor's price, or at half an item's usual price or less, from Flow's last read of the auction house. A button buys each; every payment is your click.",
    isOpen = function()
        local H = ns.auctionHub
        return H ~= nil and T.ShowingIn(H.IsOpen(), H.view)
    end,
    click = function() T:Toggle() end,
})

ns:OnLoad(function(saved) saved.trader = saved.trader or {} end)

function T.Lines()
    local has = T.Has()
    local out = { string.format("Flow Trader%s: %d deal(s)%s", T.On() and "" or " (off)", #T.deals,
        T.readAt and (", read " .. (ns.banker and ns.banker.Ago(time() - T.readAt) or "?")) or ", no full read yet this session") }
    out[#out + 1] = string.format("  this client: search %s, buy stackable things %s, buy single auctions %s", has.search and "yes" or "no", has.commodity and "yes" or "no", has.item and "yes" or "no")
    out[#out + 1] = string.format("  at most %d%% of your gold on a trade; resell at %d%% of the usual price or less, from %d visits", math.floor(((ns.db.trader and ns.db.trader.share) or T.SHARE) * 100), T.DEAL * 100, T.MIN_LOOKS)
    for i = 1, math.min(8, #T.deals) do out[#out + 1] = "  " .. T.Line(T.deals[i]):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    if T.job then out[#out + 1] = string.format("  in hand: %s, %s", tostring(T.job.name), tostring(T.job.stage)) end
    for reason, n in pairs(T.dropped or {}) do out[#out + 1] = string.format("  left out at the last read: %d (%s)", n, reason) end
    out[#out + 1] = string.format("  a resale deal needs %d listings of the item, the cheap ones to be at most %d%% of what's listed, a seller above them, and %d whole-house reads behind its usual price",
        T.MIN_LISTINGS, math.floor(T.MAX_SHARE * 100), T.MIN_LOOKS)
    return out
end
ns.commands.trader = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        ns.db.trader.off = (arg == "off") or nil
        ns:Print("Flow Trader " .. arg)
        return
    end
    if arg == "show" then T:Show() return end
    local share = tonumber(arg:match("^share%s+(%d+)"))
    if share and share >= 1 and share <= 100 then
        ns.db.trader.share = share / 100
        ns:Print(string.format("Flow Trader spends at most %d%% of your gold on one trade.", share))
        return
    end
    -- (0.35.530) The minimum gains, in silver: /flow trader min vendor 20, /flow trader min resale 50.
    local kind, silver = arg:match("^min%s+(%a+)%s+(%d+)")
    silver = tonumber(silver)
    if (kind == "vendor" or kind == "resale") and silver then
        if kind == "vendor" then ns.db.trader.minVendor = silver * 100 else ns.db.trader.minResale = silver * 100 end
        ns:Print(string.format("Flow Trader lists a %s only when it gains at least %s.", kind == "vendor" and "vendor flip" or "resale (after one lost deposit)", money(silver * 100)))
        return
    end
    for i, l in ipairs(T.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow trader show   /flow trader share <1-100>   /flow trader min vendor/resale <silver>   /flow trader on|off")
end
ns:Register("help", "trader", { order = 61, title = "Flow Trader", lines = {
    "When Flow reads the auction house's listings it looks for two kinds of deal: listed under what a vendor pays (a certain, small gain), and listed at half an item's usual price or less (a guess: buy and post again).",
    "The Flow Trader tab on the auction house lists them, each with a button. Buy looks the item up again; then you confirm and pay. Flow never buys without your click, pays at most the limit, and spends at most a quarter of your gold on one trade (/flow trader share).",
    "Only things Flow wouldn't keep for you are offered. What you buy comes by mail; the Flow Seller and Flow Auctions sell it by their usual rules.",
} })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "loot", topic = "auctions",
        label = "Flow Trader: open with the deals it finds",
        note = "(at the auction house)",
        tip = "After Flow reads the auction house's listings, the Flow Trader window opens when it found deals: listings under a vendor's price, or at half an item's usual price or less. "
            .. "Off: it stays closed (its tab on the auction house opens it), and Flow still says in chat how many it found.",
        get = function() return not (ns.db.trader and ns.db.trader.quiet) end,
        set = function(on) ns.db.trader.quiet = (not on) or nil end,
    })
end
