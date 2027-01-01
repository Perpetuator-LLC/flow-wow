-------------------------------------------------------------------------------
-- Every post, with what the market looked like and what became of it (0.35.919).
--
-- "We do see where our trades happen ... I want to figure out how to look at this like an experiment and
-- maximize profits by placing our price where it will probably sell." Reading the ledger for that
-- (docs/TRADING.md, "Where we price, against what sold") hit four walls:
--   * a sale letter names no post: one letter can be several posts bought together (Medium Hide x7 was
--     our 1 + 6 at 3.93s), and its time is when you opened the mailbox, not when it sold;
--   * nothing said how the listings stood when we posted, nor how old the price we posted from was;
--   * when it sold was heard in chat, but kept only as the latest per item;
--   * the ledger keeps 500 entries, letters included: posts from ten days before were gone.
-- So each post gets its own record here, per character, PL.MAX kept:
--   when, the item, how many, the price, the deposit, the house (your faction's or a neutral one), who
--   posted it (Flow Auctions or the game's window), for how long, how old Flow's price was, and the book
--   beside it (AuctionBook.lua: this visit's search, else the last whole read: the cheapest, the 10%, 25%
--   and 50% prices, the deep price, how many listed, how many under ours);
--   then: when the game first said "A buyer has been found" for it (the cheapest of your open posts of
--   that item is the one a buyer takes), and what the letters brought: sold, back unsold, or cancelled,
--   with how many and whether one letter covered several posts.
-- `/flow posts` and the diagnostics show them.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api
local PL = {}
ns.postLog = PL

PL.MAX = 1000
-- (26.52.69) It was 11 h, the shortest auction as the game's buttons name it. On 23 Dec 12 Medium Leather, 6 Bloodbelly
-- Fish and 3 Greater Mystic Essence posted for "24 h" were back unsold within 9.9 h (the letters' counts and deposits
-- are those posts' own), so their letters were put on other posts, and what sold and what didn't was mixed up. How
-- long an auction really has is read from the house's own list now (OwnedAuctions.lua, p.life).
PL.EXPIRE_MIN = 7.5 * 3600   -- an "expired" letter can't be for a post younger than this

ns:OnLoad(function(saved)
    saved.postLog = saved.postLog or {}
end)
ns:PerCharacter("postLog")
-- (26.51.44) Two self-tests posted into the ledger with the post log still following it, so each reload
-- since 13 Dec added a pair to your real log: "Linen Cloth x20 at 15c" (as Flow Auctions) and, a second
-- later, "Bent Spoon x1 at 2g" (as the game's window). The tests stand the log in now (ns.tests.WithLedger);
-- the pairs already saved go once, matched narrowly: both records exactly as the tests made them, unsold,
-- and within PL.TEST_SLACK seconds of each other. A real post of either, alone, stays.
PL.TEST_POSTS = {
    { id = 2589, name = "Linen Cloth", qty = 20, each = 15, src = "flow", dep = 120 },
    { id = 5370, name = "Bent Spoon", qty = 1, each = 20000, src = "game" },
}
PL.TEST_SLACK = 5
local function isTestPost(p, m)
    return type(p) == "table" and p.id == m.id and p.name == m.name and p.qty == m.qty and p.each == m.each
        and p.src == m.src and (m.dep == nil or p.dep == m.dep) and (p.sold or 0) == 0
end
-- Pure: the test pairs in a list. -> { [index] = true }
function PL.TestPairs(list)
    local drop, A, B = {}, PL.TEST_POSTS[1], PL.TEST_POSTS[2]
    list = list or {}
    for i, p in ipairs(list) do
        if not drop[i] and isTestPost(p, A) then
            for j = math.max(1, i - 3), math.min(#list, i + 3) do
                local q = list[j]
                if j ~= i and not drop[j] and isTestPost(q, B) and math.abs((q.t or 0) - (p.t or 0)) <= PL.TEST_SLACK then
                    drop[i], drop[j] = true, true
                    break
                end
            end
        end
    end
    return drop
end
-- Pure: takes them out of the list, in place. -> how many went
function PL.DropTestPairs(list)
    local drop, keep, n = PL.TestPairs(list), {}, 0
    for i, p in ipairs(list or {}) do
        if drop[i] then n = n + 1 else keep[#keep + 1] = p end
    end
    if n > 0 then
        for i = #list, 1, -1 do list[i] = nil end
        for i, p in ipairs(keep) do list[i] = p end
    end
    return n
end

local function store()
    ns.db.postLog = ns.db.postLog or {}
    local s = ns.db.postLog
    s.list, s.n = s.list or {}, s.n or 0
    if not s.testPairsGone then
        s.testPairsGone = true
        local n = PL.DropTestPairs(s.list)
        if n > 0 then ns:Log("ah", string.format("post log: took out %d entries the self-tests had made (26.51.44)", n)) end
    end
    return s
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- A post's record. e: the ledger's post entry ({ t, id, name, qty, each, deposit }); ctx: { house, src,
-- hours, priceAt, book } (book: AuctionBook's B.ForPost).
function PL.Make(n, e, ctx)
    ctx = ctx or {}
    local r = { n = n, t = e.t, id = e.id, name = e.name, qty = math.max(1, tonumber(e.qty) or 1), each = tonumber(e.each),
                by = e.by, aid = e.aid,   -- (26.52.35: how it was confirmed, and the auction's number)
                com = e.com, v = tonumber(e.vendor),   -- (26.53.73: does it stack; what a vendor pays for one: what its deposit goes by)
                dep = tonumber(e.deposit), house = ctx.house, src = ctx.src, hrs = ctx.hours, pAt = ctx.priceAt, sold = 0, back = 0 }
    local b = ctx.book
    if b and b.s then
        r.bk = { src = b.src, age = math.floor(b.age or 0), mn = b.s.mn, p10 = b.s.p10, p25 = b.s.p25, p50 = b.s.p50,
                 u = b.s.u, dp = b.s.dp, ahead = b.ahead }
    end
    return r
end

local function open(p) return not p.out end
local function left(p) return p.qty - (p.sold or 0) - (p.back or 0) end
-- (26.53.73) The deposit of `n` of a post: as quoted, and as your purse says where that was measured.
local function share(p, n)
    local q = math.max(1, p.qty or 1)
    local cost = ns.houseFees.Cost(p)
    return p.dep and p.dep * n / q, cost and cost * n / q
end
local function sum(at, p, n)
    local quoted, cost = share(p, n)
    at.quoted = at.quoted and quoted and at.quoted + quoted or nil
    at.cost = at.cost and cost and at.cost + cost or nil
end
local function sameHouse(a, b) return ns.houseFees.Side(a) == ns.houseFees.Side(b) end
local function settle(p, t)
    if left(p) <= 0 then
        p.out = ((p.sold or 0) > 0 and (p.back or 0) > 0) and "part" or ((p.sold or 0) > 0 and "sold" or (p.backKind or "expired"))
        p.outT = t
    end
end

-- A sale letter: `qty` at `unit` each onto the open posts of that item at that price (within 1c), oldest
-- first. -> the posts it covered, and how many it couldn't place (a post Flow didn't see).
-- (26.52.70) The very price before one a copper off: Light Leather sold at 38c on 25 Dec went onto a 37c post of 11 Dec.
-- (26.53.73) house: which it's from, by its cut (nil: can't tell): that house's posts first.
-- -> and what the deposits of what sold came to: { quoted, cost } (nil in it: not known)
function PL.Sold(list, name, qty, unit, t, house)
    local need, touched, fits, dep = qty or 0, {}, {}, { quoted = 0, cost = 0 }
    for i, p in ipairs(list or {}) do
        local gap = p.name == name and open(p) and (p.t or 0) <= (t or 0) and p.each and unit and math.abs(p.each - unit)
        if gap and gap <= 1 then fits[#fits + 1] = { p = p, i = i, off = gap >= 0.5, other = house ~= nil and not sameHouse(p.house, house) } end
    end
    table.sort(fits, function(a, b)
        if a.other ~= b.other then return b.other end
        if a.off ~= b.off then return b.off end
        return a.i < b.i
    end)
    for _, c in ipairs(fits) do
        if need <= 0 then break end
        local p = c.p
        if left(p) > 0 then
            local take = math.min(need, left(p))
            if take > 0 then
                p.sold, need = (p.sold or 0) + take, need - take
                p.paidAt = t
                touched[#touched + 1] = p
                sum(dep, p, take)
                settle(p, t)
            end
        end
    end
    if #touched > 1 then for _, p in ipairs(touched) do p.merged = true end end
    return touched, need, dep
end

-- A letter bringing `qty` back (kind "expired" or "cancelled"): onto the open posts of that item (an expired one only
-- onto posts old enough to have run out). -> the posts, how many it couldn't place.
-- (26.52.69) Which: one with that very count left first, one the house's list hasn't shown sold, then the dearest
-- (buyers take the cheapest first, so that's what is left), then the oldest. It was the oldest, whatever its price:
-- of a ladder's rungs the cheap ones that had sold were marked as back.
-- (26.53.73) Before all that, one whose time is up (its length is known since 26.52.71): with the same thing up at two houses, or
-- for 8 and for 24 hours, the count alone can't say which came back.
function PL.BackOrder(list, name, qty, kind, t)
    local out = {}
    for i, p in ipairs(list or {}) do
        local least = math.min(PL.EXPIRE_MIN, p.life and p.life * 0.95 or PL.EXPIRE_MIN)
        if p.name == name and open(p) and (p.t or 0) <= (t or 0) and (kind ~= "expired" or (t or 0) - (p.t or 0) >= least) then
            local runs = kind == "expired" and (p.life or p.dur and p.hrs and p.hrs * 3600)
            out[#out + 1] = { p = p, i = i, exact = left(p) == qty, seen = p.soldSeen ~= nil, early = runs and (t or 0) - (p.t or 0) < runs * 0.95 or false }
        end
    end
    table.sort(out, function(a, b)
        if a.early ~= b.early then return b.early end
        if a.exact ~= b.exact then return a.exact end
        if a.seen ~= b.seen then return b.seen end
        if (a.p.each or 0) ~= (b.p.each or 0) then return (a.p.each or 0) > (b.p.each or 0) end
        return a.i < b.i
    end)
    return out
end
function PL.Back(list, name, qty, kind, t)
    local need, touched, dep = qty or 0, {}, { quoted = 0, cost = 0 }
    for _, c in ipairs(PL.BackOrder(list, name, qty, kind, t)) do
        if need <= 0 then break end
        local p = c.p
        local take = math.min(need, left(p))
        if take > 0 then
            p.back, need = (p.back or 0) + take, need - take
            p.backKind = kind
            if kind == "expired" and (p.sold or 0) == 0 and left(p) <= 0 then p.soldSeen = nil end   -- (the letter knows better)
            touched[#touched + 1] = p
            sum(dep, p, take)
            settle(p, t)
        end
    end
    return touched, need, dep
end
-- (26.53.73) A letter's entry in the ledger put on the posts, and the posts' house and deposits put on the entry: house, com; a
-- sale's quoted (what the game quoted for what sold) and kept (what the house kept of it though it sold: the letter's
-- e.back is what came back); a return's deposit, its own post's and not the item's last one's. -> the posts, how many it couldn't place
PL.ROUNDS = 2   -- copper: less isn't kept, it's the game rounding
function PL.Letter(list, e)
    local q = math.max(1, tonumber(e.qty) or 1)
    local touched, unplaced, dep
    if e.kind == "sale" then
        local bid = tonumber(e.bid)
        if not (bid and bid > 0) then return {}, 0 end
        touched, unplaced, dep = PL.Sold(list, e.name, q, bid / q, e.t, ns.houseFees.HouseOfCut(bid, e.cut, ns.houseFees.Own()) or e.house)
    else touched, unplaced, dep = PL.Back(list, e.name, q, e.kind, e.t) end
    local p = touched[1]
    if p then
        local one = true
        for _, x in ipairs(touched) do if not sameHouse(x.house, p.house) then one = false end end
        -- (Posts from before 26.53.73 don't say whether it stacks: more than one in a post does.)
        if one then e.house, e.com = p.house or e.house, p.com or (p.qty or 1) > 1 or ns.houseFees.Commodity(p.id) or nil end
        if unplaced == 0 and one and dep.cost then
            if e.kind ~= "sale" then e.deposit = math.floor(dep.cost + 0.5)
            else
                e.quoted = math.floor(dep.quoted + 0.5)
                local kept = e.back and dep.cost - e.back or 0
                e.kept = kept > PL.ROUNDS and math.floor(kept + 0.5) or nil
            end
        end
    end
    ns.houseFees.Dirty()
    return touched, unplaced
end
-- (26.52.69) Pure: every letter in the ledger put onto the posts again, from the start, by the rules above. Only when
-- the ledger reaches back to before the first post (else a letter that has dropped out of it would be lost).
-- -> true when it was done
function PL.Replay(list, entries)
    local first = list and list[1]
    if not (first and entries and entries[1] and (entries[1].t or 0) <= (first.t or 0)) then return false end
    for _, p in ipairs(list) do p.sold, p.back, p.backKind, p.out, p.outT, p.paidAt, p.merged = 0, 0, nil, nil, nil, nil, nil end
    for _, e in ipairs(entries) do
        if e.kind == "sale" or e.kind == "expired" or e.kind == "cancelled" then PL.Letter(list, e) end
    end
    return true
end

-- The game said "A buyer has been found for your auction of <name>": the post a buyer takes first is
-- the cheapest of your open ones (oldest first at one price) that hasn't had as many lines as units.
-- -> that post, or nil
function PL.Heard(list, name, now)
    local best
    for _, p in ipairs(list or {}) do
        if p.name == name and open(p) and (p.t or 0) <= (now or 0) and (p.lines or 0) < left(p) + (p.sold or 0) then
            if not best or (p.each or 0) < (best.each or 0) then best = p end
        end
    end
    if best then
        best.lines = (best.lines or 0) + 1
        best.heard = best.heard or now
    end
    return best
end

-- (0.35.923) A later look at the item's listings (others' only, cheapest first): a post that went up at
-- the front (no unit under it) and still has units for sale is "undercut" the first time a look shows
-- someone else's units under its price: p.cut = seconds after posting. Until then p.ok = the latest
-- look that still had it in front (so a post never undercut says for how long at least). Only looks at
-- the same house, a minute or more after the post, within its auction's hours. -> posts changed
function PL.SeenIn(list, id, levels, t, house)
    local changed = 0
    for _, p in ipairs(list or {}) do
        if p.id == id and open(p) and not p.cut and p.bk and p.bk.ahead == 0 and p.house == house
            and (p.lines or 0) < p.qty and t - (p.t or t) >= 60 and t - (p.t or t) <= (p.hrs or 48) * 3600 then
            local under = 0
            for _, l in ipairs(levels or {}) do if p.each and l.price < p.each then under = under + l.q end end
            if under > 0 then p.cut = t - p.t else p.ok = t - p.t end
            changed = changed + 1
        end
    end
    return changed
end
function PL.Seen(id, levels, t, house) return PL.SeenIn(store().list, id, levels, t, house) end

-- Pure: one item's posts, summed: { posts, old (posted over 24 h ago), in24 (of those, a buyer found
-- within 24 h), heard = { hours to the first sale... }, cut = { minutes to undercut... }, front (posts at the
-- front that a look followed), name }. since: only posts from then on.
function PL.ItemStats(list, id, now, since)
    local s = { posts = 0, old = 0, in24 = 0, heard = {}, cut = {}, front = 0 }
    for _, p in ipairs(list or {}) do
        if p.id == id and (p.t or 0) >= (since or 0) then
            s.posts, s.name = s.posts + 1, p.name
            if now - (p.t or now) >= 86400 then
                s.old = s.old + 1
                if p.heard and p.heard - p.t <= 86400 then s.in24 = s.in24 + 1 end
            end
            if p.heard then s.heard[#s.heard + 1] = (p.heard - p.t) / 3600 end
            if p.cut then s.cut[#s.cut + 1] = p.cut / 60 end
            if p.cut or p.ok then s.front = s.front + 1 end
        end
    end
    table.sort(s.heard); table.sort(s.cut)
    return s
end
function PL.Stats(id, now, since) return PL.ItemStats(store().list, id, now or time(), since) end

-- Item IDs posted since `since`.
function PL.RecentOf(list, since)
    local out = {}
    for _, p in ipairs(list or {}) do if p.id and (p.t or 0) >= (since or 0) then out[p.id] = true end end
    return out
end
function PL.RecentIds(since) return PL.RecentOf(store().list, since) end

-- Pure: a post in one line. coin(copper) -> text; date(t) -> text.
function PL.Line(p, coin, date)
    local parts = { string.format("#%d %s %s x%d @%s%s (%s, %s%s)", p.n or 0, date(p.t or 0), tostring(p.name), p.qty or 1, coin(p.each or 0),
        p.how and p.how ~= "flow" and (" " .. (p.how == "yours" and "your price" or "experiment's price")) or "",
        tostring(p.house or "?"), tostring(p.src or "?"), p.hrs and (", " .. p.hrs .. " h") or "") }
    if p.pAt then parts[#parts + 1] = string.format("price seen %.1f h before", ((p.t or 0) - p.pAt) / 3600) end
    -- (26.53.73: the deposit the game quoted, against what your purse lost as it went up)
    if p.dep then parts[#parts + 1] = string.format("deposit %s quoted, %s", coin(p.dep), p.paid and coin(p.paid) .. " paid" or "paid not known" .. (p.purse and (": " .. p.purse) or "")) end
    local b = p.bk
    if b then
        parts[#parts + 1] = string.format("book (%s, %d min old): %s%s", tostring(b.src), math.floor((b.age or 0) / 60),
            (b.u or 0) > 0 and string.format("min %s, p10 %s, p25 %s, median %s, deep %s, %d listed", coin(b.mn or 0), coin(b.p10 or 0),
                coin(b.p25 or 0), coin(b.p50 or 0), b.dp and coin(b.dp) or "-", b.u) or "none listed",
            b.ahead and string.format(", %d under ours", b.ahead) or "")
    else
        parts[#parts + 1] = "no book"
    end
    local out = {}
    local OWm = ns.ownedAuctions   -- (0.35.1038) what the auction house's list of your auctions said
    local seenW = OWm and OWm.Words(p)
    if seenW then out[#out + 1] = seenW end
    if p.heard then out[#out + 1] = string.format("first sale %.1f h after posting (chat%s)", (p.heard - (p.t or 0)) / 3600, (p.lines or 0) > 1 and (", " .. p.lines .. " lines") or "") end
    if p.cut then out[#out + 1] = string.format("undercut after %d min", math.floor(p.cut / 60))
    elseif p.ok then out[#out + 1] = string.format("still the cheapest %d min after", math.floor(p.ok / 60)) end
    if (p.sold or 0) > 0 then out[#out + 1] = string.format("%d sold%s", p.sold, p.merged and " (one letter with another post)" or "") end
    if (p.back or 0) > 0 then out[#out + 1] = string.format("%d %s", p.back, p.backKind == "cancelled" and "cancelled" or "back unsold") end
    if p.out == "unknown" then out[#out + 1] = "what became of it isn't known" end
    parts[#parts + 1] = (#out > 0 and table.concat(out, ", ") or "open")
    return table.concat(parts, " | ")
end

-- Pure: the totals. -> { posts, sold, part, back, open, heard = { hours... }, stale (Flow's posts from a
-- price over an hour old), first (time of the oldest) }
function PL.Totals(list)
    local t = { posts = 0, sold = 0, part = 0, back = 0, open = 0, unknown = 0, heard = {}, stale = 0 }
    for _, p in ipairs(list or {}) do
        t.posts = t.posts + 1
        t.first = t.first or p.t
        if p.out == "sold" then t.sold = t.sold + 1
        elseif p.out == "part" then t.part = t.part + 1
        elseif p.out == "unknown" then t.unknown = t.unknown + 1   -- (26.53.78: LettersBack.lua)
        elseif p.out then t.back = t.back + 1
        else t.open = t.open + 1 end
        if p.heard and p.t then t.heard[#t.heard + 1] = (p.heard - p.t) / 3600 end
        if p.src == "flow" and p.pAt and p.t and p.t - p.pAt > 3600 then t.stale = t.stale + 1 end
    end
    table.sort(t.heard)
    return t
end

-------------------------------------------------------------------------------
-- Following the ledger and the game
-------------------------------------------------------------------------------
-- (26.52.69) Once a character: the letters read so far, matched by the better rules (PL.Replay). Again when the rules
-- change: PL.RULES goes up by one.
PL.RULES = 3   -- (26.53.73: by house, and one whose time is up first)
function PL.ReplayOnce()
    local s = store()
    if s.replayed == PL.RULES then return end
    s.replayed = PL.RULES
    local entries = ns.db.ledger and ns.db.ledger.entries
    if PL.Replay(s.list, entries) then ns:Log("ah", string.format("post log: %d posts matched to their letters again (26.52.69)", #s.list)) end
end
ns:On("PLAYER_LOGIN", function() pcall(PL.ReplayOnce) end)
function PL.Add(e, src)
    if not (type(e) == "table" and e.name) then return nil end
    local s = store()
    s.n = s.n + 1
    local AH, B, P = ns.auction, ns.auctionBook, ns.posting
    local priceAt
    if AH and AH.Price and e.id then
        local _, at = AH:Price(e.id)
        priceAt = at
    end
    local d = e.dur or P and P.Duration and src == "flow" and (P.postDur or P.Duration()) or nil
    local book
    if B and B.ForPost and e.id then
        local ok, bk = pcall(B.ForPost, e.id, tonumber(e.each), e.t)
        book = ok and bk or nil
    end
    local r = PL.Make(s.n, e, { house = e.house or AH and AH.House and AH.House() or nil, src = src, hours = d and P.HoursOf(d) or nil,
                                priceAt = priceAt, book = book })
    if src == "flow" and P and P.postHow then r.how = P.postHow end   -- (0.35.1011: the price's source)
    r.dur = d   -- (26.52.71: 1, 2 or 3: which of the lengths)
    if src == "flow" and P and P.postPlan then r.plan = P.postPlan end   -- (26.52.69: "main" or "try", PriceLearn.lua)
    s.list[#s.list + 1] = r
    while #s.list > PL.MAX do table.remove(s.list, 1) end
    return r
end

ns:Register("ledgerEntry", "postLog", {
    add = function(e)
        if e.kind == "post" then
            PL.Add(e, e.src == "game" and "game" or "flow")
        elseif e.kind == "sale" then
            local touched, unplaced = PL.Letter(store().list, e)
            if #touched > 1 or unplaced > 0 then
                ns:Log("ah", string.format("sale letter %s x%d for %s in all: %d post(s)%s", tostring(e.name), e.qty or 1, tostring(e.bid), #touched,
                    unplaced > 0 and string.format(", %d not from a post Flow kept", unplaced) or ""))
            end
        elseif e.kind == "expired" or e.kind == "cancelled" then
            PL.Letter(store().list, e)
        end
    end,
})

ns:On("CHAT_MSG_SYSTEM", function(msg)
    local P = ns.posting
    if not (P and P.Parse) then return end
    local what, name = P.Parse(A.Safe(msg), _G.ERR_AUCTION_SOLD_S, _G.ERR_AUCTION_EXPIRED_S)
    if what == "sold" then PL.Heard(store().list, name, time()) end
end)

-------------------------------------------------------------------------------
-- Showing it
-------------------------------------------------------------------------------
PL.SHOW = 20
function PL.Lines(n)
    local s = store()
    local tot = PL.Totals(s.list)
    local med = #tot.heard > 0 and tot.heard[math.floor((#tot.heard + 1) / 2)] or nil
    local out = { string.format("Flow: posts kept: %d%s; sold %d, partly %d, back %d, open %d%s; first sale heard %s; Flow's posts from a price over 1 h old: %d",
        tot.posts, tot.first and (" since " .. date("%Y-%m-%d", tot.first)) or "", tot.sold, tot.part, tot.back, tot.open, tot.unknown > 0 and string.format(", not known %d", tot.unknown) or "",
        med and string.format("for %d, median %.1f h after posting", #tot.heard, med) or "for none yet", tot.stale) }
    local coin = ns.Money
    local function when(t) return date("%m-%d %H:%M", t) end
    for _, l in ipairs(ns.houseFees.Lines()) do out[#out + 1] = "  " .. l end
    for _, l in ipairs(ns.houseCheck.Lines()) do out[#out + 1] = "  " .. l end
    for i = math.max(1, #s.list - (n or PL.SHOW) + 1), #s.list do
        out[#out + 1] = "  " .. PL.Line(s.list[i], coin, when)
    end
    return out
end
ns.commands.posts = function(arg)
    local n = tonumber(arg)
    for _, l in ipairs(PL.Lines(n)) do print(l) end
end

-- (26.53.73) What your purse lost for a post, kept with it: here and in the ledger. m0, m1: your gold before and after;
-- paid: copper, or nil with why it can't be told.
function PL.Paid(rec, m0, m1, paid, why)
    local function put(list, ok)
        for i = #(list or {}), math.max(1, #(list or {}) - 12), -1 do
            local p = list[i]
            if p.id == rec.id and p.t == rec.t and p.each == rec.each and ok(p) then return p end
        end
    end
    local p = put(store().list, function() return true end)
    if p then p.m0, p.m1, p.paid, p.purse = m0, m1, paid, why end
    local e = put(ns.db.ledger and ns.db.ledger.entries, function(x) return x.kind == "post" end)
    if e then e.paid = paid end
    ns.houseFees.Dirty()
    return p, e
end

-- (0.35.1007) The post record for a ledger post of item `id` made at time `t` (within `slack` seconds):
-- the price chart's strip tells what became of a "you posted" mark from it. -> the record or nil
function PL.NearIn(list, id, t, slack)
    slack = slack or 10
    local best, bestD
    for _, p in ipairs(list or {}) do
        local d = p.id == id and p.t and t and math.abs(p.t - t) or nil
        if d and d <= slack and (not bestD or d < bestD) then best, bestD = p, d end
    end
    return best
end
function PL.Near(id, t) return PL.NearIn(store().list, id, t) end
-- Pure: what became of a post, in words: "3 sold, 2 back unsold", "still up", "first sale 3.2 h after".
function PL.Outcome(p)
    if not p then return nil end
    local out = {}
    if (p.sold or 0) > 0 then out[#out + 1] = string.format("%d sold", p.sold) end
    if (p.back or 0) > 0 then out[#out + 1] = string.format("%d %s", p.back, p.backKind == "cancelled" and "cancelled" or "back unsold") end
    local up = (p.qty or 1) - (p.sold or 0) - (p.back or 0)
    if p.out == "unknown" then out[#out + 1] = "what became of it isn't known"
    elseif up > 0 then out[#out + 1] = string.format("%d not sold yet", up) end
    if p.heard then out[#out + 1] = string.format("first buyer %.1f h after posting", (p.heard - (p.t or 0)) / 3600) end
    local OWm = ns.ownedAuctions
    local seenW = OWm and OWm.Words(p)
    if seenW then out[#out + 1] = seenW end
    if p.cut then out[#out + 1] = string.format("undercut after %d min", math.floor(p.cut / 60)) end
    return table.concat(out, ", ")
end

-- (0.35.1011) The auction house's own notices. No post has ever had "A buyer has been found" heard as a
-- chat line on this client (0 of 78 kept on 13 Dec 2026), so the sale times and Posting.lua's raise for a
-- quick sale never came. A newer auction house tells it with its own events; which ones come on Forever,
-- and with what, isn't known yet: each is logged ("[ah] notice ...", in the diagnostics) and any text
-- that reads as a sale line is taken as one.
PL.NOTICE_EVENTS = { "AUCTION_HOUSE_SHOW_NOTIFICATION", "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", "AUCTION_HOUSE_SHOW_ERROR",
                     "AUCTION_HOUSE_AUCTION_CREATED", "OWNED_AUCTIONS_UPDATED" }
PL.noticed = {}
-- Pure: the strings among an event's values, for reading as a sale line.
function PL.Texts(...)
    local out = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" then out[#out + 1] = v end
    end
    return out
end
-- (26.52.69) The notice that does come: 4 (sold), the item's name, the auction's number (26.52.35). The post with that
-- number has a buyer, at this very moment. -> the post, or nil
PL.SOLD_KIND = 4
function PL.SoldNotice(list, now, kind, aid)
    if kind ~= PL.SOLD_KIND or not tonumber(aid) then return nil end
    for i = #list, 1, -1 do
        local p = list[i]
        if p.aid == tonumber(aid) and open(p) then
            p.heard = p.heard or now
            p.lines = (p.lines or 0) + 1
            if ns.priceLearn then ns.priceLearn.Dirty() end
            return p
        end
    end
    return nil
end
function PL.Notice(event, ...)
    PL.noticed[event] = (PL.noticed[event] or 0) + 1
    if PL.noticed[event] <= 20 then
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring(A.Safe(select(i, ...))) end
        ns:Log("ah", string.format("notice %s: %s", event, table.concat(parts, ", ")))
    end
    if event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then PL.SoldNotice(store().list, time(), A.Safe((...)), A.Safe((select(3, ...)))) end
    local P = ns.posting
    for _, text in ipairs(PL.Texts(...)) do
        if not (P and P.Parse) then return end
        local what, name = P.Parse(A.Safe(text), _G.ERR_AUCTION_SOLD_S, _G.ERR_AUCTION_EXPIRED_S)
        if what == "sold" then PL.Heard(store().list, name, time()) end
        if what and P.OnSaleLine then pcall(P.OnSaleLine, text) end
    end
end
for _, ev in ipairs(PL.NOTICE_EVENTS) do
    ns:On(ev, function(...) PL.Notice(ev, ...) end)
end
