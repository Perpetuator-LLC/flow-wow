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

-- (0.35.923) Pure: units gone from the book between two looks: at each price of the earlier look, how many
-- fewer the later one has (bought, or taken down). New listings at another price don't hide a sale; a
-- seller who takes his down and lists cheaper counts as gone. prev: the earlier look's cheapest levels
-- (B.Unflat of `lv`: only those were kept, so only those are compared); cur: the later look, whole.
function B.Gone(prev, cur)
    local at = {}
    for _, l in ipairs(cur or {}) do at[l.price] = (at[l.price] or 0) + l.q end
    local gone = 0
    for _, l in ipairs(prev or {}) do
        local d = l.q - (at[l.price] or 0)
        if d > 0 then gone = gone + d end
    end
    return gone
end

-- (0.35.923) Pure: how many sellers at the cheapest price, and within 5% of it. rows: { { price, q, o } }
-- (o: the seller's name, only while reading; never kept). -> at, near; nil, nil when the game named nobody.
function B.Sellers(rows, mn)
    if not (mn and rows) then return nil, nil end
    local at, near, named = {}, {}, false
    for _, r in ipairs(rows) do
        if r.o then
            named = true
            if r.price <= mn then at[r.o] = true end
            if r.price <= mn * 1.05 then near[r.o] = true end
        end
    end
    if not named then return nil, nil end
    local a, n = 0, 0
    for _ in pairs(at) do a = a + 1 end
    for _ in pairs(near) do n = n + 1 end
    return a, n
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
-- (26.51.27) How the cheapest stood at the last look of each followed item, in Flow's own data (the book itself
-- is in the price history, loaded only at the auction house): { [itemID] = { t, mn, am, u, dp } }. The bag rule
-- (SellEvidence.lua) reads it to tell one dumped unit from a market: Heavy Leather's 50c was 1 unit of 1,439.
function B.Cheapest(key)
    if not (ns.db and ns.db.ah) then return nil end
    local AH = ns.auction
    key = key or (AH and AH.RealmKey and AH.RealmKey()) or "?"
    ns.db.ah.cheap = ns.db.ah.cheap or {}
    ns.db.ah.cheap[key] = ns.db.ah.cheap[key] or {}
    return ns.db.ah.cheap[key]
end
-- Pure: the few numbers kept of a summary (nil: nothing listed).
function B.CheapOf(s, t)
    if type(s) ~= "table" or not tonumber(s.mn) or (tonumber(s.u) or 0) <= 0 then return nil end
    return { t = t or s.t, mn = s.mn, am = s.am, u = s.u, dp = s.dp }
end
-- (26.53.8) Pure: the entry after a look. old: the one before; c: B.CheapOf's (nil: nobody else lists it); t: when.
-- o: { search (it was looked up by itself, not in a whole read), carried (it was in your bags), part (the answer
-- stopped short), md (a week's median of the cheapest) }. Kept from look to look: lk, when it was last looked up
-- while you carried it, which is what ends a hold (SellEvidence.lua). no: nobody listed it at the last look.
function B.NextCheap(old, c, t, o)
    o = o or {}
    local n = c or { t = t, no = true }
    n.lk = (o.search and o.carried) and t or (type(old) == "table" and old.lk) or nil
    n.md = o.md or (type(old) == "table" and old.md) or nil
    n.part = c and o.part or nil
    return n
end
-- Pure: drops what's older than `days` from such a list.
function B.PruneCheap(list, now, days)
    local since = (now or 0) - (days or B.DAYS) * 86400
    for id, c in pairs(list or {}) do
        if type(c) ~= "table" or (tonumber(c.t) or 0) < since then list[id] = nil end
    end
    return list
end
local function noteCheap(id, s, t, o)
    local list = B.Cheapest()
    if not (list and id) then return end
    o = o or {}
    if o.search then
        local ok, n = pcall(ns.api.Count, id)
        o.carried = ok and (tonumber(n) or 0) > 0
    end
    local ok, md = pcall(function() return ns.sellEvidence.Median(o.f, t) end)
    o.md = ok and md or nil
    list[id] = B.NextCheap(list[id], B.CheapOf(s, t), t, o)
end
-- (26.53.8) A look-up the game answered with nothing listed (Auction.lua AH.Answer; `search` hears only of rows).
function B.NoneListed(id, t)
    noteCheap(id, nil, t or time(), { search = true })
end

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
        -- (o: who's selling, to count sellers at the cheapest when the read is done; never saved.)
        bk.rows[#bk.rows + 1] = { price = math.floor(buyout / count + 0.5), q = count, o = owner ~= nil and ns.api.Safe(owner) or nil }
        bk.n = bk.n + 1
    end,
    done = function(at, breathe)   -- (some a frame: 26.53.36)
        if not reading then return end
        local AH = ns.auction
        local prices = AH and AH.Prices and AH:Prices()
        if type(prices) ~= "table" then reading = nil return end
        local house = AH.House and AH.House() or nil
        local kept = 0
        for id in pairs(reading.want) do
            if breathe then breathe() end
            local bk = reading.books[id] or { rows = {}, n = 0, ours = 0 }
            local levels = B.Levels(bk.rows)
            local s = B.Summary(levels, bk.n)
            s.t, s.ours = at, bk.ours > 0 and bk.ours or nil
            s.sm, s.s5 = B.Sellers(bk.rows, s.mn)
            local e = prices[id]
            noteCheap(id, s, at, { f = type(e) == "table" and e.f or nil })
            -- (An item the history has never seen and nobody lists: nothing to keep.)
            if type(e) == "table" or s.u > 0 then
                if type(e) ~= "table" then e = {}; prices[id] = e end
                e.b = B.Push(e.b or {}, s)
                B.Observe(id, e, levels, at, "read", house, s)
                kept = kept + 1
            end
        end
        B.PruneCheap(B.Cheapest(), at, B.DAYS)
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
        local house = AH and AH.House and AH.House() or nil
        B.live[id] = { at = s.t, levels = levels, s = s, complete = complete, house = house }
        -- (A search Flow didn't ask for is yours, in the game's window: Flow's own looks wait a while.)
        if not (AH and AH.Pending and AH.Pending(id)) then B.playerAt = s.t end
        local prices = AH and AH.Prices and AH:Prices(true)
        local e = type(prices) == "table" and prices[id] or nil
        -- (26.53.8: one that may have stopped short too, marked so: the cheapest come first, so it still says whether
        -- they're a few odd units.)
        noteCheap(id, s, s.t, { search = true, part = complete == false or nil, f = type(e) == "table" and e.f or nil })
        -- (A search that may have stopped short isn't compared: missing rows would read as sold.)
        if type(e) == "table" and complete ~= false then B.Observe(id, e, levels, s.t, "search", house) end
    end,
})

-------------------------------------------------------------------------------
-- (0.35.923) Each look, against the one before: what went, who's selling, and our posts
-------------------------------------------------------------------------------
B.GAP_MIN, B.GAP_MAX = 120, 12 * 3600   -- looks closer than this aren't compared; further apart, too much happens between
B.SAMPLES = 30                          -- comparisons kept an item

-- Flow's own record of an item's market at the house you stand at, in Flow's saved data (not the price
-- history, which loads only at the auction house), so the diagnostics and /flow market always have it:
--   ns.db.ah.mkt[realm-house][itemID] = { d = { t, gone, seconds, ... }, sm, s5, st, nm }
function B.Market(key)
    if not (ns.db and ns.db.ah) then return nil end
    local AH = ns.auction
    key = key or (AH and AH.RealmKey and AH.RealmKey()) or "?"
    ns.db.ah.mkt = ns.db.ah.mkt or {}
    ns.db.ah.mkt[key] = ns.db.ah.mkt[key] or {}
    return ns.db.ah.mkt[key]
end

-- Pure: one more comparison onto a flat list { t, gone, secs, ... }, at most `max` kept.
function B.AddSample(d, t, gone, secs, max)
    d[#d + 1], d[#d + 2], d[#d + 3] = t, gone, secs
    while #d > 3 * (max or B.SAMPLES) do table.remove(d, 1); table.remove(d, 1); table.remove(d, 1) end
    return d
end

-- Pure: units gone an hour from the samples. -> { perHour, hours, n, short (per hour over looks under 15
-- minutes apart: nearly all bought), shortHours } (nil when there's nothing).
function B.Demand(d)
    local g, s, gs, ss, n = 0, 0, 0, 0, 0
    for i = 1, #(d or {}) - 2, 3 do
        local gone, secs = d[i + 1], d[i + 2]
        g, s, n = g + gone, s + secs, n + 1
        if secs <= 900 then gs, ss = gs + gone, ss + secs end
    end
    if s <= 0 then return nil end
    return { perHour = g / s * 3600, hours = s / 3600, n = n, short = ss > 0 and gs / ss * 3600 or nil, shortHours = ss / 3600 }
end

-- A new look at item `id` (its whole book, `levels`): compared with the one before at this house (e.lv),
-- then kept as the one before for the next; the sellers of a whole read noted; our posts told.
function B.Observe(id, e, levels, t, src, house, s)
    local m = B.Market()
    local mk = m and m[id]
    local prev = e.lv
    if prev and prev.t and t - prev.t >= B.GAP_MIN and t - prev.t <= B.GAP_MAX then
        if not mk then mk = { d = {} }; m[id] = mk end
        B.AddSample(mk.d, t, B.Gone(B.Unflat(prev.l), levels), t - prev.t)
    end
    if s and s.sm and m then
        if not mk then mk = { d = {} }; m[id] = mk end
        mk.sm, mk.s5, mk.st = s.sm, s.s5, t
    end
    if mk and not mk.nm then
        local name = ns.api.ItemInfo and ns.api.ItemInfo(id)
        mk.nm = type(name) == "string" and name or nil
    end
    e.lv = { t = t, src = src, l = B.Flat(levels) }
    local PL = ns.postLog
    if PL and PL.Seen then pcall(PL.Seen, id, levels, t, house) end
end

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
