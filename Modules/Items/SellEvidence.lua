-------------------------------------------------------------------------------
-- What a material really sells for, before Flow sends it to a vendor (26.51.27).
--
-- "Flow just sold Wild Steel Bloom and Heavy Leather, and I figured those would be better to sell in the
-- auction house." Both went to a vendor on one cheapest listing, five hours old (the save of 20 Dec 21:19):
--   * Heavy Leather: the 16:05 whole read's cheapest was 50c, ONE unit of 1,439 listed (5% of the units
--     were at 4.45s or under, the median 5.68s, thirty earlier reads 1.80-3.50s); a vendor pays 1.50s.
--     Flow had sold 90 of yours for 2.23s each after the house's cut.
--   * Wild Steelbloom: the same read's cheapest was 50c, a vendor's price (three weeks of reads at
--     63c-1.05s); Flow had sold 25 of yours for 69c each after the cut.
-- The one rule (Posting.lua P.Check, 26.51.2) judged the cheapest listing alone, whatever its age or depth.
-- Now SE.Weigh judges it with what else Flow knows, in this order:
--   1. the cheapest pays (P.Pays): the auction house, as before;
--   2. the cheapest is a thin few (fewer units than the book's "deep" price skips, AuctionBook.lua B.Deep:
--      max(5, 3% of the units)) and the price past them pays: the auction house, asked from that price;
--   3. a fresh price (SE.FRESH) whose book Flow has, and nothing above paid: the vendor ("a current price
--      says otherwise");
--   4. else your own sales in the last SE.DAYS days at enough over a vendor (or, for something that has sold
--      over a vendor for you before, the median of a week's cheapest prices) keep it for the auction house:
--      held, never posted at the old price (Flow Auctions lists it under "no price yet" and looks it up first,
--      then this rule runs again on the fresh price and its book);
--   5. else the vendor.
-- Flow Seller sells only what the bag rules mark "sell", so this is its guard too; D.KeepSold (Disposition.lua)
-- applies step 4 to a tradeable material any other rule would vendor.
-------------------------------------------------------------------------------
local _, ns = ...
local SE = {}
ns.sellEvidence = SE

-- Your own sales this many days back count. 30, not 14: Wild Steelbloom's sales were 15 to 17 days old,
-- sessions are 20-80 h apart, and Flow follows an item's book for 30 days after a post (AuctionBook.lua
-- B.DAYS). Holding costs a bag slot until the next look at the house; vendoring on a dump listing loses the
-- difference for good; and the hold is never posted without a fresh look.
SE.DAYS = 30
SE.FRESH = 3600       -- a price this young (seconds), with its book, is the current price
SE.MEDIAN_DAYS = 7    -- the cheapest prices of this many days, for their median

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- Your sales of `name` from the ledger's entries (Ledger.lua: kind "sale", bid, cut, qty, t). -> nil (never
-- sold), or { n, each (what each paid after the house's cut, in the last `days`; nil: none then), last,
-- days, everN, everEach }.
function SE.Ours(entries, name, now, days)
    if type(name) ~= "string" then return nil end
    days = days or SE.DAYS
    local since = (now or 0) - days * 86400
    local r = { n = 0, paid = 0, everN = 0, everPaid = 0, days = days }
    for _, e in ipairs(entries or {}) do
        if type(e) == "table" and e.kind == "sale" and e.name == name then
            local q = math.max(1, tonumber(e.qty) or 1)
            local bid, cut = tonumber(e.bid), tonumber(e.cut)
            -- (What the sale brought, as Flow Auctions' record counts it: the price less the cut. A letter's
            -- money also holds the deposit coming back.)
            local paid = (bid and bid > 0 and cut) and (bid - cut) or tonumber(e.money) or 0
            r.everN, r.everPaid = r.everN + q, r.everPaid + paid
            local t = tonumber(e.t) or 0
            if t >= since then
                r.n, r.paid = r.n + q, r.paid + paid
                r.last = math.max(r.last or 0, t)
            end
        end
    end
    if r.everN == 0 then return nil end
    r.each = r.n > 0 and r.paid / r.n or nil
    r.everEach = r.everPaid / r.everN
    return r
end

-- The median of the prices in a flat { at, price, at, price, ... } list (Auction.lua's history) seen in the
-- last `days`. nil: none.
function SE.Median(flat, now, days)
    local since, list = (now or 0) - (days or SE.MEDIAN_DAYS) * 86400, {}
    for i = 1, #(flat or {}) - 1, 2 do
        local at, p = tonumber(flat[i]), tonumber(flat[i + 1])
        if at and p and p > 0 and at >= since then list[#list + 1] = p end
    end
    if #list == 0 then return nil end
    table.sort(list)
    local m = math.floor((#list + 1) / 2)
    if #list % 2 == 1 then return list[m] end
    return math.floor((list[m] + list[m + 1]) / 2 + 0.5)
end

-- Is `book` ({ mn, am, u, dp, t }: AuctionBook.lua's summary) the book of the price judged? Only then does it
-- say how deep that price is.
function SE.Matches(book, seen)
    return type(book) == "table" and tonumber(book.mn) ~= nil and tonumber(seen) ~= nil and book.mn == seen
end
-- The price past a thin cheapest: the book's deep price when the cheapest units are fewer than it skips.
function SE.Past(book)
    if type(book) ~= "table" then return nil end
    local mn, dp = tonumber(book.mn), tonumber(book.dp)
    if mn and dp and dp > mn then return dp end
    return nil
end

-- The rule. ev: { seen (the cheapest listing Flow saw; nil: none), at (when), now, vendor (each), cut, hours,
-- allowCopper, raise (Posting.lua's), book, ours (SE.Ours), median, rate (units gone an hour) }.
-- -> nil (nothing to go by), or { pays, hold, current, from ("cheapest", "past", "yours", "median"), basis
-- (the price Flow Auctions asks from), ask, net, need, vendor, and what it went by: seen, age, book, past,
-- ours, median, rate }.
function SE.Weigh(ev)
    local P = ns.posting
    if not (P and type(ev) == "table") then return nil end
    local vendor = math.max(0, tonumber(ev.vendor) or 0)
    local need = P.PaysNeed(vendor)
    local function judge(price)
        local ask = P.Price(price, nil, nil, ev.allowCopper, ev.raise)
        if not ask then return nil end
        local net = P.Net(ask, vendor, ev.cut, ev.hours)
        return ask, net, net >= need
    end
    local r = { pays = false, need = need, vendor = vendor, seen = tonumber(ev.seen), ours = ev.ours, median = ev.median, rate = ev.rate }
    if r.seen and tonumber(ev.at) and ev.now then r.age = math.max(0, ev.now - ev.at) end
    local ask, net, pays = judge(r.seen)
    if ask then
        r.ask, r.net, r.pays, r.basis, r.from = ask, net, pays, r.seen, "cheapest"
        if pays then return r end
        local book = SE.Matches(ev.book, r.seen) and ev.book or nil
        r.book = book
        local past = SE.Past(book)
        if past then
            r.past = past
            local a2, n2, p2 = judge(past)
            if p2 then
                r.ask, r.net, r.pays, r.basis, r.from = a2, n2, true, past, "past"
                return r
            end
        end
        if book and r.age and r.age <= SE.FRESH then
            r.current = true
            return r
        end
    end
    -- Weak evidence (no price, or only an old one, or no book to say how deep it is): what you sold it for.
    local deposit = -P.Net(0, vendor, 0, ev.hours)   -- (counted as lost, as P.Net counts it for a post)
    local o = ev.ours
    if o and o.each and o.each - deposit >= need then
        r.hold, r.from, r.basis = true, "yours", nil
        return r
    end
    if o and o.everEach and o.everEach - deposit >= need and tonumber(ev.median) then
        local _, _, mp = judge(ev.median)
        if mp then
            r.hold, r.from, r.basis = true, "median", nil
            return r
        end
    end
    return ask and r or nil
end

-- What the rule went by, for the reason and the diagnostics' bag lines. money(copper) -> text; ago(s) -> text.
function SE.Words(r, money, ago)
    if type(r) ~= "table" then return "" end
    money = money or tostring
    ago = ago or function(s) return math.floor((s or 0) / 3600) .. " h ago" end
    local parts = {}
    if r.seen then
        parts[#parts + 1] = string.format("cheapest %s%s", money(math.floor(r.seen)), r.age and (" seen " .. ago(r.age)) or "")
        local b = r.book
        if b and tonumber(b.am) and tonumber(b.u) then parts[#parts + 1] = string.format("%d of %d listed at it", b.am, b.u) end
    else
        parts[#parts + 1] = "no auction price seen"
    end
    if r.past then parts[#parts + 1] = "past the cheapest few " .. money(math.floor(r.past)) end
    if r.median then parts[#parts + 1] = "a week's median of the cheapest " .. money(math.floor(r.median)) end
    local o = r.ours
    if o and o.n and o.n > 0 and o.each then
        parts[#parts + 1] = string.format("you sold %d for %s each after the cut in %d days", o.n, money(math.floor(o.each)), o.days or SE.DAYS)
    elseif o and o.everN then
        parts[#parts + 1] = string.format("you sold %d for %s each after the cut, over %d days ago", o.everN, money(math.floor(o.everEach or 0)), o.days or SE.DAYS)
    else
        parts[#parts + 1] = "never sold by you"
    end
    if tonumber(r.rate) then parts[#parts + 1] = string.format("%d gone an hour", math.floor(r.rate + 0.5)) end
    return "Flow went by: " .. table.concat(parts, "; ")
end

-- Why it's held for the auction house, in a clause: "you sold 25 for 69c each after the cut in 30 days".
function SE.WhyHeld(r, money)
    money = money or tostring
    if type(r) ~= "table" then return "" end
    if r.from == "median" then
        return string.format("a week of the house's cheapest prices says about %s", money(math.floor(r.median or 0)))
    end
    local o = r.ours or {}
    return string.format("you sold %d for %s each after the cut in the last %d days", o.n or 0, money(math.floor(o.each or 0)), o.days or SE.DAYS)
end

-------------------------------------------------------------------------------
-- Gathering what Flow knows of an item
-------------------------------------------------------------------------------
-- The newest book of `id` at the house you'd sell at: this session's search, or the last look's summary
-- kept in Flow's own data (AuctionBook.lua B.Cheapest), which a reload doesn't lose.
function SE.BookOf(id)
    local B = ns.auctionBook
    if not (B and id) then return nil end
    local AH = ns.auction
    local house = AH and AH.House and AH.House() or nil
    local best
    local live = B.live and B.live[id]
    if live and live.s and live.complete ~= false and (live.house == nil or live.house == house) then best = live.s end
    local kept = B.Cheapest and B.Cheapest()
    local saved = type(kept) == "table" and kept[id] or nil
    if type(saved) == "table" and (not best or (tonumber(saved.t) or 0) > (tonumber(best.t) or 0)) then best = saved end
    return best
end

-- Everything SE.Weigh can use for `id` (name: for the ledger; at: when its price was seen).
function SE.Gather(id, name, at, now)
    now = now or time()
    local ev = { at = at, now = now }
    if not id then return ev end
    if type(name) ~= "string" then
        local rec = ns.db and ns.db.ah and ns.db.ah.posts and ns.db.ah.posts[id]
        name = type(rec) == "table" and rec.name or nil
    end
    if type(name) ~= "string" and ns.api and ns.api.ItemInfo then
        local ok, n = pcall(ns.api.ItemInfo, id)
        if ok and type(n) == "string" then name = n end
    end
    local led = ns.db and ns.db.ledger
    ev.ours = SE.Ours(type(led) == "table" and led.entries or nil, name, now, SE.DAYS)
    ev.book = SE.BookOf(id)
    local AH = ns.auction
    if AH and AH.hist and AH.Entry then   -- (the history only when it's loaded already: never loaded for this)
        local ok, e = pcall(AH.Entry, id)
        if ok and type(e) == "table" then
            local okF, f = pcall(function() return e.f end)
            if okF and type(f) == "table" then ev.median = SE.Median(f, now, SE.MEDIAN_DAYS) end
        end
    end
    local B = ns.auctionBook
    if B and B.Market and B.Demand then
        local ok, m = pcall(B.Market)
        local mk = ok and type(m) == "table" and m[id] or nil
        local d = mk and B.Demand(mk.d) or nil
        ev.rate = d and (d.short or d.perHour) or nil
    end
    return ev
end
