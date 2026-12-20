-------------------------------------------------------------------------------
-- Flow - Items/OwnedAuctions.lua
-- Your own auctions, read from the auction house (0.35.1038).
--
-- Step 2 of "What a real pricing experiment would need" (docs/TRADING.md): see our own listings. The game's
-- "A buyer has been found" line has never reached Flow on this client, and its letters' time is when the
-- mailbox was read, so whether a post was still up, and when it sold, wasn't known ("I posted 5 Kingsblood
-- and they never sold": Flow's data couldn't say). The auction house lists your own auctions, each with its
-- item, how many, the price and whether it has sold (a sold one stays on the list until its gold is in the
-- mail). So at each visit, and after each post, Flow asks for that list and keeps:
--   * on each post (PostLog.lua) and each ladder rung (PriceLadder.lua): `upAt` (the last read that still had
--     it up) and `soldSeen` (the first read that had it sold): a sale time to within two reads, not the
--     mailbox's;
--   * the list itself, per character, for Flow Price Experiments and the diagnostics' log.
-- Which calls the Forever client has, and what each entry holds (is the price each or the whole auction?),
-- isn't known yet: every read logs "[ah] owned: ..." with the first entry's fields as the game gave them, and
-- an entry's price is matched both ways.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api
local OW = {}
ns.ownedAuctions = OW

OW.MATCH = 1        -- copper: a post's price and an auction's may differ this much
OW.LOGGED = 0       -- reads logged with their first entry this session (OW.LOG_MAX at most)
OW.LOG_MAX = 3

ns:OnLoad(function(saved) saved.owned = saved.owned or {} end)
ns:PerCharacter("owned")
-- A line for the log and this visit's own record (Auction.lua AH.Note, 0.35.1053).
local function note(line)
    local AH = ns.auction
    if AH and AH.Note then return AH.Note(line) end
    ns:Log("ah", line)
end
local function store()
    ns.db.owned = ns.db.owned or {}
    return ns.db.owned
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- One entry as the game gave it -> { id, q, price, status ("up" | "sold"), left (seconds) } or nil.
-- info: OwnedAuctionInfo (itemKey.itemID or itemLink, quantity, buyoutAmount, bidAmount, status, timeLeftSeconds).
function OW.Read(info)
    if type(info) ~= "table" then return nil end
    local id = type(info.itemKey) == "table" and tonumber(info.itemKey.itemID) or nil
    if not id and type(info.itemLink) == "string" then id = tonumber(info.itemLink:match("item:(%d+)")) end
    if not id then return nil end
    local sold = info.status == 1 or info.status == "sold" or (Enum and Enum.AuctionStatus and info.status == Enum.AuctionStatus.Sold)
    return { id = id, q = math.max(1, tonumber(info.quantity) or 1), price = tonumber(info.buyoutAmount) or tonumber(info.bidAmount),
             status = sold and "sold" or "up", left = tonumber(info.timeLeftSeconds) }
end
-- Does an entry stand for a post at `each` of `qty`? Its price may be each or the whole auction's.
function OW.Matches(e, id, each, qty)
    if not (e and e.id == id and e.price and each) then return false end
    if math.abs(e.price - each) <= OW.MATCH then return true end
    return math.abs(e.price - each * (qty or e.q or 1)) <= OW.MATCH * (qty or 1)
end
-- Marks a record (a post or a rung: { t, each or p, qty or q }) from one read. -> "sold" | "up" | nil
function OW.Mark(rec, id, list, now)
    if not (rec and rec.t and now and now >= rec.t) then return nil end
    local each, qty = rec.each or rec.p, rec.qty or rec.q
    local up
    for _, e in ipairs(list or {}) do
        if OW.Matches(e, id, each, qty) then
            if e.status == "sold" then
                rec.soldSeen = rec.soldSeen or now
                return "sold"
            end
            up = true
        end
    end
    if up then rec.upAt = now return "up" end
    return nil
end
-- Pure: "seen sold on the house 3.2 h after posting" / "still up 9.0 h after posting".
function OW.Words(rec)
    if not (rec and rec.t) then return nil end
    if rec.soldSeen then
        return string.format("seen sold on the house %.1f h after posting%s", (rec.soldSeen - rec.t) / 3600,
            rec.upAt and string.format(" (still up %.1f h after)", (rec.upAt - rec.t) / 3600) or "")
    end
    if rec.upAt then return string.format("still up %.1f h after posting", (rec.upAt - rec.t) / 3600) end
    return nil
end
-- Pure: counts for a line. -> up, sold (auctions)
function OW.Counts(list)
    local up, sold = 0, 0
    for _, e in ipairs(list or {}) do if e.status == "sold" then sold = sold + 1 else up = up + 1 end end
    return up, sold
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------
local CA = C_AuctionHouse
function OW.CanRead() return CA ~= nil and CA.GetNumOwnedAuctions ~= nil and CA.GetOwnedAuctionInfo ~= nil end
local function fields(info)
    local parts = {}
    for k, v in pairs(type(info) == "table" and info or {}) do
        if type(v) ~= "table" then parts[#parts + 1] = k .. "=" .. tostring(A.Safe(v)) end
    end
    table.sort(parts)
    return table.concat(parts, " ")
end
-- Reads the list the game holds now and marks the posts and rungs. -> entries read
function OW.ReadNow()
    if not OW.CanRead() then return 0 end
    local okN, n = pcall(CA.GetNumOwnedAuctions)
    n = okN and tonumber(n) or 0
    local list, first = {}, nil
    for i = 1, n do
        local ok, info = pcall(CA.GetOwnedAuctionInfo, i)
        if ok and info then
            first = first or info
            local e = OW.Read(info)
            if e then list[#list + 1] = e end
        end
    end
    local now = time()
    local s = store()
    s.at, s.list = now, list
    local marked = 0
    local PLs = ns.db.postLog and ns.db.postLog.list or {}
    for _, p in ipairs(PLs) do if not p.out and p.id and OW.Mark(p, p.id, list, now) then marked = marked + 1 end end
    for id, l in pairs(ns.db.ladders or {}) do
        for _, r in ipairs(l.rungs or {}) do if not r.out and OW.Mark(r, id, list, now) then marked = marked + 1 end end
    end
    local up, sold = OW.Counts(list)
    local line = string.format("owned: %d auction(s) read (%d up, %d sold), %d post(s) or rung(s) marked", n, up, sold, marked)
    if first and OW.LOGGED < OW.LOG_MAX then
        OW.LOGGED = OW.LOGGED + 1
        line = line .. "; the first as the game gave it: " .. fields(first)
    end
    note(line)
    return #list
end
-- Asks the game for the list (it answers with OWNED_AUCTIONS_UPDATED).
function OW.Ask()
    if not (CA and CA.QueryOwnedAuctions) then
        if not OW.toldNoQuery then OW.toldNoQuery = true; note("owned: this client has no QueryOwnedAuctions; reading what it holds") end
        return OW.ReadNow()
    end
    local ok, err = pcall(CA.QueryOwnedAuctions, {})
    note(ok and "owned: asked the game for your own auctions" or ("owned: the query failed: " .. tostring(err)))
    return ok
end
-- (0.35.1053) Asked once the searches of what you post are done (Auction.lua AH.WhenIdle): it asks for the
-- game's search slot too, and a Post's look-up must not wait behind it ("every time I click post, it says
-- Flow's price for it is from 6 days ago. Looking it up now").
function OW.AskWhenFree()
    local AH = ns.auction
    if AH and AH.WhenIdle then return AH.WhenIdle("your own auctions' read", OW.Ask) end
    return OW.Ask()
end
ns:On("AUCTION_HOUSE_SHOW", function() if C_Timer then C_Timer.After(3, OW.AskWhenFree) end end)
ns:On("AUCTION_HOUSE_AUCTION_CREATED", function() if C_Timer then C_Timer.After(1, OW.AskWhenFree) end end)
ns:On("OWNED_AUCTIONS_UPDATED", function() pcall(OW.ReadNow) end)

-- Lines for Flow Price Experiments.
function OW.Lines()
    local s = store()
    if not s.at then return { "  not read yet (it's read at each visit to the auction house)" } end
    local up, sold = OW.Counts(s.list)
    local out = { string.format("  read %s: %d up, %d sold waiting for the mail", date("%d %b %H:%M", s.at), up, sold) }
    for i, e in ipairs(s.list or {}) do
        if i > 15 then break end
        local name = (A.ItemInfo and A.ItemInfo(e.id)) or ("item " .. e.id)
        out[#out + 1] = string.format("    %s x%d at %s, %s%s", tostring(name), e.q, ns.Money(e.price or 0), e.status,
            e.left and e.status == "up" and string.format(", %.1f h left", e.left / 3600) or "")
    end
    return out
end
