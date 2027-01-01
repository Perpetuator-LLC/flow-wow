-------------------------------------------------------------------------------
-- Flow - Items/HouseCheck.lua
-- Does this auction house turn out to be the one Flow took it for? (26.53.173)
--
-- The game names the side of your own side's auctioneers and says nothing of a neutral one, so Flow goes by that and by where they
-- stand (Auction.lua AH.HouseOf). On 31 Dec 2026 the player took Auctioneer Kresky, upstairs in Booty Bay, for the Horde's. The
-- save said otherwise: 41,982 listings (the Horde's has about 300,000) and deposits quoted at once and three times a vendor's
-- price. Those two tell a house whatever its auctioneer says, so now Flow looks at them itself at every visit:
--   * the deposit the game quotes as you post: HC.Quote, from P.Deposit;
--   * how long the whole list is, against what each house had last: HC.List, from WholeList.lua.
-- Where they say another house than Flow took it for, Flow goes by them from then on: the house's fees and prices, the prices
-- and posts of this visit put where they belong, and it's remembered for that auctioneer (ns.db.ah.auctioneers). The quote
-- comes before the auctioneer's word, the word before the list. "--- posts" in the diagnostics names every auctioneer
-- met, with the house and what told it; a house taken wrongly is a line under "--- problems" too.
-------------------------------------------------------------------------------
local _, ns = ...
local HF = ns.houseFees
local HC = {}
ns.houseCheck = HC

HC.NEAR = 1.3             -- a quote within so many times what a house asks is that house's
HC.APART = 3              -- the two lists must differ so many times before a list's length says anything
HC.LIKE = 1.7             -- and it must be within so many times the one it's like
HC.OLD = 14 * 86400       -- seconds: a length older than this isn't compared with
HC.SHOWN = 12             -- auctioneers in the diagnostics

ns:OnLoad(function(saved)
    saved.ah = saved.ah or {}
    saved.ah.auctioneers = saved.ah.auctioneers or {}   -- [NPC number] = { name, house, by ("quote" | "list" | nil: taken as it looked), at, n }
    saved.ah.moves = saved.ah.moves or {}               -- { { from, to (realm keys), at, till } }: prices still to be put at the right house
end)

-------------------------------------------------------------------------------
-- Pure: what tells a house
-------------------------------------------------------------------------------
-- -> "own", "Neutral", or nil: it doesn't say. dur: 2 or 3 (2 hours was never read at either house). com: a thing that stacks: at the
-- neutral house the game quotes five times what it takes for those; should that be put right one day, such a quote would look like
-- your own side's, so for them only a neutral one counts.
function HC.ByQuote(quote, vendor, qty, dur, com)
    local worth = (tonumber(vendor) or 0) * math.max(1, tonumber(qty) or 1)
    if not quote or quote < HF.LEAST or worth <= 0 or not (dur == 2 or dur == 3) then return nil end
    for _, s in ipairs({ "own", "Neutral" }) do
        local x = quote / worth / HF.GUESS[s].quote[dur]
        if x <= HC.NEAR and x >= 1 / HC.NEAR then return not (com and s == "own") and s or nil end
    end
end
-- n: how many listings there are; own, neutral: how many each house had last (nil: not known)
function HC.ByList(n, own, neutral)
    if not (n and own and neutral) or n <= 0 or math.max(own, neutral) < HC.APART * math.max(1, math.min(own, neutral)) then return nil end
    local function off(x) return math.max(n / x, x / n) end
    local s = off(own) < off(neutral) and "own" or "Neutral"
    return off(s == "own" and own or neutral) <= HC.LIKE and s or nil
end
-- How long each house's list was last, out of the asks kept before this was: { [realm key] = { n, at } }. The newest of each, passing
-- over one that is nothing like that house's others: the camp's 43,185 were kept as the Horde's (26.53.136).
function HC.SizesOf(asks)
    local by, out = {}, {}
    for _, a in ipairs(asks or {}) do
        if a.house and a.done and (a.n or 0) > 0 then by[a.house] = by[a.house] or {}; table.insert(by[a.house], a) end
    end
    for house, list in pairs(by) do
        local sizes = {}
        for i, a in ipairs(list) do sizes[i] = a.n end
        table.sort(sizes)
        local mid = sizes[math.floor((#sizes + 1) / 2)]
        for _, a in ipairs(list) do
            if a.n <= mid * HC.APART and a.n >= mid / HC.APART then out[house] = { n = a.n, at = a.at } end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- What's known
-------------------------------------------------------------------------------
local function keyOf(house)
    local _, _, own = ns.auction.RealmKey()
    return HF.Side(house) == "Neutral" and (own:gsub("%-[^%-]*$", "-Neutral")) or own
end
function HC.Sizes()
    ns.db.ah.sizes = ns.db.ah.sizes or HC.SizesOf(ns.db.ah.asks)
    return ns.db.ah.sizes
end
-- -> how many listings that house had when last read, and when (nil: never)
function HC.Size(house)
    local s = HC.Sizes()[keyOf(house)]
    if s then return s.n, s.at end
end
-- The auctioneer in front of you: number, name.
function HC.Who()
    local okG, guid = pcall(UnitGUID, "npc")
    local okN, name = pcall(UnitName, "npc")
    return okG and ns.places.NpcIdOf(guid) or nil, okN and ns.api.Safe(name) or nil
end
-- What was proved of an auctioneer, as the house it is for you; nil: nothing, or it's the other side's. -> house, by
function HC.Known(id)
    local k = id and ns.db.ah.auctioneers[id]
    if k and k.by and (k.house == "Neutral" or k.house == HF.Own()) then return k.house, k.by end
end
-- The same by name, for a spot on the route that leads to one. -> true (neutral), false (yours) or nil
function HC.NeutralBy(name)
    if not name then return nil end
    for id, k in pairs(ns.db.ah.auctioneers) do
        local house = k.name == name and HC.Known(id)
        if house then return house == "Neutral" end
    end
end

-------------------------------------------------------------------------------
-- A visit
-------------------------------------------------------------------------------
HC.visit = nil   -- { id, name, word (the auctioneer said your side), at, proof, n }
ns:Register("testAside", "which auction house", { of = function() return HC end, none = { "visit" } })

local function keep(v, house, by)
    if not v.id then return end
    local k = ns.db.ah.auctioneers[v.id] or {}
    ns.db.ah.auctioneers[v.id] = k
    k.name, k.house, k.at, k.n = v.name or k.name, house, v.at, v.n or k.n
    if by then k.by = by end
end
-- The window opened. house: what Flow would take it for; word: the auctioneer said it's your side's. -> the house
function HC.Opened(house, word, id, name, now)
    local v = { id = id, name = name, word = word or nil, at = now or time() }
    HC.visit = v
    local known, by = HC.Known(id)
    if known and (by == "quote" or not word) then house = known end
    keep(v, house)
    return house
end
function HC.Left()
    HC.visit = nil
    HC.MoveOn()
end
-- This visit's house is that one, by the quote or the list. words: how it's known. -> true when Flow had taken it for the other
function HC.Goes(house, by, words)
    local v, AH = HC.visit, ns.auction
    local was, wasKey = HF.House(), (AH.RealmKey())
    v.proof = by
    keep(v, house, by)
    if HF.Side(was) == HF.Side(house) then
        AH.Note(string.format("which house: %s, as taken (%s)", house, words))
        return false
    end
    AH.Note(string.format("which house: taken for %s, and it's %s (%s): gone by that from now on", was, house, words))
    ns.problems.Note("auctions", "Auction.lua AH.HouseOf", string.format("a house taken for %s turned out to be %s, by its %s", was, house, by == "quote" and "deposit" or "list"))
    AH.house = house == "Neutral" and "Neutral" or nil
    if house == "Neutral" then ns.neutralHouse.Note(house, nil, {}, HF.Own(), ns.nav:PlayerPos()) end
    local key = (AH.RealmKey())
    table.insert(ns.db.ah.moves, { from = wasKey, to = key, at = v.at, till = time() + 1 })
    ns.wholeList.Rehouse(wasKey, key)
    -- (What went up before it was known.)
    for _, list in ipairs({ ns.db.postLog and ns.db.postLog.list or {}, ns.db.ledger and ns.db.ledger.entries or {} }) do
        for i = #list, 1, -1 do
            local e = list[i]
            if (e.t or 0) < v.at then break end
            if e.kind == nil or e.kind == "post" then e.house = house end
        end
    end
    HF.Dirty()
    pcall(AH.LoadHistory, "the auction house is another")
    ns.disposition:Invalidate("prices")
    if ns.auctionHub.IsOpen() then ns.posting.RefreshSoon(0) end
    return true
end
-- The game's deposit for a row, as you point at its button or post it (once a visit).
function HC.Quote(row, quote, com, dur)
    local v = HC.visit
    if not v or v.proof == "quote" then return false end
    local s = HC.ByQuote(quote, row.vendor, row.count, dur, com)
    if not s then return false end
    return HC.Goes(s == "Neutral" and s or HF.Own(), "quote", string.format("a deposit of %s for what a vendor gives %s for, %d h", ns.Money(quote), ns.Money(row.vendor * (row.count or 1)), ns.posting.HoursOf(dur)))
end
-- The whole list came, asked for at askedAt. -> true when the house turned out to be the other one
function HC.List(n, askedAt, now)
    local v = HC.visit
    if not (v and n and (askedAt or 0) >= v.at) then return false end
    now = now or time()
    v.n = n
    local function last(house) local size, at = HC.Size(house) return size and now - at <= HC.OLD and size or nil end
    local own, neutral = last(HF.Own()), last("Neutral")
    local s, moved = HC.ByList(n, own, neutral), false
    if s and v.proof ~= "quote" then
        local words = string.format("%d listings; your own side's had %d, the neutral one %d", n, own, neutral)
        if s == "Neutral" and v.word then ns.auction.Note("which house: its list is as long as the neutral one's, and its auctioneer is of your side: left (" .. words .. ")")
        else moved = HC.Goes(s == "Neutral" and s or HF.Own(), "list", words) end
    end
    -- (One that goes against what's known isn't kept as this house's: the next one would be measured by it.)
    if not s or HF.Side(HF.House()) == s then HC.Sizes()[(ns.auction.RealmKey())] = { n = n, at = now } end
    keep(v, HF.House())
    return moved
end

-- The prices read before it was known, once the window is shut (or at the next login): NeutralHouse.lua moves them.
function HC.MoveOn()
    local m = ns.db.ah.moves[1]
    if not m or HC.moving or ns.auction.IsOpen() then return end
    HC.moving = true
    ns.neutralHouse.Shift(m.from, m.to, ns.neutralHouse.During({ m.at }, m.till - m.at), "prices put at the right auction house", function(n)
        HC.moving = nil
        if not n then return end   -- (the history isn't there: next time)
        table.remove(ns.db.ah.moves, 1)
        ns:Log("ah", string.format("%d price(s) read before the house was known moved from %s to %s", n, ns.auction.HouseIn(m.from), ns.auction.HouseIn(m.to)))
        HC.MoveOn()
    end)
end
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if isLogin or isReload then ns.startUp.Queue("prices put at the right auction house", "rest", HC.MoveOn, 41) end
end)

-------------------------------------------------------------------------------
-- The diagnostics ("--- posts")
-------------------------------------------------------------------------------
HC.BY = { quote = "the deposit the game quoted", list = "the length of its list" }
function HC.Lines()
    local list, out = {}, {}
    for id, k in pairs(ns.db.ah.auctioneers) do list[#list + 1] = { id, k } end
    table.sort(list, function(a, b) return (a[2].at or 0) > (b[2].at or 0) end)
    for i = 1, math.min(#list, HC.SHOWN) do
        local id, k = list[i][1], list[i][2]
        out[i] = string.format("  %s [%d]: %s, by %s; last %s%s", tostring(k.name), id, tostring(k.house), HC.BY[k.by] or "what the auctioneer said or where they stand, nothing else yet",
            date("%d %b %H:%M", k.at or 0), k.n and string.format(", %d listings", k.n) or "")
    end
    table.insert(out, 1, #list == 0 and "Flow: no auctioneer met since 26.53.173" or "Flow: whose house each auctioneer's is, and how that's known")
    if #ns.db.ah.moves > 0 then out[#out + 1] = string.format("  %d visit(s) whose prices still have to be moved", #ns.db.ah.moves) end
    return out
end
