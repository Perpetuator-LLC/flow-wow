-------------------------------------------------------------------------------
-- Flow's trade ledger: did buying to resell make money? (0.35.506)
--
-- "Are you recording the mail from the auction house and tracking if we are
-- actually making money with your suggestions? Recent AH buy + arbitrage
-- seemed to lose money, can you check? Perhaps not all sold yet?"
--
-- Until now, no: Flow Trader printed what it bought and kept nothing, and a
-- sale was only counted (Posting.lua), without its money. So it couldn't be
-- checked. From here on Flow keeps, for this character:
--   * every purchase made through Flow Trader (item, how many, what it cost);
--   * every auction house letter in your mailbox that carries an invoice,
--     read when the mailbox is open (only read, never taken): a sale (what
--     it paid you after the house's cut) and a purchase you won.
-- /flow trades (also in the diagnostics) sets them against each other, item
-- by item: bought, sold so far, still unsold, and the money so far. Only what
-- was bought through Flow Trader counts as "bought"; a sale counts against
-- it up to that many (the rest is what you gathered yourself).
--
-- A letter is told from one seen at the last look by what's in it, so two
-- letters alike in every way (same item, buyer and price) that arrive and
-- are emptied between two looks can be missed.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = {}
ns.ledger = L

L.MAX = 500   -- entries kept

ns:OnLoad(function(saved)
    saved.ledger = saved.ledger or {}
end)
ns:PerCharacter("ledger")
local function store()
    ns.db.ledger = ns.db.ledger or {}
    local s = ns.db.ledger
    s.entries = s.entries or {}
    s.inbox = s.inbox or {}
    return s
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- How many a letter's subject says: "Auction successful: Linen Cloth (20)" -> 20; none: 1.
function L.SubjectCount(subject)
    local n = type(subject) == "string" and subject:match("%((%d+)%)%s*$")
    return tonumber(n) or 1
end

-- What a letter is, as one string (to tell it from the ones seen before).
function L.Key(kind, item, player, bid, deposit, cut, subject)
    return table.concat({ tostring(kind), tostring(item), tostring(player), tostring(bid), tostring(deposit), tostring(cut), tostring(subject) }, "|")
end

-- The letters that are new: { [key] = how many more than at the last look }.
function L.NewOnes(now, last)
    local out = {}
    for key, n in pairs(now or {}) do
        local more = n - ((last or {})[key] or 0)
        if more > 0 then out[key] = more end
    end
    return out
end

-- Item by item, in time order: what was bought through Flow Trader, and what
-- of it has sold. entries: { { t, kind = "buy" | "sale", name, qty, money } }
-- (money: copper, a purchase negative).
--   -> rows = { { name, bought, spent, sold, earned, left, net } } (the worst first), totals
-- Pure (0.35.656): how many a purchase really was, from the "you won" letters it brought. Flow Trader
-- wrote "bought 209 Craftsman's Writ: Nightscape Shoulders" for six writs (it added up a number the
-- search answered for each listing), so the ledger said 200 were still to sell. The letters that
-- came after it, for the same item, adding up to exactly what it cost, are the purchase: their
-- count is how many. A letter counts for one purchase only, and one read twice can't make the sum
-- come out (so a purchase without an exact match keeps its own count). list: sorted by time.
-- -> { [entry] = corrected count }
function L.BuyCounts(list)
    local out, used = {}, {}
    for i, e in ipairs(list or {}) do
        local cost = e.kind == "buy" and -(tonumber(e.money) or 0) or 0
        if cost > 0 and e.name then
            local sum, n, take = 0, 0, {}
            for j = i + 1, #list do
                local w = list[j]
                if w.kind == "won" and w.name == e.name and not used[j] then
                    local m = -(tonumber(w.money) or 0)
                    if m > 0 and sum + m <= cost then
                        sum, n = sum + m, n + (w.qty or 1)
                        take[#take + 1] = j
                        if sum == cost then break end
                    end
                end
            end
            if sum == cost and n > 0 then
                for _, j in ipairs(take) do used[j] = true end
                if n ~= (e.qty or 1) then out[e] = n end
            end
        end
    end
    return out
end

function L.Summary(entries)
    local list = {}
    for i, e in ipairs(entries or {}) do list[i] = e end
    table.sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
    local counts = L.BuyCounts(list)
    local by, rows = {}, {}
    for _, e in ipairs(list) do
        local name = e.name
        if name and e.kind == "buy" then
            local r = by[name]
            if not r then
                r = { name = name, bought = 0, spent = 0, sold = 0, earned = 0, stock = 0 }
                by[name] = r
                rows[#rows + 1] = r
            end
            local q = counts[e] or e.qty or 1
            r.bought, r.stock, r.spent = r.bought + q, r.stock + q, r.spent - (e.money or 0)
            if tonumber(e.resale) then r.resale = tonumber(e.resale) end   -- (the newest buy's: 0.35.529)
        elseif name and e.kind == "sale" and by[name] then
            local r, q = by[name], math.max(e.qty or 1, 1)
            local take = math.min(q, r.stock)
            if take > 0 then
                r.sold, r.stock = r.sold + take, r.stock - take
                r.earned = r.earned + (e.money or 0) * take / q
            end
        end
    end
    local tot = { bought = 0, spent = 0, sold = 0, earned = 0, left = 0, net = 0 }
    for _, r in ipairs(rows) do
        r.left, r.net = r.stock, r.earned - r.spent
        tot.bought, tot.spent, tot.sold = tot.bought + r.bought, tot.spent + r.spent, tot.sold + r.sold
        tot.earned, tot.left, tot.net = tot.earned + r.earned, tot.left + r.left, tot.net + r.net
    end
    table.sort(rows, function(a, b) return a.net < b.net end)
    return rows, tot
end

-- (0.35.666) Pure: your own trades of one item. "It'd be really nice if it showed me like what I bought it
-- at, how many times I bought it, average buy price, what I've sold it at, average sell price ... cost basis
-- and profit." entries: the ledger's; name: the item's. -> nil (none), or { bought, spent, buyEach, left,
-- sold, net (after the cut), saleEach, posts, postedQty, askEach, back, net so far on what was bought }
function L.ItemStats(entries, name)
    if type(name) ~= "string" then return nil end
    -- (0.35.669) And the fees: "if it also accounted for the fees ... the total that you're into an
    -- investment for, including the fees, so we can really make sure that we're making money".
    -- lost: deposits on auctions that came back unsold (a sold one's deposit comes back); cut: the house's.
    local s = { bought = 0, spent = 0, left = 0, sold = 0, net = 0, posts = 0, postedQty = 0, asked = 0, back = 0, lost = 0, cut = 0 }
    local any = false
    for _, e in ipairs(entries or {}) do
        if type(e) == "table" and e.name == name then
            local q = math.max(1, tonumber(e.qty) or 1)
            if e.kind == "sale" then
                s.sold, s.net, s.cut, any = s.sold + q, s.net + (tonumber(e.money) or 0), s.cut + (tonumber(e.cut) or 0), true
                s.lost = s.lost + (tonumber(e.kept) or 0)
            elseif e.kind == "post" then
                s.posts, s.postedQty, s.asked, any = s.posts + 1, s.postedQty + q, s.asked + (tonumber(e.each) or 0) * q, true
            elseif e.kind == "expired" or e.kind == "cancelled" then
                s.back, s.lost, any = s.back + q, s.lost + (tonumber(e.deposit) or 0), true
            end
        end
    end
    local rows = L.Summary(entries)
    for _, r in ipairs(rows) do
        if r.name == name then
            s.bought, s.spent, s.left, s.result, s.boughtSold, s.boughtEarned, any = r.bought, r.spent, r.left, r.net, r.sold, r.earned, true
        end
    end
    -- All in: what it cost you (bought, and deposits lost); what came back; the difference.
    s.allIn = s.spent + s.lost
    s.profit = (s.bought > 0 and (s.boughtEarned or 0) or s.net) - s.allIn
    if not any then return nil end
    s.buyEach = s.bought > 0 and s.spent / s.bought or nil
    s.saleEach = s.sold > 0 and s.net / s.sold or nil
    s.askEach = s.postedQty > 0 and s.asked / s.postedQty or nil
    return s
end
-- Pure: those, in a few lines. coin(copper) -> text.
function L.StatsLines(s, coin)
    if not s then return {} end
    coin = coin or tostring
    local function c(x) return coin(math.floor((x or 0) + 0.5)) end
    local out = {}
    if s.bought > 0 then
        out[#out + 1] = string.format("You bought %d for %s (%s each); %d still yours", s.bought, c(s.spent), c(s.buyEach), s.left)
    end
    local parts = {}
    if s.sold > 0 then parts[#parts + 1] = string.format("sold %d for %s (%s each after the cut)", s.sold, c(s.net), c(s.saleEach)) end
    if s.posts > 0 then parts[#parts + 1] = string.format("posted %d time%s (asking %s each)", s.posts, s.posts == 1 and "" or "s", c(s.askEach)) end
    if s.back > 0 then parts[#parts + 1] = string.format("%d back unsold", s.back) end
    if #parts > 0 then out[#out + 1] = "You " .. table.concat(parts, ", ") end
    if s.lost > 0 or s.cut > 0 then
        out[#out + 1] = string.format("Fees: %s in deposits lost%s, %s to the house's cut", c(s.lost), s.back > 0 and string.format(" (%d back unsold)", s.back) or "", c(s.cut))
    end
    if s.bought > 0 then
        out[#out + 1] = string.format("All in: %s (bought %s + deposits lost %s); back from sales %s: %s %s so far%s", c(s.allIn), c(s.spent), c(s.lost),
            c(s.boughtEarned), s.profit >= 0 and "ahead" or "behind", c(math.abs(s.profit)),
            s.left > 0 and string.format(" (%d left, cost %s each)", s.left, c(s.buyEach)) or "")
    elseif s.sold > 0 or s.lost > 0 then
        -- (Never bought here: looted, made, a crate's. "Doesn't seem to show when I bought them.")
        out[#out + 1] = string.format("Not bought at the auction house (looted, made or given): after fees it has brought %s", c(s.profit))
    end
    return out
end

-- The summary in words. coin(copper) -> text.
function L.Text(rows, tot, coin, nSales, nBuys)
    coin = coin or tostring
    local out = {}
    if #rows == 0 then
        out[#out + 1] = string.format("Flow's trade ledger: nothing bought through Flow Trader is on record yet (kept since 0.35.506). Auction sales read from your mail: %d.", nSales or 0)
        return out
    end
    out[#out + 1] = string.format("Flow's trade ledger: %d purchase(s) through Flow Trader, %d sale(s) read from your mail.", nBuys or 0, nSales or 0)
    out[#out + 1] = string.format("  so far: spent %s, earned %s from what sold, %s%s; %d of %d still unsold",
        coin(tot.spent), coin(tot.earned), tot.net >= 0 and "ahead " or "behind ", coin(math.abs(tot.net)), tot.left, tot.bought)
    for _, r in ipairs(rows) do
        out[#out + 1] = string.format("  %s: bought %d for %s, sold %d for %s, %d left: %s%s%s", tostring(r.name), r.bought, coin(r.spent), r.sold, coin(r.earned), r.left,
            r.net >= 0 and "ahead " or "behind ", coin(math.abs(r.net)), r.left > 0 and " so far" or "")
    end
    out[#out + 1] = "  (a sale counts only up to what Flow Trader bought of that item; what's unsold is counted as worth nothing yet)"
    return out
end

-------------------------------------------------------------------------------
-- Keeping
-------------------------------------------------------------------------------
function L.Add(e)
    if not (type(e) == "table" and e.kind and e.name) then return false end
    local s = store()
    e.t = e.t or (time and time()) or 0
    table.insert(s.entries, e)
    while #s.entries > L.MAX do table.remove(s.entries, 1) end
    -- (0.35.919) Whoever follows the ledger (the "ledgerEntry" registry: PostLog.lua keeps each post with
    -- what became of it, apart from these 500).
    for _, r in ns:Each("ledgerEntry") do
        if r.add then pcall(r.add, e) end
    end
    return true
end

-- What you still hold of something Flow Trader bought to resell (0.35.525):
-- { left, each (what it cost you, each) }, or nil. "Some of the items after I
-- purchased them I was told to vendor them, and when I went to vendor them,
-- I got a couple copper." Nothing told the bag marks the thing was bought to
-- resell, so it was judged like loot: the auction house wasn't worth it by
-- their stricter rule, and a vendor was. Disposition.lua asks this first.
local holdingAt, holdingRows
function L.HoldingOf(rows, name)
    for _, r in ipairs(rows or {}) do
        if r.name == name and (r.left or 0) > 0 then
            return { left = r.left, each = r.bought > 0 and math.floor(r.spent / r.bought + 0.5) or 0, resale = r.resale }
        end
    end
    return nil
end
function L.Holding(name)
    if type(name) ~= "string" then return nil end
    local s = ns.db and ns.db.ledger
    local entries = s and s.entries
    if not entries or #entries == 0 then return nil end
    -- (Worked out again only when the ledger changes: the bag marks ask for every item.)
    local last = entries[#entries]
    local sig = tostring(entries) .. ":" .. #entries .. ":" .. tostring(last and last.t)
    if holdingAt ~= sig then holdingAt, holdingRows = sig, (L.Summary(entries)) end
    return L.HoldingOf(holdingRows, name)
end

-- (26.52.31) Pure: what came back unsold since its last sale, by name, from the ledger's entries (the letters in
-- your mail): { [name] = { n = auctions back, lost = their deposits } }. Posting.lua gives up on an item by these
-- too: on Forever the game's chat line for an expired auction never came, so its own count stayed 0 for every
-- item (24 Dec: no record had one), while a Craftsman's Writ had come back 28 times by mail.
-- (26.53.73) house: only what came back from, or sold at, that one (HouseFees.lua: the neutral house, or your side's own; nil:
-- wherever): deposits lost at Booty Bay say nothing of your own auction house, nor the other way.
function L.BackSinceOf(entries, house)
    local HF = ns.houseFees
    local out = {}
    for _, e in ipairs(entries or {}) do
        if type(e) == "table" and type(e.name) == "string" and (house == nil or HF.Side(e.house) == HF.Side(house)) then
            if e.kind == "sale" then out[e.name] = nil
            elseif e.kind == "expired" then
                local b = out[e.name] or { n = 0, lost = 0 }
                b.n, b.lost = b.n + 1, b.lost + (tonumber(e.deposit) or 0)
                out[e.name] = b
            end
        end
    end
    return out
end
local backAt, backRows
-- What came back unsold of one item since its last sale there. house: nil: the one you're at, else your own side's.
-- -> auctions, deposits lost (0, 0: none)
function L.BackSince(name, house)
    local entries = ns.db and ns.db.ledger and ns.db.ledger.entries
    if type(name) ~= "string" or type(entries) ~= "table" or #entries == 0 then return 0, 0 end
    local last = entries[#entries]
    local sig = tostring(entries) .. ":" .. #entries .. ":" .. tostring(last and last.t)
    if backAt ~= sig then backAt, backRows = sig, {} end
    local side = ns.houseFees.Side(house or ns.houseFees.House())
    if not backRows[side] then backRows[side] = L.BackSinceOf(entries, side) end
    local b = backRows[side][name]
    return b and b.n or 0, b and b.lost or 0
end

-- Flow Trader bought something.
-- resale (0.35.529): the price each it was bought to be resold at (Flow Trader's deal).
function L.Bought(id, name, qty, cost, resale)
    if not (name and tonumber(cost)) then return false end
    ns:Log("trader", string.format("ledger: bought %d x %s for %s%s", tonumber(qty) or 1, tostring(name), ns.Money and ns.Money(cost) or tostring(cost),
        tonumber(resale) and (" to resell at " .. (ns.Money and ns.Money(resale) or tostring(resale)) .. " each") or ""))
    return L.Add({ kind = "buy", id = id, name = name, qty = tonumber(qty) or 1, money = -cost, src = "trader", resale = tonumber(resale) })
end

-------------------------------------------------------------------------------
-- Flow Auctions against the vendor (0.35.524).
--
-- "Is the flow auctioneer making me money or losing me money? Are you
-- tracking this? Can you show me?" Only partly: the sales were read from the
-- mail since 0.35.506, but nothing said what a vendor would have paid for the
-- same things, and the deposits lost on auctions that came back unsold were
-- wiped from an item's record at its next sale (Posting.lua keeps that count
-- only to know when to give up). And the letters showed what Flow had wrong:
-- the house kept 15% of 13 sales of 14, not the 5% Flow reckoned with, so
-- Flow thought the auction house beat the vendor by more than it did.
-- Now this ledger also keeps, for good:
--   * every post Flow Auctions makes: how many, the price asked, the deposit
--     and what a vendor pays for one;
--   * every auction that came back ("Auction expired: X", "Auction
--     cancelled: X" letters), with the deposit it lost: the deposit of the
--     last post of that thing, for as many as came back;
--   * with each sale, what a vendor pays for one.
-- /flow trades sets it out: what the sales paid after the house's cut, what
-- a vendor would have paid for the same, the deposits lost, and so what the
-- auction house earned you over vendoring, item by item. And the cut Flow
-- reckons with is the one in your letters (L.Cut), everywhere it plans a sale.
-------------------------------------------------------------------------------
L.CUT = 0.05        -- the house's cut until a letter says
L.CUT_LOOK = 20     -- sale letters the cut is read from (the newest)

-- Pure: the house's cut as a share of the price: the middle of the newest
-- sale letters' (each gives its price and its cut); none yet: L.CUT.
-- (26.53.73: of whichever house. What Flow reckons with is L.Cut, one house's own: HouseFees.lua.)
function L.CutOf(entries, look)
    local rates = {}
    for i = #(entries or {}), 1, -1 do
        local e = entries[i]
        local bid, cut = type(e) == "table" and tonumber(e.bid), type(e) == "table" and tonumber(e.cut)
        if e and e.kind == "sale" and bid and bid > 0 and cut and cut >= 0 then rates[#rates + 1] = cut / bid end
        if #rates >= (look or L.CUT_LOOK) then break end
    end
    if #rates == 0 then return L.CUT end
    table.sort(rates)
    return math.max(0, math.min(0.5, rates[math.floor((#rates + 1) / 2)]))
end
-- house: nil: the one you're at, else your own side's.
function L.Cut(house) return ns.houseFees.Cut(house) end

-- Pure: what a deposit costs, per copper a vendor pays (0.35.530): the middle
-- of your own posts (deposit / (vendor price x how many)); none yet: 0.2
-- (your first posts on this game all came to about a fifth).
-- (26.53.73) house: only the posts at that one (nil: any). 26 posts at the neutral house on 29 Dec, 3 times the vendor's price
-- each, made it 2 (as high as it went) for the Horde's too, and Flow Trader found hardly a deal worth its deposit. What
-- your purse really lost, where that was measured (e.paid). Not the game's own window's: those are Flow's guess by this very rate.
L.DEPOSIT_RATE, L.DEPOSIT_MOST = 0.2, 4
function L.DepositRateOf(entries, look, house, none)
    local rates, HF = {}, ns.houseFees
    for i = #(entries or {}), 1, -1 do
        local e = entries[i]
        local d, v, q = tonumber(e.paid) or tonumber(e.deposit), tonumber(e.vendor), tonumber(e.qty) or 1
        if e.kind == "post" and d and v and v > 0 and q > 0 and e.src ~= "game" and (house == nil or HF.Side(e.house) == HF.Side(house)) then rates[#rates + 1] = d / (v * q) end
        if #rates >= (look or 20) then break end
    end
    if #rates == 0 then return none or L.DEPOSIT_RATE end
    table.sort(rates)
    return math.max(0, math.min(L.DEPOSIT_MOST, rates[math.floor((#rates + 1) / 2)]))
end
-- What a post costs at the house you're at (else your own side's), by your posts there; none yet: its first figures.
function L.DepositRate()
    local s, HF = ns.db and ns.db.ledger, ns.houseFees
    return L.DepositRateOf(s and s.entries, nil, HF.House(), HF.Dep(nil, 2, true))
end

-- Pure: the newest post of a thing (by name) in the entries, or nil.
function L.LastPost(entries, name)
    for i = #(entries or {}), 1, -1 do
        local e = entries[i]
        if e.kind == "post" and e.name == name then return e end
    end
end
-- Pure: the deposit lost when `qty` of a thing came back: its last post's,
-- for as many as came back (nil: no post of it on record).
-- (26.53.73: only until the post log says which post it was, whose own deposit is put in its place: PostLog.lua.)
function L.DepositOf(entries, name, qty)
    local p = L.LastPost(entries, name)
    local d = p and tonumber(p.deposit)
    if not d then return nil end
    local pq = math.max(1, tonumber(p.qty) or 1)
    qty = math.max(1, tonumber(qty) or pq)
    if qty == pq then return d end
    return math.floor(d * qty / pq + 0.5)
end
-- What a vendor pays for one: the last post's note of it, else the game's.
function L.VendorOf(name, entries)
    local p = L.LastPost(entries or store().entries, name)
    if p and tonumber(p.vendor) then return tonumber(p.vendor) end
    if A.ItemInfo and type(name) == "string" then
        local ok, _, _, _, _, _, _, _, _, _, _, sell = pcall(A.ItemInfo, name)
        if ok and tonumber(sell) then return tonumber(sell) end
        -- (0.35.527) By name the game only answers for things it has seen lately: 9 of 11
        -- sold things had "a vendor: not known". Flow Auctions' record has their item
        -- number, which it always answers for (at once, or once it has loaded it).
        local id = L.IdOf(name, ns.db and ns.db.ah and ns.db.ah.posts) or L.IdOf(name, ns.db and ns.db.ah and ns.db.ah.postsNeutral)
        if id then
            local okI, _, _, _, _, _, _, _, _, _, _, sellI = pcall(A.ItemInfo, id)
            if okI and tonumber(sellI) then return tonumber(sellI) end
        end
    end
    return nil
end
-- Pure: an item's number from Flow Auctions' record ({ [id] = { name } }), by name.
function L.IdOf(name, posts)
    for id, rec in pairs(posts or {}) do
        if type(rec) == "table" and rec.name == name then return id end
    end
    return nil
end

-- Pure: an auction house letter with no invoice: "expired" or "cancelled",
-- the thing's name and how many (nil: neither). The formats are the game's
-- own subjects with %s for the thing ("Auction expired: %s").
function L.ReturnOf(subject, expiredFmt, cancelledFmt)
    if type(subject) ~= "string" then return nil end
    local function try(fmt)
        if type(fmt) ~= "string" or fmt == "" then return nil end
        local pat = "^" .. fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$"
        return subject:match(pat)
    end
    for _, k in ipairs({ { "expired", expiredFmt or "Auction expired: %s" }, { "cancelled", cancelledFmt or "Auction cancelled: %s" } }) do
        local name = try(k[2])
        if name then
            local qty = L.SubjectCount(name)
            return k[1], (name:gsub("%s*%(%d+%)%s*$", "")), qty
        end
    end
    return nil
end

-- Something was posted: by Flow Auctions, or (src "game", 0.35.919) in the game's own window.
-- (26.52.35) sent: what confirmed it (PostSent.lua PS.Count): { by = "game" | "bags", aid = the auction's number,
-- t = when it was sent }. Every post comes here only once the auction house has taken it.
function L.Posted(id, name, qty, each, deposit, vendor, src, sent)
    if not name then return false end
    local HF = ns.houseFees
    return L.Add({ kind = "post", id = id, name = name, qty = tonumber(qty) or 1, each = tonumber(each), t = sent and sent.t or nil,
                   house = sent and sent.house or HF.House(), dur = sent and sent.dur or nil, com = (sent and sent.com) or nil,   -- (26.53.73: whose fees they were)
                   deposit = tonumber(deposit), vendor = tonumber(vendor), src = src or "flow", by = sent and sent.by or nil, aid = sent and sent.aid or nil })
end

-- Pure: the auction house against the vendor, item by item.
--   entries: the ledger's; vendorOf(name) -> copper for one (nil: unknown),
--   asked for a sale that didn't keep it.
--   -> rows = { { name, sold, paid, vendor, over, unknown, returned, lost, net } } (worst first), totals
function L.Auctions(entries, vendorOf)
    local by, rows = {}, {}
    local tot = { sales = 0, paid = 0, cut = 0, vendor = 0, over = 0, unknown = 0, returned = 0, lost = 0, lostUnknown = 0 }
    local function row(name)
        local r = by[name]
        if not r then
            r = { name = name, sold = 0, paid = 0, vendor = 0, over = 0, unknown = 0, returned = 0, lost = 0 }
            by[name] = r
            rows[#rows + 1] = r
        end
        return r
    end
    for _, e in ipairs(entries or {}) do
        if e.kind == "sale" and e.name then
            local r, q = row(e.name), math.max(1, tonumber(e.qty) or 1)
            local bid, cut = tonumber(e.bid), tonumber(e.cut)
            -- (What the sale brought: its price less the cut. The letter's money also holds the deposit coming back.)
            local paid = (bid and cut) and (bid - cut) or (tonumber(e.money) or 0)
            r.sold, r.paid = r.sold + q, r.paid + paid
            -- (26.53.73: what the house kept of the deposit though it sold.)
            r.lost, tot.lost = r.lost + (tonumber(e.kept) or 0), tot.lost + (tonumber(e.kept) or 0)
            tot.sales, tot.paid, tot.cut = tot.sales + 1, tot.paid + paid, tot.cut + (cut or 0)
            local v = tonumber(e.vendor) or (vendorOf and vendorOf(e.name))
            if v then
                r.vendor, r.over = r.vendor + v * q, r.over + paid - v * q
                tot.vendor, tot.over = tot.vendor + v * q, tot.over + paid - v * q
            else
                r.unknown, tot.unknown = r.unknown + 1, tot.unknown + 1
            end
        elseif (e.kind == "expired" or e.kind == "cancelled") and e.name then
            local r = row(e.name)
            r.returned, tot.returned = r.returned + 1, tot.returned + 1
            local d = tonumber(e.deposit)
            if d then r.lost, tot.lost = r.lost + d, tot.lost + d
            else tot.lostUnknown = tot.lostUnknown + 1 end
        end
    end
    for _, r in ipairs(rows) do r.net = r.over - r.lost end
    tot.net = tot.over - tot.lost
    table.sort(rows, function(a, b)
        if a.net ~= b.net then return a.net < b.net end
        return tostring(a.name) < tostring(b.name)
    end)
    return rows, tot
end

-- Pure: that in words. coin(copper) -> text; cut: the share the house keeps.
function L.AuctionText(rows, tot, coin, cut)
    coin = coin or tostring
    local function signed(c) return (c >= 0 and "+" or "-") .. coin(math.abs(math.floor(c + 0.5))) end
    if tot.sales == 0 and tot.returned == 0 then
        return { "Flow Auctions against the vendor: no sale or returned auction read from your mail yet (open your mailbox)." }
    end
    local out = {}
    out[#out + 1] = string.format("Flow Auctions against the vendor: %s over vendoring so far (%d sale%s, %d auction%s back unsold)",
        signed(tot.net), tot.sales, tot.sales == 1 and "" or "s", tot.returned, tot.returned == 1 and "" or "s")
    out[#out + 1] = string.format("  the sales paid %s after the house's cut of %s (it keeps about %d%%); a vendor would have paid %s for the same; deposits lost: %s",
        coin(tot.paid), coin(tot.cut), math.floor((cut or L.CUT) * 100 + 0.5), coin(tot.vendor), coin(tot.lost))
    if tot.unknown > 0 then
        out[#out + 1] = string.format("  (%d sale%s left out of the sum: no vendor price known for %s)", tot.unknown, tot.unknown == 1 and "" or "s", tot.unknown == 1 and "it" or "them")
    end
    if tot.lostUnknown > 0 then
        out[#out + 1] = string.format("  (%d unsold auction%s Flow didn't post: its deposit isn't known)", tot.lostUnknown, tot.lostUnknown == 1 and "" or "s")
    end
    for _, r in ipairs(rows) do
        local parts = {}
        if r.sold > 0 then parts[#parts + 1] = string.format("sold %d for %s (a vendor: %s)", r.sold, coin(r.paid), r.unknown > 0 and "not known" or coin(r.vendor)) end
        if r.returned > 0 then parts[#parts + 1] = string.format("back unsold %dx (deposits %s)", r.returned, coin(r.lost)) end
        out[#out + 1] = string.format("  %s: %s: %s", tostring(r.name), table.concat(parts, "; "), signed(r.net))
    end
    return out
end

-- Reads the auction house's letters in your open mailbox. -> how many were new
function L.ScanInbox()
    if not (GetInboxNumItems and GetInboxHeaderInfo and GetInboxInvoiceInfo) then L.noMail = true return 0 end
    local okN, n = pcall(GetInboxNumItems)
    n = okN and tonumber(n) or 0
    local counts, info = {}, {}
    for i = 1, n do
        local okI, kind, item, player, bid, _, deposit, cut = pcall(GetInboxInvoiceInfo, i)
        if okI and (kind == "seller" or kind == "buyer") and type(item) == "string" then
            local okH, _, _, _, subject, money = pcall(GetInboxHeaderInfo, i)
            subject = okH and subject or nil
            bid, deposit, cut = tonumber(A.Safe(bid)) or 0, tonumber(A.Safe(deposit)) or 0, tonumber(A.Safe(cut)) or 0
            local key = L.Key(kind, item, player, bid, deposit, cut, subject)
            counts[key] = (counts[key] or 0) + 1
            info[key] = { kind = kind, name = item, qty = L.SubjectCount(subject), bid = bid, deposit = deposit, cut = cut,
                          money = okH and tonumber(A.Safe(money)) or nil }
        elseif okI then
            -- (0.35.524) No invoice: an auction that came back unsold, or that you cancelled.
            local okH, _, _, _, subject = pcall(GetInboxHeaderInfo, i)
            local back, name, qty = L.ReturnOf(okH and A.Safe(subject) or nil, _G.AUCTION_EXPIRED_MAIL_SUBJECT, _G.AUCTION_REMOVED_MAIL_SUBJECT)
            if back then
                local key = L.Key(back, name, nil, 0, 0, 0, subject)
                counts[key] = (counts[key] or 0) + 1
                info[key] = { kind = back, name = name, qty = qty }
            end
        end
    end
    local s = store()
    local new = 0
    for key, more in pairs(L.NewOnes(counts, s.inbox)) do
        local m = info[key]
        for _ = 1, more do
            if m.kind == "seller" then
                -- (What the letter pays: the price and your deposit back, less the house's cut.)
                local paid = (m.money and m.money > 0) and m.money or (m.bid + m.deposit - m.cut)
                local okV, vendor = pcall(L.VendorOf, m.name, s.entries)
                -- (26.53.73: back: the deposit that came with it; inv: what the letter's own invoice calls the deposit.)
                L.Add({ kind = "sale", name = m.name, qty = m.qty, money = paid, bid = m.bid, cut = m.cut, src = "mail",
                        vendor = okV and vendor or nil, back = math.max(0, paid - m.bid + m.cut), inv = m.deposit > 0 and m.deposit or nil })
            elseif m.kind == "expired" or m.kind == "cancelled" then
                L.Add({ kind = m.kind, name = m.name, qty = m.qty, deposit = L.DepositOf(s.entries, m.name, m.qty), src = "mail" })
            else
                L.Add({ kind = "won", name = m.name, qty = m.qty, money = -m.bid, src = "mail" })
            end
            new = new + 1
        end
    end
    s.inbox = counts
    L.scans = (L.scans or 0) + 1
    if new > 0 then ns:Log("trader", string.format("ledger: %d new auction letter(s) read from your mail", new)) end
    return new
end
-------------------------------------------------------------------------------
-- What's waiting in your mailbox (0.35.666). "Can you see what is in my mail too? I have some items
-- waiting there? Not looking to flood the market with our stash." Flow read only the auction house's
-- letters for money. Now, each time the mailbox is open, it notes every letter's things (what, how many,
-- from whom, days left), only read, never taken; /flow mail and the diagnostics say what was there.
-------------------------------------------------------------------------------
L.ATTACH = 16
function L.ReadMailbox()
    if not (GetInboxNumItems and GetInboxHeaderInfo) then return nil end
    local okN, n = pcall(GetInboxNumItems)
    n = okN and tonumber(A.Safe(n)) or 0
    local letters = {}
    for i = 1, n do
        local okH, _, _, sender, subject, money, cod, daysLeft, hasItem = pcall(GetInboxHeaderInfo, i)
        if okH then
            local letter = { sender = A.Safe(sender), subject = A.Safe(subject), money = tonumber(A.Safe(money)) or 0,
                             cod = tonumber(A.Safe(cod)) or 0, days = tonumber(A.Safe(daysLeft)), items = {} }
            if hasItem and GetInboxItem then
                for a = 1, (_G.ATTACHMENTS_MAX_RECEIVE or L.ATTACH) do
                    local okI, name, itemID, _, count = pcall(GetInboxItem, i, a)
                    name = okI and A.Safe(name) or nil
                    if type(name) == "string" and name ~= "" then
                        letter.items[#letter.items + 1] = { name = name, id = tonumber(A.Safe(itemID)), count = tonumber(A.Safe(count)) or 1 }
                    end
                end
            end
            letters[#letters + 1] = letter
        end
    end
    store().mailbox = { at = time(), letters = letters }
    -- (26.52.30) Your bags' counts of what's in it, at this moment: what you take after the last read is known by them.
    if ns.buyLog and ns.buyLog.Snap then pcall(ns.buyLog.Snap) end
    return letters
end
-- Pure: the mailbox in lines. box: { at, letters }; now: time(); coin(copper) -> text.
function L.MailLines(box, now, coin)
    coin = coin or tostring
    if not (box and box.letters) then return { "Flow: your mailbox: not seen yet (open a mailbox once)." } end
    local out = { string.format("Flow: your mailbox when you last opened it (%s): %d letter(s)", ns.auction and ns.auction.Ago and ns.auction.Ago((now or 0) - (box.at or 0)) or "earlier", #box.letters) }
    local total = {}
    for _, l in ipairs(box.letters) do
        local things = {}
        for _, it in ipairs(l.items or {}) do
            things[#things + 1] = string.format("%d x %s", it.count or 1, tostring(it.name))
            total[it.name] = (total[it.name] or 0) + (it.count or 1)
        end
        if #things > 0 or (l.money or 0) > 0 then
            out[#out + 1] = string.format("  %s%s: %s%s%s", tostring(l.sender or "?"), l.subject and (" (" .. tostring(l.subject) .. ")") or "",
                #things > 0 and table.concat(things, ", ") or "", (l.money or 0) > 0 and ((#things > 0 and ", " or "") .. coin(l.money)) or "",
                l.days and string.format("; %d day(s) left", math.floor(l.days)) or "")
        end
    end
    if #out == 1 then out[#out + 1] = "  nothing waiting" end
    return out, total
end
ns.commands.mail = function()
    local lines = L.MailLines(store().mailbox, time(), ns.Money)
    for i, l in ipairs(lines) do if i == 1 then ns:Print(l) else print(l) end end
end

-- (0.35.680) "I got a mail database error pulling stuff out of the mailbox." Flow only reads the
-- mailbox, but it read every letter and every attachment again on each inbox update, and the game
-- sends one for every thing you take. Now it reads once when the mailbox opens and once more when
-- the updates have settled (L.MAIL_SETTLE seconds without one). Whether Flow's reads had anything
-- to do with the error isn't known yet: each error the game shows while the mailbox is open is
-- written down with what Flow did just before it ([mail] lines, the problems list).
L.MAIL_SETTLE = 0.8
local mail = { open = false, lastUpdate = 0, lastRead = 0, reads = 0, waiting = false }
L._mail = mail   -- (tests)
-- Pure: whether the inbox updates have settled long enough to read it again.
function L.MailSettled(lastUpdate, now) return (now or 0) - (lastUpdate or 0) >= L.MAIL_SETTLE end
local function readMail(why)
    if not mail.open then return end
    pcall(L.ScanInbox)
    -- (26.52.30) Just opened and the game has no letter to show yet: what Flow knew of the mailbox stays until the
    -- game's list comes (its update is read a moment later). An empty read here said "buy 9 more" for a second.
    if not (why == "opened" and GetInboxNumItems and (A.Safe(GetInboxNumItems()) or 0) == 0) then pcall(L.ReadMailbox) end
    mail.lastRead, mail.reads = GetTime(), mail.reads + 1
    ns:Log("mail", string.format("Flow read your mailbox (%s), read %d this visit", why, mail.reads))
end
local function readWhenSettled()
    if mail.waiting then return end
    mail.waiting = true
    local function check()
        if not mail.open then mail.waiting = false return end
        if L.MailSettled(mail.lastUpdate, GetTime()) then
            mail.waiting = false
            readMail("updates settled")
        else
            C_Timer.After(L.MAIL_SETTLE, check)
        end
    end
    C_Timer.After(L.MAIL_SETTLE, check)
end
ns:On("MAIL_SHOW", function()
    mail.open, mail.reads = true, 0
    readMail("opened")
end)
ns:On("MAIL_INBOX_UPDATE", function()
    mail.lastUpdate = GetTime()
    readWhenSettled()
end)
ns:On("MAIL_CLOSED", function() mail.open = false end)
-- Pure: the line written down for an error shown while the mailbox is open.
function L.MailErrorLine(msg, now, lastRead, lastUpdate)
    local function ago(t) return (t and t > 0) and string.format("%.1f s", now - t) or "never" end
    return string.format("the game said \"%s\" at the mailbox; Flow last read it %s before, the last inbox update was %s before",
        tostring(msg), ago(lastRead), ago(lastUpdate))
end
-- (0.35.719) "Not enough rage" x293, "Ability is not ready yet" x335 ... all "at the mailbox": the mailbox
-- counted as open from MAIL_SHOW until MAIL_CLOSED, and when the game didn't send that one, every error
-- after (the fights included) was written down as the mailbox's. Now only while its window is showing,
-- and not in a fight.
-- Pure: is an error the mailbox's? open: Flow saw it open; shown: its window is on screen (nil: unknown);
-- fighting: you're in a fight.
function L.MailErrorCounts(open, shown, fighting)
    return open == true and shown ~= false and not fighting
end
-- (0.35.936) "Internal mail database error." x6 between 5 and 12 Dec. The one the log still held
-- (12 Dec 17:59:14): Flow had last read the mailbox 4.2 s before, at its opening, and an inbox update
-- came 0.1 s before the error: things were being taken out, and Flow takes nothing out of a letter
-- (it calls GetInboxNumItems, GetInboxHeaderInfo, GetInboxInvoiceInfo and GetInboxItem, nothing
-- else). So an error counts as a Flow problem only when Flow read the mailbox within L.MAIL_NEAR
-- seconds before it; any other is written in the log as the game's own and left off the list.
L.MAIL_NEAR = 1
-- Pure: did Flow read the mailbox just before this error?
function L.MailErrorNearRead(now, lastRead, near)
    return (lastRead or 0) > 0 and (now or 0) - lastRead <= (near or L.MAIL_NEAR)
end
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    local shown = MailFrame and MailFrame.IsShown and MailFrame:IsShown() or nil
    if MailFrame and not shown then mail.open = false end   -- (closed without the game saying)
    if not L.MailErrorCounts(mail.open, shown, InCombatLockdown()) then return end
    local text = A.Safe(msg)
    if type(text) ~= "string" then return end
    local now = GetTime()
    local line = L.MailErrorLine(text, now, mail.lastRead, mail.lastUpdate)
    local flows = L.MailErrorNearRead(now, mail.lastRead)
    ns:Log("mail", line .. (flows and "" or ": not near a read of Flow's, so the game's own (Flow only reads the mailbox, it takes nothing out)"))
    if flows and ns.problems and ns.problems.Note then ns.problems.Note("mail", "mailbox", "the game said \"" .. text .. "\" at the mailbox") end
end)

function L.Lines()
    local s = store()
    local nSales, nBuys, nWon = 0, 0, 0
    for _, e in ipairs(s.entries) do
        if e.kind == "sale" then nSales = nSales + 1 elseif e.kind == "buy" then nBuys = nBuys + 1 elseif e.kind == "won" then nWon = nWon + 1 end
    end
    -- (0.35.524) Flow Auctions against the vendor first: the question asked most.
    local aRows, aTot = L.Auctions(s.entries, function(name)
        local ok, v = pcall(L.VendorOf, name, s.entries)
        return ok and v or nil
    end)
    local out = L.AuctionText(aRows, aTot, ns.Money, L.Cut())
    local rows, tot = L.Summary(s.entries)
    for _, l in ipairs(L.Text(rows, tot, ns.Money, nSales, nBuys)) do out[#out + 1] = l end
    out[#out + 1] = string.format("  on record: %d entr%s; purchases won per your mail: %d; mailbox read %d time(s) this session%s",
        #s.entries, #s.entries == 1 and "y" or "ies", nWon, L.scans or 0, L.noMail and "; this game doesn't hand out the letters' invoices" or "")
    out[#out + 1] = "  Open your mailbox so Flow reads the auction house's letters. /flow trades forget starts again."
    return out
end

ns.commands.trades = function(arg)
    arg = (arg or ""):lower():match("^%s*(.-)%s*$")
    if arg == "forget" then
        ns.db.ledger = {}
        ns:Print("the trade ledger is empty again.")
        return
    end
    for i, l in ipairs(L.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "trades", { order = 61, title = "Trade ledger", lines = {
    "/flow trades - is the auction house earning you more than a vendor would? What your sales paid after the house's cut, what a vendor would have paid, the deposits lost on unsold auctions, item by item (read from your mailbox when it's open).",
    "Then what Flow Trader bought and what of it has sold: spent, earned, still unsold.",
    "/flow trades forget starts the record again.",
} })
