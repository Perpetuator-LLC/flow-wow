-------------------------------------------------------------------------------
-- The book: how an item's listings stand, not only its cheapest (0.35.919).
--
-- "We don't have the purchase data. All we have is the listings ... a scan has a high, a low, an
-- average, the mean and the median; with a few low outliers we should be able to infer that and list
-- higher." Flow kept one number a read per item, the cheapest, so none of that could be worked out
-- afterwards (docs/TRADING.md, "Where we price, against what sold").
--
-- For a commodity (cloth, leather, herbs, ore) the game sells the cheapest units first, so what decides
-- how soon a post sells is how many units are listed under it. So for the items that matter (in your bags
-- and not bound, posted in the last B.DAYS days, or watched) Flow now keeps:
--   * at each whole read, a summary: units and auctions listed, the cheapest and how many at it, the
--     price of the unit at 5%, 10%, 25% and 50% of the units (cheapest first), the mean, the dearest, and
--     the "deep" price: the first price past the cheapest few (B.Deep). Your own listings are left out
--     (counted apart). B.KEEP reads an item, in the price history (FlowPrices), per auction house.
--   * at each search (Flow's or yours), the whole answer: every price and how many, kept for the session
--     (B.live) and the cheapest B.LEVELS prices in the history (`lv`).
-- Nothing here changes a price Flow asks: PostLog.lua writes this book beside every post, and an
-- experiment decides later which price sells best.
-------------------------------------------------------------------------------
local _, ns = ...
local B = {}
ns.auctionBook = B

B.KEEP = 30          -- summaries kept an item
B.LEVELS = 12        -- price levels kept from the latest look
B.DAYS = 30          -- an item posted within this many days is followed
B.DEEP_MIN, B.DEEP_SHARE = 5, 0.03   -- the cheapest units skipped for the "deep" price: at least 5, 3% of all
B.LIVE_FOR = 900     -- seconds a search's book counts as "now"

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- Price levels from rows: { { price, q } } (any order, prices may repeat) -> { { price, q } } cheapest first.
function B.Levels(rows)
    local by, out = {}, {}
    for _, r in ipairs(rows or {}) do
        local p, q = tonumber(r.price), tonumber(r.q) or 0
        if p and q > 0 then
            if not by[p] then by[p] = { price = p, q = 0 }; out[#out + 1] = by[p] end
            by[p].q = by[p].q + q
        end
    end
    table.sort(out, function(a, b) return a.price < b.price end)
    return out
end

-- The price of the unit at share `p` of all units, cheapest first (volume-weighted). levels: B.Levels'.
function B.At(levels, p, units)
    if not (levels and levels[1]) then return nil end
    units = units or 0
    if units <= 0 then for _, l in ipairs(levels) do units = units + l.q end end
    local need, c = math.max(1, math.ceil(p * units)), 0
    for _, l in ipairs(levels) do
        c = c + l.q
        if c >= need then return l.price end
    end
    return levels[#levels].price
end

-- Units listed under `price` (what a buyer takes before a post at it).
function B.Ahead(levels, price)
    local n = 0
    for _, l in ipairs(levels or {}) do
        if price and l.price < price then n = n + l.q end
    end
    return n
end

-- The "deep" price: the first price with at least D units under it, D = max(B.DEEP_MIN, B.DEEP_SHARE of
-- all). The few cheapest units go first to any buyer; a post just under this price waits only for them.
-- nil: fewer units in all than that (a thin market: no deep price).
function B.Deep(levels, units, dmin, share)
    if not (levels and levels[1]) then return nil end
    units = units or 0
    if units <= 0 then for _, l in ipairs(levels) do units = units + l.q end end
    local d = math.max(dmin or B.DEEP_MIN, math.ceil((share or B.DEEP_SHARE) * units))
    local under = 0
    for _, l in ipairs(levels) do
        if under >= d then return l.price end
        under = under + l.q
    end
    return nil
end

-- A summary of a book: { u, n, mn, am, p5, p10, p25, p50, mean, mx, dp } (units, auctions, min, units at
-- the min, the share prices, mean, max, deep). levels: B.Levels'; auctions: how many listings (nil: unknown).
function B.Summary(levels, auctions)
    local units, sum = 0, 0
    for _, l in ipairs(levels or {}) do units, sum = units + l.q, sum + l.q * l.price end
    if units <= 0 then return { u = 0, n = auctions or 0 } end
    return {
        u = units, n = auctions, mn = levels[1].price, am = levels[1].q,
        p5 = B.At(levels, 0.05, units), p10 = B.At(levels, 0.10, units), p25 = B.At(levels, 0.25, units),
        p50 = B.At(levels, 0.50, units), mean = math.floor(sum / units + 0.5), mx = levels[#levels].price,
        dp = B.Deep(levels, units),
    }
end

-- Adds one summary to a list kept at `max` (oldest go first).
function B.Push(list, s, max)
    list[#list + 1] = s
    while #list > (max or B.KEEP) do table.remove(list, 1) end
    return list
end

-- The cheapest `n` levels, flat for the saved file: { price, q, price, q, ... }.
function B.Flat(levels, n)
    local out = {}
    for i = 1, math.min(#(levels or {}), n or B.LEVELS) do
        out[#out + 1], out[#out + 2] = levels[i].price, levels[i].q
    end
    return out
end
function B.Unflat(flat)
    local out = {}
    for i = 1, #(flat or {}) - 1, 2 do out[#out + 1] = { price = flat[i], q = flat[i + 1] } end
    return out
end

-- Pure: "min 3.25s (x4), p10 3.72s, p25 3.90s, median 4.10s, deep 3.70s; 1441 listed". coin(copper) -> text.
function B.Words(s, coin)
    if not s then return "no book" end
    if (s.u or 0) <= 0 then return "none listed" end
    return string.format("min %s (x%d), p10 %s, p25 %s, median %s, deep %s; %d listed", coin(s.mn), s.am or 0,
        coin(s.p10), coin(s.p25), coin(s.p50), s.dp and coin(s.dp) or "-", s.u)
end

-------------------------------------------------------------------------------
-- Which items
-------------------------------------------------------------------------------
-- The items followed: in your bags and tradeable, watched, posted in the last B.DAYS days.
function B.Interest(now)
    local out = {}
    local AH = ns.auction
    if AH and AH.WantedAll then
        local ok, list = pcall(AH.WantedAll, AH)
        for _, it in ipairs(ok and list or {}) do if it.id then out[it.id] = true end end
    end
    local X = ns.experiments
    if X and X.WatchSet and ns.db and ns.db.exps then
        local ok, set = pcall(X.WatchSet, ns.db.exps)
        for id in pairs(ok and set or {}) do out[id] = true end
    end
    local PL = ns.postLog
    if PL and PL.RecentIds then
        for id in pairs(PL.RecentIds((now or time()) - B.DAYS * 86400)) do out[id] = true end
    end
    return out
end

-------------------------------------------------------------------------------
-- Following the reads
-------------------------------------------------------------------------------
B.live = {}   -- [itemID] = { at, levels, s, complete, house }: this session's searches
local reading
local function me()
    local n = UnitName and UnitName("player")
    return ns.api.Safe(n)
end

ns:Register("auctionRead", "book", {
    start = function()
        reading = { want = B.Interest(), books = {}, me = me() }
    end,
    listing = function(id, count, buyout, owner)
        if not (reading and reading.want[id]) then return end
        local bk = reading.books[id]
        if not bk then bk = { rows = {}, n = 0, ours = 0 }; reading.books[id] = bk end
        if owner ~= nil and reading.me and ns.api.Safe(owner) == reading.me then
            bk.ours = bk.ours + count
            return
        end
        bk.rows[#bk.rows + 1] = { price = math.floor(buyout / count + 0.5), q = count }
        bk.n = bk.n + 1
    end,
    done = function(at)
        if not reading then return end
        local AH = ns.auction
        local prices = AH and AH.Prices and AH:Prices()
        if type(prices) ~= "table" then reading = nil return end
        local house = AH.House and AH.House() or nil
        local kept = 0
        for id in pairs(reading.want) do
            local bk = reading.books[id] or { rows = {}, n = 0, ours = 0 }
            local levels = B.Levels(bk.rows)
            local s = B.Summary(levels, bk.n)
            s.t, s.ours = at, bk.ours > 0 and bk.ours or nil
            local e = prices[id]
            -- (An item the history has never seen and nobody lists: nothing to keep.)
            if type(e) == "table" or s.u > 0 then
                if type(e) ~= "table" then e = {}; prices[id] = e end
                e.b = B.Push(e.b or {}, s)
                if s.u > 0 then e.lv = { t = at, src = "read", l = B.Flat(levels) } end
                kept = kept + 1
            end
        end
        ns:Log("ah", string.format("books kept for %d item(s) at the %s house", kept, tostring(house)))
        reading = nil
    end,
    -- (A search's whole answer: the book now. rows: { { price, q, ours } }.)
    search = function(id, rows, complete)
        local mine, others = 0, {}
        for _, r in ipairs(rows) do
            mine = mine + (r.ours or 0)
            local q = r.q - (r.ours or 0)
            if q > 0 then others[#others + 1] = { price = r.price, q = q } end
        end
        local levels = B.Levels(others)
        local s = B.Summary(levels, nil)
        s.t, s.ours = time(), mine > 0 and mine or nil
        local AH = ns.auction
        B.live[id] = { at = s.t, levels = levels, s = s, complete = complete, house = AH and AH.House and AH.House() or nil }
        local prices = AH and AH.Prices and AH:Prices(true)
        local e = type(prices) == "table" and prices[id] or nil
        if type(e) == "table" and s.u > 0 then e.lv = { t = s.t, src = "search", l = B.Flat(levels) } end
    end,
})

-- The book to set beside a post of `id` at `each` now: this visit's search if there is one, else the
-- last whole read's summary. -> { src = "search"|"read", age (s), s (summary), ahead (units under
-- `each`, nil when only a summary is known) } or nil
function B.ForPost(id, each, now)
    now = now or time()
    local AH = ns.auction
    local house = AH and AH.House and AH.House() or nil
    local l = B.live[id]
    if l and now - l.at <= B.LIVE_FOR and (l.house == nil or l.house == house) then
        return { src = "search", age = now - l.at, s = l.s, ahead = B.Ahead(l.levels, each), complete = l.complete }
    end
    local prices = AH and AH.Prices and AH:Prices(true)
    local e = type(prices) == "table" and prices[id] or nil
    local last = e and e.b and e.b[#e.b]
    if not last then return nil end
    local ahead
    if e.lv and e.lv.t == last.t then
        local lv = B.Unflat(e.lv.l)
        -- (Only the cheapest levels are kept: past them it's "at least".)
        ahead = B.Ahead(lv, each)
    end
    return { src = "read", age = now - (last.t or now), s = last, ahead = ahead }
end

ns.commands.book = function(arg)
    local AH = ns.auction
    local id = AH and AH.ItemId and AH.ItemId(arg)
    if not id then ns:Print("/flow book <item>: how its listings stand, at the last read and this session's search") return end
    local e = AH.Entry(id, true)
    local coin = ns.Money
    ns:Print(string.format("book of %s at the %s house:", tostring(ns.api.ItemInfo and ns.api.ItemInfo(id) or id), tostring(AH.House())))
    local l = B.live[id]
    if l then print(string.format("  search %s: %s", AH.Ago(time() - l.at), B.Words(l.s, coin))) end
    for i = #((e and e.b) or {}), math.max(1, #((e and e.b) or {}) - 5), -1 do
        local s = e.b[i]
        print(string.format("  read %s: %s", AH.Ago(time() - (s.t or 0)), B.Words(s, coin)))
    end
    if not (l or (e and e.b)) then print("  nothing kept yet: it's kept from the next whole read, for items in your bags, posted or watched") end
end
